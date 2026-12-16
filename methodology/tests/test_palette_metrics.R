source("data-raw/scripts/04_palette_metrics.R")

colors <- c("#FF0000", "#00FF00", "#0000FF")

lab <- farver::decode_colour(
  colors,
  to = "lab"
)

colnames(lab) <- c("L", "a", "b")

palette <- tibble::as_tibble(lab)

palette$hex <- colors

palette$chroma <- sqrt(
  palette$a^2 + palette$b^2
)

pixels <- palette[
  rep(1:3, times = c(15, 10, 5)),
]

# Exact representation

complete <- evaluate_palette(
  pixels,
  palette
)

print(complete, width = Inf)

stopifnot(
  complete$mean_delta_e < 1e-8,
  complete$p95_delta_e < 1e-8,
  complete$coverage_de5 == 1,
  complete$coverage_de10 == 1,
  complete$min_pairwise_delta_e > 0
)

cat("Complete palette: PASS\n")

# Incomplete representation

incomplete <- evaluate_palette(
  pixels,
  palette[1:2, ]
)

print(incomplete, width = Inf)

stopifnot(
  incomplete$mean_delta_e > 0,
  incomplete$p95_delta_e > 0,
  isTRUE(all.equal(
    incomplete$coverage_de5,
    25 / 30
  ))
)

cat("Incomplete palette: PASS\n")
cat("Palette metrics validation: PASS\n")
