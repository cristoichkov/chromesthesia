# Build the self-contained Spanish comparison viewer. Requires jsonlite and colorspace.
a <- read.csv("inst/extdata/albums.csv", encoding = "UTF-8")
c <- read.csv("inst/extdata/palettes.csv")
v <- read.csv("methodology/results/vision.csv")
m <- read.csv("data-raw/experiments/unified_evaluation_M05/unified_metrics.csv")
entries <- lapply(seq_len(nrow(m)), function(i) {
  r <- m[i, ]
  id <- a$album_id[match(r$artwork_id, a$artwork_id)]
  p <- c[c$album_id == id & c$method == r$method & c$k == r$k, ]
  q <- v[v$artwork_id == r$artwork_id & v$method == r$method & v$k == r$k, ]
  stopifnot(nrow(p) == r$k, nrow(q) == 4L)
  z <- p$hex[order(p$position)]
  list(id = id, method = r$method, k = r$k,
       error = r$mean_delta_e, rare = r$minority_mean_delta_e,
       original = z, protan = colorspace::protan(z),
       deutan = colorspace::deutan(z), tritan = colorspace::tritan(z),
       checks = q[c("condition", "i", "j", "min_de00")])
})
data <- jsonlite::toJSON(list(albums = a[1:4], palettes = entries),
                         auto_unbox = TRUE, digits = 5)
template <- readLines("methodology/gallery.html.in", encoding = "UTF-8")
logo_path <- "man/figures/logo.png"
logo <- readBin(logo_path, "raw", n = file.size(logo_path))
encoded <- gsub("[[:space:]]", "", jsonlite::base64_enc(logo))
template <- sub("LOGO_PNG", encoded, template, fixed = TRUE)
template[template == "/* DATA */"] <- paste0("const data = ", data, ";")
writeLines(template, "methodology/results/galeria.html", useBytes = TRUE)
