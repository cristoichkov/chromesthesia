source("data-raw/scripts/09_evaluation_engine.R")

# Load configurations

chromatic_config <- read_evaluation_config(
  "methodology/config/palette_evaluation.csv"
)

spatial_config <- read_evaluation_config(
  "methodology/config/spatial_evaluation.csv"
)

saliency_config <- read_evaluation_config(
  "methodology/config/saliency_evaluation.csv"
)

# Test 1: Experimental registry

colors <- load_registered_palettes()

design <- colors |>
  dplyr::distinct(
    experiment_id,
    artwork_id,
    method,
    k
  )

registry <- readr::read_csv(
  "methodology/config/extraction_registry.csv",
  show_col_types = FALSE
) |>
  dplyr::filter(enabled)

artwork <- readr::read_csv(
  "data-raw/metadata/artwork.csv",
  show_col_types = FALSE
) |>
  dplyr::filter(review_status == "accepted_pilot")

expected <- tidyr::crossing(
  artwork_id = artwork$artwork_id,
  method = registry$method,
  k = c(5, 8, 12)
)

keys <- c("artwork_id", "method", "k")

stopifnot(
  nrow(design) == nrow(expected),
  !anyDuplicated(design[keys]),
  !anyDuplicated(design$experiment_id),
  nrow(colors) == sum(expected$k),
  nrow(dplyr::anti_join(
    expected, design, by = keys
  )) == 0L,
  nrow(dplyr::anti_join(
    design, expected, by = keys
  )) == 0L
)

cat("Experimental registry: PASS\n")

# Test 2: Real artwork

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

contrast <- compute_local_contrast(pixels)

# Test 3: Unified evaluation of M02

palette <- colors |>
  dplyr::filter(
    artwork_id == id,
    method == "M02",
    k == 8
  ) |>
  dplyr::arrange(position)

result <- evaluate_all_dimensions(
  pixels = pixels,
  palette = palette,
  saliency_map = saliency,
  local_contrast = contrast,
  chromatic_config = chromatic_config,
  spatial_config = spatial_config,
  saliency_config = saliency_config
)

stopifnot(
  nrow(result$metrics) == 1L,
  nrow(result$spatial) == 3L,
  nrow(result$regions) == 336L,
  nrow(result$abundance) == 8L
)

cat("Unified evaluation: PASS\n")

# Test 4: Agreement with previous benchmark

experiment <- unique(
  palette$experiment_id
)

reference_files <- c(
  "data-raw/experiments/evaluation/baseline_metrics.csv",
  "data-raw/experiments/extended_evaluation/extended_metrics.csv",
  "data-raw/experiments/spatial_evaluation/contrast_metrics.csv",
  "data-raw/experiments/saliency_evaluation/saliency_metrics.csv"
)

for (path in reference_files) {

  reference <- readr::read_csv(
    path,
    show_col_types = FALSE
  ) |>
    dplyr::filter(
      experiment_id == experiment
    )

  stopifnot(nrow(reference) == 1L)

  variables <- intersect(
    names(result$metrics),
    names(reference)
  )

  stopifnot(length(variables) > 0L)

  for (variable in variables) {

    stopifnot(
      isTRUE(all.equal(
        result$metrics[[variable]],
        reference[[variable]],
        tolerance = 1e-8
      ))
    )
  }

  cat(
    "Reference agreement:",
    basename(path),
    "PASS\n"
  )
}

# Test 5: Spatial reference agreement

reference_spatial <- readr::read_csv(
  "data-raw/experiments/spatial_evaluation/spatial_metrics.csv",
  show_col_types = FALSE
) |>
  dplyr::filter(
    experiment_id == experiment
  ) |>
  dplyr::arrange(grid_size)

current_spatial <- result$spatial |>
  dplyr::arrange(grid_size)

stopifnot(
  nrow(reference_spatial) ==
    nrow(current_spatial)
)

for (variable in names(current_spatial)) {

  stopifnot(
    isTRUE(all.equal(
      current_spatial[[variable]],
      reference_spatial[[variable]],
      tolerance = 1e-8
    ))
  )
}

cat("Spatial reference agreement: PASS\n")

# Test 6: First unified M03 evaluation

palette_M03 <- colors |>
  dplyr::filter(
    artwork_id == id,
    method == "M03",
    k == 8
  ) |>
  dplyr::arrange(position)

result_M03 <- evaluate_all_dimensions(
  pixels = pixels,
  palette = palette_M03,
  saliency_map = saliency,
  local_contrast = contrast,
  chromatic_config = chromatic_config,
  spatial_config = spatial_config,
  saliency_config = saliency_config
)

variables <- c(
  "mean_delta_e",
  "min_pairwise_delta_e",
  "balanced_mean_delta_e",
  "minority_mean_delta_e",
  "contrast_mean_delta_e",
  "saliency_mean_delta_e"
)

comparison <- dplyr::bind_rows(
  M02 = result$metrics,
  M03 = result_M03$metrics,
  .id = "method"
) |>
  dplyr::select(
    method,
    dplyr::all_of(variables)
  )

cat("\nFirst M02 versus M03 comparison:\n")

print(comparison, width = Inf)

cat("\nSpatial evaluation M02:\n")
print(result$spatial, width = Inf)

cat("\nSpatial evaluation M03:\n")
print(result_M03$spatial, width = Inf)

cat("\nStandardized M03 abundance:\n")
print(result_M03$abundance)

cat("\nUnified evaluation engine: PASS\n")
