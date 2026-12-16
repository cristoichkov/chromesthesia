library(dplyr)
library(readr)

source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/08_spatial_extraction.R")
source("data-raw/scripts/12_hybrid_weights.R")

id <- "pink_floyd_dark_side_of_the_moon_01"

pixels <- readRDS(
  file.path(
    "data-raw/experiments/preprocessed",
    paste0(id, ".rds")
  )
)

saliency <- readRDS(
  file.path(
    "data-raw/experiments/saliency_maps",
    paste0(id, ".rds")
  )
)

contrast <- compute_local_contrast(pixels)

pixels$pixel_index <- seq_len(nrow(pixels))

RNGkind(
  kind = "Mersenne-Twister",
  normal.kind = "Inversion",
  sample.kind = "Rejection"
)

training <- sample_spatial_pixels(
  pixels,
  grid_size = 4,
  sample_size = 50000,
  seed = 42
)

result <- build_hybrid_weights(
  pixels = pixels,
  training = training,
  saliency_map = saliency,
  local_contrast = contrast
)

W <- result$weights

# Test 1: Weight normalization

stopifnot(
  nrow(W) == nrow(training),
  ncol(W) == 6L,
  all(is.finite(W)),
  all(W >= 0),
  all(abs(colSums(W) - 1) < 1e-8)
)

cat("Weight normalization: PASS\n")

# Test 2: Recover M03 regional weights

counts <- table(training$region_id)

reference_M03 <- 1 / (
  length(counts) *
    as.numeric(counts[training$region_id])
)

stopifnot(
  isTRUE(all.equal(
    W[, "regional"],
    reference_M03,
    tolerance = 1e-10
  ))
)

cat("M03 regional weights: PASS\n")

# Test 3: Recover M04 saliency weights

S <- saliency$saliency[
  training$pixel_index
]

reference_M04 <- S / sum(S)

stopifnot(
  isTRUE(all.equal(
    W[, "saliency"],
    reference_M04,
    tolerance = 1e-10
  ))
)

cat("M04 saliency weights: PASS\n")

# Test 4: Pure criterion recovery

for (criterion in colnames(W)) {

  coefficients <- setNames(
    rep(0, ncol(W)),
    colnames(W)
  )

  coefficients[criterion] <- 1

  combined <- combine_hybrid_weights(
    W,
    coefficients
  )

  stopifnot(
    isTRUE(all.equal(
      combined$weights,
      W[, criterion],
      tolerance = 1e-10
    ))
  )
}

cat("Pure criterion recovery: PASS\n")

# Test 5: Cosine similarity

stopifnot(
  all(abs(diag(result$similarity) - 1) < 1e-8),
  isSymmetric(result$similarity),
  all(result$similarity >= -1e-8),
  all(result$similarity <= 1 + 1e-8)
)

cat("Weight similarity: PASS\n")

# Test 6: Zero-saliency and contrast fallback

zero_map <- saliency

zero_map$saliency <- 0

fallback <- build_hybrid_weights(
  pixels = pixels,
  training = training,
  saliency_map = zero_map,
  local_contrast = rep(0, nrow(pixels))
)

stopifnot(
  isTRUE(all.equal(
    fallback$weights[, "contrast"],
    W[, "global"]
  )),
  isTRUE(all.equal(
    fallback$weights[, "saliency"],
    W[, "regional"]
  ))
)

cat("Zero-weight fallback: PASS\n")

# Test 7: Hybrid profiles

profiles <- read_csv(
  "methodology/config/hybrid_profiles.csv",
  show_col_types = FALSE
)

stopifnot(!anyDuplicated(profiles$profile))

profile_results <- lapply(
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

    stopifnot(
      abs(sum(combined$weights) - 1) < 1e-8,
      all(combined$weights >= 0),

      combined$effective_sample_size > 0,

      combined$effective_sample_size <=
        nrow(training) + 1e-8
    )

    tibble::tibble(
      profile = profiles$profile[i],

      effective_sample_size =
        combined$effective_sample_size,

      effective_sample_fraction =
        combined$effective_sample_fraction,

      max_weight =
        max(combined$weights)
    )
  }
)

cat("Hybrid profile validation: PASS\n")

cat("\nIndividual weight diagnostics:\n")
print(result$diagnostics, width = Inf)

cat("\nWeight cosine similarity:\n")
print(round(result$similarity, 4))

cat("\nChromatic group diagnostics:\n")
print(result$groups, width = Inf)

cat("\nHybrid profile diagnostics:\n")
print(bind_rows(profile_results), width = Inf)

cat("\nHybrid weighting engine: PASS\n")
