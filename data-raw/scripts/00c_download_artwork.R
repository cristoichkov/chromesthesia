# Chromesthesia
# Album artwork acquisition
# Version: 0.1.0

library(httr2)
library(dplyr)
library(readr)
library(tibble)
library(magick)
library(digest)

metadata_dir <- "data-raw/metadata"
artwork_dir <- "data-raw/artwork"

selected <- read_csv(
  file.path(metadata_dir, "musicbrainz_selected.csv"),
  show_col_types = FALSE
)

output_file <- file.path(
  metadata_dir,
  "artwork.csv"
)

user_agent <- paste0(
  "Chromesthesia/0.1.0 ",
  "(cristian.cervantes@ib.unam.mx)"
)

# HTTP request configuration

make_request <- function(url) {

  request(url) |>
    req_user_agent(user_agent) |>
    req_timeout(120) |>
    req_retry(
      max_tries = 5,
      is_transient = function(resp) {
        resp_status(resp) %in%
          c(429, 500, 502, 503, 504)
      }
    )
}

# Recover previous records

records <- read_csv(
  output_file,
  col_types = cols(.default = col_character())
)

# Download and register artwork

download_artwork <- function(album_id, mbid) {

  api_url <- paste0(
    "https://coverartarchive.org/release-group/",
    mbid
  )

  response <- make_request(api_url) |>
    req_perform()

  metadata <- resp_body_json(response)

  # Select approved front covers

  fronts <- Filter(
    function(img) {
      isTRUE(img$front) &&
        isTRUE(img$approved)
    },
    metadata$images
  )

  if (length(fronts) == 0) {
    stop("No approved front cover available.")
  }

  cover <- fronts[[1]]

  source_url <- sub(
    "^http:",
    "https:",
    cover$image
  )

  # Identify the source release

  release_mbid <- sub(
    ".*/release/([^/]+)/.*",
    "\\1",
    source_url
  )

  # Prepare destination

  destination <- file.path(
    artwork_dir,
    album_id
  )

  dir.create(
    destination,
    recursive = TRUE,
    showWarnings = FALSE
  )

  temporary <- tempfile()
  on.exit(unlink(temporary), add = TRUE)

  # Download original file

  make_request(source_url) |>
    req_perform(path = temporary)

  # Inspect image without modifying it

  image <- image_read(temporary)
  info <- image_info(image)[1, ]

  extension <- tolower(info$format)

  if (extension == "jpeg") {
    extension <- "jpg"
  }

  file_path <- file.path(
    destination,
    paste0("cover.", extension)
  )

  if (file.exists(file_path)) {
    stop("Destination already exists: ", file_path)
  }

  if (!file.copy(temporary, file_path)) {
    stop("Unable to save artwork.")
  }

  checksum <- digest(
    file = file_path,
    algo = "sha256"
  )

  quality_status <- if (
    info$width >= 600 &&
    info$height >= 600
  ) {
    "pass"
  } else {
    "low_resolution"
  }

  tibble(
    artwork_id = paste0(album_id, "_01"),
    album_id = album_id,
    edition = NA_character_,
    release_group_mbid = mbid,
    release_mbid = release_mbid,
    cover_art_id = as.character(cover$id),
    source_url = source_url,
    file_path = file_path,
    width = as.character(info$width),
    height = as.character(info$height),
    format = info$format,
    sha256 = checksum,
    download_date = as.character(Sys.Date()),
    quality_status = quality_status,
    review_status = "pending"
  )
}

# Process selected albums

for (i in seq_len(nrow(selected))) {

  id <- selected$album_id[i]

  if (id %in% records$album_id) {
    message("Already registered: ", id)
    next
  }

  message(
    "Downloading: ",
    selected$artist[i],
    " - ",
    selected$album[i]
  )

  Sys.sleep(3)

  result <- tryCatch(
    download_artwork(
      id,
      selected$release_group_mbid[i]
    ),
    error = function(e) {
      warning(id, ": ", conditionMessage(e))
      NULL
    }
  )

  if (!is.null(result)) {

    records <- bind_rows(records, result)

    write_csv(records, output_file)

    message("Artwork saved and registered.")
  }
}

# Final report

cat("\nRegistered artwork:", nrow(records), "\n")

print(records, n = Inf, width = Inf)

remaining <- setdiff(
  selected$album_id,
  records$album_id
)

if (length(remaining) > 0) {
  cat("\nPending artwork:\n")
  print(remaining)
}
