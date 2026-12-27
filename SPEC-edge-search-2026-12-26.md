# SPEC: search the edges of the compatible set (`grid_method = "edges"`)

| | |
|---|---|
| **Status** | approved, 2026-12-26, with the recommended choices for D1 and D2. Steps 1 to 3 are built; see "What was built". Step 4 is open. Reviewed twice before the code (section 9) |
| **Target** | the version after 0.5.0 |
| **Code cited at** | `dev` b9a80fd |
| **Related** | [#31](https://github.com/Data-Wise/medrobust/issues/31), [#42](https://github.com/Data-Wise/medrobust/issues/42), [#67](https://github.com/Data-Wise/medrobust/issues/67) |

## What was built

Steps 1 to 3 of section 6. Two reviews of the code led to these differences from the text below, which holds otherwise:

- **Infinite limits (3D).** A mean counts as running into 0 or 1 when it is 10,000 times closer to it than at the median search point. The fixed limit of 1e-5 called a rare
  outcome infinite.
- **No events.** An effect that would divide 0 by 0 is `NA` with the reason `"no_defined_effect"`; the other effect is still reported.
- **Optimizer (3A).** Slopes come from one call for all eight neighbors. Where a part of the region is left out because `Sn + Sp <= 1.01`, a search without slopes
  (Nelder-Mead) follows, because the edge of that part lies inside the cube.
- **Bootstrap (3B).** It resamples the cell counts and uses the short search of 3C. The BCa jackknife is exact, with one search per cell.
- **Small cells in resamples (3C).** A resample is dropped when it breaks the rule for small cells of `bound_ne()`, on both paths.

On 94 further random problems the package code missed a separate prototype with a heavier search by 0.004 at most. A search took 0.2 seconds in the median and 1 second at most.

## 1. Problem

`bound_ne()` reports the smallest and largest effect over the points it tried. The default, a Latin hypercube, never tries an edge, and the
extremes are usually on one. The reported bounds are then too narrow, and nothing says so. `"regular"` covers the edges of the region but not
the edges that the data set. `gesthtn`, with the region of its article (odds ratios):

| Search | Points | NDE | NIE | Seconds |
|---|---:|---|---|---:|
| `"lhs"`, default | 2,500 | [0.963, 1.292] | [1.035, 1.388] | 46 |
| `"lhs"`, `n_grid = 100` | 10,000 | [0.933, 1.293] | [1.034, 1.432] | 103 |
| `"regular"`, `n_grid = 10` | 10,000 | [0.860, 1.295] | [1.032, 1.555] | 77 |
| proposed (prototype) | 8,625 and an optimizer | [0.846, 1.295] | [1.032, 1.579] | 0.1 |

Times are single runs with other work on the machine.

More points help slowly and cost much. `bound_ci()` has the matching problem: it keeps the error rates of each bound fixed while it resamples, so resamples
that contradict them are lost, often more than half.

## 2. What makes a fix possible

**The compatible set has a closed form.** Write `Sn_y`, `Sp_y` for sensitivity and specificity at outcome `y`, and `q` for the observed share
recorded as 1:

- misclassified mediator: `q(a, y, c) = P(M* = 1 | a, y, c)`
- misclassified exposure: `q(m, y, c) = P(A* = 1 | m, y, c)`

When `Sn_y + Sp_y > 1`, the solved probabilities are all non-negative exactly when, for both `y`,

    1 - Sp_y <= min q( . , y, . )   and   Sn_y >= max q( . , y, . )

So the data only raise four lower limits, `Sn_0`, `Sn_1`, `Sp_0` and `Sp_1`. The rule gave the same verdict as `bound_ne()` for all 1,800
parameter sets in one mediator and one exposure trial (590 compatible, 1,210 not), and a reviewer reproduced this with separate code.

**Every compatible point can be reached from a cube.** Four positions `u` in [0, 1] map onto the compatible part of the region:

- `sn0` runs from `max(region minimum, limit of Sn_0, the sn0 at which psi_sn = its maximum just gives the limit of Sn_1)` to its maximum;
- given `sn0`, `psi_sn` runs from `max(region minimum, the value that gives the limit of Sn_1)` to its maximum;
- the same for `sp0` and `psi_sp`.

The faces of the cube are the edges of the region or the limits set by the data. If a lower end passes the maximum, no parameter set in the
region fits the **observed proportions**. That covers the whole region and not only the points tried, but it makes no allowance for sampling error.

## 3. Proposal

### A. Search

New file `R/edge_search.R`, used by both paths:

1. Tabulate the data once into cell counts.
2. Compute the four limits and the map. If the compatible set is empty, return the present infeasible result and name the cells behind the limits.
3. Compute the effects at 8,625 fixed cube points, all at once from the counts: 625 combinations of the positions 0, 0.05, 0.5, 0.95 and 1, and 8,000
   points of a fixed low-discrepancy sequence. In that sequence, half of the coordinates are moved close to a face, at distances down to 1e-6.
4. For each of the four limits, start `stats::optim(method = "L-BFGS-B")` from the 12 best eligible points, on the requested effect scale, with
   step size 1e-5 for the derivatives. Keep the best eligible value found, whether or not a start converged.

A point is **eligible** when the effect is defined there (section 3D). `optim()` stops at `NA` or `Inf`, so an ineligible point gets a large finite
value (1000) instead. If no fixed point is eligible, the result is `NA` with the new reason `"no_defined_effect"`, which is not reported as falsified.

The search uses no random numbers. A coordinate whose range is a single value is held fixed.

### B. What the result contains

- The four limits come from the search. New property `@extremes`: one row per limit, with `sn0`, `sp0`, `psi_sn`, `psi_sp`, `NIE`, `NDE`, the four
  positions and whether the limit is infinite.
- New property `@data_limits`: the four lower limits set by the data, and the cell behind each.
- `@evaluated_sets`, `@compatible_sets`, `@n_evaluated`, `@n_compatible` and `@falsified_proportion` still describe the Latin hypercube sample of
  the region, with `n_grid` as now. Shares of the region need an even sample, which the search points are not. The sample uses the count-based
  effects too, because the present code for one point at a time is what takes most of the time.
- Both new properties default to `NULL`. An object is an `"edges"` fit when `@extremes` is not `NULL`. Reading either from an older saved object is
  an error, so all code reads them inside `tryCatch()`, as `bound_ci()` does for `@min_cell_size`.

`@n_compatible` can be 0 although bounds exist, when the compatible part is small. These places must then use the bounds or `@reason`:

| Place | Change |
|---|---|
| `bound_ne()` | the `medrobust_infeasible` signal, the messages, and the condition for `ci_method = "analytic"` |
| `bound_ci()` | the early return; and it takes `L`, `U` and the parameter sets from the smallest and largest row of `@compatible_sets` (`R/bound_ci.R:257-267`). For an `"edges"` fit they come from the four bound properties and `@extremes` |
| `print()`, `summary()`, `plot()` | show the bounds; show the sample counts as counts of the sample |
| `falsification_summary()`, `sensitivity_plot()` | they stop without compatible rows: say that the sample has none |
| `as.list()` and the constructor in `bound_ne()` | list properties by name: add the new ones |

`sensitivity_plot()` draws its band from the sample, so the band is narrower than the reported bounds. Until [#67](https://github.com/Data-Wise/medrobust/issues/67) is done it gets lines at
the bounds and a caption that says so.

`bootstrap.R` calls the exported `bound_ne()` for every resample and for the BCa jackknife. It needs an internal entry point that skips the sample.
`power_analysis()` has `"lhs"` written in (`R/power_analysis.R:270`) and must use the default method, or it describes other bounds than the user gets.

### C. Intervals

For an `"edges"` fit, `bound_ci()` repeats a short search in each resample: the limits set by the data are computed again, the 625 grid points and the
four positions in `@extremes` are evaluated, and one optimizer start is made per bound. An extreme at a data limit then moves with the data. A resample is
lost only when its compatible set is empty, no effect is defined, or a cell is too small. The Imbens-Manski step does not change. Fits with other methods keep
the present calculation.

If a limit is infinite, the interval end on that side is infinite too and has no standard error. The other end uses the one-sided critical value.

### D. Special cases

| Case | Rule |
|---|---|
| The mean of `Y(1, M(0))`, or another mean, can reach 0 or 1 | The true limit of the odds ratio is then 0 or infinite. If a mean at the extreme is within 1e-5 of 0 or 1, report 0 or `Inf` (OR and RR where it applies; RD stays finite), mark it in `@extremes`, and say so in `print()`. See D2 |
| `Sn_y + Sp_y - 1 <= 0.01` | Not eligible, as now. On the compatible set this sum is at least `max q - min q`, so it only happens when recording barely varies between cells. Warn. The threshold itself is [#42](https://github.com/Data-Wise/medrobust/issues/42) |
| Among the exposed, the true mediator probability is 0 or 1 in a stratum | The effect is not defined. Not eligible below 1e-6 or above 1 - 1e-6. The present code puts 0.5 or 0 in place of the missing mean |
| Misclassified exposure: a stratum with no truly exposed, or no truly unexposed | Not eligible below 1e-6 |
| A cell with no record of 1, or only 1s | The limit of `Sp_y`, or `Sn_y`, is 1. The set is empty when the range stays below 1, and not empty when the range reaches 1. Sensitivity (or specificity) is then 1 at both outcomes. The formulas with odds give `Inf / Inf` there, so the code uses `psi s / (1 - s + psi s)` and treats 1 separately |
| A combination of exposure, outcome and confounders with no rows | It sets no limit and adds nothing to the effect |
| Round-off at a limit | Negative probabilities down to -1e-9 count as 0. Every row of `@extremes` must pass `check_compatibility()` |

An effect of exactly no difference, or a mean of 0.5, is an ordinary value and stays eligible.

### E. Documentation

`?bound_ne`, `?bound_ci`, the grid search article (new method, new benchmark), the two data articles, troubleshooting, the reference card and
`NEWS.md`. The advice "compare with `regular` and report the wider limits" goes for the new method. The help also says:

- The search is numerical. It is not a proof that no better point exists.
- The bounds are those of the observed proportions. The data limits are the largest and smallest of several noisy shares, so with many confounder groups
  or few rows the bounds are too narrow on average, and the region can come out empty although it contains the truth (section 5).

## 4. Decisions

The author chose the recommended option for both on 2026-12-26.

**D1. Default.** *Recommended:* make `"edges"` the default. The present default gives a wrong answer without a sign, so this is a correction; default bounds
become wider, and `NEWS.md` puts that first. *Alternative:* add it as an option, keep `"lhs"`, and warn when `"lhs"` is used without a
comparison. Old results stay the same, but most users keep the narrow bounds.

**D2. Infinite bounds.** With no confounders and a wide region, the odds ratios can truly run to 0 or to infinity. *Recommended:* report 0 or `Inf` and say why, since that is
the correct answer: the region is too wide to bound the effect on that side. *Alternative:* return `NA` for that side with a reason, which is safer for code
that computes with the bounds but hides what the data say.

All present methods stay, so old analyses can be reproduced. Removing `"auto"`, `"binary"` and `"adaptive"` can be decided later.

## 5. Evidence

All figures are from prototypes in base R, not from package code. Their effects equal the package's to 1e-9 (225 parameter sets per path).

**The present methods.** 240 random problems, half per path: 1 to 8 confounder groups, 1,000 to 50,000 rows, regions with `sn0` above 0.5 and `sp0` above 0.7. In 202
the search could run; in 13 the compatible set was empty, in 8 a combination had no rows, and in 17 a data limit was exactly 1. "Miss" is how far the worst of the
four limits falls short of a heavier search, in log odds ratio.

| Path | Search | Miss over 0.001 | over 0.02 | over 0.1 | Largest |
|---|---|---:|---:|---:|---:|
| Exposure (97) | default, 2,500 points | 91% | 62% | 20% | 0.43 |
| | `"regular"`, `n_grid = 10` | 52% | 40% | 25% | 0.66 |
| | 16 corners of the cube only | 33% | 24% | 19% | 0.66 |
| Mediator (105) | default, 2,500 points | 76% | 20% | 3% | 0.23 |
| | `"regular"`, `n_grid = 10` | 39% | 15% | 6% | 0.21 |
| | 16 corners of the cube only | 25% | 9% | 0% | 0.10 |

Corners alone are not enough, so the optimizer is needed. A first version of this spec used 625 points and six starts. A reviewer found a problem with 8 groups where it gave
0.090 for a log NIE of 0.384. The denser points and 12 starts in section 3A are the correction.

**The proposed search**, as in section 3A, on new and harder problems: 240 problems with 1 to 16 groups and 1,000 to 50,000 rows, all three scales, half
of them with regions as wide as `sn0` from 0.1, `sp0` from 0.4 and ratios from 0.1 to 8. In 162 there were bounds (30 empty sets, 31 with a cell under 5 rows, the rest not generated because
the region was uninformative). Against 8,000 other random points with 12 starts, which also started from the proposed answer:

| Region | Problems | Miss over 0.001 | over 0.01 | Largest |
|---|---:|---:|---:|---:|
| Moderate | 90 | 0% | 0% | 0.0002 |
| Wide | 69 | 3% | 0% | 0.0026 |

- Three problems had an infinite limit, all with one group. They are not in this table.
- The reviewer's problem now gives 0.396, above the reviewer's own reference of 0.384.
- Time for all four bounds: 0.1 seconds on `gesthtn`; a median of 0.6 to 3.3 seconds by number of groups, and 26 seconds in the slowest case, with six processes running. The time does not depend on the
  number of rows once they are counted. The 2,500-point sample takes less than 0.01 seconds with the count-based effects.

**Intervals.** 33 random problems of 5,000 rows, 50 resamples each, standard errors compared with a search of 1,500 points and three starts in every resample:

| Rule | Within 5% | Largest error | Limits that lost over 30% of resamples |
|---|---:|---:|---:|
| Present: error rates fixed | 38% | 91% | 67% |
| First version of this spec: corners and fixed positions | 90% | 29% | 18% |
| Proposed: a short search | 100% | 1% | 18% |

The first two columns of the first row use the 71 of 132 limits with at least 20 usable resamples. The resamples still lost have no compatible set. The proposed rule takes about 1.3 seconds for 200 resamples on `gesthtn`.

**What the change does not solve.** The reviewer simulated 5,000 rows with 16 confounder groups and a true mechanism inside the region. The compatible set was empty in
5%, 7% and 91% of samples in three populations. Where it was empty in 5%, the interval end for the lowest NDE covered the population limit only 43% of the time, because the limits
are biased inward and resampling does not correct that. The **true effect** was covered in 97% to 100% of the usable samples in every population with enough of them. With one group the coverage
of the limits was 82% to 97%. The present method has the same defect, but it matters more once the bounds look exact, so the help must say it.

## 6. Plan

| Step | Content | Done when |
|---|---|---|
| 1 | `R/edge_search.R`: counts, limits, map, effects; no change for users | Effects equal `.effect_at_psi_mediator()` and `.effect_at_psi_exposure()` to 1e-8 on random compatible points, for OR, RR and RD |
| 2 | `grid_method = "edges"`, `@extremes`, `@data_limits`, the places in 3B, the special cases | Tests in section 7 |
| 3 | `bound_ci()` | Standard errors within 5% of the full search repeated in each resample, on `gesthtn`, on a case with 8 groups, and on one that now loses resamples |
| 4 | Default (D1), `power_analysis()`, documentation, `NEWS.md` | Articles build; no text gives the old advice |

Steps 1 to 3 can be one pull request, step 4 a second.

## 7. Tests

- **Known answer:** a case small enough for a dense grid that contains the data limits; both paths and all three scales.
- **Never narrower:** `"edges"` contains the bounds of `"lhs"` and `"regular"` on a set of simulated data.
- **Contains the truth** when the mechanism is in the region, on cell counts that equal their expected values.
- **Hard cases, stored as counts:** an extreme inside an edge, one per path; the reviewer's problem with 8 groups (log NIE at least 0.384); an infinite limit (one group,
  shares .55, .60, .40, .35, region .5 to .95 and ratios .5 to 2).
- **Special cases:** a cell without a 1, with a range that stops at 0.99 (empty) and one that reaches 1 (bounds); a combination without rows; no eligible point; an ineligible
  point next to a start.
- **Result object:** `@n_compatible` of 0 with bounds; every row of `@extremes` passes `check_compatibility()`; `bound_ci()` returns exactly the bounds of the fit; an object saved by 0.5.0 still works in every method.
- **Empty set:** `"regular"` finds no compatible point either.
- **Same answer** after changing the order of rows, groups and confounder columns, with `parallel` on or off, and without touching the caller's random numbers.
- **Planted errors** that the tests must catch: a data limit left out; the limit of `Sn_1` not passed on to `sn0`; `max` and `min` exchanged; no optimizer; infinite limits
  dropped; intervals with the error rates fixed.
- `test-bound-ci-fit-arguments.R:68-73` relies on the present rule and must name its method.

## 8. Not included

An exact band in `sensitivity_plot()` ([#67](https://github.com/Data-Wise/medrobust/issues/67)), which could use the same map with one parameter held fixed; the threshold in
[#42](https://github.com/Data-Wise/medrobust/issues/42); a correction for sampling error in the data limits; continuous confounders.

## 9. Review

Two independent adversarial reviews on 2026-12-26, one by Claude with its own implementation and one by Codex from reading. Both confirmed the closed form. What they changed: infinite limits, eligible
points and the finite penalty, cells without a 1, empty combinations, the denser search, the repeated search in each resample instead of fixed positions, the list of places in 3B, and the statement on
sampling error. The corrected version was measured again (section 5) but not reviewed again.
