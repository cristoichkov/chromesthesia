# Chromesthesia
# Deduplicated hybrid parameter evaluation
# Version: 0.1.0

library(dplyr)
library(tidyr)
library(readr)
library(purrr)
library(future)
library(furrr)

source("data-raw/scripts/00_parallel.R")
source("data-raw/scripts/09_evaluation_engine.R")


main <- function() {

  base <- "data-raw/experiments"

  input_dir <- file.path(
    base, "hybrid_extraction"
  )

  output_dir <- file.path(
    base, "hybrid_evaluation"
  )

  dir.create(
    output_dir,
    recursive = TRUE,
    showWarnings = FALSE
  )

  read_result <- function(name) {
    read_csv(
      file.path(
        input_dir,
        paste0(name, ".csv")
      ),
      show_col_types = FALSE
    )
  }

  design <- read_result("experimental_design")

  colors <- read_result("hybrid_colors")

  diagnostics <- read_result(
    "extraction_diagnostics"
  )

  # Evaluation configurations

  chromatic_config <- read_evaluation_config(
    "methodology/config/palette_evaluation.csv"
  )

  spatial_config <- read_evaluation_config(
    "methodology/config/spatial_evaluation.csv"
  )

  saliency_config <- read_evaluation_config(
    "methodology/config/saliency_evaluation.csv"
  )

  stopifnot(
    nrow(design) == 1080L,
    nrow(colors) == 9000L,
    nrow(diagnostics) == nrow(design),

    !anyDuplicated(design$experiment_id),
    !anyDuplicated(diagnostics$experiment_id),

    setequal(
      design$experiment_id,
      diagnostics$experiment_id
    ),

    setequal(
      design$experiment_id,
      colors$experiment_id
    )
  )

  # Verify palette identity independently

  palette_keys <- colors |>
    group_by(experiment_id) |>
    summarise(
      computed_key = paste(
        sort(hex),
        collapse = ";"
      ),
      n_colors = n(),
      n_unique = n_distinct(hex),
      .groups = "drop"
    )

  key_validation <- diagnostics |>
    left_join(
      palette_keys,
      by = "experiment_id"
    )

  stopifnot(
    all(key_validation$palette_key ==
          key_validation$computed_key),

    all(key_validation$n_colors ==
          key_validation$k),

    all(key_validation$n_unique ==
          key_validation$k)
  )

  # Verify that identical HEX values have
  # consistent Lab coordinates within artworks.

  color_validation <- colors |>
    group_by(artwork_id, hex) |>
    summarise(
      L_range = max(L) - min(L),
      a_range = max(a) - min(a),
      b_range = max(b) - min(b),
      .groups = "drop"
    )

  stopifnot(
    all(color_validation$L_range < 1e-8),
    all(color_validation$a_range < 1e-8),
    all(color_validation$b_range < 1e-8)
  )

  # Identify unique palettes

  unique_design <- diagnostics |>
    arrange(
      artwork_id,
      k,
      palette_key,
      experiment_id
    ) |>
    group_by(
      artwork_id,
      k,
      palette_key
    ) |>
    summarise(
      representative_id = first(experiment_id),
      n_configurations = n(),
      .groups = "drop"
    ) |>
    mutate(
      unique_palette_id = sprintf(
        "M05_U%04d",
        row_number()
      ),
      .before = 1
    )

  mapping <- diagnostics |>
    select(
      experiment_id,
      artwork_id,
      k,
      profile,
      lambda,
      tau,
      palette_key
    ) |>
    left_join(
      unique_design,
      by = c(
        "artwork_id",
        "k",
        "palette_key"
      )
    )

  stopifnot(
    nrow(unique_design) == 286L,
    nrow(mapping) == 1080L,
    !anyNA(mapping$unique_palette_id),
    sum(unique_design$n_configurations) ==
      nrow(design)
  )

  # Canonical ordering of selected colors

  unique_colors <- colors |>
    inner_join(
      unique_design |>
        select(
          unique_palette_id,
          representative_id
        ),

      by = c(
        "experiment_id" = "representative_id"
      )
    ) |>
    group_by(unique_palette_id) |>
    arrange(hex, .by_group = TRUE) |>
    mutate(
      position = row_number()
    ) |>
    ungroup()

  stopifnot(
    nrow(unique_colors) ==
      sum(unique_design$k)
  )

  # Parallel tasks: artwork x palette size

  tasks <- unique_design |>
    distinct(artwork_id, k) |>
    arrange(artwork_id, k)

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

        start <- proc.time()[["elapsed"]]

        pixels <- readRDS(
          file.path(
            base,
            "preprocessed",
            paste0(id, ".rds")
          )
        )

        local_contrast <-
          compute_local_contrast(pixels)

        saliency_map <- compute_saliency_ft(
          pixels,

          sigma = as.numeric(
            saliency_config[["gaussian_sigma"]]
          ),

          radius = as.integer(
            saliency_config[["gaussian_radius"]]
          )
        )

        local_design <- unique_design |>
          filter(
            artwork_id == id,
            k == size
          )

        evaluations <- map(
          local_design$unique_palette_id,

          function(uid) {

            palette <- unique_colors |>
              filter(unique_palette_id == uid) |>
              arrange(position)

            result <- evaluate_all_dimensions(
              pixels = pixels,
              palette = palette,
              saliency_map = saliency_map,
              local_contrast = local_contrast,
              chromatic_config = chromatic_config,
              spatial_config = spatial_config,
              saliency_config = saliency_config
            )

            add_metadata <- function(x) {

              mutate(
                x,
                unique_palette_id = uid,
                artwork_id = id,
                k = size,
                .before = 1
              )
            }

            list(
              metrics = add_metadata(
                result$metrics
              ),

              spatial = add_metadata(
                result$spatial
              ),

              abundance = add_metadata(
                result$abundance
              )
            )
          }
        )

        list(
          metrics = map_dfr(
            evaluations, "metrics"
          ),

          spatial = map_dfr(
            evaluations, "spatial"
          ),

          abundance = map_dfr(
            evaluations, "abundance"
          ),

          performance = tibble(
            artwork_id = id,
            k = size,
            n_palettes = nrow(local_design),
            worker_pid = Sys.getpid(),

            elapsed_seconds =
              proc.time()[["elapsed"]] -
              start
          )
        )
      },

      .options = furrr_options(
        seed = 42,
        scheduling = Inf
      )
    )

  })[["elapsed"]]

  # Consolidate unique evaluations

  unique_metrics <- map_dfr(
    results, "metrics"
  )

  unique_spatial <- map_dfr(
    results, "spatial"
  )

  unique_abundance <- map_dfr(
    results, "abundance"
  )

  task_performance <- map_dfr(
    results, "performance"
  )

  stopifnot(
    nrow(unique_metrics) == 286L,
    nrow(unique_spatial) == 858L,

    !anyDuplicated(
      unique_metrics$unique_palette_id
    ),

    !anyDuplicated(
      unique_spatial[
        c("unique_palette_id", "grid_size")
      ]
    )
  )

  # Reconstruct all parameter configurations

  keys <- c(
    "unique_palette_id",
    "artwork_id",
    "k"
  )

  expanded_metrics <- mapping |>
    left_join(
      unique_metrics,
      by = keys,
      relationship = "many-to-one"
    ) |>
    mutate(
      method = "M05",
      .before = 1
    )

  expanded_spatial <- mapping |>
    left_join(
      unique_spatial,
      by = keys,
      relationship = "many-to-many"
    ) |>
    mutate(
      method = "M05",
      .before = 1
    )

  stopifnot(
    nrow(expanded_metrics) == 1080L,
    nrow(expanded_spatial) == 3240L,

    !anyDuplicated(
      expanded_metrics$experiment_id
    ),

    !anyDuplicated(
      expanded_spatial[
        c("experiment_id", "grid_size")
      ]
    ),

    all(is.finite(
      expanded_metrics$mean_delta_e
    ))
  )

  # Validate diversity metrics against
  # the extraction diagnostics.

  diversity_validation <- expanded_metrics |>
    select(
      experiment_id,
      min_pairwise_delta_e,
      mean_pairwise_delta_e
    ) |>
    inner_join(
      diagnostics |>
        select(
          experiment_id,
          min_pairwise_delta_e,
          mean_pairwise_delta_e
        ),
      by = "experiment_id",
      suffix = c("_eval", "_extract")
    )

  stopifnot(
    nrow(diversity_validation) == 1080L,

    all(abs(
      diversity_validation$min_pairwise_delta_e_eval -
        diversity_validation$min_pairwise_delta_e_extract
    ) < 1e-8),

    all(abs(
      diversity_validation$mean_pairwise_delta_e_eval -
        diversity_validation$mean_pairwise_delta_e_extract
    ) < 1e-8)
  )

  # Common evaluation metrics across profiles

  metric_names <- c(
    "mean_delta_e",
    "balanced_mean_delta_e",
    "minority_mean_delta_e",
    "contrast_mean_delta_e",
    "saliency_mean_delta_e",
    "min_pairwise_delta_e",
    "mean_pairwise_delta_e"
  )

  parameter_summary <- expanded_metrics |>
    group_by(profile, lambda, tau, k) |>
    summarise(
      n_artworks = n(),

      across(
        all_of(metric_names),
        mean
      ),

      n_redundant_palettes =
        sum(min_pairwise_delta_e < 2),

      .groups = "drop"
    )

  spatial_summary <- expanded_spatial |>
    group_by(
      profile, lambda, tau, k, grid_size
    ) |>
    summarise(
      n_artworks = n(),

      mean_regional_max =
        mean(regional_max_error),

      mean_regional_p95 =
        mean(regional_p95_error),

      mean_regional_sd =
        mean(regional_sd_error),

      .groups = "drop"
    )

  stopifnot(
    nrow(parameter_summary) == 120L,
    nrow(spatial_summary) == 360L,
    all(parameter_summary$n_artworks == 9L),
    all(spatial_summary$n_artworks == 9L)
  )

  # Compare against the established M02 baseline

  baseline <- read_csv(
    file.path(
      base,
      "unified_evaluation_M04",
      "unified_metrics.csv"
    ),
    show_col_types = FALSE
  ) |>
    filter(method == "M02") |>
    select(
      artwork_id,
      k,
      all_of(metric_names)
    ) |>
    pivot_longer(
      all_of(metric_names),
      names_to = "metric",
      values_to = "reference_value"
    )

  comparison <- expanded_metrics |>
    select(
      experiment_id,
      artwork_id,
      k,
      profile,
      lambda,
      tau,
      all_of(metric_names)
    ) |>
    pivot_longer(
      all_of(metric_names),
      names_to = "metric",
      values_to = "value"
    ) |>
    left_join(
      baseline,
      by = c("artwork_id", "k", "metric"),
      relationship = "many-to-one"
    ) |>
    mutate(

      direction = if_else(
        metric %in% c(
          "min_pairwise_delta_e",
          "mean_pairwise_delta_e"
        ),
        "maximize",
        "minimize"
      ),

      improvement = if_else(
        direction == "maximize",
        value - reference_value,
        reference_value - value
      ),

      outcome = case_when(
        is.na(improvement) ~ "Undefined",
        improvement > 1e-8 ~ "Improved",
        improvement < -1e-8 ~ "Worse",
        TRUE ~ "Tie"
      )
    )

  comparison_summary <- comparison |>
    group_by(
      profile, lambda, tau, k, metric
    ) |>
    summarise(
      mean_M05 = mean(value),
      mean_M02 = mean(reference_value),
      mean_improvement = mean(improvement),
      improved = sum(outcome == "Improved"),
      worse = sum(outcome == "Worse"),
      ties = sum(outcome == "Tie"),
      undefined = sum(outcome == "Undefined"),
      .groups = "drop"
    )

  stopifnot(
    nrow(comparison) == 7560L,
    nrow(comparison_summary) == 840L
  )

  performance <- tibble(
    configured_workers = workers,

    observed_workers = n_distinct(
      task_performance$worker_pid
    ),

    total_configurations = nrow(design),
    unique_palettes = nrow(unique_design),

    evaluations_reused =
      nrow(design) - nrow(unique_design),

    walltime_seconds = elapsed
  )

  outputs <- list(
    unique_design = unique_design,
    configuration_mapping = mapping,
    unique_metrics = unique_metrics,
    unique_spatial_metrics = unique_spatial,
    unique_standardized_abundance = unique_abundance,
    hybrid_metrics = expanded_metrics,
    hybrid_spatial_metrics = expanded_spatial,
    parameter_summary = parameter_summary,
    spatial_summary = spatial_summary,
    M05_vs_M02_comparison = comparison,
    M05_vs_M02_summary = comparison_summary,
    diversity_validation = diversity_validation,
    task_performance = task_performance,
    parallel_performance = performance
  )

  iwalk(outputs, function(x, name) {

    write_csv(
      x,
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

  cat("\nParallel performance:\n")
  print(performance, width = Inf)

  cat("\nUnique palettes:", nrow(unique_metrics), "\n")

  cat(
    "Evaluated configurations:",
    nrow(expanded_metrics), "\n"
  )

  cat(
    "Spatial evaluations:",
    nrow(expanded_spatial), "\n"
  )

  cat(
    "M05 versus M02 comparisons:",
    nrow(comparison), "\n"
  )

  cat(
    "Diversity regression checks:",
    nrow(diversity_validation), "\n"
  )

  cat("\nHybrid multicriteria evaluation: PASS\n")
}

main()
