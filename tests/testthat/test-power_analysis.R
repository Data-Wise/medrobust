test_that("power_analysis runs successfully with minimal parameters", {

  # Define minimal test parameters
  true_params <- list(
    beta_AM = 0.4,
    theta_AY = 0.4,
    theta_MY = 0.4
  )

  dm_params <- list(
    sn0 = 0.85,
    sp0 = 0.85,
    psi_sn = 1.5,
    psi_sp = 1.0
  )

  sensitivity_region <- list(
    sn0_range = c(0.80, 0.90),
    sp0_range = c(0.80, 0.90),
    psi_sn_range = c(1.0, 2.0),
    psi_sp_range = c(1.0, 1.0)
  )

  # Run power analysis with minimal settings
  result <- power_analysis(
    true_params = true_params,
    dm_params = dm_params,
    sensitivity_region = sensitivity_region,
    misclass_type = "exposure",
    sample_sizes = c(200),  # Only 1 sample size for speed
    n_sim = 10,  # Minimal simulations for testing
    n_grid = 10,  # Small grid for speed
    parallel = FALSE,  # Disable parallel for simpler testing
    verbose = FALSE
  )

  # Test that result is the correct class (S7 objects have package prefix)
  expect_true(inherits(result, "medrobust::power_analysis_result"))

  # Test that result has required components (access properties directly)
  expect_true(!is.null(result@power_curve))
  expect_true(!is.null(result@true_effect))
  expect_true(!is.null(result@simulation_params))

  # Test that power_curve is a data frame
  expect_s3_class(result@power_curve, "data.frame")

  # Test that power_curve has expected columns
  expect_true("n" %in% colnames(result@power_curve))
  expect_true("excludes_null" %in% colnames(result@power_curve))
  expect_true("mean_width" %in% colnames(result@power_curve))
  expect_true("median_width" %in% colnames(result@power_curve))

  # Test that we have results for the sample size
  expect_equal(nrow(result@power_curve), 1)

  # Test that the share is between 0 and 1 (handle NA values)
  shares <- result@power_curve$excludes_null[!is.na(result@power_curve$excludes_null)]
  if (length(shares) > 0) {
    expect_true(all(shares >= 0 & shares <= 1))
  }

  # Test that median_width is positive (handle NA values)
  width_vals <- result@power_curve$median_width[!is.na(result@power_curve$median_width)]
  if (length(width_vals) > 0) {
    expect_true(all(width_vals > 0))
  }
})

test_that("power_analysis validates input parameters", {

  # Test that invalid misclass_type is caught
  expect_error(
    power_analysis(
      true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4),
      dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
      sensitivity_region = list(
        sn0_range = c(0.80, 0.90),
        sp0_range = c(0.80, 0.90),
        psi_sn_range = c(1.0, 2.0),
        psi_sp_range = c(1.0, 1.0)
      ),
      misclass_type = "invalid",
      sample_sizes = c(200),
      n_sim = 10,
      n_grid = 10,
      parallel = FALSE,
      verbose = FALSE
    )
  )

  # Test that invalid effect is caught
  expect_error(
    power_analysis(
      true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4),
      dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
      sensitivity_region = list(
        sn0_range = c(0.80, 0.90),
        sp0_range = c(0.80, 0.90),
        psi_sn_range = c(1.0, 2.0),
        psi_sp_range = c(1.0, 1.0)
      ),
      effect = "invalid",
      sample_sizes = c(200),
      n_sim = 10,
      n_grid = 10,
      parallel = FALSE,
      verbose = FALSE
    )
  )
})

test_that("power_analysis returns correct structure for mediator misclassification", {

  true_params <- list(
    beta_AM = 0.3,
    theta_AY = 0.3,
    theta_MY = 0.3
  )

  dm_params <- list(
    sn0 = 0.85,
    sp0 = 0.85,
    psi_sn = 1.3,
    psi_sp = 1.0
  )

  sensitivity_region <- list(
    sn0_range = c(0.80, 0.90),
    sp0_range = c(0.80, 0.90),
    psi_sn_range = c(1.0, 1.5),
    psi_sp_range = c(1.0, 1.0)
  )

  result <- power_analysis(
    true_params = true_params,
    dm_params = dm_params,
    sensitivity_region = sensitivity_region,
    misclass_type = "mediator",  # Test mediator misclassification
    sample_sizes = c(200),  # Single sample size
    n_sim = 10,
    n_grid = 10,
    parallel = FALSE,
    verbose = FALSE
  )

  # Test basic structure (S7 objects have package prefix)
  expect_true(inherits(result, "medrobust::power_analysis_result"))
  expect_equal(nrow(result@power_curve), 1)
})

test_that("power_analysis with target_width works", {

  true_params <- list(
    beta_AM = 0.4,
    theta_AY = 0.4,
    theta_MY = 0.4
  )

  dm_params <- list(
    sn0 = 0.85,
    sp0 = 0.85,
    psi_sn = 1.5,
    psi_sp = 1.0
  )

  sensitivity_region <- list(
    sn0_range = c(0.80, 0.90),
    sp0_range = c(0.80, 0.90),
    psi_sn_range = c(1.0, 2.0),
    psi_sp_range = c(1.0, 1.0)
  )

  result <- power_analysis(
    true_params = true_params,
    dm_params = dm_params,
    sensitivity_region = sensitivity_region,
    sample_sizes = c(200),
    target_width = 0.3,  # Specify target width
    n_sim = 10,
    n_grid = 10,
    parallel = FALSE,
    verbose = FALSE
  )

  # Test that target_width is stored
  expect_equal(result@target_width, 0.3)

  # Test that recommended_n_width exists (may be NA if target not achieved)
  expect_true(!is.null(result@recommended_n_width))
})

test_that("power_analysis seed produces reproducible results", {

  params <- list(
    true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4),
    dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
    sensitivity_region = list(
      sn0_range = c(0.80, 0.90),
      sp0_range = c(0.80, 0.90),
      psi_sn_range = c(1.0, 2.0),
      psi_sp_range = c(1.0, 1.0)
    ),
    sample_sizes = c(200),
    n_sim = 10,
    n_grid = 10,
    parallel = FALSE,
    verbose = FALSE,
    seed = 42
  )

  # Run twice with same seed
  result1 <- do.call(power_analysis, params)
  result2 <- do.call(power_analysis, params)

  # Results should be identical
  expect_equal(result1@power_curve$excludes_null, result2@power_curve$excludes_null)
  expect_equal(result1@power_curve$median_width, result2@power_curve$median_width)
})

exclusion_run <- function(...) {
  power_analysis(
    true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4),
    dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
    sensitivity_region = list(
      sn0_range = c(0.80, 0.90), sp0_range = c(0.80, 0.90),
      psi_sn_range = c(1.0, 2.0), psi_sp_range = c(1.0, 1.0)
    ),
    n_sim = 5, n_grid = 10, parallel = FALSE, verbose = FALSE, ...
  )
}

test_that("power_analysis() reports a share of samples, not power", {
  expect_no_warning(result <- exclusion_run(sample_sizes = c(100, 1000), target_width = 5))
  curve <- result@power_curve
  expect_true(all(c("excludes_null", "n_usable") %in% names(curve)))
  expect_false("power" %in% names(curve))
  # n = 100 leaves cells with too few rows
  expect_equal(curve$n_usable, c(0, 5))
  expect_true(is.na(curve$excludes_null[1]))
  # a sample size without usable samples does not hide the others
  expect_identical(result@recommended_n_width, 1000L)

  out <- capture.output(print(result))
  expect_match(out, "not statistical power", all = FALSE)
  expect_no_match(out, "Recommended sample size|To achieve power")
})

test_that("power_analysis() warns that alpha and target_power have no effect", {
  expect_warning(exclusion_run(sample_sizes = 1000, alpha = 0.01), "'alpha'")
  expect_warning(exclusion_run(sample_sizes = 1000, target_power = 0.9), "'target_power'")
})

test_that("power_analysis() passes a warning about true_params on once", {
  w <- capture_warnings(power_analysis(
    true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4, p_A = 0.5),
    dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
    sensitivity_region = list(
      sn0_range = c(0.80, 0.90), sp0_range = c(0.80, 0.90),
      psi_sn_range = c(1.0, 2.0), psi_sp_range = c(1.0, 1.0)
    ),
    sample_sizes = 1000, n_sim = 3, n_grid = 10, parallel = FALSE, verbose = FALSE
  ))
  expect_length(grep("p_A", w), 1)
})

test_that("plot() of a power analysis returns its figure invisibly", {
  skip_if_not_installed("gridExtra")
  result <- exclusion_run(sample_sizes = c(500, 1000))
  grDevices::pdf(NULL)
  withr::defer(grDevices::dev.off())
  expect_false(withVisible(plot(result))$visible)
})
