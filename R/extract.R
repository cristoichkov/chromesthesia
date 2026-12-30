#' Extract a hybrid palette from a local image
#'
#' Reimplementation of pilot M05 using spatial and global CIELAB candidates,
#' five pixel weight distributions and greedy selection with a redundancy cost.
#' Uses observed colors from the working image, which may have been resampled.
#'
#' @param image A character matrix of opaque sRGB `#RRGGBB` colors (rows
#'   from top to bottom, maximum 512 pixels per side), or a local file path.
#'   File input requires **magick**. The first frame is converted to sRGB,
#'   composited over white if transparent, and resized to fit 512 by 512
#'   pixels using Lanczos, including enlargement. Matrices are not resized.
#' @param n Integer from 2 to 12. Only 5, 8 and 12 were in the pilot.
#' @param seed Integer from 0 to 2147483600. The caller's random state
#'   is restored on exit.
#' @param lambda Nonnegative redundancy penalty. Zero disables the penalty.
#' @param tau Positive CIEDE2000 scale of the Gaussian redundancy kernel.
#' @param weights Named nonnegative vector of five relative weights for
#'   global, balanced, minority, contrast and saliency components. Defaults
#'   to profile V08. At least one weight must be positive.
#' @return A data frame containing colors in decreasing order of assigned
#'   pixel fraction, the fraction itself and the greedy selection order.
#' @details The image is sampled in up to 16 regions. Candidate colors are
#'   the observed sRGB values nearest to local or global k-means centroids.
#'   At each step the selected candidate minimizes weighted nearest-color
#'   CIEDE2000 error plus `lambda` times summed Gaussian similarity divided
#'   by the final number of unordered pairs. The heuristic need not give
#'   the global optimum. The pilot settings have no external validation.
#' @examples
#' img <- matrix(rep(c("#291945", "#DA715A", "#F9DB9A"), each = 12), 6)
#' chroma_extract(img, 2)
#' @export
chroma_extract <- function(image, n = 5L, seed = 42L, lambda = 10, tau = 5,
                           weights = c(global = 0.35, balanced = 0.20,
                                       minority = 0.15, contrast = 0.10,
                                       saliency = 0.20)) {
  n <- check_int(n, 2, 12, "n")
  seed <- check_int(seed, 0, 2147483600, "seed")
  if (!scalar_num(lambda) || lambda < 0 || !scalar_num(tau) || tau <= 0)
    stop("Use finite lambda >= 0 and tau > 0.", call. = FALSE)
  criteria <- c("global", "balanced", "minority", "contrast", "saliency")
  if (!is.numeric(weights) || length(weights) != 5L ||
      !setequal(names(weights), criteria) || any(!is.finite(weights)) ||
      any(weights < 0) || !is.finite(sum(weights)) || sum(weights) <= 0)
    stop("Supply all five named weights, non-negative with a positive sum.", call. = FALSE)
  weights <- weights[criteria] / sum(weights)
  img <- working_image(image)
  hex <- as.vector(t(img))
  if (length(unique(hex)) < n)
    stop("The working image has fewer than n distinct colors.", call. = FALSE)
  lab <- pilot_lab(farver::decode_colour(hex, to = "rgb"))
  w <- ncol(img)
  h <- nrow(img)
  grid <- min(w, h, 4L)
  x <- rep(seq_len(w) - 1L, times = h)
  y <- rep(seq_len(h) - 1L, each = w)
  region <- floor(x * grid / w) * grid + floor(y * grid / h) + 1L
  # Region numbering agrees with the pilot split by 'region_x_region_y'.
  pools <- withr::with_seed(
    seed, sample_candidates(lab, hex, region, n, seed),
    .rng_kind = "Mersenne-Twister", .rng_normal_kind = "Inversion",
    .rng_sample_kind = "Rejection"
  )
  idx <- pools$training
  cand <- pools$candidates
  W <- pixel_weights(lab, idx, region, w, h)
  prob <- as.vector(W %*% weights)
  D <- delta_matrix(lab[idx, , drop = FALSE], lab[cand, , drop = FALSE])
  Q <- delta_matrix(lab[cand, , drop = FALSE])
  kernel <- exp(-0.5 * (Q / tau)^2)
  chosen <- integer()
  best <- rep(Inf, length(idx))
  penalty <- numeric(length(cand))
  for (i in seq_len(n)) {
    remaining <- setdiff(seq_along(cand), chosen)
    loss <- vapply(remaining, function(j) sum(prob * pmin(best, D[, j])),
                   numeric(1))
    take <- remaining[which.min(loss + lambda * (penalty[remaining] / choose(n, 2)))]
    chosen <- c(chosen, take)
    best <- pmin(best, D[, take])
    penalty <- penalty + kernel[, take]
  }
  picked <- cand[chosen]
  full <- delta_matrix(lab, lab[picked, , drop = FALSE])
  group <- max.col(-full, ties.method = "first")
  freq <- tabulate(group, nbins = n) / length(hex)
  pos <- order(-freq, seq_len(n))
  data.frame(hex = hex[picked[pos]], abundance_de00 = freq[pos], selection_order = pos)
}

# Use the same RGB -> Lab path as the reference preprocessing. Some builds
# return a tiny negative L* for black via direct HEX -> Lab decoding. With
# floor(L*/10), even one negative ulp creates a spurious rare-color group.
pilot_lab <- function(rgb) {
  lab <- farver::convert_colour(rgb, from = "rgb", to = "lab")
  black <- rgb[, 1L] == 0 & rgb[, 2L] == 0 & rgb[, 3L] == 0
  lab[black, ] <- 0
  lab[, 1L] <- pmax(0, pmin(100, lab[, 1L]))
  lab
}

working_image <- function(image) {
  if (is.character(image) && is.matrix(image)) {
    if (min(dim(image)) < 1L || max(dim(image)) > 512L)
      stop("Matrix dimensions must be between 1 and 512.", call. = FALSE)
    check_hex(image)
    return(matrix(toupper(image), nrow(image), ncol(image)))
  }
  if (!is.character(image) || length(image) != 1L || is.na(image) ||
      !file.exists(image) || dir.exists(image))
    stop("Supply a local image file or a matrix of hex colors.", call. = FALSE)
  if (!requireNamespace("magick", quietly = TRUE))
    stop("Install 'magick' to read local image files.", call. = FALSE)
  pic <- magick::image_read(normalizePath(image))[1]
  pic <- magick::image_convert(pic, colorspace = "sRGB")
  if (isTRUE(magick::image_info(pic)$matte[1]))
    pic <- magick::image_background(pic, "white", flatten = TRUE)
  pic <- magick::image_resize(pic, "512x512", filter = "Lanczos")
  rgb <- magick::image_data(pic, channels = "rgb")
  # magick's bitmap class has its own as.integer method. Extract
  # each channel first to preserve the original x-fastest pixel order.
  channels <- cbind(as.integer(rgb[1, , ]), as.integer(rgb[2, , ]),
                    as.integer(rgb[3, , ]))
  matrix(farver::encode_colour(channels), nrow = dim(rgb)[3], byrow = TRUE)
}

sample_candidates <- function(lab, hex, region, n, seed) {
  blocks <- split(seq_along(hex), region)
  quota <- floor(50000L / length(blocks))
  idx <- unlist(lapply(blocks, function(v)
    v[sample.int(length(v), min(length(v), quota))]), use.names = FALSE)
  local <- split(idx, region[idx])
  reps <- function(v, k, s) {
    only <- v[!duplicated(hex[v])]
    if (length(only) <= k) return(only)
    set.seed(s)
    fit <- stats::kmeans(lab[v, , drop = FALSE], centers = k,
                         nstart = 20L, iter.max = 300L, algorithm = "Lloyd")
    vapply(seq_len(k), function(j) {
      member <- v[fit$cluster == j]
      if (!length(member)) return(NA_integer_)
      d <- sweep(lab[member, , drop = FALSE], 2, fit$centers[j, ], "-")
      member[which.min(rowSums(d^2))]
    }, integer(1))
  }
  regional <- lapply(seq_along(local), function(i) reps(local[[i]], 4L, seed + i))
  set.seed(seed)
  all_idx <- sample.int(length(hex), min(50000L, length(hex)))
  pool <- c(reps(all_idx, n, seed), unlist(regional, use.names = FALSE))
  pool <- pool[!is.na(pool)]
  pool <- pool[!duplicated(hex[pool])]
  # Rare colors may be absent from the sample in low-diversity images.
  if (length(pool) < n) {
    available <- which(!duplicated(hex) & !(hex %in% hex[pool]))
    pool <- c(pool, available[seq_len(n - length(pool))])
  }
  list(training = idx, candidates = pool[order(hex[pool], method = "radix")])
}

pixel_weights <- function(lab, idx, region, w, h) {
  normalize <- function(v, fallback) if (sum(v) > 0) v / sum(v) else fallback
  uniform <- rep(1 / length(idx), length(idx))
  r <- region[idx]
  sizes <- tabulate(r)[r]
  global <- normalize(tabulate(region)[r] / sizes, uniform)
  bins <- floor(lab / 10)
  group <- paste(bins[, 1], bins[, 2], bins[, 3], sep = "_")
  g <- group[idx]
  fraction <- as.numeric(table(group)[g]) / length(group)
  inverse <- 1 / as.numeric(table(g)[g])
  balanced <- normalize(inverse * (fraction >= 0.0001), uniform)
  minority <- normalize(inverse * (fraction >= 0.0001 & fraction <= 0.01), balanced)
  # Four-neighbor mean contrast in CIELAB. Layout is x-fastest.
  ids <- matrix(seq_len(w * h), w, h)
  a <- c(ids[-w, , drop = FALSE], ids[, -h, drop = FALSE])
  b <- c(ids[-1, , drop = FALSE], ids[, -1, drop = FALSE])
  edge <- sqrt(rowSums((lab[a, , drop = FALSE] - lab[b, , drop = FALSE])^2))
  local <- rowsum(c(edge, edge), c(a, b))[, 1] / tabulate(c(a, b))
  contrast <- normalize(local[idx], uniform)
  smooth <- vapply(1:3, function(j) {
    z <- matrix(lab[, j], w, h)
    as.vector(blur_axis(blur_axis(z)))
  }, numeric(nrow(lab)))
  sal <- sqrt(rowSums(sweep(smooth, 2, colMeans(lab), "-")^2))
  sal[sal < 1e-10] <- 0
  saliency <- normalize(sal[idx], normalize(1 / sizes, uniform))
  cbind(global, balanced, minority, contrast, saliency)
}

# Filter along x, then transpose so the next pass filters along y.
blur_axis <- function(z) {
  offsets <- -2:2
  kernel <- exp(-0.5 * offsets^2)
  kernel <- kernel / sum(kernel)
  result <- 0
  for (j in seq_along(offsets)) {
    ix <- pmin(nrow(z), pmax(1L, seq_len(nrow(z)) + offsets[j]))
    result <- result + kernel[j] * z[ix, , drop = FALSE]
  }
  t(result)
}
