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
    grid_method = "lhs",                           # "edges" adds lines at the bounds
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

test_that("the naive estimates are shown on every scale", {
  skip_if_not_installed("ggplot2")
  for (scale in c("OR", "RR", "RD")) {
    # Nothing is approximated, so there is no warning
    bounds <- expect_no_warning(naive_bounds(scale))
    naive <- bounds@naive_estimates
    out <- capture.output(summary(bounds))
    expect_true(sprintf("  NIE: %.4f", naive$nie) %in% out, info = scale)
    null <- if (scale == "RD") 0 else 1
    expect_equal(line_heights(sensitivity_plot(bounds, param = "psi_sn")),
                 c(null, naive$nie, naive$nde), info = scale)
  }
})

# A = 1 raises M and Y; the outcome model has an A-by-M interaction
exact_data <- function(confounder = FALSE) {
  set.seed(1)
  n <- 20000
  C1 <- if (confounder) rbinom(n, 1, 0.4) else rep(0, n)
  A <- rbinom(n, 1, 0.3 + 0.3 * C1)
  M <- rbinom(n, 1, plogis(-0.5 + A + 0.7 * C1))
  Y <- rbinom(n, 1, plogis(-1 + 0.5 * A + M + 0.6 * A * M + 0.8 * C1))
  d <- data.frame(A, M, Y)
  if (confounder) d$C1 <- C1
  d
}

# Natural effects from the cell proportions, without any model
cell_effects <- function(d, scale) {
  stratum <- if (is.null(d$C1)) rep(0, nrow(d)) else d$C1
  e <- function(a, a_med) {
    sum(vapply(unique(stratum), function(s) {
      ds <- d[stratum == s, ]
      p_m <- mean(ds$M[ds$A == a_med])
      y <- function(m) mean(ds$Y[ds$A == a & ds$M == m])
      mean(stratum == s) * (p_m * y(1) + (1 - p_m) * y(0))
    }, numeric(1)))
  }
  v <- c(e(1, 1), e(1, 0), e(0, 0))
  if (scale == "RD") return(c(nie = v[1] - v[2], nde = v[2] - v[3]))
  if (scale == "OR") v <- v / (1 - v)
  c(nie = v[1] / v[2], nde = v[2] / v[3])
}

test_that("the naive estimates are the natural effects of the observed data (#70)", {
  d <- exact_data()
  d1 <- exact_data(confounder = TRUE)
  for (scale in c("OR", "RR", "RD")) {
    # Without a confounder the models are saturated, so the match is exact
    expect_equal(unlist(compute_naive_effects(d, "A", "M", "Y", NULL, scale)),
                 cell_effects(d, scale), tolerance = 1e-6, info = scale)
    expect_equal(unlist(compute_naive_effects(d1, "A", "M", "Y", "C1", scale)),
                 cell_effects(d1, scale), tolerance = 0.02, info = scale)
  }
})

test_that("the bounds shrink to the naive estimates without misclassification (#70)", {
  region <- list(sn0_range = c(0.9999, 1), sp0_range = c(0.9999, 1),
                 psi_sn_range = c(1, 1.0001), psi_sp_range = c(1, 1.0001))
  for (type in c("exposure", "mediator")) {
    for (scale in c("OR", "RR", "RD")) {
      b <- bound_ne(
        data = exact_data(), exposure = "A", mediator = "M", outcome = "Y",
        confounders = NULL, misclassified_variable = type, sensitivity_region = region,
        effect_scale = scale, n_grid = 10, bootstrap = FALSE, verbose = FALSE
      )
      info <- paste(type, scale)
      expect_lt(max(abs(c(b@NIE_lower, b@NIE_upper) - b@naive_estimates$nie)), 0.002, label = info)
      expect_lt(max(abs(c(b@NDE_lower, b@NDE_upper) - b@naive_estimates$nde)), 0.002, label = info)
    }
  }
})

test_that("an empty exposure-by-mediator cell still gives naive estimates", {
  d <- exact_data()
  d <- d[!(d$A == 1 & d$M == 0), ]
  naive <- expect_no_warning(compute_naive_effects(d[c("A", "M", "Y")], "A", "M", "Y", NULL, "RD"))
  expect_true(all(is.finite(unlist(naive))))
})

test_that("a redundant confounder changes nothing", {
  d <- exact_data(confounder = TRUE)
  d$copy <- d$C1
  d$constant <- 1
  one <- compute_naive_effects(d, "A", "M", "Y", "C1", "OR")
  expect_equal(compute_naive_effects(d, "A", "M", "Y", c("C1", "copy", "constant"), "OR"), one)
})

test_that("a constant exposure gives no naive estimates", {
  d <- transform(exact_data(), A = 1)
  naive <- compute_naive_effects(d[c("A", "M", "Y")], "A", "M", "Y", NULL, "OR")
  expect_true(all(is.na(unlist(naive))))
})
