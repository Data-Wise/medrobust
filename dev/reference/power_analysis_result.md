# Power Analysis Result Class

S7 class for the result of
[`power_analysis`](https://data-wise.github.io/medrobust/dev/reference/power_analysis.md).

## Arguments

- power_curve:

  Data frame with one row per sample size; see
  [`power_analysis`](https://data-wise.github.io/medrobust/dev/reference/power_analysis.md)
  for the columns

- true_effect:

  True effect value used in simulations

- target_width:

  Target bound width, or `NULL`

- recommended_n_width:

  Smallest sample size whose median width meets the target

- simulation_params:

  List of simulation parameters used

## Value

An S7 object of class `power_analysis_result` holding the simulated
behavior of the bounds at each sample size.
