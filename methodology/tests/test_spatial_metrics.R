source("data-raw/scripts/04_palette_metrics.R")
source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/06_spatial_metrics.R")

make_pixels <- function(hex_matrix) {

  coordinates <- expand.grid(
    x = seq_len(ncol(hex_matrix)),
    y = seq_len(nrow(hex_matrix))
  )

  hex <- hex_matrix[
    cbind(coordinates$y, coordinates$x)
  ]

  lab <- farver::decode_colour(
    hex,
    to = "lab"
  )

  colnames(lab) <- c("L", "a", "b")

  result <- tibble::as_tibble(
    cbind(coordinates, lab)
  )

  result$hex <- hex

  result$chroma <- sqrt(
    result$a^2 + result$b^2
  )

  result
}

# Test 1: Uniform image

uniform <- make_pixels(
  matrix("#202020", 32, 32)
)

stopifnot(
  all(compute_local_contrast(uniform) == 0)
)

cat("Uniform image: PASS\n")

# Test 2: Two homogeneous regions

binary <- matrix("#000000", 32, 32)
binary[, 17:32] <- "#FFFFFF"

binary_pixels <- make_pixels(binary)

contrast <- compute_local_contrast(
  binary_pixels
)

stopifnot(
  sum(contrast > 0) == 64,
  all(contrast[
    binary_pixels$x %in% c(16, 17)
  ] > 0)
)

cat("Boundary detection: PASS\n")

# Test 3: Same colors, different spatial distributions

A <- matrix("#202020", 32, 32)
B <- matrix("#202020", 32, 32)

# Fixed white region

A[25:32, 25:32] <- "#FFFFFF"
B[25:32, 25:32] <- "#FFFFFF"

# Concentrated red region: 64 pixels

A[1:8, 1:8] <- "#FF0000"

# Dispersed red pixels: same count

candidate <- which(B == "#202020")

set.seed(42)

B[sample(candidate, 64)] <- "#FF0000"

pixels_A <- make_pixels(A)
pixels_B <- make_pixels(B)

stopifnot(
  identical(
    table(pixels_A$hex),
    table(pixels_B$hex)
  )
)

palette <- pixels_A[
  match(
    c("#202020", "#FFFFFF"),
    pixels_A$hex
  ),
]

global_A <- evaluate_palette(
  pixels_A, palette
)

global_B <- evaluate_palette(
  pixels_B, palette
)

stopifnot(
  isTRUE(all.equal(
    global_A$mean_delta_e,
    global_B$mean_delta_e
  ))
)

spatial_A <- evaluate_spatial(
  pixels_A,
  palette,
  grid_sizes = c(4L, 8L)
)

spatial_B <- evaluate_spatial(
  pixels_B,
  palette,
  grid_sizes = c(4L, 8L)
)

stopifnot(
  all(
    spatial_A$spatial_metrics$regional_max_error >
    spatial_B$spatial_metrics$regional_max_error
  )
)

cat("\nImage A: concentrated\n")
print(spatial_A$spatial_metrics, width = Inf)
print(spatial_A$contrast_metrics, width = Inf)

cat("\nImage B: dispersed\n")
print(spatial_B$spatial_metrics, width = Inf)
print(spatial_B$contrast_metrics, width = Inf)

# Test 4: Exact palette representation

complete_palette <- pixels_A[
  match(
    c("#202020", "#FFFFFF", "#FF0000"),
    pixels_A$hex
  ),
]

complete <- evaluate_spatial(
  pixels_A,
  complete_palette
)

stopifnot(
  all(
    complete$spatial_metrics$regional_max_error <
      1e-8
  ),
  complete$contrast_metrics$contrast_mean_delta_e <
    1e-8
)

cat("\nExact representation: PASS\n")

# Test 5: Coordinate ordering invariance

set.seed(42)

shuffled <- pixels_A[
  sample.int(nrow(pixels_A)),
]

stopifnot(
  isTRUE(all.equal(
    compute_local_contrast(shuffled),
    compute_local_contrast(pixels_A)[
      match(
        paste(shuffled$x, shuffled$y),
        paste(pixels_A$x, pixels_A$y)
      )
    ]
  ))
)

cat("Coordinate ordering: PASS\n")
cat("Spatial metrics validation: PASS\n")
