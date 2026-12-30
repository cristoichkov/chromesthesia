test_that("archived colors retain exact positions and abundance", {
  a <- chroma_albums()
  x <- chroma_catalog()
  expect_equal(nrow(a), 9L)
  expect_equal(nrow(x), 1125L)
  expect_equal(length(unique(a$album_id)), 9L)
  expect_equal(length(unique(a$sha256)), 9L)
  expect_true(all(grepl("^#[0-9A-F]{6}$", x$hex)))
  expect_setequal(a$album_id, x$album_id)
  groups <- split(x, list(x$album_id, x$method, x$k))
  expect_length(groups, 135L)
  expect_true(all(vapply(groups, function(g) {
    identical(g$position, seq_len(g$k[1])) && !anyDuplicated(g$hex) &&
      abs(sum(g$abundance_de00) - 1) < 1e-10 && all(g$abundance_de00 >= 0)
  }, logical(1))))
  expect_identical(chroma_palette("king_crimson_in_the_court"),
                   c("#D36164", "#B37B85", "#DBCFC9", "#744D5E", "#61739D"))
  expect_identical(chroma_palette("Abbey Road", method = "M01")[1], "#16232A")
  expect_equal(x$abundance_de00[1], 0.3592529296875)
})

test_that("subsets have the requested sizes and maximize separation", {
  id <- "Volta"
  for (n in 1:12) {
    p <- chroma_palette(id, n)
    expect_length(unique(p), n)
    expect_identical(chroma_palette(id, n, reverse = TRUE), rev(p))
    expect_true(all(p %in% chroma_palette(id, min(c(5, 8, 12)[c(5, 8, 12) >= n]))))
  }
  original <- chroma_palette(id)
  expect_identical(chroma_palette(id, 1), original[1])
  distances <- utils::combn(original, 3, function(s) chroma_check(s)$min_de00)
  expect_equal(chroma_check(chroma_palette(id, 3))$min_de00, max(distances))
  expect_false(identical(chroma_palette(id, 5), chroma_palette(id, 8)[1:5]))
})

test_that("invalid values fail informatively", {
  expect_error(chroma_palette("???"), "Unknown")
  expect_error(chroma_palette("Volta", method = "M06"), "M01")
  for (n in list(0L, 13L, 2.5, NA, Inf, "5", NULL, c(1, 2))) {
    expect_error(chroma_palette("Volta", n), "integer")
  }
  expect_error(chroma_palette("Volta", reverse = NA), "reverse")
  expect_error(chroma_check(c("#0B0B0B", "black")), "#RRGGBB")
  expect_error(chroma_check("#FFFFFF"), "two")
})

test_that("closest pairs and simulations have numeric meaning", {
  x <- chroma_check(c("#FFFFFF", "#000000"))
  expect_equal(x$min_de00, 100, tolerance = 1e-6)
  p <- chroma_check(c("#FFFFFF", "#111111", "#ffffff"))
  expect_equal(p$min_de00, 0)
  expect_equal(c(p$i, p$j), c(1, 3))
  skip_if_not_installed("colorspace")
  sim <- chroma_check(chroma_palette("Abbey Road"), TRUE)
  expect_equal(sim$condition, c("original", "protan", "deutan", "tritan"))
  expect_true(all(sim$min_de00 >= 0 & sim$mean_de00 >= sim$min_de00))
})
