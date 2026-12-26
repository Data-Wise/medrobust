# Check Compatibility of Misclassification Parameters

Tests whether a specific set of misclassification parameters is
compatible with the observed data by checking testable implications.
Returns detailed diagnostics about which constraints are satisfied or
violated.

## Usage

``` r
check_compatibility(
  data,
  exposure,
  mediator,
  outcome,
  confounders = NULL,
  psi,
  misclassified_variable = c("exposure", "mediator"),
  return_details = TRUE,
  tolerance = 1e-06,
  min_cell_size = 5
)
```

## Arguments

- data:

  Data frame containing the observed variables

- exposure:

  Character string. Name of exposure variable

- mediator:

  Character string. Name of mediator variable

- outcome:

  Character string. Name of outcome variable

- confounders:

  Character vector. Names of confounding variables

- psi:

  Named list containing misclassification parameters:

  - `sn0`: Baseline sensitivity

  - `sp0`: Baseline specificity

  - `psi_sn`: Differential sensitivity (odds ratio)

  - `psi_sp`: Differential specificity (odds ratio)

- misclassified_variable:

  Character string. Either "exposure" or "mediator"

- return_details:

  Logical. If TRUE, returns detailed stratum-level diagnostics. Default
  is TRUE.

- tolerance:

  Numeric. Tolerance for numerical precision when checking constraints.
  Default is 1e-6. On the mediator path,
  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  applies the same constraints with no tolerance, so this function is
  the more lenient of the two there: a `psi` whose implied probabilities
  fall outside \[0, 1\] by less than `tolerance` is reported compatible
  here but rejected by
  [`bound_ne()`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md).

- min_cell_size:

  Whole number, at least 1. A cell with fewer rows is not tested.
  Default is 5.

## Value

A list with class `compatibility_test` containing:

- compatible:

  `FALSE` if a tested cell violates a constraint, `TRUE` if every cell
  was tested and none does, and `NA`, with a warning, if none does but
  some cells have too few rows to be tested

- psi:

  The tested parameter set

- n_constraints_total:

  Total number of testable constraints

- n_constraints_satisfied:

  Number of satisfied constraints

- n_constraints_violated:

  Number of violated constraints

- violated_constraints:

  Data frame of violated constraints (if any)

- implied_probabilities:

  Solved true probabilities (if compatible)

- stratum_details:

  Stratum-level diagnostics (if return_details=TRUE)

- n_untested_cells:

  Number of cells with fewer than `min_cell_size` rows; 0 when `psi` is
  rejected before any cell is checked, as when Sn + Sp \<= 1

- reason:

  Why the result is not `TRUE`, where one reason covers it;
  `"insufficient_stratum_support"` when `compatible` is `NA`

## Details

This function implements the testable implications derived in
Propositions 4.1 and 5.1 of the paper. For mediator misclassification,
it checks whether the observed data can be explained by any true causal
parameters given the specified misclassification mechanism. For exposure
misclassification, it checks the likelihood ratio constraints on
observed probabilities.

The constraints are checked within each exact combination of confounder
values. Group continuous confounders first; see the section on
confounders in
[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md),
which also defines a cell.

The function is useful for:

- Testing specific hypotheses about misclassification parameters

- Understanding which constraints are most informative

- Debugging sensitivity analyses

- Generating diagnostic plots

## See also

[`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md),
[`falsification_summary`](https://data-wise.github.io/medrobust/dev/reference/falsification_summary.md)

## Examples

``` r
# \donttest{
data("gesthtn")

# Test non-differential misclassification with high accuracy
test_ndm <- check_compatibility(
  data = gesthtn,
  exposure = "A",
  mediator = "M_star",
  outcome = "Y",
  confounders = "C1",
  psi = list(sn0 = 0.90, sp0 = 0.95, psi_sn = 1.0, psi_sp = 1.0),
  misclassified_variable = "mediator"
)

print(test_ndm)
#> 
#> ====================================================================== 
#> COMPATIBILITY TEST
#> ====================================================================== 
#> 
#> Tested Parameters:
#>   Sn0: 0.900 
#>   Sp0: 0.950 
#>   psi_Sn: 1.000 
#>   psi_Sp: 1.000 
#>   -> Sn1: 0.900 
#>   -> Sp1: 0.950 
#> 
#> ---------------------------------------------------------------------- 
#> RESULT: Compatible [PASS]
#> ---------------------------------------------------------------------- 
#> 
#> The specified misclassification parameters are consistent with
#> the observed data. All testable implications are satisfied.
#> 
#> Constraints satisfied: 12 / 12 
#> 
#> Implied true causal parameters have been successfully solved.
#> Use summary() to see detailed results.
#> ====================================================================== 
#> 

# Test strong differential misclassification
test_strong_dm <- check_compatibility(
  data = gesthtn,
  exposure = "A",
  mediator = "M_star",
  outcome = "Y",
  confounders = "C1",
  psi = list(sn0 = 0.90, sp0 = 0.85, psi_sn = 3.0, psi_sp = 1.0),
  misclassified_variable = "mediator"
)

print(test_strong_dm)
#> 
#> ====================================================================== 
#> COMPATIBILITY TEST
#> ====================================================================== 
#> 
#> Tested Parameters:
#>   Sn0: 0.900 
#>   Sp0: 0.850 
#>   psi_Sn: 3.000 
#>   psi_Sp: 1.000 
#>   -> Sn1: 0.964 
#>   -> Sp1: 0.850 
#> 
#> ---------------------------------------------------------------------- 
#> RESULT: NOT Compatible [FAIL]
#> ---------------------------------------------------------------------- 
#> 
#> The specified misclassification parameters are NOT consistent
#> with the observed data. Some testable implications are violated.
#> 
#> Constraints satisfied: 8 / 12 
#> Constraints violated: 4 
#> 
#> Violated Constraints:
#>  stratum exposure    constraint       value lower upper
#>        2        0 pi_a in [0,1] -0.10545657     0     1
#>        1        0 pi_a in [0,1] -0.05077499     0     1
#>        2        1 pi_a in [0,1] -0.06284295     0     1
#>        1        1 pi_a in [0,1] -0.04097222     0     1
#> 
#> ====================================================================== 
#> 
# }
```
