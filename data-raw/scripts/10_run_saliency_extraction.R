# Chromesthesia
# Parallel M04 experimental extraction
# Version: 0.1.0

library(dplyr)
library(tidyr)
library(readr)
library(purrr)
library(future)
library(furrr)

source("data-raw/scripts/00_parallel.R")
source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/08_spatial_extraction.R")
source("data-raw/scripts/10_saliency_extraction.R")

main <- function() {

  pixel_dir <- "data-raw/experiments/preprocessed"
  map_dir <- "data-raw/experiments/saliency_maps"
  source_dir <- "data-raw/experiments/spatial_extraction"
  output_dir <- "data-raw/experiments/saliency_extraction"

  dir.create(
    output_dir,
    recursive = TRUE,
    showWarnings = FALSE
  )

  # Experimental configuration

  config <- read_csv(
    "methodology/config/saliency_extraction.csv",
    col_types = cols(.default = col_character())
  )

  parameters <- setNames(
    config$value,
    config$parameter
  )

  palette_sizes <- as.integer(
    strsplit(
      parameters[["palette_sizes"]],
      ";"
    )[[1]]
  )

  seed <- as.integer(parameters[["seed"]])

  grid_size <- as.integer(
    parameters[["grid_size"]]
  )

  sample_size <- as.integer(
    parameters[["sample_size"]]
  )

  stopifnot(
    parameters[["candidate_method"]] == "M03",
    parameters[["saliency_method"]] == "FT_LAB",
    parameters[["weighting"]] == "saliency",
    parameters[["selection_distance"]] == "cie2000",
    parameters[["selection_strategy"]] == "greedy",
    parameters[["zero_saliency_fallback"]] == "regional"
  )

  # Verify sampling agreement with M03

  M03_config <- read_csv(
    "methodology/config/spatial_extraction.csv",
    col_types = cols(.default = col_character())
  )

  M03_parameters <- setNames(
    M03_config$value,
    M03_config$parameter
  )

  shared_parameters <- c(
    "seed",
    "grid_size",
    "sample_size",
    "palette_sizes"
  )

  stopifnot(
    identical(
      parameters[shared_parameters],
      M03_parameters[shared_parameters]
    )
  )

  # Load M03 candidates and reference palettes

  candidate_data <- read_csv(
    file.path(source_dir, "spatial_candidates.csv"),
    show_col_types = FALSE
  )

  reference_colors <- read_csv(
    file.path(source_dir, "spatial_colors.csv"),
    show_col_types = FALSE
  )

  design <- candidate_data |>
    filter(
      method == "M03",
      k %in% palette_sizes
    ) |>
    distinct(artwork_id, k) |>
    arrange(artwork_id, k) |>
    mutate(
      method = "M04",
      color_space = "lab",
      experiment_id = paste0(
        artwork_id, "_M04_k", k
      ),
      .before = 1
    )

  stopifnot(
    nrow(design) == 27L,
    !anyDuplicated(design$experiment_id)
  )

  workers <- configure_parallel(nrow(design))

  on.exit(
    shutdown_parallel(),
    add = TRUE
  )

  # Run parallel experiments

  total_time <- system.time({

    experiments <- future_map(
      seq_len(nrow(design)),

      function(i) {

        experiment <- design[i, ]

        id <- experiment$artwork_id
        size <- experiment$k

        message(
          experiment$experiment_id,
          " | PID: ", Sys.getpid()
        )

        pixels <- readRDS(
          file.path(pixel_dir, paste0(id, ".rds"))
        )

        saliency <- readRDS(
          file.path(map_dir, paste0(id, ".rds"))
        )

        candidates <- candidate_data |>
          filter(
            artwork_id == id,
            k == size,
            method == "M03"
          ) |>
          arrange(hex)

        reference <- reference_colors |>
          filter(
            artwork_id == id,
            k == size,
            method == "M03"
          ) |>
          arrange(selection_order)

        stopifnot(
          nrow(candidates) >= size,
          nrow(reference) == size,
          !anyDuplicated(candidates$hex)
        )

        # Reconstruct M03 training sample
        # Explicit RNG kind preserves original sampling

        RNGkind(
          kind = "Mersenne-Twister",
          normal.kind = "Inversion",
          sample.kind = "Rejection"
        )

        training <- sample_spatial_pixels(
          pixels,
          grid_size = grid_size,
          sample_size = sample_size,
          seed = seed
        )

        counts <- table(training$region_id)

        regional_weights <- 1 / (
          length(counts) *
          as.numeric(counts[training$region_id])
        )

        # Verify M03 reproduction for every experiment

        control <- select_weighted_candidates(
          training = training,
          candidates = candidates,
          weights = regional_weights,
          k = size
        )

        stopifnot(
          identical(
            control$palette$hex,
            reference$hex
          ),
          isTRUE(all.equal(
            control$objective_history,
            reference$training_objective,
            tolerance = 1e-8
          ))
        )

        rm(training, control)

        # M04 extraction

        elapsed <- system.time({

          result <- extract_saliency_palette(
            pixels = pixels,
            candidates = candidates,
            saliency_map = saliency,
            k = size,
            grid_size = grid_size,
            sample_size = sample_size,
            seed = seed
          )

        })[["elapsed"]]

        add_metadata <- function(x) {

          bind_cols(
            experiment[rep(1L, nrow(x)), ],
            x
          )
        }

        palette <- result$palette |>
          mutate(
            elapsed_seconds = elapsed,
            .before = 1
          ) |>
          add_metadata()

        history <- tibble(
          step = seq_along(
            result$objective_history
          ),
          training_objective =
            result$objective_history
        ) |>
          add_metadata()

        shared_colors <- length(
          intersect(
            result$palette$hex,
            reference$hex
          )
        )

        diagnostics <- tibble(
          n_training = result$n_training,
          n_candidates = result$n_candidates,

          effective_sample_size =
            result$effective_sample_size,

          effective_sample_fraction =
            result$effective_sample_size /
              result$n_training,

          max_training_weight =
            result$max_training_weight,

          fallback_used = result$fallback_used,

          M03_reference_passed = TRUE,

          shared_colors_M03 = shared_colors,

          jaccard_M03 =
            shared_colors /
            (2 * size - shared_colors),

          final_training_objective =
            tail(result$objective_history, 1),

          elapsed_seconds = elapsed,

          worker_pid = Sys.getpid()

        ) |>
          add_metadata()

        list(
          palette = palette,
          history = history,
          diagnostics = diagnostics
        )
      },

      .options = furrr_options(
        seed = 42,
        scheduling = Inf
      )
    )

  })[["elapsed"]]

  # Consolidate results

  colors <- map_dfr(experiments, "palette")
  history <- map_dfr(experiments, "history")
  diagnostics <- map_dfr(experiments, "diagnostics")

  validation <- colors |>
    group_by(experiment_id, k) |>
    summarise(
      n_colors = n(),
      n_unique = n_distinct(hex),
      abundance_sum = sum(abundance),
      .groups = "drop"
    )

  history_validation <- history |>
    group_by(experiment_id) |>
    arrange(step, .by_group = TRUE) |>
    summarise(
      monotonic = all(
        diff(training_objective) <= 1e-8
      ),
      .groups = "drop"
    )

  stopifnot(
    nrow(colors) == sum(design$k),
    nrow(history) == sum(design$k),
    nrow(diagnostics) == nrow(design),
    nrow(validation) == nrow(design),
    all(validation$n_colors == validation$k),
    all(validation$n_unique == validation$k),
    all(abs(validation$abundance_sum - 1) < 1e-8),
    all(history_validation$monotonic),
    all(diagnostics$M03_reference_passed),
    all(diagnostics$effective_sample_fraction > 0),
    all(diagnostics$effective_sample_fraction <= 1 + 1e-8)
  )

  summary <- diagnostics |>
    group_by(method, k) |>
    summarise(
      n_artworks = n(),

      mean_effective_sample_size =
        mean(effective_sample_size),

      mean_effective_sample_fraction =
        mean(effective_sample_fraction),

      mean_shared_colors_M03 =
        mean(shared_colors_M03),

      mean_jaccard_M03 =
        mean(jaccard_M03),

      n_fallback = sum(fallback_used),

      mean_training_objective =
        mean(final_training_objective),

      mean_elapsed_seconds =
        mean(elapsed_seconds),

      .groups = "drop"
    )

  performance <- tibble(
    allocated_cpus = as.integer(
      Sys.getenv("SLURM_CPUS_PER_TASK", "1")
    ),
    configured_workers = workers,
    observed_workers = n_distinct(
      diagnostics$worker_pid
    ),
    n_experiments = nrow(design),
    walltime_seconds = total_time,
    cumulative_extraction_seconds =
      sum(diagnostics$elapsed_seconds)
  )

  outputs <- list(
    experimental_design = design,
    saliency_colors = colors,
    optimization_history = history,
    extraction_diagnostics = diagnostics,
    extraction_validation = validation,
    extraction_summary = summary,
    parallel_performance = performance
  )

  iwalk(
    outputs,
    function(data, name) {

      write_csv(
        data,
        file.path(
          output_dir,
          paste0(name, ".csv")
        )
      )
    }
  )

  writeLines(
    capture.output(sessionInfo()),
    file.path(output_dir, "session_info.txt")
  )

  cat("\nM04 extraction summary:\n")
  print(summary, n = Inf, width = Inf)

  cat("\nParallel performance:\n")
  print(performance, width = Inf)

  cat("\nExperimental palettes:", nrow(design), "\n")
  cat("Selected colors:", nrow(colors), "\n")
  cat("M03 reference reproductions: 27/27\n")

  cat("\nM04 parallel extraction: PASS\n")
}

main()
