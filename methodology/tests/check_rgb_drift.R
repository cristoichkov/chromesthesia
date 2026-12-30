# Compare every pixel to the pilot after reprocessing local source files.
source("data-raw/scripts/01_preprocess.R")
args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args)) args[1] else "."
art <- read.csv("data-raw/metadata/artwork.csv", colClasses = "character")
sources <- file.path(root, art$file_path)
if (any(!file.exists(sources))) {
  stop("Falta la portada ", sources[which(!file.exists(sources))[1L]],
       ". Usa la carpeta privada de validación o ejecuta python3 ../chromesthesia-piloto.zip.",
       call. = FALSE)
}
rgb <- c("R", "G", "B")
compare_rgb <- function(i) {
  id <- art$artwork_id[i]
  path <- file.path(root, art$file_path[i])
  stopifnot(digest::digest(file = path, algo = "sha256") == art$sha256[i])
  before <- readRDS(file.path(root, "data-raw/experiments/preprocessed", paste0(id, ".rds")))
  after <- preprocess_artwork(path)
  stopifnot(identical(before$x, after$x), identical(before$y, after$y))
  delta <- abs(as.matrix(before[, rgb]) - as.matrix(after[, rgb]))
  n <- nrow(delta)
  different <- sum(rowSums(delta) != 0L)
  data.frame(artwork_id = id, pixels = n, different = different,
             pct_different = 100 * different/n, max_channel_change = max(delta))
}
out <- do.call(rbind, lapply(seq_len(nrow(art)), compare_rgb))
print(out)
message(sum(out$different), " of ", sum(out$pixels), " pixels changed (",
        round(100 * sum(out$different) / sum(out$pixels), 3), "%).")
dir.create("methodology/results", recursive = TRUE, showWarnings = FALSE)
write.csv(out, "methodology/results/rgb_drift.csv", row.names = FALSE)
