# Chromesthesia
# Extended palette evaluation
# Version: 0.1.0

library(dplyr)
library(readr)
library(purrr)

source("data-raw/scripts/05_extended_metrics.R")

baseline_dir <- "data-raw/experiments/baseline"
pixel_dir <- "data-raw/experiments/preprocessed"
output_dir <- "data-raw/experiments/extended_evaluation"

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

# Load configuration

config <- read_csv(
  "methodology/config/palette_evaluation.csv",
  show_col_types = FALSE
)

parameters <- setNames(
  as.numeric(config$value),
  config$parameter
)

# Load experimental palettes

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

stopifnot(
  nrow(design) == 54L,
  !anyDuplicated(design$experiment_id)
)

# Evaluate each experimental palette

evaluations <- map(
  seq_len(nrow(design)),
  function(i) {

    experiment <- design[i, ]

    message(
      "[", i, "/", nrow(design), "] ",
      experiment$experiment_id
    )

    pixels <- readRDS(
      file.path(
        pixel_dir,
        paste0(experiment$artwork_id, ".rds")
      )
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

    evaluation <- evaluate_extended(
      pixels = pixels,
      palette = palette,
      bin_width = parameters[["lab_bin_width"]],
      min_fraction = parameters[["min_group_fraction"]],
      minority_threshold = parameters[["minority_threshold"]],
      threshold1 = parameters[["coverage_threshold_1"]],
      threshold2 = parameters[["coverage_threshold_2"]]
    )

    metrics <- bind_cols(
      experiment,
      evaluation$metrics
    )

    groups <- evaluation$groups |>
      mutate(
        experiment_id = experiment$experiment_id,
        artwork_id = experiment$artwork_id,
        method = experiment$method,
        k = experiment$k,
        .before = 1
      )

    list(
      metrics = metrics,
      groups = groups
    )
  }
)

# Consolidate results

metrics <- map_dfr(evaluations, "metrics")

groups <- map_dfr(evaluations, "groups")

# Validate results

stopifnot(
  nrow(metrics) == 54L,
  !anyDuplicated(metrics$experiment_id),
  all(metrics$n_minority_groups <=
      metrics$n_eligible_groups),
  all(metrics$n_eligible_groups <=
      metrics$n_color_groups),
  all(metrics$minority_pixel_fraction <=
      metrics$eligible_pixel_fraction),
  all(metrics$eligible_pixel_fraction <= 1 + 1e-8)
)

# Validate color group abundances

group_validation <- groups |>
  group_by(experiment_id) |>
  summarise(
    abundance_sum = sum(abundance),
    .groups = "drop"
  )

stopifnot(
  nrow(group_validation) == 54L,
  all(abs(group_validation$abundance_sum - 1) < 1e-8)
)

# Save detailed results

write_csv(
  metrics,
  file.path(output_dir, "extended_metrics.csv")
)

write_csv(
  groups,
  file.path(output_dir, "color_group_metrics.csv")
)

# Experimental summary

safe_mean <- function(x) {
  if (all(is.na(x))) {
    return(NA_real_)
  }
  mean(x, na.rm = TRUE)
}

summary <- metrics |>
  group_by(method, k) |>
  summarise(
    n_artworks = n(),
    n_artworks_with_minority =
      sum(n_minority_groups > 0),
    mean_balanced_error =
      safe_mean(balanced_mean_delta_e),
    mean_minority_error =
      safe_mean(minority_mean_delta_e),
    mean_balanced_coverage_de5 =
      safe_mean(balanced_coverage_de5),
    mean_balanced_coverage_de10 =
      safe_mean(balanced_coverage_de10),
    mean_minority_coverage_de5 =
      safe_mean(minority_coverage_de5),
    mean_minority_coverage_de10 =
      safe_mean(minority_coverage_de10),
    .groups = "drop"
  )

write_csv(
  summary,
  file.path(output_dir, "extended_summary.csv")
)

print(summary, n = Inf, width = Inf)

cat("\nEvaluated palettes:", nrow(metrics), "\n")
cat("Color group records:", nrow(groups), "\n")
cat("Extended evaluation: PASS\n")
