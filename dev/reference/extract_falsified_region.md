# Extract Falsified Region

Extract the parameter sets that the grid search evaluated and the data
falsified. Works for every `grid_method`, because
[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
records each evaluated set with its verdict.

## Usage

``` r
extract_falsified_region(bounds_object)
```

## Arguments

- bounds_object:

  An object of class `medrobust_bounds`

## Value

A data frame with columns `sn0`, `sp0`, `psi_sn` and `psi_sp`, one row
per falsified parameter set.

## Examples

``` r
# \donttest{
bounds <- bound_ne(
  data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = sensitivity_region(
    sn0_range = c(0.50, 0.90), sp0_range = c(0.80, 0.99),
    psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
  ),
  n_grid = 10, verbose = FALSE
)
falsified <- extract_falsified_region(bounds)
summary(falsified)  # the falsified sets have low specificity
#>       sn0              sp0             psi_sn          psi_sp 
#>  Min.   :0.5037   Min.   :0.8011   Min.   :1.009   Min.   :1  
#>  1st Qu.:0.6138   1st Qu.:0.8354   1st Qu.:1.582   1st Qu.:1  
#>  Median :0.7287   Median :0.8692   Median :2.117   Median :1  
#>  Mean   :0.7153   Mean   :0.8692   Mean   :2.048   Mean   :1  
#>  3rd Qu.:0.8223   3rd Qu.:0.9028   3rd Qu.:2.518   3rd Qu.:1  
#>  Max.   :0.8985   Max.   :0.9370   Max.   :2.984   Max.   :1  
# }
```
