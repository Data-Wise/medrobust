# Compute Naive Effects

Natural effects of an analysis that ignores misclassification. They are
computed by g-computation, on the same scale and with the same
definitions as the bounds: a logistic model for the mediator, and one
for the outcome with an exposure-by-mediator interaction, averaged over
the observed confounders.

## Usage

``` r
compute_naive_effects(
  data,
  exposure,
  mediator,
  outcome,
  confounders,
  effect_scale
)
```

## Value

List with elements nie and nde
