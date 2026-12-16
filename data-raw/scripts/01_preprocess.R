# Chromesthesia
# Spatial and perceptual image preprocessing
# Version: 0.1.0

preprocess_artwork <- function(path, size = 512L) {

  stopifnot(file.exists(path))

  img <- magick::image_read(path)[1]

  img <- magick::image_convert(
    img,
    colorspace = "sRGB"
  )

  img <- magick::image_resize(
    img,
    geometry = paste0(size, "x", size),
    filter = "Lanczos"
  )

  pixels <- magick::image_data(
    img,
    channels = "rgb"
  )

  width <- dim(pixels)[2]
  height <- dim(pixels)[3]

  rgb <- t(matrix(
    as.integer(pixels),
    nrow = 3L
  ))

  colnames(rgb) <- c("R", "G", "B")

  lab <- farver::convert_colour(
    rgb,
    from = "rgb",
    to = "lab"
  )

  colnames(lab) <- c("L", "a", "b")

  coordinates <- expand.grid(
    x = seq_len(width),
    y = seq_len(height)
  )

  result <- tibble::as_tibble(
    cbind(coordinates, rgb, lab)
  )

  result$chroma <- sqrt(
    result$a^2 + result$b^2
  )

  result$hue <- (
    atan2(result$b, result$a) *
      180 / pi + 360
  ) %% 360

  result$hex <- farver::encode_colour(
    rgb,
    from = "rgb"
  )

  stopifnot(
    nrow(result) == width * height,
    all(is.finite(lab))
  )

  return(result)
}
