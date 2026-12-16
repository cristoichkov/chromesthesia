# Chromesthesia
# M03 experimental palette extraction
# Version: 0.1.0

library(dplyr)
library(tidyr)
library(readr)
library(purrr)

source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/08_spatial_extraction.R")

pixel_dir <- "data-raw/experiments/preprocessed"
output_dir <- "data-raw/experiments/spatial_extraction"

dir.create(
  output_dir,
  recursive = TRUE,
  showWarnings = FALSE
)

# Experimental configuration

config <- read_csv(
  "methodology/config/spatial_extraction.csv",
  col_types = cols(.default = col_character())
)

parameters <- setNames(
  config$value,
  config$parameter
)

palette_sizes <- as.integer(
  strsplit(
    parameters[["palette_sizes"]],
    ";"
  )[[1]]
)

stopifnot(
  parameters[["selection_distance"]] == "cie2000",
  parameters[["selection_strategy"]] == "greedy"
)

# Load accepted pilot artwork

artwork <- read_csv(
  "data-raw/metadata/artwork.csv",
  show_col_types = FALSE
) |>
  filter(review_status == "accepted_pilot")

design <- crossing(
  artwork_id = artwork$artwork_id,
  k = palette_sizes
) |>
  mutate(
    method = "M03",
    color_space = "lab",
    experiment_id = paste0(
      artwork_id, "_", method, "_k", k
    ),
    .before = 1
  )

stopifnot(
  nrow(design) == 27L,
  !anyDuplicated(design$experiment_id)
)

# Run experiments

experiments <- map(
  seq_len(nrow(design)),
  function(i) {

    experiment <- design[i, ]

    message(
      "[", i, "/", nrow(design), "] ",
      experiment$experiment_id
    )

    pixels <- readRDS(
      file.path(
        pixel_dir,
        paste0(experiment$artwork_id, ".rds")
      )
    )

    elapsed <- system.time({

      result <- extract_spatial_palette(
        pixels = pixels,
        k = experiment$k,
        grid_size = as.integer(
          parameters[["grid_size"]]
        ),
        candidates_per_region = as.integer(
          parameters[["candidates_per_region"]]
        ),
        seed = as.integer(
          parameters[["seed"]]
        ),
        sample_size = as.integer(
          parameters[["sample_size"]]
        ),
        nstart = as.integer(
          parameters[["nstart"]]
        ),
        iter_max = as.integer(
          parameters[["iter_max"]]
        )
      )

    })[["elapsed"]]

    add_metadata <- function(x) {

      bind_cols(
        experiment[
          rep(1L, nrow(x)),
        ],
        x
      )
    }

    palette <- result$palette |>
      mutate(
        elapsed_seconds = elapsed,
        .before = 1
      ) |>
      add_metadata()

    candidates <- result$candidates |>
      add_metadata()

    history <- tibble(
      step = seq_along(
        result$objective_history
      ),
      training_objective =
        result$objective_history
    ) |>
      add_metadata()

    diagnostics <- tibble(
      n_training = result$n_training,
      n_candidates = nrow(result$candidates),

      n_global_candidates = sum(
        result$candidates$candidate_source ==
          "global"
      ),

      n_regional_only_candidates = sum(
        result$candidates$candidate_source ==
          "regional"
      ),

      n_selected_global = sum(
        result$palette$candidate_source ==
          "global"
      ),

      n_selected_regional_only = sum(
        result$palette$candidate_source ==
          "regional"
      ),

      final_training_objective =
        tail(result$objective_history, 1),

      elapsed_seconds = elapsed
    ) |>
      add_metadata()

    list(
      palette = palette,
      candidates = candidates,
      history = history,
      diagnostics = diagnostics
    )
  }
)

# Consolidate results

colors <- map_dfr(experiments, "palette")
candidates <- map_dfr(experiments, "candidates")
history <- map_dfr(experiments, "history")
diagnostics <- map_dfr(experiments, "diagnostics")

# Validate final palettes

validation <- colors |>
  group_by(experiment_id, k) |>
  summarise(
    n_colors = n(),
    n_unique = n_distinct(hex),
    abundance_sum = sum(abundance),
    .groups = "drop"
  )

history_validation <- history |>
  group_by(experiment_id) |>
  arrange(step, .by_group = TRUE) |>
  summarise(
    monotonic = all(
      diff(training_objective) <= 1e-8
    ),
    .groups = "drop"
  )

stopifnot(
  nrow(colors) == 225L,
  nrow(validation) == 27L,
  nrow(diagnostics) == 27L,
  nrow(history) == 225L,

  all(validation$n_colors == validation$k),
  all(validation$n_unique == validation$k),

  all(
    abs(validation$abundance_sum - 1) < 1e-8
  ),

  all(history_validation$monotonic),

  all(diagnostics$n_candidates >= diagnostics$k),

  all(
    diagnostics$n_selected_global +
      diagnostics$n_selected_regional_only ==
      diagnostics$k
  )
)

# Summarize experimental diagnostics

summary <- diagnostics |>
  group_by(method, k) |>
  summarise(
    n_artworks = n(),

    mean_candidates =
      mean(n_candidates),

    mean_regional_only_candidates =
      mean(n_regional_only_candidates),

    mean_selected_regional_only =
      mean(n_selected_regional_only),

    regional_only_selection_fraction =
      sum(n_selected_regional_only) / sum(k),

    mean_training_objective =
      mean(final_training_objective),

    mean_elapsed_seconds =
      mean(elapsed_seconds),

    .groups = "drop"
  )

# Export experimental results

outputs <- list(
  experimental_design = design,
  spatial_colors = colors,
  spatial_candidates = candidates,
  optimization_history = history,
  extraction_diagnostics = diagnostics,
  extraction_validation = validation,
  extraction_summary = summary
)

iwalk(
  outputs,
  function(data, name) {

    write_csv(
      data,
      file.path(
        output_dir,
        paste0(name, ".csv")
      )
    )
  }
)

writeLines(
  capture.output(sessionInfo()),
  file.path(output_dir, "session_info.txt")
)

cat("\nExtraction summary:\n")
print(summary, n = Inf, width = Inf)

cat("\nExperimental palettes:", nrow(design), "\n")
cat("Selected colors:", nrow(colors), "\n")
cat("Candidate records:", nrow(candidates), "\n")
cat("Optimization records:", nrow(history), "\n")

cat("M03 spatial extraction: PASS\n")
