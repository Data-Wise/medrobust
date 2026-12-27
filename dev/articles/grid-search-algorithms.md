# How the Bounds Are Searched

## In short

- **Use the default, `"edges"`.** It looks where the extreme effects
  are: on the edges of the region, and where the data begin to
  contradict it.
- **The other searches can miss the extremes.** They give bounds that
  are too narrow, and nothing in the result says so. In the example
  below, `"lhs"` gives almost the same bounds with 2,500 and with 10,000
  points, and both miss much of the range.
- **Up to version 0.5.0 the default was `"lhs"`.** Bounds from an older
  analysis are likely to become wider.

## Why the search matters

The bounds are the lowest and highest effect over all parameter sets
$`\Psi = (sn_0, sp_0, \psi_{sn}, \psi_{sp})`$ in the sensitivity region
that fit the data. A search that only tries some of them can report
bounds that are too narrow for the region and the data, never too wide.

The extremes are usually on a boundary. There are two kinds:

- **the edges of the region**, for example the lowest sensitivity that
  you allow;
- **the limits set by the data**. If 6% of the people in some group are
  recorded as exposed, specificity in that group’s outcome is at least
  0.94, because false positives alone cannot exceed the share recorded.
  Likewise, sensitivity is at least the highest share recorded in any
  group.

Points spread evenly over the region almost never fall on either.

## The default search (`"edges"`)

1.  **Work out the limits set by the data**: the lowest sensitivity and
    specificity that fit all groups, at each outcome. They are in the
    result as `@data_limits`.
2.  **Try 625 parameter sets on a grid and 8,000 near the edges**, all
    within those limits.
3.  **Improve the best ones** with a numerical optimizer, from twelve
    starting points for each of the four bounds.
4.  **Report the extremes**, and the parameter set behind each, as
    `@extremes`.

It gives the same bounds on every run and leaves your random numbers
alone. It is a numerical search, so a slightly more extreme value can
exist. In our tests against much longer searches it missed very little.

A parameter set is kept when the corrected counts it implies are
possible in every group. The search does not allow for sampling error in
the data; the [confidence
intervals](https://data-wise.github.io/medrobust/dev/articles/introduction.html#read-the-result)
do.

**What `n_grid` does.** With `"edges"` it has no effect on the bounds.
It sets the size, $`\lceil n_{grid}^2 \rceil`$, of a separate even
sample of the region. That sample gives `@falsified_proportion`, the
share of the region that the data contradict, and the points in the
sensitivity plots.

## The other searches

They evaluate a set of points and report the lowest and highest effect
among the compatible ones. Use them to reproduce an older analysis, or
to see how a plain search behaves.

| `grid_method` | Points evaluated | Same bounds on every run? |
|----|----|----|
| `"regular"` | $`n_{grid}^4`$ (10,000 at `n_grid = 10`) | yes |
| `"lhs"` | $`\lceil n_{grid}^2 \rceil`$ (2,500 at `n_grid = 50`) | yes |
| `"sobol"` | $`\lceil n_{grid}^2 \rceil`$ | yes |
| `"adaptive"` | a coarse grid, then a full $`n_{grid}^4`$ grid over part of the region | yes |
| `"binary"` | 16 corners, then 50 or 10,000 more points | only after [`set.seed()`](https://rdrr.io/r/base/Random.html) |
| `"auto"` | depends on the path and a corner probe (see below) | depends on the method chosen |

`n_grid` must be between 10 and 200; the default is 50.

### Regular grid (`"regular"`)

Evaluates every combination of `n_grid` equally spaced values per
parameter, including all corners of the region. It finds extremes at the
corners, but not those at a limit set by the data. It is the only method
that uses `parallel = TRUE`.

### Latin hypercube sampling (`"lhs"`)

Divides each parameter range into $`N = \lceil n_{grid}^2 \rceil`$
intervals, draws one value in each, and permutes the columns (McKay et
al., 1979). The design is generated with a fixed internal seed, so the
same inputs always give the same bounds, and your own random number
stream is left untouched. It evaluates no corners and seldom a point
near one.

### Low-discrepancy sequence (`"sobol"`)

Despite its name, this method does not use a Sobol’ sequence. It uses a
simple radical-inverse (van der Corput) sequence with a different base
for each parameter (bases 2, 3, 5 and 7), a Halton design with
$`\lceil n_{grid}^2 \rceil`$ points. Like LHS it is deterministic and
evaluates no corners.

### Adaptive refinement (`"adaptive"`)

1.  Evaluates a coarse grid (3 points per parameter at `n_grid = 10`, so
    81 points).
2.  Takes the bounding box of the compatible coarse points, widening the
    $`sn_0`$ and $`sp_0`$ ranges by 10% of their width while staying
    inside the sensitivity region.
3.  Evaluates a full $`n_{grid}^4`$ grid over that box, skipping points
    already evaluated.

The refinement concentrates the fine grid where compatible points were
found, but it never evaluates fewer points than the regular grid: when
most of the region is compatible, the box is the whole region and
adaptive costs slightly more than regular. If no coarse point is
compatible,
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
stops with an error. `"adaptive"` runs only when
`use_adaptive_grid = TRUE` (the default); otherwise the regular grid is
used.

### Corner-and-edge sampling (`"binary"`)

Despite its name, this method does no binary search.

1.  Evaluates the 16 corners of the region.
2.  If none or all 16 corners are compatible, evaluates a 50-point Latin
    hypercube and stops (66 points in total).
3.  Otherwise evaluates 10,000 random points whose coordinates are drawn
    from a Beta(0.5, 0.5) distribution rescaled to each range, which
    concentrates them near the edges.

`n_grid` has no effect on this method. Because step 3 draws from your
random number stream, call
[`set.seed()`](https://rdrr.io/r/base/Random.html) first if you need
reproducible bounds. The random points can fall between grid values, so
the bounds can be slightly wider than the regular grid’s.

### Automatic choice (`"auto"`)

The behavior differs between the two misclassification paths.

- **Exposure misclassification**: with the defaults
  (`use_adaptive_grid = TRUE`), `"auto"` runs the adaptive method above.

- **Mediator misclassification**, or the exposure path with
  `use_adaptive_grid = FALSE`: evaluates the 16 corners, then chooses by
  the share that is compatible:

  | Compatible corners | Method used  |
  |--------------------|--------------|
  | all 16             | regular grid |
  | none               | LHS          |
  | fewer than 25%     | `"sobol"`    |
  | more than 75%      | `"binary"`   |
  | 25% to 75%         | LHS          |

  The LHS and `"sobol"` sample size is $`\min(500, n_{grid}^2)`$ on the
  exposure path and $`\min(n_{grid}^2, 10\,000)`$ on the mediator path.

## Benchmark

The comparison below runs when this page is built, on simulated data
with exposure misclassification ($`n = 1000`$, two confounders) and a
sensitivity region in which about a third of the points are falsified.

``` r

library(medrobust)

test_data <- simulate_dm_data(
  n = 1000,
  true_params = list(beta_AM = 0.5, theta_AY = 0.3, theta_MY = 0.8),
  dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
  misclass_type = "exposure",
  confounders = 2,
  seed = 123
)

sens_region <- sensitivity_region(
  sn0_range = c(0.70, 0.95),
  sp0_range = c(0.70, 0.95),
  psi_sn_range = c(0.5, 3.0),
  psi_sp_range = c(0.5, 2.0)
)
```

``` r

configs <- data.frame(
  method = c("edges", "lhs", "lhs", "lhs", "sobol", "regular", "regular", "adaptive", "binary"),
  n_grid = c(50, 10, 50, 100, 50, 10, 15, 10, 10)
)

results <- lapply(seq_len(nrow(configs)), function(k) {
  set.seed(1) # "binary" draws from the session's random stream
  secs <- system.time(
    b <- bound_ne(
      data = test_data@observed,
      exposure = "A_star",
      mediator = "M",
      outcome = "Y",
      confounders = c("C1", "C2"),
      misclassified_variable = "exposure",
      sensitivity_region = sens_region,
      n_grid = configs$n_grid[k],
      grid_method = configs$method[k],
      verbose = FALSE
    )
  )[["elapsed"]]
  data.frame(
    Method = configs$method[k],
    n_grid = configs$n_grid[k],
    Evaluated = b@n_evaluated,
    Compatible = b@n_compatible,
    Seconds = round(secs, 1),
    NIE_lower = b@NIE_lower, NIE_upper = b@NIE_upper,
    NDE_lower = b@NDE_lower, NDE_upper = b@NDE_upper
  )
})
results <- do.call(rbind, results)

knitr::kable(
  results,
  digits = 3,
  col.names = c("Method", "`n_grid`", "Points", "Compatible", "Seconds",
                "NIE lower", "NIE upper", "NDE lower", "NDE upper")
)
```

| Method | `n_grid` | Points | Compatible | Seconds | NIE lower | NIE upper | NDE lower | NDE upper |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| edges | 50 | 2500 | 1686 | 0.8 | 1.050 | 1.111 | 0.768 | 5.812 |
| lhs | 10 | 100 | 68 | 0.2 | 1.053 | 1.078 | 1.069 | 2.755 |
| lhs | 50 | 2500 | 1686 | 5.8 | 1.050 | 1.099 | 0.870 | 4.518 |
| lhs | 100 | 10000 | 6711 | 24.4 | 1.050 | 1.097 | 0.878 | 4.564 |
| sobol | 50 | 2500 | 1673 | 5.6 | 1.051 | 1.096 | 0.891 | 4.159 |
| regular | 10 | 10000 | 6390 | 21.5 | 1.050 | 1.098 | 0.776 | 4.977 |
| regular | 15 | 50625 | 32185 | 113.4 | 1.050 | 1.105 | 0.779 | 5.781 |
| adaptive | 10 | 10065 | 6423 | 22.7 | 1.050 | 1.098 | 0.776 | 4.977 |
| binary | 10 | 10016 | 5888 | 20.8 | 1.050 | 1.100 | 0.811 | 5.032 |

Reading the table:

- **`"edges"` gives the widest bounds**, on both sides and for both
  effects. Its “Points” are the even sample, not the search.
- **`"lhs"` agrees with itself and is still too narrow.** Its upper NDE
  limit is 4.52 with 2,500 points and 4.56 with 10,000, against 5.81 for
  `"edges"`. More points of the same kind hardly help.
- **A small `n_grid` can change the conclusion.** With `"lhs"` at
  `n_grid = 10` the lower NDE limit is 1.07, above 1. The true lower
  limit is 0.77 or less.
- **The regular grid comes closer but does not get there.** Its upper
  NDE limit is 4.98 with 10,000 points and 5.78 with 50,625.
- **`"adaptive"`** gives the same bounds as the regular grid at the same
  `n_grid`: the compatible points span the whole region, so its box is
  the whole region.

Times are from the computer that built this page. For all methods but
`"edges"` they grow with the number of parameter sets.

## What to report

- The bounds, and the parameter set behind each (`@extremes`). Ask
  whether those values are believable: a region that is too wide gives
  bounds that are too wide.
- If `@data_limits` is inside your region, say so: there the data, and
  not your region, set the bound.
- If you used another search than the default, name it and its `n_grid`,
  and say that the bounds may be too narrow.

## References

McKay, M. D., Beckman, R. J., & Conover, W. J. (1979). A comparison of
three methods for selecting values of input variables in the analysis of
output from a computer code. *Technometrics*, 21(2), 239-245.
<https://doi.org/10.1080/00401706.1979.10489755>
