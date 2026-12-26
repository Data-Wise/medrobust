# CLAUDE.md for medrobust Package

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## 📦 STATUS — v0.4.4 released (2026-09-25), CRAN-submit-ready

> ⏸ **CRAN submission ON HOLD** until the associated manuscript is submitted (see `.STATUS` `blocked:`).

`main` = tag `v0.4.4` (release PR #53, merge `6ef7b0e`). 0.4.4 supersedes 0.4.3: `grid_method = "adaptive"`
could evaluate values outside the sensitivity region (#51, changes adaptive bounds), and BCa bootstrap
results lost `z0`/`acceleration` (#52). 0.4.3 fixed zero-width bootstrap CIs (#47) and evaluation counts (#48).
Pre-submit checks on the `v0.4.4` tag done 2026-09-25 (local tarball, win-builder ×3, r-hub): new-submission
NOTE only; r-hub `macos-arm64` R-devel not run (r-hub setup, no R 4.7 arm64 repo). All in `cran-comments.md`,
which is on `main` (#54, docs-only), so `devtools::submit_cran()` from `main` is the next step once the hold lifts.
`dev` (0.4.4.9000) is ahead of `main` with code fixes and docs for 0.5.0; see `NEWS.md`.
Acceptance unblocks **medsim**.
Authoritative state lives in `.STATUS`.

---

## Verified invariants — do not regress

The identification math is verified exact against oracles in `dev-diagnostics/` (population
recovery to 5e-17; target NDE_OR 1.48025 / NIE_OR 1.19940). Keep these properties when editing:

- **Mediator solve** (`R/bound_ne_mediator.R`): two per-Y-stratum 2×2 systems, each solvable iff
  `Sn_y + Sp_y != 1`. The Y=0 row uses `(1-pi)*(1-g0)`, not the Y=1 form `(1-pi)*g0`.
- **Exposure solve** (`R/bound_ne_exposure.R`) returns the *conditional* `P(A=a | M,Y,C)`.
  `evaluate_param_set()` must multiply it by the observed `P(M=m, Y=y | C)` to form the joint
  before `compute_effects_from_joint_probs()`; skipping that weight drives the NIE to the null
  while the NDE still looks right.
- **`compute_effects_from_params()`** and **`compute_true_effects()`** use Monte-Carlo
  g-computation over the empirical confounder distribution; both reproduce the oracle.
- **`odds_to_prob()`** maps infinite odds to probability 1, so `sn = 1` / `sp = 1` is valid.

Regression tests: `test-recovery*.R`, `test-true-effects.R`, `test-bound-contains-truth*.R`.

---

## About This Package

**medrobust** provides tools for conducting sensitivity analysis for causal mediation effects when the exposure or mediator is measured with **differential misclassification**. It derives partial identification bounds that remain valid without requiring validation data.

### Core Mission

Enable robust causal inference for mediation effects in the presence of differential misclassification, providing uncertainty bounds and falsification tests without gold-standard measurements.

### Key Features

- Partial identification bounds for Natural Direct/Indirect Effects (NDE/NIE)
- Data-driven falsification via testable implications
- Sensitivity analysis over user-specified parameter ranges
- Bootstrap inference (percentile and BCa methods)
- S7 OOP system for type safety

---

## Common Development Commands

```r
# Install dependencies and check package
remotes::install_deps(dependencies = TRUE)
rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")

# Development workflow
devtools::load_all()
devtools::document()
devtools::test()
```

---

## Coding Standards

### R Version and Style

- **Minimum R version**: 4.1.0 (native pipe `|>` support)
- **OOP Framework**: S7 (modern object system)
- **Style**: tidyverse style guide with native pipe
- **Namespacing**: call non-base functions as `package::function()`

### Naming Conventions

| Type | Convention | Examples |
|------|------------|----------|
| Functions | snake_case | `bound_ne()`, `check_compatibility()` |
| Internal | dot prefix for new helpers (most existing ones are unprefixed, marked `@keywords internal`) | `.imbens_manski_ci()`, `.endpoint_se()` |
| S7 Classes | snake_case | `medrobust_bounds`, `compatibility_test` |
| Properties | snake_case (effect bounds keep their `NIE_`/`NDE_` prefix) | `@NIE_lower`, `@n_compatible` |

### Code Organization

```
R/
├── s7-classes.R / s7-methods.R   # S7 classes; print/summary/plot/as.data.frame/as.list methods
├── bound_ne.R                    # bound_ne() dispatch
├── bound_ne_exposure.R           # exposure (A*) solve + bounds
├── bound_ne_mediator.R           # mediator (M*) solve + bounds
├── bound_ci.R, bootstrap.R       # Imbens–Manski and bootstrap CIs
├── check_compatibility.R         # falsification tests
├── falsification_summary.R, power_analysis.R
├── utilities_helpers.R           # compute_effects_from_params(), joint-prob effects
├── simulate_dm_data.R, simulation.R
├── data.R, gesthtn.R, nhanes_pa.R  # dataset docs
├── visualization.R
└── zzz.R                         # S7::methods_register() at load
```

**S7 + base generics:** S7 objects carry the class `medrobust::<name>`, so a `NAMESPACE` `S3method(generic, <bare name>)` never dispatches. Define methods only with `method(generic, Class)` in `s7-methods.R` (registered at load by `S7::methods_register()` in `zzz.R`); document them with a standalone `@name generic.class` block on `NULL`, in Rd syntax, with no `\usage`.

---

## Code Architecture

### S7 Classes

All defined in `R/s7-classes.R` with `package = "medrobust"`, so their S3 class is
`medrobust::<name>` (see the S7 + base generics note above). Names are snake_case.

| Class | Purpose | Key properties |
|-------|---------|----------------|
| `medrobust_bounds` | Partial-ID bounds from `bound_ne()` | `NIE_lower`/`NIE_upper`, `NDE_lower`/`NDE_upper`, `compatible_sets`, `n_compatible`, `falsified_proportion`, `analytic_ci`, `bootstrap_results`, `reason` |
| `compatibility_test` | One falsification test from `check_compatibility()` | `compatible`, `psi`, `n_constraints_*`, `violated_constraints`, `implied_probabilities`, `stratum_details`, `reason` |
| `sensitivity_region` | Parameter ranges (`sensitivity_region()`) | `sn0_range`, `sp0_range`, `psi_sn_range`, `psi_sp_range` |
| `bootstrap_results` | Bootstrap CIs for bound endpoints | CI vectors, `method`, `n_reps` |
| `falsification_summary` | Summary over a parameter grid | — |
| `simulated_dm_data` | Output of `simulate_dm_data()` | `observed`, `true_effects`, … |
| `power_analysis_result` | Falsification power analysis | — |

### Core Functions

| Function | Purpose | Returns |
|----------|---------|---------|
| `bound_ne()` | Compute bounds | `medrobust_bounds` |
| `bound_ci()` | Imbens–Manski CIs for bounds | list |
| `check_compatibility()` | Falsification test | `compatibility_test` |
| `sensitivity_plot()` | Visualization | ggplot2 plot |
| `simulate_dm_data()` | Data generation | `simulated_dm_data` (data in `@observed`) |

### Misclassification Framework

**Two Scenarios:**
1. **Exposure misclassification**: A* = A + error, error depends on Y
2. **Mediator misclassification**: M* = M + error, error depends on Y

**Parameters:** sn0, sp0, psi_sn, psi_sp (sensitivity/specificity and odds ratios)

---

## Testing Strategy

### Coverage Targets

- **Target**: >85% overall, 100% for bounds computation
- Test bounds accuracy, falsification correctness, bootstrap reproducibility
- Test edge cases: empty sensitivity region, perfect classification

---

## Repository Infrastructure

- **Branches**: `main` (default, PR-only) ← `dev` (integration) ← `feature/*`/`fix/*` worktrees
- **Remote**: HTTPS via `gh auth setup-git`
- **CI**: `.github/workflows/R-CMD-check.yaml` on macOS, Ubuntu, Windows (release R); `--as-cran` except
  on Windows. `pkgdown.yaml` builds and deploys the site; `rhub.yaml` is manual (`workflow_dispatch`).
- **Branch protection on `main`**: PR required, no force-push, no deletions; required check `ubuntu-latest (release)` with strict up-to-date, so a release PR may need `gh pr update-branch`
- **Dependencies**: CRAN-only (S7, dplyr, ggplot2, stats, utils, rlang, parallel) — no `Remotes:` field needed
- **Quarto caches**: `.quarto/` is gitignored (local build cache, untracked 2026-09-23). `vignettes/articles/_freeze/` is tracked, but **the site build never uses it**: pkgdown renders the articles with `vignettes/` as the Quarto project root, so `vignettes/articles/_quarto.yml` (`freeze: auto`) and its `_freeze/` are ignored and every article re-executes on each deploy (verified 2026-09-26: `gesthtn-bounds` live CIs differed from its frozen ones with the source unchanged; the frozen introduction held pre-#47 zero-width CIs the live page never showed). Only a local `quarto render` from `vignettes/articles/` reads or writes `_freeze/`. So article code must be seeded (bootstrap CIs otherwise change every build) and fast enough to run in CI; refresh `_freeze/` when you render locally so it does not go stale.
- **Agent-instruction files**: `CLAUDE.md` (source of truth) and `AGENTS.md` (a short pointer to `CLAUDE.md` for Codex — keep it a pointer, never copy content into it) both live at the root. Each is excluded twice: `.Rbuildignore` (keeps it out of the CRAN tarball) and the *pre-build* step in `.github/workflows/pkgdown.yaml`, which deletes **every root `.md` except README/NEWS/LICENSE/cran-comments** from the CI checkout (pkgdown publishes every root `.md`; no config exclude exists). New root planning docs are therefore kept off the site automatically, but still need an `.Rbuildignore` pattern.
- **Articles are pkgdown-only** (`^vignettes$` in `.Rbuildignore`, no `VignetteBuilder`): never write `vignette("...")` in roxygen, examples, README or articles — it fails in an installed package. Link the site article (`https://data-wise.github.io/medrobust/articles/<name>.html`, `\url{}` in Rd) instead.
- **Two sites, one branch**: `pkgdown.yaml` publishes `main` at the site root and `dev` under `/dev/`, both on `gh-pages`. `scripts/build-site.R {root|dev}` builds one of them: it sets the pkgdown development mode, adds the development banner, and refuses a development version for the root. So `dev` must carry a `.9000` version between releases, and the version bump to a release happens on the way to `main`. Each deploy uses `clean: true` for its own part; the root deploy must keep `clean-exclude: /dev/`, or it deletes the development site. A workflow run uses the file of its own branch: `main` before 0.5.0 has the old workflow, which wipes `/dev/` when it runs.
- **After the build**, `scripts/build-site.R` writes each article's `description:` into the page head and alt text for the example plots of the help pages (pkgdown does neither). It stops when an article has no description or a help page has another number of example plots than listed in its `example_alt`. Give each article a fixed `date:`, changed only with its content.

---

## Ecosystem Coordination

medrobust is an **application package** in the mediationverse ecosystem.

### Central Planning

Ecosystem coordination managed in `~/projects/r-packages/mediation-planning/`:
- `ECOSYSTEM-COORDINATION.md` - Version matrix, release timeline
- `MONTHLY-CHECKLIST.md` - Health checks

### Related Packages

| Package | Repository | Purpose |
|---------|-----------|---------|
| medfit | https://github.com/data-wise/medfit | Foundation (optional naive estimates) |
| probmed | https://github.com/data-wise/probmed | P_med effect size |
| RMediation | https://github.com/data-wise/rmediation | Confidence intervals |
| medsim | https://github.com/data-wise/medsim | Simulation infrastructure |

### Integration with medfit (optional)

- Can use medfit for naive estimate computation
- Currently computes naive estimates independently
- Future: May use shared bootstrap infrastructure

---

## Key References

- Tofighi (2026): *A Semiparametric Bounding Framework for Causal Mediation Effects Under Differential Misclassification of the Mediator* (manuscript in preparation). Covers the mediator case only: do not cite it for exposure results; those are derived in the identification-math article
  - Manuscript source: `~/projects/research/measurement error/` (theory notes + `medrobust R package/` design notes)
- Manski (2003): Partial identification of probability distributions
- Carroll et al. (2006): Measurement error in nonlinear models

---

**Last Updated**: 2026-09-26 (history: `git log -- CLAUDE.md`; project state: `.STATUS`)
