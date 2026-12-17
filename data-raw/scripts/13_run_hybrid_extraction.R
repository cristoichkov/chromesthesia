# Chromesthesia
# Hybrid parameter exploration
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
source("data-raw/scripts/12_hybrid_weights.R")
source("data-raw/scripts/13_hybrid_optimizer.R")


main <- function() {

  base <- "data-raw/experiments"

  output_dir <- file.path(
    base, "hybrid_extraction"
  )

  dir.create(
    output_dir,
    recursive = TRUE,
    showWarnings = FALSE
  )

  # Experimental configuration

  config <- read_csv(
    "methodology/config/hybrid_extraction.csv",
    col_types = cols(.default = col_character())
  )

  parameters <- setNames(
    config$value,
    config$parameter
  )

  sizes <- as.integer(
    strsplit(
      parameters[["palette_sizes"]],
      ";"
    )[[1]]
  )

  lambdas <- as.numeric(
    strsplit(
      parameters[["redundancy_lambda"]],
      ";"
    )[[1]]
  )

  tau <- as.numeric(
    parameters[["redundancy_tau"]]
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
    parameters[["selection_distance"]] == "cie2000",
    parameters[["saliency_method"]] == "FT_LAB",
    all(is.finite(lambdas)),
    all(lambdas >= 0),
    !anyDuplicated(lambdas),
    is.finite(tau),
    tau > 0
  )

  profiles <- read_csv(
    "methodology/config/hybrid_profiles_v2.csv",
    show_col_types = FALSE
  )

  criteria <- c(
    "global",
    "balanced",
    "minority",
    "contrast",
    "saliency"
  )

  stopifnot(
    all(criteria %in% names(profiles)),
    !anyDuplicated(profiles$profile)
  )

  artwork <- read_csv(
    "data-raw/metadata/artwork.csv",
    show_col_types = FALSE
  ) |>
    filter(review_status == "accepted_pilot")

  # Load candidate pools and reference results

  candidate_data <- read_csv(
    file.path(
      base,
      "spatial_extraction",
      "spatial_candidates.csv"
    ),
    show_col_types = FALSE
  )

  reference_M03 <- read_csv(
    file.path(
      base,
      "spatial_extraction",
      "spatial_colors.csv"
    ),
    show_col_types = FALSE
  )

  reference_M04 <- read_csv(
    file.path(
      base,
      "saliency_extraction",
      "saliency_colors.csv"
    ),
    show_col_types = FALSE
  )

  # Confirm identical sampling configuration

  spatial_config <- read_csv(
    "methodology/config/spatial_extraction.csv",
    col_types = cols(.default = col_character())
  )

  spatial_parameters <- setNames(
    spatial_config$value,
    spatial_config$parameter
  )

  shared <- c(
    "seed",
    "grid_size",
    "sample_size",
    "palette_sizes"
  )

  stopifnot(
    identical(
      parameters[shared],
      spatial_parameters[shared]
    )
  )

  # Parallel tasks: artwork x palette size

  tasks <- crossing(
    artwork_id = artwork$artwork_id,
    k = sizes
  )

  design <- crossing(
    tasks,
    profile = profiles$profile,
    lambda = lambdas
  ) |>
    mutate(
      method = "M05",
      color_space = "lab",
      tau = tau,
      experiment_id = paste0(
        artwork_id,
        "_M05_",
        profile,
        "_l", lambda,
        "_k", k
      ),
      .before = 1
    )

  stopifnot(
    nrow(tasks) == 27L,
    nrow(design) == 1080L,
    !anyDuplicated(design$experiment_id)
  )

  workers <- configure_parallel(
    nrow(tasks)
  )

  on.exit(
    shutdown_parallel(),
    add = TRUE
  )

  elapsed <- system.time({

    results <- future_map(
      seq_len(nrow(tasks)),

      function(i) {

        task <- tasks[i, ]

        id <- task$artwork_id
        size <- task$k

        message(
          id,
          " | k=", size,
          " | PID=", Sys.getpid()
        )

        task_start <- proc.time()[["elapsed"]]

        pixels <- readRDS(
          file.path(
            base,
            "preprocessed",
            paste0(id, ".rds")
          )
        )

        saliency <- readRDS(
          file.path(
            base,
            "saliency_maps",
            paste0(id, ".rds")
          )
        )

        contrast <- compute_local_contrast(
          pixels
        )

        pixels$pixel_index <- seq_len(
          nrow(pixels)
        )

        RNGkind(
          "Mersenne-Twister",
          "Inversion",
          "Rejection"
        )

        training <- sample_spatial_pixels(
          pixels,
          grid_size = grid_size,
          sample_size = sample_size,
          seed = seed
        )

        original_weights <- build_hybrid_weights(
          pixels = pixels,
          training = training,
          saliency_map = saliency,
          local_contrast = contrast,

          bin_width = as.numeric(
            parameters[["lab_bin_width"]]
          ),

          min_fraction = as.numeric(
            parameters[["min_group_fraction"]]
          ),

          minority_threshold = as.numeric(
            parameters[["minority_threshold"]]
          )
        )

        W6 <- original_weights$weights

        W5 <- reduce_hybrid_weights(
          pixels,
          training,
          W6,
          grid_size = grid_size
        )

        candidates <- candidate_data |>
          filter(
            artwork_id == id,
            k == size,
            method == "M03"
          ) |>
          arrange(hex) |>
          select(
            hex, R, G, B,
            L, a, b,
            chroma, hue,
            candidate_source
          )

        stopifnot(
          nrow(candidates) >= size,
          !anyDuplicated(candidates$hex),
          all(candidates$hex %in% pixels$hex)
        )

        # Compute perceptual matrices only once.

        distances <- prepare_candidate_distances(
          training,
          candidates
        )

        # Reproduce the previous methods.

        ref3 <- reference_M03 |>
          filter(
            artwork_id == id,
            k == size
          ) |>
          arrange(selection_order)

        ref4 <- reference_M04 |>
          filter(
            artwork_id == id,
            k == size
          ) |>
          arrange(selection_order)

        control3 <- optimize_hybrid_candidates(
          candidates,
          distances,
          W6[, "regional"],
          k = size,
          lambda = 0,
          tau = tau
        )

        control4 <- optimize_hybrid_candidates(
          candidates,
          distances,
          W6[, "saliency"],
          k = size,
          lambda = 0,
          tau = tau
        )

        stopifnot(
          identical(
            control3$palette$hex,
            ref3$hex
          ),

          identical(
            control4$palette$hex,
            ref4$hex
          ),

          isTRUE(all.equal(
            control3$history$representation_error,
            ref3$training_objective,
            tolerance = 1e-8
          )),

          isTRUE(all.equal(
            control4$history$representation_error,
            ref4$training_objective,
            tolerance = 1e-8
          ))
        )

        # Store previously evaluated selections.
        # The order is preserved for tie handling.

        abundance_cache <- new.env(
          parent = emptyenv()
        )

        full_lab <- as.matrix(
          pixels[c("L", "a", "b")]
        )

        local_design <- design |>
          filter(
            artwork_id == id,
            k == size
          )

        # Combine each profile only once.

        profile_weights <- setNames(
          lapply(
            seq_len(nrow(profiles)),

            function(j) {

              coefficients <- unlist(
                profiles[j, colnames(W5)],
                use.names = TRUE
              )

              combine_hybrid_weights(
                W5,
                coefficients
              )
            }
          ),

          profiles$profile
        )

        experiments <- map(
          seq_len(nrow(local_design)),

          function(j) {

            experiment <- local_design[j, ]

            hybrid <- profile_weights[[
              experiment$profile
            ]]

            start <- proc.time()[["elapsed"]]

            result <- optimize_hybrid_candidates(
              candidates = candidates,
              distances = distances,
              weights = hybrid$weights,
              k = size,
              lambda = experiment$lambda,
              tau = tau
            )

            optimization_seconds <-
              proc.time()[["elapsed"]] - start

            palette <- result$palette

            # Reuse abundance calculations for
            # identical ordered palettes.

            key <- paste(
              palette$hex,
              collapse = ";"
            )

            cache_hit <- exists(
              key,
              envir = abundance_cache,
              inherits = FALSE
            )

            if (cache_hit) {

              abundance <- get(
                key,
                envir = abundance_cache,
                inherits = FALSE
              )

            } else {

              full_distances <- farver::compare_colour(
                full_lab,

                as.matrix(
                  palette[c("L", "a", "b")]
                ),

                from_space = "lab",
                to_space = "lab",
                method = "cie2000"
              )

              membership <- max.col(
                -full_distances,
                ties.method = "first"
              )

              abundance <- tabulate(
                membership,
                nbins = size
              ) / nrow(pixels)

              assign(
                key,
                abundance,
                envir = abundance_cache
              )
            }

            palette$abundance <- abundance

            palette <- palette |>
              arrange(
                desc(abundance),
                selection_order
              ) |>
              mutate(
                position = row_number(),
                cluster = selection_order,
                .before = 1
              )

            stopifnot(
              nrow(palette) == size,
              !anyDuplicated(palette$hex),
              abs(sum(palette$abundance) - 1) < 1e-8
            )

            add_metadata <- function(x) {

              bind_cols(
                experiment[
                  rep(1L, nrow(x)),
                ],
                x
              )
            }

            diagnostics <- tibble(
              n_training = nrow(training),
              n_candidates = nrow(candidates),

              effective_sample_size =
                hybrid$effective_sample_size,

              effective_sample_fraction =
                hybrid$effective_sample_fraction,

              representation_error =
                result$final_error,

              redundancy =
                result$final_redundancy,

              objective =
                result$final_objective,

              min_pairwise_delta_e =
                result$min_pairwise_delta_e,

              mean_pairwise_delta_e =
                result$mean_pairwise_delta_e,

              palette_key = paste(
                sort(palette$hex),
                collapse = ";"
              ),

              ordered_palette_key = key,

              cache_hit = cache_hit,

              optimization_seconds =
                optimization_seconds,

              worker_pid = Sys.getpid()
            )

            list(
              colors = add_metadata(palette),

              history = add_metadata(
                result$history
              ),

              diagnostics = add_metadata(
                diagnostics
              )
            )
          }
        )

        validation <- tibble(
          artwork_id = id,
          k = size,

          M03_reference_passed = TRUE,
          M04_reference_passed = TRUE,

          n_configurations =
            nrow(local_design),

          unique_ordered_palettes =
            length(ls(abundance_cache)),

          elapsed_seconds =
            proc.time()[["elapsed"]] -
            task_start,

          worker_pid = Sys.getpid()
        )

        list(
          colors = map_dfr(
            experiments, "colors"
          ),

          history = map_dfr(
            experiments, "history"
          ),

          diagnostics = map_dfr(
            experiments, "diagnostics"
          ),

          validation = validation
        )
      },

      .options = furrr_options(
        seed = 42,
        scheduling = Inf
      )
    )

  })[["elapsed"]]

  # Consolidate experimental outputs

  colors <- map_dfr(
    results, "colors"
  )

  history <- map_dfr(
    results, "history"
  )

  diagnostics <- map_dfr(
    results, "diagnostics"
  )

  validation <- map_dfr(
    results, "validation"
  )

  palette_validation <- colors |>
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
      error_monotonic = all(
        diff(representation_error) <= 1e-8
      ),

      redundancy_monotonic = all(
        diff(redundancy) >= -1e-8
      ),

      .groups = "drop"
    )

  stopifnot(
    nrow(colors) == sum(design$k),
    nrow(history) == sum(design$k),
    nrow(diagnostics) == nrow(design),
    nrow(palette_validation) == nrow(design),
    nrow(history_validation) == nrow(design),
    nrow(validation) == nrow(tasks),

    !anyDuplicated(diagnostics$experiment_id),

    all(palette_validation$n_colors ==
          palette_validation$k),

    all(palette_validation$n_unique ==
          palette_validation$k),

    all(abs(
      palette_validation$abundance_sum - 1
    ) < 1e-8),

    all(history_validation$error_monotonic),
    all(history_validation$redundancy_monotonic),

    all(validation$M03_reference_passed),
    all(validation$M04_reference_passed)
  )

  # Descriptive parameter summary

  summary <- diagnostics |>
    group_by(profile, lambda, tau, k) |>
    summarise(
      n_artworks = n(),

      mean_error =
        mean(representation_error),

      mean_redundancy =
        mean(redundancy),

      mean_min_delta_e =
        mean(min_pairwise_delta_e),

      mean_mean_delta_e =
        mean(mean_pairwise_delta_e),

      mean_effective_fraction =
        mean(effective_sample_fraction),

      n_min_delta_e_below_2 =
        sum(min_pairwise_delta_e < 2),

      .groups = "drop"
    )

  # Compare each penalty with lambda = 0
  # within the same weighting profile.

  baseline <- diagnostics |>
    filter(lambda == 0) |>
    select(
      artwork_id, k, profile,
      baseline_error = representation_error,
      baseline_redundancy = redundancy,
      baseline_min_delta_e = min_pairwise_delta_e,
      baseline_palette = palette_key
    )

  penalty_comparison <- diagnostics |>
    left_join(
      baseline,
      by = c("artwork_id", "k", "profile")
    ) |>
    mutate(
      palette_changed =
        palette_key != baseline_palette,

      error_increase =
        representation_error - baseline_error,

      redundancy_reduction =
        baseline_redundancy - redundancy,

      separation_increase =
        min_pairwise_delta_e -
        baseline_min_delta_e
    )

  stopifnot(
    nrow(penalty_comparison) == nrow(design),
    !anyNA(penalty_comparison$baseline_error)
  )

  penalty_summary <- penalty_comparison |>
    group_by(profile, k, lambda) |>
    summarise(
      n_artworks = n(),

      n_changed = sum(palette_changed),

      mean_error_increase =
        mean(error_increase),

      mean_redundancy_reduction =
        mean(redundancy_reduction),

      mean_separation_increase =
        mean(separation_increase),

      .groups = "drop"
    )

  uniqueness <- diagnostics |>
    group_by(artwork_id, k) |>
    summarise(
      n_configurations = n(),

      n_unique_palettes =
        n_distinct(palette_key),

      n_unique_ordered_palettes =
        n_distinct(ordered_palette_key),

      n_cache_hits = sum(cache_hit),

      .groups = "drop"
    )

  performance <- tibble(
    allocated_cpus = as.integer(
      Sys.getenv("SLURM_CPUS_PER_TASK", "1")
    ),

    configured_workers = workers,

    observed_workers =
      n_distinct(validation$worker_pid),

    n_tasks = nrow(tasks),

    n_experiments = nrow(design),

    n_unique_palettes =
      sum(uniqueness$n_unique_palettes),

    abundance_cache_hits =
      sum(diagnostics$cache_hit),

    walltime_seconds = elapsed
  )

  outputs <- list(
    experimental_design = design,
    hybrid_colors = colors,
    optimization_history = history,
    extraction_diagnostics = diagnostics,
    extraction_validation = validation,
    palette_validation = palette_validation,
    extraction_summary = summary,
    penalty_comparison = penalty_comparison,
    penalty_summary = penalty_summary,
    palette_uniqueness = uniqueness,
    parallel_performance = performance
  )

  iwalk(outputs, function(data, name) {

    write_csv(
      data,
      file.path(
        output_dir,
        paste0(name, ".csv")
      )
    )
  })

  writeLines(
    capture.output(sessionInfo()),
    file.path(output_dir, "session_info.txt")
  )

  cat("\nPalette uniqueness:\n")
  print(uniqueness, n = Inf, width = Inf)

  cat("\nParallel performance:\n")
  print(performance, width = Inf)

  cat("\nExperimental palettes:", nrow(design), "\n")
  cat("Selected colors:", nrow(colors), "\n")
  cat("M03 reference controls:", nrow(validation), "\n")
  cat("M04 reference controls:", nrow(validation), "\n")

  cat("\nHybrid parameter extraction: PASS\n")
}

main()
