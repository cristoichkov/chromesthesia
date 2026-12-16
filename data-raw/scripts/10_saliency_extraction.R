# Chromesthesia
# M04: Saliency-weighted Candidate Selection
# Version: 0.1.0

select_weighted_candidates <- function(
    training,
    candidates,
    weights,
    k
) {

  variables <- c("L", "a", "b")

  X <- as.matrix(training[variables])
  C <- as.matrix(candidates[variables])

  stopifnot(
    nrow(X) > 0,
    nrow(C) >= k,
    k >= 2,
    k == floor(k),
    !anyDuplicated(candidates$hex),
    all(is.finite(X)),
    all(is.finite(C)),
    length(weights) == nrow(X),
    all(is.finite(weights)),
    all(weights >= 0),
    sum(weights) > 0
  )

  weights <- weights / sum(weights)

  distances <- farver::compare_colour(
    X,
    C,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  selected <- integer(0)

  current_error <- rep(
    Inf,
    nrow(training)
  )

  objective_history <- numeric(k)

  for (step in seq_len(k)) {

    available <- setdiff(
      seq_len(nrow(candidates)),
      selected
    )

    scores <- vapply(
      available,

      function(j) {

        sum(
          weights *
            pmin(
              current_error,
              distances[, j]
            )
        )
      },

      numeric(1)
    )

    best <- available[which.min(scores)]

    selected <- c(selected, best)

    current_error <- pmin(
      current_error,
      distances[, best]
    )

    objective_history[step] <- sum(
      weights * current_error
    )
  }

  stopifnot(
    length(selected) == k,
    !anyDuplicated(selected),
    all(diff(objective_history) <= 1e-8)
  )

  palette <- candidates[selected, ]

  palette$selection_order <- seq_len(k)

  palette$training_objective <-
    objective_history

  list(
    palette = palette,
    selected = selected,
    objective_history = objective_history
  )
}


extract_saliency_palette <- function(
    pixels,
    candidates,
    saliency_map,
    k = 8L,
    grid_size = 4L,
    sample_size = 50000L,
    seed = 42L
) {

  variables <- c("L", "a", "b")

  stopifnot(
    nrow(pixels) == nrow(saliency_map),
    identical(pixels$x, saliency_map$x),
    identical(pixels$y, saliency_map$y),
    all(is.finite(saliency_map$saliency)),
    all(saliency_map$saliency >= 0),
    all(candidates$hex %in% pixels$hex)
  )

  # Reconstruct the same M03 training sample

  pixels$pixel_index <- seq_len(
    nrow(pixels)
  )

  training <- sample_spatial_pixels(
    pixels,
    grid_size = grid_size,
    sample_size = sample_size,
    seed = seed
  )

  candidates <- candidates |>
    dplyr::arrange(hex)

  # Retrieve saliency values for training pixels

  S <- saliency_map$saliency[
    training$pixel_index
  ]

  # Use regional weights when saliency is zero

  fallback <- sum(S) == 0

  if (fallback) {

    region_counts <- table(
      training$region_id
    )

    weights <- 1 / (
      length(region_counts) *
      as.numeric(
        region_counts[training$region_id]
      )
    )

  } else {

    weights <- S / sum(S)
  }

  stopifnot(
    abs(sum(weights) - 1) < 1e-8
  )

  # Greedy selection

  result <- select_weighted_candidates(
    training = training,
    candidates = candidates,
    weights = weights,
    k = k
  )

  palette <- result$palette

  # Full-image abundance

  distances <- farver::compare_colour(
    as.matrix(pixels[variables]),
    as.matrix(palette[variables]),
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  membership <- max.col(
    -distances,
    ties.method = "first"
  )

  palette$abundance <- tabulate(
    membership,
    nbins = k
  ) / nrow(pixels)

  palette <- palette |>
    dplyr::arrange(
      dplyr::desc(abundance)
    ) |>
    dplyr::mutate(
      position = dplyr::row_number(),
      cluster = selection_order,
      .before = 1
    ) |>
    dplyr::select(
      position, cluster, hex,
      R, G, B, L, a, b,
      chroma, hue, abundance,
      selection_order,
      candidate_source,
      training_objective
    )

  stopifnot(
    nrow(palette) == k,
    !anyDuplicated(palette$hex),
    abs(sum(palette$abundance) - 1) < 1e-8
  )

  list(
    palette = palette,
    objective_history = result$objective_history,
    n_training = nrow(training),
    n_candidates = nrow(candidates),
    fallback_used = fallback,

    effective_sample_size =
      1 / sum(weights^2),

    max_training_weight =
      max(weights)
  )
}
