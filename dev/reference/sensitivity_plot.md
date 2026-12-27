# Create Sensitivity Analysis Plots

Generate publication-quality visualizations of partial identification
bounds as a function of sensitivity parameters.

## Usage

``` r
sensitivity_plot(
  bounds_object,
  param = "psi_sn",
  effect = c("both", "NIE", "NDE"),
  plot_type = c("bounds", "heatmap", "contour"),
  show_naive = TRUE,
  show_null = TRUE,
  color_scheme = "default",
  theme = "bw",
  ...
)
```

## Arguments

- bounds_object:

  An object of class `medrobust_bounds` returned by
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).

- param:

  Character string: the parameter on the x-axis, one of "psi_sn"
  (default), "psi_sp", "sn0" or "sp0".

- effect:

  Character string: "NIE", "NDE", or "both" (default).

- plot_type:

  Character string. Only "bounds" (default), a plot of the lower and
  upper bounds, is available. "heatmap" and "contour" are not
  implemented and give an error.

- show_naive:

  Logical indicating whether to overlay the naive estimate (assuming no
  misclassification). Default is TRUE.

- show_null:

  Logical indicating whether to show horizontal line at null value
  (effect = 1 for OR/RR, effect = 0 for RD). Default is TRUE.

- color_scheme:

  Not implemented. It has no effect; a value other than "default" gives
  a warning.

- theme:

  Character string for ggplot2 theme: "bw" (default), "minimal",
  "classic", "void".

- ...:

  Not used. Anything here gives a warning. To change the plot, add
  ggplot2 layers to the result.

## Value

A ggplot2 object that can be further customized or saved.

## Details

The plot shows how the lower and upper bounds vary as a function of one
sensitivity parameter. At each value, the band runs from the lowest to
the highest effect among the compatible sets, over all values of the
other parameters. The searches `"lhs"` (the default) and `"sobol"` of
[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
use each value only once, so neighboring values are grouped (at most 20
groups) and the band is drawn in steps; the caption says so. The band
covers only the points evaluated, so the full bounds at a value can be
wider. Use `grid_method = "regular"` for a band at exact values.

With `grid_method = "edges"` the band shows the sample of the region,
and long-dashed lines show the bounds, which are wider.

## Examples

``` r
# \donttest{
# Compute bounds to plot (see ?bound_ne)
sim <- simulate_dm_data(
  n = 8000,
  true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
  misclass_type = "mediator", confounders = 1, seed = 1
)
set.seed(1)
bounds <- bound_ne(
  data = sim@observed, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = list(
    sn0_range = c(0.80, 0.99), sp0_range = c(0.80, 0.99),
    psi_sn_range = c(0.8, 1.5), psi_sp_range = c(0.8, 1.5)
  ),
  n_grid = 10
)
#> Validating inputs...
#> Preparing data...
#> 
#> Computing bounds for mediator misclassification...
#> Search method: lhs 
#> Parameter sets to evaluate: 100 
#> 
#> Using advanced grid search method: lhs 
#> 
#> === Latin Hypercube Sampling ===
#> Samples: 100 
#> 
  |                                                                            
  |                                                                      |   0%
  |                                                                            
  |====                                                                  |   5%
  |                                                                            
  |=======                                                               |  10%
  |                                                                            
  |==========                                                            |  15%
  |                                                                            
  |==============                                                        |  20%
  |                                                                            
  |==================                                                    |  25%
  |                                                                            
  |=====================                                                 |  30%
  |                                                                            
  |========================                                              |  35%
  |                                                                            
  |============================                                          |  40%
  |                                                                            
  |================================                                      |  45%
  |                                                                            
  |===================================                                   |  50%
  |                                                                            
  |======================================                                |  55%
  |                                                                            
  |==========================================                            |  60%
  |                                                                            
  |==============================================                        |  65%
  |                                                                            
  |=================================================                     |  70%
  |                                                                            
  |====================================================                  |  75%
  |                                                                            
  |========================================================              |  80%
  |                                                                            
  |============================================================          |  85%
  |                                                                            
  |===============================================================       |  90%
  |                                                                            
  |==================================================================    |  95%
  |                                                                            
  |======================================================================| 100%
#> Compatible: 100/100 (100.0%)
#> 
#>  ============================================================ 
#> COMPUTATION COMPLETE
#> ============================================================ 
#> Time elapsed: 3.21 seconds
#> Compatible parameter sets: 100 / 100 (100.0%)
#> 
#> NIE Bounds (OR scale): [1.148, 1.457]
#> NDE Bounds (OR scale): [1.271, 1.613]
#> ============================================================ 
#> 

# Basic bounds plot
sensitivity_plot(bounds, param = "psi_sn", effect = "NIE")


# Show both effects
sensitivity_plot(bounds, param = "psi_sn", effect = "both")


# Customize the returned ggplot object
p <- sensitivity_plot(bounds, param = "psi_sn") +
  ggplot2::labs(title = "My Custom Title") +
  ggplot2::theme(legend.position = "bottom")
p

# }
```
