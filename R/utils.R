scalar_num <- function(x) {
  is.numeric(x) && is.null(dim(x)) && length(x) == 1L && is.finite(x)
}

check_int <- function(x, low, high, name) {
  if (!scalar_num(x) || x != floor(x) || x < low || x > high)
    stop(name, " must be an integer in [", low, ", ", high, "].", call. = FALSE)
  as.integer(x)
}

check_hex <- function(x) {
  if (!is.character(x) || anyNA(x) || any(!grepl("^#[0-9A-Fa-f]{6}$", x)))
    stop("Expected opaque #RRGGBB colors.", call. = FALSE)
}

delta_matrix <- function(a, b = a) {
  farver::compare_colour(a, b, from_space = "lab", to_space = "lab", method = "cie2000")
}
