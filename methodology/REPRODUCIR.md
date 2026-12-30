# Reproducir el piloto de Chromesthesia

Para usar las paletas ya calculadas basta instalar el paquete. Este protocolo reconstruye los experimentos desde las nueve imágenes locales. Requiere el proyecto fuente con `data-raw/` y `methodology/`. Los scripts escriben resultados en `data-raw/experiments/` y reemplazan `data-raw/metadata/artwork_features.csv`. Trabaja en una copia independiente y conserva los resultados originales aparte. Puede iniciarse con `experiments/` vacío.

## Preparación

Ejecuta los bloques en Bash desde la raíz del proyecto. El piloto registró R 4.5.3 en Rocky Linux 10.2. Para los scripts se necesitan R con soporte de `|>`, `dplyr` ≥ 1.1.1, `digest`, `farver`, `furrr`, `future`, `magick` con ImageMagick, `parallelly`, `purrr`, `readr`, `tibble` y `tidyr`. Algunas pruebas sintéticas adicionales usan `png`. Fuera de Slurm la ejecución es secuencial. En una asignación, `00_parallel.R` utiliza `SLURM_CPUS_PER_TASK` y los núcleos disponibles.

Usa copias autorizadas de las ediciones indicadas en `data-raw/metadata/artwork.csv`. Colócalas sin recomprimir en las rutas de `file_path`. El verificador indica las rutas faltantes y termina con código distinto de cero si hay discrepancias. Las etapas históricas 00a–00c consultan servicios externos o actualizan metadatos y se omiten al reproducir este inventario fijo.

```bash
(
  set -euo pipefail
  Rscript --vanilla data-raw/scripts/00d_verify_sources.R
  mkdir -p methodology/logs
  Rscript --vanilla - > methodology/logs/entorno-piloto.txt <<'RS'
pkgs <- c("digest", "dplyr", "farver", "furrr", "future", "magick",
          "parallelly", "purrr", "readr", "tibble", "tidyr")
print(vapply(pkgs, function(p) as.character(packageVersion(p)), character(1)))
stopifnot(packageVersion("dplyr") >= "1.1.1")
print(magick::magick_config())
print(sessionInfo())
RS
  Rscript --vanilla data-raw/scripts/01_run_preprocessing.R
  Rscript --vanilla data-raw/scripts/00d_verify_sources.R --pixels
)
```

**Comprueba los dos controles antes de continuar.** El primero compara los bytes de cada archivo con su SHA-256. El segundo verifica las dimensiones y la huella de los píxeles redimensionados frente a `methodology/config/pilot_rgb_sha256.csv`. Esta huella usa tres bytes RGB por píxel, de izquierda a derecha y de arriba abajo, sin cabecera. Los archivos RDS originales son la referencia.

En una repetición con R 4.5.0, `magick` 2.8.5 e ImageMagick 7.1.1.39 coincidieron las nueve fuentes y sus dimensiones de salida, pero 37 749 de 2 349 568 píxeles cambiaron en al menos un canal (1.61 %). Si falla solo el segundo control, contrasta las versiones del entorno y las bibliotecas de imagen. Una ejecución con píxeles distintos debe registrarse como análisis de sensibilidad. No sustituyas las huellas históricas para hacerla coincidir.

## Extracción, selección y evaluación

El motor 09 se ejecuta tres veces. `CHROMESTHESIA_MAX_METHOD` limita los métodos habilitados en `extraction_registry.csv` hasta el indicado, con M05 como predeterminado. `CHROMESTHESIA_EVAL_DIR` separa los resultados. El paso 11 lee el directorio de M04, que 14 y 15 también necesitan como referencia. La última evaluación incluye M05 después de fijar la configuración en 16.

```bash
(
  set -euo pipefail
  export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1
  export BLIS_NUM_THREADS=1 RCPP_PARALLEL_NUM_THREADS=1
  ejecutar_etapa() {
    Rscript --vanilla "data-raw/scripts/$1.R"
  }
  evaluar_metodos() {
    export CHROMESTHESIA_MAX_METHOD="$1"
    export CHROMESTHESIA_EVAL_DIR="data-raw/experiments/$2"
    Rscript --vanilla methodology/tests/test_evaluation_engine.R
    ejecutar_etapa 09_run_evaluation_engine
  }

  ejecutar_etapa 02_run_image_features
  ejecutar_etapa 03_run_baseline_methods
  ejecutar_etapa 04_run_palette_metrics
  ejecutar_etapa 05_run_extended_metrics
  ejecutar_etapa 06_run_spatial_metrics
  ejecutar_etapa 07_run_saliency_metrics
  ejecutar_etapa 08_run_spatial_extraction
  evaluar_metodos M03 unified_evaluation

  ejecutar_etapa 10_run_saliency_extraction
  evaluar_metodos M04 unified_evaluation_M04
  ejecutar_etapa 11_compare_saliency

  ejecutar_etapa 12_run_hybrid_weights
  ejecutar_etapa 13_run_hybrid_extraction
  ejecutar_etapa 14_evaluate_hybrid
  ejecutar_etapa 15_hybrid_pareto
  ejecutar_etapa 16_finalize_hybrid
  evaluar_metodos M05 unified_evaluation_M05
)
```

## Controles de salida

Cada `unified_metrics.csv` debe tener 81, 108 y 135 filas, respectivamente, para nueve portadas y tres tamaños (5, 8 y 12). Revisa también `regression_validation.csv`. El paso 12 caracteriza seis perfiles preliminares. El paso 13 usa ocho perfiles de `hybrid_profiles_v2.csv` y cinco valores de λ. El piloto produjo 1 080 ejecuciones y, al eliminar repeticiones dentro de cada combinación de portada y tamaño, quedaron 286 paletas en total. Se eligió V08 con λ = 10 y τ = 5. La tabla `hybrid_selected/hybrid_colors.csv` contiene 27 paletas y 225 filas de color.

Los pasos 14–16 comprueban cantidades y parámetros concretos del piloto. Si cambian, identifica la primera etapa discrepante antes de interpretar los resultados. Una colección nueva requiere adaptar esos controles y separar el ajuste de la validación externa.
