test_that("discrete scales map trained levels to exact colors", {
  skip_if_not_installed("ggplot2")
  df <- data.frame(x = 1:3, y = 1:3, z = factor(letters[1:3]))
  plot <- ggplot2::ggplot(df, ggplot2::aes(x, y, colour = z)) +
    ggplot2::geom_point() + scale_color_chroma("Volta")
  expect_identical(ggplot2::ggplot_build(plot)$data[[1]]$colour, chroma_palette("Volta", 3))
  plot <- ggplot2::ggplot(df, ggplot2::aes(x, y, fill = z)) +
    ggplot2::geom_col() + scale_fill_chroma("Volta", reverse = TRUE)
  expect_identical(ggplot2::ggplot_build(plot)$data[[1]]$fill, rev(chroma_palette("Volta", 3)))
  expect_error(scale_colour_chroma("Volta")$palette(13), "integer")
})
