# Chromesthesia
# Baseline palette extraction experiment
# Version: 0.1.0

library(dplyr)
library(readr)
library(purrr)
library(tidyr)

source("data-raw/scripts/03_baseline_methods.R")

metadata_dir <- "data-raw/metadata"
input_dir <- "data-raw/experiments/preprocessed"
output_dir <- "data-raw/experiments/baseline"

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

# Load artwork metadata

artwork <- read_csv(
  file.path(metadata_dir, "artwork.csv"),
  show_col_types = FALSE
) |>
  filter(review_status == "accepted_pilot")

# Load experimental configuration

config <- read_csv(
  "methodology/config/palette_extraction.csv",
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

# Define baseline methods

methods <- tibble(
  method = c("M01", "M02"),
  color_space = c("rgb", "lab")
)

# Build experimental design

design <- crossing(
  artwork_id = artwork$artwork_id,
  method = methods$method,
  k = palette_sizes
) |>
  left_join(methods, by = "method") |>
  mutate(
    experiment_id = paste(
      artwork_id,
      method,
      paste0("k", k),
      sep = "_"
    )
  )

stopifnot(
  nrow(design) == 54L,
  !anyDuplicated(design$experiment_id)
)

write_csv(
  design,
  file.path(output_dir, "experimental_design.csv")
)

# Execute experiment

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
        input_dir,
        paste0(experiment$artwork_id, ".rds")
      )
    )

    elapsed <- system.time({

      palette <- extract_baseline(
        pixels,
        k = experiment$k,
        color_space = experiment$color_space,
        seed = as.integer(parameters[["seed"]]),
        sample_size = as.integer(
          parameters[["sample_size"]]
        ),
        nstart = as.integer(parameters[["nstart"]]),
        iter_max = as.integer(parameters[["iter_max"]])
      )

    })

    result <- palette |>
      mutate(
        experiment_id = experiment$experiment_id,
        artwork_id = experiment$artwork_id,
        method = experiment$method,
        color_space = experiment$color_space,
        k = experiment$k,
        elapsed_seconds = unname(elapsed["elapsed"]),
        .before = 1
      )

    write_csv(
      result,
      file.path(
        output_dir,
        paste0(experiment$experiment_id, ".csv")
      )
    )

    result
  }
)

# Validate experiment

validation <- results |>
  group_by(experiment_id) |>
  summarise(
    expected_colors = first(k),
    observed_colors = n(),
    unique_colors = n_distinct(hex),
    abundance_sum = sum(abundance),
    .groups = "drop"
  )

stopifnot(
  nrow(validation) == 54L,
  nrow(results) == 450L,
  all(validation$expected_colors ==
      validation$observed_colors),
  all(validation$expected_colors ==
      validation$unique_colors),
  all(abs(validation$abundance_sum - 1) < 1e-8)
)

write_csv(
  results,
  file.path(output_dir, "baseline_colors.csv")
)

write_csv(
  validation,
  file.path(output_dir, "baseline_validation.csv")
)

cat("\nExperimental palettes:", nrow(validation), "\n")
cat("Total colors:", nrow(results), "\n")
cat("Experiment validation: PASS\n")
