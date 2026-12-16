# Chromesthesia
# Spatial and local contrast features
# Version: 0.1.0

compute_local_contrast <- function(pixels) {

  width <- max(pixels$x)
  height <- max(pixels$y)

  stopifnot(
    all(is.finite(as.matrix(pixels[c("L", "a", "b")]))),
    all(pixels$x >= 1),
    all(pixels$y >= 1),
    all(pixels$x == floor(pixels$x)),
    all(pixels$y == floor(pixels$y)),
    nrow(pixels) == width * height,
    !anyDuplicated(pixels[c("x", "y")])
  )

  # Reconstruct CIELAB image matrices

  index <- cbind(pixels$y, pixels$x)

  L <- a <- b <- matrix(
    0,
    nrow = height,
    ncol = width
  )

  L[index] <- pixels$L
  a[index] <- pixels$a
  b[index] <- pixels$b

  contrast <- matrix(0, height, width)
  neighbors <- matrix(0, height, width)

  # Horizontal neighbors

  if (width > 1L) {

    left <- seq_len(width - 1L)
    right <- left + 1L

    horizontal <- sqrt(
      (L[, left, drop = FALSE] -
       L[, right, drop = FALSE])^2 +
      (a[, left, drop = FALSE] -
       a[, right, drop = FALSE])^2 +
      (b[, left, drop = FALSE] -
       b[, right, drop = FALSE])^2
    )

    contrast[, left] <-
      contrast[, left] + horizontal

    contrast[, right] <-
      contrast[, right] + horizontal

    neighbors[, left] <-
      neighbors[, left] + 1

    neighbors[, right] <-
      neighbors[, right] + 1
  }

  # Vertical neighbors

  if (height > 1L) {

    upper <- seq_len(height - 1L)
    lower <- upper + 1L

    vertical <- sqrt(
      (L[upper, , drop = FALSE] -
       L[lower, , drop = FALSE])^2 +
      (a[upper, , drop = FALSE] -
       a[lower, , drop = FALSE])^2 +
      (b[upper, , drop = FALSE] -
       b[lower, , drop = FALSE])^2
    )

    contrast[upper, ] <-
      contrast[upper, ] + vertical

    contrast[lower, ] <-
      contrast[lower, ] + vertical

    neighbors[upper, ] <-
      neighbors[upper, ] + 1

    neighbors[lower, ] <-
      neighbors[lower, ] + 1
  }

  # Mean contrast per available neighbor

  contrast <- contrast / pmax(neighbors, 1)

  result <- contrast[index]

  stopifnot(
    length(result) == nrow(pixels),
    all(is.finite(result)),
    all(result >= 0)
  )

  result
}


assign_spatial_regions <- function(
    pixels,
    grid_size = 8L
) {

  width <- max(pixels$x)
  height <- max(pixels$y)

  stopifnot(
    grid_size >= 1,
    grid_size == floor(grid_size),
    grid_size <= min(width, height)
  )

  region_x <- floor(
    (pixels$x - 1) * grid_size / width
  ) + 1L

  region_y <- floor(
    (pixels$y - 1) * grid_size / height
  ) + 1L

  tibble::tibble(
    region_x = region_x,
    region_y = region_y,
    region_id = paste(
      region_x,
      region_y,
      sep = "_"
    )
  )
}
