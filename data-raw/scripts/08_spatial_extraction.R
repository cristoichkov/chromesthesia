# Chromesthesia
# M03: Spatially Stratified Candidate Selection
# Version: 0.1.0

sample_spatial_pixels <- function(
    pixels,
    grid_size = 4L,
    sample_size = 50000L,
    seed = 42L
) {

  stopifnot(
    sample_size >= grid_size^2,
    sample_size == floor(sample_size)
  )

  regions <- assign_spatial_regions(
    pixels,
    grid_size
  )

  indices <- split(
    seq_len(nrow(pixels)),
    regions$region_id
  )

  quota <- floor(
    sample_size / length(indices)
  )

  set.seed(seed)

  selected <- lapply(
    indices,
    function(idx) {

      n <- min(length(idx), quota)

      idx[sample.int(length(idx), n)]
    }
  )

  index <- unlist(
    selected,
    use.names = FALSE
  )

  training <- pixels[index, ]

  training$region_id <-
    regions$region_id[index]

  stopifnot(
    nrow(training) <= sample_size,
    !anyDuplicated(index),
    length(unique(training$region_id)) ==
      length(indices)
  )

  training
}


generate_lab_candidates <- function(
    pixels,
    k,
    seed = 42L,
    nstart = 20L,
    iter_max = 300L
) {

  variables <- c("L", "a", "b")

  X <- as.matrix(pixels[variables])

  stopifnot(
    nrow(X) > 0,
    all(is.finite(X)),
    k >= 1
  )

  n_unique <- nrow(unique(X))

  k <- min(k, n_unique)

  # If the region has very few unique colors,
  # return its observed colors directly.

  if (n_unique <= k) {

    return(
      pixels[!duplicated(X), ]
    )
  }

  set.seed(seed)

  fit <- stats::kmeans(
    X,
    centers = k,
    nstart = nstart,
    iter.max = iter_max,
    algorithm = "Lloyd"
  )

  stopifnot(fit$ifault == 0L)

  representatives <- vapply(
    seq_len(k),
    function(j) {

      idx <- which(fit$cluster == j)

      stopifnot(length(idx) > 0)

      distances <- rowSums(
        sweep(
          X[idx, , drop = FALSE],
          2,
          fit$centers[j, ],
          "-"
        )^2
      )

      idx[which.min(distances)]
    },
    integer(1)
  )

  pixels[representatives, ]
}


extract_spatial_palette <- function(
    pixels,
    k = 8L,
    grid_size = 4L,
    candidates_per_region = 4L,
    seed = 42L,
    sample_size = 50000L,
    nstart = 20L,
    iter_max = 300L
) {

  variables <- c("L", "a", "b")

  stopifnot(
    k >= 2L,
    k == floor(k),
    candidates_per_region >= 1L,
    candidates_per_region ==
      floor(candidates_per_region),
    nrow(pixels) >= k,
    length(unique(pixels$hex)) >= k
  )

  # Stage 1: Spatially stratified training data

  training <- sample_spatial_pixels(
    pixels,
    grid_size = grid_size,
    sample_size = sample_size,
    seed = seed
  )

  # Stage 2: Regional candidates

  regional_data <- split(
    training,
    training$region_id
  )

  regional_candidates <- lapply(
    seq_along(regional_data),

    function(i) {

      generate_lab_candidates(
        regional_data[[i]],
        k = candidates_per_region,
        seed = seed + i,
        nstart = nstart,
        iter_max = iter_max
      )
    }
  )

  regional_candidates <- dplyr::bind_rows(
    regional_candidates
  )

  regional_candidates$candidate_source <-
    "regional"

  # Stage 3: Global candidates

  set.seed(seed)

  global_index <- sample.int(
    nrow(pixels),
    min(sample_size, nrow(pixels))
  )

  global_candidates <- generate_lab_candidates(
    pixels[global_index, ],
    k = k,
    seed = seed,
    nstart = nstart,
    iter_max = iter_max
  )

  global_candidates$candidate_source <-
    "global"

  # Consolidate candidate colors

  candidates <- dplyr::bind_rows(
    global_candidates,
    regional_candidates
  ) |>
    dplyr::distinct(
      hex,
      .keep_all = TRUE
    ) |>
    dplyr::arrange(hex)

  stopifnot(
    nrow(candidates) >= k,
    !anyDuplicated(candidates$hex)
  )

  # Stage 4: Perceptual distance matrix

  X <- as.matrix(training[variables])

  C <- as.matrix(candidates[variables])

  distances <- farver::compare_colour(
    X,
    C,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  # Equal weight for each spatial region

  region_counts <- table(
    training$region_id
  )

  weights <- 1 / (
    length(region_counts) *
    as.numeric(
      region_counts[training$region_id]
    )
  )

  stopifnot(
    abs(sum(weights) - 1) < 1e-8
  )

  # Stage 5: Greedy candidate selection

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
    all(diff(objective_history) <= 1e-8)
  )

  palette <- candidates[selected, ]

  palette$selection_order <- seq_len(k)

  palette$training_objective <-
    objective_history

  # Stage 6: Full-image abundance

  full_distances <- farver::compare_colour(
    as.matrix(pixels[variables]),
    as.matrix(palette[variables]),
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  membership <- max.col(
    -full_distances,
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
    all(palette$hex %in% pixels$hex),
    abs(sum(palette$abundance) - 1) < 1e-8
  )

  list(
    palette = palette,
    candidates = candidates,
    objective_history = objective_history,
    n_training = nrow(training)
  )
}
