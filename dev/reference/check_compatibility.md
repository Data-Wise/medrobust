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

  [`bound_ne`](https://data-wise.github.io/medrobust/dev/reference/bound_ne.md)
  defines them.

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

An S7 object of class `compatibility_test`. Read its properties with
`@`. Test the verdict with `isTRUE(result@compatible)`, because it can
be `NA`:

- compatible:

  `FALSE` if a tested cell violates a constraint, `TRUE` if every cell
  was tested and none does, and `NA`, with a warning, if none does but
  some cells have too few rows to be tested

- psi:

  The tested parameter set

- sn1, sp1:

  Sensitivity and specificity when Y=1, implied by `psi`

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

- misclassified_variable:

  `"exposure"` or `"mediator"`

## Details

The testable implications are described in the article at
<https://data-wise.github.io/medrobust/articles/identification-math.html>.
For mediator misclassification, it checks whether the observed data can
be explained by any true causal parameters given the specified
misclassification mechanism. For exposure misclassification, it checks
the likelihood ratio constraints on observed probabilities.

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

check <- function(sp0, psi_sn) {
  check_compatibility(
    data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
    confounders = "C1", misclassified_variable = "mediator",
    psi = list(sn0 = 0.90, sp0 = sp0, psi_sn = psi_sn, psi_sp = 1)
  )
}

# Accurate, non-differential measurement is compatible with the data
baseline <- check(sp0 = 0.95, psi_sn = 1)
print(baseline)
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

# So is strong differential sensitivity
check(sp0 = 0.95, psi_sn = 3)@compatible
#> [1] TRUE

# A specificity of 0.85 is not
low_specificity <- check(sp0 = 0.85, psi_sn = 1)
print(low_specificity)
#> 
#> ====================================================================== 
#> COMPATIBILITY TEST
#> ====================================================================== 
#> 
#> Tested Parameters:
#>   Sn0: 0.900 
#>   Sp0: 0.850 
#>   psi_Sn: 1.000 
#>   psi_Sp: 1.000 
#>   -> Sn1: 0.900 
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
#>        2        0 pi_a in [0,1] -0.10567130     0     1
#>        1        0 pi_a in [0,1] -0.05025025     0     1
#>        2        1 pi_a in [0,1] -0.06177834     0     1
#>        1        1 pi_a in [0,1] -0.03888889     0     1
#> 
#> ====================================================================== 
#> 

# The verdict is NA when cells were too small to test, so use isTRUE()
if (isTRUE(baseline@compatible)) cat("Compatible\n")
#> Compatible
# }
```
