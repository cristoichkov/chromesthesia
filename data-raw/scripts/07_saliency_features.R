# Chromesthesia
# Frequency-tuned inspired chromatic saliency
# Version: 0.1.0
#
# Inspired by Achanta et al. (2009)
# DOI: 10.1109/CVPR.2009.5206596

gaussian_blur_matrix <- function(
    M,
    sigma = 1,
    radius = 2L
) {

  stopifnot(
    is.matrix(M),
    all(is.finite(M)),
    sigma > 0,
    radius >= 1,
    radius == floor(radius)
  )

  offsets <- seq.int(-radius, radius)

  kernel <- exp(
    -(offsets^2) / (2 * sigma^2)
  )

  kernel <- kernel / sum(kernel)

  height <- nrow(M)
  width <- ncol(M)

  horizontal <- matrix(
    0, height, width
  )

  # Horizontal convolution

  for (j in seq_along(offsets)) {

    columns <- pmin(
      width,
      pmax(
        1L,
        seq_len(width) + offsets[j]
      )
    )

    horizontal <- horizontal +
      kernel[j] *
      M[, columns, drop = FALSE]
  }

  # Vertical convolution

  result <- matrix(
    0, height, width
  )

  for (j in seq_along(offsets)) {

    rows <- pmin(
      height,
      pmax(
        1L,
        seq_len(height) + offsets[j]
      )
    )

    result <- result +
      kernel[j] *
      horizontal[rows, , drop = FALSE]
  }

  result
}


compute_saliency_ft <- function(
    pixels,
    sigma = 1,
    radius = 2L
) {

  variables <- c("L", "a", "b")

  X <- as.matrix(pixels[variables])

  width <- max(pixels$x)
  height <- max(pixels$y)

  stopifnot(
    nrow(X) > 0,
    all(is.finite(X)),
    all(is.finite(pixels$x)),
    all(is.finite(pixels$y)),
    all(pixels$x >= 1),
    all(pixels$y >= 1),
    all(pixels$x == floor(pixels$x)),
    all(pixels$y == floor(pixels$y)),
    nrow(pixels) == width * height,
    !anyDuplicated(pixels[c("x", "y")])
  )

  # Spatial coordinates

  index <- cbind(
    pixels$y,
    pixels$x
  )

  # Global chromatic mean

  global_mean <- colMeans(X)

  # Reconstruct and smooth each Lab channel

  smoothed <- vapply(
    seq_along(variables),

    function(j) {

      M <- matrix(
        0,
        nrow = height,
        ncol = width
      )

      M[index] <- X[, j]

      blurred <- gaussian_blur_matrix(
        M,
        sigma = sigma,
        radius = radius
      )

      blurred[index]
    },

    numeric(nrow(X))
  )

  colnames(smoothed) <- variables

  # Frequency-tuned inspired saliency

  differences <- sweep(
    smoothed,
    2,
    global_mean,
    "-"
  )

  saliency <- sqrt(
    rowSums(differences^2)
  )

  # Remove negligible numerical noise

  saliency[saliency < 1e-10] <- 0

  total <- sum(saliency)

  # Normalized weights

  weights <- if (total > 0) {

    saliency / total

  } else {

    rep(0, length(saliency))
  }

  result <- tibble::tibble(
    x = pixels$x,
    y = pixels$y,
    saliency = saliency,
    saliency_weight = weights
  )

  stopifnot(
    nrow(result) == nrow(pixels),
    all(is.finite(result$saliency)),
    all(result$saliency >= 0),
    all(result$saliency_weight >= 0)
  )

  if (total > 0) {

    stopifnot(
      abs(sum(weights) - 1) < 1e-8
    )
  }

  result
}
