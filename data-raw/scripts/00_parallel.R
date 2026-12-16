# Chromesthesia
# Parallel computing utilities
# Version: 0.1.0

configure_parallel <- function(n_tasks) {

  allocated <- as.integer(
    Sys.getenv("SLURM_CPUS_PER_TASK", "1")
  )

  available <- as.integer(
    parallelly::availableCores()
  )

  workers <- max(
    1L,
    min(
      allocated - 1L,
      available - 1L,
      n_tasks
    )
  )

  if (workers > 1L) {

    future::plan(
      future::multisession,
      workers = workers
    )

  } else {

    future::plan(future::sequential)
  }

  cat("Allocated CPUs:", allocated, "\n")
  cat("Available CPUs:", available, "\n")
  cat("Parallel workers:", workers, "\n")

  workers
}


shutdown_parallel <- function() {

  future::plan(future::sequential)

  invisible(NULL)
}
