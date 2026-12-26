# Articles

### Start

- [Getting Started with
  medrobust](https://data-wise.github.io/medrobust/dev/articles/introduction.md):

  First steps with medrobust: simulate data, choose a sensitivity
  region, compute bounds on the natural effects, and read and plot the
  results.

### Bounds

Worked examples and test data

- [Worked example: bounds for a differentially misclassified mediator
  (gestational
  hypertension)](https://data-wise.github.io/medrobust/dev/articles/gesthtn-bounds.md):

  Worked example: bounds on direct and indirect effects when the
  mediator, gestational hypertension, is misclassified differently by
  preterm status.

- [Worked example: bounds for a differentially misclassified exposure
  (physical
  inactivity)](https://data-wise.github.io/medrobust/dev/articles/nhanes_pa-bounds.md):

  Worked example: bounds on direct and indirect effects when the
  exposure, self-reported physical inactivity in NHANES, is
  misclassified.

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
