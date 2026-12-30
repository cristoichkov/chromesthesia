# Prospective, frozen M02 vs M05 benchmark on local images.
# Rscript data-raw/scripts/20_external_validation.R manifest.csv new-output-dir
# Paths in manifest are relative to project root or absolute. No downloads.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) stop("Supply a manifest CSV and a new output directory.")
dest <- args[2]
if (file.exists(dest)) stop("Choose a new output directory. Existing results are never overwritten.")
source("R/utils.R")
source("R/extract.R")
source("data-raw/scripts/03_baseline_methods.R")
source("data-raw/scripts/04_palette_metrics.R")
source("data-raw/scripts/05_extended_metrics.R")
for (p in c("farver", "magick", "digest", "tibble", "dplyr", "withr"))
  if (!requireNamespace(p, quietly = TRUE)) stop("Install ", p)
m <- read.csv(args[1], colClasses = "character", na.strings = c("", "NA"))
required <- c("artwork_id", "artist_id", "stratum", "file_path", "sha256")
stopifnot(nrow(m) > 0L, all(required %in% names(m)), !anyNA(m[required]),
          !anyDuplicated(m$artwork_id), !anyDuplicated(m$sha256),
          all(grepl("^[a-z0-9_-]+$", m$artwork_id)),
          all(grepl("^[a-f0-9]{64}$", m$sha256)),
          all(file.exists(m$file_path)), !any(dir.exists(m$file_path)))
pilot <- read.csv("data-raw/metadata/artwork.csv", colClasses = "character")
if (any(m$artwork_id %in% pilot$artwork_id) || any(m$sha256 %in% pilot$sha256))
  stop("Pilot ID or file in the proposed external set.")
for (i in seq_len(nrow(m))) {
  if (digest::digest(file = m$file_path[i], algo = "sha256") != m$sha256[i])
    stop("SHA-256 mismatch for ", m$artwork_id[i])
}
stopifnot(dir.create(dest, recursive = TRUE))
write.csv(m[setdiff(required, "file_path")], file.path(dest, "inventory.csv"), row.names = FALSE)
RNGkind("Mersenne-Twister", "Inversion", "Rejection")
fixed <- c(global = .35, balanced = .20, minority = .15, contrast = .10, saliency = .20)
source_files <- c("R/extract.R", "R/utils.R", file.path("data-raw/scripts",
  c("03_baseline_methods.R", "04_palette_metrics.R", "05_extended_metrics.R",
    "20_external_validation.R")))
digests <- vapply(source_files, function(f)
  digest::digest(file = f, algo = "sha256"), character(1))
write.csv(data.frame(script = source_files, sha256 = unname(digests)),
          file.path(dest, "implementation.csv"), row.names = FALSE)
evaluate_image <- function(i) {
  img <- working_image(m$file_path[i])
  hex <- as.vector(t(img))
  n_unique <- length(unique(hex))
  rgb <- farver::decode_colour(hex)
  lab <- farver::decode_colour(hex, to = "lab")
  px <- data.frame(hex, R = rgb[, 1], G = rgb[, 2], B = rgb[, 3],
                   L = lab[, 1], a = lab[, 2], b = lab[, 3],
                   chroma = sqrt(lab[, 2]^2 + lab[, 3]^2),
                   hue = (atan2(lab[, 3], lab[, 2]) * 180 / pi + 360) %% 360)
  hash <- digest::digest(as.raw(as.vector(t(rgb))), algo = "sha256", serialize = FALSE)
  if (hash %in% read.csv("methodology/config/pilot_rgb_sha256.csv",
                         colClasses = "character")[[4]])
    stop("Pilot pixels found in external data.")
  grid <- expand.grid(method = c("M02", "M05"), k = c(5L, 8L, 12L),
                      stringsAsFactors = FALSE)
  do.call(rbind, lapply(seq_len(nrow(grid)), function(j) {
    k <- grid$k[j]
    method <- grid$method[j]
    row <- data.frame(artwork_id = m$artwork_id[i], artist_id = m$artist_id[i],
                      stratum = m$stratum[i], pixel_sha256 = hash,
                      k, method, status = "ok", reason = "", hex = NA_character_,
                      global = NA_real_, balanced = NA_real_, minority = NA_real_,
                      minimum = NA_real_, n_minority_groups = NA_integer_)
    if (n_unique < k) {
      row$status <- "ineligible"
      row$reason <- "Fewer distinct colors than k"
      return(row)
    }
    tryCatch({
      cols <- if (method == "M02") {
        extract_baseline(px, k = k, color_space = "lab", seed = 42L)$hex
      } else {
        chroma_extract(img, n = k, seed = 42L, lambda = 10, tau = 5, weights = fixed)$hex
      }
      pal <- px[match(cols, hex), ]
      perf <- evaluate_palette(px, pal)
      ext <- evaluate_extended(px, pal)$metrics
      row$hex <- paste(cols, collapse = " ")
      row$global <- perf$mean_delta_e
      row$minimum <- perf$min_pairwise_delta_e
      row$balanced <- ext$balanced_mean_delta_e
      row$minority <- ext$minority_mean_delta_e
      row$n_minority_groups <- ext$n_minority_groups
      row
    }, error = function(e) {
      row$status <- "failed"
      row$reason <- conditionMessage(e)
      row
    })
  }))
}
results <- do.call(rbind, lapply(seq_len(nrow(m)), function(i) {
  message("External artwork ", i, "/", nrow(m), "   ", m$artwork_id[i])
  evaluate_image(i)
}))
stopifnot(nrow(results) == 6L * nrow(m))
if (anyDuplicated(results$pixel_sha256[seq(1L, nrow(results), by = 6L)]))
  stop("Repeated pixel matrix in external set. Review editions before analysis.")
write.csv(results, file.path(dest, "metrics.csv"), row.names = FALSE)
a <- results[results$method == "M02", ]
b <- results[results$method == "M05", ]
stopifnot(identical(a$artwork_id, b$artwork_id), identical(a$k, b$k))
paired <- a[c("artwork_id", "artist_id", "stratum", "k")]
paired$complete <- a$status == "ok" & b$status == "ok"
for (v in c("global", "balanced", "minority", "minimum"))
  paired[[paste0("M05_minus_M02_", v)]] <- b[[v]] - a[[v]]
write.csv(paired, file.path(dest, "paired.csv"), row.names = FALSE)
writeLines(c(capture.output(magick::magick_config()), capture.output(sessionInfo())),
           file.path(dest, "session.txt"))
if (any(results$status == "failed")) stop("Some extractions failed. Inspect metrics.csv.")
message("Completed. NA minority errors indicate no qualifying group or an incomplete fit.")
