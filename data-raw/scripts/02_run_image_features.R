# Chromesthesia
# Pilot artwork characterization

library(readr)
library(dplyr)
library(purrr)

source("data-raw/scripts/02_image_features.R")

artwork <- read_csv(
  "data-raw/metadata/artwork.csv",
  show_col_types = FALSE
) |>
  filter(review_status == "accepted_pilot")

config <- read_csv(
  "methodology/config/image_features.csv",
  show_col_types = FALSE
)

parameters <- setNames(
  config$value,
  config$parameter
)

input_dir <- "data-raw/experiments/preprocessed"

stopifnot(nrow(artwork) > 0L)

results <- map_dfr(
  artwork$artwork_id,
  function(id) {

    message("Characterizing: ", id)

    path <- file.path(
      input_dir,
      paste0(id, ".rds")
    )

    stopifnot(file.exists(path))

    pixels <- readRDS(path)

    stopifnot(
      max(pixels$x, pixels$y) ==
        parameters[["image_size"]]
    )

    features <- quantify_artwork(
      pixels,
      lab_bin_width =
        parameters[["lab_bin_width"]],
      hue_bins =
        parameters[["hue_bins"]],
      achromatic_threshold =
        parameters[["achromatic_threshold"]],
      edge_threshold =
        parameters[["edge_threshold"]]
    )

    features |>
      mutate(
        artwork_id = id,
        .before = 1
      )
  }
)

stopifnot(
  nrow(results) == nrow(artwork),
  !anyDuplicated(results$artwork_id)
)

write_csv(
  results,
  "data-raw/metadata/artwork_features.csv"
)

print(results, n = Inf, width = Inf)

cat("\nCharacterized artwork:", nrow(results), "\n")
