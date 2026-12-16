# Chromesthesia
# Controlled comparison of M04 against M03
# Version: 0.1.0

library(dplyr)
library(tidyr)
library(readr)

input_dir <- Sys.getenv(
  "CHROMESTHESIA_EVAL_DIR",
  "data-raw/experiments/unified_evaluation"
)

metrics <- read_csv(
  file.path(input_dir, "unified_metrics.csv"),
  show_col_types = FALSE
)

spatial <- read_csv(
  file.path(input_dir, "unified_spatial_metrics.csv"),
  show_col_types = FALSE
)

variables <- c(
  "mean_delta_e",
  "min_pairwise_delta_e",
  "mean_pairwise_delta_e",
  "balanced_mean_delta_e",
  "minority_mean_delta_e",
  "contrast_mean_delta_e",
  "saliency_mean_delta_e"
)

chromatic <- metrics |>
  filter(method %in% c("M03", "M04")) |>
  select(
    artwork_id, method, k,
    all_of(variables)
  ) |>
  pivot_longer(
    all_of(variables),
    names_to = "metric",
    values_to = "value"
  ) |>
  mutate(grid_size = 0L)

regional <- spatial |>
  filter(method %in% c("M03", "M04")) |>
  select(
    artwork_id, method, k,
    grid_size,
    regional_max_error,
    regional_p95_error
  ) |>
  pivot_longer(
    ends_with("_error"),
    names_to = "metric",
    values_to = "value"
  )

comparison <- bind_rows(
  chromatic,
  regional
) |>
  pivot_wider(
    names_from = method,
    values_from = value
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
      M04 - M03,
      M03 - M04
    ),

    improvement_pct = if_else(
      M03 > 0,
      100 * improvement / M03,
      NA_real_
    ),

    outcome = case_when(
      is.na(improvement) ~ "Undefined",
      improvement > 1e-8 ~ "Improved",
      improvement < -1e-8 ~ "Worse",
      TRUE ~ "Tie"
    )
  )

stopifnot(
  nrow(comparison) == 351L,
  !anyDuplicated(
    comparison[c(
      "artwork_id", "k",
      "metric", "grid_size"
    )]
  ),
  all(is.finite(comparison$M03)),
  all(is.finite(comparison$M04))
)

summary <- comparison |>
  group_by(k, metric, grid_size, direction) |>
  summarise(
    n_artworks = n(),
    mean_M03 = mean(M03),
    mean_M04 = mean(M04),
    mean_improvement = mean(improvement),

    mean_improvement_pct = if (
      all(is.na(improvement_pct))
    ) NA_real_ else mean(
      improvement_pct,
      na.rm = TRUE
    ),

    improved = sum(outcome == "Improved"),
    worse = sum(outcome == "Worse"),
    ties = sum(outcome == "Tie"),
    undefined = sum(outcome == "Undefined"),

    .groups = "drop"
  )

stopifnot(all(summary$n_artworks == 9L))

write_csv(
  comparison,
  file.path(input_dir, "M04_vs_M03_comparison.csv")
)

write_csv(
  summary,
  file.path(input_dir, "M04_vs_M03_summary.csv")
)

cat("\nM04 versus M03:\n")
print(summary, n = Inf, width = Inf)

cat("\nControlled comparisons:", nrow(comparison), "\n")
cat("Saliency comparative evaluation: PASS\n")
