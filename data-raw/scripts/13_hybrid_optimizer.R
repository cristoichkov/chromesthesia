# Chromesthesia
# Multicriteria perceptual optimization
# Version: 0.1.0


prepare_candidate_distances <- function(
    training,
    candidates
) {

  variables <- c("L", "a", "b")

  X <- as.matrix(training[variables])

  C <- as.matrix(candidates[variables])

  stopifnot(
    nrow(X) > 0,
    nrow(C) >= 2,
    all(is.finite(X)),
    all(is.finite(C)),
    !anyDuplicated(candidates$hex)
  )

  D <- farver::compare_colour(
    X,
    C,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  Q <- farver::compare_colour(
    C,
    C,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  stopifnot(
    all(is.finite(D)),
    all(D >= 0),
    all(is.finite(Q)),
    all(Q >= 0),
    max(abs(Q - t(Q))) < 1e-8,
    all(abs(diag(Q)) < 1e-8)
  )

  list(
    representation = D,
    pairwise = Q,
    candidate_hex = candidates$hex
  )
}


optimize_hybrid_candidates <- function(
    candidates,
    distances,
    weights,
    k = 8L,
    lambda = 0,
    tau = 5
) {

  D <- distances$representation

  Q <- distances$pairwise

  stopifnot(
    k >= 2,
    k == floor(k),
    nrow(candidates) >= k,
    ncol(D) == nrow(candidates),
    nrow(Q) == nrow(candidates),
    ncol(Q) == nrow(candidates),
    identical(
      candidates$hex,
      distances$candidate_hex
    ),
    length(weights) == nrow(D),
    all(is.finite(weights)),
    all(weights >= 0),
    sum(weights) > 0,
    is.finite(lambda),
    lambda >= 0,
    is.finite(tau),
    tau > 0
  )

  weights <- weights / sum(weights)

  # Pairwise redundancy kernel.

  K <- exp(
    -(Q^2) / (2 * tau^2)
  )

  diag(K) <- 0

  # Fixed denominator based on final palette size.

  denominator <- choose(k, 2)

  selected <- integer(0)

  current_error <- rep(
    Inf,
    nrow(D)
  )

  current_pair_sum <- 0

  history <- vector("list", k)

  for (step in seq_len(k)) {

    available <- setdiff(
      seq_len(ncol(D)),
      selected
    )

    errors <- vapply(
      available,

      function(j) {

        sum(
          weights *
            pmin(
              current_error,
              D[, j]
            )
        )
      },

      numeric(1)
    )

    added_redundancy <- vapply(
      available,

      function(j) {

        if (length(selected) == 0) {
          return(0)
        }

        sum(K[selected, j])
      },

      numeric(1)
    )

    penalties <- (
      current_pair_sum +
        added_redundancy
    ) / denominator

    objectives <- errors +
      lambda * penalties

    best_position <- which.min(
      objectives
    )

    best <- available[
      best_position
    ]

    current_pair_sum <-
      current_pair_sum +
      added_redundancy[best_position]

    selected <- c(
      selected,
      best
    )

    current_error <- pmin(
      current_error,
      D[, best]
    )

    history[[step]] <- tibble::tibble(
      step = step,

      hex = candidates$hex[best],

      representation_error =
        errors[best_position],

      redundancy =
        penalties[best_position],

      redundancy_penalty =
        lambda * penalties[best_position],

      objective =
        objectives[best_position]
    )
  }

  history <- dplyr::bind_rows(history)

  final_Q <- Q[
    selected,
    selected,
    drop = FALSE
  ]

  pairwise_values <- final_Q[
    upper.tri(final_Q)
  ]

  stopifnot(
    length(selected) == k,
    !anyDuplicated(selected),

    all(
      diff(history$representation_error) <=
        1e-8
    ),

    all(
      diff(history$redundancy) >=
        -1e-8
    ),

    all(history$redundancy >= 0),
    all(history$redundancy <= 1 + 1e-8),

    all(abs(
      history$objective -
        history$representation_error -
        history$redundancy_penalty
    ) < 1e-8)
  )

  palette <- candidates[
    selected,
    ,
    drop = FALSE
  ]

  palette$selection_order <- seq_len(k)

  list(
    palette = palette,
    selected = selected,
    history = history,

    final_error =
      tail(history$representation_error, 1),

    final_redundancy =
      tail(history$redundancy, 1),

    final_objective =
      tail(history$objective, 1),

    min_pairwise_delta_e =
      min(pairwise_values),

    mean_pairwise_delta_e =
      mean(pairwise_values)
  )
}
