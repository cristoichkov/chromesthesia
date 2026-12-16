source("data-raw/scripts/04_palette_metrics.R")
source("data-raw/scripts/05_extended_metrics.R")

hex <- c(
  "#202020",
  "#FF0000",
  "#00FF00",
  "#0000FF"
)

lab <- farver::decode_colour(
  hex,
  to = "lab"
)

colnames(lab) <- c("L", "a", "b")

palette <- tibble::as_tibble(lab)

palette$hex <- hex

palette$chroma <- sqrt(
  palette$a^2 + palette$b^2
)

pixels <- palette[
  rep(1:4, times = c(9400, 400, 100, 100)),
]

# Complete palette

complete <- evaluate_extended(
  pixels,
  palette
)

print(complete$metrics, width = Inf)

stopifnot(
  complete$metrics$n_eligible_groups == 4,
  complete$metrics$n_minority_groups == 2,
  complete$metrics$balanced_mean_delta_e < 1e-8,
  complete$metrics$minority_mean_delta_e < 1e-8,
  complete$metrics$minority_coverage_de5 == 1
)

cat("Complete palette: PASS\n")

# Palette without minority colors

incomplete <- evaluate_extended(
  pixels,
  palette[1:2, ]
)

global <- evaluate_palette(
  pixels,
  palette[1:2, ]
)

print(incomplete$metrics, width = Inf)

stopifnot(
  incomplete$metrics$minority_mean_delta_e > 0,
  incomplete$metrics$minority_coverage_de5 == 0,
  incomplete$metrics$balanced_mean_delta_e >
    global$mean_delta_e
)

cat("\nGlobal error:", global$mean_delta_e)
cat("\nBalanced error:",
    incomplete$metrics$balanced_mean_delta_e)
cat("\nMinority error:",
    incomplete$metrics$minority_mean_delta_e)

cat("\nExtended metrics validation: PASS\n")
