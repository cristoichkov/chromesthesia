#' Apply a discrete album palette to a ggplot2 layer
#'
#' The number of colors is determined from the scale limits. Set `limits`
#' explicitly when the same groups should retain their colors across plots.
#' Up to 12 categories are supported. Uses [chroma_palette()] for each size.
#'
#' @inheritParams chroma_palette
#' @param ... Passed to `ggplot2::discrete_scale()`, for example
#'   `name`, `limits`, `drop`, `breaks`, `labels` or `na.value`.
#' @return A discrete ggplot2 scale for colour or fill.
#' @examples
#' if (requireNamespace("ggplot2", quietly = TRUE)) {
#'   ggplot2::ggplot(iris, ggplot2::aes(Sepal.Length, Sepal.Width,
#'                                    colour = Species, shape = Species)) +
#'     ggplot2::geom_point() + scale_colour_chroma("Volta")
#'   ggplot2::ggplot(iris, ggplot2::aes(Species, fill = Species)) +
#'     ggplot2::geom_bar() + scale_fill_chroma("Abbey Road")
#' }
#' @export
scale_colour_chroma <- function(album, method = "M05", reverse = FALSE, ...) {
  chroma_scale("colour", album, method, reverse, ...)
}

#' @rdname scale_colour_chroma
#' @export
scale_color_chroma <- scale_colour_chroma

#' @rdname scale_colour_chroma
#' @export
scale_fill_chroma <- function(album, method = "M05", reverse = FALSE, ...) {
  chroma_scale("fill", album, method, reverse, ...)
}

chroma_scale <- function(aesthetic, album, method, reverse, ...) {
  if (!requireNamespace("ggplot2", quietly = TRUE))
    stop("Install 'ggplot2' to use these scales.", call. = FALSE)
  id <- album_key(album, method)
  force(reverse)
  palette <- function(n) {
    if (!n) return(character())
    chroma_palette(id, n, method, reverse)
  }
  ggplot2::discrete_scale(aesthetics = aesthetic, palette = palette, ...)
}
