# Chromesthesia
# Chromatic saliency evaluation
# Version: 0.1.0

library(dplyr)
library(readr)
library(purrr)

source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/07_saliency_metrics.R")

baseline_dir <- "data-raw/experiments/baseline"
pixel_dir <- "data-raw/experiments/preprocessed"
map_dir <- "data-raw/experiments/saliency_maps"
output_dir <- "data-raw/experiments/saliency_evaluation"

dir.create(
  map_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

# Load configuration

config <- read_csv(
  "methodology/config/saliency_evaluation.csv",
  col_types = cols(.default = col_character())
)

parameters <- setNames(
  config$value,
  config$parameter
)

stopifnot(
  parameters[["saliency_method"]] == "FT_LAB",
  parameters[["color_space"]] == "lab",
  parameters[["boundary_condition"]] == "replicate",
  parameters[["normalization"]] == "sum",
  as.numeric(parameters[["coverage_threshold_1"]]) == 5,
  as.numeric(parameters[["coverage_threshold_2"]]) == 10
)

# Load baseline palettes

colors <- read_csv(
  file.path(baseline_dir, "baseline_colors.csv"),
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
  length(artwork_ids) == 9L,
  nrow(design) == 54L,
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

    # Compute saliency once per artwork

    saliency_map <- compute_saliency_ft(
      pixels,
      sigma = as.numeric(
        parameters[["gaussian_sigma"]]
      ),
      radius = as.integer(
        parameters[["gaussian_radius"]]
      )
    )

    stopifnot(
      nrow(saliency_map) == nrow(pixels),
      identical(saliency_map$x, pixels$x),
      identical(saliency_map$y, pixels$y)
    )

    saveRDS(
      saliency_map,
      file.path(
        map_dir,
        paste0(id, ".rds")
      ),
      compress = "gzip"
    )

    # Artwork-level characterization

    S <- saliency_map$saliency

    total <- sum(S)

    n_top <- max(
      1L,
      ceiling(length(S) * 0.10)
    )

    concentration <- if (total > 0) {

      sum(
        sort(S, decreasing = TRUE)[seq_len(n_top)]
      ) / total

    } else {

      NA_real_
    }

    artwork_metrics <- tibble(
      artwork_id = id,
      n_pixels = nrow(pixels),
      mean_saliency = mean(S),
      sd_saliency = sd(S),
      max_saliency = max(S),
      saliency_concentration_top10 = concentration,
      saliency_weight_sum =
        sum(saliency_map$saliency_weight)
    )

    # Evaluate existing palettes

    experiments <- design |>
      filter(artwork_id == id)

    palette_metrics <- map_dfr(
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

        metrics <- evaluate_saliency(
          pixels = pixels,
          palette = palette,
          saliency_map = saliency_map,
          threshold1 = as.numeric(
            parameters[["coverage_threshold_1"]]
          ),
          threshold2 = as.numeric(
            parameters[["coverage_threshold_2"]]
          )
        )

        bind_cols(
          experiment,
          metrics
        )
      }
    )

    list(
      artwork = artwork_metrics,
      palettes = palette_metrics
    )
  }
)

# Consolidate results

artwork <- map_dfr(evaluations, "artwork")
metrics <- map_dfr(evaluations, "palettes")

# Structural validation

stopifnot(
  nrow(artwork) == 9L,
  nrow(metrics) == 54L,
  !anyDuplicated(artwork$artwork_id),
  !anyDuplicated(metrics$experiment_id)
)

# Validate saliency normalization

nonuniform <- artwork$mean_saliency > 0

stopifnot(
  all(
    abs(
      artwork$saliency_weight_sum[nonuniform] - 1
    ) < 1e-8
  ),
  all(
    artwork$saliency_weight_sum[!nonuniform] == 0
  )
)

# Validate coverage

valid <- !is.na(metrics$saliency_mean_delta_e)

stopifnot(
  all(metrics$saliency_mean_delta_e[valid] >= 0),
  all(metrics$saliency_coverage_de5[valid] >= 0),
  all(metrics$saliency_coverage_de10[valid] <= 1 + 1e-8),
  all(
    metrics$saliency_coverage_de5[valid] <=
    metrics$saliency_coverage_de10[valid] + 1e-8
  )
)

# Validate artwork-level invariance

invariance <- metrics |>
  group_by(artwork_id) |>
  summarise(
    n_mean = n_distinct(mean_saliency),
    n_sd = n_distinct(sd_saliency),
    n_max = n_distinct(max_saliency),
    n_concentration = n_distinct(
      saliency_concentration_top10
    ),
    .groups = "drop"
  )

stopifnot(
  all(invariance$n_mean == 1),
  all(invariance$n_sd == 1),
  all(invariance$n_max == 1),
  all(invariance$n_concentration == 1)
)

# Experimental summary

safe_mean <- function(x) {
  if (all(is.na(x))) return(NA_real_)
  mean(x, na.rm = TRUE)
}

summary <- metrics |>
  group_by(method, k) |>
  summarise(
    n_artworks = n(),

    n_artworks_with_saliency =
      sum(!is.na(saliency_mean_delta_e)),

    mean_saliency_error =
      safe_mean(saliency_mean_delta_e),

    mean_saliency_coverage_de5 =
      safe_mean(saliency_coverage_de5),

    mean_saliency_coverage_de10 =
      safe_mean(saliency_coverage_de10),

    .groups = "drop"
  )

# Export results

write_csv(
  artwork,
  file.path(output_dir, "artwork_saliency.csv")
)

write_csv(
  metrics,
  file.path(output_dir, "saliency_metrics.csv")
)

write_csv(
  summary,
  file.path(output_dir, "saliency_summary.csv")
)

cat("\nArtwork saliency characterization:\n")
print(artwork, n = Inf, width = Inf)

cat("\nSaliency evaluation summary:\n")
print(summary, n = Inf, width = Inf)

cat("\nArtwork maps:", nrow(artwork), "\n")
cat("Evaluated palettes:", nrow(metrics), "\n")
cat("Saliency evaluation: PASS\n")

