# Chromesthesia <img src="man/figures/logo.png" align="right" width="164" alt="Chromesthesia" />

**Color palettes from album art.**

Extract a discrete palette from your own image, compare five extraction
methods on nine albums, and check the closest pair of colors before
making a plot. **Experimental · 0.2.0**. The catalog works offline.

[Guía en español](LEEME.md) · [Pilot methods](methodology/REPRODUCIR.md)

![Sepal measurements for 150 iris flowers, with species encoded by shape and the Volta palette](man/figures/iris.png)

## Install from GitHub

```r
install.packages(c("remotes", "ggplot2"))
remotes::install_github("cristoichkov/chromesthesia", build_vignettes = TRUE,
                         dependencies = TRUE, upgrade = "never")
library(chromesthesia)
```

Building the vignette requires Pandoc. For a minimal installation use
`remotes::install_github("cristoichkov/chromesthesia")`.

## Install from a source archive

From the directory containing the archive, run the following in R.

```r
install.packages(c("farver", "withr", "ggplot2", "colorspace", "magick"))
install.packages("chromesthesia_0.2.0.tar.gz", repos = NULL, type = "source")
library(chromesthesia)
```

The core needs R >= 4.1, farver >= 2.1.0 and withr >= 3.0.0. ggplot2 is
optional for scales, colorspace for simulations and magick for local files.
Source installation of magick may require ImageMagick development libraries.

## Try it

```r
chroma_albums()[, 1:4]
p <- chroma_palette("king_crimson_in_the_court", n = 5)
barplot(c(5, 7, 3, 4, 6), col = p, names.arg = LETTERS[1:5])
chroma_check(p, simulate = TRUE)

library(ggplot2)
ggplot(iris, aes(Sepal.Length, Sepal.Width, colour = Species, shape = Species)) +
  geom_point(size = 2.5) +
  scale_colour_chroma("Volta", limits = levels(iris$Species)) +
  theme_minimal()

img <- matrix(rep(c("#291945", "#DA715A", "#F9DB9A"), each = 12), 6)
chroma_extract(img, 2)
# For a local file you own, use chroma_extract("cover.png", n = 5).
vignette("chromesthesia", package = "chromesthesia")
```

## What the catalog contains

There are 135 original palettes (nine artworks, five methods, three sizes).
M01 is RGB k-means, M02 is CIELAB k-means, M03 is spatial, M04 uses
saliency and M05 is the hybrid pilot. Only M05 is exposed for new images.
Study scripts implement all five methods. The native sizes 5, 8 and 12
were fitted separately. Other sizes up to 12 are deterministic subsets,
not interpolations. Use fixed limits when comparing panels. The package is
for nominal categories. Pairwise distances and color vision simulations
do not certify legibility. Supplement color with shapes, labels or linetypes.

## Reproducibility and citation

The same nine covers were used to tune and evaluate M05. Performance on
independent images remains untested. Image decoding and resizing can change
the palette. Record the input, package version and `sessionInfo()`.
Use `citation("chromesthesia")` for the software reference.

## Development

From the source project, run `Rscript data-raw/scripts/17_build_catalog.R`
to regenerate installed data from the archived benchmark. Run
`Rscript data-raw/scripts/18_pilot_audit.R` to check the pilot.
The full project contains a Spanish guide in `LEEME.md` and technical
notes in `methodology/REPRODUCIR.md`. The installed package excludes
the research directories, source images and pixel tables.

## Credits

Software under the MIT license. Album titles and artists identify the
visual sources. MusicBrainz and the Cover Art Archive supplied identifiers
for the original editions. Copyright in cover artwork remains with its
respective owners. No affiliation or endorsement is implied.
