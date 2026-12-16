source("data-raw/scripts/01_preprocess.R")
source("data-raw/scripts/03_baseline_methods.R")

# Synthetic image with three known colors

reference <- array(
  0,
  dim = c(30, 30, 3)
)

reference[, 1:15, 1] <- 1
reference[, 16:25, 2] <- 1
reference[, 26:30, 3] <- 1

path <- tempfile(fileext = ".png")

png::writePNG(reference, path)

pixels <- preprocess_artwork(
  path,
  size = 30L
)

unlink(path)

for (space in c("rgb", "lab")) {

  palette <- extract_baseline(
    pixels,
    k = 3L,
    color_space = space
  )

  print(palette)

  stopifnot(
    setequal(
      palette$hex,
      c("#FF0000", "#00FF00", "#0000FF")
    ),
    isTRUE(all.equal(
      palette$abundance,
      c(1/2, 1/3, 1/6)
    ))
  )

  repeated <- extract_baseline(
    pixels,
    k = 3L,
    color_space = space
  )

  stopifnot(
    identical(palette, repeated)
  )

  cat(space, ": PASS\n")
}

cat("\nBaseline methods validation: PASS\n")
