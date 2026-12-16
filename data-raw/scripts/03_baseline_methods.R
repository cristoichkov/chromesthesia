# Chromesthesia
# Baseline palette extraction methods
# Version: 0.1.0

extract_baseline <- function(
    pixels,
    k = 8L,
    color_space = c("rgb", "lab"),
    seed = 42L,
    sample_size = 50000L,
    nstart = 20L,
    iter_max = 300L
) {

  color_space <- match.arg(color_space)

  variables <- switch(
    color_space,
    rgb = c("R", "G", "B"),
    lab = c("L", "a", "b")
  )

  X <- as.matrix(pixels[variables])

  stopifnot(
    all(is.finite(X)),
    k >= 2L,
    nrow(X) >= k
  )

  # Reproducible training sample

  set.seed(seed)

  index <- sample.int(
    nrow(X),
    min(sample_size, nrow(X))
  )

  training <- X[index, , drop = FALSE]

  stopifnot(
    nrow(unique(training)) >= k
  )

  # Fit k-means

  fit <- stats::kmeans(
    training,
    centers = k,
    nstart = nstart,
    iter.max = iter_max,
    algorithm = "Lloyd"
  )

  stopifnot(fit$ifault == 0L)

  # Assign all pixels to nearest centroid

  distances <- vapply(
    seq_len(k),
    function(i) {

      rowSums(
        sweep(
          X,
          2,
          fit$centers[i, ],
          "-"
        )^2
      )
    },
    numeric(nrow(X))
  )

  membership <- max.col(
    -distances,
    ties.method = "first"
  )

  abundance <- tabulate(
    membership,
    nbins = k
  ) / nrow(X)

  # Select observed representative colors

  representative <- vapply(
    seq_len(k),
    function(i) {

      candidates <- which(
        membership == i
      )

      stopifnot(length(candidates) > 0L)

      candidates[
        which.min(distances[candidates, i])
      ]
    },
    integer(1)
  )

  palette <- tibble::tibble(
    cluster = seq_len(k),
    hex = pixels$hex[representative],
    R = pixels$R[representative],
    G = pixels$G[representative],
    B = pixels$B[representative],
    L = pixels$L[representative],
    a = pixels$a[representative],
    b = pixels$b[representative],
    chroma = pixels$chroma[representative],
    hue = pixels$hue[representative],
    abundance = abundance
  ) |>
    dplyr::arrange(
      dplyr::desc(abundance)
    ) |>
    dplyr::mutate(
      position = dplyr::row_number(),
      .before = 1
    )

  stopifnot(
    nrow(palette) == k,
    abs(sum(palette$abundance) - 1) < 1e-8,
    all(palette$hex %in% pixels$hex),
    !anyDuplicated(palette$hex)
  )

  palette
}
