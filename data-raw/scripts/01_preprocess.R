# Chromesthesia
# Spatial and perceptual image preprocessing
# Version: 0.4.0

preprocess_artwork <- function(path, size = 512L) {

  stopifnot(file.exists(path))

  # Read and standardize image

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

  # Extract bitmap

  bitmap <- magick::image_data(
    img,
    channels = "rgb"
  )

  width <- dim(bitmap)[2]
  height <- dim(bitmap)[3]

  stopifnot(dim(bitmap)[1] == 3L)

  # Generate explicit coordinates

  coordinates <- expand.grid(
    x = seq_len(width),
    y = seq_len(height)
  )

  # Extract each channel independently

  red <- bitmap[1, , , drop = TRUE]
  green <- bitmap[2, , , drop = TRUE]
  blue <- bitmap[3, , , drop = TRUE]

  rgb <- cbind(
    R = as.integer(red),
    G = as.integer(green),
    B = as.integer(blue)
  )

  # Convert RGB to CIELAB

  lab <- farver::convert_colour(
    rgb,
    from = "rgb",
    to = "lab"
  )

  colnames(lab) <- c("L", "a", "b")

  # Assemble pixel-level data

  result <- tibble::as_tibble(
    cbind(coordinates, rgb, lab)
  )

  # Calculate chroma

  result$chroma <- sqrt(
    result$a^2 + result$b^2
  )

  # Calculate hue angle

  result$hue <- (
    atan2(result$b, result$a) *
      180 / pi + 360
  ) %% 360

  # Encode hexadecimal colors

  result$hex <- farver::encode_colour(
    rgb,
    from = "rgb"
  )

  # Validate output

  stopifnot(
    nrow(result) == width * height,
    ncol(result) == 11L,
    all(is.finite(lab)),
    all(rgb >= 0 & rgb <= 255),
    !anyDuplicated(result[c("x", "y")])
  )

  return(result)
}
