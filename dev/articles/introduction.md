# Getting Started with medrobust

`medrobust` answers one question: how far could misclassification of the
exposure or the mediator move the natural direct effect (NDE) and the
natural indirect effect (NIE)? It allows the error to be *differential*,
that is, to depend on the outcome, as with recall bias. You need no
validation data. You state a plausible range for sensitivity and
specificity, and you get the range of effects that agrees with both that
range and your data.

This page takes one example from data to report.

## Install

``` r

install.packages(
  "medrobust",
  repos = c("https://data-wise.r-universe.dev", "https://cloud.r-project.org")
)
```

``` r

library(medrobust)
```

## 1. Prepare the data

The exposure, mediator and outcome must be 0/1. Confounders must be
discrete, because the method works within groups of rows with the same
confounder values.

We simulate a study so that the true effects are known. The exposure is
self-reported (`A_star`). People with the outcome report a true exposure
more often than people without it.

``` r

sim <- simulate_dm_data(
  n = 5000,
  true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.85, sp0 = 0.90, psi_sn = 1.5, psi_sp = 1),
  misclass_type = "exposure",
  confounders = 1, confounder_params = list(type = "continuous"),
  seed = 2026
)
study <- sim@observed
study$age <- round(50 + 10 * study$C1)
head(study[c("A_star", "M", "Y", "age")])
```

      A_star M Y age
    1      1 0 0  55
    2      0 0 0  39
    3      1 0 1  51
    4      0 0 0  49
    5      1 1 0  43
    6      1 0 0  25

Age has many values, and some of them have very few people. One small
cell stops the whole analysis, so group age first, here into fifths, and
check the cell sizes. For a misclassified exposure each combination of
mediator, outcome and confounder group needs at least 5 rows.

``` r

study$age5 <- cut(study$age, quantile(study$age, 0:5 / 5), include.lowest = TRUE)
ftable(xtabs(~ age5 + M + Y, study))
```

              Y   0   1
    age5    M
    [13,42] 0   849  83
            1   158  43
    (42,47] 0   631  76
            1   138  50
    (47,52] 0   623 105
            1   186  90
    (52,58] 0   583 135
            1   183 104
    (58,87] 0   485 111
            1   230 137

For a misclassified mediator the cells are combinations of exposure and
confounder group.

## 2. Choose a sensitivity region

Four parameters describe the error:

| Parameter | Meaning |
|----|----|
| `sn0`, `sp0` | sensitivity and specificity among people **without** the outcome |
| `psi_sn` | odds of a correct “yes” with the outcome, divided by the odds without it |
| `psi_sp` | the same ratio for a correct “no” |

A `psi` of 1 means no dependence on the outcome. Here we take
sensitivity between 0.75 and 0.95, specificity between 0.85 and 0.95,
and let people with the outcome be better at reporting a true exposure
(`psi_sn` from 1 to 2).

``` r

region <- sensitivity_region(
  sn0_range = c(0.75, 0.95),
  sp0_range = c(0.85, 0.95),
  psi_sn_range = c(1, 2),
  psi_sp_range = c(1, 1)
)
```

In a real study these ranges come from validation studies or subject
knowledge, and they drive the result. See [Choose a sensitivity region
and report the
result](https://data-wise.github.io/medrobust/dev/articles/sensitivity-region.md).

## 3. Compute the bounds

``` r

set.seed(1)  # for the resampling behind the confidence intervals
bounds <- bound_ne(
  data = study,
  exposure = "A_star", mediator = "M", outcome = "Y", confounders = "age5",
  misclassified_variable = "exposure",
  sensitivity_region = region,
  ci_method = "analytic",
  verbose = FALSE
)
bounds
```


    ======================================================================
    PARTIAL IDENTIFICATION BOUNDS
    ======================================================================

    Effect Scale: OR
    Misclassified Variable: exposure

    ----------------------------------------------------------------------
    NATURAL INDIRECT EFFECT (NIE)
    ----------------------------------------------------------------------
      Lower Bound: 1.1940
      Upper Bound: 1.2780
      Width:       0.0839

    ----------------------------------------------------------------------
    NATURAL DIRECT EFFECT (NDE)
    ----------------------------------------------------------------------
      Lower Bound: 1.2464
      Upper Bound: 1.9004
      Width:       0.6540

    ----------------------------------------------------------------------
    SENSITIVITY ANALYSIS
    ----------------------------------------------------------------------
      Parameter sets evaluated: 2500
      Compatible sets:          2500 (100.0%)
      Falsified sets:           0 (0.0%)

    ======================================================================
    Use summary() for detailed diagnostics
    ====================================================================== 

[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
tried 2500 combinations of the four parameters. It dropped those that
the data contradict (here 0) and computed both effects for the rest. The
bounds are the lowest and highest effects found, by default as odds
ratios.

## 4. Check the search

The search samples the region, so it can only report bounds that are too
narrow, never too wide. The default search does not visit the edges,
where the extremes often are. Run a second search that does, and use the
wider limits:

``` r

edges <- bound_ne(
  data = study,
  exposure = "A_star", mediator = "M", outcome = "Y", confounders = "age5",
  misclassified_variable = "exposure",
  sensitivity_region = region,
  grid_method = "regular", n_grid = 10,
  ci_method = "analytic",
  verbose = FALSE
)
```

    Warning: Many resamples could not be used for the confidence intervals, because
    they falsify the parameter set of the bound or have too few rows in a cell.
    Used of 200: NIE lower 200, NIE upper 184, NDE lower 200, NDE upper 174. The
    intervals may be too narrow and can change with the seed; see ?bound_ci.

``` r

limits <- function(fit) {
  c(NDE_lower = fit@NDE_lower, NDE_upper = fit@NDE_upper,
    NIE_lower = fit@NIE_lower, NIE_upper = fit@NIE_upper)
}
both <- rbind(default = limits(bounds), regular = limits(edges))
wider <- c(apply(both[, c(1, 3)], 2, min), apply(both[, c(2, 4)], 2, max))[colnames(both)]
round(rbind(both, wider = wider), 3)
```

            NDE_lower NDE_upper NIE_lower NIE_upper
    default     1.246     1.900     1.194     1.278
    regular     1.232     1.983     1.193     1.284
    wider       1.232     1.983     1.193     1.284

The warning is about the confidence intervals; section 5 comes back to
it.

If the two searches differ enough to change your conclusion, increase
`n_grid` in both. The [grid search
article](https://data-wise.github.io/medrobust/dev/articles/grid-search-algorithms.md)
explains the methods.

## 5. Read the result

``` r

plot(bounds)
```

![Bounds plot on the odds ratio scale. The direct effect bar runs from
1.25 to 1.90 with the naive estimate, 1.46, inside it. The indirect
effect bar runs from 1.19 to 1.28 and the naive estimate, 1.17, lies
just below it. Both bars are above
1.](introduction_files/figure-html/fig-bounds-1.png)

Figure 1: Bounds on the natural effects, as odds ratios

The bars are the bounds. The orange diamonds are the naive estimates,
which ignore misclassification. The dashed line marks no effect.

**The bounds allow for misclassification, not for chance.** They are
computed from the observed proportions as if the sample were the
population. Because the data are simulated, we can see what that means:

``` r

truth <- sim@true_effects
ends <- c("ci_lower", "ci_upper")
interval <- rbind(
  NDE = range(bounds@analytic_ci$NDE[ends], edges@analytic_ci$NDE[ends]),
  NIE = range(bounds@analytic_ci$NIE[ends], edges@analytic_ci$NIE[ends])
)
colnames(interval) <- ends
data.frame(
  true = c(truth$NDE, truth$NIE),
  bound_lower = wider[c("NDE_lower", "NIE_lower")],
  bound_upper = wider[c("NDE_upper", "NIE_upper")],
  ci_lower = interval[, "ci_lower"],
  ci_upper = interval[, "ci_upper"],
  row.names = c("NDE", "NIE")
) |> round(3)
```

         true bound_lower bound_upper ci_lower ci_upper
    NDE 1.475       1.232       1.983     1.02    2.422
    NIE 1.189       1.193       1.284     1.14    1.382

The true NIE, 1.189, lies just outside its bounds. Nothing is wrong: the
bounds move from sample to sample. The 95% Imbens–Manski interval
(`ci_lower`, `ci_upper`; the outer ends of the two searches) adds this
sampling error, and it covers the true value. So use the interval, not
the bounds alone, before you say that an effect exists. It rests on 200
resamples of the data.
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
warns when more than 10% could not be used: the more are lost, the less
reliable the interval. Here the loss is modest (174 of 200 were used at
the upper limit of the NDE in the second search).

The next plot shows how the bounds depend on one parameter:

``` r

sensitivity_plot(bounds, param = "psi_sn")
```

![Bounds along psi_sn from 1 to 2. The band of the direct effect falls
from 1.54 to 1.90 at 1 to about 1.25 to 1.61 at 2. The band of the
indirect effect stays near 1.20 to 1.28. Neither band reaches
1.](introduction_files/figure-html/fig-sensitivity-1.png)

Figure 2: Bounds along the differential sensitivity parameter

Each step shows the lowest and highest effect among parameter sets with
similar `psi_sn`. Solid lines are the naive estimates.

## 6. Report it

For this example:

> We assessed how differential misclassification of the self-reported
> exposure could affect the results. We allowed sensitivity of 0.75 to
> 0.95 and specificity of 0.85 to 0.95 among people without the outcome,
> and odds of correctly reporting an exposure up to twice as high among
> people with it. Over this region the direct effect ranged from an odds
> ratio of 1.23 to 1.98 (95% Imbens–Manski interval 1.02 to 2.42) and
> the indirect effect from 1.19 to 1.28 (1.14 to 1.38).

The statement holds only if the true error lies in the region and there
is no unmeasured confounding;
[`?bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
lists all the assumptions.

## If you get no bounds

`NA` bounds have two very different causes: every parameter set was
contradicted by the data, or some cells were too small to test any. See
[Troubleshooting](https://data-wise.github.io/medrobust/dev/articles/troubleshooting.md).

## Next steps

- [Worked example: a misclassified
  mediator](https://data-wise.github.io/medrobust/dev/articles/gesthtn-bounds.md),
  gestational hypertension on birth certificates
- [Worked example: a misclassified
  exposure](https://data-wise.github.io/medrobust/dev/articles/nhanes_pa-bounds.md),
  self-reported physical inactivity
- [Choose a sensitivity region and report the
  result](https://data-wise.github.io/medrobust/dev/articles/sensitivity-region.md)
- [Method and identification
  mathematics](https://data-wise.github.io/medrobust/dev/articles/identification-math.md),
  the model and its assumptions
- [Reference
  card](https://data-wise.github.io/medrobust/dev/articles/refcard.md),
  the calls and checks on one page
