# chromesthesia 0.2.0

* Add software citation metadata for GitHub and R.
* Illustrate the Volta scale with iris measurements in both guides.
* Document the completed 0.1.1 pilot replay on MAGINOT.
* Keep the catalog, extraction algorithm and public functions unchanged.

# chromesthesia 0.1.1

* Use the pilot RGB-to-CIELAB conversion in M05 and the external benchmark.
  Force exact black to (0, 0, 0) and bound lightness for sRGB inputs before
  assigning color groups. This prevents numerical noise around zero from
  giving black a separate group on some builds.
* Keep pilot parameters, reference palettes, and strict replay checks intact.
  Add tests for black, near-black, and white.

# chromesthesia 0.1.0

* First local pilot build. Includes 135 original palettes and their provenance.
* Adds user-image extraction with adjustable M05 weights and redundancy.
* Adds discrete color and fill scales, diagnostics and an offline vignette.
* Separates research scripts from the installable package.
