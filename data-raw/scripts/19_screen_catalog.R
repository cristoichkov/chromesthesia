# Offline evaluation of the 135 original palettes only.
source("R/utils.R")
source("R/diagnostics.R")
ref <- "data-raw/experiments/unified_evaluation_M05"
d <- read.csv(file.path(ref, "standardized_abundance.csv"))
m <- read.csv(file.path(ref, "unified_metrics.csv"))
out <- do.call(rbind, lapply(split(d, d$experiment_id), function(g) {
  g <- g[order(g$position), ]
  z <- chroma_check(g$hex, simulate = TRUE)
  r <- m[m$experiment_id == g$experiment_id[1], ]
  stopifnot(nrow(r) == 1L, abs(z$min_de00[1] - r$min_pairwise_delta_e) < 1e-7)
  data.frame(artwork_id = g$artwork_id[1], method = g$method[1], k = g$k[1],
             z, closest_original_i = g$hex[z$i], closest_original_j = g$hex[z$j])
}))
stopifnot(nrow(out) == 4L * nrow(m), !anyNA(out))
dir.create("methodology/results", recursive = TRUE, showWarnings = FALSE)
write.csv(out, "methodology/results/vision.csv", row.names = FALSE)
groups <- split(out, list(out$method, out$condition))
summary_table <- do.call(rbind, lapply(groups, function(z) {
  data.frame(method = z$method[1], condition = z$condition[1],
             n = nrow(z), median_min = median(z$min_de00), worst_min = min(z$min_de00),
             count_under_2 = sum(z$min_de00 < 2), count_under_5 = sum(z$min_de00 < 5))
}))
print(summary_table)
write.csv(summary_table, "methodology/results/vision_summary.csv", row.names = FALSE)
cat("Simulation severity 1, linear RGB; counts are descriptive, not pass/fail.\n")
