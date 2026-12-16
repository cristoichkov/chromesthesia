# Chromesthesia
# Multiscale spatial palette evaluation
# Version: 0.1.0

library(dplyr)
library(readr)
library(purrr)

source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/06_spatial_metrics.R")

baseline_dir <- "data-raw/experiments/baseline"
pixel_dir <- "data-raw/experiments/preprocessed"
output_dir <- "data-raw/experiments/spatial_evaluation"

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

# Load configuration

config <- read_csv(
  "methodology/config/spatial_evaluation.csv",
  col_types = cols(.default = col_character())
)

parameters <- setNames(
  config$value,
  config$parameter
)

grid_sizes <- as.integer(
  strsplit(
    parameters[["grid_sizes"]],
    ";"
  )[[1]]
)

stopifnot(
  parameters[["connectivity"]] == "4",
  parameters[["contrast_space"]] == "lab",
  parameters[["contrast_distance"]] == "cie76",
  parameters[["representation_distance"]] == "cie2000",
  as.numeric(parameters[["coverage_threshold_1"]]) == 5,
  as.numeric(parameters[["coverage_threshold_2"]]) == 10
)

# Load experimental palettes

colors <- read_csv(
  file.path(baseline_dir, "baseline_colors.csv"),
  show_col_types = FALSE
)

baseline_metrics <- read_csv(
  "data-raw/experiments/evaluation/baseline_metrics.csv",
  show_col_types = FALSE
)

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
  nrow(design) == 54L,
  length(artwork_ids) == 9L,
  !anyDuplicated(design$experiment_id)
)

# Evaluate each artwork

evaluations <- map(
  artwork_ids,
  function(id) {

    message("\nArtwork: ", id)

    pixels <- readRDS(
      file.path(
        pixel_dir,
        paste0(id, ".rds")
      )
    )

    # Compute local contrast once per artwork

    contrast <- compute_local_contrast(pixels)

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
          !anyDuplicated(palette$hex)
        )

        evaluation <- evaluate_spatial(
          pixels = pixels,
          palette = palette,
          grid_sizes = grid_sizes,
          region_quantile = as.numeric(
            parameters[["region_quantile"]]
          ),
          threshold1 = as.numeric(
            parameters[["coverage_threshold_1"]]
          ),
          threshold2 = as.numeric(
            parameters[["coverage_threshold_2"]]
          ),
          local_contrast = contrast
        )

        add_metadata <- function(x) {

          x |>
            mutate(
              experiment_id =
                experiment$experiment_id,
              artwork_id = id,
              method = experiment$method,
              color_space = experiment$color_space,
              k = experiment$k,
              .before = 1
            )
        }

        list(
          spatial = add_metadata(
            evaluation$spatial_metrics
          ),
          contrast = add_metadata(
            evaluation$contrast_metrics
          ),
          regions = add_metadata(
            evaluation$regions
          )
        )
      }
    )
  }
)

# Consolidate results

evaluations <- do.call(c, evaluations)

spatial <- map_dfr(evaluations, "spatial")
contrast <- map_dfr(evaluations, "contrast")
regions <- map_dfr(evaluations, "regions")

# Validate experimental dimensions

stopifnot(
  nrow(spatial) ==
    nrow(design) * length(grid_sizes),

  nrow(contrast) == nrow(design),

  nrow(regions) ==
    nrow(design) * sum(grid_sizes^2),

  all(spatial$n_regions ==
      spatial$grid_size^2),

  !anyDuplicated(
    spatial[c("experiment_id", "grid_size")]
  ),

  !anyDuplicated(contrast$experiment_id),

  all(spatial$regional_max_error >=
      spatial$regional_p95_error),

  all(regions$coverage1 >= 0),
  all(regions$coverage2 <= 1),
  all(regions$coverage1 <= regions$coverage2)
)

# Verify consistency with the original global error

validation <- regions |>
  group_by(experiment_id, grid_size) |>
  summarise(
    total_pixels = sum(n_pixels),
    reconstructed_global_error =
      weighted.mean(mean_error, n_pixels),
    .groups = "drop"
  ) |>
  left_join(
    baseline_metrics |>
      select(experiment_id, mean_delta_e),
    by = "experiment_id"
  ) |>
  mutate(
    absolute_difference = abs(
      reconstructed_global_error - mean_delta_e
    )
  )

stopifnot(
  nrow(validation) == nrow(spatial),
  all(is.finite(validation$absolute_difference)),
  all(validation$absolute_difference < 1e-8)
)

# Spatial summary

spatial_summary <- spatial |>
  group_by(method, k, grid_size) |>
  summarise(
    n_artworks = n(),

    mean_regional_sd =
      mean(regional_sd_error),

    mean_regional_p95 =
      mean(regional_p95_error),

    mean_regional_max =
      mean(regional_max_error),

    mean_min_coverage_de5 =
      mean(regional_min_coverage_de5),

    mean_min_coverage_de10 =
      mean(regional_min_coverage_de10),

    .groups = "drop"
  )

# Contrast summary

safe_mean <- function(x) {
  if (all(is.na(x))) return(NA_real_)
  mean(x, na.rm = TRUE)
}

contrast_summary <- contrast |>
  group_by(method, k) |>
  summarise(
    n_artworks = n(),

    n_artworks_with_contrast =
      sum(!is.na(contrast_mean_delta_e)),

    mean_contrast_error =
      safe_mean(contrast_mean_delta_e),

    mean_contrast_coverage_de5 =
      safe_mean(contrast_coverage_de5),

    mean_contrast_coverage_de10 =
      safe_mean(contrast_coverage_de10),

    .groups = "drop"
  )

# Save results

outputs <- list(
  spatial_metrics = spatial,
  contrast_metrics = contrast,
  region_metrics = regions,
  spatial_summary = spatial_summary,
  contrast_summary = contrast_summary,
  spatial_validation = validation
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

cat("\nSpatial summary:\n")
print(spatial_summary, n = Inf, width = Inf)

cat("\nContrast summary:\n")
print(contrast_summary, n = Inf, width = Inf)

cat("\nSpatial evaluations:", nrow(spatial), "\n")
cat("Contrast evaluations:", nrow(contrast), "\n")
cat("Regional records:", nrow(regions), "\n")

cat(
  "Maximum global error discrepancy:",
  max(validation$absolute_difference),
  "\n"
)

cat("Spatial evaluation: PASS\n")
