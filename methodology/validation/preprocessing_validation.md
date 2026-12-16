# Chromesthesia preprocessing validation

## Issue

Incorrect RGB channel and spatial pixel ordering
invalidated the initial artwork characterization.

## Development history

- v0.1.0: Incorrect RGB and spatial reconstruction.
- v0.2.0: Correct RGB recovery, incorrect spatial order.
- v0.3.0: Matrix indexing did not resolve spatial ordering.
- v0.4.0: Independent RGB channel extraction.

## Final implementation

Image processing uses magick for image reading,
sRGB conversion and Lanczos resizing.

RGB channels are extracted independently from
the bitmap dimensions (channel, x, y).

Perceptual color conversion uses farver.

## Validation results

Date: 2026-12-16

- RGB reference colors: 6/6 PASS.
- CIELAB conversion consistency: 6/6 PASS.
- Spatial integrity: 6/6 PASS.
- Independent PNG diagnostic: PASS.
- Volta visual reconstruction: PASS.

## Volta case study

Before correction:
- Mean chroma: 2.877485
- Achromatic fraction: 0.871719

After correction:
- Mean chroma: 70.39453
- Achromatic fraction: 0.04878616
- Most frequent color: #D92D1B
- Pixel count: 175628 / 262144

## Remaining limitations

- ICC profile management.
- Alpha channel handling.
- Image resolution sensitivity.
- Resampling filter sensitivity.
- Independent colorimetric reference validation.

## Status

Version 0.4.0 passed the implemented chromatic
and spatial validation tests.
