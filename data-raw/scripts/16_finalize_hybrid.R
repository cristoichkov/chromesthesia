# Chromesthesia
# Fixed Hybrid pilot configuration
# Version: 0.1.0

library(dplyr)
library(readr)
library(tidyr)

base <- "data-raw/experiments"

output_dir <- file.path(
  base, "hybrid_selected"
)

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

config <- read_csv(
  "methodology/config/hybrid_selected.csv",
  col_types = cols(.default = col_character())
)

parameters <- setNames(
  config$value,
  config$parameter
)

ranking <- read_csv(
  file.path(
    base,
    "hybrid_pareto",
    "global_pareto.csv"
  ),
  show_col_types = FALSE
)

selected <- ranking |>
  filter(pareto_hybrid) |>
  arrange(
    mean_regret,
    max_regret,
    profile,
    lambda
  ) |>
  slice_head(n = 1)

stopifnot(
  selected$profile ==
    parameters[["profile"]],

  selected$lambda ==
    as.numeric(parameters[["lambda"]]),

  selected$tau ==
    as.numeric(parameters[["tau"]])
)

colors <- read_csv(
  file.path(
    base,
    "hybrid_extraction",
    "hybrid_colors.csv"
  ),
  show_col_types = FALSE
)

selected_colors <- colors |>
  filter(
    profile == selected$profile,
    lambda == selected$lambda,
    tau == selected$tau
  ) |>
  rename(
    source_experiment_id = experiment_id
  ) |>
  mutate(
    experiment_id = paste0(
      artwork_id,
      "_M05_k",
      k
    ),
    method = "M05",
    .before = 1
  )

design <- selected_colors |>
  distinct(
    experiment_id,
    source_experiment_id,
    artwork_id,
    method,
    color_space,
    k,
    profile,
    lambda,
    tau
  )

validation <- selected_colors |>
  group_by(experiment_id, artwork_id, k) |>
  summarise(
    n_colors = n(),
    n_unique_colors = n_distinct(hex),
    abundance_sum = sum(abundance),
    .groups = "drop"
  )

stopifnot(
  nrow(design) == 27L,
  nrow(selected_colors) == 225L,
  nrow(validation) == 27L,

  !anyDuplicated(design$experiment_id),

  all(validation$n_colors ==
        validation$k),

  all(validation$n_unique_colors ==
        validation$k),

  all(abs(
    validation$abundance_sum - 1
  ) < 1e-8)
)

write_csv(
  selected,
  file.path(
    output_dir,
    "selected_configuration.csv"
  )
)

write_csv(
  design,
  file.path(
    output_dir,
    "experimental_design.csv"
  )
)

write_csv(
  selected_colors,
  file.path(
    output_dir,
    "hybrid_colors.csv"
  )
)

write_csv(
  validation,
  file.path(
    output_dir,
    "palette_validation.csv"
  )
)

cat("\nSelected Hybrid configuration:\n")
print(selected, width = Inf)

cat("\nPalette validation:\n")
print(validation, n = Inf)

cat("\nSelected palettes:", nrow(design), "\n")
cat("Selected colors:", nrow(selected_colors), "\n")

cat("\nFixed Hybrid configuration: PASS\n")
