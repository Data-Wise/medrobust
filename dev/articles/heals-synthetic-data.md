# Synthetic HEALS Data: Ground Truth with Differential Measurement Error

## Synthetic HEALS Data: Ground Truth with Differential Measurement Error

### Overview

The `medrobust` package provides tools for bounding causal mediation
effects when variables are mismeasured. To demonstrate these methods,
the package includes (or allows you to generate) a synthetic dataset
based on the **Health Effects of Arsenic Longitudinal Study (HEALS)**.

This vignette explains the logic, sources, and code used to generate
this dataset. The true exposure is included, so the effect of
differential recall on an estimate can be seen directly. The data are
not suited to bounds; see below.

### Data Logic and Sources

Because individual-level data from the original HEALS cohort are
protected, we reconstruct the data statistically. We use a “Hybrid”
approach that combines demographic profiles and effect sizes from three
key publications:

1.  **Demographics (Base Population):**

    - **Source:** [Ahsan et
      al. (2006)](https://doi.org/10.1038/sj.jea.7500449) - *Health
      Effects of Arsenic Longitudinal Study (HEALS): Description of a
      multidisciplinary epidemiologic investigation*.
    - **Logic:** We model a sub-cohort ($`N=450`$) that is relatively
      young (mean age $`\approx 43`$), lean (mean BMI $`\approx 19.7`$),
      and exhibits strong gender-stratified smoking patterns (common in
      men, rare in women).

2.  **The Mediator ($`M`$): Inflammation (sVCAM-1)**

    - **Source:** [Chen et
      al. (2007)](https://doi.org/10.1289/ehp.10277) - *Association
      between Arsenic Exposure from Drinking Water and Plasma Levels of
      Soluble Cell Adhesion Molecules*.
    - **Logic:** This study established a biological link where arsenic
      exposure increases soluble Vascular Cell Adhesion Molecule-1
      (sVCAM-1). We simulate a positive association ($`A_{true} \to M`$)
      corresponding to a partial mediation pathway.

3.  **The Outcome ($`Y`$): Cardiovascular Disease (CVD)**

    - **Source:** [Chen et
      al. (2011)](https://doi.org/10.1136/bmj.d2431) - *Arsenic exposure
      from drinking water and mortality from cardiovascular disease in
      Bangladesh: prospective cohort study*.
    - **Logic:** This study reported a hazard ratio of **1.92** for
      mortality from ischemic and other heart disease in the highest
      exposure group. We calibrate our “True” Natural Direct Effect
      (NDE) to a similar magnitude (OR about 1.7).

4.  **The Misclassification Mechanism (The Twist)**

    - **Logic:** In many occupational and environmental studies,
      exposure is self-reported. We simulate **Differential Measurement
      Error** where cases (individuals with CVD) are more likely to
      recall/report exposure than healthy controls (Recall Bias).
    - **Result:** This creates a dataset where the *observed* effect
      (naive NDE 4.82) is far larger than the *true* effect (1.69).

### Variable Dictionary

The generated dataset contains the following variables:

| Variable | Label | Definition | Role |
|:---|:---|:---|:---|
| `id` | Subject ID | Unique identifier (1 to $`N`$) | ID |
| `Y` | Outcome | Cardiovascular Disease (1 = Yes, 0 = No) | Outcome |
| `M` | Mediator | Elevated sVCAM-1 Inflammation (1 = High, 0 = Low) | Mediator |
| `A_star` | **Observed** Exposure | Self-reported High Arsenic Exposure (1 = Yes, 0 = No) | Exposure (Biased) |
| `A_true` | **True** Exposure | Actual High Arsenic Exposure (Unobserved in real studies) | Ground Truth |
| `age` | Age | Age in years (Mean ~42.8) | Confounder |
| `male` | Sex | Biological Sex (1 = Male, 0 = Female) | Confounder |
| `smoking` | Smoking Status | Ever Smoker (1 = Yes, 0 = No) | Confounder |
| `bmi` | Body Mass Index | $`kg/m^2`$ (Mean ~19.7) | Confounder |

### R Code for Data Generation

Users can reproduce the dataset using the following code. Note that we
set a fixed seed (`2025`) to ensure reproducibility.

``` r

library(dplyr)

generate_heals_data <- function(N = 450, seed = 2025) {
  set.seed(seed)

  # --- 1. Generate Covariates (Based on Ahsan et al. 2006) ---
  # Age: Mean 42.8, SD 10.3, bounded to realistic adult range
  age <- pmin(pmax(rnorm(N, mean = 42.8, sd = 10.3), 18), 75)

  # Sex: 42.5% Male
  male <- rbinom(N, 1, 0.425)

  # BMI: Lean population, Mean 19.7
  bmi <- rnorm(N, mean = 19.7, sd = 3.0)

  # Smoking: Strongly gender-stratified (60% of men, 1% of women)
  smoking <- numeric(N)
  smoking[male == 1] <- rbinom(sum(male), 1, 0.60)
  smoking[male == 0] <- rbinom(sum(1 - male), 1, 0.01)

  # --- 2. Generate TRUE Exposure (Unobserved Truth) ---
  # High Arsenic (>50 ug/L). Prevalence approx 40-50%.
  # Older men slightly more likely to use contaminated wells.
  logits_A_true <- -0.5 + 0.01 * age + 0.1 * male
  probs_A_true <- 1 / (1 + exp(-logits_A_true))
  A_true <- rbinom(N, 1, probs_A_true)

  # --- 3. Generate Mediator & Outcome (Biological Truth) ---
  # Mediator (M): Inflammation (sVCAM-1)
  # Linked to True Arsenic (Chen et al. 2007)
  logits_M <- -2.8 + 0.9 * A_true + 0.4 * smoking - 0.05 * bmi + 0.02 * age
  probs_M <- 1 / (1 + exp(-logits_M))
  M <- rbinom(N, 1, probs_M)

  # Outcome (Y): CVD
  # Linked to True Arsenic (Chen et al. 2011) and Mediator
  # True NDE target OR approx 1.68
  logits_Y <- -5.8 + 0.5 * A_true + 0.6 * M + 0.08 * age + 0.5 * smoking + 0.1 * male
  probs_Y <- 1 / (1 + exp(-logits_Y))
  Y <- rbinom(N, 1, probs_Y)

  # --- 4. Generate OBSERVED Exposure (Differential Misclassification) ---
  # Scenario: Severe Recall Bias
  # Cases (Y=1) have high sensitivity (0.90) but low specificity (0.55) (Over-reporting)
  # Controls (Y=0) have lower sensitivity (0.60) but high specificity (0.90)

  probs_A_star <- numeric(N)

  # Case Probabilities
  probs_A_star[Y == 1 & A_true == 1] <- 0.90       # Sensitivity (Cases)
  probs_A_star[Y == 1 & A_true == 0] <- 1 - 0.55   # 1 - Specificity (Cases)

  # Control Probabilities
  probs_A_star[Y == 0 & A_true == 1] <- 0.60       # Sensitivity (Controls)
  probs_A_star[Y == 0 & A_true == 0] <- 1 - 0.90   # 1 - Specificity (Controls)

  A_star <- rbinom(N, 1, probs_A_star)

  # --- 5. Assemble Dataset ---
  data <- data.frame(
    id = 1:N,
    Y = Y,
    M = M,
    A_star = A_star,
    A_true = A_true, # Keep for validation, drop for analysis
    age = age,
    male = male,
    smoking = smoking,
    bmi = bmi
  )

  return(data)
}

# Generate the data
heals_data <- generate_heals_data()
head(heals_data)
```

### Verifying the Bias

Before applying `medrobust`, we can verify the extent of the bias
introduced by the simulation.

``` r

# Naive Model (Using Observed A_star)
naive_mod <- glm(Y ~ A_star + M + age + male + smoking + bmi,
                 data = heals_data, family = binomial)
naive_nde <- exp(coef(naive_mod)["A_star"])

# True Model (Using Unobserved A_true)
true_mod <- glm(Y ~ A_true + M + age + male + smoking + bmi,
                data = heals_data, family = binomial)
true_nde <- exp(coef(true_mod)["A_true"])

cat(sprintf("True NDE (Hidden): %.2f\n", true_nde))
```

    True NDE (Hidden): 1.69

``` r

cat(sprintf("Naive NDE (Observed): %.2f\n", naive_nde))
```

    Naive NDE (Observed): 4.82

``` r

cat(sprintf("Bias Amplification: %.1f%%\n", 100 * (naive_nde - true_nde) / true_nde))
```

    Bias Amplification: 184.3%

**Expected Results:**

- **True NDE:** 1.69 (95% confidence interval 0.90 to 3.20)
- **Naive NDE:** 4.82, inflated by differential recall
- **Bias amplification:** about 184%

### Descriptive Statistics

Let’s examine the data characteristics:

``` r

# Summary statistics
summary(heals_data)
```

           id              Y                M               A_star
     Min.   :  1.0   Min.   :0.0000   Min.   :0.00000   Min.   :0.00
     1st Qu.:113.2   1st Qu.:0.0000   1st Qu.:0.00000   1st Qu.:0.00
     Median :225.5   Median :0.0000   Median :0.00000   Median :0.00
     Mean   :225.5   Mean   :0.1222   Mean   :0.09333   Mean   :0.36
     3rd Qu.:337.8   3rd Qu.:0.0000   3rd Qu.:0.00000   3rd Qu.:1.00
     Max.   :450.0   Max.   :1.0000   Max.   :1.00000   Max.   :1.00
         A_true            age             male           smoking
     Min.   :0.0000   Min.   :18.00   Min.   :0.0000   Min.   :0.0000
     1st Qu.:0.0000   1st Qu.:35.69   1st Qu.:0.0000   1st Qu.:0.0000
     Median :0.0000   Median :42.83   Median :0.0000   Median :0.0000
     Mean   :0.4844   Mean   :42.80   Mean   :0.4133   Mean   :0.2689
     3rd Qu.:1.0000   3rd Qu.:49.38   3rd Qu.:1.0000   3rd Qu.:1.0000
     Max.   :1.0000   Max.   :72.18   Max.   :1.0000   Max.   :1.0000
          bmi
     Min.   :10.88
     1st Qu.:17.58
     Median :19.68
     Mean   :19.60
     3rd Qu.:21.61
     Max.   :28.07  

``` r

# Cross-tabulation of exposure and outcome
table(heals_data$A_star, heals_data$Y, dnn = c("Observed Exposure", "CVD"))
```

                     CVD
    Observed Exposure   0   1
                    0 273  15
                    1 122  40

``` r

# Prevalence estimates
cat(sprintf("CVD Prevalence: %.1f%%\n", 100 * mean(heals_data$Y)))
```

    CVD Prevalence: 12.2%

``` r

cat(sprintf("Observed Arsenic Exposure: %.1f%%\n", 100 * mean(heals_data$A_star)))
```

    Observed Arsenic Exposure: 36.0%

``` r

cat(sprintf("True Arsenic Exposure: %.1f%%\n", 100 * mean(heals_data$A_true)))
```

    True Arsenic Exposure: 48.4%

``` r

cat(sprintf("Inflammation (sVCAM-1): %.1f%%\n", 100 * mean(heals_data$M)))
```

    Inflammation (sVCAM-1): 9.3%

### Not suited to bounds

These data are too small for
[`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).
With the confounders as supplied, some cells have fewer than the 5 rows
needed. Without confounders, parameter sets are compatible only when the
sensitivity in cases is almost exactly 1, because all cases with an
elevated mediator report exposure, and the bounds are then very wide.
For bounds with a misclassified exposure, see the [NHANES
example](https://data-wise.github.io/medrobust/dev/articles/nhanes_pa-bounds.md).

### Saving the Dataset

To include this dataset in the package, we save it as an `.rda` file:

``` r

# Save the dataset for package use
# Note: In package development, this would be saved to data/heals_data.rda
# usethis::use_data(heals_data, overwrite = TRUE)

# For manual saving:
save(heals_data, file = "../data/heals_data.rda", compress = "bzip2")
```
