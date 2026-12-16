library(future)
library(furrr)

source("data-raw/scripts/00_parallel.R")

workers <- configure_parallel(27L)

results <- future_map_dfr(
  seq_len(27),

  function(i) {

    Sys.sleep(2)

    tibble::tibble(
      experiment = i,
      pid = Sys.getpid(),
      random_value = runif(1)
    )
  },

  .options = furrr_options(
    seed = 42,
    scheduling = Inf
  )
)

print(results, n = Inf)

n_processes <- length(unique(results$pid))

stopifnot(
  nrow(results) == 27L,
  !anyDuplicated(results$experiment),
  n_processes <= workers
)

if (workers > 1L) {
  stopifnot(n_processes > 1L)
}

cat("\nWorker processes:", n_processes, "\n")

shutdown_parallel()

reference <- future_map_dbl(
  seq_len(27),
  function(i) runif(1),
  .options = furrr_options(seed = 42)
)

stopifnot(
  identical(
    results$random_value,
    reference
  )
)

cat("Parallel RNG reproducibility: PASS\n")
cat("Parallel execution: PASS\n")
