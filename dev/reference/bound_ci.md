# Confidence intervals for partial-identification bounds (Imbens-Manski)

Computes a confidence interval for the partial-identification set
returned by
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).
The raw estimated bound \[L, U\] is consistent but is *not* a confidence
set: when the identified set is narrow relative to the sampling
uncertainty of its endpoints, it under-covers the true effect at small
samples. `bound_ci()` widens the endpoints by their standard errors
using the Imbens & Manski (2004) construction, restoring approximately
nominal coverage of the true effect.

## Usage

``` r
bound_ci(
  bounds,
  data,
  exposure,
  mediator,
  outcome,
  confounders = NULL,
  misclassified_variable = NULL,
  n_boot = 200L,
  level = 0.95,
  seed = NULL
)
```

## Arguments

- bounds:

  A fitted `medrobust_bounds` object from
  [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).

- data:

  The data frame passed to
  [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).
  Rows with missing values are removed, as there. Data or column names
  that do not match `bounds` are an error.

- exposure, mediator, outcome:

  Column names, as in
  [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).

- confounders, misclassified_variable:

  The confounder names and `"exposure"` or `"mediator"`. Both can be
  omitted: `NULL` (the default) takes them from `bounds`. A value that
  differs from the one in `bounds` is an error.

- n_boot:

  Number of resamples for the endpoint standard errors (default 200).

- level:

  Confidence level (default 0.95).

- seed:

  Optional integer seed for reproducibility.

## Value

A named list with elements `NIE` and `NDE`, each a numeric vector with
`lower`, `upper` (the point bounds), `se_lower`, `se_upper` (endpoint
SEs), `ci_lower`, `ci_upper` (the Imbens-Manski confidence interval),
and `n_used_lower`, `n_used_upper` (the number of the `n_boot` resamples
behind each endpoint SE). An interval that cannot be computed is `NA`,
and the element `NIE_reason` or `NDE_reason` says why.

## Details

Endpoint standard errors are obtained by re-evaluating the effect at the
fixed minimizing/maximizing sensitivity parameter on resampled data (one
evaluation per resample, with no grid search), which is far cheaper than
a full bootstrap of the whole grid. Fits with `grid_method = "edges"`
differ; see below.

## Resamples that cannot be used

For fits with the other searches, a resample gives no effect at the
fixed parameter when it falsifies that parameter, or (under mediator
misclassification) when one of its cells has too few rows. Such
resamples are left out, so the standard error describes only the
resamples in which the parameter is compatible. This is common, because
the lowest and highest effects often lie at the edge of the compatible
region. The elements `n_used_lower` and `n_used_upper` give the number
used. If more than 10% are lost at any endpoint, `bound_ci()` warns: the
interval may then be too narrow and can change with the seed. A larger
`n_boot` makes it more stable but does not remove the first problem.

## Fits that searched the edges

For a fit with `grid_method = "edges"`, the default, the search is
repeated in each resample, in a short form. A bound at a limit set by
the data then moves with the data, and a resample is lost only when no
parameter set in the region fits it, or a cell has too few rows. A bound
of 0 or `Inf` that is marked as infinite has no standard error: the
interval ends there, and the other end uses the one-sided critical
value. The interval does not correct for the bounds being too narrow on
average with many groups or few rows (see
[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)).

## References

Imbens, G. W. and Manski, C. F. (2004). Confidence Intervals for
Partially Identified Parameters. *Econometrica*, 72(6), 1845-1857.
[doi:10.1111/j.1468-0262.2004.00555.x](https://doi.org/10.1111/j.1468-0262.2004.00555.x)

## See also

[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)

## Examples

``` r
# \donttest{
sim <- simulate_dm_data(
  n = 2000,
  true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
  misclass_type = "mediator", confounders = 1, seed = 1
)
bounds <- bound_ne(
  data = sim@observed, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = list(
    sn0_range = c(0.80, 0.99), sp0_range = c(0.80, 0.99),
    psi_sn_range = c(0.8, 1.5), psi_sp_range = c(0.8, 1.5)
  ),
  n_grid = 10, verbose = FALSE
)

# Widen the raw bounds [L, U] into Imbens-Manski confidence intervals
ci <- bound_ci(
  bounds, data = sim@observed, exposure = "A", mediator = "M_star",
  outcome = "Y", n_boot = 50, seed = 1
)
ci$NDE
#>        lower        upper     se_lower     se_upper     ci_lower     ci_upper 
#>    1.2249225    1.6774407    0.1842724    0.1968514    0.9217498    2.0013089 
#> n_used_lower n_used_upper 
#>   50.0000000   50.0000000 
# }
```
