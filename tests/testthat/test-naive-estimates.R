# The naive estimates are stored as `nie` and `nde`; summary() and sensitivity_plot() read `NIE` and `NDE` and showed
# nothing, without an error (#66).

naive_bounds <- function(effect_scale = "OR") {
  set.seed(123)
  sim_data <- simulate_dm_data(
    n = 500,
    true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4),
    dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
    misclass_type = "exposure",
    confounders = 0
  )
  bound_ne(
    data = sim_data@observed,
    exposure = "A_star",
    mediator = "M",
    outcome = "Y",
    confounders = NULL,
    misclassified_variable = "exposure",
    sensitivity_region = list(
      sn0_range = c(0.70, 0.95),
      sp0_range = c(0.70, 0.95),
      psi_sn_range = c(1.0, 2.5),
      psi_sp_range = c(0.8, 1.2)
    ),
    n_grid = 10,
    effect_scale = effect_scale,
    bootstrap = FALSE,
    verbose = FALSE
  )
}

# Heights of the horizontal lines, in the order they are drawn: no effect first, then the naive estimates.
line_heights <- function(p) {
  is_line <- vapply(p$layers, function(l) inherits(l$geom, "GeomHline"), logical(1))
  unlist(lapply(ggplot2::ggplot_build(p)$data[is_line], `[[`, "yintercept"))
}

test_that("summary() prints the naive estimates", {
  bounds <- naive_bounds()
  out <- capture.output(summary(bounds))
  at <- grep("Naive Estimates", out, fixed = TRUE)
  expect_length(at, 1L)
  expect_identical(out[at + 1:2], c(sprintf("  NIE: %.4f", bounds@naive_estimates$nie),
                                    sprintf("  NDE: %.4f", bounds@naive_estimates$nde)))
})

test_that("sensitivity_plot() draws the naive estimates", {
  skip_if_not_installed("ggplot2")
  bounds <- naive_bounds()
  nie <- unname(bounds@naive_estimates$nie)
  nde <- unname(bounds@naive_estimates$nde)
  expect_false(isTRUE(all.equal(nie, nde)))
  drawn <- function(...) line_heights(sensitivity_plot(bounds, param = "psi_sn", ...))
  expect_equal(drawn(effect = "both"), c(1, nie, nde))
  expect_equal(drawn(effect = "NIE"), c(1, nie))
  expect_equal(drawn(effect = "NDE"), c(1, nde))
  expect_equal(drawn(effect = "both", show_naive = FALSE), 1)
})

test_that("naive estimates are not shown on the wrong scale", {
  # compute_naive_effects() returns log-odds for RD
  bounds <- suppressWarnings(naive_bounds("RD"))
  expect_gt(bounds@naive_estimates$nde, bounds@NDE_upper)
  out <- capture.output(summary(bounds))
  expect_true("Naive Estimates: not available on the RD scale" %in% out)
  expect_false(any(grepl(sprintf("%.4f", bounds@naive_estimates$nde), out, fixed = TRUE)))
  # and odds ratios for RR
  ratio <- capture.output(summary(suppressWarnings(naive_bounds("RR"))))
  at <- grep("Naive Estimates", ratio, fixed = TRUE)
  expect_match(ratio[at + 1], "Odds ratios")
  skip_if_not_installed("ggplot2")
  expect_equal(line_heights(sensitivity_plot(bounds, param = "psi_sn")), 0)
  points <- function(b) {
    p <- plot(b)
    sum(vapply(p$layers, function(l) inherits(l$geom, "GeomPoint"), logical(1)))
  }
  expect_identical(points(bounds), points(naive_bounds()) - 1L)
})
