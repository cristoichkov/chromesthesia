# Chromesthesia · Versión experimental 0.2.0 <img src="man/figures/logo.png" align="right" width="152" alt="Chromesthesia" />

El catálogo incluye 135 paletas de nueve portadas. El mismo piloto sirvió para ajustar y evaluar M05. Falta evaluar su desempeño con una colección independiente.

![Medidas de sépalos de iris por especie con la paleta Volta](man/figures/iris.png)

**Para explorar sin R**, abre [la galería local](methodology/results/galeria.html) en tu navegador. Compara M02 frente a M05 para *The Dark Side of the Moon* con 12 colores. Después prueba *Crack the Skye* con 5, primero en la vista original y luego con protanopía simulada. Cada fila muestra la llamada de R que recupera los colores originales.

## Instalación

El archivo distribuido por separado `chromesthesia_0.2.0.tar.gz` ya incluye la viñeta y las ayudas. Si decides reconstruirlo desde este proyecto, ejecuta desde la carpeta que contiene el directorio `chromesthesia/`.

```bash
Rscript -e 'install.packages(c("farver","withr","colorspace","ggplot2","magick","knitr","rmarkdown","testthat"), repos = "https://cloud.r-project.org")'
R CMD build chromesthesia
R CMD check --as-cran chromesthesia_0.2.0.tar.gz
R CMD INSTALL chromesthesia_0.2.0.tar.gz
```

La compilación de la viñeta necesita Pandoc y la comprobación del manual PDF requiere LaTeX. Para instalar el archivo ya construido puedes usar solo `farver` y `withr` como dependencias obligatorias. Las funciones para ggplot2, simulación y archivos de imagen comprueban sus dependencias opcionales. En Linux, compilar `magick` desde fuentes puede requerir las bibliotecas de desarrollo de ImageMagick.

```r
library(chromesthesia)
chroma_albums()[, 1:4]
pal <- chroma_palette("king_crimson_in_the_court", 5)
barplot(1:5, col = pal, names.arg = LETTERS[1:5])
chroma_check(pal, simulate = TRUE)
library(ggplot2)
ggplot(iris, aes(Sepal.Length, Sepal.Width, colour = Species, shape = Species)) +
  geom_point(size = 2.5) +
  scale_colour_chroma("Volta", limits = levels(iris$Species)) +
  theme_minimal()
vignette("chromesthesia", package = "chromesthesia")
```

`chroma_extract("mi_imagen.png", n = 8)` devuelve una tabla. Usa `$hex` para recuperar los colores. La entrada también puede ser una matriz de cadenas #RRGGBB de hasta 512 píxeles por lado. Se puede ajustar el peso de cada componente, λ y τ. M05 es el único extractor público para imágenes nuevas. M01–M04 están disponibles en el catálogo y en los scripts de investigación.

## Qué significa cada tamaño

Los tamaños 5, 8 y 12 corresponden a ajustes independientes. Para otros tamaños se busca el subconjunto con mayor distancia mínima dentro del siguiente tamaño disponible. Con un color se elige el de mayor abundancia de la paleta de cinco. Los subconjuntos no se consideran resultados experimentales. Para mantener el color de una especie al filtrar, fija todos los niveles en `limits` o usa un vector con nombres. La abundancia no implica orden cuantitativo. Por eso esta versión solo ofrece escalas discretas.

## Auditar sin portadas

Ejecuta desde la raíz del proyecto. El script 17 reconstruye los dos CSV de `inst/extdata`. El 18 vuelve a calcular las tablas en `methodology/results/audit/` y coteja las existentes antes de escribir. El 19 reconstruye las simulaciones de visión y el 21 genera la galería con `jsonlite` y `colorspace`. Trabaja en una copia si deseas conservar intactos los resultados de tu entorno.

```bash
Rscript data-raw/scripts/17_build_catalog.R
Rscript data-raw/scripts/18_pilot_audit.R
Rscript data-raw/scripts/19_screen_catalog.R
Rscript data-raw/scripts/21_gallery.R
```

Los CSV clave son `overall.csv`, `by_artwork.csv`, `largest_relative_change.csv`, `regret_sensitivity.csv` y `lambda_ablation.csv`. La diferencia siempre se calcula como M05 menos M02 salvo en la ablación, que usa λ = 0 como referencia. En la separación mínima conviene un valor alto. En los seis errores conviene un valor bajo. Las proporciones del script 15 tienen orientación de pérdida y pueden llevar el signo opuesto.

## Volver a las matrices y a las imágenes

Consulta [REPRODUCIR.md](methodology/REPRODUCIR.md) para las etapas 00–16. Puedes comparar el nuevo extractor con los archivos de tu proyecto original sin copiarlos a este árbol. Desde la raíz de la copia revisada, proporciona la ruta al proyecto que contiene los RDS y las imágenes locales. Los tres scripts escriben resultados en la copia revisada. El primero requiere `farver` y `withr`. Los otros dos requieren además `digest`, `tibble` y `magick`.

```bash
# Ajusta esta variable a la carpeta privada real, con las portadas y los RDS.
datos="$HOME/Documents/chromesthesia-validacion-XXXXXXXX"
Rscript methodology/tests/replay_m05.R "$datos"
Rscript methodology/tests/source_sensitivity.R "$datos"
Rscript methodology/tests/check_rgb_drift.R "$datos"
```

El primero compara HEX, orden de selección y abundancia con el piloto. El segundo compara conjuntos de colores tras redimensionar otra vez. El tercero registra los cambios de píxel por imagen en `methodology/results/rgb_drift.csv`. La columna `hausdorff_de00` del segundo análisis toma, en ambas direcciones, la mayor distancia de un color a su vecino más próximo en la otra paleta. La comparación ignora el orden y no fuerza una correspondencia uno a uno. La sesión de preprocesamiento está en `methodology/results/reprocessed_environment.txt`. La semilla por sí sola no fija la decodificación de imagen.

## Continuar el artículo

- [Protocolo para nuevas portadas](methodology/protocols/validacion_externa.md). Separa el conjunto de desarrollo del externo y explica el script 20.
- [Propuesta del manuscrito](methodology/protocols/manuscrito.md). Incluye título, hipótesis, figuras y antecedentes.
- [Pruebas y cambios](REVISION.md). Resume el alcance de la comprobación y los pendientes.

La licencia MIT se refiere al software propio. Conserva privados los recursos visuales que no tengan permiso de redistribución. Antes de hacer público tu repositorio original revisa también el historial, las imágenes incrustadas y la procedencia de los metadatos. No se efectuó un envío a CRAN, una revista o GitHub.

## Cita y reproducibilidad

Usa `citation("chromesthesia")` y conserva la salida de `sessionInfo()`.
Para comprobar el tratamiento del negro puro ejecuta `Rscript methodology/tests/replay_m05.R --negro` desde la raíz. La reproducción completa requiere las imágenes y matrices privadas del piloto. Consulta el [diagnóstico](methodology/validation/0.1.1/DIAGNOSTICO.md).
