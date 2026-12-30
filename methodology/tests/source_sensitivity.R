# Optional experiment with local covers. No downloads. Compare with frozen M05.
source("R/utils.R")
source("data-raw/scripts/01_preprocess.R")
source("R/extract.R")
args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args)) args[1] else "."
art <- read.csv("data-raw/metadata/artwork.csv", colClasses = "character")
sources <- file.path(root, art$file_path)
if (any(!file.exists(sources))) {
  stop("Falta la portada ", sources[which(!file.exists(sources))[1L]],
       ". Usa la carpeta privada de validación o ejecuta python3 ../chromesthesia-piloto.zip.",
       call. = FALSE)
}
ref <- read.csv("data-raw/experiments/hybrid_selected/hybrid_colors.csv")
test_source <- function(index) {
  id <- art$artwork_id[index]
  path <- file.path(root, art$file_path[index])
  stopifnot(digest::digest(file = path, algo = "sha256") == art$sha256[index])
  img <- working_image(path)
  # Cross-check the file loader against the original preprocessing script.
  px <- preprocess_artwork(path)
  stopifnot(identical(as.vector(t(img)), px$hex))
  do.call(rbind, lapply(c(5, 8, 12), function(k) {
    g <- ref[ref$artwork_id == id & ref$k == k, ]
    fit <- chroma_extract(img, k)
    D <- delta_matrix(farver::decode_colour(g$hex, to = "lab"),
                      farver::decode_colour(fit$hex, to = "lab"))
    # Symmetric Hausdorff distance. No forced matching by abundance rank.
    worst <- max(apply(D, 1, min), apply(D, 2, min))
    message(id, " k=", k, " Hausdorff=", round(worst, 3))
    data.frame(artwork_id = id, k, equal_set = setequal(g$hex, fit$hex),
               shared = length(intersect(g$hex, fit$hex)), hausdorff_de00 = worst,
               hex = paste(fit$hex, collapse = " "))
  }))
}
cores <- if (.Platform$OS.type == "windows") 1L else as.integer(Sys.getenv("CHROMA_CORES", "1"))
out <- do.call(rbind, parallel::mclapply(seq_len(nrow(art)), test_source, mc.cores = cores))
stopifnot(is.data.frame(out), nrow(out) == 27)
print(out[, 1:5])
dir.create("methodology/results", recursive = TRUE, showWarnings = FALSE)
write.csv(out, "methodology/results/reprocessed_sensitivity.csv", row.names = FALSE)
writeLines(c(capture.output(magick::magick_config()), capture.output(sessionInfo())),
           "methodology/results/reprocessed_environment.txt")
