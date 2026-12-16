# Chromesthesia: Visual Saliency Evaluation

## Objective

Evaluate palette representation using
image-derived chromatic saliency weights.

## Initial method

S01: Frequency-tuned inspired Lab saliency.

The implementation calculates the Euclidean
distance between Gaussian-smoothed CIELAB
pixel vectors and the global CIELAB mean.

## Reference

Achanta, R., Hemami, S., Estrada, F.,
and Susstrunk, S. (2009).

Frequency-Tuned Salient Region Detection.

IEEE Conference on Computer Vision
and Pattern Recognition.

DOI: 10.1109/CVPR.2009.5206596

## Implementation decisions

- Preprocessed CIELAB images.
- Separable Gaussian convolution.
- Gaussian sigma: 1 pixel.
- Gaussian radius: 2 pixels.
- Replicated image boundaries.
- Sum-normalized saliency weights.
- CIEDE2000 representation distances.

## Limitations

This implementation is an adaptation,
not an exact replication of the original method.

Chromatic saliency is not equivalent to
human visual attention or artistic relevance.

Parameter sensitivity and alternative
saliency models require evaluation.

Human assessments are needed to validate
artistic fidelity.

The same saliency function should not be
the sole criterion used to validate methods
that explicitly optimize its weights.
