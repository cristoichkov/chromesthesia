# Chromesthesia
# Unified experimental evaluation
# Version: 0.2.0

library(dplyr)
library(tidyr)
library(readr)
library(purrr)
library(future)
library(furrr)

source("data-raw/scripts/00_parallel.R")

source("data-raw/scripts/09_evaluation_engine.R")

pixel_dir <- "data-raw/experiments/preprocessed"
map_dir <- "data-raw/experiments/saliency_maps"
output_dir <- Sys.getenv(
  "CHROMESTHESIA_EVAL_DIR",
  "data-raw/experiments/unified_evaluation"
)

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

# Load configurations

chromatic_config <- read_evaluation_config(
  "methodology/config/palette_evaluation.csv"
)

spatial_config <- read_evaluation_config(
  "methodology/config/spatial_evaluation.csv"
)

saliency_config <- read_evaluation_config(
  "methodology/config/saliency_evaluation.csv"
)

grid_sizes <- as.integer(
  strsplit(
    spatial_config[["grid_sizes"]],
    ";"
  )[[1]]
)

stopifnot(
  spatial_config[["connectivity"]] == "4",
  spatial_config[["contrast_space"]] == "lab",
  spatial_config[["contrast_distance"]] == "cie76",
  spatial_config[["representation_distance"]] == "cie2000",
  saliency_config[["saliency_method"]] == "FT_LAB",
  saliency_config[["boundary_condition"]] == "replicate",
  saliency_config[["normalization"]] == "sum"
)

# Load registered palettes

colors <- load_registered_palettes()

design <- colors |>
  distinct(
    experiment_id,
    artwork_id,
    method,
    color_space,
    k
  )

artwork_ids <- unique(design$artwork_id)

stopifnot(
  !anyDuplicated(design$experiment_id),
  !anyDuplicated(
    design[c("artwork_id", "method", "k")]
  )
)

# Verify complete experimental design

expected <- crossing(
  artwork_id = artwork_ids,
  method = unique(design$method),
  k = unique(design$k)
)

stopifnot(
  nrow(anti_join(
    expected,
    design,
    by = c("artwork_id", "method", "k")
  )) == 0L
)

# Evaluate each artwork

workers <- configure_parallel(length(artwork_ids))

evaluation_start <- Sys.time()

evaluations <- future_map(
  artwork_ids,
  function(id) {

    message("\nArtwork: ", id)

    pixels <- readRDS(
      file.path(
        pixel_dir,
        paste0(id, ".rds")
      )
    )

    local_contrast <- compute_local_contrast(
      pixels
    )

    # Recompute saliency from current configuration

    saliency <- compute_saliency_ft(
      pixels,
      sigma = as.numeric(
        saliency_config[["gaussian_sigma"]]
      ),
      radius = as.integer(
        saliency_config[["gaussian_radius"]]
      )
    )

    experiments <- design |>
      filter(artwork_id == id)

    map(
      seq_len(nrow(experiments)),
      function(i) {

        experiment <- experiments[i, ]

        message(
          "  ", experiment$method,
          " | k = ", experiment$k
        )

        palette <- colors |>
          filter(
            experiment_id ==
              experiment$experiment_id
          ) |>
          arrange(position)

        stopifnot(
          nrow(palette) == experiment$k,
          all(palette$hex %in% pixels$hex)
        )

        result <- evaluate_all_dimensions(
          pixels = pixels,
          palette = palette,
          saliency_map = saliency,
          local_contrast = local_contrast,
          chromatic_config = chromatic_config,
          spatial_config = spatial_config,
          saliency_config = saliency_config
        )

        map(
          result,
          function(x) {

            bind_cols(
              experiment[
                rep(1L, nrow(x)),
              ],
              x
            )
          }
        )
      }
    )
  },
  .options = furrr_options(
    seed = 42,
    scheduling = Inf
  )
)

evaluation_seconds <- as.numeric(
  difftime(
    Sys.time(),
    evaluation_start,
    units = "secs"
  )
)

shutdown_parallel()

cat("Evaluation walltime:", evaluation_seconds, "seconds\n")

evaluations <- do.call(c, evaluations)

# Consolidate results

metrics <- map_dfr(evaluations, "metrics")
spatial <- map_dfr(evaluations, "spatial")
regions <- map_dfr(evaluations, "regions")
groups <- map_dfr(evaluations, "groups")
abundance <- map_dfr(evaluations, "abundance")

# Validate dimensions

stopifnot(
  nrow(metrics) == nrow(design),
  !anyDuplicated(metrics$experiment_id),

  nrow(spatial) ==
    nrow(design) * length(grid_sizes),

  nrow(regions) ==
    nrow(design) * sum(grid_sizes^2),

  nrow(abundance) == sum(design$k),

  !anyDuplicated(
    abundance[c("experiment_id", "hex")]
  )
)

abundance_validation <- abundance |>
  group_by(experiment_id) |>
  summarise(
    abundance_sum = sum(abundance_de00),
    .groups = "drop"
  )

stopifnot(
  all(
    abs(abundance_validation$abundance_sum - 1) <
      1e-8
  )
)

# Regression against previous evaluations

check_reference <- function(
    current,
    path,
    keys
) {

  reference <- read_csv(
    path,
    show_col_types = FALSE
  )

  stopifnot(
    !anyDuplicated(reference[keys]),
    !anyDuplicated(current[keys])
  )

  variables <- intersect(
    names(reference),
    names(current)
  )

  variables <- setdiff(
    variables,
    keys
  )

  variables <- variables[
    vapply(
      reference[variables],
      is.numeric,
      logical(1)
    )
  ]

  stopifnot(length(variables) > 0)

  current_matched <- reference |>
    select(all_of(keys)) |>
    left_join(
      current,
      by = keys
    )

  stopifnot(
    nrow(current_matched) ==
      nrow(reference)
  )

  checks <- map_dfr(
    variables,
    function(variable) {

      observed <- current_matched[[variable]]
      expected <- reference[[variable]]

      passed <- isTRUE(
        all.equal(
          observed,
          expected,
          tolerance = 1e-8
        )
      )

      differences <- abs(
        observed - expected
      )

      tibble(
        reference = basename(path),
        metric = variable,
        n_records = length(expected),
        max_difference = if (
          all(is.na(differences))
        ) NA_real_ else max(
          differences,
          na.rm = TRUE
        ),
        passed = passed
      )
    }
  )

  stopifnot(all(checks$passed))

  message(
    "Reference agreement: ",
    basename(path),
    " PASS"
  )

  checks
}

reference_paths <- c(
  "data-raw/experiments/evaluation/baseline_metrics.csv",
  "data-raw/experiments/extended_evaluation/extended_metrics.csv",
  "data-raw/experiments/spatial_evaluation/contrast_metrics.csv",
  "data-raw/experiments/saliency_evaluation/saliency_metrics.csv"
)

regression <- map_dfr(
  reference_paths,
  function(path) {

    check_reference(
      metrics,
      path,
      keys = "experiment_id"
    )
  }
)

regression <- bind_rows(
  regression,
  check_reference(
    spatial,
    paste0(
      "data-raw/experiments/spatial_evaluation/",
      "spatial_metrics.csv"
    ),
    keys = c(
      "experiment_id",
      "grid_size"
    )
  )
)

# Summary of the seven evaluation dimensions

safe_mean <- function(x) {

  if (all(is.na(x))) {
    return(NA_real_)
  }

  mean(x, na.rm = TRUE)
}

benchmark_summary <- metrics |>
  group_by(method, k) |>
  summarise(
    n_artworks = n(),

    global_error =
      safe_mean(mean_delta_e),

    min_palette_distance =
      safe_mean(min_pairwise_delta_e),

    mean_palette_distance =
      safe_mean(mean_pairwise_delta_e),

    balanced_error =
      safe_mean(balanced_mean_delta_e),

    minority_error =
      safe_mean(minority_mean_delta_e),

    contrast_error =
      safe_mean(contrast_mean_delta_e),

    saliency_error =
      safe_mean(saliency_mean_delta_e),

    global_coverage_de5 =
      safe_mean(coverage_de5),

    minority_coverage_de5 =
      safe_mean(minority_coverage_de5),

    saliency_coverage_de5 =
      safe_mean(saliency_coverage_de5),

    .groups = "drop"
  )

spatial_summary <- spatial |>
  group_by(method, k, grid_size) |>
  summarise(
    n_artworks = n(),

    mean_regional_p95 =
      mean(regional_p95_error),

    mean_regional_max =
      mean(regional_max_error),

    mean_regional_sd =
      mean(regional_sd_error),

    mean_min_coverage_de5 =
      mean(regional_min_coverage_de5),

    .groups = "drop"
  )

# Paired comparisons against M02

error_variables <- c(
  "mean_delta_e",
  "balanced_mean_delta_e",
  "minority_mean_delta_e",
  "contrast_mean_delta_e",
  "saliency_mean_delta_e"
)

long_metrics <- metrics |>
  select(
    artwork_id,
    method,
    k,
    all_of(error_variables)
  ) |>
  pivot_longer(
    all_of(error_variables),
    names_to = "metric",
    values_to = "error"
  )

reference_M02 <- long_metrics |>
  filter(method == "M02") |>
  select(
    artwork_id,
    k,
    metric,
    reference_error = error
  )

paired_comparison <- long_metrics |>
  filter(method != "M02") |>
  left_join(
    reference_M02,
    by = c("artwork_id", "k", "metric")
  ) |>
  mutate(
    difference = reference_error - error,

    improvement_pct = if_else(
      reference_error > 0,
      100 * difference / reference_error,
      NA_real_
    ),

    outcome = case_when(
      is.na(difference) ~ "Undefined",
      difference > 1e-8 ~ "Improved",
      difference < -1e-8 ~ "Worse",
      TRUE ~ "Tie"
    )
  )

paired_summary <- paired_comparison |>
  group_by(method, k, metric) |>
  summarise(
    improved = sum(outcome == "Improved"),
    worse = sum(outcome == "Worse"),
    ties = sum(outcome == "Tie"),
    undefined = sum(outcome == "Undefined"),

    mean_improvement_pct =
      safe_mean(improvement_pct),

    .groups = "drop"
  )

# Export

outputs <- list(
  experimental_design = design,
  unified_metrics = metrics,
  unified_spatial_metrics = spatial,
  unified_region_metrics = regions,
  unified_group_metrics = groups,
  standardized_abundance = abundance,
  benchmark_summary = benchmark_summary,
  spatial_summary = spatial_summary,
  paired_comparison = paired_comparison,
  paired_summary = paired_summary,
  regression_validation = regression,

  parallel_performance = tibble(
    allocated_cpus = as.integer(
      Sys.getenv("SLURM_CPUS_PER_TASK", "1")
    ),
    configured_workers = workers,
    n_artworks = length(artwork_ids),
    n_experiments = nrow(design),
    walltime_seconds = evaluation_seconds
  )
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

cat("\nUnified benchmark summary:\n")
print(benchmark_summary, n = Inf, width = Inf)

cat("\nPaired comparison summary:\n")
print(paired_summary, n = Inf, width = Inf)

cat("\nEvaluated palettes:", nrow(metrics), "\n")
cat("Spatial evaluations:", nrow(spatial), "\n")
cat("Regional records:", nrow(regions), "\n")
cat("Standardized colors:", nrow(abundance), "\n")
cat("Regression checks:", nrow(regression), "\n")

cat("Unified benchmark: PASS\n")
