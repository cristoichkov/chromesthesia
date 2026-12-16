# Chromesthesia
# Pilot dataset preprocessing

library(readr)
library(dplyr)

source("data-raw/scripts/01_preprocess.R")

artwork <- read_csv(
  "data-raw/metadata/artwork.csv",
  show_col_types = FALSE
) |>
  filter(review_status == "accepted_pilot")

output_dir <- "data-raw/experiments/preprocessed"

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

for (i in seq_len(nrow(artwork))) {

  id <- artwork$artwork_id[i]

  message("Processing: ", id)

  pixels <- preprocess_artwork(
    artwork$file_path[i],
    size = 512L
  )

  saveRDS(
    pixels,
    file.path(output_dir, paste0(id, ".rds")),
    compress = "gzip"
  )

  message(
    "Pixels: ", nrow(pixels),
    " | Variables: ", ncol(pixels)
  )
}

cat("\nPreprocessing completed.\n")
