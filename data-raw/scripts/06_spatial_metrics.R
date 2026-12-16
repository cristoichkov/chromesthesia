# Chromesthesia
# Spatial representation metrics
# Version: 0.1.0

evaluate_spatial <- function(
    pixels,
    palette,
    grid_sizes = c(4L, 8L, 16L),
    region_quantile = 0.95,
    threshold1 = 5,
    threshold2 = 10,
    local_contrast = NULL
) {

  variables <- c("L", "a", "b")

  X <- as.matrix(pixels[variables])
  P <- as.matrix(palette[variables])

  stopifnot(
    nrow(X) > 0L,
    nrow(P) >= 2L,
    all(is.finite(X)),
    all(is.finite(P)),
    length(grid_sizes) > 0L,
    !anyDuplicated(grid_sizes),
    region_quantile >= 0,
    region_quantile <= 1,
    threshold1 > 0,
    threshold2 >= threshold1
  )

  # Pixel-to-palette perceptual distance

  distances <- farver::compare_colour(
    X,
    P,
    from_space = "lab",
    to_space = "lab",
    method = "cie2000"
  )

  nearest <- max.col(
    -distances,
    ties.method = "first"
  )

  errors <- distances[
    cbind(seq_len(nrow(X)), nearest)
  ]

  # Local contrast weights

  if (is.null(local_contrast)) {

    local_contrast <- compute_local_contrast(
      pixels
    )
  }

  stopifnot(
    length(local_contrast) == nrow(X),
    all(is.finite(local_contrast)),
    all(local_contrast >= 0)
  )

  weighted_metric <- function(x) {

    if (sum(local_contrast) == 0) {
      return(NA_real_)
    }

    weighted.mean(x, local_contrast)
  }

  contrast_metrics <- tibble::tibble(
    mean_local_contrast = mean(local_contrast),
    contrast_mean_delta_e =
      weighted_metric(errors),
    contrast_coverage_de5 =
      weighted_metric(errors <= threshold1),
    contrast_coverage_de10 =
      weighted_metric(errors <= threshold2)
  )

  # Spatial evaluation at multiple resolutions

  region_results <- purrr::map_dfr(
    grid_sizes,
    function(size) {

      regions <- assign_spatial_regions(
        pixels,
        grid_size = size
      )

      regions |>
        dplyr::mutate(
          error = errors,
          contrast = local_contrast
        ) |>
        dplyr::group_by(
          region_id,
          region_x,
          region_y
        ) |>
        dplyr::summarise(
          n_pixels = dplyr::n(),
          mean_error = mean(error),
          coverage1 = mean(error <= threshold1),
          coverage2 = mean(error <= threshold2),
          mean_contrast = mean(contrast),
          .groups = "drop"
        ) |>
        dplyr::mutate(
          grid_size = size,
          .before = 1
        )
    }
  )

  spatial_metrics <- region_results |>
    dplyr::group_by(grid_size) |>
    dplyr::summarise(
      n_regions = dplyr::n(),

      regional_mean_error =
        mean(mean_error),

      regional_sd_error =
        stats::sd(mean_error),

      regional_p95_error =
        unname(stats::quantile(
          mean_error,
          region_quantile
        )),

      regional_max_error =
        max(mean_error),

      regional_min_coverage_de5 =
        min(coverage1),

      regional_min_coverage_de10 =
        min(coverage2),

      .groups = "drop"
    )

  list(
    contrast_metrics = contrast_metrics,
    spatial_metrics = spatial_metrics,
    regions = region_results
  )
}
