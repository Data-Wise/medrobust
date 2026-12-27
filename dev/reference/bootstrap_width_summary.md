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
#> NIE Lower: [0.8478, 1.0632]
#> NIE Upper: [0.9865, 1.3252]
#> NDE Lower: [1.0232, 1.3733]
#> NDE Upper: [1.2597, 1.6107]
#> -------------------------------------------------- 
#> 
compute_bound_se(bounds@bootstrap_results)                # standard errors
#> nie_lower_se nie_upper_se nde_lower_se nde_upper_se 
#>   0.09153116   0.13819988   0.13831805   0.14830541 
bootstrap_width_summary(bounds@bootstrap_results, "NIE")  # width of the bounds
#> $mean_width
#> [1] 0.1561867
#> 
#> $median_width
#> [1] 0.1472449
#> 
#> $sd_width
#> [1] 0.07779031
#> 
#> $min_width
#> [1] 0.06206178
#> 
#> $max_width
#> [1] 0.2708086
#> 
#> $iqr_width
#> [1] 0.0642019
#> 
#> $quantiles
#>       25%       50%       75% 
#> 0.1183082 0.1472449 0.1825101 
#> 
plot_bootstrap_distribution(bounds@bootstrap_results, "NIE", bounds)

# }
```
