# The band of sensitivity_plot() (#67): with a search that uses each parameter
# value once ("lhs", the default, and "sobol"), neighboring values are grouped,
# so that the band has a width.

band_bounds <- function(method, n_grid = 10) {
  set.seed(123)
  sim <- simulate_dm_data(
    n = 500,
    true_params = list(beta_AM = 0.4, theta_AY = 0.4, theta_MY = 0.4),
    dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
    misclass_type = "exposure", confounders = 0
  )
  set.seed(1)
  bound_ne(
    data = sim@observed, exposure = "A_star", mediator = "M", outcome = "Y",
    confounders = NULL, misclassified_variable = "exposure",
    sensitivity_region = list(
      sn0_range = c(0.70, 0.95), sp0_range = c(0.70, 0.95),
      psi_sn_range = c(1.0, 2.5), psi_sp_range = c(0.8, 1.2)
    ),
    n_grid = n_grid, grid_method = method, bootstrap = FALSE, verbose = FALSE
  )
}

band_of <- function(p, layer = 1) ggplot2::ggplot_build(p)$data[[layer]]

test_that("the band has a width and holds every compatible set", {
  for (method in c("lhs", "sobol")) {
    b <- band_bounds(method)
    sets <- b@compatible_sets
    for (param in c("psi_sn", "psi_sp", "sn0", "sp0")) {
      for (effect in c("NIE", "NDE")) {
        info <- paste(method, param, effect)
        band <- band_of(sensitivity_plot(b, param = param, effect = effect))
        expect_true(all(band$ymax > band$ymin), info = info)
        # Every set lies in the band drawn at its own parameter value
        lower <- vapply(sets[[param]], function(v) {
          i <- findInterval(v, band$x[c(TRUE, FALSE)])
          band$ymin[2 * i - 1]
        }, numeric(1))
        upper <- vapply(sets[[param]], function(v) {
          i <- findInterval(v, band$x[c(TRUE, FALSE)])
          band$ymax[2 * i - 1]
        }, numeric(1))
        expect_true(all(sets[[effect]] >= lower & sets[[effect]] <= upper), info = info)
        # The band spans the values searched and the overall bounds, no more
        expect_equal(range(band$x), range(sets[[param]]), info = info)
        expect_equal(min(band$ymin), min(sets[[effect]]), info = info)
        expect_equal(max(band$ymax), max(sets[[effect]]), info = info)
      }
    }
  }
})

test_that("a search that repeats the values keeps one point per value", {
  b <- band_bounds("regular")
  sets <- b@compatible_sets
  p <- sensitivity_plot(b, param = "psi_sn", effect = "NDE")
  band <- band_of(p)
  expect_equal(band$x, sort(unique(sets$psi_sn)))
  expect_equal(band$ymin, as.numeric(tapply(sets$NDE, sets$psi_sn, min)))
  expect_equal(band$ymax, as.numeric(tapply(sets$NDE, sets$psi_sn, max)))
  expect_null(p$labels$caption)
})

test_that("the caption says when values are grouped", {
  p <- sensitivity_plot(band_bounds("lhs"), param = "psi_sn")
  expect_match(p$labels$caption, "at least 20 compatible\nsets")
})

test_that(".band_groups() groups only values that are not repeated", {
  expect_equal(.band_groups(rep(c(3, 1, 2), each = 20)), rep(c(3L, 1L, 2L), each = 20))
  # Repeated values stay exact, also when few sets are left at each
  expect_equal(.band_groups(rep(1:4, times = c(9, 18, 12, 15))),
               rep(1:4, times = c(9, 18, 12, 15)))
  # 100 values used once: 5 groups of 20, in the order of the values
  g <- .band_groups(100:1)
  expect_equal(as.integer(table(g)), rep(20L, 5))
  expect_equal(g, rev(rep(1:5, each = 20)))
  # Never more than 20 groups; equal values are never split
  expect_equal(max(.band_groups(seq_len(2500))), 20L)
  x <- rep(1:40, times = rep(c(1, 5), 20))
  expect_true(all(tapply(.band_groups(x), x, function(v) length(unique(v))) == 1))
  # Fewer than 40 sets make one group
  expect_equal(.band_groups(c(0.1, 0.5, 0.3)), c(1L, 1L, 1L))
})

test_that("a plot without any effect stops with a clear message", {
  b <- band_bounds("lhs")
  sets <- b@compatible_sets
  sets$NDE <- NA_real_
  b@compatible_sets <- sets
  expect_error(sensitivity_plot(b), "No compatible parameter sets with both effects")
})
