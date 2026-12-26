# Synthetic HEALS Data with Differential Measurement Error

A synthetic dataset based on the Health Effects of Arsenic Longitudinal
Study (HEALS) that demonstrates differential measurement error in
exposure assessment. The dataset includes both observed (misclassified)
and true (ground truth) arsenic exposure, allowing for validation of
sensitivity analysis methods.

## Usage

``` r
heals_data
```

## Format

A data frame with 450 observations and 9 variables:

- id:

  Integer. Unique subject identifier (1 to 450).

- Y:

  Binary. Cardiovascular disease status (0 = Absent, 1 = Present).

- M:

  Binary. Elevated inflammation marker (sVCAM-1) (0 = Low, 1 = High).

- A_star:

  Binary. Self-reported arsenic exposure (0 = No, 1 = Yes). Subject to
  severe differential recall bias.

- A_true:

  Binary. True arsenic exposure status (0 = No, 1 = Yes). Included for
  validation; not available in real studies.

- age:

  Numeric. Age in years (range: 18-72, mean 42.8).

- male:

  Binary. Sex (0 = Female, 1 = Male).

- smoking:

  Binary. Ever smoker status (0 = Never, 1 = Ever).

- bmi:

  Numeric. Body mass index in kg/m² (mean 19.6).

## Source

Synthetic data generated using methods described in the article
"Synthetic HEALS Data: Ground Truth with Differential Measurement Error"
on the package website:
<https://data-wise.github.io/medrobust/articles/heals-synthetic-data.html>.

## Details

The data show how differential recall inflates an effect estimate. They
are not suited to bounds. With the confounders as supplied, some cells
have too few rows. Without confounders, parameter sets are compatible
only when the sensitivity in cases is almost exactly 1, because all
cases with an elevated mediator report exposure, and the bounds are then
very wide. For bounds with a misclassified exposure use
[`nhanes_pa`](https://data-wise.github.io/medrobust/dev/reference/nhanes_pa.md).

## Data generation

The data were generated to mimic the HEALS cohort, guided by:

- Ahsan et al. (2006), baseline description of the cohort,
  [doi:10.1038/sj.jea.7500449](https://doi.org/10.1038/sj.jea.7500449)

- Chen et al. (2007), arsenic and soluble cell adhesion molecules,
  [doi:10.1289/ehp.10277](https://doi.org/10.1289/ehp.10277)

- Chen et al. (2011), arsenic and cardiovascular mortality (hazard ratio
  1.92 for ischemic and other heart disease in the highest exposure
  group), [doi:10.1136/bmj.d2431](https://doi.org/10.1136/bmj.d2431)

## Measurement error model

Differential misclassification was introduced with:

- Cases (Y=1): Sensitivity = 0.90, Specificity = 0.55 (over-reporting)

- Controls (Y=0): Sensitivity = 0.60, Specificity = 0.90

## True and naive effects

In the logistic models of the example, the odds ratio of the true
exposure is 1.69 (95% confidence interval 0.90 to 3.20) and that of the
reported exposure 4.82, which is 2.8 times as large.

## Examples

``` r
# Load the data
data("heals_data")
str(heals_data)
#> 'data.frame':    450 obs. of  9 variables:
#>  $ id     : int  1 2 3 4 5 6 7 8 9 10 ...
#>  $ Y      : int  0 0 1 0 1 0 0 0 0 0 ...
#>  $ M      : int  0 0 0 0 0 0 0 0 0 0 ...
#>  $ A_star : int  0 0 0 0 0 0 1 0 0 1 ...
#>  $ A_true : int  1 1 0 0 1 0 1 0 0 1 ...
#>  $ age    : num  49.2 43.2 50.8 55.9 46.6 ...
#>  $ male   : int  0 0 1 1 0 0 1 0 1 0 ...
#>  $ smoking: num  0 0 1 1 0 0 0 0 0 0 ...
#>  $ bmi    : num  25.9 21.4 19.3 18.4 17.1 ...

# Examine prevalence
table(heals_data$A_star, heals_data$Y)
#>    
#>       0   1
#>   0 273  15
#>   1 122  40

# Compare naive vs. true effect
naive_mod <- glm(Y ~ A_star + M + age + male + smoking + bmi,
                 data = heals_data, family = binomial)
true_mod <- glm(Y ~ A_true + M + age + male + smoking + bmi,
                data = heals_data, family = binomial)

cat("Naive NDE:", round(exp(coef(naive_mod)["A_star"]), 2), "\n")
#> Naive NDE: 4.82 
cat("True NDE:", round(exp(coef(true_mod)["A_true"]), 2), "\n")
#> True NDE: 1.69 
```
