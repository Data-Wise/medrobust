# Medrobust Bounds Class

S7 class for storing partial identification bounds for natural direct
and indirect effects under differential misclassification.

## Arguments

- NIE_lower:

  Lower bound for Natural Indirect Effect

- NIE_upper:

  Upper bound for Natural Indirect Effect

- NDE_lower:

  Lower bound for Natural Direct Effect

- NDE_upper:

  Upper bound for Natural Direct Effect

- compatible_sets:

  Data frame of parameter sets compatible with data

- n_compatible:

  Number of compatible parameter sets

- n_evaluated:

  Total number of parameter sets evaluated

- falsified_proportion:

  Proportion of parameter space falsified; `NA` when no parameter set
  was tested

- effect_scale:

  Character: "OR", "RR", or "RD"

- misclassified_variable:

  Character: "exposure" or "mediator"

- sensitivity_region:

  Sensitivity region specification

- naive_estimates:

  List with the naive estimates `nie` and `nde`: the natural effects, on
  `effect_scale`, of an analysis that ignores misclassification

- analytic_ci:

  Result of
  [`bound_ci`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md)
  (if computed)

- reason:

  `NULL`, or why there are no bounds; see
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)

- bootstrap_results:

  Bootstrap inference results (if computed)

- data_summary:

  Summary statistics from the data

- evaluated_sets:

  Data frame of every parameter set the grid search evaluated (`sn0`,
  `sp0`, `psi_sn`, `psi_sp`) with a logical `compatible` column; `NULL`
  when no search ran

- call:

  The function call that created this object

- min_cell_size:

  Smallest number of rows for a cell to be tested

- extremes:

  For `grid_method = "edges"`, a data frame with the parameter set
  behind each bound; otherwise `NULL`. See
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)

- data_limits:

  For `grid_method = "edges"`, a data frame with the lower limits that
  the data set for sensitivity and specificity; otherwise `NULL`

## Value

An S7 object of class `medrobust_bounds` containing the partial
identification bounds for the natural direct and indirect effects, the
parameter sets compatible with the data, and the associated inference
and diagnostic summaries.
