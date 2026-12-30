test_that("hybrid selection returns observed colors and preserves RNG", {
  img <- matrix(rep(c("#291945", "#DA715A", "#F9DB9A"), each = 12), 6)
  set.seed(981)
  before <- .Random.seed
  fit <- chroma_extract(img, 2)
  expect_identical(.Random.seed, before)
  expect_identical(fit$hex, c("#DA715A", "#291945"))
  expect_equal(fit$abundance_de00, c(2/3, 1/3))
  expect_identical(fit, chroma_extract(img, 2))
  expect_true(all(fit$hex %in% img))
  expect_equal(sum(chroma_extract(img, 3)$abundance_de00), 1)
  expect_identical(sort(chroma_extract(img, 3)$selection_order), 1:3)
})

test_that("one-dimensional and non-square matrices work", {
  v <- c("#000000", "#ff0000", "#FF0000", "#FFFFFF")
  expect_equal(chroma_extract(matrix(v, 1), 3)$abundance_de00, c(.5, .25, .25))
  expect_equal(chroma_extract(matrix(v, 4), 3)$abundance_de00, c(.5, .25, .25))
  x <- matrix(grDevices::hcl.colors(72, "Viridis"), ncol = 8)
  expect_identical(chroma_extract(x, 5), chroma_extract(x, 5))
  expect_true(all(chroma_extract(x, 5, lambda = 0)$hex %in% x))
})

test_that("unusable input is rejected before sampling", {
  img <- matrix("#000000", 2, 2)
  expect_error(chroma_extract(img, 2), "fewer")
  expect_error(chroma_extract(img, 2, tau = 0), "tau")
  expect_error(chroma_extract(img, 2, lambda = -1), "lambda")
  expect_error(chroma_extract(img, 2, weights = 1:5), "weights")
  expect_error(chroma_extract(img, n = 1), "integer")
  expect_error(chroma_extract(matrix("blue", 2, 2)), "#RRGGBB")
  expect_error(chroma_extract("not_an_image.png"), "local")
})

test_that("the file reader handles opaque local pixels", {
  skip_if_not_installed("magick")
  file <- tempfile(fileext = ".png")
  on.exit(unlink(file))
  pic <- magick::image_blank(8, 4, color = "#291945")
  magick::image_write(pic, file, format = "png")
  m <- working_image(file)
  expect_equal(dim(m), c(256L, 512L))
  expect_equal(unique(as.vector(m)), "#291945")
})

test_that("black stays in the pilot bin without flattening near-black colors", {
  rgb <- farver::decode_colour(c("#000000", "#010101", "#020106", "#FFFFFF",
                                 "#000000", "#FF0000"), to = "rgb")
  lab <- pilot_lab(rgb)
  expect_equal(unname(lab[c(1L, 5L), ]), matrix(0, 2, 3), tolerance = 0)
  expect_equal(unname(floor(lab[1L, ] / 10)), c(0, 0, 0))
  expect_equal(unname(floor(lab[2L, ] / 10)), c(0, 0, 0))
  expect_true(lab[2L, 1L] > 0 && lab[3L, 1L] > 0)
  expect_true(lab[3L, 3L] < 0)
  expect_true(all(lab[, 1L] >= 0 & lab[, 1L] <= 100))
  expect_equal(lab[-c(1L, 5L), ], farver::convert_colour(
    rgb[-c(1L, 5L), ], from = "rgb", to = "lab"), tolerance = 1e-12)
  expect_equal(unname(pilot_lab(matrix(0, nrow = 1, ncol = 3))),
               matrix(0, 1, 3), tolerance = 0)
})
