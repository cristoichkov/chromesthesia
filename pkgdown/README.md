# Building the Chromesthesia documentation

Run the commands below from the root of the 0.2.0 checkout. Use R 4.1 or
later, Pandoc and a working installation of ImageMagick for the R package
`magick`. These examples were tested with R 4.5.0, pkgdown 2.1.1,
ggplot2 4.0.5 and colorspace 2.1-1.

Install the documentation dependencies once in R.

```r
install.packages(c("pkgdown", "knitr", "rmarkdown", "jsonlite", "magick",
                   "colorspace", "ggplot2", "farver", "withr", "fs", "xml2", "yaml"))
```

Build from a shell. Local previews omit online source links. Once the site
sources are in the repository, set the optional environment variable
`CHROMESTHESIA_REF` to the appropriate branch or commit to add these links.

```sh
Rscript pkgdown/build.R
```

Open `docs/index.html` locally or serve `docs/` with a local web server.
Building the site never deploys it. The GitHub Pages URL in the configuration
is the intended base for the sitemap and social metadata.

## How the build works

The build script stages the package, its vignette and the site sources in a
temporary directory. It supplies the planned site URL to that copy, generates
the browser icons locally and uses the installed catalog to populate the
featured palettes. It prepends a short example to the web copy of the
introductory vignette. This keeps the offline vignette and package data intact.

The article chunks call the R functions during the build. The gallery
embeds 135 original palettes. The accessibility page embeds the original
and three simulated views for 495 selections of 2–12 colors, including
derived subsets. JavaScript computes contrast from sRGB for white or black
backgrounds. The browser needs neither an R server nor a remote data source.

The build checks page headings and local file links before copying the
generated site into `docs/`. Both `docs/` and these site-only sources are
excluded from the R source archive. Keep `docs/` untracked. Before publication,
check the installation ref, repository visibility, site URL and release
number on the home page.
