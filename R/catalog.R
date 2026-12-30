#' Browse the pilot collection
#'
#' Album metadata and the 135 original palettes are installed with the
#' package. No cover images or pixel matrices are distributed.
#'
#' @return `chroma_albums()` returns one row per album, with a stable
#'   identifier, artist, title, year, genre, artwork and MusicBrainz release
#'   identifiers, Cover Art Archive identifier and SHA-256 of the source file.
#'   `chroma_catalog()` returns one row per original color position. The
#'   `abundance_de00` column is the fraction of working-image pixels closest
#'   to this color under CIEDE2000. Fractions sum to one within each palette.
#' @examples
#' chroma_albums()[, 1:4]
#' head(chroma_catalog())
#' @export
chroma_albums <- function() {
  read_catalog("albums.csv", c(year = "integer", cover_art_id = "character",
                               sha256 = "character"))
}

#' @rdname chroma_albums
#' @export
chroma_catalog <- function() {
  read_catalog("palettes.csv", c(k = "integer", position = "integer",
                                 abundance_de00 = "numeric"))
}

read_catalog <- function(file, classes) {
  path <- system.file("extdata", file, package = "chromesthesia", mustWork = TRUE)
  utils::read.csv(path, colClasses = classes, encoding = "UTF-8",
                  stringsAsFactors = FALSE)
}

album_key <- function(album, method) {
  a <- chroma_albums()
  if (!is.character(album) || length(album) != 1L || is.na(album))
    stop("Supply a single album ID or title.", call. = FALSE)
  id <- which(a$album_id == album)
  if (!length(id)) id <- which(a$album == album)
  if (length(id) != 1L)
    stop("Unknown or ambiguous album. See chroma_albums() for exact IDs.", call. = FALSE)
  if (!is.character(method) || length(method) != 1L ||
      !method %in% sprintf("M%02d", 1:5))
    stop("Use one of M01, M02, M03, M04 or M05.", call. = FALSE)
  a$album_id[id]
}

#' Get a discrete album palette
#'
#' @param album One exact `album_id` or unique album title from [chroma_albums()].
#' @param n Integer from 1 to 12. Sizes 5, 8 and 12 return the original
#'   palettes. For any other size the smallest larger palette is used as
#'   a candidate pool. One color means its most abundant color. Otherwise
#'   the subset maximizing minimum pairwise CIEDE2000 is chosen by exhaustive
#'   search. Ties favor greater combined abundance, then earlier positions.
#' @param method One of `"M01"` (RGB k-means), `"M02"` (CIELAB k-means),
#'   `"M03"` (spatial), `"M04"` (saliency) or `"M05"` (pilot hybrid).
#' @param reverse Logical. Reverse the final order.
#' @return Character vector of opaque sRGB colors in source position order
#'   unless reversed. Derived subsets are not new image extractions.
#' @examples
#' chroma_palette("king_crimson_in_the_court")
#' chroma_palette("Abbey Road", n = 3, method = "M02")
#' @export
chroma_palette <- function(album, n = 5L, method = "M05", reverse = FALSE) {
  id <- album_key(album, method)
  n <- check_int(n, 1, 12, "n")
  if (!is.logical(reverse) || length(reverse) != 1L || is.na(reverse))
    stop("reverse must be TRUE or FALSE.", call. = FALSE)
  k <- if (n <= 5L) 5L else if (n <= 8L) 8L else 12L
  d <- chroma_catalog()
  p <- d[d$album_id == id & d$method == method & d$k == k, ]
  p <- p[order(p$position), ]
  if (nrow(p) != k) stop("Incomplete palette in installed catalog.", call. = FALSE)
  idx <- seq_len(k)
  if (n == 1L) {
    idx <- which.max(p$abundance_de00)
  } else if (n < k) {
    D <- delta_matrix(farver::decode_colour(p$hex, to = "lab"))
    sets <- utils::combn(k, n, simplify = FALSE)
    separation <- vapply(sets, function(s) {
      m <- D[s, s]
      min(m[upper.tri(m)])
    }, numeric(1))
    mass <- vapply(sets, function(s) sum(p$abundance_de00[s]), numeric(1))
    idx <- sets[[order(-separation, -mass)[1]]]
  }
  if (reverse) idx <- rev(idx)
  p$hex[idx]
}
