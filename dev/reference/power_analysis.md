# Simulate the Bounds for Different Sample Sizes

Simulates data sets of several sizes, computes the bounds in each, and
reports how wide they are and how often they exclude no effect. Use it
to see what bound width to expect when planning a study.

**This is not a power calculation.** The share `excludes_null` counts
samples whose estimated bounds do not contain 1. The bounds make no
allowance for sampling error, so there is no significance level: the
share can be high even when the true effect is 1. Do not choose a sample
size from it.

## Usage

``` r
power_analysis(
  true_params,
  dm_params,
  sensitivity_region,
  misclass_type = c("exposure", "mediator"),
  sample_sizes = seq(500, 2500, by = 500),
  target_width = NULL,
  target_power = NULL,
  alpha = NULL,
  effect = c("NIE", "NDE"),
  n_sim = 100,
  n_grid = 30,
  confounders = 1,
  parallel = TRUE,
  n_cores = NULL,
  verbose = TRUE,
  seed = 12345
)
```

## Arguments

- true_params:

  Named list of true causal parameters (see
  [`simulate_dm_data`](https://data-wise.github.io/medrobust/dev/reference/simulate_dm_data.md))

- dm_params:

  Named list of misclassification parameters

- sensitivity_region:

  Named list defining Theta_Psi for bound_ne

- misclass_type:

  Character string. "exposure" or "mediator"

- sample_sizes:

  Integer vector. Sample sizes to evaluate. Default is
  `seq(500, 2500, by = 500)`. In small samples many simulated data sets
  have a cell with fewer than 5 rows and give no bounds; see the section
  on confounders in
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).

- target_width:

  Numeric. Target bound width. If specified, finds the smallest of
  `sample_sizes` at which the median width is at most this. Default is
  NULL.

- target_power, alpha:

  Deprecated. They have no effect; setting either gives a warning.

- effect:

  Character string. Which effect to report: "NIE" or "NDE", on the odds
  ratio scale. Default is "NIE".

- n_sim:

  Integer. Number of simulation replicates per sample size. Default is
  100.

- n_grid:

  Integer. Passed to
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md),
  which uses its default search, so it does not affect the bounds.
  Default is 30.

- confounders:

  Integer. Number of confounders. Default is 1.

- parallel:

  Logical. Use parallel processing? Default is TRUE.

- n_cores:

  Integer. Number of cores. Default is NULL (auto-detect).

- verbose:

  Logical. Print progress? Default is TRUE.

- seed:

  Integer. Random seed. Default is 12345.

## Value

An S7 object of class `power_analysis_result` containing:

- power_curve:

  Data frame with one row per sample size: `n`; `n_usable`, the number
  of the `n_sim` samples that gave bounds (the others had a cell with
  too few rows, or falsified every parameter set); and, over the usable
  samples, `excludes_null`, the share whose bounds do not contain 1;
  `coverage`, the share whose bounds contain the true effect;
  `mean_width`, `median_width` and `sd_width`; and `mean_lower` and
  `mean_upper`. If a sample has an infinite bound, the means that use it
  are infinite and `sd_width` is `NA`; use the median width

- true_effect:

  True effect value

- target_width:

  Target bound width (if specified)

- recommended_n_width:

  Smallest sample size whose median width meets the target

- simulation_params:

  Parameters used for simulation

## See also

[`simulate_dm_data`](https://data-wise.github.io/medrobust/dev/reference/simulate_dm_data.md),
[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)

## Examples

``` r
# \donttest{
# Exposure misclassification with moderate effects. Very few samples,
# to run quickly; use n_sim = 100 or more.
result <- power_analysis(
  true_params = list(beta_AM = 0.405, theta_AY = 0.405, theta_MY = 0.405),
  dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
  sensitivity_region = list(
    sn0_range = c(0.80, 0.90),
    sp0_range = c(0.80, 0.90),
    psi_sn_range = c(1.0, 2.0),
    psi_sp_range = c(1.0, 1.0)
  ),
  misclass_type = "exposure",
  sample_sizes = c(500, 1000),
  target_width = 0.3,
  n_sim = 5, n_grid = 10, parallel = FALSE, verbose = FALSE
)

print(result)
#> 
#> ====================================================================== 
#> SIMULATED BOUNDS BY SAMPLE SIZE
#> ====================================================================== 
#> 
#> Effect: NIE 
#> True effect value: 1.032 
#> Misclassified variable: Exposure 
#> 
#> ---------------------------------------------------------------------- 
#> RESULTS
#> ---------------------------------------------------------------------- 
#> 
#>     n n_usable excludes_null coverage mean_width median_width    sd_width
#>   500        5           0.6      0.2 0.01692191   0.01374774 0.010334515
#>  1000        5           1.0      0.2 0.01583639   0.01293948 0.007891631
#>  mean_lower mean_upper
#>    1.019403   1.036325
#>    1.047333   1.063170
#> 
#> n_usable:      samples that gave bounds; the other columns use only these
#> excludes_null: share of samples whose bounds do not contain 1. It is
#>                not statistical power: it can be high when the true effect is 1.
#> coverage:      share of samples whose bounds contain the true effect
#> 
#> Smallest tested sample size with median width <= 0.3: n = 500 (5 usable samples)
#> 
#> ====================================================================== 
#> Use plot() to see the curves
#> ====================================================================== 
#> 
plot(result)

# }
```
