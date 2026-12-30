# Compare M05 with the original pilot from preprocessed pixel tables.
# Pass the path of the original project as the first positional argument.
source("R/utils.R")
source("R/extract.R")
args <- commandArgs(trailingOnly = TRUE)
# The same raw data can produce different bins if direct HEX decoding
# returns a slightly negative L* for pure black. Keep the raw value visible.
hex_probe <- c("#000000", "#010101", "#FFFFFF")
direct <- farver::decode_colour(hex_probe, to = "lab")
fixed <- pilot_lab(farver::decode_colour(hex_probe, to = "rgb"))
probe <- data.frame(hex = hex_probe, L_direct = direct[, 1], L_pilot = fixed[, 1],
                    bin_direct = floor(direct[, 1] / 10), bin_pilot = floor(fixed[, 1] / 10))
cat(sprintf("Negro #000000 | L* directa = %.17g | L* corregida = %.17g | grupo L* %d -> %d\n",
            probe$L_direct[1], probe$L_pilot[1], probe$bin_direct[1], probe$bin_pilot[1]))
stopifnot(all(fixed[1, ] == 0), fixed[2, 1] > 0, all(fixed[, 1] >= 0 & fixed[, 1] <= 100))
if (identical(args, "--negro")) {
  print(probe, digits = 17)
  quit(save = "no", status = 0)
}
root <- if (length(args)) args[1] else "."
path <- file.path(root, "data-raw/experiments")
ref <- read.csv(file.path(path, "hybrid_selected/hybrid_colors.csv"))
needed <- file.path(path, "preprocessed", paste0(unique(ref$artwork_id), ".rds"))
if (any(!file.exists(needed))) {
  stop("No se encuentran todas las matrices originales en ", path,
       "/preprocessed. Usa la carpeta privada de validación como argumento o ejecuta ",
       "python3 ../chromesthesia-piloto.zip desde la copia de desarrollo.", call. = FALSE)
}
compare_one <- function(id) {
  px <- readRDS(file.path(path, "preprocessed", paste0(id, ".rds")))
  stopifnot(identical(px$x, rep(seq_len(max(px$x)), times = max(px$y))),
            identical(px$y, rep(seq_len(max(px$y)), each = max(px$x))))
  img <- matrix(px$hex, max(px$y), byrow = TRUE)
  do.call(rbind, lapply(c(5L, 8L, 12L), function(k) {
    g <- ref[ref$artwork_id == id & ref$k == k, ]
    fit <- chroma_extract(img, n = k)
    message(id, " k=", k, " ", sum(g$hex == fit$hex), " of ", k, " positions")
    data.frame(artwork_id = id, k, same_hex = identical(g$hex, fit$hex),
               same_order = identical(g$selection_order, fit$selection_order),
               max_abs_diff = max(abs(g$abundance - fit$abundance_de00)))
  }))
}
cores <- if (.Platform$OS.type == "windows") 1L else as.integer(Sys.getenv("CHROMA_CORES", "1"))
out <- do.call(rbind, parallel::mclapply(unique(ref$artwork_id), compare_one, mc.cores = cores))
stopifnot(is.data.frame(out), nrow(out) == 27)
print(out)
dir.create("methodology/results", recursive = TRUE, showWarnings = FALSE)
write.csv(out, "methodology/results/replay_m05.csv", row.names = FALSE)
write.csv(probe, "methodology/results/black_probe.csv", row.names = FALSE)
ok <- with(out, same_hex & same_order & max_abs_diff < 1e-8)
cat(sprintf("M05 | posiciones HEX %d/27 | orden de selección %d/27 | prueba estricta %d/27\n",
            sum(out$same_hex), sum(out$same_order), sum(ok)))
stopifnot(all(out$same_hex), all(out$same_order), all(out$max_abs_diff < 1e-8))
