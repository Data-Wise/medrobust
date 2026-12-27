# Print, summarize and plot partial identification bounds

Methods for the result of
[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md):

- `print(bounds)` shows the bounds, the number of compatible parameter
  sets and the bootstrap intervals, if any.

- `summary(bounds)` adds the sensitivity region, the naive estimates and
  the first compatible parameter sets.

- `plot(bounds)` draws the bounds of both effects as error bars, with
  the naive estimates as diamonds and a dashed line at no effect.

None of them shows the analytic confidence intervals; use
`bounds@analytic_ci`.

## Value

[`print()`](https://rdrr.io/r/base/print.html) and
[`summary()`](https://rdrr.io/r/base/summary.html) return the object
invisibly; [`plot()`](https://rdrr.io/r/graphics/plot.default.html)
returns a ggplot2 object.

## See also

[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md),
[`sensitivity_plot`](https://data-wise.github.io/medrobust/dev/reference/sensitivity_plot.md),
[`as.data.frame.medrobust_bounds`](https://data-wise.github.io/medrobust/dev/reference/as.data.frame.medrobust_bounds.md)

## Examples

``` r
# \donttest{
bounds <- bound_ne(
  data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = sensitivity_region(
    sn0_range = c(0.50, 0.70), sp0_range = c(0.90, 0.99),
    psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
  ),
  n_grid = 10, verbose = FALSE
)
summary(bounds)
#> 
#> ====================================================================== 
#> PARTIAL IDENTIFICATION BOUNDS
#> ====================================================================== 
#> 
#> Effect Scale: OR 
#> Misclassified Variable: mediator 
#> 
#> ---------------------------------------------------------------------- 
#> NATURAL INDIRECT EFFECT (NIE)
#> ---------------------------------------------------------------------- 
#>   Lower Bound: 1.0347
#>   Upper Bound: 1.2279
#>   Width:       0.1932
#> 
#> ---------------------------------------------------------------------- 
#> NATURAL DIRECT EFFECT (NDE)
#> ---------------------------------------------------------------------- 
#>   Lower Bound: 1.0883
#>   Upper Bound: 1.2916
#>   Width:       0.2033
#> 
#> ---------------------------------------------------------------------- 
#> SENSITIVITY ANALYSIS
#> ---------------------------------------------------------------------- 
#>   The bounds come from a search of the edges. The counts describe a separate
#>   even sample of the region.
#>   Parameter sets sampled:   100
#>   Compatible sets:          58 (58.0%)
#>   Falsified sets:           42 (42.0%)
#> 
#> ====================================================================== 
#> Use summary() for detailed diagnostics
#> ====================================================================== 
#> 
#> 
#> ====================================================================== 
#> DETAILED SUMMARY
#> ====================================================================== 
#> 
#> Sensitivity Region:
#>   Sn0:     [0.500, 0.700]
#>   Sp0:     [0.900, 0.990]
#>   psi_Sn:    [1.000, 3.000]
#>   psi_Sp:    [1.000, 1.000]
#> 
#> Naive Estimates (no measurement error correction):
#>   NIE: 1.0436
#>   NDE: 1.2437
#> 
#> Data Summary:
#>   Sample size: 5000
#> 
#> Parameter Sets Behind the Bounds:
#>      bound sn0       sp0 psi_sn psi_sp      NIE      NDE
#>  NIE_lower 0.5 0.9900000      3      1 1.034690 1.291600
#>  NIE_upper 0.5 0.9386839      1      1 1.227932 1.088339
#>  NDE_lower 0.5 0.9386839      1      1 1.227932 1.088339
#>  NDE_upper 0.5 0.9900000      3      1 1.034690 1.291600
#> 
#> Lower Limits Set by the Data:
#>  parameter outcome lower_limit          cell
#>        sn0       0   0.1028534 A = 0, C1 = 0
#>        sn1       1   0.2857143 A = 1, C1 = 0
#>        sp0       0   0.9386839 A = 0, C1 = 1
#>        sp1       1   0.8657718 A = 0, C1 = 1
#> 
#> Compatible Parameter Sets (first 5):
#>         sn0       sp0   psi_sn psi_sp      NIE      NDE
#> 1 0.6623158 0.9638814 2.582140      1 1.058180 1.262930
#> 2 0.5342350 0.9843078 1.550391      1 1.061790 1.258635
#> 3 0.6080779 0.9768226 1.446103      1 1.065452 1.254310
#> 4 0.5828715 0.9820444 1.244971      1 1.070848 1.247989
#> 5 0.5258693 0.9648838 1.009273      1 1.123423 1.189584
#> 
plot(bounds)

# }
```
