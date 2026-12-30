# Run from the package root with Rscript pkgdown/build.R.
# Build from a clean snapshot so private working files and research notes
# never become web pages. Keep the release metadata and working tree intact.
build_docs <- function() {
  options(warn = 1)
  needs <- c("pkgdown", "knitr", "rmarkdown", "jsonlite", "magick", "colorspace",
             "ggplot2", "farver", "withr", "fs", "xml2", "yaml")
  missing <- needs[!vapply(needs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) stop("Install these packages first: ", paste(missing, collapse = ", "))
  stopifnot(file.exists("_pkgdown.yml"), rmarkdown::pandoc_available())
  site <- tempfile("chromesthesia-site-")
  dir.create(site)
  on.exit(unlink(site, recursive = TRUE), add = TRUE)
  items <- c("DESCRIPTION", "LICENSE", "LICENSE.md", "NAMESPACE", "R", "man",
             "NEWS.md", "inst", "vignettes", "_pkgdown.yml", "pkgdown", ".Rbuildignore")
  stopifnot(all(file.copy(items, site, recursive = TRUE)))
  meta <- yaml::read_yaml("_pkgdown.yml")
  desc <- file.path(site, "DESCRIPTION")
  fields <- readLines(desc)
  fields <- sub("^URL: (.*)$", paste0("URL: \\1, ", meta$url), fields)
  writeLines(fields, desc)
  # The package vignette remains usable offline. Give its web copy a short title.
  path <- file.path(site, "vignettes", "chromesthesia.Rmd")
  article <- readLines(path)
  article[grepl("^title:", article)] <- 'title: "Get started"'
  article <- sub("VignetteIndexEntry[{].*[}]", "VignetteIndexEntry{Get started}", article)
  article <- article[!grepl('^<img src=".*/logo.png"', article)]
  first <- which(article == "## Choose a visual source")[1]
  stopifnot(!is.na(first))
  article <- append(article, c(
    "After [installation](../index.html#installation), use the exact album title",
    "or its identifier. Start with five colors from *Volta*.",
    "", "```{r first-palette}", "library(chromesthesia)",
    'chroma_palette("Volta", n = 5)', "```", "",
    "The [Album gallery](albums.html) lets you copy other palettes directly.",
    ""), after = first - 1L)
  writeLines(article, path)
  # Generate local browser icons from the package logo, without network requests.
  icons <- file.path(site, "pkgdown", "favicon")
  dir.create(icons, showWarnings = FALSE)
  logo <- magick::image_read("man/figures/logo.png")
  for (size in c(16, 32, 60, 76, 120, 180)) {
    stem <- if (size <= 32) "favicon" else "apple-touch-icon"
    name <- if (size == 180) "apple-touch-icon.png" else
      sprintf("%s-%dx%d.png", stem, size, size)
    icon <- magick::image_resize(logo, sprintf("%dx%d", size, size))
    magick::image_write(icon, file.path(icons, name))
    if (size == 32) magick::image_write(icon, file.path(icons, "favicon.ico"), format = "ico")
  }
  # The featured strip uses the same five colors as the package, in source order.
  albums <- read.csv("inst/extdata/albums.csv", encoding = "UTF-8")
  d <- read.csv("inst/extdata/palettes.csv")
  d <- d[d$k == 5 & d$method == "M05", ]
  d <- d[order(d$position), ]
  albums$colors <- unname(split(d$hex, factor(d$album_id, levels = albums$album_id)))
  stopifnot(all(lengths(albums$colors) == 5))
  home <- file.path(site, "pkgdown", "index.md")
  json <- jsonlite::toJSON(albums[c("album_id", "album", "artist", "year", "colors")])
  cat('\n<script type="application/json" id="features">', json, '</script>\n',
      file = home, append = TRUE, sep = "")
  ref <- Sys.getenv("CHROMESTHESIA_REF", "")
  repo <- "https://github.com/cristoichkov/chromesthesia/"
  urls <- list(home = repo)
  if (nzchar(ref)) urls$source <- paste0(repo, "blob/", ref, "/")
  settings <- list(repo = list(url = urls))
  pkgdown::build_site(pkg = site, override = settings, preview = FALSE,
                      new_process = FALSE, install = TRUE)
  out <- file.path(site, "docs")
  # Relative targets keep pkgdown aliases usable from an extracted ZIP.
  pages <- list.files(out, "\\.html$", recursive = TRUE)
  for (page in pages) {
    path <- file.path(out, page)
    head <- readLines(path, n = 5L, warn = FALSE)
    if (!any(grepl('http-equiv="refresh"', head, fixed = TRUE))) next
    html <- readLines(path, warn = FALSE)
    base <- as.character(fs::path_rel(out, start = dirname(path)))
    html <- gsub(meta$url, paste0(base, "/"), html, fixed = TRUE)
    writeLines(html, path)
  }
  stopifnot(all(c("index.html", "authors.html", "news/index.html", "reference/index.html",
                  paste0("articles/", c("albums", "science", "chromesthesia", "methods", "access"), ".html")) %in% pages))
  for (page in setdiff(pages, "404.html")) {
    doc <- xml2::read_html(file.path(out, page), encoding = "UTF-8")
    if (!length(xml2::xml_find_all(doc, "//meta[@http-equiv='refresh']"))) {
      head <- xml2::xml_text(xml2::xml_find_first(doc, "//h1"), trim = TRUE)
      if (is.na(head) || !nzchar(head)) stop("Missing heading in ", page)
    }
    links <- c(xml2::xml_attr(xml2::xml_find_all(doc, "//a[@href] | //link[@href]"), "href"),
               xml2::xml_attr(xml2::xml_find_all(doc, "//img[@src] | //script[@src]"), "src"))
    links <- unique(sub("[?#].*$", "", links))
    links <- links[nzchar(links) & !grepl("^([a-zA-Z]+:|//)", links)]
    bad <- links[!file.exists(file.path(out, dirname(page), links))]
    if (length(bad)) stop("Missing in ", page, ": ", paste(bad, collapse = ", "))
  }
  fs::dir_copy(out, "docs", overwrite = TRUE)
  message("Ready: docs/index.html")
}
build_docs()
