# Chromesthesia
# Saliency-weighted palette evaluation
# Version: 0.1.0

evaluate_saliency <- function(
    pixels,
    palette,
    saliency_map,
    threshold1 = 5,
    threshold2 = 10
) {

  variables <- c("L", "a", "b")

  X <- as.matrix(pixels[variables])
  P <- as.matrix(palette[variables])

  stopifnot(
    nrow(X) > 0,
    nrow(P) >= 2,
    all(is.finite(X)),
    all(is.finite(P)),
    nrow(saliency_map) == nrow(pixels),
    all(pixels$x == saliency_map$x),
    all(pixels$y == saliency_map$y),
    all(is.finite(saliency_map$saliency)),
    all(saliency_map$saliency >= 0),
    threshold1 > 0,
    threshold2 >= threshold1
  )

  S <- saliency_map$saliency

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

  total_saliency <- sum(S)

  weighted_metric <- function(x) {

    if (total_saliency == 0) {
      return(NA_real_)
    }

    weighted.mean(x, S)
  }

  # Fraction of saliency in the top 10% of pixels

  n_top <- max(
    1L,
    ceiling(length(S) * 0.10)
  )

  concentration <- if (total_saliency > 0) {

    sum(
      sort(S, decreasing = TRUE)[seq_len(n_top)]
    ) / total_saliency

  } else {

    NA_real_
  }

  tibble::tibble(

    mean_saliency = mean(S),

    sd_saliency = stats::sd(S),

    max_saliency = max(S),

    saliency_concentration_top10 =
      concentration,

    saliency_mean_delta_e =
      weighted_metric(errors),

    saliency_coverage_de5 =
      weighted_metric(errors <= threshold1),

    saliency_coverage_de10 =
      weighted_metric(errors <= threshold2)
  )
}
