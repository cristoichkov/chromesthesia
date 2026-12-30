# Reproducibilidad de M05 en Chromesthesia 0.1.1

## Hallazgo del 30 de diciembre de 2026

En MAGINOT, la versión 0.1.0 reprodujo los 2 349 568 píxeles del piloto. Coincidieron exactamente 24 de 27 conjuntos de colores. Al exigir además la posición, el orden interno de selección y las abundancias con diferencia absoluta inferior a 0,00000001, pasaron 23 de 27. Los cuatro casos se reprodujeron localmente bajo condiciones numéricas controladas.

| Portada | k | Colores comunes | Hausdorff en ΔE00 | Resultado local que reproduce la discrepancia |
|---|---:|---:|---:|---|
| Volta | 8 | 7 | 11,548590 | En la elección 6 se seleccionó #1B1417 en lugar de #351716. |
| Volta | 12 | 11 | 11,063998 | En la elección 6 se seleccionó #190F0D en lugar de #351716. |
| Nevermind | 12 | 11 | 1,405051 | En la elección 6 se seleccionó #01010B en lugar de #030511. |
| Crack the Skye | 12 | 12 | 0 | Se invirtieron los pasos 9 y 10 para #B6782C y #1B1616. |

Las comparaciones de colores comunes, distancias y orden proceden de la salida de MAGINOT. La identificación de los HEX sustituidos y los pasos de selección procede de la reproducción local y del análisis de los candidatos. La tabla de MAGINOT por sí sola no identifica esos códigos.

## Mecanismo

El preprocesamiento de investigación usa RGB → CIELAB. La primera implementación del paquete convertía las cadenas HEX directamente a CIELAB. Con una compilación de farver 2.1.2 que permite multiplicación y suma fusionadas (FMA), el negro puro produjo una luminosidad de −2,220446049250313 × 10⁻¹⁶ en la conversión directa. La representación de la imagen en RGB siguió intacta.

Al clasificar cada píxel por intervalos de amplitud 10, la operación `floor(L / 10)` asignó −1 al negro. En la referencia le corresponde 0. Se creó así un grupo artificial. Los pesos de M05 dependen del número de píxeles de cada grupo y de si este es minoritario. En *Crack the Skye*, por ejemplo, 63 píxeles negros quedaron separados de un grupo de 32 261 píxeles. Ese nuevo grupo ocupó solo 0,024 % de la imagen y obtuvo peso como grupo minoritario.

Se reprodujeron los cuatro resultados modificando únicamente la clasificación del negro con las muestras y los candidatos fijados. También se reprodujeron al ejecutar el extractor 0.1.0 sin cambios usando farver compilado con FMA. Los registros comparativos corresponden a Debian 13, R 4.5.3, OpenBLAS y farver 2.1.2, con el binario de Debian y una compilación local con GCC 14.2.0 y opciones `-O2 -mfma -ffp-contract=fast`. En la instalación de MAGINOT falta comprobar el valor directo de L*. Las opciones exactas del compilador de MAGINOT son desconocidas.

## Corrección

El paquete decodifica los bytes RGB y utiliza la misma conversión a CIELAB que el piloto. Define (0, 0, 0) para el negro RGB exacto y limita la luminosidad al intervalo [0, 100] de las entradas sRGB. La corrección se aplica también a la evaluación externa mediante el script 20. Se conservan los valores de a* y b* de los demás colores, incluidos los negativos. Los tonos próximos al negro conservan su luminosidad.

No se modificaron los píxeles, los resultados de referencia, los parámetros de M05 ni la regla de aprobación. El extractor no consulta el catálogo ni los resultados del piloto para producir una nueva paleta.

## Verificación en tu equipo

Desde la raíz de la versión 0.1.1 se puede inspeccionar el negro y los controles blanco y gris oscuro sin disponer de imágenes.

```bash
Rscript methodology/tests/replay_m05.R --negro
```

Si la primera columna de luminosidad resulta levemente negativa para el negro y la corregida vale cero, la instalación local presenta el mismo comportamiento. Si ambas columnas dan cero, conserva el registro de ejecución y comprueba el entorno y la biblioteca que R ha cargado antes de atribuirlo a FMA.

Con el ZIP privado del piloto en el directorio padre se ejecutan los controles de entrada y las tres pruebas con la versión de código actual.

```bash
CHROMA_CORES=4 python3 ../chromesthesia-piloto.zip
```

El lanzador crea una nueva carpeta de validación y deja intactas las anteriores. Para confirmar la reproducción completa en MAGINOT se esperan cero diferencias RGB, 27 de 27 paletas correctas en el ensayo con matrices y 27 de 27 conjuntos idénticos desde las imágenes. Examina también la línea «Negro #000000» y conserva el archivo generado `methodology/results/black_probe.csv`. Una prueba positiva establece la reproducción del piloto en ese entorno. La validación externa con otras portadas sigue pendiente.

## Archivos de respaldo

Los archivos de 0.1.0 en la carpeta hermana corresponden a la revisión inicial. Aquí se incluyen las dos ejecuciones locales de contraste con la versión anterior en los cuatro casos, la verificación completa de las matrices con la corrección, los controles de R y los datos de la prueba numérica. Los registros tienen rutas locales abreviadas. Las tablas de la ejecución completa de 0.1.1 se encuentran en `methodology/results/`. En la prueba local desde los archivos de imagen se usó una versión de ImageMagick distinta a la de MAGINOT. La prueba desde las matrices es la que permite distinguir el efecto numérico del redimensionamiento.

## Resultado de la comprobación local con 0.1.1

Con R 4.5.3 y farver 2.1.2 compilado con FMA, las 27 paletas reconstruidas desde las nueve matrices del piloto coincidieron en las 225 posiciones HEX, el orden de selección y las abundancias dentro de la tolerancia. La mayor diferencia absoluta de abundancias fue 2.78e-17. Las 99 comprobaciones de testthat pasaron en el control del paquete con R 4.5.0. El resultado de `R CMD check` fue `Status: OK`.

Al procesar otra vez las imágenes en el entorno de prueba con ImageMagick 7.1.1.39 se observaron 37 749 píxeles distintos de 2 349 568. Coincidieron 17 de 27 conjuntos. En la ejecución de 0.1.0 en MAGINOT con ImageMagick 7.1.1.47 los píxeles fueron idénticos. La discrepancia de preprocesamiento en Debian y la de clasificación de negros son fenómenos distintos. Esta revisión no determina cuál de las diferencias entre bibliotecas de imagen explica el cambio de píxeles.

## Resultado en MAGINOT con 0.1.1

Según el registro del responsable del proyecto, con R 4.5.3, farver 2.1.2 e ImageMagick 7.1.1.47, cambiaron 0 de 2 349 568 píxeles. Coincidieron 27/27 paletas desde matrices en colores, orden y abundancias y 27/27 conjuntos desde imágenes. Este resultado documenta la reproducción del piloto en ese entorno.
