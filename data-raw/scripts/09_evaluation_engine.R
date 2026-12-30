# Chromesthesia
# Unified palette evaluation engine
# Version: 0.1.0

source("data-raw/scripts/04_palette_metrics.R")
source("data-raw/scripts/05_extended_metrics.R")
source("data-raw/scripts/06_spatial_features.R")
source("data-raw/scripts/06_spatial_metrics.R")
source("data-raw/scripts/07_saliency_features.R")
source("data-raw/scripts/07_saliency_metrics.R")


read_evaluation_config <- function(path) {

  config <- readr::read_csv(
    path,
    col_types = readr::cols(
      .default = readr::col_character()
    )
  )

  stopifnot(
    !anyDuplicated(config$parameter)
  )

  setNames(
    config$value,
    config$parameter
  )
}


read_extraction_registry <- function(
    registry_path = "methodology/config/extraction_registry.csv",
    last = Sys.getenv("CHROMESTHESIA_MAX_METHOD", "M05")
) {
  if (!last %in% c("M03", "M04", "M05")) {
    stop("CHROMESTHESIA_MAX_METHOD must be M03, M04 or M05.")
  }
  methods <- sprintf("M%02d", seq_len(as.integer(sub("^M", "", last))))
  registry <- readr::read_csv(registry_path, show_col_types = FALSE)
  registry <- registry[registry$enabled & registry$method %in% methods, ]
  stopifnot(!anyDuplicated(registry$method),
            setequal(registry$method, methods),
            all(file.exists(registry$file_path)))
  registry
}

load_registered_palettes <- function(
    registry_path = "methodology/config/extraction_registry.csv"
) {
  registry <- read_extraction_registry(registry_path)

  required <- c(
    "experiment_id",
    "artwork_id",
    "method",
    "color_space",
    "k",
    "position",
    "hex",
    "R", "G", "B",
    "L", "a", "b",
    "chroma", "hue"
  )

  colors <- purrr::map_dfr(
    seq_len(nrow(registry)),

    function(i) {

      data <- readr::read_csv(
        registry$file_path[i],
        show_col_types = FALSE
      )

      stopifnot(
        all(required %in% names(data))
      )

      data <- data |>
        dplyr::filter(
          method == registry$method[i]
        ) |>
        dplyr::select(
          dplyr::all_of(required)
        )

      stopifnot(nrow(data) > 0)

      data
    }
  )

  validation <- colors |>
    dplyr::group_by(experiment_id) |>
    dplyr::summarise(
      n_colors = dplyr::n(),
      n_unique = dplyr::n_distinct(hex),
      n_positions = dplyr::n_distinct(position),
      n_artwork = dplyr::n_distinct(artwork_id),
      n_method = dplyr::n_distinct(method),
      n_k = dplyr::n_distinct(k),
      expected = dplyr::first(k),
      .groups = "drop"
    )

  stopifnot(
    all(validation$n_colors ==
          validation$expected),
    all(validation$n_unique ==
          validation$expected),
    all(validation$n_positions ==
          validation$expected),
    all(validation$n_artwork == 1),
    all(validation$n_method == 1),
    all(validation$n_k == 1),
    all(is.finite(
      as.matrix(colors[c("L", "a", "b")])
    ))
  )

  colors
}


evaluate_all_dimensions <- function(
    pixels,
    palette,
    saliency_map,
    local_contrast,
    chromatic_config,
    spatial_config,
    saliency_config
) {

  stopifnot(
    as.numeric(chromatic_config[["coverage_threshold_1"]]) == 5,
    as.numeric(chromatic_config[["coverage_threshold_2"]]) == 10,
    as.numeric(spatial_config[["coverage_threshold_1"]]) == 5,
    as.numeric(spatial_config[["coverage_threshold_2"]]) == 10,
    as.numeric(saliency_config[["coverage_threshold_1"]]) == 5,
    as.numeric(saliency_config[["coverage_threshold_2"]]) == 10
  )

  grid_sizes <- as.integer(
    strsplit(
      spatial_config[["grid_sizes"]],
      ";"
    )[[1]]
  )

  # E01 and E02

  global <- evaluate_palette(
    pixels,
    palette
  )

  # E03 and E04

  extended <- evaluate_extended(
    pixels = pixels,
    palette = palette,
    bin_width = as.numeric(
      chromatic_config[["lab_bin_width"]]
    ),
    min_fraction = as.numeric(
      chromatic_config[["min_group_fraction"]]
    ),
    minority_threshold = as.numeric(
      chromatic_config[["minority_threshold"]]
    ),
    threshold1 = 5,
    threshold2 = 10
  )

  # E05 and E06

  spatial <- evaluate_spatial(
    pixels = pixels,
    palette = palette,
    grid_sizes = grid_sizes,
    region_quantile = as.numeric(
      spatial_config[["region_quantile"]]
    ),
    threshold1 = 5,
    threshold2 = 10,
    local_contrast = local_contrast
  )

  # E07

  saliency <- evaluate_saliency(
    pixels = pixels,
    palette = palette,
    saliency_map = saliency_map,
    threshold1 = 5,
    threshold2 = 10
  )

  # Cross-check global and regional evaluation

  check <- spatial$regions |>
    dplyr::group_by(grid_size) |>
    dplyr::summarise(
      reconstructed_error =
        weighted.mean(mean_error, n_pixels),
      .groups = "drop"
    )

  stopifnot(
    all(
      abs(
        check$reconstructed_error -
          global$mean_delta_e
      ) < 1e-8
    )
  )

  # Standardized abundance for all methods

  distances <- farver::compare_colour(
    as.matrix(pixels[c("L", "a", "b")]),
    as.matrix(palette[c("L", "a", "b")]),
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  nearest <- max.col(
    -distances,
    ties.method = "first"
  )

  abundance <- tibble::tibble(
    position = palette$position,
    hex = palette$hex,
    abundance_de00 = tabulate(
      nearest,
      nbins = nrow(palette)
    ) / nrow(pixels)
  )

  stopifnot(
    abs(sum(abundance$abundance_de00) - 1) < 1e-8
  )

  # Return standardized results

  list(
    metrics = dplyr::bind_cols(
      global,
      extended$metrics,
      spatial$contrast_metrics,
      saliency
    ),

    spatial = spatial$spatial_metrics,

    regions = spatial$regions,

    groups = extended$groups,

    abundance = abundance
  )
}
