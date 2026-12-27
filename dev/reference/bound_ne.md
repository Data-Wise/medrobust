# Partial Identification Bounds for Natural Effects Under Differential Misclassification

Computes partial identification bounds for the Natural Direct Effect
(NDE) and Natural Indirect Effect (NIE) when either the exposure or
mediator is subject to differential misclassification. The method does
not require validation data.

## Usage

``` r
bound_ne(
  data,
  exposure,
  mediator,
  outcome,
  confounders = NULL,
  misclassified_variable = c("exposure", "mediator"),
  sensitivity_region = NULL,
  n_grid = 50,
  effect_scale = c("OR", "RR", "RD"),
  confidence_level = 0.95,
  ci_method = c("none", "analytic"),
  ci_n_boot = 200L,
  bootstrap = FALSE,
  bootstrap_reps = 1000,
  bootstrap_method = c("percentile", "bca"),
  parallel = FALSE,
  n_cores = NULL,
  cache = FALSE,
  cache_dir = NULL,
  verbose = TRUE,
  stratify_by = NULL,
  use_adaptive_grid = TRUE,
  grid_method = c("lhs", "auto", "regular", "adaptive", "sobol", "binary", "edges"),
  min_cell_size = 5
)
```

## Arguments

- data:

  A data frame containing the observed variables.

- exposure:

  Character string. Name of the exposure variable (A or A\*).

- mediator:

  Character string. Name of the mediator variable (M or M\*).

- outcome:

  Character string. Name of the outcome variable (Y).

- confounders:

  Character vector. Names of confounding variables. They must be
  discrete; see the section on confounders.

- misclassified_variable:

  Character string. Either "exposure" or "mediator" to indicate which
  variable is subject to misclassification.

- sensitivity_region:

  A named list defining the sensitivity region Theta_Psi. Should
  contain: `sn0_range`, `sp0_range`, `psi_sn_range`, `psi_sp_range`.
  Each element should be a numeric vector of length 2 giving the minimum
  and maximum values; see
  [`sensitivity_region`](https://data-wise.github.io/medrobust/dev/reference/sensitivity_region.md)
  for the rules. If NULL, the default is 0.70 to 0.95 for `sn0` and
  `sp0`, 0.5 to 2 for `psi_sn`, and exactly 1 for `psi_sp`: the default
  allows no differential specificity.

- n_grid:

  Integer from 10 to 200. Sets how many parameter sets are evaluated:
  `ceiling(n_grid^2)` in all for `grid_method = "lhs"` (the default) and
  `"sobol"`, and `n_grid` values per parameter, so `n_grid^4` sets, for
  `"regular"`. For `"edges"` it does not affect the bounds: it sets the
  size of the sample that shows how much of the region the data
  contradict. See `grid_method` for the others. Default is 50.

- effect_scale:

  Character string. Scale for reporting effects: "OR" (odds ratio), "RR"
  (risk ratio), or "RD" (risk difference). Default is "OR".

- confidence_level:

  Numeric. Confidence level for confidence intervals. Default is 0.95.

- ci_method:

  Character. `"none"` (default) or `"analytic"`. If `"analytic"`,
  attaches Imbens-Manski confidence intervals (see
  [`bound_ci()`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md))
  to the result's `@analytic_ci` slot, with the number of resamples used
  at each endpoint. A warning says when many resamples could not be
  used.

- ci_n_boot:

  Integer. Resamples for the analytic CI endpoint SEs. Default 200.

- bootstrap:

  Logical. Whether to compute bootstrap confidence intervals. Default is
  FALSE.

- bootstrap_reps:

  Integer. Number of bootstrap replicates if bootstrap=TRUE. Default is
  1000.

- bootstrap_method:

  Character string. Bootstrap CI method: "percentile" (default) or "bca"
  (bias-corrected and accelerated). The percentile method is faster and
  adequate for most applications. BCa provides second-order accurate
  intervals but requires jackknife estimation, which is computationally
  intensive for large datasets.

- parallel:

  Logical. Whether to use parallel processing. It applies to
  `grid_method = "regular"` and to the bootstrap with 100 or more
  replicates. Default is FALSE.

- n_cores:

  Integer. Number of cores for parallel processing. If NULL, uses
  detectCores() - 1. Default is NULL.

- cache, cache_dir:

  Not implemented. They have no effect; setting either gives a warning.

- verbose:

  Logical. Whether to print progress messages. Default is TRUE.

- stratify_by:

  Not implemented. It has no effect; setting it gives a warning. To
  stratify by a variable, add it to `confounders`.

- use_adaptive_grid:

  Logical. Whether `grid_method = "adaptive"` may run. With `FALSE`,
  `"adaptive"` falls back to the regular grid, and on the exposure path
  `"auto"` uses its corner probe instead of adaptive refinement.
  Adaptive refinement does not reduce the number of evaluations (see
  `grid_method`). Default is TRUE.

- grid_method:

  Character string specifying which points of the sensitivity region are
  evaluated. The lowest and highest effects usually lie on an edge of
  the region, or where the data begin to contradict it. Only `"edges"`
  searches there, and we recommend it. The other methods report the
  minimum and maximum over the compatible points they evaluate, which
  can be much too narrow. Every one of them except `"binary"` tends to
  report wider bounds as `n_grid` grows, but that `"lhs"` gives the same
  bounds at a larger `n_grid` does not show that they are wide enough.

  - `"edges"`: works out which parameter sets the data allow, evaluates
    8,625 fixed points of that part of the region, many of them on or
    near its edges, and improves the best ones with an optimizer.
    Deterministic. See the section on this search.

  - `"lhs"` (default): Latin hypercube sample of `ceiling(n_grid^2)`
    points (McKay et al., 1979; 2,500 at the default `n_grid = 50`),
    from a fixed internal design, so the bounds are reproducible. It
    evaluates no corners, and with few points (small `n_grid`) its
    bounds can be much narrower than a denser search's.

  - `"regular"`: every combination of `n_grid` equally spaced values per
    parameter (`n_grid^4` points, including all corners). The only
    method that uses `parallel = TRUE`.

  - `"sobol"`: a Halton low-discrepancy sequence (van der Corput in
    bases 2, 3, 5 and 7) of `ceiling(n_grid^2)` points; despite the
    name, not a Sobol' sequence. Deterministic; evaluates no corners.

  - `"adaptive"`: a coarse grid, then a full `n_grid^4` grid over the
    bounding box of the compatible coarse points. Never evaluates fewer
    points than `"regular"`; stops with an error if no coarse point is
    compatible. Requires `use_adaptive_grid = TRUE`.

  - `"binary"`: despite the name, no binary search. Evaluates the 16
    corners; if none or all are compatible, adds a 50-point Latin
    hypercube, otherwise 10,000 random points with Beta(0.5, 0.5)
    coordinates (concentrated near the edges). Ignores `n_grid`; call
    [`set.seed()`](https://rdrr.io/r/base/Random.html) first for
    reproducible bounds.

  - `"auto"`: on the exposure path with `use_adaptive_grid = TRUE`, runs
    `"adaptive"`. Otherwise evaluates the 16 corners and uses the
    regular grid (all compatible), `"binary"` (more than 75%), `"sobol"`
    (fewer than 25%, but not none) or `"lhs"` (none, or 25% to 75%).

  See the grid-search article at
  <https://data-wise.github.io/medrobust/articles/grid-search-algorithms.html>
  for a benchmark.

- min_cell_size:

  Whole number, at least 1. A cell with fewer rows is not tested; see
  the section on confounders. Default is 5.

## Value

An S7 object of class `medrobust_bounds`. Read its properties with `@`,
for example `bounds@NIE_lower`:

- NIE_lower:

  Lower bound for Natural Indirect Effect

- NIE_upper:

  Upper bound for Natural Indirect Effect

- NDE_lower:

  Lower bound for Natural Direct Effect

- NDE_upper:

  Upper bound for Natural Direct Effect

- compatible_sets:

  Data frame of compatible parameter sets

- falsified_proportion:

  Proportion of sensitivity region falsified; `NA` when nothing was
  tested

- effect_scale:

  Scale used for reporting

- misclassified_variable:

  `"exposure"` or `"mediator"`

- sensitivity_region:

  The sensitivity region used

- naive_estimates:

  List with the effects `nie` and `nde` of an analysis that ignores
  misclassification

- analytic_ci:

  Result of
  [`bound_ci`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md)
  if `ci_method = "analytic"`; otherwise an empty list

- n_evaluated:

  Number of parameter sets evaluated

- evaluated_sets:

  Every evaluated parameter set with a logical `compatible` column; see
  [`extract_falsified_region`](https://data-wise.github.io/medrobust/dev/reference/extract_falsified_region.md)

- n_compatible:

  Number of compatible parameter sets

- reason:

  `NULL`, or why there are no bounds: `"insufficient_stratum_support"`
  (some cells have too few rows, so nothing was tested),
  `"infeasible_no_compatible_sets"` (every parameter set evaluated was
  falsified; with `"edges"`, no set in the region fits the observed
  proportions) or `"no_defined_effect"` (only with `"edges"`: the
  effects are not defined at any set that fits)

- call:

  Original function call

- data_summary:

  Summary statistics of the data, and the `computation_time` in seconds

- bootstrap_results:

  Bootstrap results if bootstrap=TRUE

- min_cell_size:

  The limit used for the size of a cell

- extremes:

  For `grid_method = "edges"`, a data frame with one row per bound: the
  parameter set that attains it, both effects there, its position
  between the lowest (0) and highest (1) value allowed, and whether the
  bound is `infinite`. Otherwise `NULL`

- data_limits:

  For `grid_method = "edges"`, a data frame with the lowest sensitivity
  and specificity that the data allow at each outcome, and the cell that
  sets each limit. Otherwise `NULL`

## Details

The method derives bounds on causal mediation effects by specifying a
plausible range for misclassification parameters and using testable
implications to rule out empirically inconsistent values. Tofighi (2026)
describes it for a misclassified mediator; the article at
<https://data-wise.github.io/medrobust/articles/identification-math.html>
also derives the case of a misclassified exposure.

The sensitivity region Theta_Psi is defined by four parameters:

- `sn0`: Baseline sensitivity (probability of correct classification
  when Y=0)

- `sp0`: Baseline specificity (when Y=0)

- `psi_sn`: Odds of correct classification of a true 1 when Y=1, divided
  by the odds when Y=0

- `psi_sp`: The same ratio for a true 0

The sensitivity when Y=1 is therefore
`plogis(qlogis(sn0) + log(psi_sn))`, and the specificity
`plogis(qlogis(sp0) + log(psi_sp))`. Values above 1 mean better
classification when Y=1.

Non-differential misclassification corresponds to psi_sn = psi_sp = 1.

## Data requirements

The exposure, mediator and outcome must be binary with the values 0 and
1, stored as numbers, logical values, text or a factor with these
labels. Rows with a missing value in any model variable are removed.
There is a warning for the exposure, mediator and outcome, but none for
the confounders; `bounds@data_summary$n` gives the number of rows used.
If missing values of a factor confounder are a level of their own (see
[`addNA`](https://rdrr.io/r/base/factor.html)), those rows are kept as a
group.

## Effects and assumptions

With Y(a, M(a')) the outcome under exposure a and the mediator value
under exposure a', the effects compare these means, averaged over the
confounders:

- Natural indirect effect (NIE): E\[Y(1, M(1))\] with E\[Y(1, M(0))\]

- Natural direct effect (NDE): E\[Y(1, M(0))\] with E\[Y(0, M(0))\]

On the OR scale each effect is the ratio of the two odds, on the RR
scale the ratio and on the RD scale the difference of the two means.

The bounds describe these effects only if, within levels of the
confounders:

- no unmeasured variable confounds exposure and outcome, mediator and
  outcome, or exposure and mediator, and no confounder of mediator and
  outcome is affected by the exposure (cross-world independence);

- consistency and positivity hold;

- only one of exposure and mediator is misclassified, its error depends
  on its true value and the outcome alone, and its sensitivity and
  specificity lie in `sensitivity_region`.

## The search of the edges

Among the cells with outcome `y`, let `q` be the share recorded as 1.
The data allow a parameter set exactly when the specificity at `y` is at
least 1 minus the smallest share, and the sensitivity at least the
largest. `grid_method = "edges"` uses these limits, which are in
`bounds@data_limits`.

- The search is numerical. It is not a proof that no lower or higher
  effect exists.

- A bound of 0 or `Inf` on the OR or RR scale is the true limit: a mean
  outcome reaches 0 or 1 there. Either the region is too wide for the
  data to bound the effect on that side, which happens above all without
  confounders, or an exposure group has no events.

- The limits are the smallest and largest of several shares that vary by
  chance. With many groups or few rows the bounds are therefore too
  narrow on average, and the region can be reported as falsified
  although it contains the truth.

- `compatible_sets`, `evaluated_sets`, `n_compatible`, `n_evaluated` and
  `falsified_proportion` describe a separate Latin hypercube sample of
  `ceiling(n_grid^2)` points of the region, not the search. There can be
  bounds although no point of the sample is compatible.

- Points where sensitivity and specificity add up to 1.01 or less are
  left out, as by the other methods, with a warning.

## Confounders

The method is defined for discrete confounders. Rows are grouped by the
exact combination of confounder values, and every cell must have at
least `min_cell_size` rows. A cell is a combination of mediator, outcome
and confounder group when the exposure is misclassified, and of exposure
and confounder group when the mediator is.

A continuous confounder puts nearly every row in its own group. Group it
first, for example into fifths:

    data$age5 <- cut(data$age, quantile(data$age, 0:5 / 5), include.lowest = TRUE)

Fewer, wider groups leave more confounding uncontrolled; more, narrower
groups leave fewer rows in each cell.

If any cell is too small, `bound_ne()` evaluates no parameter set. It
warns and returns `NA` bounds with
`reason = "insufficient_stratum_support"`. That is not evidence against
the sensitivity region.

Passing this check does not rule out chance. The implications are
compared with the observed proportions without allowance for sampling
error, so in small cells the true parameter values can be falsified by
chance.

## References

Tofighi, D. (2026). A Semiparametric Bounding Framework for Causal
Mediation Effects Under Differential Misclassification of the Mediator.
Manuscript in preparation.

McKay, M. D., Beckman, R. J., & Conover, W. J. (1979). A comparison of
three methods for selecting values of input variables in the analysis of
output from a computer code. *Technometrics*, 21(2), 239-245.
[doi:10.1080/00401706.1979.10489755](https://doi.org/10.1080/00401706.1979.10489755)

## See also

[`bound_ci`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md),
[`check_compatibility`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md),
[`sensitivity_plot`](https://data-wise.github.io/medrobust/dev/reference/sensitivity_plot.md),
[`falsification_summary`](https://data-wise.github.io/medrobust/dev/reference/falsification_summary.md)

## Examples

``` r
# \donttest{
# Simulate data with a known mediator-misclassification mechanism
sim <- simulate_dm_data(
  n = 8000,
  true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
  misclass_type = "mediator", confounders = 1, seed = 1
)

# Sensitivity region containing the (here non-differential) truth
sens_region <- list(
  sn0_range = c(0.80, 0.99),
  sp0_range = c(0.80, 0.99),
  psi_sn_range = c(0.8, 1.5),
  psi_sp_range = c(0.8, 1.5)
)

# Compute partial-identification bounds for mediator misclassification.
# The raw bound [L, U] is consistent but is NOT a confidence set; at finite n
# it can under-cover the truth, so we add Imbens-Manski confidence intervals
# in the same fit via ci_method = "analytic".
set.seed(1)
bounds <- bound_ne(
  data = sim@observed,
  exposure = "A",
  mediator = "M_star",
  outcome = "Y",
  confounders = "C1",
  misclassified_variable = "mediator",
  sensitivity_region = sens_region,
  n_grid = 10,
  ci_method = "analytic", ci_n_boot = 50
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
#> Computing analytic (Imbens-Manski) confidence intervals...
#> 
#>  ============================================================ 
#> COMPUTATION COMPLETE
#> ============================================================ 
#> Time elapsed: 3.28 seconds
#> Compatible parameter sets: 100 / 100 (100.0%)
#> 
#> NIE Bounds (OR scale): [1.148, 1.457]
#> NDE Bounds (OR scale): [1.271, 1.613]
#> ============================================================ 
#> 

# View results
print(bounds)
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
#>   Lower Bound: 1.1483
#>   Upper Bound: 1.4575
#>   Width:       0.3092
#> 
#> ---------------------------------------------------------------------- 
#> NATURAL DIRECT EFFECT (NDE)
#> ---------------------------------------------------------------------- 
#>   Lower Bound: 1.2709
#>   Upper Bound: 1.6130
#>   Width:       0.3421
#> 
#> ---------------------------------------------------------------------- 
#> SENSITIVITY ANALYSIS
#> ---------------------------------------------------------------------- 
#>   Parameter sets evaluated: 100
#>   Compatible sets:          100 (100.0%)
#>   Falsified sets:           0 (0.0%)
#> 
#> ====================================================================== 
#> Use summary() for detailed diagnostics
#> ====================================================================== 
#> 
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
#>   Lower Bound: 1.1483
#>   Upper Bound: 1.4575
#>   Width:       0.3092
#> 
#> ---------------------------------------------------------------------- 
#> NATURAL DIRECT EFFECT (NDE)
#> ---------------------------------------------------------------------- 
#>   Lower Bound: 1.2709
#>   Upper Bound: 1.6130
#>   Width:       0.3421
#> 
#> ---------------------------------------------------------------------- 
#> SENSITIVITY ANALYSIS
#> ---------------------------------------------------------------------- 
#>   Parameter sets evaluated: 100
#>   Compatible sets:          100 (100.0%)
#>   Falsified sets:           0 (0.0%)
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
#>   Sn0:     [0.800, 0.990]
#>   Sp0:     [0.800, 0.990]
#>   psi_Sn:    [0.800, 1.500]
#>   psi_Sp:    [0.800, 1.500]
#> 
#> Naive Estimates (no measurement error correction):
#>   NIE: 1.1271
#>   NDE: 1.6420
#> 
#> Data Summary:
#>   Sample size: 8000
#> 
#> Compatible Parameter Sets (first 5):
#>         sn0       sp0    psi_sn    psi_sp      NIE      NDE
#> 1 0.9542000 0.9348607 1.3537490 0.9619354 1.160986 1.595467
#> 2 0.8454987 0.8497896 1.4162717 1.0896619 1.265177 1.464075
#> 3 0.8325232 0.9779831 0.9926369 1.0026117 1.201886 1.541173
#> 4 0.9305171 0.8085158 0.8983405 1.0358055 1.313987 1.409690
#> 5 0.9026740 0.9621810 0.9561360 0.9497378 1.177392 1.573235
#> 
bounds@analytic_ci$NDE   # raw [L, U] plus Imbens-Manski confidence interval
#>        lower        upper     se_lower     se_upper     ci_lower     ci_upper 
#>   1.27088581   1.61302492   0.08751905   0.10507136   1.12692987   1.78585183 
#> n_used_lower n_used_upper 
#>  50.00000000  50.00000000 

# Visualize
sensitivity_plot(bounds, param = "psi_sn")

# }
```
