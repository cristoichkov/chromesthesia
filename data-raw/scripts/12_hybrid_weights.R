# Chromesthesia
# Hybrid weighting engine
# Version: 0.1.0

normalize_weights <- function(x, fallback = NULL) {

  stopifnot(
    length(x) > 0,
    all(is.finite(x)),
    all(x >= 0)
  )

  if (sum(x) == 0) {

    if (is.null(fallback)) {
      fallback <- rep(1, length(x))
    }

    stopifnot(
      length(fallback) == length(x),
      all(is.finite(fallback)),
      all(fallback >= 0),
      sum(fallback) > 0
    )

    x <- fallback
  }

  x / sum(x)
}


lab_group_id <- function(pixels, bin_width = 10) {

  stopifnot(
    is.finite(bin_width),
    bin_width > 0
  )

  paste(
    floor(pixels$L / bin_width),
    floor(pixels$a / bin_width),
    floor(pixels$b / bin_width),
    sep = "_"
  )
}


build_hybrid_weights <- function(
    pixels,
    training,
    saliency_map,
    local_contrast,
    bin_width = 10,
    min_fraction = 0.0001,
    minority_threshold = 0.01
) {

  n <- nrow(training)

  stopifnot(
    n > 0,
    nrow(pixels) == nrow(saliency_map),
    length(local_contrast) == nrow(pixels),
    identical(pixels$x, saliency_map$x),
    identical(pixels$y, saliency_map$y),
    all(is.finite(local_contrast)),
    all(local_contrast >= 0),
    min_fraction > 0,
    minority_threshold >= min_fraction,
    minority_threshold <= 1
  )

  idx <- training$pixel_index

  stopifnot(
    length(idx) == n,
    all(idx == floor(idx)),
    all(idx >= 1),
    all(idx <= nrow(pixels)),
    !anyDuplicated(idx),
    identical(training$x, pixels$x[idx]),
    identical(training$y, pixels$y[idx])
  )

  # G: global representation

  global <- rep(1 / n, n)

  # Full-image chromatic groups

  full_groups <- lab_group_id(
    pixels,
    bin_width
  )

  training_groups <- full_groups[idx]

  full_counts <- table(full_groups)

  full_fraction <- full_counts /
    nrow(pixels)

  training_counts <- table(
    training_groups
  )

  eligible_groups <- names(
    full_fraction[
      full_fraction >= min_fraction
    ]
  )

  minority_groups <- names(
    full_fraction[
      full_fraction >= min_fraction &
        full_fraction <= minority_threshold
    ]
  )

  # B: balanced chromatic representation

  eligible <- training_groups %in%
    eligible_groups

  sampled_group_counts <- as.numeric(
    training_counts[training_groups]
  )

  balanced_raw <- ifelse(
    eligible,
    1 / sampled_group_counts,
    0
  )

  balanced <- normalize_weights(
    balanced_raw,
    fallback = global
  )

  # M: minority representation

  minority <- training_groups %in%
    minority_groups

  minority_raw <- ifelse(
    minority,
    1 / sampled_group_counts,
    0
  )

  minority_weights <- normalize_weights(
    minority_raw,
    fallback = balanced
  )

  # C: local contrast

  contrast_raw <- local_contrast[idx]

  contrast <- normalize_weights(
    contrast_raw,
    fallback = global
  )

  # S: chromatic saliency

  saliency_raw <- saliency_map$saliency[idx]

  # R: regional representation

  region_counts <- table(
    training$region_id
  )

  regional <- normalize_weights(
    1 / as.numeric(
      region_counts[training$region_id]
    )
  )

  saliency <- normalize_weights(
    saliency_raw,
    fallback = regional
  )

  # Assemble weight distributions

  W <- cbind(
    global = global,
    balanced = balanced,
    minority = minority_weights,
    contrast = contrast,
    saliency = saliency,
    regional = regional
  )

  stopifnot(
    all(is.finite(W)),
    all(W >= 0),
    all(abs(colSums(W) - 1) < 1e-8)
  )

  # Weight concentration

  diagnostics <- tibble::tibble(
    criterion = colnames(W),

    effective_sample_size =
      1 / colSums(W^2),

    effective_sample_fraction =
      effective_sample_size / n,

    max_weight =
      apply(W, 2, max),

    zero_weight_fraction =
      colMeans(W == 0),

    fallback_used = c(
      FALSE,
      sum(balanced_raw) == 0,
      sum(minority_raw) == 0,
      sum(contrast_raw) == 0,
      sum(saliency_raw) == 0,
      FALSE
    )
  )

  # Cosine similarity of weight distributions

  cosine <- crossprod(W) /
    outer(
      sqrt(colSums(W^2)),
      sqrt(colSums(W^2))
    )

  # Chromatic group sampling diagnostics

  groups <- tibble::tibble(
    n_full_groups = length(full_counts),

    n_eligible_groups =
      length(eligible_groups),

    n_sampled_eligible_groups =
      length(intersect(
        eligible_groups,
        names(training_counts)
      )),

    n_minority_groups =
      length(minority_groups),

    n_sampled_minority_groups =
      length(intersect(
        minority_groups,
        names(training_counts)
      ))
  )

  list(
    weights = W,
    diagnostics = diagnostics,
    similarity = cosine,
    groups = groups
  )
}


combine_hybrid_weights <- function(
    weight_matrix,
    coefficients
) {

  stopifnot(
    !anyDuplicated(names(coefficients)),
    setequal(
      names(coefficients),
      colnames(weight_matrix)
    ),
    all(is.finite(coefficients)),
    all(coefficients >= 0),
    sum(coefficients) > 0,
    all(is.finite(weight_matrix)),
    all(weight_matrix >= 0),
    all(abs(colSums(weight_matrix) - 1) < 1e-8)
  )

  coefficients <- coefficients[
    colnames(weight_matrix)
  ]

  coefficients <- coefficients /
    sum(coefficients)

  weights <- as.numeric(
    weight_matrix %*% coefficients
  )

  stopifnot(
    all(weights >= 0),
    abs(sum(weights) - 1) < 1e-8
  )

  list(
    weights = weights,
    coefficients = coefficients,

    effective_sample_size =
      1 / sum(weights^2),

    effective_sample_fraction =
      1 / sum(weights^2) / length(weights)
  )
}


# Revised five-criterion architecture.
# Global weights corrected by spatial sampling
# inclusion probabilities.

reduce_hybrid_weights <- function(
    pixels,
    training,
    weight_matrix,
    grid_size = 4L
) {

  criteria <- c(
    "global",
    "balanced",
    "minority",
    "contrast",
    "saliency"
  )

  stopifnot(
    nrow(weight_matrix) == nrow(training),
    all(criteria %in% colnames(weight_matrix)),
    all(is.finite(weight_matrix)),
    all(weight_matrix >= 0),
    all(abs(colSums(weight_matrix) - 1) < 1e-8)
  )

  full_regions <- assign_spatial_regions(
    pixels,
    grid_size = grid_size
  )

  full_counts <- table(
    full_regions$region_id
  )

  sampled_counts <- table(
    training$region_id
  )

  stopifnot(
    setequal(
      names(full_counts),
      names(sampled_counts)
    )
  )

  corrected_global <- normalize_weights(
    as.numeric(
      full_counts[training$region_id]
    ) /
      as.numeric(
        sampled_counts[training$region_id]
      )
  )

  W <- weight_matrix[
    ,
    criteria,
    drop = FALSE
  ]

  W[, "global"] <- corrected_global

  stopifnot(
    ncol(W) == 5L,
    all(is.finite(W)),
    all(W >= 0),
    all(abs(colSums(W) - 1) < 1e-8)
  )

  W
}
