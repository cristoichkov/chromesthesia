source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/07_saliency_metrics.R")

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
  matrix("#404040", 64, 64)
)

uniform_map <- compute_saliency_ft(uniform)

stopifnot(
  all(uniform_map$saliency == 0),
  all(uniform_map$saliency_weight == 0)
)

cat("Uniform image: PASS\n")

# Test 2: Minority chromatic accent

image <- matrix("#202020", 64, 64)

image[25:40, 25:40] <- "#FF0000"

pixels <- make_pixels(image)

saliency <- compute_saliency_ft(pixels)

red <- pixels$hex == "#FF0000"

background <- pixels$hex == "#202020"

red_saliency <- mean(
  saliency$saliency[red]
)

background_saliency <- mean(
  saliency$saliency[background]
)

stopifnot(
  red_saliency > background_saliency,
  abs(sum(saliency$saliency_weight) - 1) < 1e-8
)

cat("Minority chromatic accent: PASS\n")

cat("\nRed mean saliency:", red_saliency)
cat("\nBackground mean saliency:", background_saliency)

cat(
  "\nRed pixel fraction:",
  mean(red)
)

cat(
  "\nRed saliency fraction:",
  sum(saliency$saliency_weight[red]),
  "\n"
)

# Test 3: Exact palette representation

complete_palette <- pixels[
  match(
    c("#202020", "#FF0000"),
    pixels$hex
  ),
]

complete <- evaluate_saliency(
  pixels,
  complete_palette,
  saliency
)

print(complete, width = Inf)

stopifnot(
  complete$saliency_mean_delta_e < 1e-8,
  abs(complete$saliency_coverage_de5 - 1) < 1e-8
)

cat("Exact representation: PASS\n")

# Test 4: Omission of the salient color

incomplete_palette <- make_pixels(
  matrix(
    c("#202020", "#FFFFFF"),
    nrow = 1
  )
)

incomplete <- evaluate_saliency(
  pixels,
  incomplete_palette,
  saliency
)

print(incomplete, width = Inf)

stopifnot(
  incomplete$saliency_mean_delta_e > 0,
  incomplete$saliency_coverage_de5 < 1,
  incomplete$saliency_mean_delta_e >
    complete$saliency_mean_delta_e
)

cat("Salient color omission: PASS\n")

# Test 5: Coordinate ordering invariance

set.seed(42)

order <- sample.int(nrow(pixels))

shuffled <- pixels[order, ]

shuffled_map <- compute_saliency_ft(
  shuffled
)

stopifnot(
  isTRUE(all.equal(
    shuffled_map$saliency,
    saliency$saliency[order]
  ))
)

cat("Coordinate ordering: PASS\n")

cat("\nSaliency metrics validation: PASS\n")
