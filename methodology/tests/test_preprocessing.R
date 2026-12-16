library(magick)
library(farver)
library(dplyr)

source("data-raw/scripts/01_preprocess.R")

colors <- c(
  red   = "#FF0000",
  green = "#00FF00",
  blue  = "#0000FF",
  white = "#FFFFFF",
  black = "#000000",
  gray  = "#808080"
)

results <- lapply(names(colors), function(name) {

  path <- tempfile(fileext = ".png")

  img <- image_blank(
    width = 32,
    height = 32,
    color = colors[[name]]
  )

  image_write(img, path, format = "png")

  pixels <- preprocess_artwork(
    path,
    size = 32L
  )

  unlink(path)

  expected_rgb <- decode_colour(
    colors[[name]],
    to = "rgb"
  )

  expected_lab <- convert_colour(
    expected_rgb,
    from = "rgb",
    to = "lab"
  )

  observed_rgb <- c(
    mean(pixels$R),
    mean(pixels$G),
    mean(pixels$B)
  )

  observed_lab <- c(
    mean(pixels$L),
    mean(pixels$a),
    mean(pixels$b)
  )

  tibble(
    color = name,
    expected_hex = colors[[name]],
    observed_hex = pixels$hex[1],
    R = observed_rgb[1],
    G = observed_rgb[2],
    B = observed_rgb[3],
    L = observed_lab[1],
    a = observed_lab[2],
    b = observed_lab[3],
    chroma = mean(pixels$chroma),
    rgb_error = max(abs(
      observed_rgb - expected_rgb
    )),
    lab_error = max(abs(
      observed_lab - expected_lab
    ))
  )
})

results <- bind_rows(results)

print(results, n = Inf, width = Inf)

stopifnot(
  all(results$rgb_error < 1),
  all(results$lab_error < 1)
)

cat("\nPreprocessing validation: PASS\n")
