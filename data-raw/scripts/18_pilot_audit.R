# Chromesthesia | Independent audit of the archived M05 pilot (base R).
# Run from project root: Rscript --vanilla data-raw/scripts/18_pilot_audit.R
# No images, network, packages, RNG or refitting. These descriptive results
# are conditional on nine development artworks. Sizes are repeated measures.
# Positive deltas = M05 minus M02, in original metric units. Only a larger
# min_pairwise_delta_e is desirable. Percentages are paired changes, not
# percent changes of averages. grid_size = 16 matches script 15.

local({
  read_result <- function(folder, file) {
    path <- file.path("data-raw", "experiments", folder, paste0(file, ".csv"))
    if (!file.exists(path)) stop("Missing input: ", path)
    read.csv(path, stringsAsFactors = FALSE, check.names = FALSE)
  }
  output <- "methodology/results/audit"
  tol <- 1e-8
  objectives <- c("mean_delta_e", "min_pairwise_delta_e",
                  "balanced_mean_delta_e", "minority_mean_delta_e",
                  "regional_p95_error", "contrast_mean_delta_e",
                  "saliency_mean_delta_e")
  maximize <- "min_pairwise_delta_e"
  key <- function(x) paste(x$artwork_id, x$k, sep = "/")
  config <- function(x) paste(x$profile, x$lambda, x$tau, sep = "/")
  stack <- function(x, f) {
    out <- do.call(rbind, lapply(x, f))
    row.names(out) <- NULL
    out
  }
  refdir <- "unified_evaluation_M05"
  metrics <- read_result(refdir, "unified_metrics")
  spa <- read_result(refdir, "unified_spatial_metrics")
  reg <- read_result(refdir, "regression_validation")
  checks <- read_result("hybrid_extraction", "extraction_validation")
  cfg <- read_result("hybrid_selected", "selected_configuration")
  grid <- read_result("hybrid_pareto", "relative_objectives")
  saved <- read_result("hybrid_pareto", "global_pareto")
  loo <- read_result("hybrid_pareto", "leave_one_artwork_out")

  spa <- spa[spa$grid_size == 16, ]
  stopifnot(!anyDuplicated(spa$experiment_id),
            !anyDuplicated(metrics$experiment_id),
            setequal(spa$experiment_id, metrics$experiment_id),
            nrow(reg) > 0L, all(reg$passed),
            all(checks$M03_reference_passed), all(checks$M04_reference_passed),
            nrow(cfg) == 1L, setequal(unique(grid$objective), objectives),
            all(grid$reference_value > 0), all(grid$value > 0))
  idx <- match(metrics$experiment_id, spa$experiment_id)
  metrics$regional_p95_error <- spa$regional_p95_error[idx]
  ids <- sort(unique(metrics$artwork_id))
  sizes <- sort(unique(metrics$k))
  stopifnot(all(is.finite(as.matrix(metrics[objectives]))),
            all(table(metrics$artwork_id, metrics$k, metrics$method) == 1))
  m2 <- metrics[metrics$method == "M02", ]
  m2 <- m2[order(m2$artwork_id, m2$k), ]
  m5 <- metrics[metrics$method == "M05", ]
  m5 <- m5[match(key(m2), key(m5)), ]
  stopifnot(nrow(m2) > 0, identical(key(m2), key(m5)),
            !anyDuplicated(key(checks)), setequal(key(m2), key(checks)),
            !anyDuplicated(key(loo)), setequal(key(m2), key(loo)))

  # One independent unit is an artwork. Diagnose leverage at both levels.
  pairs <- stack(objectives, function(j) {
    a <- m2[[j]]
    b <- m5[[j]]
    d <- b - a
    improvement <- if (j == maximize) d else -d
    data.frame(artwork_id = m2$artwork_id, k = m2$k, metric = j,
               preferred = if (j == maximize) "higher" else "lower",
               M02 = a, M05 = b, delta = d, pct = 100 * d / a,
               outcome = ifelse(abs(d) <= tol, "tie",
                                ifelse(improvement > 0, "better", "worse")))
  })
  summarize <- function(p) {
    stack(objectives, function(j) {
      x <- p[p$metric == j, ]
      data.frame(metric = j, n_artworks = length(unique(x$artwork_id)),
                 n_pairs = nrow(x), mean_M02 = mean(x$M02), mean_M05 = mean(x$M05),
                 mean_delta = mean(x$delta), median_delta = median(x$delta),
                 mean_pct = mean(x$pct), median_pct = median(x$pct),
                 better = sum(x$outcome == "better"), ties = sum(x$outcome == "tie"),
                 worse = sum(x$outcome == "worse"))
    })
  }
  by_size <- stack(sizes, function(s) {
    cbind(k = s, summarize(pairs[pairs$k == s, ]))
  })
  by_art <- stack(ids, function(id) {
    cbind(artwork_id = id, summarize(pairs[pairs$artwork_id == id, ]))
  })
  omit_art <- stack(ids, function(id) {
    cbind(omitted_artwork_id = id, summarize(pairs[pairs$artwork_id != id, ]))
  })
  influence <- stack(objectives, function(j) {
    x <- pairs[pairs$metric == j, ]
    i <- which.max(abs(x$pct))
    data.frame(metric = j, largest_abs_pct_artwork = x$artwork_id[i],
               k = x$k[i], M02 = x$M02[i], M05 = x$M05[i],
               pct_at_pair = x$pct[i], mean_pct_all = mean(x$pct),
               mean_pct_excluding_pair = mean(x$pct[-i]),
               mean_pct_excluding_artwork = mean(x$pct[x$artwork_id != x$artwork_id[i]]))
  })
  deltas <- as.matrix(m5[objectives] - m2[objectives])
  avg <- rowsum(deltas, m2$artwork_id) / length(sizes)
  correlations <- stack(c("pearson", "spearman"), function(kind) {
    ij <- combn(seq_along(objectives), 2)
    data.frame(type = kind, metric_1 = objectives[ij[1, ]], metric_2 = objectives[ij[2, ]],
               paired_deltas = cor(deltas, method = kind)[t(ij)],
               artwork_mean_deltas = cor(avg, method = kind)[t(ij)])
  })

  # Verify the full factorial design and reproduce script 15 independently.
  grid$case <- key(grid)
  grid$setting <- config(grid)
  settings <- unique(grid$setting)
  stopifnot(setequal(grid$case, key(m2)),
            all(table(grid$case, grid$objective, grid$setting) == 1),
            !anyDuplicated(config(saved)), setequal(config(saved), settings),
            config(cfg) %in% settings, all(checks$n_configurations == length(settings)))
  match_case <- function(z) cbind(match(z$case, key(m2)), match(z$objective, objectives))
  selected <- grid[grid$setting == config(cfg), ]
  stopifnot(max(abs(grid$reference_value - as.matrix(m2[objectives])[match_case(grid)])) < tol,
            max(abs(selected$value - as.matrix(m5[objectives])[match_case(selected)])) < tol)
  direction <- ifelse(grid$objective == maximize, -1, 1)
  grid$loss_unit <- direction * (grid$value - grid$reference_value)
  grid$loss_ratio <- grid$loss_unit / grid$reference_value
  grid$loss_log <- direction * log(grid$value / grid$reference_value)
  stopifnot(max(abs(grid$relative_loss - grid$loss_ratio)) < tol)

  # Apply the same per-objective range normalization *including* M02.
  # The reference is displayed here as a candidate solely for sensitivity.
  # A score of zero on an objective is best, one is worst within this grid.
  score <- function(z, variable = "loss_ratio", reducer = mean, omit = NULL) {
    mat <- tapply(z[[variable]], list(z$setting, z$objective), reducer)
    mat <- mat[, setdiff(objectives, omit), drop = FALSE]
    mat <- rbind(mat, M02 = 0)
    stopifnot(all(is.finite(mat)))
    regret <- apply(mat, 2, function(x) {
      span <- diff(range(x))
      if (span <= 1e-10) rep(0, length(x)) else (x - min(x)) / span
    })
    scores <- data.frame(setting = rownames(mat), mean_regret = rowMeans(regret),
                         max_regret = apply(regret, 1, max), row.names = NULL)
    scores[order(scores$mean_regret, scores$max_regret, scores$setting), ]
  }
  best_hybrid <- function(r) r[r$setting != "M02", ][1, , drop = FALSE]
  main <- score(grid)
  audit <- main[match(config(saved), main$setting), ]
  stopifnot(max(abs(audit$mean_regret - saved$mean_regret)) < tol,
            max(abs(audit$max_regret - saved$max_regret)) < tol,
            best_hybrid(main)$setting == config(cfg))
  sensitivity <- function(scenario, score_table) {
    data.frame(scenario = scenario, rank_including_reference = seq_len(nrow(score_table)),
               score_table, row.names = NULL)
  }
  rankings <- rbind(
    sensitivity("mean_relative", main),
    sensitivity("median_relative", score(grid, reducer = median)),
    sensitivity("mean_native_units", score(grid, "loss_unit")),
    sensitivity("mean_log_ratio", score(grid, "loss_log")),
    stack(objectives, function(j) {
      sensitivity(paste0("omit_", j), score(grid, omit = j))
    }),
    stack(sizes, function(s) {
      sensitivity(paste0("k_", s), score(grid[grid$k == s, ]))
    })
  )
  # Re-select without each artwork, then recover its archived test losses.
  internal <- stack(ids, function(id) {
    r <- score(grid[grid$artwork_id != id, ])
    picked <- best_hybrid(r)
    held <- grid[grid$artwork_id == id & grid$setting == picked$setting, ]
    prev <- loo[loo$artwork_id == id, ]
    indices <- cbind(match(held$k, prev$k), match(held$objective, objectives))
    stopifnot(all(config(prev) == picked$setting),
              max(abs(held$loss_ratio - as.matrix(prev[objectives])[indices])) < tol)
    data.frame(held_out = id, selected_hybrid = picked$setting,
               winner_including_reference = r$setting[1],
               train_hybrid_mean_regret = picked$mean_regret,
               train_ref_mean_regret = r$mean_regret[r$setting == "M02"])
  })

  # Change lambda alone within the chosen weighting profile and tau.
  # Positive = larger evaluated value vs lambda=0. The hybrid optimizer
  # is greedy. Penalization need not monotonically improve every case.
  g <- grid[grid$profile == cfg$profile & grid$tau == cfg$tau, ]
  ablate <- stack(sort(unique(g$lambda)), function(lam) {
    stack(objectives, function(j) {
      x <- g[g$objective == j & g$lambda == lam, ]
      b <- g[g$objective == j & g$lambda == 0, ]
      b <- b[match(x$case, b$case), ]
      stopifnot(identical(x$case, b$case))
      d <- x$value - b$value
      gain <- if (j == maximize) d else -d
      data.frame(profile = cfg$profile, tau = cfg$tau, lambda = lam,
                 metric = j, n_pairs = nrow(x),
                 changed_palettes = sum(x$unique_palette_id != b$unique_palette_id),
                 mean_at_lambda = mean(x$value), mean_delta_vs_zero = mean(d),
                 median_delta_vs_zero = median(d), better = sum(gain > tol),
                 ties = sum(abs(gain) <= tol), worse = sum(gain < -tol))
    })
  })
  validation <- data.frame(
    artworks = length(ids), sizes = length(sizes), methods = length(unique(metrics$method)),
    pairs = nrow(m2), hybrid_settings = length(settings),
    distinct_palettes = length(unique(grid$unique_palette_id)),
    saved_pareto_hybrid = sum(saved$pareto_hybrid),
    saved_pareto_plus_M02_hybrids = sum(saved$pareto_with_M02),
    saved_M02_nondominated = all(saved$M02_nondominated),
    saved_regression_passed = sum(reg$passed), saved_M03_controls = sum(checks$M03_reference_passed),
    saved_M04_controls = sum(checks$M04_reference_passed),
    selected = config(cfg), folds_matching_selected = sum(internal$selected_hybrid == config(cfg)),
    max_saved_mean_regret_diff = max(abs(audit$mean_regret - saved$mean_regret)))
  reports <- list(validation = validation, paired_deltas = pairs,
                  overall = summarize(pairs), by_artwork = by_art, by_size = by_size,
                  omit_artwork_fixed_M05 = omit_art, largest_relative_change = influence,
                  delta_correlations = correlations, regret_sensitivity = rankings,
                  internal_reselection = internal, lambda_ablation = ablate)

  # Avoid modifying any prior file. Repeated runs check numeric equivalence
  # with archived reports, accommodating ordinary round-off across platforms.
  dir.create(output, recursive = TRUE, showWarnings = FALSE)
  paths <- file.path(output, paste0(names(reports), ".csv"))
  exists <- file.exists(paths)
  for (i in which(exists)) {
    old <- read.csv(paths[i], stringsAsFactors = FALSE, check.names = FALSE)
    new <- reports[[i]]
    rownames(new) <- NULL
    if (!isTRUE(all.equal(old, new, tolerance = 1e-9, check.attributes = FALSE))) {
      stop("Report differs, no files replaced. Move old audit reports before re-running: ", paths[i])
    }
  }
  for (i in which(!exists)) write.csv(reports[[i]], paths[i], row.names = FALSE)
  print(validation, row.names = FALSE)
  print(reports$overall, row.names = FALSE, digits = 5)
  message("Audit passed. ", sum(!exists), " new and ", sum(exists), " verified reports in ", output)
})
