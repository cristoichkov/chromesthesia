library(dplyr)
library(readr)

source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/07_saliency_metrics.R")
source("data-raw/scripts/08_spatial_extraction.R")
source("data-raw/scripts/10_saliency_extraction.R")

# Load real artwork

id <- "pink_floyd_dark_side_of_the_moon_01"

pixels <- readRDS(
  file.path(
    "data-raw/experiments/preprocessed",
    paste0(id, ".rds")
  )
)

saliency <- readRDS(
  file.path(
    "data-raw/experiments/saliency_maps",
    paste0(id, ".rds")
  )
)

candidate_data <- read_csv(
  paste0(
    "data-raw/experiments/spatial_extraction/",
    "spatial_candidates.csv"
  ),
  show_col_types = FALSE
)

candidates <- candidate_data |>
  filter(
    artwork_id == id,
    k == 8,
    method == "M03"
  ) |>
  arrange(hex)

reference <- read_csv(
  paste0(
    "data-raw/experiments/spatial_extraction/",
    "spatial_colors.csv"
  ),
  show_col_types = FALSE
) |>
  filter(
    artwork_id == id,
    k == 8,
    method == "M03"
  ) |>
  arrange(selection_order)

# Test 1: Candidate integrity

stopifnot(
  nrow(candidates) >= 8L,
  !anyDuplicated(candidates$hex),
  all(candidates$hex %in% pixels$hex)
)

cat("Candidate integrity: PASS\n")

# Test 2: Reproduce M03

training <- sample_spatial_pixels(
  pixels,
  grid_size = 4,
  sample_size = 50000,
  seed = 42
)

counts <- table(training$region_id)

regional_weights <- 1 / (
  length(counts) *
  as.numeric(counts[training$region_id])
)

regional_result <- select_weighted_candidates(
  training = training,
  candidates = candidates,
  weights = regional_weights,
  k = 8
)

stopifnot(
  identical(
    regional_result$palette$hex,
    reference$hex
  ),

  isTRUE(all.equal(
    regional_result$objective_history,
    reference$training_objective,
    tolerance = 1e-8
  ))
)

cat("M03 reference reproduction: PASS\n")

# Test 3: Saliency-based extraction

result <- extract_saliency_palette(
  pixels = pixels,
  candidates = candidates,
  saliency_map = saliency,
  k = 8,
  grid_size = 4,
  sample_size = 50000,
  seed = 42
)

print(result$palette, width = Inf)

stopifnot(
  nrow(result$palette) == 8L,
  !anyDuplicated(result$palette$hex),
  all(result$palette$hex %in% candidates$hex),
  all(diff(result$objective_history) <= 1e-8),
  !result$fallback_used
)

cat("Saliency-based selection: PASS\n")

# Test 4: Reproducibility

repeated <- extract_saliency_palette(
  pixels = pixels,
  candidates = candidates,
  saliency_map = saliency,
  k = 8,
  grid_size = 4,
  sample_size = 50000,
  seed = 42
)

stopifnot(
  identical(result$palette, repeated$palette),
  identical(
    result$objective_history,
    repeated$objective_history
  )
)

cat("Reproducibility: PASS\n")

# Test 5: Zero-saliency fallback

zero_map <- saliency

zero_map$saliency <- 0
zero_map$saliency_weight <- 0

fallback <- extract_saliency_palette(
  pixels = pixels,
  candidates = candidates,
  saliency_map = zero_map,
  k = 8,
  grid_size = 4,
  sample_size = 50000,
  seed = 42
)

stopifnot(
  fallback$fallback_used,

  identical(
    fallback$palette$hex[
      order(fallback$palette$selection_order)
    ],
    reference$hex
  )
)

cat("Zero-saliency fallback: PASS\n")

# Test 6: Weight diagnostics

stopifnot(
  result$effective_sample_size > 0,
  result$effective_sample_size <=
    result$n_training + 1e-8,

  result$max_training_weight > 0,
  result$max_training_weight <= 1
)

cat("Weight diagnostics: PASS\n")

# Preliminary evaluation

M03_metrics <- evaluate_saliency(
  pixels,
  reference,
  saliency
)

M04_metrics <- evaluate_saliency(
  pixels,
  result$palette,
  saliency
)

comparison <- bind_rows(
  M03 = M03_metrics,
  M04 = M04_metrics,
  .id = "method"
)

cat("\nFirst saliency comparison:\n")

print(comparison, width = Inf)

cat("\nM04 optimization history:\n")
print(result$objective_history)

cat("\nTraining pixels:", result$n_training)

cat(
  "\nEffective sample size:",
  result$effective_sample_size
)

cat(
  "\nMaximum training weight:",
  result$max_training_weight
)

cat("\n\nM04 saliency extraction validation: PASS\n")
