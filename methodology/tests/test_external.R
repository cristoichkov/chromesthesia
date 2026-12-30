# Smoke test with an artificial raster. Not an independent study.
local({
  path <- tempfile("chromesthesia-")
  stopifnot(dir.create(path))
  on.exit(unlink(path, recursive = TRUE))
  img <- file.path(path, "synthetic.png")
  x <- outer(seq_len(512), seq_len(512), function(i,j)
    1 + (floor(i/40) + floor(j/33)) %% 16)
  tile <- matrix(grDevices::hcl.colors(16, "Spectral")[x], nrow = 512)
  magick::image_write(magick::image_read(as.raster(tile)), img, format = "png")
  manifest <- data.frame(artwork_id = "synthetic_01", artist_id = "fixture",
                         stratum = "synthetic_only", file_path = img,
                         sha256 = digest::digest(file = img, algo = "sha256"))
  csv <- file.path(path, "input.csv")
  write.csv(manifest, csv, row.names = FALSE)
  out <- file.path(path, "results")
  run <- function() system2(file.path(R.home("bin"), "Rscript"),
    c("--vanilla", "data-raw/scripts/20_external_validation.R",
      shQuote(csv), shQuote(out)))
  stopifnot(run() == 0)
  m <- read.csv(file.path(out, "metrics.csv"))
  paired <- read.csv(file.path(out, "paired.csv"))
  stopifnot(nrow(m) == 6L, all(m$status == "ok"), all(is.finite(m$global)),
            all(paired$complete), all(paired$k == c(5, 8, 12)),
            isTRUE(all.equal(paired$M05_minus_M02_global,
                             m$global[m$method == "M05"] - m$global[m$method == "M02"])))
  message("Synthetic external workflow: PASS")
})
