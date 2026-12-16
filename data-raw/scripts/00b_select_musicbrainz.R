# Chromesthesia
# MusicBrainz release-group selection
# Version: 0.1.0

library(dplyr)
library(readr)

metadata_dir <- "data-raw/metadata"

albums <- read_csv(
  file.path(metadata_dir, "albums.csv"),
  show_col_types = FALSE
)

candidates <- read_csv(
  file.path(metadata_dir, "musicbrainz_candidates.csv"),
  show_col_types = FALSE
)

selected <- candidates |>
  inner_join(albums, by = "album_id") |>
  filter(
    tolower(matched_artist) == tolower(artist),
    tolower(matched_album) == tolower(album),
    primary_type == "Album",
    substr(first_release_date, 1, 4) == as.character(year)
  ) |>
  select(
    album_id,
    artist,
    album,
    year,
    release_group_mbid,
    first_release_date,
    primary_type,
    score
  )

# Validate unambiguous matches

if (anyDuplicated(selected$album_id)) {
  print(selected)
  stop("Multiple matching release groups. Manual review required.")
}

missing <- setdiff(
  albums$album_id,
  selected$album_id
)

if (length(missing) > 0) {
  print(missing)
  stop("Some albums require manual review.")
}

stopifnot(nrow(selected) == nrow(albums))

write_csv(
  selected,
  file.path(metadata_dir, "musicbrainz_selected.csv")
)

print(selected, n = Inf, width = Inf)

cat("\nSelected albums:", nrow(selected), "\n")
cat("Validation: OK\n")
