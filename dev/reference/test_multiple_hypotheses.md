# Check Several Parameter Sets

Calls
[`check_compatibility`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md)
for each of several sets of misclassification parameters. Despite its
name this is not a statistical test: it gives a verdict for each set,
with no p-value and no control of error rates. A cell needs at least 5
rows to be tested; use
[`check_compatibility`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md)
to change that limit.

## Usage

``` r
test_multiple_hypotheses(
  data,
  exposure,
  mediator,
  outcome,
  confounders,
  psi_list,
  misclassified_variable
)
```

## Arguments

- data:

  Data frame

- exposure:

  Character string

- mediator:

  Character string

- outcome:

  Character string

- confounders:

  Character vector

- psi_list:

  List of parameter sets to test, each a list with `sn0`, `sp0`,
  `psi_sn` and `psi_sp`. Names label the rows of the result; unnamed
  entries are labeled `H1`, `H2`, ... by position.

- misclassified_variable:

  Character string

## Value

Data frame with test results for each hypothesis. `compatible` is `NA`
when no tested cell violates a constraint but `n_untested` cells have
too few rows to be tested; see
[`check_compatibility`](https://data-wise.github.io/medrobust/dev/reference/check_compatibility.md).

## Examples

``` r
sim <- simulate_dm_data(
  n = 2000,
  true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
  misclass_type = "mediator", confounders = 1, seed = 1
)

# The names label the rows of the result
test_multiple_hypotheses(
  data = sim@observed, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  psi_list = list(
    accurate = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
    poor     = list(sn0 = 0.6, sp0 = 0.6, psi_sn = 1, psi_sp = 1)
  )
)
#>   hypothesis sn0 sp0 psi_sn psi_sp compatible n_violated n_untested
#> 1   accurate 0.9 0.9      1      1       TRUE          0          0
#> 2       poor 0.6 0.6      1      1      FALSE          2          0
```
