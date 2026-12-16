# Chromesthesia
# Perceptual palette evaluation
# Version: 0.1.0

evaluate_palette <- function(pixels, palette) {

  variables <- c("L", "a", "b")

  X <- as.matrix(pixels[variables])
  P <- as.matrix(palette[variables])

  stopifnot(
    nrow(X) > 0L,
    nrow(P) >= 2L,
    all(is.finite(X)),
    all(is.finite(P))
  )

  # Pixel-to-palette perceptual distances

  distances <- farver::compare_colour(
    X,
    P,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  nearest <- max.col(
    -distances,
    ties.method = "first"
  )

  errors <- distances[
    cbind(seq_len(nrow(X)), nearest)
  ]

  # Pairwise perceptual distances

  pairwise <- farver::compare_colour(
    P,
    P,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  pairwise <- pairwise[
    upper.tri(pairwise)
  ]

  # Palette-level metrics

  tibble::tibble(
    mean_delta_e = mean(errors),
    median_delta_e = median(errors),
    p95_delta_e = unname(
      quantile(errors, 0.95)
    ),
    max_delta_e = max(errors),
    min_pairwise_delta_e = min(pairwise),
    mean_pairwise_delta_e = mean(pairwise),
    coverage_de5 = mean(errors <= 5),
    coverage_de10 = mean(errors <= 10),
    lightness_range = diff(range(palette$L)),
    chroma_range = diff(range(palette$chroma))
  )
}
