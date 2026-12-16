# Chromesthesia
# Quantitative artwork characterization
# Version: 0.1.0

shannon_entropy <- function(groups) {

  if (length(groups) == 0L) {
    return(NA_real_)
  }

  p <- as.numeric(prop.table(table(groups)))

  -sum(p * log2(p))
}


quantify_artwork <- function(
    pixels,
    lab_bin_width = 10,
    hue_bins = 12L,
    achromatic_threshold = 5,
    edge_threshold = 10
) {

  required <- c(
    "x", "y", "L", "a", "b",
    "chroma", "hue"
  )

  stopifnot(
    all(required %in% names(pixels)),
    nrow(pixels) > 0L,
    all(is.finite(as.matrix(pixels[required])))
  )

  # 1. CIELAB quantization

  color_groups <- paste(
    floor(pixels$L / lab_bin_width),
    floor(pixels$a / lab_bin_width),
    floor(pixels$b / lab_bin_width),
    sep = "_"
  )

  proportions <- prop.table(
    table(color_groups)
  )

  color_dominance <- max(proportions)

  color_entropy <- shannon_entropy(
    color_groups
  )

  # 2. Chromatic and achromatic pixels

  achromatic <- pixels$chroma <
    achromatic_threshold

  achromatic_fraction <- mean(achromatic)

  chromatic <- pixels[!achromatic, ]

  # 3. Circular hue diversity

  hue_groups <- floor(
    (chromatic$hue %% 360) /
      (360 / hue_bins)
  )

  hue_diversity <- if (
    length(hue_groups) > 0L
  ) {

    shannon_entropy(hue_groups) /
      log2(hue_bins)

  } else {

    NA_real_
  }

  # 4. Reconstruct spatial matrices

  width <- max(pixels$x)
  height <- max(pixels$y)

  stopifnot(
    nrow(pixels) == width * height,
    !anyDuplicated(pixels[c("x", "y")]),
    width > 1L,
    height > 1L
  )

  index <- order(pixels$y, pixels$x)

  L <- matrix(
    pixels$L[index],
    nrow = height,
    ncol = width,
    byrow = TRUE
  )

  a <- matrix(
    pixels$a[index],
    nrow = height,
    ncol = width,
    byrow = TRUE
  )

  b <- matrix(
    pixels$b[index],
    nrow = height,
    ncol = width,
    byrow = TRUE
  )

  # 5. Horizontal Delta E 76

  delta_x <- sqrt(
    (L[, -1] - L[, -width])^2 +
    (a[, -1] - a[, -width])^2 +
    (b[, -1] - b[, -width])^2
  )

  # 6. Vertical Delta E 76

  delta_y <- sqrt(
    (L[-1, ] - L[-height, ])^2 +
    (a[-1, ] - a[-height, ])^2 +
    (b[-1, ] - b[-height, ])^2
  )

  adjacent_delta <- c(delta_x, delta_y)

  # 7. Spatial contrast

  local_contrast <- mean(adjacent_delta)

  edge_density <- mean(
    adjacent_delta >= edge_threshold
  )

  # 8. Return artwork-level features

  tibble::tibble(
    color_dominance = color_dominance,
    color_entropy = color_entropy,
    hue_diversity = hue_diversity,
    mean_chroma = mean(pixels$chroma),
    chroma_sd = sd(pixels$chroma),
    lightness_mean = mean(pixels$L),
    lightness_sd = sd(pixels$L),
    achromatic_fraction = achromatic_fraction,
    edge_density = edge_density,
    spatial_entropy = NA_real_,
    local_contrast = local_contrast,
    saliency_concentration = NA_real_,
    background_fraction = NA_real_
  )
}
