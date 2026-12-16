source("data-raw/scripts/02_image_features.R")

# Uniform achromatic image

uniform <- expand.grid(
  x = 1:10,
  y = 1:10
)

uniform$L <- 50
uniform$a <- 0
uniform$b <- 0
uniform$chroma <- 0
uniform$hue <- 0

result <- quantify_artwork(uniform)

stopifnot(
  result$color_dominance == 1,
  result$color_entropy == 0,
  result$achromatic_fraction == 1,
  result$lightness_sd == 0,
  result$local_contrast == 0,
  result$edge_density == 0,
  is.na(result$hue_diversity)
)

cat("Uniform image: PASS\n")

# Black and white binary image

binary <- uniform

binary$L <- ifelse(
  binary$x <= 5,
  0,
  100
)

result <- quantify_artwork(binary)

stopifnot(
  result$color_dominance == 0.5,
  result$color_entropy == 1,
  result$achromatic_fraction == 1,
  result$lightness_mean == 50,
  isTRUE(all.equal(
    result$edge_density,
    10 / 180
  )),
  isTRUE(all.equal(
    result$local_contrast,
    1000 / 180
  ))
)

cat("Binary image: PASS\n")
cat("All feature validation tests passed.\n")
