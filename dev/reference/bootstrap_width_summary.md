# Compute Width of Bootstrap Distribution

Compute the mean, median, and range of bound widths from bootstrap
samples.

## Usage

``` r
bootstrap_width_summary(bootstrap_results, effect = "NIE")
```

## Arguments

- bootstrap_results:

  The `bootstrap_results` property of a
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  fit with `bootstrap = TRUE`

- effect:

  Character string: "NIE" or "NDE"

## Value

List with `mean_width`, `median_width`, `sd_width`, `min_width`,
`max_width`, `iqr_width` and `quantiles` (25%, 50% and 75%) of the width
of the bounds over the replicates

## Examples

``` r
# \donttest{
# Bounds with a small bootstrap; use 1000 or more replicates in practice
region <- sensitivity_region(
  sn0_range = c(0.50, 0.70), sp0_range = c(0.90, 0.99),
  psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
)
set.seed(1)
bounds <- bound_ne(
  data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = region, n_grid = 10,
  bootstrap = TRUE, bootstrap_reps = 5, verbose = FALSE
)
#> Warning: Fewer than 100 successful bootstrap iterations. Results may be unreliable.

bounds@bootstrap_results                                  # intervals
#> 
#> Bootstrap Confidence Intervals
#> -------------------------------------------------- 
#> Method: percentile
#> Replications: 5 (failed: 0)
#> Confidence Level: 95%
#> 
#> NIE Lower: [1.0132, 1.0492]
#> NIE Upper: [1.0788, 1.1832]
#> NDE Lower: [1.0788, 1.4757]
#> NDE Upper: [1.2380, 1.5725]
#> -------------------------------------------------- 
#> 
compute_bound_se(bounds@bootstrap_results)                # standard errors
#> nie_lower_se nie_upper_se nde_lower_se nde_upper_se 
#>   0.01613856   0.04535683   0.16253520   0.14563661 
bootstrap_width_summary(bounds@bootstrap_results, "NIE")  # width of the bounds
#> $mean_width
#> [1] 0.09603587
#> 
#> $median_width
#> [1] 0.08726104
#> 
#> $sd_width
#> [1] 0.03788067
#> 
#> $min_width
#> [1] 0.06543044
#> 
#> $max_width
#> [1] 0.1580245
#> 
#> $iqr_width
#> [1] 0.03543802
#> 
#> $quantiles
#>        25%        50%        75% 
#> 0.06701266 0.08726104 0.10245068 
#> 
plot_bootstrap_distribution(bounds@bootstrap_results, "NIE", bounds)

# }
```
