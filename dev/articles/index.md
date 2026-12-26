# Articles

### Start

- [Getting Started with
  medrobust](https://data-wise.github.io/medrobust/dev/articles/introduction.md):

  From a data frame to bounds you can report: prepare the data, choose a
  sensitivity region, compute the bounds, check the search, and read the
  result.

- [Troubleshooting: No Bounds, NA and
  Warnings](https://data-wise.github.io/medrobust/dev/articles/troubleshooting.md):

  What it means when all parameter sets are falsified, when nothing was
  tested, when a result is NA, or when resamples are lost, and what to
  do.

### Bounds

Sensitivity region, worked examples and test data

- [Choose a Sensitivity Region and Report the
  Result](https://data-wise.github.io/medrobust/dev/articles/sensitivity-region.md):

  How to turn published sensitivity and specificity into a sensitivity
  region, which direction the differential parameters take, and what to
  report.

- [Worked Example: A Misclassified Mediator (Gestational
  Hypertension)](https://data-wise.github.io/medrobust/dev/articles/gesthtn-bounds.md):

  Bounds on the direct and indirect effects of maternal age on preterm
  birth when gestational hypertension on the birth certificate is
  misclassified.

- [Worked Example: A Misclassified Exposure (Physical
  Inactivity)](https://data-wise.github.io/medrobust/dev/articles/nhanes_pa-bounds.md):

  Bounds on direct and indirect associations of self-reported inactivity
  with cardiovascular disease in NHANES, for increasing dependence of
  the reporting error on the outcome.

- [Synthetic HEALS Data: Ground Truth with Differential Measurement
  Error](https://data-wise.github.io/medrobust/dev/articles/heals-synthetic-data.md):

  A synthetic dataset with known differential measurement error, and how
  it was generated.

### How it works

- [Identification Mathematics: Recovering Latent Effects under
  Differential
  Misclassification](https://data-wise.github.io/medrobust/dev/articles/identification-math.md):

  How the latent probabilities, and from them the natural direct and
  indirect effects, are recovered when the exposure or mediator is
  misclassified.

- [Methodology: Partial Identification Under Differential
  Misclassification](https://data-wise.github.io/medrobust/dev/articles/methodology.md):

  Summary of the method: the misclassification model, the testable
  implications, the bounds and their confidence intervals.

- [Advanced Grid Search
  Algorithms](https://data-wise.github.io/medrobust/dev/articles/grid-search-algorithms.md):

  How bound_ne() searches the sensitivity region: what each grid_method
  evaluates, how long it takes, and how to check that the bounds have
  settled.

- [S7 Class Design and Usage in
  medrobust](https://data-wise.github.io/medrobust/dev/articles/s7-documentation.md):

  The S7 classes that medrobust functions return, their properties, and
  their methods.
