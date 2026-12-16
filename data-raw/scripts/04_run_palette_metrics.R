# Chromesthesia
# Baseline perceptual evaluation

library(dplyr)
library(readr)
library(purrr)

source("data-raw/scripts/04_palette_metrics.R")

baseline_dir <- "data-raw/experiments/baseline"
pixel_dir <- "data-raw/experiments/preprocessed"
output_dir <- "data-raw/experiments/evaluation"

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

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

results <- map_dfr(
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

    metrics <- evaluate_palette(
      pixels,
      palette
    )

    bind_cols(experiment, metrics)
  }
)

stopifnot(
  nrow(results) == nrow(design),
  nrow(results) == 54L,
  !anyDuplicated(results$experiment_id),
  all(results$coverage_de5 >= 0),
  all(results$coverage_de10 <= 1),
  all(
    results$coverage_de5 <=
      results$coverage_de10
  )
)

write_csv(
  results,
  file.path(output_dir, "baseline_metrics.csv")
)

summary <- results |>
  group_by(method, k) |>
  summarise(
    mean_error = mean(mean_delta_e),
    mean_p95 = mean(p95_delta_e),
    mean_coverage_de5 = mean(coverage_de5),
    mean_coverage_de10 = mean(coverage_de10),
    mean_min_distance =
      mean(min_pairwise_delta_e),
    mean_palette_distance =
      mean(mean_pairwise_delta_e),
    .groups = "drop"
  )

write_csv(
  summary,
  file.path(output_dir, "baseline_summary.csv")
)

print(summary, n = Inf, width = Inf)

cat("\nEvaluated palettes:", nrow(results), "\n")
cat("Evaluation: PASS\n")
