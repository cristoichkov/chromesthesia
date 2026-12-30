# Run after the frozen M05 benchmark. No network or image files needed.
read_pilot <- function(path) {
  read.csv(file.path("data-raw", path), stringsAsFactors = FALSE,
           colClasses = "character", fileEncoding = "UTF-8", na.strings = "")
}
albums <- read_pilot("metadata/albums.csv")
art <- read_pilot("metadata/artwork.csv")
art <- art[art$review_status == "accepted_pilot", ]
stopifnot(!anyDuplicated(albums$album_id), !anyDuplicated(art$album_id),
          !anyDuplicated(art$artwork_id), setequal(albums$album_id, art$album_id))
albums <- merge(albums[c("album_id", "artist", "album", "year", "genre")],
                art[c("album_id", "artwork_id", "release_mbid", "cover_art_id", "sha256")],
                by = "album_id", sort = FALSE)
albums$year <- as.integer(albums$year)
albums <- albums[order(albums$album_id, method = "radix"), ]
x <- read_pilot("experiments/unified_evaluation_M05/standardized_abundance.csv")
x$album_id <- albums$album_id[match(x$artwork_id, albums$artwork_id)]
x$k <- as.integer(x$k)
x$position <- as.integer(x$position)
x$abundance_de00 <- as.numeric(x$abundance_de00)
stopifnot(!anyNA(x), !anyNA(albums), all(grepl("^#[0-9A-F]{6}$", x$hex)),
          all(is.finite(x$abundance_de00)), all(x$abundance_de00 >= 0),
          all(x$experiment_id == paste0(x$artwork_id, "_", x$method, "_k", x$k)),
          setequal(unique(x$album_id), albums$album_id),
          setequal(x$method, sprintf("M%02d", 1:5)), setequal(x$k, c(5, 8, 12)))
groups <- split(x, x$experiment_id)
stopifnot(length(groups) == nrow(albums) * 5 * 3)
for (g in groups) {
  stopifnot(identical(sort(g$position), seq_len(g$k[1])), !anyDuplicated(g$hex),
            abs(sum(g$abundance_de00) - 1) < 1e-8)
}
x <- x[order(x$album_id, x$method, x$k, x$position, method = "radix"),
       c("album_id", "method", "k", "position", "hex", "abundance_de00")]
out <- "inst/extdata"
dir.create(out, recursive = TRUE, showWarnings = FALSE)
write.csv(albums, file.path(out, "albums.csv"), row.names = FALSE, fileEncoding = "UTF-8")
write.csv(x, file.path(out, "palettes.csv"), row.names = FALSE)
message(nrow(albums), " albums, ", length(groups), " palettes, ", nrow(x), " entries.")
