# Chromesthesia
# MusicBrainz album identification
# Version: 0.2.0

library(httr2)
library(dplyr)
library(purrr)
library(readr)
library(tibble)

metadata_dir <- "data-raw/metadata"

output_file <- file.path(
  metadata_dir,
  "musicbrainz_candidates.csv"
)

albums <- read_csv(
  file.path(metadata_dir, "albums.csv"),
  show_col_types = FALSE
)

user_agent <- paste0(
  "Chromesthesia/0.2.0 ",
  "(cristian.cervantes@ib.unam.mx)"
)

# Recover previous successful queries

if (file.exists(output_file)) {

  results <- read_csv(
    output_file,
    show_col_types = FALSE
  )

} else {

  results <- tibble(
    album_id = character(),
    release_group_mbid = character(),
    matched_artist = character(),
    matched_album = character(),
    first_release_date = character(),
    primary_type = character(),
    score = integer()
  )
}

# Identify pending albums

pending <- albums |>
  filter(!album_id %in% results$album_id)

cat("Total albums:", nrow(albums), "\n")
cat("Pending albums:", nrow(pending), "\n")

# Query MusicBrainz

search_album <- function(album_id, artist, album) {

  query <- sprintf(
    'releasegroup:"%s" AND artist:"%s"',
    album,
    artist
  )

  response <- request(
    "https://musicbrainz.org/ws/2/release-group"
  ) |>
    req_user_agent(user_agent) |>
    req_url_query(
      query = query,
      fmt = "json",
      limit = 5
    ) |>
    req_throttle(
      capacity = 1,
      fill_time_s = 3
    ) |>
    req_retry(
      max_tries = 5,
      is_transient = function(resp) {
        resp_status(resp) %in%
          c(429, 500, 502, 503, 504)
      },
      backoff = function(n) {
        min(60, 5 * 2^(n - 1))
      }
    ) |>
    req_timeout(60) |>
    req_perform()

  groups <- resp_body_json(
    response
  )[["release-groups"]]

  if (length(groups) == 0) {
    return(tibble())
  }

  map_dfr(groups, function(group) {

    artist_names <- map_chr(
      group[["artist-credit"]],
      function(x) x$name %||% ""
    )

    tibble(
      album_id = album_id,
      release_group_mbid = group$id,
      matched_artist = paste(
        artist_names,
        collapse = " / "
      ),
      matched_album = group$title,
      first_release_date =
        group[["first-release-date"]] %||%
        NA_character_,
      primary_type =
        group[["primary-type"]] %||%
        NA_character_,
      score = group$score
    )
  })
}

# Process pending albums

for (i in seq_len(nrow(pending))) {

  message(
    "Searching: ",
    pending$artist[i],
    " - ",
    pending$album[i]
  )

  Sys.sleep(3)

  candidates <- tryCatch(
    search_album(
      pending$album_id[i],
      pending$artist[i],
      pending$album[i]
    ),
    error = function(e) {
      warning(conditionMessage(e))
      tibble()
    }
  )

  if (nrow(candidates) > 0) {

    results <- bind_rows(
      results,
      candidates
    ) |>
      distinct(
        album_id,
        release_group_mbid,
        .keep_all = TRUE
      )

    write_csv(results, output_file)

    message("Results saved.")

  } else {

    message("No candidates recovered.")
  }
}

# Final report

cat("\nTotal candidates:", nrow(results), "\n")

cat(
  "Albums recovered:",
  n_distinct(results$album_id),
  "/",
  nrow(albums),
  "\n"
)

remaining <- albums |>
  filter(!album_id %in% results$album_id)

if (nrow(remaining) > 0) {

  cat("\nRemaining albums:\n")

  print(
    remaining |>
      select(artist, album)
  )
}

print(results, n = Inf)
