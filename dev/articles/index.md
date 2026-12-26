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

- [Reference
  Card](https://data-wise.github.io/medrobust/dev/articles/refcard.md):

  One page: the calls, the arguments that matter, how to read the
  result, and the checks to make before reporting.

### Bounds

Sensitivity region and worked examples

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

### How it works

- [Method and Identification
  Mathematics](https://data-wise.github.io/medrobust/dev/articles/identification-math.md):

  The effects, the assumptions, how the true probabilities are recovered
  from misclassified data, which error rates the data can contradict,
  and how the bounds and intervals are built.

- [Grid Search: Which Parameter Sets Are
  Tried](https://data-wise.github.io/medrobust/dev/articles/grid-search-algorithms.md):

  How bound_ne() searches the sensitivity region: what each grid_method
  evaluates, how long it takes, and how to check that the bounds are
  wide enough.
