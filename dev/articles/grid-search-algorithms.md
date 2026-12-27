# Grid Search: Which Parameter Sets Are Tried

## In short

- **Run two searches and report the wider limits**: the default
  (`"lhs"`, `n_grid = 50`) and one that covers the edges of the region
  (`"regular"` with `n_grid = 10` or more).
- **Do not rely on one method agreeing with itself.** In the example
  below, `"lhs"` gives almost the same bounds with 2,500 and with 10,000
  points, and both miss much of the range.

## Why the search matters

[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
tries parameter sets $`\Psi = (sn_0, sp_0, \psi_{sn}, \psi_{sp})`$ from
the sensitivity region, keeps those compatible with the data, and
reports the lowest and highest effect over them. A parameter set that is
never tried cannot widen the bounds. The reported bounds are therefore
an **inner approximation**: they can be too narrow, never too wide, for
the region and the data given.

- The effects are often most extreme at the edges of the region. Methods
  that try the edges tend to find wider bounds.
- The run time grows with the number of parameter sets tried.
- Except for `"binary"`, which ignores `n_grid`, every method tends to
  report wider bounds as `n_grid` grows. None is exact.

## Points evaluated by each method

| `grid_method` | Points evaluated | Deterministic? |
|----|----|----|
| `"regular"` | $`n_{grid}^4`$ (10,000 at `n_grid = 10`) | yes |
| `"lhs"` (default) | $`\lceil n_{grid}^2 \rceil`$ (100 at `n_grid = 10`; 2,500 at the default `n_grid = 50`) | yes (fixed internal design) |
| `"sobol"` | $`\lceil n_{grid}^2 \rceil`$ | yes |
| `"adaptive"` | a coarse grid, then a full $`n_{grid}^4`$ grid over part of the region | yes |
| `"binary"` | 16 corners, then 50 or 10,000 more points | no (uses your random stream) |
| `"auto"` | depends on the path and a corner probe (see below) | depends on the method chosen |

`n_grid` must be between 10 and 200; the default is 50.

## The methods

### Regular grid (`"regular"`)

Evaluates every combination of `n_grid` equally spaced values per
parameter, including all corners of the region. It is the only method
that uses `parallel = TRUE`; every other method evaluates its points one
at a time.

### Latin hypercube sampling (`"lhs"`, the default)

Divides each parameter range into $`N = \lceil n_{grid}^2 \rceil`$
intervals, draws one value in each, and permutes the columns (McKay et
al., 1979). The design is generated with a fixed internal seed, so the
same inputs always give the same bounds, and your own random number
stream is left untouched. It evaluates no corners and seldom a point
near one, so its bounds can be well inside those of a search that covers
the edges, even with many points (see the benchmark below).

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
  method = c("lhs", "lhs", "lhs", "sobol", "regular", "regular", "adaptive", "binary"),
  n_grid = c(10, 50, 100, 50, 10, 15, 10, 10)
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
  col.names = c("Method", "`n_grid`", "Tried", "Compatible", "Seconds",
                "NIE lower", "NIE upper", "NDE lower", "NDE upper")
)
```

| Method | `n_grid` | Tried | Compatible | Seconds | NIE lower | NIE upper | NDE lower | NDE upper |
|:---|---:|---:|---:|---:|---:|---:|---:|---:|
| lhs | 10 | 100 | 68 | 0.5 | 1.053 | 1.078 | 1.069 | 2.755 |
| lhs | 50 | 2500 | 1686 | 12.1 | 1.050 | 1.099 | 0.870 | 4.518 |
| lhs | 100 | 10000 | 6711 | 54.8 | 1.050 | 1.097 | 0.878 | 4.564 |
| sobol | 50 | 2500 | 1673 | 12.5 | 1.051 | 1.096 | 0.891 | 4.159 |
| regular | 10 | 10000 | 6390 | 43.0 | 1.050 | 1.098 | 0.776 | 4.977 |
| regular | 15 | 50625 | 32185 | 205.6 | 1.050 | 1.105 | 0.779 | 5.781 |
| adaptive | 10 | 10065 | 6423 | 43.1 | 1.050 | 1.098 | 0.776 | 4.977 |
| binary | 10 | 10016 | 5888 | 40.4 | 1.050 | 1.100 | 0.811 | 5.032 |

Reading the table:

- **`"lhs"` agrees with itself and is still too narrow.** Its upper NDE
  limit is 4.52 with 2,500 points and 4.56 with 10,000. The regular grid
  reaches 4.98 with 10,000 points and 5.78 with 50,625. The highest
  effect lies at an edge of the region.
- **A small `n_grid` can change the conclusion.** With `"lhs"` at
  `n_grid = 10` the lower NDE limit is 1.07, above 1. At the default it
  is 0.87.
- **The regular grid is not exact either.** From `n_grid = 10` to 15 its
  upper NDE limit rises. Its lower limit moves in slightly, because the
  two grids share few points.
- **The NIE hardly moves.** How much the search matters depends on the
  effect and the region.
- **`"adaptive"`** gives the same bounds as the regular grid at the same
  `n_grid`, and saves no time: the compatible points span the whole
  region, so its box is the whole region.
- **`"binary"`** found some corners incompatible, so it drew 10,000
  random points, most of them near the edges.

Times are from the computer that built this page. They grow with the
number of parameter sets, and a misclassified mediator takes longer for
each one than a misclassified exposure.

## Choosing a method

1.  **Start with the default**, `"lhs"` at `n_grid = 50`. It is
    reproducible and spreads its points evenly. Avoid a small `n_grid`
    with `"lhs"` or `"sobol"`.
2.  **Add a search that covers the edges**: `"regular"` at `n_grid = 10`
    (10,000 parameter sets), or 15 if time allows. It is the only method
    that uses `parallel = TRUE`. At `n_grid = 50` it would try 6.25
    million.
3.  **Report the wider limits**, and name both searches.
4.  **If the two differ enough to change a conclusion**, raise `n_grid`,
    above all of the regular grid, until the conclusion stays the same.
    Keep the widest limits over all searches.

``` r

wide <- results[(results$Method == "lhs" & results$n_grid == 50) |
                  (results$Method == "regular" & results$n_grid == 10), ]
c(NDE_lower = min(wide$NDE_lower), NDE_upper = max(wide$NDE_upper),
  NIE_lower = min(wide$NIE_lower), NIE_upper = max(wide$NIE_upper))
#> NDE_lower NDE_upper NIE_lower NIE_upper 
#> 0.7759693 4.9772469 1.0500390 1.0988446
```

Here the denser regular grid still raises the upper NDE limit, to 5.78.
The conclusion is the same: the bounds on the direct effect include 1.

[Getting
started](https://data-wise.github.io/medrobust/dev/articles/introduction.html#check-the-search)
shows both calls in full.

## Reproducibility

| Method | Same bounds on every run? |
|----|----|
| `"regular"`, `"adaptive"` | yes |
| `"lhs"` | yes; the design uses a fixed internal seed and restores your random stream |
| `"sobol"` | yes |
| `"binary"` | only if you call [`set.seed()`](https://rdrr.io/r/base/Random.html) first |

## References

McKay, M. D., Beckman, R. J., & Conover, W. J. (1979). A comparison of
three methods for selecting values of input variables in the analysis of
output from a computer code. *Technometrics*, 21(2), 239-245.
<https://doi.org/10.1080/00401706.1979.10489755>
