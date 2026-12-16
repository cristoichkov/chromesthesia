library(magick)
library(png)
library(farver)

source("data-raw/scripts/01_preprocess.R")

# Known reference image

expected <- matrix(
  c(
    "#FF0000", "#00FF00", "#0000FF",
    "#FFFF00", "#FF00FF", "#00FFFF"
  ),
  nrow = 2,
  ncol = 3,
  byrow = TRUE
)

cat("\n1. Expected matrix:\n")
print(expected)

# Independent RGB array

reference <- array(
  0,
  dim = c(2, 3, 3)
)

for (y in 1:2) {
  for (x in 1:3) {

    reference[y, x, ] <-
      col2rgb(expected[y, x])[, 1] / 255
  }
}

path <- tempfile(fileext = ".png")

png::writePNG(reference, path)

# Verify independently written PNG

decoded <- png::readPNG(path)

stopifnot(
  identical(dim(decoded), dim(reference)),
  max(abs(decoded - reference)) < 1e-8
)

cat("\n2. Independent PNG validation: PASS\n")

# Inspect magick representation

img <- magick::image_read(path)

cat("\n3. Image information:\n")
print(image_info(img))

raster <- as.raster(img)

cat("\n4. Magick raster:\n")
print(as.matrix(raster))

cat("\n5. Raster dimensions:\n")
print(dim(raster))

# Inspect raw bitmap

bitmap <- magick::image_data(
  img,
  channels = "rgb"
)

cat("\n6. Bitmap dimensions:\n")
print(dim(bitmap))

cat("\n7. Individual bitmap channels:\n")

for (channel in 1:3) {

  cat("\nChannel:", channel, "\n")

  print(bitmap[channel, , ])
}

# Evaluate current preprocessing

pixels <- preprocess_artwork(
  path,
  size = 3L
)

comparison <- data.frame(
  x = pixels$x,
  y = pixels$y,
  expected = expected[
    cbind(pixels$y, pixels$x)
  ],
  observed = pixels$hex
)

comparison$match <-
  comparison$expected == comparison$observed

cat("\n8. Preprocessing comparison:\n")
print(comparison)

cat(
  "\nCorrect pixels:",
  sum(comparison$match),
  "/",
  nrow(comparison),
  "\n"
)

# Check original synthetic image constructor

old_path <- tempfile(fileext = ".png")

image_write(
  image_read(as.raster(expected)),
  old_path,
  format = "png"
)

old_decoded <- png::readPNG(old_path)

cat("\n9. Original test image constructor:\n")

if (identical(dim(old_decoded), dim(reference))) {

  cat(
    "Maximum RGB difference:",
    max(abs(old_decoded - reference)),
    "\n"
  )

} else {

  print(dim(old_decoded))
}

unlink(c(path, old_path))
