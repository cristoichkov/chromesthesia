# Chromesthesia

<div class="sleeve">
<div class="intro">
<div class="eyebrow"><span class="tagline-rule"></span> R package &nbsp; / &nbsp; Experimental 0.2.0</div>
<h2>Color palettes<br><em>from album art.</em></h2>
<p>Choose from 135 palettes inspired by nine records. Compare five methods and plot your data in R.</p>
<div class="intro-actions"><a class="primary-action" href="articles/albums.html">Explore the gallery &nbsp;→</a><a href="articles/chromesthesia.html">Get started &nbsp;→</a></div>
</div>
<div class="art"><img src="logo.png" alt="Chromesthesia. A vinyl record surrounded by flowing bands of color in a hexagonal R package logo." width="365" height="365"></div>
</div>

<div id="spotlight" aria-label="Featured album palette">
<div class="record-head">
<div><div class="eyebrow">Featured palette</div><div id="record-name" aria-live="polite"><strong>Volta</strong> <span>Björk · 2007</span></div></div>
<div class="flip" hidden><button type="button" id="previous" aria-label="Previous album">←</button><span id="counter"></span><button type="button" id="next" aria-label="Next album">→</button></div>
</div>
<div class="colors" id="feature-colors"></div>
<div class="record-links"><span>Click a color to copy its HEX value.</span><a id="test" href="articles/access.html?album=bjork_volta&amp;method=M05&amp;n=5">Check contrast →</a></div>
</div>

<div class="start-grid">
<div>

## Installation

Use R 4.1 or later. To install the 0.2.0 candidate from GitHub, you need access to the private repository.

```r
install.packages(c("remotes", "ggplot2", "colorspace"))
remotes::install_github(
  "cristoichkov/chromesthesia@release/0.2.0"
)
```

<details>
<summary>Install from a source archive</summary>

In the folder containing the downloaded archive, run the following in R.

```r
install.packages(c("farver", "withr"))
install.packages("chromesthesia_0.2.0.tar.gz",
                 repos = NULL, type = "source")
```

</details>

The catalog works offline. Add `ggplot2` for discrete scales, `colorspace` for simulations and `magick` to read local images.

</div>
<div>

## Your first plot

Use *Volta* to distinguish three iris species. Map species to both color and shape so the groups remain identifiable in grayscale.

```r
library(chromesthesia)
library(ggplot2)

ggplot(iris, aes(Sepal.Length, Sepal.Width,
                 colour = Species, shape = Species)) +
  geom_point(size = 2.5) +
  scale_colour_chroma("Volta") +
  theme_minimal()
```

[See the scientific gallery →](articles/science.html)

</div>
</div>

## Working with the pilot

The palettes are intended for categories. Check the [closest pair and background contrast](articles/access.html) at your final figure size. The same nine covers informed tuning and evaluation. The [methods guide](articles/methods.html) explains what can be inferred from that pilot.

[Function reference](reference/index.html) · [Cite the package](authors.html#citation) · [MIT license](LICENSE.html)
