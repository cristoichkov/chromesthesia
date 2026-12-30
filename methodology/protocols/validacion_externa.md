# Validación externa de Chromesthesia

**Estado del plan.** Propuesta para registrar antes de observar nuevas respuestas. Las nueve portadas y todos sus tamaños son desarrollo. Las nueve exclusiones internas estudian sensibilidad del ajuste. El conjunto externo permanece pendiente. El script 20 se probó con una imagen sintética.

## Diseño que conviene fijar antes de correr

1. **Pregunta primaria.** ¿Disminuye M05 el error medio de los grupos cromáticos poco frecuentes frente a M02 en imágenes nuevas con k = 8, manteniendo el aumento del error global por debajo de un margen previamente justificado? El tamaño 8 se propone después de inspeccionar el piloto. Debe declararse su origen exploratorio. Un resultado favorable en un solo criterio no bastaría para afirmar éxito conjunto.
2. **Unidades.** Usa la portada como unidad y el artista como agrupador. Define un marco de muestreo reproducible, con estratos visuales predefinidos de fondo dominante, fotografía, ilustración compleja, diseño geométrico y baja cromaticidad. Asigna un estrato principal sin mirar los resultados. Mantén juntos artista, reediciones y variantes de una misma imagen. Revisa duplicados aunque difiera la compresión. Excluye los artistas de desarrollo si el objetivo es generalizar a artistas nuevos.
3. **Tamaño de muestra.** Especifica la diferencia mínima de interés, el máximo deterioro tolerable del error global y la precisión deseada antes del muestreo. Estima por simulación cuántos artistas y portadas se requieren, variando la correlación intraartista, la heterogeneidad entre estratos y el porcentaje de datos sin grupos minoritarios. El piloto no justifica por sí mismo una cifra fija de portadas.
4. **Configuración.** Mantén V08, pesos 0,35/0,20/0,15/0,10/0,20, λ = 10, τ = 5, semilla 42, 50 000 píxeles como máximo y malla 4 × 4. Compara con k-means CIELAB (M02) usando la misma matriz por imagen. No vuelvas a seleccionar hiperparámetros sobre el conjunto de prueba. Si desarrollas M06, reserva otro conjunto para evaluarlo.
5. **Métricas.** Para cada píxel calcula la menor diferencia CIEDE2000 a la paleta. El error global es la media de esos valores. El error minoritario es la media sin ponderar de las medias de los grupos CIELAB de ancho 10 que ocupan entre 0,01 % y 1 % de la imagen. Cuando no existan grupos elegibles, registra ausencia y reporta el denominador. Nunca lo sustituyas por cero. La separación es la menor distancia entre dos colores. El cálculo de saliencia no mide atención humana.
6. **Análisis.** Usa diferencias pareadas M05 − M02 en unidades de ΔE00. Para los dos errores se prefieren valores negativos. Para separación se prefieren positivos. Presenta distribuciones, medias, medianas, incertidumbre y fracción de mejoras por estrato. Calcula intervalos por remuestreo de artistas completos conservando portadas y tamaños juntos. Define previamente la ponderación por artista o por portada y el tratamiento de estratos en el remuestreo. Una regla posible de éxito conjunto exige que el límite superior del intervalo del error minoritario quede por debajo de cero y el del error global por debajo del margen acordado. Declara por adelantado el nivel, la lateralidad y cualquier corrección si se contrastan varios desenlaces.
7. **Secundarios.** Compara k = 5 y 12, la separación, la sensibilidad a varias semillas y las simulaciones de visión cromática. Reporta rendimiento por imagen y tamaño en el mismo equipo. Para la comparación entre paquetes, proporciona a cada extractor los mismos píxeles cuando lo permita y documenta toda conversión. Evalúa por separado la elección de un subconjunto para gráficas y la extracción desde la imagen.
8. **Robustez.** En desarrollo varía λ y τ, retira cada componente por separado y renormaliza los pesos. Repite con umbrales y particiones cromáticas distintos para detectar ventajas dependientes del mismo criterio usado en el ajuste. Incluye un extractor externo como colouR y, para selección de subconjuntos, qualpalr. Preserva el conjunto de prueba para una sola comparación confirmatoria.
9. **Evaluación humana.** Para estudiar identidad visual, pide asociar una paleta a una portada entre distractores emparejados por complejidad y luminosidad. Para estudiar legibilidad, mide exactitud y tiempo al identificar categorías en puntos, líneas y barras. Aleatoriza orden, contrabalancea los métodos, oculta etiquetas y registra familiaridad musical. Considera efectos por participante y por imagen. Revisa los requisitos institucionales y prepara consentimiento y tratamiento de datos antes del reclutamiento. Una simulación de visión no sustituye la inclusión de usuarios reales.

## Cómo ejecutar la comparación básica

El ejecutable 20 cubre el contraste computacional M02–M05 y crea tablas listas para el análisis. No ajusta hipótesis, no calcula por sí mismo los intervalos de confianza ni recluta participantes. Los datos deben ser locales y las imágenes de ambos métodos comparten el mismo preprocesamiento. En presencia de transparencia se compone sobre blanco.

Prepara un CSV UTF-8 con cabecera `artwork_id,artist_id,stratum,file_path,sha256`. Usa identificadores de portada únicos en minúsculas, dígitos, guion o guion bajo, rutas absolutas o relativas a la raíz del proyecto y SHA-256 de 64 dígitos hexadecimales en minúsculas. Genera las huellas y congela el inventario antes de la extracción. Usa un directorio privado fuera del repositorio para las imágenes y para el manifiesto. Instala `digest`, `magick`, `farver`, `tibble`, `dplyr` y `withr`. Corre desde la raíz del proyecto.

```bash
Rscript methodology/tests/test_external.R
Rscript data-raw/scripts/20_external_validation.R ../externo/inventario.csv ../resultados-externos-v1
```

El segundo argumento debe ser un directorio nuevo. Se rechazan identificadores de portada y archivos idénticos al piloto, huellas incorrectas y repeticiones de píxeles normalizados. Revisa manualmente versiones casi idénticas y agrupación por artista. El script no detecta todas las reediciones ni comprueba derechos de uso. Ante una interrupción, conserva los diagnósticos y usa otro destino para el siguiente intento.

- `inventory.csv` conserva identificadores y huellas sin rutas privadas.
- `implementation.csv` registra hashes de los scripts de evaluación.
- `metrics.csv` incluye colores, cuatro métricas, disponibilidad de grupos y motivo de fallo o inelegibilidad.
- `paired.csv` contiene diferencias para cada imagen y tamaño. Examina `complete` y la disponibilidad de cada métrica por separado.
- `session.txt` conserva versiones del software y la configuración de ImageMagick.
