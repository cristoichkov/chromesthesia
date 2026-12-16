source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/08_spatial_extraction.R")
source("data-raw/scripts/04_palette_metrics.R")

make_pixels <- function(M) {

  coordinates <- expand.grid(
    x = seq_len(ncol(M)),
    y = seq_len(nrow(M))
  )

  hex <- M[
    cbind(coordinates$y, coordinates$x)
  ]

  rgb <- farver::decode_colour(
    hex,
    to = "rgb"
  )

  lab <- farver::decode_colour(
    hex,
    to = "lab"
  )

  colnames(rgb) <- c("R", "G", "B")
  colnames(lab) <- c("L", "a", "b")

  pixels <- tibble::as_tibble(
    cbind(coordinates, rgb, lab)
  )

  pixels$chroma <- sqrt(
    pixels$a^2 + pixels$b^2
  )

  pixels$hue <- (
    atan2(pixels$b, pixels$a) *
      180 / pi + 360
  ) %% 360

  pixels$hex <- hex

  pixels
}

# Synthetic artwork

M <- matrix("#202020", 64, 64)

M[, 1:16] <- "#D92D1B"

M[9:16, 41:48] <- "#E8C15A"

M[49:56, 49:56] <- "#4976BA"

pixels <- make_pixels(M)

# Test 1: Spatial sampling

training <- sample_spatial_pixels(
  pixels,
  grid_size = 4,
  sample_size = 1024,
  seed = 42
)

stopifnot(
  nrow(training) == 1024L,
  length(unique(training$region_id)) == 16L,
  all(table(training$region_id) == 64L)
)

cat("Spatial sampling: PASS\n")

# Test 2: Regional candidate generation

candidates <- generate_lab_candidates(
  pixels,
  k = 4
)

stopifnot(
  nrow(candidates) == 4L,
  setequal(candidates$hex, unique(pixels$hex))
)

cat("Candidate generation: PASS\n")

# Test 3: Exact palette recovery

result <- extract_spatial_palette(
  pixels,
  k = 4,
  grid_size = 4,
  sample_size = 4096,
  seed = 42
)

print(result$palette, width = Inf)

stopifnot(
  setequal(
    result$palette$hex,
    unique(pixels$hex)
  )
)

metrics <- evaluate_palette(
  pixels,
  result$palette
)

stopifnot(
  metrics$mean_delta_e < 1e-8
)

cat("Exact color recovery: PASS\n")

# Test 4: Restricted palette

restricted <- extract_spatial_palette(
  pixels,
  k = 3,
  grid_size = 4,
  sample_size = 4096,
  seed = 42
)

stopifnot(
  nrow(restricted$palette) == 3L,
  !anyDuplicated(restricted$palette$hex),
  all(diff(
    restricted$objective_history
  ) <= 1e-8)
)

cat("Restricted palette: PASS\n")

# Test 5: Reproducibility

replicate <- extract_spatial_palette(
  pixels,
  k = 4,
  grid_size = 4,
  sample_size = 4096,
  seed = 42
)

stopifnot(
  identical(
    result$palette,
    replicate$palette
  ),
  identical(
    result$objective_history,
    replicate$objective_history
  )
)

cat("Reproducibility: PASS\n")

# Test 6: Abundance validation

observed <- prop.table(table(pixels$hex))

expected <- as.numeric(
  observed[result$palette$hex]
)

stopifnot(
  max(
    abs(
      expected - result$palette$abundance
    )
  ) < 1e-8
)

cat("Abundance validation: PASS\n")

cat("\nOptimization history:\n")
print(result$objective_history)

cat("\nM03 spatial extraction validation: PASS\n")
