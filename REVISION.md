# Actualización 0.1.1

La versión corregida y su protocolo de comprobación se describen en [Diagnóstico de reproducibilidad](methodology/validation/0.1.1/DIAGNOSTICO.md). Las cifras de 0.1.0 que siguen documentan la revisión inicial en Debian. Se conservan como referencia histórica. La ejecución en MAGINOT se recoge por separado.

# Cambios y alcance del dictamen

Revisión del 30 de diciembre de 2026. La copia de desarrollo 0.0.0.9000 se convirtió en una versión piloto instalable 0.1.0. Se conservaron los datos derivados de los experimentos, el nombre del autor, el correo de mantenimiento y la licencia MIT del software. Verifica estos datos antes de distribuir el paquete. Descomprime la copia en una carpeta distinta a tu repositorio de trabajo.

## Decisiones de diseño

- El paquete ofrece ocho funciones públicas. El catálogo contiene los resultados originales M01–M05. Para imágenes nuevas la interfaz pública implementa M05 V08 con λ = 10 y τ = 5 como valores iniciales. Es la selección del piloto. No se presupone que sea el mejor método para todas las imágenes.
- Solo se ofrecen escalas discretas. Los colores para 5, 8 y 12 posiciones proceden de extracciones independientes. Los tamaños intermedios son subconjuntos calculados y no forman parte de las 135 paletas evaluadas.
- El catálogo y el diagnóstico básico funcionan sin conexión. `farver` y `withr` son obligatorios. La lectura de archivos, las simulaciones y las escalas requieren, respectivamente, `magick`, `colorspace` y `ggplot2`. Las pruebas del estudio completo tienen más dependencias.
- Se conservan por separado el código de investigación y la biblioteca instalable. El motor de evaluación admite ahora las tres etapas de comparación y los lanzadores de Slurm indican el último método de cada una. Los scripts 14–16 conservan los controles específicos del piloto, incluidos los del recuento de 286 paletas únicas en las búsquedas. Usa el script 20 para un conjunto independiente.
- Se excluyen las imágenes, matrices, mapas de saliencia, historiales, cachés y salidas locales con portadas. Guarda el ZIP original para reproducir las entradas exactas. El archivo de código fuente que genera R incorpora la viñeta compilada y las tablas de catálogo.

## Comprobaciones realizadas

| Comprobación | Resultado y alcance |
|---|---|
| Construcción e instalación | R 4.5.0 en Debian 13, x86_64. Se instaló el archivo fuente en una biblioteca aparte y se consultó desde una sesión nueva. |
| `R CMD check` | Estado OK. Se ejecutaron 91 comprobaciones de testthat sin fallos, advertencias ni omisiones. |
| `R CMD check --as-cran` | Cero errores y advertencias. Una nota de primer envío, `New submission`. Sin envío real a CRAN. |
| Compatibilidad | Pruebas locales con ggplot2 3.5.1 y 4.0.5. Flujo de GitHub Actions preparado para más plataformas. |
| Datos archivados | 44 de 44 verificaciones numéricas constan como aprobadas en el archivo histórico `unified_evaluation_M05/regression_validation.csv`. Se probó el registro del motor hasta M03, M04 y M05. No se repitió la cadena 00–16 completa. |
| Imágenes originales | 9 de 9 fuentes con SHA-256 correcto. En la nueva transformación, 37 749 de 2 349 568 píxeles variaron en uno o más canales. |
| M05 con matrices archivadas | 27 de 27 paletas. Coincidieron los 225 colores, las posiciones, el orden de selección y las abundancias con error absoluto inferior a 0,00000001. |
| M05 desde archivos de imagen | 17 de 27 conjuntos idénticos. Para 5, 8 y 12 colores se obtuvieron 8, 6 y 3 coincidencias de nueve, respectivamente. El origen exacto de las diferencias de píxeles sigue abierto. |
| Galería | 135 paletas con cuatro condiciones de visión. Se revisaron 108 selecciones de álbum, tamaño y condición en navegador, con los cinco métodos por vista. |
| Flujo externo | Prueba técnica con imagen sintética. Aún no hay resultados sobre artistas independientes ni participantes humanos. |

Los archivos de `methodology/validation/` incluyen los registros de R y testthat. Las rutas absolutas del directorio temporal se sustituyeron por `.`. Las tablas de la revisión están en `methodology/results/`. Para reproducir las verificaciones, sigue [LEEME.md](LEEME.md).

## Antes de enviar

1. Revisar el código y las modificaciones asistidas por IA, la autoría, la licencia de los datos y la declaración de herramientas generativas que exija el destino editorial.
2. Completar las pruebas de R actual y de desarrollo en las plataformas previstas, especialmente macOS y Windows. Comparar la etapa de imagen con el entorno original de MAGINOT y conservar las versiones de las bibliotecas de decodificación.
3. Probar la interfaz en gráficas reales de usuarios externos, documentar incidencias y verificar que puedan repetir los ejemplos sin rutas privadas.
4. Registrar [el contraste externo](methodology/protocols/validacion_externa.md) antes de usar nuevos datos. Incluir un competidor independiente y medir el costo de ejecución. Si se quiere afirmar que las paletas facilitan la lectura de gráficas, medirlo con lectores.
5. Preparar un repositorio público limpio y un archivo versionado cuando se hayan revisado las condiciones de uso. Esta revisión se limita a los archivos entregados.
