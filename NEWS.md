# medrobust (development version)

## Results that change

* **Bounds become wider (#82).** `bound_ne()` has a new default search, `grid_method = "edges"`. It works out which
  parameter sets the data allow and looks for the extremes there, on the edges of the sensitivity region and at the
  limits set by the data. The old default, `"lhs"`, never reached these, so its bounds were too narrow, sometimes by much.
  For `gesthtn` and the region of its article, the indirect effect (odds ratio) is [1.03, 1.58] instead of [1.04, 1.39].
  Rerun your analyses. To reproduce an old result, use `grid_method = "lhs"`.
* **`power_analysis()`** uses the new search too, so it describes the bounds that you will get.

## New

* The result of the new search has two new properties: `@extremes`, the parameter set behind each bound, and
  `@data_limits`, the lowest sensitivity and specificity that the data allow.
* A bound that is truly 0 or infinite is reported as such.
* `bound_ci()` repeats a short search in each resample, so few or no resamples are lost at a limit
  set by the data. The bootstrap resamples the cell counts and takes seconds.
* With the new search, `n_grid` does not affect the bounds. It sets the size of the sample that shows how much of the
  region the data contradict.

## Fixed

* **BCa intervals.** They no longer stop with an error when all or none of the bootstrap estimates are
  below the bound.
* **One undefined effect.** When only one of the two effects can be computed, the bootstrap and `sensitivity_plot()` still
  give the other.

# medrobust 0.5.0 (2026-12-26)

## Results that change

Rerun an analysis made with 0.4.4 or earlier if it used any of these:

| You used | What was wrong |
|---|---|
| `bound_ci()` on a mediator fit without `misclassified_variable` | The interval came from the exposure method |
| `bound_ci()` or `ci_method = "analytic"` on data with missing confounder values | The interval was `NA` or too narrow |
| `bound_ci()` with logical variables and a misclassified exposure | The interval was no wider than the bounds |
| `check_compatibility()` with a factor as the exposure, mediator or outcome | Cells were left untested, and the verdict could be wrong |
| A confounder with many values or small groups | The region was reported as falsified, or parameter values as compatible, without a test |
| The naive estimates | They did not measure the same effects as the bounds |
| `grid_method = "sobol"`, or `"auto"` when it chose that search | Large parts of the region were never searched |
| `power_analysis()` | Its "power" was not power |
| A model variable called `s`, `a`, `m`, `y`, `n`, `prob` or `stratum_id` | The result could be wrong |
| `stratify_by` with a variable that has missing values | Those rows were left out |

In all other cases, bounds that 0.4.4 gave are unchanged.

Code may need a change too:

* `check_compatibility()` can return `NA`.
* In the result of `power_analysis()`, the column `power` is now `excludes_null`, and
  `@target_power` and `@recommended_n_power` are gone.
* `bound_ci()` stops when an argument or the data do not match the fit.

* **Intervals for a misclassified mediator.** `bound_ci()` takes `misclassified_variable`
  and `confounders` from the fitted object, and both can be omitted. Omitting
  `misclassified_variable` used to select the exposure method, also for a mediator fit, so
  the standard errors and the interval were wrong without a message. A value that
  contradicts the fit is now an error. Intervals from `bound_ne(ci_method = "analytic")`
  were not affected.
* **Intervals with missing values.** `bound_ci()` removes rows with missing values, as
  `bound_ne()` does. A missing confounder value made the interval `NA` or too narrow, also
  with `ci_method = "analytic"`. It stops when the data or the column names do not match
  the fit.
* **Factors and logical values.** A 0/1 exposure, mediator or outcome may be stored as a
  factor or logical (#72). Two results were wrong without a message:
  `check_compatibility()` left cells untested when a
  variable was a factor, and could then reject compatible parameter sets or accept
  contradicted ones, and `bound_ci()` gave standard errors of 0 for logical variables under exposure
  misclassification, so its interval was the bounds. `bound_ne()` gave `NA` bounds or an
  unclear error for factors. `check_compatibility()` and `bound_ci()` now stop when a
  variable has values other than 0 and 1.
* **Cells with too few rows.** Cells with too few rows are now reported as untested (#35).
  Confounders are matched on their exact values, so a continuous confounder leaves almost
  no cell with the required 5 rows. `bound_ne()` then reported the whole sensitivity
  region as falsified, and `check_compatibility()` returned `TRUE`, although neither had
  tested the data. Now:
    * `bound_ne()` checks the cells first. If any is too small it warns, names the
      cells, and returns `NA` bounds with `reason = "insufficient_stratum_support"`,
      `n_evaluated = 0` and `falsified_proportion = NA` (it was 1).
    * `check_compatibility()` returns `TRUE` only when every cell was tested. With no
      violation but untested cells it returns `NA` and warns, so `if (x@compatible)`
      needs `isTRUE()`. `@n_untested_cells` counts them.
    * `bound_ci()`, the printed output, `falsification_summary()`,
      `sensitivity_plot()` and `test_multiple_hypotheses()` (new column
      `n_untested`) say so too.
    * The new argument `min_cell_size = 5` of both functions sets the limit.
  `?bound_ne` now explains how to group continuous confounders. Bounds computed from
  data with enough rows in every cell are unchanged.
* **Naive estimates.** Those of `bound_ne()` now measure the same effects as the bounds
  (#70). They are computed by g-computation on the requested scale, with an
  exposure-by-mediator interaction in the outcome model. Without misclassification they
  agree with the bounds; with confounders only about, because the naive models add the
  confounder effects and the bounds use strata. The naive NIE was the exponentiated
  product of two logistic coefficients, which is not an indirect effect for a binary
  mediator: in data without misclassification it was 2.76 where the true odds ratio is
  1.27. On the RR scale odds ratios were returned, and on the RD scale log-odds; both came
  with a warning, which is gone. The bounds are unchanged.
* **The `"sobol"` search.** `grid_method = "sobol"` now reaches the whole sensitivity
  region. It used the bases 3, 4, 5 and 6, which have common factors, so its columns were
  linked and large parts of the region were never searched at any `n_grid`. It now uses 2,
  3, 5 and 7. This changes the bounds of `"sobol"`, and of `"auto"` when it selects that
  search.
* **Power.** `power_analysis()` no longer reports "power". It counted samples whose
  estimated bounds exclude 1, without a confidence interval, so the number was high even
  when the true effect was 1, and `alpha` was never used.
    * The column `power` of the result is now `excludes_null`, and the new column
      `n_usable` counts the simulated samples that gave bounds.
    * The recommended sample size for a target power is gone, with the
      properties `@target_power` and `@recommended_n_power`.
    * `alpha` and `target_power` are deprecated: they have no effect and give a warning.
    * The default `sample_sizes` is `seq(500, 2500, by = 500)`. At 100 and 200, part
      of the old default, many samples can have a cell with too few rows, above all when the
      exposure is misclassified.
    * A sample size without any usable sample no longer turns the sample size for
      `target_width` into `NA`.
* **Column names.** Columns called `s`, `a`, `m`, `y`, `n`, `prob` or `stratum_id`, names the
  code also uses internally, no longer affect the result. Before, for example, a
  confounder or other model variable called `a` gave bounds of 1 under mediator
  misclassification.

## Known limitations

These are not new. This version only reports the lost resamples.

* **The default search can give bounds that are too narrow.** `"lhs"` samples the
  sensitivity region and never tries its edges, where the lowest and highest effects often
  lie. Compare it with `grid_method = "regular"` and report the wider limits.
* **The regular grid can miss a limit set by the data.** It covers the edges of the
  region. The data can contradict part of the region, though, and that limit usually falls
  between two grid values. For a misclassified mediator, the lowest specificity the data
  allow at outcome `y` is 1 minus the smallest share recorded as 1 among the exposure and
  confounder groups with that outcome. A larger `n_grid` comes closer to it.
* **Intervals are less reliable at such a limit.** `bound_ci()` keeps the error rates
  behind each bound fixed while it resamples. If the bound lies where the data set the
  limit, many resamples, sometimes more than half, contradict those error rates and are
  left out. The standard error then describes only the rest and can be inaccurate.
  `n_used_lower` and `n_used_upper` show how many were used, and a warning appears when
  more than 10% are lost.

## New messages

* `bound_ci()` returns the number of resamples behind each endpoint (`n_used_lower` and
  `n_used_upper`) and warns when more than 10% could not be used (part of #31). Resamples that
  falsify the parameter set of a bound were dropped without a message. The warning
  also appears for `bound_ne(ci_method = "analytic")`, which now says so too if the
  intervals cannot be computed.
* `bound_ne()` warns that `cache`, `cache_dir` and `stratify_by` have no effect. They never
  did, except that `stratify_by` removed the rows in which that variable was missing;
  it no longer does.
* `sensitivity_plot()` stops for `plot_type = "heatmap"` and `"contour"`, which gave an empty
  plot, and for more than one `param`. It warns that `color_scheme` and extra
  arguments have no effect.
* `simulate_dm_data()` warns about parameter names it does not use, such as `p_A`.

## Bug fixes

* `simulate_dm_data()` gave `NaN` true effects when `confounder_params` named only some of
  its elements. The others now get their documented defaults there too.
* The figure of `falsification_summary()` keeps room for its panels at ordinary sizes; the
  four parameter panels had no height. Its subtitle explains the white and gray tiles.
* `plot()` of a `power_analysis()` result no longer prints a `TableGrob` block, and its
  labels are no longer cut off.
* The progress message of `bound_ne()` gives the number of parameter sets the search
  evaluates. It printed `n_grid^4` for every search.
* `sensitivity_plot()` now draws the naive estimates, and `summary()` of a
  `bound_ne()` result prints them (#66). Both looked them up under the wrong
  names, so the lines and the numbers were left out without a message.
* `sensitivity_plot()` now draws a band with a width for the searches that use
  each parameter value once: `"lhs"` (the default) and `"sobol"` (#67). It drew a
  jagged line of zero width, because it took the lowest and highest effect at each
  exact value. It now groups neighboring values, at most 20 groups, and the
  caption says so. Plots of a `"regular"` or `"adaptive"` search are unchanged.
* `falsification_summary()` ranks no parameters when all have the same mean rate, as
  they do for the default search with the default number of bins. A parameter is no longer listed as
  both most and least constrained.
* S7 property access now works under the declared R 4.1 minimum.

## Documentation

* The methods paper is cited as a manuscript in preparation, for bounds with a
  misclassified mediator. `citation()`, the README and the help pages gave a 2025
  journal article that does not exist. The DOI of Imbens and Manski (2004) in
  `DESCRIPTION` pointed to another paper, as did three references for `heals_data`.
* `?bound_ne` now states the default sensitivity region, the data requirements, the
  definitions of the effects and the assumptions. `?simulate_dm_data` says that
  `baseline_M` and `baseline_Y` are log-odds, not probabilities. `?heals_data` gives
  the effects the data show and says that they are not suited to bounds.
* Return values are described as S7 objects with their actual properties. The
  bootstrap functions, `extract_falsified_region()` and the plot and summary methods
  have examples, and internal functions no longer have help pages.
* The Getting started article is rewritten and takes one simulated study from data to a
  reported result. Two articles are new: how to choose a sensitivity region and report
  the result, and what to do about `NA` bounds and warnings. A reference card is new too.
* The Methodology and Identification mathematics articles are now one page. It adds the
  effects on each scale, the assumptions about the error, the rule that decides which
  error rates the data contradict, and the step from exposure probabilities to effects.
* The grid search article and `?bound_ne` no longer advise rerunning `"lhs"` with a larger
  `n_grid` as the check. It can agree with itself while the bounds are far too narrow; compare
  it with a search that covers the edges.
* The articles on the HEALS data and on the S7 classes are removed from the website. The
  code that generates `heals_data` is in `data-raw/`.
* The two worked examples use a second search that covers the edges of the sensitivity
  region and say how many resamples the intervals rest on. In the gestational hypertension
  example, and in `?gesthtn`, the sensitivity now starts at 0.30 instead of 0.50, because the
  validation study it cites found 33.5% at one of its two sites. The direct effect is then no
  longer above 1 in the whole region.
* The website now has two parts: the released version at
  <https://data-wise.github.io/medrobust/> and the development version under
  [/dev/](https://data-wise.github.io/medrobust/dev/). Development functions used to
  be shown under the released version number.
* The `grid_method` and `use_adaptive_grid` help in `?bound_ne` now describes what
  each search does. The bounds are an inner approximation that tends to widen as
  `n_grid` grows, for every method including `"regular"`. `"lhs"` (the default)
  evaluates `ceiling(n_grid^2)` points (2,500 at the default `n_grid = 50`) and no
  corners, so with few points it can report much narrower bounds; `"adaptive"` never
  evaluates fewer points than `"regular"`; `"sobol"`
  is a Halton-type sequence, not a Sobol' sequence; `"binary"` does no binary search
  and ignores `n_grid`; and on the exposure path `"auto"` runs `"adaptive"` by
  default. Only the regular grid uses `parallel = TRUE`.

# medrobust 0.4.4 (2026-09-25)

## Bug fixes

* `grid_method = "adaptive"` refined around the compatible coarse points by
  widening Sn0/Sp0 by 10% and clamping only to [0, 1], so it evaluated values
  outside the user's sensitivity region (for example Sn0 = 1 in a region that
  stops at 0.99) and let them into the bounds. The refinement now stays inside
  the region, which can change the reported bounds.
* `falsification_summary()` computed each bin's falsification rate by spreading
  `n_evaluated` evenly over the bins and clipping the result to [0, 1], so bins
  the search never visited showed as 100% falsified, and a fit with points
  outside the region failed with "some 'x' not counted". Rates are now the share
  of the parameter sets evaluated in each bin that the data falsified (from
  `evaluated_sets`), with `NA` for empty bins; the per-bin counts are returned
  as `n_evaluated` and `n_compatible`. Sets on a range's upper edge are no
  longer dropped from the joint grid.
* With `bootstrap_method = "bca"`, the bias correction `z0` and acceleration
  were computed but never stored: `bound_ne()`'s `bootstrap_results` always had
  `z0 = NULL` and `acceleration = NULL`. They are now kept. When every bootstrap
  replicate fails, BCa now returns `NA` intervals without running the jackknife
  (it spent the time and returned `NaN`), and a single surviving replicate no
  longer collapses the replicate matrix to a vector.

# medrobust 0.4.3 (2026-09-25)

## Bug fixes

* Bootstrap confidence intervals from `bound_ne(bootstrap = TRUE)` had zero
  width. The Latin hypercube search called `set.seed(42)` on the global
  random-number stream, so every bootstrap replicate drew the same resample.
  The search still uses a fixed design, but now restores the caller's RNG state,
  so `bound_ne()` no longer resets the random stream in your session.
* `compute_bound_se()`, `bootstrap_width_summary()` and
  `plot_bootstrap_distribution()` failed on the bootstrap results stored by
  `bound_ne()` (an S7 object). They now accept it, as well as the list from
  `compute_bootstrap_ci()`.
* `extract_falsified_region()` returned wrong sets under the default Latin
  hypercube search: it compared the compatible sets against a rebuilt regular
  grid they never lay on. `bound_ne()` now records every evaluated parameter set
  with its verdict (new `evaluated_sets` property), and
  `extract_falsified_region()` returns the ones the data falsified.
* With `grid_method = "auto"` on the mediator path, a region whose 16 corners
  were all compatible was reported as infeasible (`NA` bounds). It now falls
  back to the regular grid, as the exposure path already did.
* `test_multiple_hypotheses()` failed on an unnamed `psi_list`; unnamed entries
  are now labeled `H1`, `H2`, ....
* With `grid_method = "auto"` or `"binary"`, the 16 corners of the sensitivity
  region that the search probes first were evaluated and then discarded, so a
  compatible corner never entered the bounds. They now do. On the mediator path
  this can widen the reported bounds (in one test, the NIE lower bound moved
  from 1.124 to 1.098); the old bounds were too narrow.
* `n_evaluated`, and hence `falsified_proportion`, were estimates for the
  advanced search methods, and badly wrong on the mediator path: `"adaptive"`
  reported about 5.3 million evaluations for 10,081 (falsified proportion 0.998
  instead of 0.153), and `"binary"` and `"auto"` reported a falsified proportion
  of 0. Both are now counted from the recorded evaluations, on both paths.

## Documentation

* Help pages written with Markdown syntax (backticks, `[fn()]` links, `*emphasis*`)
  showed it literally, because roxygen Markdown is off in this package. They now
  use Rd markup. The `bound_ne()` references no longer contain the placeholder
  "[Author] (2025)".
* Examples added to the help pages of `bound_ci()`, `sensitivity_region()`,
  `as_sensitivity_region()`, `format_effect()`, `extract_bounds()`,
  `test_multiple_hypotheses()` and `new_falsification_summary()`.

# medrobust 0.4.2 (2026-09-24)

## Documentation

* The help pages for `gesthtn`, `nhanes_pa` and `heals_data` no longer call
  `vignette()`: the articles are published only on the package website, so
  those calls failed in an installed package. They now link to the website
  articles.

# medrobust 0.4.1 (2026-09-23)

## Bug fixes

* `check_compatibility()` can now report an incompatible result. Every
  `compatible = FALSE` verdict, and every call with `return_details = FALSE`,
  used to abort in the `compatibility_test` validator, because
  `implied_probabilities` and `stratum_details` were set to `NULL` but typed as
  lists. Both properties now accept a list or `NULL`, matching their declared
  `NULL` default (#34).
* `test_multiple_hypotheses()` read the `compatibility_test` result with `$`
  instead of `@`; it now returns its data frame of verdicts.
* `check_compatibility()` now tests the two mediator-path gamma constraints.
  Both gammas were computed with a numerator summed over the outcome, which
  equals the denominator, so they were identically 1: only `pi_a` was ever
  checked, and `implied_probabilities` reported `gamma_a0 = gamma_a1 = 1` for
  every compatible stratum with `pi_a` away from 0 and 1. A `psi` that
  `bound_ne()` rejects could therefore be reported compatible. The cut-off
  below which a gamma is treated as undefined is now fixed at 1e-6, as in
  `bound_ne()`, instead of following `tolerance`, so `tolerance = 0` no longer
  fails the check with a spurious "Matrix inversion failed" and a large
  `tolerance` no longer skips it (#39).

## Documentation

* `?as.data.frame.medrobust_bounds` now documents the columns
  `as.data.frame()` actually returns (including `NIE_width`/`NDE_width` and
  the bootstrap interval columns). It previously described an unused legacy
  method with an `n` column that was never produced.
* The README Quick Start ran against a dataset that does not ship
  (`arsenic_synthetic`); it now uses the maintained `bound_ne()` example, and
  the README links the website articles instead of `vignette()` calls
  (articles are published on the pkgdown site, not installed as vignettes).

# medrobust 0.4.0 (2026-06-15)

## New features

* New example dataset `nhanes_pa`: the exposure-side mirror of `gesthtn` — a
  pooled public-domain NHANES 2015–2018 sample (N = 9,906) illustrating
  partial-identification bounds when the **exposure** is differentially
  misclassified (self-reported physical inactivity) while the mediator
  (laboratory-measured hs-CRP) is error-free. The headline finding mirrors
  `gesthtn` from the other side: the natural direct effect is robust to mild
  differential reporting but its Imbens–Manski interval covers the null once
  reporting accuracy is allowed to depend strongly on the outcome. See
  `?nhanes_pa` and the
  [article](https://data-wise.github.io/medrobust/articles/nhanes_pa-bounds.html).

# medrobust 0.3.0 (2026-06-14)

## New features

* New example dataset `gesthtn`: a 5,000-row public-domain sample (NCHS Natality
  2021) illustrating partial-identification bounds for a differentially
  misclassified binary mediator (gestational hypertension on the birth
  certificate). See `?gesthtn` and the
  [article](https://data-wise.github.io/medrobust/articles/gesthtn-bounds.html).

## Robustness

* `bound_ne()` now **degrades gracefully** when no compatible parameter sets are
  found under severe misclassification. Instead of aborting with an error, it
  returns a `medrobust_bounds` object with `NA` bounds and a machine-readable
  `@reason` (`"infeasible_no_compatible_sets"`), and signals a
  `medrobust_infeasible` condition that callers (e.g. simulations) can capture —
  so an infeasible replicate is recorded rather than lost.
* New `@reason` property on `medrobust_bounds`; `print()` shows an infeasible
  banner when applicable.
* `bound_ci()` (analytic Imbens–Manski CIs) no longer returns **silent** `NA`
  endpoints: a non-finite endpoint standard error (too few feasible bootstrap
  resamples) now yields documented `NA` CI endpoints with a per-effect reason,
  and `.imbens_manski_ci()` is NA-safe. Confidence intervals for feasible inputs
  are unchanged.

# medrobust 0.2.1 (2026-06-12)

CRAN-preparation release (documentation only; no change to computed results).

* `DESCRIPTION`: explained the `BCa` acronym and added method references in the
  `authors (year) <doi:...>` / `<ISBN:...>` form (Manski, 2003; Imbens & Manski, 2004).
* Added `\value` documentation to all exported S7 classes (`medrobust_bounds`,
  `bootstrap_results`, `compatibility_test`, `power_analysis_result`, `simulated_dm_data`).
* Replaced `\dontrun{}` with `\donttest{}` for runnable examples and rewrote the example
  code so each executes against small simulated data; the computationally intensive
  `power_analysis()` example remains in `\dontrun{}`. Removed an example that wrote a file
  to the working directory.

# medrobust 0.2.0 (2026-06-12)

This release fixes three correctness bugs in the differential-misclassification bounds and
adds confidence intervals for the partial-identification bounds.

## New features (2026-06-12)

* **`bound_ci()` — confidence intervals for the partial-identification bounds.** The raw
  estimated bound `[L̂, Û]` is consistent but is not a confidence set; when the identified
  set is narrow relative to endpoint sampling uncertainty it under-covers the true effect at
  small samples (e.g. exposure NDE coverage ~0.09 at n=500). `bound_ci()` applies the
  Imbens & Manski (2004) construction, widening the endpoints by standard errors obtained by
  re-evaluating the effect at the fixed optimal sensitivity parameter on resampled data (no
  grid search per replicate). This restores approximately nominal coverage at small n
  (exposure NDE 0.09→0.95, NIE 0.12→0.93; mediator NDE 0.19→0.96, NIE 0.39→0.99 at n=500),
  for both the exposure and mediator paths. See the *Identification Mathematics* vignette.

## Bug fixes (2026-06-11)

* **(critical) `bound_ne()` mediator solve mis-specified.** The 3×3 linear system in
  `bound_ne_mediator.R` built the `P01` (Y=0) equation with the Y=1 parameterization,
  biasing recovery of the true conditional probabilities and therefore the NDE/NIE bounds
  (NDE overstated, NIE understated, by ~0.05–0.12 on the OR scale; worst under strong
  differential error). Replaced with two per-outcome 2×2 systems (manuscript §4.2), each
  solvable iff `Sn_y + Sp_y ≠ 1`. The exposure path (`bound_ne_exposure.R`) was audited and
  found CORRECT (closed-form 2×2 matrix inverse; verified to ~1e-16) — not affected.
* **`simulate_dm_data()` true effects.** `compute_true_effects()` computed natural effects by
  plugging E[M] (and mean-C) into the nonlinear outcome model rather than averaging the
  outcome over the mediator and confounder distributions (g-computation). This biased the
  simulation ground truth (`NDE_OR` ~1.500 vs the correct ~1.480). Corrected to Monte-Carlo
  g-computation over the empirical confounder distribution; affects the simulator's
  `@true_effects` only (the bounds themselves already targeted the correct estimand).
* **`odds_to_prob()` boundary.** Perfect classification (`sn = 1` or `sp = 1`) produced
  infinite odds and a downstream `NaN`; the helper now maps infinite odds to probability 1,
  so no-misclassification settings (e.g. `sn0 = sp0 = 1`) work correctly.
* Added regression tests: exact-population recovery at the true Ψ (non-differential and
  differential), agreement of `@true_effects` with an independent potential-outcome oracle,
  and bound-contains-truth on large-n simulated data.
* Added the *Identification Mathematics* vignette documenting the estimand, the mediator
  two-2×2 identification, the exposure closed form, and the finite-sample convergence
  evidence.

## Bug fixes (exposure NIE, 2026-06-11)

* **(critical) Exposure (A\*) NIE bound was incorrect — fixed.** With
  `misclassified_variable = "exposure"`, the NIE bound did not contain the true NIE even at the
  population limit with the true Ψ in-region (true 1.199 vs bound [0.980, 0.991]); the NDE bound
  was fine. Root cause: `bound_ne_exposure.R` recovers the **conditional** `P(A=a | M,Y,C)`, but
  the downstream g-computation (`compute_effects_from_joint_probs`) consumed those values as the
  **joint** `P(A,M,Y | C)`, dropping the observed `P(M,Y | C)` weight. That made the mediator
  marginal effectively uniform, collapsing `P(M|A=1)` and `P(M|A=0)` toward the same shape and
  driving NIE toward the null while leaving NDE (which fixes the mediator distribution at M(0))
  intact. Fix: multiply the recovered conditional by the observed `P(M=m, Y=y | C)` (M and Y are
  not misclassified in the exposure scenario) to form the joint. The exposure *solve*
  (class-probability inverse) was already correct; only the NIE *assembly* was wrong. Point test
  now recovers NDE 1.480 / NIE 1.199 within 0.01; mediator path unaffected.

## Ecosystem Notes

* Part of the mediationverse ecosystem for mediation analysis
* Optionally integrates with medfit for naive estimates
* See the [ecosystem overview](https://data-wise.github.io/mediationverse/articles/ecosystem.html)

---

# medrobust 0.1.0 (2025-06-01)

## Initial Release (2025-Q2)

### Major Features

* `bound_ne()`: Main function for computing partial identification bounds for Natural Direct Effects (NDE) and Natural Indirect Effects (NIE)
* Support for both exposure misclassification and mediator misclassification
* Data-driven falsification via testable implications
* `check_compatibility()`: Test specific misclassification parameters against observed data
* `sensitivity_plot()`: Publication-quality sensitivity analysis visualizations
* `falsification_summary()`: Diagnostic summaries of falsified parameter regions
* `simulate_dm_data()`: Generate synthetic data with differential misclassification
* `extract_bounds()`: Extract bounds at specific parameter values
* `compare_bounds()`: Compare bounds across multiple analyses
* Bootstrap confidence intervals for bounds

### Documentation

* Comprehensive package documentation with roxygen2
* Getting started vignette
* S3 methods for clean output: `print.medrobust_bounds()` and `summary.medrobust_bounds()`

### Testing

* Basic unit tests with testthat
* Input validation for all main functions

### Notes

* This is the initial development version
