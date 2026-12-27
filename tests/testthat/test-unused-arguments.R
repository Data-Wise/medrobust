# Arguments that do nothing say so, and plots that do not exist stop.

unused_data <- simulate_dm_data(
  n = 1000, true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
  dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
  misclass_type = "mediator", confounders = 1, seed = 1
)@observed
unused_fit <- function(..., d = unused_data, verbose = FALSE) {
  bound_ne(d, "A", "M_star", "Y", "C1", "mediator",
           list(sn0_range = c(0.85, 0.95), sp0_range = c(0.85, 0.95),
                psi_sn_range = c(0.9, 1.1), psi_sp_range = c(0.9, 1.1)),
           n_grid = 10, verbose = verbose, ...)
}

test_that("bound_ne() warns about arguments without effect", {
  expect_warning(unused_fit(cache = TRUE), "'cache'")
  expect_warning(unused_fit(cache_dir = tempdir()), "'cache_dir'")
  d <- unused_data
  d$W <- rep(c(NA, 1), 500)
  expect_warning(b <- unused_fit(stratify_by = "W", d = d), "'stratify_by'")
  expect_identical(b@data_summary$n, 1000L)  # it dropped the rows with missing W
  expect_no_warning(unused_fit())
})

test_that("bound_ne() announces the number of parameter sets it evaluates", {
  out <- capture.output(b <- unused_fit(verbose = TRUE))
  expect_equal(b@n_evaluated, 100)
  expect_match(out, "Parameter sets to sample besides the search: 100 *$", all = FALSE)
  out <- capture.output(b <- unused_fit(verbose = TRUE, grid_method = "lhs"))
  expect_equal(b@n_evaluated, 100)
  expect_match(out, "Parameter sets to evaluate: 100 *$", all = FALSE)
  expect_no_match(out, "10000")
})

test_that("sensitivity_plot() warns about arguments without effect", {
  b <- unused_fit()
  expect_warning(sensitivity_plot(b, color_scheme = "grayscale"), "'color_scheme'")
  expect_warning(sensitivity_plot(b, nonsense = 3), "nonsense")
  expect_warning(sensitivity_plot(b, "psi_sn", "both", "bounds", TRUE, TRUE, "default", "bw", 3),
                 "no effect")
  expect_no_warning(sensitivity_plot(b))
})

test_that("sensitivity_plot() stops for plots that do not exist", {
  b <- unused_fit()
  for (type in c("heatmap", "contour")) {
    expect_error(sensitivity_plot(b, c("psi_sn", "sn0"), plot_type = type), "not available")
  }
  expect_error(sensitivity_plot(b, c("psi_sn", "sn0")), "one parameter")
})
