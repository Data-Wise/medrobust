# bound_ci() takes the misclassified variable and the confounders from the fit,
# and reports the resamples it could not use (#31).

ci_params <- list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5))
ci_region <- function(psi = c(1, 1)) {
  list(sn0_range = c(0.85, 0.95), sp0_range = c(0.85, 0.95),
       psi_sn_range = psi, psi_sp_range = psi)
}
ci_data <- function(type, confounders = 1, n = 3000) {
  simulate_dm_data(
    n = n, true_params = ci_params,
    dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
    misclass_type = type, confounders = confounders, seed = 7
  )@observed
}
ci_fit <- function(d, type, confounders = "C1", ...) {
  v <- if (type == "exposure") c("A_star", "M") else c("A", "M_star")
  bound_ne(d, v[1], v[2], "Y", confounders, type, ci_region(), n_grid = 10,
           verbose = FALSE, ...)
}

test_that("bound_ci() takes the misclassified variable and confounders from the fit", {
  for (type in c("exposure", "mediator")) {
    d <- ci_data(type)
    b <- ci_fit(d, type)
    v <- if (type == "exposure") c("A_star", "M") else c("A", "M_star")
    full <- bound_ci(b, d, v[1], v[2], "Y", "C1", type, n_boot = 20, seed = 1)
    expect_identical(bound_ci(b, d, v[1], v[2], "Y", n_boot = 20, seed = 1), full)
    expect_identical(bound_ci(b, d, v[1], v[2], "Y", "C1", n_boot = 20, seed = 1), full)
  }
})

test_that("bound_ci() stops when an argument contradicts the fit", {
  d <- ci_data("mediator")
  b <- ci_fit(d, "mediator")
  expect_error(bound_ci(b, d, "A", "M_star", "Y", "C1", "exposure", n_boot = 5),
               "misclassified_variable = \"mediator\"")
  expect_error(bound_ci(b, d, "A", "M_star", "Y", "Y", n_boot = 5), "C1")

  d0 <- ci_data("mediator", confounders = 0)
  b0 <- ci_fit(d0, "mediator", NULL)
  expect_error(bound_ci(b0, cbind(d0, C1 = 1), "A", "M_star", "Y", "C1", n_boot = 5),
               "no confounders")
  expect_no_error(bound_ci(b0, d0, "A", "M_star", "Y", n_boot = 5, seed = 1))
  expect_no_error(bound_ci(b0, d0, "A", "M_star", "Y", character(0), n_boot = 5, seed = 1))
})

# The extreme compatible sets of this small sample are falsified in many resamples
lossy <- function(...) {
  d <- ci_data("mediator", n = 500)
  bound_ne(d, "A", "M_star", "Y", "C1", "mediator",
           list(sn0_range = c(0.6, 0.99), sp0_range = c(0.6, 0.99),
                psi_sn_range = c(0.5, 2), psi_sp_range = c(0.5, 2)),
           n_grid = 10, grid_method = "lhs", verbose = FALSE, ...)
}

test_that("bound_ci() returns and warns about the resamples it could not use", {
  d <- ci_data("mediator", n = 500)
  b <- lossy()
  expect_warning(ci <- bound_ci(b, d, "A", "M_star", "Y", n_boot = 40, seed = 1),
                 class = "medrobust_lost_resamples")
  n_used <- c(ci$NIE[c("n_used_lower", "n_used_upper")],
              ci$NDE[c("n_used_lower", "n_used_upper")])
  expect_true(all(n_used >= 0 & n_used <= 40))
  expect_lt(min(n_used), 36)

  # The count is the one of the standard error
  psi <- b@compatible_sets[which.min(b@compatible_sets$NDE), ]
  se <- .endpoint_se(function(x) .effect_at_psi_mediator(
    x, "A", "M_star", "Y", "C1", psi$sn0, psi$sp0, psi$psi_sn, psi$psi_sp
  ), d, "nde", n_boot = 40, seed = 1)
  expect_equal(ci$NDE[["n_used_lower"]], 40 - attr(se, "n_failed"))
})

test_that("bound_ci() is silent when nearly all resamples are usable", {
  d <- ci_data("exposure")
  b <- ci_fit(d, "exposure")
  expect_no_warning(ci <- bound_ci(b, d, "A_star", "M", "Y", n_boot = 20, seed = 1))
  expect_equal(ci$NDE[["n_used_lower"]], 20)
})

test_that("the count and the warning reach bound_ne(ci_method = \"analytic\")", {
  set.seed(1)
  expect_warning(b <- lossy(ci_method = "analytic", ci_n_boot = 40),
                 class = "medrobust_lost_resamples")
  expect_lt(min(b@analytic_ci$NDE[c("n_used_lower", "n_used_upper")],
                b@analytic_ci$NIE[c("n_used_lower", "n_used_upper")]), 36)

  d0 <- ci_data("mediator", confounders = 0)
  b0 <- ci_fit(d0, "mediator", NULL, ci_method = "analytic", ci_n_boot = 5)
  expect_true(is.finite(b0@analytic_ci$NDE[["ci_lower"]]))
})

test_that("bound_ne() says so when the analytic interval fails", {
  local_mocked_bindings(bound_ci = function(...) stop("broken"))
  expect_warning(ci_fit(ci_data("mediator"), "mediator", ci_method = "analytic"), "broken")
})

test_that("bound_ci() uses the rows bound_ne() used when confounder values are missing", {
  for (type in c("exposure", "mediator")) {
    d <- ci_data(type)
    d$C1[1:60] <- NA
    b <- ci_fit(d, type)
    v <- if (type == "exposure") c("A_star", "M") else c("A", "M_star")
    expect_no_warning(ci <- bound_ci(b, d, v[1], v[2], "Y", n_boot = 20, seed = 1))
    expect_equal(ci, bound_ci(b, stats::na.omit(d), v[1], v[2], "Y", n_boot = 20, seed = 1))
  }
})

test_that("bound_ci() stops for other data or exchanged names", {
  d <- ci_data("mediator")
  b <- ci_fit(d, "mediator")
  expect_error(bound_ci(b, d, "M_star", "A", "Y", n_boot = 5), "differ")
  expect_error(bound_ci(b, d[1:2000, ], "A", "M_star", "Y", n_boot = 5), "differ")
})
