sim_with <- function(..., true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4)) {
  simulate_dm_data(
    n = 500, true_params = true_params,
    dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1),
    misclass_type = "exposure", seed = 1, ...
  )
}

test_that("a partial confounder_params gets the documented defaults in the true effects", {
  full <- list(type = "continuous", effect_on_A = 0.3, effect_on_M = 0.3, effect_on_Y = 0.3)
  a <- sim_with(confounder_params = list(type = "continuous"))
  b <- sim_with(confounder_params = full)
  expect_true(is.finite(a@true_effects$NIE))
  expect_identical(a@true_effects, b@true_effects)
  expect_identical(a@observed, b@observed)
  expect_identical(a@generation_params$confounder_params, full)
})

test_that("unknown parameter names are reported", {
  p <- list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4)
  expect_warning(sim_with(true_params = c(p, p_A = 0.5)), "p_A")
  expect_warning(sim_with(confounder_params = list(effect_on_X = 1)), "effect_on_X")
  expect_no_warning(sim_with(true_params = c(p, baseline_M = -1, baseline_Y = -1)))
})
