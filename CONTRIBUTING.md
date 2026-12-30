# Contributing to chromesthesia

For a reproducible issue include a minimal example, expected output, actual output and `sessionInfo()`. For file inputs report `magick::magick_config()` and dimensions. Share an artificial matrix or a freely licensed fixture. Please do not attach copyrighted covers to a report.

Use the package maintainer contact in DESCRIPTION until a public tracker is selected. Submit changes as a small patch with a test for the expected values, documentation and a NEWS entry. Rebuild help with `roxygen2::roxygenise()` and run `R CMD build` and `R CMD check`. CI is configured to check a release of R on three operating systems and R-devel on Linux.

Keep the frozen pilot separate from new collections. Record image provenance, color space, resampling, seeds and parameter choices for new evidence. Changes to the method should preserve the existing reference outputs or be proposed as a separately versioned method.
