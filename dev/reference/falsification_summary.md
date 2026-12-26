# Summarize Falsification Results

Provides a detailed summary of which regions of the sensitivity
parameter space are empirically falsified by the data. Helps understand
which assumptions about misclassification are most constrained by the
observed data.

## Usage

``` r
falsification_summary(
  bounds_object,
  by_parameter = TRUE,
  n_bins = 10,
  plot = TRUE
)
```

## Arguments

- bounds_object:

  An object of class `medrobust_bounds` returned by
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)

- by_parameter:

  Logical. If TRUE, breaks down falsification by each parameter
  dimension. Default is TRUE.

- n_bins:

  Integer. Number of bins for discretizing parameters when computing
  falsification rates. Default is 10.

- plot:

  Logical. If TRUE, generates visualization of falsification patterns.
  Default is TRUE.

## Value

An S7 object of class `falsification_summary`. Read its properties with
`@`:

- overall:

  Overall falsification rate

- n_evaluated, n_compatible, n_falsified:

  Numbers of parameter sets

- by_parameter:

  Parameter-specific falsification rates (if by_parameter=TRUE)

- joint_falsification:

  2D falsification patterns

- most_constrained, least_constrained:

  Up to two parameters each, with the highest and the lowest mean
  falsification rate over the bins; empty when all means are equal. They
  are always equal for the default search of
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  when `n_bins` divides the number of evaluated sets, because each bin
  then holds as many sets. Compare the rates across the bins in
  `by_parameter` instead

- plot:

  The figure (if plot=TRUE)

## Details

This function uses every parameter set
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
evaluated (its `evaluated_sets` property) to show which regions of the
sensitivity space are ruled out by the testable implications. The
falsification rate of a bin is the share of the sets evaluated in that
bin that the data falsified; a bin in which no set was evaluated has
rate `NA`. High falsification rates indicate that the data are
informative about that particular parameter.

The falsification analysis is useful for:

- Understanding which misclassification assumptions are most constrained

- Identifying whether bounds are wide due to weak data vs. wide
  sensitivity region

- Guiding choice of sensitivity parameters for future studies

- Assessing whether additional data would meaningfully narrow bounds

## See also

[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md),
[`check_compatibility`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md)

## Examples

``` r
# \donttest{
# Compute bounds first (see ?bound_ne)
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
    sn0_range = c(0.60, 0.99), sp0_range = c(0.60, 0.99),
    psi_sn_range = c(0.8, 1.5), psi_sp_range = c(0.8, 1.5)
  ),
  n_grid = 10, verbose = FALSE
)

falsif <- falsification_summary(bounds)  # also draws the figure

print(falsif)
#> 
#> ====================================================================== 
#> FALSIFICATION SUMMARY
#> ====================================================================== 
#> 
#> Overall Falsification:
#>   Total parameter sets evaluated: 100 
#>   Compatible sets: 53 (53.0%)
#>   Falsified sets: 47 (47.0%)
#> 
#>   -> Low falsification: Weak data constraints
#>      Most of the sensitivity region remains compatible.
#> 
#> ---------------------------------------------------------------------- 
#> Parameter-Specific Falsification:
#> ---------------------------------------------------------------------- 
#> 
#>  Parameter Mean_Falsification Min_Falsification Max_Falsification
#>        sn0              0.470             0.200             0.800
#>        sp0              0.470             0.000             1.000
#>     psi_sn              0.470             0.200             0.800
#>     psi_sp              0.470             0.200             0.700
#> 
#> Most and least constrained parameters: none, all mean rates are equal
#> 
#> ====================================================================== 
#> 
# }
```
