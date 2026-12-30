# Propuesta de manuscrito

## Título de trabajo

*Chromesthesia: Balancing rare-color representation and palette separation in album artwork with R*

## Contribución y alcance

La pregunta relevante es cuándo conviene aceptar un mayor error global para recuperar colores poco frecuentes y reducir la redundancia. El programa permite contrastar esa decisión con elecciones más simples usando imágenes musicales y tres tamaños de paleta. La saliencia cromática aproxima una propiedad de la imagen. Para sostener afirmaciones sobre identidad artística o legibilidad se requieren medidas independientes.

## Resumen provisional de los resultados de desarrollo

Se analizaron nueve portadas con cinco métodos y tres tamaños de paleta. En comparación con k-means en CIELAB, la configuración híbrida redujo el error de grupos cromáticos poco frecuentes en 17 de 27 combinaciones y aumentó la separación mínima en 15. Se observó un aumento del error global en 26 combinaciones. La variación de la separación dependió de la portada y de la condición de visión simulada. El control de redundancia produjo mejoras de separación en nueve combinaciones frente a la misma configuración sin penalización, sin cambios en las otras 18. Se requiere evaluar la generalización en nuevas imágenes y probar el desempeño en tareas gráficas. El resumen describe un piloto y no incluye resultados futuros.

## Estructura

1. **Introducción.** Comenzar con dos tonos casi negros de *The Dark Side of the Moon*. Representan bien un fondo dominante, pero consumen dos posiciones de una paleta pequeña. Explicar el problema de la cuantización, revisar antecedentes, separar fidelidad visual de discriminación y formular el objetivo verificable.
2. **Materiales y métodos.** Definir la unidad de muestreo, edición de portada, licencia y control de duplicados. Identificar el conjunto de desarrollo y el externo. Documentar sRGB, redimensionamiento, semilla, parámetros y modos de fallo.
3. **Algoritmo.** Explicar los candidatos regionales y globales, ponderación de los píxeles, selección voraz y penalización gaussiana por pares. Distinguir los cinco componentes del ajuste de los siete criterios usados para comparar configuraciones. Justificar las decisiones compartidas con la evaluación.
4. **Diseño de la biblioteca.** Mostrar la consulta del catálogo, la extracción sobre una matriz redistribuible, el diagnóstico por pares y el uso de símbolos redundantes en ggplot2. Medir tiempo y memoria con las mismas imágenes, tamaños y entorno.
5. **Resultados.** Presentar diferencias por portada y tamaño, primero en unidades originales. Distinguir selección interna, ablación, sensibilidad y evaluación externa. Identificar la influencia de *Nevermind* y *The Dark Side of the Moon*. Incluir casos en que M02 vence.
6. **Discusión.** Precisar cuándo usar cada método. Analizar la correlación entre objetivos, el efecto de la cuantización y la sensibilidad al redimensionamiento. Delimitar el alcance de cualquier afirmación perceptual. Concluir con recomendaciones prácticas.
7. **Disponibilidad.** Archivar código versionado, manifiesto, resultados derivados y datos de demostración con derechos claros. Declarar las herramientas de IA utilizadas y la verificación humana realizada, sin atribuir revisiones pendientes al autor.

## Figuras y tablas prioritarias

- Figura 1. Flujo de una imagen redistribuible hacia candidatos, selección y evaluación, con la fórmula del criterio.
- Figura 2. Pares M02 y M05 por portada en error global, grupos minoritarios y separación, con paneles por k.
- Figura 3. Efecto de la penalización a perfil fijo, sensibilidad al escalado de los objetivos y casos influyentes.
- Figura 4. Legibilidad por tipo de marca gráfica y condición de visión, dejando explícito qué datos son simulados.
- Tabla 1. Comparación funcional con colouR, qualpalr y otras herramientas de R. Tabla 2. Resultados externos y costo de cómputo. El piloto debe identificarse por separado.

## Referencias de partida

- Inglis, A. [colouR](https://cran.rstudio.org/web/packages/colouR/vignettes/colouR.html). Extracción desde imágenes, álbumes y escalas de ggplot2.
- Larsson, J. [qualpalr](https://cran.r-project.org/package=qualpalr). Selección maximin y adaptaciones a deficiencias de visión cromática.
- Lin, S. y Hanrahan, P. (2013). [Modeling How People Extract Color Themes from Images](https://vis.stanford.edu/papers/color-themes.html). Selección humana de paletas y validación.
- Szafir, D. A. (2018). [Modeling Color Difference for Visualization Design](https://doi.org/10.1109/TVCG.2017.2744359). Dependencia de la discriminación con el tipo de marca.
- Zheng, Q. et al. (2022). [Image-guided color mapping for categorical data visualization](https://doi.org/10.1007/s41095-021-0258-0). Dos objetivos de similitud y discriminación, con estudio controlado.
- Liu et al. (2024). [Image-Driven Harmonious Color Palette Generation for Diverse Information Visualization](https://doi.org/10.1109/TVCG.2022.3226218). Paletas guiadas por imágenes, saliencia y evaluación de visualizaciones.
- [colorspace](https://cran.r-project.org/package=colorspace). Simulación y evaluación de color.
- [Política de CRAN](https://cran.r-project.org/web/packages/policies.html), [The R Journal](https://journal.r-project.org/submissions.html), [JOSS](https://joss.readthedocs.io/en/latest/submitting.html) y [Cover Art Archive](https://coverartarchive.org/). Consultar nuevamente al decidir el envío.
