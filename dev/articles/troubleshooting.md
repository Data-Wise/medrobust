# Troubleshooting: No Bounds, NA and Warnings

``` r

library(medrobust)
```

## What you see and what to do

| You see | It means | Go to |
|----|----|----|
| `NA` bounds, reason `insufficient_stratum_support` | Some cells have too few rows. **Nothing was tested.** | [Nothing was tested](#nothing-was-tested) |
| `NA` bounds, reason `infeasible_no_compatible_sets` | The data contradict every parameter set in the region. | [Everything is falsified](#everything-is-falsified) |
| `NA` bounds, reason `no_defined_effect` | The effect cannot be computed, for example without events. | [The effect is not defined](#not-defined) |
| [`check_compatibility()`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md) returns `NA` | No tested cell contradicts the values, but some were too small to test. | [NA from check_compatibility](#na-from-check_compatibility) |
| “Many resamples could not be used” | The confidence intervals rest on few resamples. | [Lost resamples](#lost-resamples) |
| A bound is 0 or `Inf` | The region is too wide, or a group has no events. | [A bound of 0 or Inf](#infinite) |
| Bounds are wider than in an older analysis | The old default search missed the extremes. | [Older analyses](#the-bounds-move) |
| Bounds exclude 1, the interval includes it | The bounds ignore sampling error. | [Getting started](https://data-wise.github.io/medrobust/dev/articles/introduction.html#read-the-result) |

The `NA` bounds look the same in a table and mean very different things.
The reason tells them apart:

``` r

bounds@reason
```

## Nothing was tested

Each cell needs at least 5 rows. A continuous confounder splits the data
into many groups of a few rows:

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
study$age <- round(50 + 10 * study$C1, 1)

region <- sensitivity_region(
  sn0_range = c(0.75, 0.95), sp0_range = c(0.85, 0.95),
  psi_sn_range = c(1, 2), psi_sp_range = c(1, 1)
)
run <- function(confounder) {
  bound_ne(
    study, exposure = "A_star", mediator = "M", outcome = "Y",
    confounders = confounder, misclassified_variable = "exposure",
    sensitivity_region = region, n_grid = 10,
    verbose = FALSE
  )
}
ungrouped <- run("age")
```

    Warning: bound_ne() tested no parameter set, so this is not evidence against the sensitivity region. 1756 of 2084 cells have fewer than 5 rows. Confounders are matched on their exact values, here 521 groups for 5000 rows. Group continuous confounders, for example with cut(), or use fewer; see ?bound_ne.
    Cells:
      M = 0, Y = 0, age = 13.3 (n = 1)
      M = 0, Y = 0, age = 16.6 (n = 1)
      M = 0, Y = 0, age = 19.5 (n = 1)
      M = 0, Y = 0, age = 19.7 (n = 1)
      M = 0, Y = 0, age = 20.1 (n = 1)
      M = 0, Y = 0, age = 20.4 (n = 1)
      M = 0, Y = 0, age = 21.1 (n = 1)
      M = 0, Y = 0, age = 21.2 (n = 0)
      M = 0, Y = 0, age = 21.3 (n = 1)
      M = 0, Y = 0, age = 21.8 (n = 1)
      ... and 1746 more

``` r

ungrouped@reason
```

    [1] "insufficient_stratum_support"

Group the confounder and look at the cells before running again:

``` r

study$age5 <- cut(study$age, quantile(study$age, 0:5 / 5), include.lowest = TRUE)
min(table(study$M, study$Y, study$age5))  # smallest cell
```

    [1] 33

``` r

grouped <- run("age5")
round(c(grouped@NDE_lower, grouped@NDE_upper), 2)
```

    [1] 1.24 1.99

If cells are still too small:

- use fewer or wider groups, or combine rare categories;
- use fewer confounders, and say what is left uncontrolled;
- lower `min_cell_size` only with care, because in small cells true
  values are easily contradicted by chance.

The cells are combinations of mediator, outcome and confounder group
when the exposure is misclassified, and of exposure and confounder group
when the mediator is. In the second case also look at the outcome groups
within each cell: `min_cell_size` does not check them.

## Everything is falsified

Here the region does not fit the data:

``` r

wrong <- bound_ne(
  gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = sensitivity_region(
    sn0_range = c(0.5, 0.7), sp0_range = c(0.80, 0.90),
    psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
  ),
  n_grid = 10, verbose = FALSE
)
wrong@reason
```

    [1] "infeasible_no_compatible_sets"

A simple rule shows why. Within each outcome group of every cell the
share recorded as positive must lie between the false-positive rate and
the sensitivity:

``` math
1 - Sp_y \;\le\; P(\text{recorded positive} \mid \text{cell}, Y = y) \;\le\; Sn_y .
```

So look at the shares, by outcome and by the other variables of the
model:

``` r

shares <- aggregate(M_star ~ A + C1 + Y, gesthtn, mean)
shares
```

      A C1 Y     M_star
    1 0  0 0 0.10285335
    2 1  0 0 0.09268293
    3 0  1 0 0.06131605
    4 1  1 0 0.08345753
    5 0  0 1 0.20253165
    6 1  0 1 0.28571429
    7 0  1 1 0.13422819
    8 1  1 1 0.21666667

The lowest share without the outcome is 0.061. With a specificity of at
most 0.90, at least 10% would be recorded as positive by mistake alone,
more than were recorded at all. The region needs a specificity of at
least about 0.94.

Work through these in order:

1.  **Coding.** Is 1 the positive value for every variable? Did you name
    the right variable as misclassified?
2.  **Cell sizes.** Shares in small cells vary by chance, and the check
    makes no allowance for that. Group more coarsely and see whether the
    result changes.
3.  **The region.** Compare it with the shares, and go back to its
    sources. A region that needed to change should be reported as such.
4.  **The assumptions.** Accuracy may differ between confounder groups,
    or another variable may also be misclassified. No region repairs
    that.

[`check_compatibility()`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md)
names the cells that contradict one set of values:

``` r

check <- check_compatibility(
  gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  psi = list(sn0 = 0.6, sp0 = 0.90, psi_sn = 1, psi_sp = 1)
)
check@compatible
```

    [1] FALSE

``` r

check@violated_constraints
```

      stratum exposure        constraint       value lower upper
    1       2        0     pi_a in [0,1] -0.05850694     0     1
    2       2        1 gamma_a1 in [0,1]  4.82758621     0     1
    3       1        1 gamma_a1 in [0,1]  1.30000000     0     1

`stratum` numbers the confounder groups (here `C1` = 0 and `C1` = 1).
`pi_a` is the share with a true mediator and `gamma_a1` the risk of the
outcome among them, both implied by your values. A share outside 0 to 1
is impossible, so the values cannot be right for that cell.

A large falsified share is not evidence that the remaining values are
right. It can also mean small cells or a failed assumption.

## NA from check_compatibility

`compatible` is `TRUE` only if every cell was tested. If some were too
small and no other cell contradicts the values, it is `NA`, and
`if (x@compatible)` stops with an error. Use
[`isTRUE()`](https://rdrr.io/r/base/Logic.html):

``` r

study$age_group <- cut(study$age, c(-Inf, 40, 50, 60, 80, Inf))  # few people over 80
small <- check_compatibility(
  study, exposure = "A_star", mediator = "M", outcome = "Y",
  confounders = "age_group", misclassified_variable = "exposure",
  psi = list(sn0 = 0.85, sp0 = 0.90, psi_sn = 1.5, psi_sp = 1)
)
small@compatible
```

    [1] NA

``` r

small@n_untested_cells
```

    [1] 4

``` r

isTRUE(small@compatible)
```

    [1] FALSE

## Lost resamples

The confidence intervals repeat the search in resamples of the data. A
resample is lost when it leaves a cell with too few rows, or when no
parameter set in the region fits it. Look at the numbers used:

``` r

bounds@analytic_ci$NDE[c("n_used_lower", "n_used_upper")]
```

If most were lost, do not interpret the interval: it is probably too
narrow, and it can change with the seed. More resamples (`ci_n_boot`)
make it steadier but do not remove the problem. Report the bounds, the
numbers used, and that sampling error could not be assessed well. The
[physical inactivity
example](https://data-wise.github.io/medrobust/dev/articles/nhanes_pa-bounds.md)
is such a case.

## The effect is not defined

An odds ratio or risk ratio compares two mean outcomes. If both are 0,
for example because nobody in an exposure group has the event, there is
no ratio. The reason is then `no_defined_effect`. This says nothing
about your region, so do not change it. Often only one of the two
effects is missing, and the other is reported as usual. The risk
difference (`effect_scale = "RD"`) is defined in these cases.

## A bound of 0 or `Inf`

On the odds ratio and risk ratio scales a bound can be 0 or `Inf`. This
is not an error: at the edge of what the data allow, one of the mean
outcomes reaches 0 or 1. It has two causes:

- **The region is too wide** to limit the effect on that side. This
  happens above all without confounders. See `bounds@extremes` for the
  values that lead there, and ask whether they are believable.
- **An exposure group has no events**, or only events.

The risk difference (`effect_scale = "RD"`) stays finite.

## The bounds differ from an older analysis

Up to version 0.5.0 the default search, `"lhs"`, never visited the edges
of the region, so its bounds were too narrow, sometimes by much. The new
default finds wider bounds in the same data, and they are closer to the
true limits. To reproduce an old result, use `grid_method = "lhs"`. With
that and the other older searches the bounds also depend on `n_grid`;
see [the search
article](https://data-wise.github.io/medrobust/dev/articles/grid-search-algorithms.md).

## Other messages

| Message | What to do |
|----|----|
| “must be binary (0/1)” | Recode the variable to 0 and 1. |
| “‘n_grid’ must be a numeric value between 10 and 200” | Use 50, the default. It does not affect the bounds of the default search. |
| “sn0_range\[1\] must be \< sn0_range\[2\]” | Give `sn0` and `sp0` a range with different ends. |
| “‘bounds’ was computed with …” from [`bound_ci()`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md) | Leave out `confounders` and `misclassified_variable`; they are read from the fit. |
| “‘data’ or the column names differ” from [`bound_ci()`](https://data-wise.github.io/medrobust/dev/reference/bound_ci.md) | Pass the same data and names as in [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md). |

If none of this helps, open an
[issue](https://github.com/data-wise/medrobust/issues) with a small
example.
