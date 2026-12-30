# Verificación local del piloto. Ejecutar desde la raíz del proyecto.
# Solo lee el manifiesto y los archivos. No descarga ni modifica imágenes.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) && !identical(args, "--pixels")) {
  stop("Uso: Rscript data-raw/scripts/00d_verify_sources.R [--pixels]",
       call. = FALSE)
}

manifest <- "data-raw/metadata/artwork.csv"
if (!file.exists(manifest)) {
  stop("No se encontró ", manifest, ". Ejecuta desde la raíz del proyecto.",
       call. = FALSE)
}
if (!requireNamespace("digest", quietly = TRUE)) {
  stop("Falta el paquete de R 'digest'.", call. = FALSE)
}

records <- utils::read.csv(manifest, colClasses = "character",
                           stringsAsFactors = FALSE, na.strings = NULL)
required <- c("review_status", "artwork_id", "file_path", "sha256")
if (!all(required %in% names(records))) {
  stop("Faltan columnas en ", manifest, ". Se requieren ",
       paste(required, collapse = ", "), ".", call. = FALSE)
}
pilot <- records[records$review_status %in% "accepted_pilot", required]
if (nrow(pilot) != 9L || anyNA(pilot) ||
    !all(grepl("^[a-zA-Z0-9_-]+$", pilot$artwork_id)) ||
    anyDuplicated(pilot$artwork_id) || anyDuplicated(pilot$file_path) ||
    !all(grepl("^data-raw/artwork/[a-zA-Z0-9_-]+/cover[.](jpg|jpeg|png)$",
               pilot$file_path, ignore.case = TRUE)) ||
    !all(grepl("^[0-9A-Fa-f]{64}$", pilot$sha256))) {
  stop("Manifiesto inválido. Se esperan nueve filas 'accepted_pilot' con IDs ",
       "y rutas únicos (data-raw/artwork/<álbum>/cover.jpg o .png) y SHA-256 ",
       "de 64 dígitos hexadecimales.", call. = FALSE)
}

verify <- function(path, expected) {
  if (!file.exists(path)) return("FALTA")
  if (!file_test("-f", path) || file.access(path, 4L) != 0L) {
    return("NO LEGIBLE")
  }
  actual <- tryCatch(
    digest::digest(file = path, algo = "sha256", serialize = FALSE),
    error = function(e) NA_character_
  )
  if (is.na(actual)) return("ERROR DE LECTURA")
  if (!identical(actual, tolower(expected))) return("SHA-256 DISTINTO")
  "OK"
}

status <- vapply(seq_len(nrow(pilot)), function(i) {
  verify(pilot$file_path[i], pilot$sha256[i])
}, character(1))
cat(sprintf("%-18s %s\n", status, pilot$file_path), sep = "")
cat(sprintf("Coinciden %d de %d archivos del piloto.\n",
            sum(status == "OK"), length(status)))
if (any(status != "OK")) {
  stop("Revisa las rutas y las ediciones antes del preprocesamiento.",
       call. = FALSE)
}

# --pixels compara el resultado de la etapa 01 con los RGB históricos.
# Cada píxel ocupa tres bytes R, G, B. La coordenada x avanza primero.
if (identical(args, "--pixels")) {
  ref <- utils::read.csv("methodology/config/pilot_rgb_sha256.csv",
                         stringsAsFactors = FALSE)
  stopifnot(all(c("artwork_id", "width", "height", "sha256_rgb") %in% names(ref)),
            !anyNA(ref), nrow(ref) == nrow(pilot),
            setequal(ref$artwork_id, pilot$artwork_id),
            all(grepl("^[0-9a-f]{64}$", ref$sha256_rgb)),
            all(ref$width %in% 1:512), all(ref$height %in% 1:512))

  verify_rgb <- function(i) {
    path <- file.path("data-raw/experiments/preprocessed",
                      paste0(ref$artwork_id[i], ".rds"))
    if (!file.exists(path)) return("FALTA RDS")
    p <- readRDS(path)
    w <- ref$width[i]
    h <- ref$height[i]
    if (!is.data.frame(p) || !all(c("x", "y", "R", "G", "B") %in% names(p)) ||
        nrow(p) != w * h || !all(p$x == rep(seq_len(w), h)) ||
        !all(p$y == rep(seq_len(h), each = w))) return("GEOMETRÍA DISTINTA")
    rgb <- as.matrix(p[c("R", "G", "B")])
    if (!is.numeric(rgb) || !all(rgb %in% 0:255)) return("RGB INVÁLIDO")
    actual <- digest::digest(as.raw(t(rgb)), algo = "sha256", serialize = FALSE)
    if (!identical(actual, ref$sha256_rgb[i])) return("RGB DISTINTO")
    "OK"
  }
  pixels <- vapply(seq_len(nrow(ref)), function(i) {
    tryCatch(verify_rgb(i), error = function(e) "RDS NO LEGIBLE")
  }, character(1))
  cat(sprintf("%-18s %s\n", pixels, ref$artwork_id), sep = "")
  cat(sprintf("Coinciden %d de %d matrices RGB del piloto.\n",
              sum(pixels == "OK"), length(pixels)))
  if (any(pixels != "OK")) {
    stop("Revisa el preprocesamiento y las versiones antes de comparar con el piloto.",
         call. = FALSE)
  }
}
