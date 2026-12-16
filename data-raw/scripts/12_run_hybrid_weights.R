# Chromesthesia
# Comparative hybrid weight characterization
# Version: 0.1.0

library(dplyr)
library(tidyr)
library(readr)
library(purrr)
library(future)
library(furrr)

source("data-raw/scripts/00_parallel.R")
source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/08_spatial_extraction.R")
source("data-raw/scripts/12_hybrid_weights.R")


compare_weights <- function(W) {

  pairs <- combn(
    colnames(W),
    2,
    simplify = FALSE
  )

  map_dfr(pairs, function(pair) {

    x <- W[, pair[1]]
    y <- W[, pair[2]]

    cosine <- sum(x * y) /
      sqrt(sum(x^2) * sum(y^2))

    tibble(
      criterion_a = pair[1],
      criterion_b = pair[2],
      cosine_similarity = cosine,
      total_variation = sum(abs(x - y)) / 2,
      max_absolute_difference = max(abs(x - y))
    )
  })
}


main <- function() {

  experiment_dir <- "data-raw/experiments"

  output_dir <- file.path(
    experiment_dir,
    "hybrid_weights"
  )

  dir.create(
    output_dir,
    recursive = TRUE,
    showWarnings = FALSE
  )

  config <- read_csv(
    "methodology/config/hybrid_extraction.csv",
    col_types = cols(.default = col_character())
  )

  parameters <- setNames(
    config$value,
    config$parameter
  )

  profiles <- read_csv(
    "methodology/config/hybrid_profiles.csv",
    show_col_types = FALSE
  )

  artwork <- read_csv(
    "data-raw/metadata/artwork.csv",
    show_col_types = FALSE
  ) |>
    filter(review_status == "accepted_pilot") |>
    arrange(artwork_id)

  stopifnot(
    nrow(artwork) == 9L,
    nrow(profiles) == 6L,
    !anyDuplicated(profiles$profile)
  )

  workers <- configure_parallel(nrow(artwork))

  on.exit(shutdown_parallel(), add = TRUE)

  elapsed <- system.time({

    results <- future_map(
      artwork$artwork_id,

      function(id) {

        message(
          "Artwork: ", id,
          " | PID: ", Sys.getpid()
        )

        pixels <- readRDS(
          file.path(
            experiment_dir,
            "preprocessed",
            paste0(id, ".rds")
          )
        )

        saliency <- readRDS(
          file.path(
            experiment_dir,
            "saliency_maps",
            paste0(id, ".rds")
          )
        )

        contrast <- compute_local_contrast(pixels)

        pixels$pixel_index <- seq_len(nrow(pixels))

        grid <- as.integer(parameters[["grid_size"]])

        RNGkind(
          kind = "Mersenne-Twister",
          normal.kind = "Inversion",
          sample.kind = "Rejection"
        )

        training <- sample_spatial_pixels(
          pixels,
          grid_size = grid,
          sample_size = as.integer(
            parameters[["sample_size"]]
          ),
          seed = as.integer(parameters[["seed"]])
        )

        result <- build_hybrid_weights(
          pixels = pixels,
          training = training,
          saliency_map = saliency,
          local_contrast = contrast,
          bin_width = as.numeric(
            parameters[["lab_bin_width"]]
          ),
          min_fraction = as.numeric(
            parameters[["min_group_fraction"]]
          ),
          minority_threshold = as.numeric(
            parameters[["minority_threshold"]]
          )
        )

        W <- result$weights

        # Individual weight diagnostics

        criteria <- result$diagnostics

        similarities <- compare_weights(W)

        # Hybrid profile diagnostics

        profile_results <- map(
          seq_len(nrow(profiles)),

          function(i) {

            coefficients <- unlist(
              profiles[i, colnames(W)],
              use.names = TRUE
            )

            combined <- combine_hybrid_weights(
              W,
              coefficients
            )

            list(
              weights = combined$weights,

              diagnostics = tibble(
                profile = profiles$profile[i],
                effective_sample_size =
                  combined$effective_sample_size,
                effective_sample_fraction =
                  combined$effective_sample_fraction,
                max_weight = max(combined$weights),
                zero_weight_fraction =
                  mean(combined$weights == 0)
              )
            )
          }
        )

        H <- do.call(
          cbind,
          map(profile_results, "weights")
        )

        colnames(H) <- profiles$profile

        profile_diagnostics <- map_dfr(
          profile_results,
          "diagnostics"
        )

        profile_similarity <- compare_weights(H) |>
          rename(
            profile_a = criterion_a,
            profile_b = criterion_b
          )

        # Coverage of chromatic groups

        groups <- result$groups |>
          mutate(
            eligible_group_recall = if_else(
              n_eligible_groups > 0,
              n_sampled_eligible_groups /
                n_eligible_groups,
              NA_real_
            ),

            minority_group_recall = if_else(
              n_minority_groups > 0,
              n_sampled_minority_groups /
                n_minority_groups,
              NA_real_
            )
          )

        # Region-size corrected global weights

        full_regions <- assign_spatial_regions(
          pixels,
          grid_size = grid
        )

        full_counts <- table(
          full_regions$region_id
        )

        sampled_counts <- table(
          training$region_id
        )

        stopifnot(
          all(names(full_counts) %in%
                names(sampled_counts))
        )

        corrected_global <- normalize_weights(
          as.numeric(
            full_counts[training$region_id]
          ) /
          as.numeric(
            sampled_counts[training$region_id]
          )
        )

        global_comparison <- cbind(
          uniform = W[, "global"],
          regional = W[, "regional"],
          corrected_global = corrected_global
        )

        global_similarity <- compare_weights(
          global_comparison
        )

        sampling <- tibble(
          n_pixels = nrow(pixels),
          n_training = nrow(training),
          n_regions = length(full_counts),
          min_region_pixels = min(full_counts),
          max_region_pixels = max(full_counts),
          min_sampled_region = min(sampled_counts),
          max_sampled_region = max(sampled_counts),
          weight_matrix_rank = qr(W)$rank,
          worker_pid = Sys.getpid()
        )

        add_id <- function(x) {
          mutate(x, artwork_id = id, .before = 1)
        }

        list(
          criteria = add_id(criteria),
          similarities = add_id(similarities),
          profiles = add_id(profile_diagnostics),
          profile_similarity = add_id(profile_similarity),
          groups = add_id(groups),
          global_similarity = add_id(global_similarity),
          sampling = add_id(sampling)
        )
      },

      .options = furrr_options(
        seed = 42,
        scheduling = Inf
      )
    )

  })[["elapsed"]]

  # Consolidate results

  criteria <- map_dfr(results, "criteria")
  similarities <- map_dfr(results, "similarities")
  profile_metrics <- map_dfr(results, "profiles")

  profile_similarity <- map_dfr(
    results,
    "profile_similarity"
  )

  groups <- map_dfr(results, "groups")

  global_similarity <- map_dfr(
    results,
    "global_similarity"
  )

  sampling <- map_dfr(results, "sampling")

  # Summarize individual criteria

  criteria_summary <- criteria |>
    group_by(criterion) |>
    summarise(
      n_artworks = n(),
      mean_effective_fraction =
        mean(effective_sample_fraction),
      min_effective_fraction =
        min(effective_sample_fraction),
      max_effective_fraction =
        max(effective_sample_fraction),
      mean_zero_weight_fraction =
        mean(zero_weight_fraction),
      n_fallback = sum(fallback_used),
      .groups = "drop"
    )

  # Summarize pairwise redundancy

  similarity_summary <- similarities |>
    group_by(criterion_a, criterion_b) |>
    summarise(
      n_artworks = n(),
      mean_cosine = mean(cosine_similarity),
      min_cosine = min(cosine_similarity),
      max_cosine = max(cosine_similarity),
      mean_tv = mean(total_variation),
      min_tv = min(total_variation),
      max_tv = max(total_variation),
      n_identical = sum(total_variation < 1e-10),
      .groups = "drop"
    ) |>
    arrange(desc(mean_cosine))

  profile_summary <- profile_metrics |>
    group_by(profile) |>
    summarise(
      n_artworks = n(),
      mean_effective_fraction =
        mean(effective_sample_fraction),
      min_effective_fraction =
        min(effective_sample_fraction),
      max_effective_fraction =
        max(effective_sample_fraction),
      .groups = "drop"
    )

  profile_similarity_summary <- profile_similarity |>
    group_by(profile_a, profile_b) |>
    summarise(
      mean_cosine = mean(cosine_similarity),
      min_cosine = min(cosine_similarity),
      mean_tv = mean(total_variation),
      max_tv = max(total_variation),
      .groups = "drop"
    ) |>
    arrange(desc(mean_cosine))

  global_summary <- global_similarity |>
    group_by(criterion_a, criterion_b) |>
    summarise(
      mean_cosine = mean(cosine_similarity),
      max_tv = max(total_variation),
      n_identical = sum(total_variation < 1e-10),
      .groups = "drop"
    )

  # Validation

  stopifnot(
    nrow(criteria) == 54L,
    nrow(similarities) == 135L,
    nrow(profile_metrics) == 54L,
    nrow(profile_similarity) == 135L,
    nrow(groups) == 9L,
    nrow(global_similarity) == 27L,
    nrow(sampling) == 9L,

    all(similarities$cosine_similarity >= -1e-8),
    all(similarities$cosine_similarity <= 1 + 1e-8),
    all(similarities$total_variation >= 0),
    all(similarities$total_variation <= 1 + 1e-8),

    all(criteria$effective_sample_fraction > 0),
    all(criteria$effective_sample_fraction <= 1 + 1e-8),

    all(profile_metrics$effective_sample_fraction > 0),
    all(profile_metrics$effective_sample_fraction <= 1 + 1e-8),

    all(groups$n_sampled_eligible_groups <=
          groups$n_eligible_groups),

    all(groups$n_sampled_minority_groups <=
          groups$n_minority_groups)
  )

  performance <- tibble(
    configured_workers = workers,
    observed_workers = n_distinct(
      sampling$worker_pid
    ),
    n_artworks = nrow(artwork),
    walltime_seconds = elapsed
  )

  # Export results

  outputs <- list(
    criterion_diagnostics = criteria,
    criterion_similarity = similarities,
    criterion_summary = criteria_summary,
    criterion_similarity_summary = similarity_summary,
    profile_diagnostics = profile_metrics,
    profile_similarity = profile_similarity,
    profile_summary = profile_summary,
    profile_similarity_summary = profile_similarity_summary,
    chromatic_group_diagnostics = groups,
    global_weight_comparison = global_similarity,
    global_weight_summary = global_summary,
    sampling_diagnostics = sampling,
    parallel_performance = performance
  )

  iwalk(outputs, function(x, name) {

    write_csv(
      x,
      file.path(
        output_dir,
        paste0(name, ".csv")
      )
    )
  })

  writeLines(
    capture.output(sessionInfo()),
    file.path(output_dir, "session_info.txt")
  )

  cat("\nIndividual criterion summary:\n")
  print(criteria_summary, n = Inf, width = Inf)

  cat("\nCriterion similarity summary:\n")
  print(similarity_summary, n = Inf, width = Inf)

  cat("\nHybrid profile summary:\n")
  print(profile_summary, n = Inf, width = Inf)

  cat("\nHybrid profile similarity:\n")
  print(profile_similarity_summary, n = Inf, width = Inf)

  cat("\nGlobal weight equivalence:\n")
  print(global_summary, n = Inf, width = Inf)

  cat("\nChromatic group representation:\n")
  print(groups, n = Inf, width = Inf)

  cat("\nSampling diagnostics:\n")
  print(sampling, n = Inf, width = Inf)

  cat("\nParallel performance:\n")
  print(performance, width = Inf)

  cat("\nArtworks:", nrow(artwork), "\n")
  cat("Criterion comparisons:", nrow(similarities), "\n")
  cat("Profile comparisons:", nrow(profile_similarity), "\n")

  cat("\nHybrid weight characterization: PASS\n")
}

main()
