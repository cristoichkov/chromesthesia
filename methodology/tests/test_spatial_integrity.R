library(magick)

source("data-raw/scripts/01_preprocess.R")

expected <- matrix(
  c(
    "#FF0000", "#00FF00", "#0000FF",
    "#FFFF00", "#FF00FF", "#00FFFF"
  ),
  nrow = 2,
  ncol = 3,
  byrow = TRUE
)

path <- tempfile(fileext = ".png")

img <- image_read(as.raster(expected))

image_write(img, path, format = "png")

pixels <- preprocess_artwork(
  path,
  size = 3L
)

unlink(path)

expected_hex <- expected[
  cbind(pixels$y, pixels$x)
]

comparison <- data.frame(
  x = pixels$x,
  y = pixels$y,
  expected = expected_hex,
  observed = pixels$hex,
  match = expected_hex == pixels$hex
)

print(comparison)

stopifnot(
  nrow(pixels) == 6L,
  max(pixels$x) == 3L,
  max(pixels$y) == 2L,
  all(comparison$match)
)

# Reconstruct original matrix

reconstructed <- matrix(
  NA_character_,
  nrow = 2,
  ncol = 3
)

reconstructed[
  cbind(pixels$y, pixels$x)
] <- pixels$hex

stopifnot(
  identical(reconstructed, expected)
)

cat("\nSpatial integrity validation: PASS\n")
