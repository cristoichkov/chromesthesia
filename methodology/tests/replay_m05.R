# Compare M05 with the original pilot from preprocessed pixel tables.
# Pass the path of the original project as the first positional argument.
source("R/utils.R")
source("R/extract.R")
args <- commandArgs(trailingOnly = TRUE)
root <- if (length(args)) args[1] else "."
path <- file.path(root, "data-raw/experiments")
ref <- read.csv(file.path(path, "hybrid_selected/hybrid_colors.csv"))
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
stopifnot(all(out$same_hex), all(out$same_order), all(out$max_abs_diff < 1e-8))
