# medrobust: Robust Causal Mediation Analysis Under Differential Misclassification

<!-- badges: start -->
**Install and cite:**
[![r-universe version](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fdata-wise.r-universe.dev%2Fapi%2Fpackages%2Fmedrobust&query=%24.Version&label=r-universe&color=0b5d5e&labelColor=49465f)](https://data-wise.r-universe.dev/medrobust)
[![GitHub release](https://img.shields.io/github/v/release/Data-Wise/medrobust?label=GitHub&color=0b5d5e&labelColor=49465f)](https://github.com/Data-Wise/medrobust/releases/latest)
[![License](https://img.shields.io/badge/license-MIT-0b5d5e?labelColor=49465f)](https://github.com/Data-Wise/medrobust/blob/main/LICENSE)<br>
**Health:**
[![Lifecycle](https://img.shields.io/badge/lifecycle-stable-brightgreen)](https://lifecycle.r-lib.org/articles/stages.html)
[![Repo status](https://www.repostatus.org/badges/latest/active.svg)](https://www.repostatus.org/#active)
[![R-CMD-check](https://img.shields.io/github/actions/workflow/status/Data-Wise/medrobust/R-CMD-check.yaml?branch=main&label=R-CMD-check)](https://github.com/Data-Wise/medrobust/actions/workflows/R-CMD-check.yaml)
[![website](https://img.shields.io/github/actions/workflow/status/Data-Wise/medrobust/pkgdown.yaml?branch=main&label=website)](https://github.com/Data-Wise/medrobust/actions/workflows/pkgdown.yaml)
[![Commits since release](https://img.shields.io/github/commits-since/Data-Wise/medrobust/latest/dev?label=dev%20since%20release)](https://github.com/Data-Wise/medrobust/compare/main...dev)
<!-- badges: end -->

## Overview

The `medrobust` package provides tools for conducting sensitivity analysis for causal mediation effects when the exposure or mediator is measured with **differential misclassification** (e.g., recall bias, outcome-dependent measurement error).

Unlike existing measurement error correction methods that assume non-differential error or require validation data, `medrobust` derives **partial identification bounds** that remain valid without gold-standard measurements.

Two bundled datasets illustrate each scenario: `gesthtn` (mediator misclassification, gestational hypertension) and `nhanes_pa` (exposure misclassification, self-reported physical inactivity).

> **Where this fits.** In the mediationverse pipeline you *fit* a mediation model with
> [medfit](https://data-wise.github.io/medfit/), quantify effects with
> [probmed](https://data-wise.github.io/probmed/) /
> [RMediation](https://data-wise.github.io/rmediation/), and then use **medrobust** to
> stress-test those conclusions against differential misclassification — the
> "how fragile is my estimate?" step. The whole stack loads together via the
> [mediationverse](https://data-wise.github.io/mediationverse/) umbrella package.

## Key Features

- **Partial identification bounds** for Natural Direct Effects (NDE) and Natural Indirect Effects (NIE)
- **Data-driven falsification** via testable implications
- **Sensitivity analysis** over user-specified ranges of misclassification parameters
- **Diagnostic tools** and publication-quality visualizations
- **Bootstrap inference** for confidence intervals (percentile and BCa methods)
- **Synthetic data generation** for power analysis and methods research
- **Modern S7 OOP system** for type safety, automatic validation, and robust error checking

## Mediationverse Ecosystem

**medrobust** is part of the **mediationverse** ecosystem for mediation analysis in R:

| Package | Purpose | Role |
|---------|---------|------|
| [**medfit**](https://github.com/data-wise/medfit) | Model fitting, extraction, bootstrap | Foundation |
| [**probmed**](https://github.com/data-wise/probmed) | Probabilistic effect size (P_med) | Application |
| [**RMediation**](https://github.com/data-wise/rmediation) | Confidence intervals (DOP, MBCO) | Application |
| **medrobust** (this) | Sensitivity analysis | Application |
| [**medsim**](https://github.com/data-wise/medsim) | Simulation infrastructure | Support |

See the [ecosystem overview](https://data-wise.github.io/mediationverse/articles/ecosystem.html) for how the packages fit together.

## Installation

```r
install.packages(
  "medrobust",
  repos = c(
    "https://data-wise.r-universe.dev",
    "https://cloud.r-project.org"
  )
)
```

This installs the latest release from the [Data-Wise r-universe](https://data-wise.r-universe.dev/medrobust), which has
binaries for recent R versions on many systems; elsewhere R builds the package from source.

For the `dev` branch, with changes since that release, use [pak](https://pak.r-lib.org):

```r
pak::pak("Data-Wise/medrobust@dev")
```

For a fixed [release](https://github.com/Data-Wise/medrobust/releases), for example for a paper, put its tag after the `@`.

The `dev` branch is documented at <https://data-wise.github.io/medrobust/dev/>.

## Quick Start

```r
library(medrobust)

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
  ci_method = "analytic",
  ci_n_boot = 50   # fast demo; the default (200) gives more stable CI endpoints
)

# View results
print(bounds)
summary(bounds)
bounds@analytic_ci$NDE   # raw [L, U] plus Imbens-Manski confidence interval

# Visualize
sensitivity_plot(bounds, param = "psi_sn")
```

## Main Functions

| Function | Purpose |
|----------|---------|
| `sensitivity_region()` | Define the plausible range of the misclassification parameters |
| `bound_ne()` | Compute partial identification bounds for NDE and NIE |
| `bound_ci()` | Compute analytic Imbens–Manski confidence intervals for bounds |
| `check_compatibility()` | Test if specific misclassification parameters are compatible with data |
| `sensitivity_plot()` | Generate publication-quality sensitivity analysis plots |
| `falsification_summary()` | Summarize which regions of sensitivity space are falsified |
| `simulate_dm_data()` | Generate synthetic data with differential misclassification |
| `extract_bounds()` | Extract the compatible parameter sets from a bounds analysis |
| `compare_bounds()` | Compare bounds across multiple analyses |
| `power_analysis()` | Simulate the width of the bounds at several sample sizes |

## Example Output

Running the Quick Start above prints:

```
======================================================================
PARTIAL IDENTIFICATION BOUNDS
======================================================================

Effect Scale: OR
Misclassified Variable: mediator

----------------------------------------------------------------------
NATURAL INDIRECT EFFECT (NIE)
----------------------------------------------------------------------
  Lower Bound: 1.1316
  Upper Bound: 1.6310
  Width:       0.4993

----------------------------------------------------------------------
NATURAL DIRECT EFFECT (NDE)
----------------------------------------------------------------------
  Lower Bound: 1.1357
  Upper Bound: 1.6369
  Width:       0.5011

----------------------------------------------------------------------
SENSITIVITY ANALYSIS
----------------------------------------------------------------------
  The bounds come from a search of the edges. The counts describe a separate
  even sample of the region.
  Parameter sets sampled:   2500
  Compatible sets:          2500 (100.0%)
  Falsified sets:           0 (0.0%)

======================================================================
Use summary() for detailed diagnostics
======================================================================
```

and `bounds@analytic_ci$NDE` gives the raw bound with its Imbens–Manski
confidence interval:

```
       lower        upper     se_lower     se_upper     ci_lower     ci_upper
  1.13572351   1.63685853   0.07211406   0.09023612   1.01710652   1.78528365
n_used_lower n_used_upper
 50.00000000  50.00000000
```

## Documentation

Detailed documentation and tutorials are available:

```r
# View main function documentation
?bound_ne

# Browse all package documentation
help(package = "medrobust")
```

Long-form articles are published on the [package website](https://data-wise.github.io/medrobust/articles/) (they are not installed as vignettes):

- [Getting Started with medrobust](https://data-wise.github.io/medrobust/articles/introduction.html)
- [Choose a Sensitivity Region and Report the Result](https://data-wise.github.io/medrobust/articles/sensitivity-region.html)
- [Troubleshooting: No Bounds, NA and Warnings](https://data-wise.github.io/medrobust/articles/troubleshooting.html)
- [Reference Card](https://data-wise.github.io/medrobust/articles/refcard.html)
- [Method and Identification Mathematics](https://data-wise.github.io/medrobust/articles/identification-math.html)
- [Worked example: misclassified mediator (gestational hypertension)](https://data-wise.github.io/medrobust/articles/gesthtn-bounds.html)
- [Worked example: misclassified exposure (physical inactivity)](https://data-wise.github.io/medrobust/articles/nhanes_pa-bounds.html)

## Methodological Background

The package handles two scenarios:

1. **Mediator misclassification**: M is measured with error as M*, and the error depends on Y. The method is described in:

   > Tofighi, D. (2026). A Semiparametric Bounding Framework for Causal Mediation Effects Under Differential Misclassification of the Mediator. Manuscript in preparation.

2. **Exposure misclassification**: A is measured with error as A*, and the error depends on Y. The derivation is in the article [Method and Identification Mathematics](https://data-wise.github.io/medrobust/articles/identification-math.html).

In both, testable implications rule out misclassification parameters that the data contradict. The bounds are the lowest and highest effects over the remaining values that were evaluated.

## Use Cases

### Applied Research
- **Epidemiology**: Disease mechanisms with self-reported exposures
- **Social Sciences**: Mediation with survey data subject to reporting bias
- **Clinical Research**: Treatment mechanisms with imperfect diagnostics

### Methodological Research
- Simulation studies comparing measurement error correction methods
- Simulated bound width by sample size, for study planning
- Teaching causal inference concepts

## Citation

Please cite the package, and for bounds with a misclassified mediator also the manuscript:

```r
citation("medrobust")
```

```bibtex
@Manual{medrobust,
  title = {medrobust: Robust Causal Mediation Analysis Under
           Differential Misclassification},
  author = {Davood Tofighi},
  year = {2026},
  note = {R package version 0.5.0},
  url = {https://github.com/data-wise/medrobust},
}

@Unpublished{tofighi_bounding,
  title = {A Semiparametric Bounding Framework for Causal Mediation Effects
           Under Differential Misclassification of the Mediator},
  author = {Davood Tofighi},
  year = {2026},
  note = {Manuscript in preparation},
}
```

## Getting Help

- **Bug reports and feature requests**: [GitHub Issues](https://github.com/data-wise/medrobust/issues)
- **Questions**: Email dtofighi@gmail.com or use [Stack Overflow](https://stackoverflow.com/questions/tagged/r) with the tag `[r]`

## Contributing

Contributions are welcome! Please see the [contributing guide](https://data-wise.github.io/mediationverse/articles/contributing.html).

## License

This package is licensed under the MIT License. See the [license text](https://data-wise.github.io/medrobust/LICENSE-text.html).
