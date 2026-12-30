#' Inspect the closest pair of colors in a discrete palette
#'
#' Calculates the minimum CIEDE2000 difference among colors. Optional
#' simulations use **colorspace** at severity 1 with linear RGB. The
#' output is a screening tool. It does not establish human discriminability,
#' accessibility, fidelity to an image, or suitability for continuous data.
#'
#' @param colors Character vector of two or more opaque sRGB `#RRGGBB`
#'   colors. Repeated colors are allowed to expose collisions.
#' @param simulate Logical. Also report simulated protanopia, deuteranopia
#'   and tritanopia. Requires **colorspace**.
#' @return Data frame with condition, closest indices, displayed hex values
#'   of the closest pair, minimum and average pairwise CIEDE2000 differences.
#'   Ties use the first pair in the upper triangular distance matrix.
#' @examples
#' p <- chroma_palette("Volta")
#' chroma_check(p)
#' if (requireNamespace("colorspace", quietly = TRUE)) {
#'   chroma_check(p, simulate = TRUE)
#' }
#' @export
chroma_check <- function(colors, simulate = FALSE) {
  check_hex(colors)
  if (length(colors) < 2L || !is.null(dim(colors)))
    stop("Supply a vector of at least two colors.", call. = FALSE)
  if (!is.logical(simulate) || length(simulate) != 1L || is.na(simulate))
    stop("simulate must be TRUE or FALSE.", call. = FALSE)
  colors <- unname(toupper(colors))
  views <- list(original = colors)
  if (simulate) {
    if (!requireNamespace("colorspace", quietly = TRUE))
      stop("Install 'colorspace' to simulate color vision.", call. = FALSE)
    views$protan <- colorspace::protan(colors, severity = 1, linear = TRUE)
    views$deutan <- colorspace::deutan(colors, severity = 1, linear = TRUE)
    views$tritan <- colorspace::tritan(colors, severity = 1, linear = TRUE)
  }
  do.call(rbind, lapply(names(views), function(view) {
    x <- views[[view]]
    D <- delta_matrix(farver::decode_colour(x, to = "lab"))
    pairs <- which(upper.tri(D), arr.ind = TRUE)
    v <- D[pairs]
    ij <- pairs[which.min(v), ]
    data.frame(condition = view, i = ij[[1]], j = ij[[2]],
               hex_i = x[ij[[1]]], hex_j = x[ij[[2]]],
               min_de00 = min(v), mean_de00 = mean(v))
  }))
}
