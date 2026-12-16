# Chromesthesia
# Balanced and minority color representation
# Version: 0.1.0

evaluate_extended <- function(
    pixels,
    palette,
    bin_width = 10,
    min_fraction = 0.0001,
    minority_threshold = 0.01,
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
    bin_width > 0,
    min_fraction > 0,
    minority_threshold >= min_fraction,
    minority_threshold <= 1,
    threshold1 > 0,
    threshold2 >= threshold1
  )

  # Perceptual distances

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

  # Define color groups

  bins <- floor(X / bin_width)

  groups <- paste(
    bins[, 1],
    bins[, 2],
    bins[, 3],
    sep = "_"
  )

  # Quantify representation per group

  group_metrics <- tibble::tibble(
    group = groups,
    error = errors
  ) |>
    dplyr::group_by(group) |>
    dplyr::summarise(
      n = dplyr::n(),
      mean_error = mean(error),
      coverage1 = mean(error <= threshold1),
      coverage2 = mean(error <= threshold2),
      .groups = "drop"
    ) |>
    dplyr::mutate(
      abundance = n / nrow(X),
      eligible = abundance >= min_fraction,
      minority = eligible &
        abundance <= minority_threshold
    )

  eligible <- group_metrics |>
    dplyr::filter(eligible)

  minority <- group_metrics |>
    dplyr::filter(minority)

  safe_mean <- function(x) {
    if (length(x) == 0L) {
      return(NA_real_)
    }
    mean(x)
  }

  metrics <- tibble::tibble(
    n_color_groups = nrow(group_metrics),
    n_eligible_groups = nrow(eligible),
    n_minority_groups = nrow(minority),

    eligible_pixel_fraction =
      sum(eligible$abundance),

    minority_pixel_fraction =
      sum(minority$abundance),

    balanced_mean_delta_e =
      safe_mean(eligible$mean_error),

    balanced_coverage_de5 =
      safe_mean(eligible$coverage1),

    balanced_coverage_de10 =
      safe_mean(eligible$coverage2),

    minority_mean_delta_e =
      safe_mean(minority$mean_error),

    minority_coverage_de5 =
      safe_mean(minority$coverage1),

    minority_coverage_de10 =
      safe_mean(minority$coverage2)
  )

  list(
    metrics = metrics,
    groups = group_metrics
  )
}
