# Chromesthesia
# Multiobjective parameter selection
# Version: 0.1.0

library(dplyr)
library(tidyr)
library(readr)
library(purrr)

base <- "data-raw/experiments"

input_dir <- file.path(
  base, "hybrid_evaluation"
)

reference_dir <- file.path(
  base, "unified_evaluation_M04"
)

output_dir <- file.path(
  base, "hybrid_pareto"
)

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

read_result <- function(dir, name) {
  read_csv(
    file.path(dir, paste0(name, ".csv")),
    show_col_types = FALSE
  )
}

# Seven primary objectives.
# All objectives will be transformed
# into minimization criteria.

objectives <- c(
  "mean_delta_e",
  "min_pairwise_delta_e",
  "balanced_mean_delta_e",
  "minority_mean_delta_e",
  "regional_p95_error",
  "contrast_mean_delta_e",
  "saliency_mean_delta_e"
)

maximize <- "min_pairwise_delta_e"

# Identify nondominated solutions.

pareto_front <- function(X, tolerance = 1e-8) {

  X <- as.matrix(X)

  stopifnot(
    nrow(X) > 0,
    ncol(X) > 0,
    all(is.finite(X))
  )

  dominated <- vapply(
    seq_len(nrow(X)),

    function(i) {

      any(vapply(
        seq_len(nrow(X)),

        function(j) {

          if (i == j) {
            return(FALSE)
          }

          all(
            X[j, ] <= X[i, ] + tolerance
          ) &&
            any(
              X[j, ] < X[i, ] - tolerance
            )
        },

        logical(1)
      ))
    },

    logical(1)
  )

  !dominated
}

# Synthetic Pareto validation.

test_matrix <- rbind(
  c(1, 3),
  c(2, 2),
  c(3, 1),
  c(4, 4),
  c(2, 2)
)

stopifnot(
  identical(
    pareto_front(test_matrix),
    c(TRUE, TRUE, TRUE, FALSE, TRUE)
  )
)

cat("Pareto dominance validation: PASS\n")

# Normalize objective regret to [0, 1].

normalize_regret <- function(X) {

  X <- as.matrix(X)

  lower <- apply(X, 2, min)
  upper <- apply(X, 2, max)

  span <- upper - lower

  R <- sweep(X, 2, lower, "-")

  active <- span > 1e-10

  R[, active] <- sweep(
    R[, active, drop = FALSE],
    2,
    span[active],
    "/"
  )

  R[, !active] <- 0

  stopifnot(
    all(is.finite(R)),
    all(R >= -1e-8),
    all(R <= 1 + 1e-8)
  )

  R
}

# Load hybrid results.

metrics <- read_result(
  input_dir,
  "hybrid_metrics"
)

spatial <- read_result(
  input_dir,
  "hybrid_spatial_metrics"
) |>
  filter(grid_size == 16) |>
  select(
    experiment_id,
    regional_p95_error
  )

hybrid <- metrics |>
  select(
    experiment_id,
    unique_palette_id,
    artwork_id,
    k,
    profile,
    lambda,
    tau,
    all_of(setdiff(
      objectives,
      "regional_p95_error"
    ))
  ) |>
  left_join(
    spatial,
    by = "experiment_id",
    relationship = "one-to-one"
  )

# Load M02 reference metrics.

reference <- read_result(
  reference_dir,
  "unified_metrics"
) |>
  filter(method == "M02") |>
  select(
    experiment_id,
    artwork_id,
    k,
    all_of(setdiff(
      objectives,
      "regional_p95_error"
    ))
  )

reference_spatial <- read_result(
  reference_dir,
  "unified_spatial_metrics"
) |>
  filter(
    method == "M02",
    grid_size == 16
  ) |>
  select(
    experiment_id,
    regional_p95_error
  )

reference <- reference |>
  left_join(
    reference_spatial,
    by = "experiment_id",
    relationship = "one-to-one"
  )

stopifnot(
  nrow(hybrid) == 1080L,
  nrow(reference) == 27L,
  !anyDuplicated(
    reference[c("artwork_id", "k")]
  )
)

# Convert to relative losses against M02.
# Negative values indicate improvement.

relative <- hybrid |>
  pivot_longer(
    all_of(objectives),
    names_to = "objective",
    values_to = "value"
  ) |>
  left_join(
    reference |>
      select(
        artwork_id,
        k,
        all_of(objectives)
      ) |>
      pivot_longer(
        all_of(objectives),
        names_to = "objective",
        values_to = "reference_value"
      ),

    by = c(
      "artwork_id", "k", "objective"
    ),

    relationship = "many-to-one"
  )

stopifnot(
  nrow(relative) == 7560L,
  all(is.finite(relative$value)),
  all(is.finite(relative$reference_value)),
  all(relative$reference_value > 0)
)

relative <- relative |>
  mutate(
    relative_loss = if_else(
      objective == maximize,

      (reference_value - value) /
        reference_value,

      (value - reference_value) /
        reference_value
    )
  )

# One row per configuration.

relative_wide <- relative |>
  select(
    experiment_id,
    unique_palette_id,
    artwork_id,
    k,
    profile,
    lambda,
    tau,
    objective,
    relative_loss
  ) |>
  pivot_wider(
    names_from = objective,
    values_from = relative_loss
  )

stopifnot(
  nrow(relative_wide) == 1080L
)

# Local fronts.
# Include M02 as a zero-loss reference.

local <- relative_wide |>
  group_by(artwork_id, k) |>
  group_modify(function(data, keys) {

    X <- as.matrix(
      data[objectives]
    )

    reference_row <- matrix(
      0,
      nrow = 1,
      ncol = ncol(X)
    )

    augmented <- rbind(
      X,
      reference_row
    )

    front <- pareto_front(augmented)

    regret <- normalize_regret(
      augmented
    )[seq_len(nrow(X)), , drop = FALSE]

    data |>
      mutate(
        pareto_hybrid = pareto_front(X),

        pareto_with_M02 =
          front[seq_len(nrow(X))],

        M02_nondominated =
          tail(front, 1),

        mean_regret =
          rowMeans(regret),

        max_regret =
          apply(regret, 1, max),

        n_objectives_improved =
          rowSums(X < -1e-8),

        n_objectives_worse =
          rowSums(X > 1e-8)
      )
  }) |>
  ungroup()

# Unique local solutions.

local_unique <- local |>
  arrange(
    artwork_id,
    k,
    profile,
    lambda
  ) |>
  distinct(
    artwork_id,
    k,
    unique_palette_id,
    .keep_all = TRUE
  )

# Global fixed-parameter analysis.
# Each artwork and palette size receives
# equal weight.

score_global <- function(data) {

  scores <- data |>
    group_by(profile, lambda, tau) |>
    summarise(
      n_experiments = n(),

      across(
        all_of(objectives),
        mean
      ),

      .groups = "drop"
    )

  X <- as.matrix(
    scores[objectives]
  )

  augmented <- rbind(
    X,
    rep(0, ncol(X))
  )

  front <- pareto_front(augmented)

  regret <- normalize_regret(
    augmented
  )[seq_len(nrow(X)), , drop = FALSE]

  scores |>
    mutate(
      pareto_hybrid = pareto_front(X),

      pareto_with_M02 =
        front[seq_len(nrow(X))],

      M02_nondominated =
        tail(front, 1),

      mean_regret =
        rowMeans(regret),

      max_regret =
        apply(regret, 1, max),

      mean_relative_loss =
        rowMeans(X),

      worst_relative_loss =
        apply(X, 1, max),

      n_objectives_improved =
        rowSums(X < -1e-8)
    ) |>
    arrange(
      mean_regret,
      max_regret,
      profile,
      lambda
    )
}

global <- score_global(
  relative_wide
)

stopifnot(
  nrow(global) == 40L,
  all(global$n_experiments == 27L)
)

# Size-specific global fronts.

by_size <- relative_wide |>
  group_by(k) |>
  group_modify(
    ~ score_global(.x)
  ) |>
  ungroup()

# Leave-one-artwork-out sensitivity.
# Select parameters without the held-out
# artwork, then report held-out losses.

ids <- unique(
  relative_wide$artwork_id
)

loo <- map_dfr(ids, function(id) {

  train <- relative_wide |>
    filter(artwork_id != id)

  test <- relative_wide |>
    filter(artwork_id == id)

  ranking <- score_global(train)

  selected <- ranking |>
    filter(pareto_hybrid) |>
    slice_head(n = 1)

  held_out <- test |>
    filter(
      profile == selected$profile,
      lambda == selected$lambda,
      tau == selected$tau
    )

  stopifnot(
    nrow(held_out) == 3L
  )

  held_out |>
    select(
      artwork_id,
      k,
      profile,
      lambda,
      tau,
      all_of(objectives)
    )
})

# Local-front summary.

local_summary <- local_unique |>
  group_by(artwork_id, k) |>
  summarise(
    n_unique_palettes = n(),

    n_pareto_hybrid =
      sum(pareto_hybrid),

    n_pareto_with_M02 =
      sum(pareto_with_M02),

    M02_nondominated =
      first(M02_nondominated),

    .groups = "drop"
  )

stopifnot(
  nrow(local) == 1080L,
  nrow(local_unique) == 286L,
  nrow(local_summary) == 27L,
  nrow(global) == 40L,
  nrow(by_size) == 120L,
  nrow(loo) == 27L
)

outputs <- list(
  relative_objectives = relative,
  local_pareto = local,
  local_unique_pareto = local_unique,
  local_pareto_summary = local_summary,
  global_pareto = global,
  global_pareto_by_size = by_size,
  leave_one_artwork_out = loo
)

iwalk(outputs, function(data, name) {

  write_csv(
    data,
    file.path(
      output_dir,
      paste0(name, ".csv")
    )
  )
})

cat("\nLocal Pareto fronts:\n")
print(local_summary, n = Inf, width = Inf)

cat("\nGlobal parameter ranking:\n")

print(
  global |>
    select(
      profile,
      lambda,
      pareto_hybrid,
      pareto_with_M02,
      mean_regret,
      max_regret,
      mean_relative_loss,
      n_objectives_improved
    ),
  n = Inf,
  width = Inf
)

cat("\nLeave-one-artwork-out selections:\n")

print(
  loo |>
    distinct(
      artwork_id,
      profile,
      lambda,
      tau
    ),
  n = Inf,
  width = Inf
)

cat(
  "\nGlobal nondominated configurations:",
  sum(global$pareto_hybrid),
  "\n"
)

cat("\nHybrid Pareto analysis: PASS\n")
