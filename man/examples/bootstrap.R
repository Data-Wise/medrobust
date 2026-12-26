\donttest{
# Bounds with a small bootstrap; use 1000 or more replicates in practice
region <- sensitivity_region(
  sn0_range = c(0.50, 0.70), sp0_range = c(0.90, 0.99),
  psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
)
set.seed(1)
bounds <- bound_ne(
  data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
  confounders = "C1", misclassified_variable = "mediator",
  sensitivity_region = region, n_grid = 10,
  bootstrap = TRUE, bootstrap_reps = 5, verbose = FALSE
)

bounds@bootstrap_results                                  # intervals
compute_bound_se(bounds@bootstrap_results)                # standard errors
bootstrap_width_summary(bounds@bootstrap_results, "NIE")  # width of the bounds
plot_bootstrap_distribution(bounds@bootstrap_results, "NIE", bounds)
}
