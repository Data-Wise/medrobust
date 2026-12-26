# Compatibility Test Class

S7 class for storing results of compatibility tests for specific
misclassification parameter values.

## Arguments

- compatible:

  Logical indicating if parameters are compatible with data; `NA` when
  some cells were not tested and no tested cell violates a constraint

- psi:

  List of misclassification parameters tested

- sn1:

  Sensitivity when Y=1 (implied from psi)

- sp1:

  Specificity when Y=1 (implied from psi)

- n_constraints_total:

  Total number of testable constraints

- n_constraints_satisfied:

  Number of constraints satisfied

- n_constraints_violated:

  Number of constraints violated

- violated_constraints:

  Data frame with details of violated constraints

- implied_probabilities:

  List of implied probability distributions, or `NULL` when the data are
  incompatible with `psi`

- stratum_details:

  List with stratum-specific details, or `NULL` when they were not
  requested or the test exited before any stratum was checked

- misclassified_variable:

  Character: "exposure" or "mediator"

- reason:

  Character describing reason for incompatibility, or for a missing
  verdict (if any)

- n_untested_cells:

  Number of cells with too few rows to be tested

## Value

An S7 object of class `compatibility_test` holding the outcome of the
data-compatibility (falsification) test, including the satisfied and
violated testable constraints.
