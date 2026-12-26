# Choose a Sensitivity Region and Report the Result

The bounds are only as credible as the region you give
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).
This page shows how to choose one and what to report.

``` r

library(medrobust)
```

## What the parameters mean

“Positive” means a true 1 of the misclassified variable: an exposed
person, or a person with the mediator.

| Parameter | Question to ask |
|----|----|
| `sn0` | Among people **without** the outcome, what share of true positives is recorded as positive? |
| `sp0` | Among people **without** the outcome, what share of true negatives is recorded as negative? |
| `psi_sn` | Are true positives recorded better or worse among people **with** the outcome? |
| `psi_sp` | Are true negatives recorded better or worse among people **with** the outcome? |

The two `psi` parameters are odds ratios. For sensitivity,

``` math
\psi_{sn} = \frac{Sn_1 / (1 - Sn_1)}{Sn_0 / (1 - Sn_0)},
\qquad
Sn_1 = \frac{\psi_{sn}\, Sn_0}{1 - Sn_0 + \psi_{sn}\, Sn_0},
```

where the subscript is the value of the outcome. Specificity works the
same way.

## Which direction?

| Situation                                            | `psi_sn` | `psi_sp`   |
|------------------------------------------------------|----------|------------|
| Error does not depend on the outcome                 | 1        | 1          |
| Cases remember true exposures better                 | above 1  | 1          |
| Cases over-report: more true and more false “yes”    | above 1  | below 1    |
| Cases under-report: fewer true and fewer false “yes” | below 1  | above 1    |
| Cases are examined more closely                      | above 1  | 1 or above |

If you are not sure of the direction, let the range cross 1. The range
can decide the conclusion: see the [gestational hypertension
example](https://data-wise.github.io/medrobust/dev/articles/gesthtn-bounds.md).

## From published accuracy to a region

Suppose a validation study reports these values with their 95%
intervals:

|             | Without the outcome | With the outcome    |
|-------------|---------------------|---------------------|
| Sensitivity | 0.80 (0.74 to 0.86) | 0.90 (0.85 to 0.94) |
| Specificity | 0.95 (0.93 to 0.97) | 0.95 (0.92 to 0.97) |

Use the values without the outcome for `sn0` and `sp0`, and convert the
pairs to `psi`:

``` r

psi <- function(with, without) (with / (1 - with)) / (without / (1 - without))

psi(0.90, 0.80)                                       # point estimate
```

    [1] 2.25

``` r

c(low = psi(0.85, 0.86), high = psi(0.94, 0.74))      # widest range, sensitivity
```

          low      high
    0.9224806 5.5045045 

``` r

c(low = psi(0.92, 0.97), high = psi(0.97, 0.93))      # widest range, specificity
```

          low      high
    0.3556701 2.4336918 

Combining the interval ends in this way gives a wide, cautious region:

``` r

region <- sensitivity_region(
  sn0_range = c(0.74, 0.86),
  sp0_range = c(0.93, 0.97),
  psi_sn_range = c(0.9, 5.5),
  psi_sp_range = c(0.35, 2.5)
)
```

To go the other way, and see what a value of `psi` implies:

``` r

implied <- function(without, psi) plogis(qlogis(without) + log(psi))
implied(0.80, psi = c(0.5, 1, 1.5, 2, 3))  # sensitivity with the outcome
```

    [1] 0.6666667 0.8000000 0.8571429 0.8888889 0.9230769

### If the study did not separate the groups

Most validation studies report one sensitivity and one specificity. Use
them for `sn0` and `sp0`, widened for differences between their setting
and yours, and treat `psi` as unknown: repeat the analysis for several
ranges and show how the bounds change. The [physical inactivity
example](https://data-wise.github.io/medrobust/dev/articles/nhanes_pa-bounds.md)
does this.

### If there is no validation study

State the lowest accuracy that you and other experts would find
believable, say why, and show the results for more than one region.

## Rules for the region

- **Choose it before you look at the bounds**, and report the source of
  each range.
- **Do not narrow it because the data contradicted part of it.**
  [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  already leaves those parameter sets out. They can also be contradicted
  by chance, most of all in small groups.
- **Keep sensitivity plus specificity well above 1.** A measurement
  below that line is worse than guessing, and such parameter sets count
  as falsified.
- **A single value needs a very narrow range** for `sn0` and `sp0`, for
  example `c(0.899, 0.901)`. The `psi` ranges may have equal ends.
- [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  without a region uses 0.70 to 0.95 for `sn0` and `sp0`, 0.5 to 2 for
  `psi_sn`, and exactly 1 for `psi_sp`. That is a starting point, not a
  justified choice.

## What to report

1.  Which variable is misclassified, and why the error may depend on the
    outcome.
2.  The region, with a source or reason for each range.
3.  How continuous confounders were grouped, and the smallest cell.
4.  The search: `grid_method`, `n_grid`, the number of parameter sets
    evaluated, and the second search that covers the edges.
5.  The share of parameter sets the data contradicted, and which values
    remained.
6.  The naive estimates, the bounds, and the Imbens–Manski intervals
    (the outer ends of both searches), with the number of resamples used
    if some were lost.
7.  The remaining assumptions: no unmeasured confounding, no confounder
    of mediator and outcome that the exposure affects, no other
    misclassified variable, and errors that depend only on the true
    value and the outcome.
    [`?bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
    has the full list.
8.  The package version and the seed.

[Getting
started](https://data-wise.github.io/medrobust/dev/articles/introduction.html#report-it)
has a sample paragraph.

### Wording

| Write | Rather than |
|----|----|
| “Within this region, misclassification alone does not remove the direct effect.” | “The effect is robust to misclassification.” |
| “The data contradict specificity below 0.94, apart from sampling error.” | “Specificity is above 0.94.” |
| “The interval includes 1, so an absent effect is not excluded.” | “There is no effect.” |
