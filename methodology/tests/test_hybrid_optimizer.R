library(dplyr)
library(readr)

source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/08_spatial_extraction.R")
source("data-raw/scripts/10_saliency_extraction.R")
source("data-raw/scripts/12_hybrid_weights.R")
source("data-raw/scripts/13_hybrid_optimizer.R")

id <- "pink_floyd_dark_side_of_the_moon_01"

base <- "data-raw/experiments"

pixels <- readRDS(
  file.path(
    base, "preprocessed",
    paste0(id, ".rds")
  )
)

saliency <- readRDS(
  file.path(
    base, "saliency_maps",
    paste0(id, ".rds")
  )
)

pixels$pixel_index <- seq_len(nrow(pixels))

contrast <- compute_local_contrast(pixels)

RNGkind(
  "Mersenne-Twister",
  "Inversion",
  "Rejection"
)

training <- sample_spatial_pixels(
  pixels,
  grid_size = 4L,
  sample_size = 50000L,
  seed = 42L
)

weights <- build_hybrid_weights(
  pixels,
  training,
  saliency,
  contrast
)

W <- weights$weights

W5 <- reduce_hybrid_weights(
  pixels,
  training,
  W
)

stopifnot(
  ncol(W5) == 5L,
  all(abs(colSums(W5) - 1) < 1e-8)
)

cat("Reduced weighting architecture: PASS\n")

candidates <- read_csv(
  file.path(
    base, "spatial_extraction",
    "spatial_candidates.csv"
  ),
  show_col_types = FALSE
) |>
  filter(
    artwork_id == id,
    k == 8,
    method == "M03"
  ) |>
  arrange(hex)

reference_M03 <- read_csv(
  file.path(
    base, "spatial_extraction",
    "spatial_colors.csv"
  ),
  show_col_types = FALSE
) |>
  filter(
    artwork_id == id,
    k == 8
  ) |>
  arrange(selection_order)

reference_M04 <- read_csv(
  file.path(
    base, "saliency_extraction",
    "saliency_colors.csv"
  ),
  show_col_types = FALSE
) |>
  filter(
    artwork_id == id,
    k == 8
  ) |>
  arrange(selection_order)

distances <- prepare_candidate_distances(
  training,
  candidates
)

cat("Candidate distance matrices: PASS\n")

# Recover M03.

M03 <- optimize_hybrid_candidates(
  candidates,
  distances,
  W[, "regional"],
  k = 8L,
  lambda = 0
)

stopifnot(
  identical(
    M03$palette$hex,
    reference_M03$hex
  ),
  isTRUE(all.equal(
    M03$history$representation_error,
    reference_M03$training_objective,
    tolerance = 1e-8
  ))
)

cat("M03 optimization recovery: PASS\n")

# Recover M04.

M04 <- optimize_hybrid_candidates(
  candidates,
  distances,
  W[, "saliency"],
  k = 8L,
  lambda = 0
)

stopifnot(
  identical(
    M04$palette$hex,
    reference_M04$hex
  ),
  isTRUE(all.equal(
    M04$history$representation_error,
    reference_M04$training_objective,
    tolerance = 1e-8
  ))
)

cat("M04 optimization recovery: PASS\n")

# Hybrid profiles and redundancy strengths.

profiles <- read_csv(
  "methodology/config/hybrid_profiles_v2.csv",
  show_col_types = FALSE
)

penalties <- c(0, 1, 2, 5, 10)

results <- list()

counter <- 0L

for (i in seq_len(nrow(profiles))) {

  coefficients <- unlist(
    profiles[i, colnames(W5)],
    use.names = TRUE
  )

  hybrid <- combine_hybrid_weights(
    W5,
    coefficients
  )

  for (penalty in penalties) {

    result <- optimize_hybrid_candidates(
      candidates,
      distances,
      hybrid$weights,
      k = 8L,
      lambda = penalty,
      tau = 5
    )

    # Independently verify the final objective.

    D <- distances$representation[
      ,
      result$selected,
      drop = FALSE
    ]

    error <- sum(
      hybrid$weights *
        apply(D, 1, min)
    )

    Q <- distances$pairwise[
      result$selected,
      result$selected,
      drop = FALSE
    ]

    redundancy <- mean(
      exp(
        -(Q[upper.tri(Q)]^2) /
          (2 * 5^2)
      )
    )

    stopifnot(
      abs(error - result$final_error) < 1e-8,

      abs(
        redundancy -
          result$final_redundancy
      ) < 1e-8,

      abs(
        error +
          penalty * redundancy -
          result$final_objective
      ) < 1e-8
    )

    counter <- counter + 1L

    results[[counter]] <- tibble(
      profile = profiles$profile[i],

      lambda = penalty,

      error = result$final_error,

      redundancy =
        result$final_redundancy,

      objective =
        result$final_objective,

      min_delta_e =
        result$min_pairwise_delta_e,

      mean_delta_e =
        result$mean_pairwise_delta_e,

      colors = paste(
        result$palette$hex,
        collapse = ";"
      )
    )
  }
}

results <- bind_rows(results)

stopifnot(
  nrow(results) == 40L,
  all(is.finite(results$error)),
  all(is.finite(results$redundancy)),
  all(is.finite(results$objective))
)

cat("Hybrid objective validation: PASS\n")

# Deterministic repetition.

coefficients <- setNames(
  rep(1, ncol(W5)),
  colnames(W5)
)

hybrid <- combine_hybrid_weights(
  W5,
  coefficients
)

A <- optimize_hybrid_candidates(
  candidates,
  distances,
  hybrid$weights,
  k = 8L,
  lambda = 5
)

B <- optimize_hybrid_candidates(
  candidates,
  distances,
  hybrid$weights,
  k = 8L,
  lambda = 5
)

stopifnot(identical(A, B))

cat("Hybrid reproducibility: PASS\n")

cat("\nHybrid parameter exploration:\n")

print(
  results |>
    select(-colors),
  n = Inf,
  width = Inf
)

dir.create(
  "methodology/logs",
  showWarnings = FALSE,
  recursive = TRUE
)

write_csv(
  results,
  "methodology/logs/hybrid_optimizer_test.csv"
)

cat("\nHybrid optimizer validation: PASS\n")
