# Reference Card

## The whole analysis

``` r

library(medrobust)
study <- simulate_dm_data(
  n = 5000,
  true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.85, sp0 = 0.90, psi_sn = 1.5, psi_sp = 1),
  misclass_type = "exposure", confounders = 1, seed = 2026
)@observed

region <- sensitivity_region(
  sn0_range = c(0.75, 0.95), sp0_range = c(0.85, 0.95),
  psi_sn_range = c(1, 2), psi_sp_range = c(1, 1)
)

set.seed(1)
fit <- bound_ne(
  data = study,
  exposure = "A_star", mediator = "M", outcome = "Y", confounders = "C1",
  misclassified_variable = "exposure",
  sensitivity_region = region,
  ci_method = "analytic", verbose = FALSE
)
fit
```


    ======================================================================
    PARTIAL IDENTIFICATION BOUNDS
    ======================================================================

    Effect Scale: OR
    Misclassified Variable: exposure

    ----------------------------------------------------------------------
    NATURAL INDIRECT EFFECT (NIE)
    ----------------------------------------------------------------------
      Lower Bound: 1.2052
      Upper Bound: 1.3055
      Width:       0.1003

    ----------------------------------------------------------------------
    NATURAL DIRECT EFFECT (NDE)
    ----------------------------------------------------------------------
      Lower Bound: 1.1588
      Upper Bound: 1.7299
      Width:       0.5711

    ----------------------------------------------------------------------
    SENSITIVITY ANALYSIS
    ----------------------------------------------------------------------
      Parameter sets evaluated: 2500
      Compatible sets:          2500 (100.0%)
      Falsified sets:           0 (0.0%)

    ======================================================================
    Use summary() for detailed diagnostics
    ====================================================================== 

Printing does not show the intervals. They are here:

``` r

t(sapply(fit@analytic_ci[c("NDE", "NIE")], function(x) unlist(x[c("ci_lower", "ci_upper")])))
```

         ci_lower ci_upper
    NDE 0.9810102 2.106345
    NIE 1.1544392 1.393550

This is one search. Before you report, run a second one: see [Before you
report](#before-you-report).

## Data

| Need | Rule |
|----|----|
| Exposure, mediator, outcome | 0/1, as numbers, logical values, text or a factor |
| Confounders | Discrete groups; group continuous ones with [`cut()`](https://rdrr.io/r/base/cut.html) |
| Rows per cell | At least 5 (`min_cell_size`) |
| Cell, misclassified exposure | Mediator × outcome × confounder group |
| Cell, misclassified mediator | Exposure × confounder group |
| Missing values | Rows are dropped; check `fit@data_summary$n` |

## Sensitivity region

| Argument | Meaning | Without a region |
|----|----|----|
| `sn0_range` | Sensitivity without the outcome ($`Y=0`$) | 0.70 to 0.95 |
| `sp0_range` | Specificity without the outcome | 0.70 to 0.95 |
| `psi_sn_range` | Odds ratio of sensitivity, $`Y=1`$ against $`Y=0`$ | 0.5 to 2 |
| `psi_sp_range` | Odds ratio of specificity, $`Y=1`$ against $`Y=0`$ | 1 (no difference) |

Turn two accuracies into `psi`, and back:

``` r

psi <- function(with, without) exp(qlogis(with) - qlogis(without))
psi(with = 0.90, without = 0.80)
```

    [1] 2.25

``` r

plogis(qlogis(0.80) + log(2.25))
```

    [1] 0.9

[Choose a
region](https://data-wise.github.io/medrobust/dev/articles/sensitivity-region.md)
explains where the ranges come from.

## Main arguments of `bound_ne()`

| Argument | Default | Note |
|----|----|----|
| `misclassified_variable` | `"exposure"` | Always set it |
| `effect_scale` | `"OR"` | Or `"RR"`, `"RD"` |
| `grid_method` | `"lhs"` | `"regular"` covers the edges |
| `n_grid` | 50 | 10 to 200. `"lhs"`: `n_grid`² parameter sets; `"regular"`: `n_grid`⁴ |
| `ci_method` | `"none"` | `"analytic"` adds Imbens–Manski intervals |
| `ci_n_boot` | 200 | Resamples for the intervals |

## Read the result

| Property | Content |
|----|----|
| `fit@NDE_lower`, `fit@NDE_upper` | Bounds on the direct effect |
| `fit@NIE_lower`, `fit@NIE_upper` | Bounds on the indirect effect |
| `fit@analytic_ci$NDE`, `$NIE` | Intervals, with the resamples used |
| `fit@naive_estimates` | Effects that ignore the error |
| `fit@falsified_proportion` | Share of parameter sets the data contradict |
| `fit@compatible_sets` | The parameter sets that remain, with their effects |
| `fit@reason` | Why there are no bounds, or `NULL` |

No effect is 1 on the OR and RR scales and 0 on the RD scale.

| You see | It means |
|----|----|
| Bounds and interval exclude no effect | Error within the region does not explain the effect away, if the other assumptions hold |
| Bounds exclude it, interval includes it | Sampling error could account for the rest |
| Bounds include it | Error within the region could account for the effect |
| `NA`, `insufficient_stratum_support` | Nothing was tested: some cells are too small |
| `NA`, `infeasible_no_compatible_sets` | The data contradict every parameter set tried |

## Other tasks

| Task | Function |
|----|----|
| Test one set of error rates | [`check_compatibility()`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md) |
| Test several sets | [`test_multiple_hypotheses()`](https://data-wise.github.io/medrobust/dev/reference/test_multiple_hypotheses.md) |
| See what the data contradict | [`falsification_summary()`](https://data-wise.github.io/medrobust/dev/reference/falsification_summary.md), [`extract_falsified_region()`](https://data-wise.github.io/medrobust/dev/reference/extract_falsified_region.md) |
| Add intervals to an existing fit | [`bound_ci()`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md) |
| Plot | `plot(fit)`, `sensitivity_plot(fit, param = "psi_sn")` |
| Compare fits | [`compare_bounds()`](https://data-wise.github.io/medrobust/dev/reference/compare_bounds.md) |
| Bounds as a one-row table | `as.data.frame(fit)` |
| Effects for every compatible parameter set | `extract_bounds(fit)` |
| Simulate data | [`simulate_dm_data()`](https://data-wise.github.io/medrobust/dev/reference/simulate_dm_data.md) |
| Expected width by sample size | [`power_analysis()`](https://data-wise.github.io/medrobust/dev/reference/power_analysis.md) |

## Before you report

The region was chosen before looking at the bounds, with a source for
each range.

Two searches were run, `"lhs"` at `n_grid = 50` and `"regular"` at
`n_grid = 10` or more, and the wider limits are reported
([why](https://data-wise.github.io/medrobust/dev/articles/grid-search-algorithms.md)).

Intervals are given, from the lowest to the highest end of the two
searches, and few resamples were lost.

The share of contradicted parameter sets is given, as contradicted by
the data, not ruled out.

The remaining
[assumptions](https://data-wise.github.io/medrobust/dev/articles/identification-math.html#assumptions)
are stated.

More: [Getting
started](https://data-wise.github.io/medrobust/dev/articles/introduction.md),
[Troubleshooting](https://data-wise.github.io/medrobust/dev/articles/troubleshooting.md),
[function
reference](https://data-wise.github.io/medrobust/dev/reference/index.md).
