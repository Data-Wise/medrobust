# Cells with too few rows are untested, not falsified or compatible (#35)

region <- list(sn0_range = c(0.85, 0.95), sp0_range = c(0.85, 0.95),
               psi_sn_range = c(0.9, 1.2), psi_sp_range = c(0.9, 1.2))
psi <- list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1)
untested <- "insufficient_stratum_support"

simulated <- function(type, n = 1000, conf_type = "binary") {
  simulate_dm_data(
    n = n,
    true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5),
                       baseline_M = -0.5, baseline_Y = -0.5),
    dm_params = psi, misclass_type = type, confounders = 1,
    confounder_params = list(type = conf_type, effect_on_A = 0.3,
                             effect_on_M = 0.3, effect_on_Y = 0.3), seed = 3
  )@observed
}
vars <- function(type) {
  if (type == "exposure") c("A_star", "M", "Y") else c("A", "M_star", "Y")
}
fit <- function(d, type, ..., confounders = "C1", grid_method = "lhs", verbose = FALSE) {
  v <- vars(type)
  bound_ne(d, v[1], v[2], v[3], confounders = confounders, misclassified_variable = type,
           sensitivity_region = region, n_grid = 10, grid_method = grid_method,
           verbose = verbose, ...)
}
check <- function(d, type, ..., confounders = "C1", psi_test = psi) {
  v <- vars(type)
  check_compatibility(d, v[1], v[2], v[3], confounders = confounders, psi = psi_test,
                      misclassified_variable = type, ...)
}
# A third confounder level whose one cell (Y = 0, and M = 0 or A = 0) has n rows
with_thin_level <- function(d, type, n) {
  v <- vars(type)
  cells <- if (type == "exposure") v[2:3] else v[1]
  extra <- d[d$C1 == 0, ]
  extra$C1 <- 2
  thin <- Reduce(`&`, lapply(cells, function(x) extra[[x]] == 0))
  rbind(d, extra[!thin, ], extra[which(thin)[seq_len(n)], ])
}

for (type in c("exposure", "mediator")) {
  test_that(paste("a continuous confounder is reported as untested:", type), {
    d <- simulated(type, n = 300, conf_type = "continuous")
    signaled <- NULL
    expect_warning(
      b <- withCallingHandlers(fit(d, type), medrobust_infeasible = function(c) signaled <<- c),
      "300 groups for 300 rows"
    )
    expect_identical(b@reason, untested)
    expect_identical(signaled$reason, untested)
    expect_no_match(conditionMessage(signaled), "widening")
    expect_identical(b@falsified_proportion, NA_real_)
    expect_identical(c(b@n_evaluated, b@n_compatible), c(0L, 0L))
    expect_true(all(is.na(c(b@NIE_lower, b@NIE_upper, b@NDE_lower, b@NDE_upper))))
    expect_true(is.finite(b@naive_estimates$nie))
    expect_identical(nrow(extract_falsified_region(b)), 0L)

    expect_warning(cc <- check(d, type), "300 groups for 300 rows")
    expect_identical(cc@compatible, NA)
    expect_identical(cc@reason, untested)
    expect_identical(cc@n_constraints_total, 0L)
    expect_identical(cc@n_untested_cells, if (type == "exposure") 1200L else 600L)
    expect_null(cc@implied_probabilities)
  })

  test_that(paste("one thin cell is enough, and its size decides:", type), {
    d <- simulated(type)
    for (n in c(0, 4)) {
      thin <- with_thin_level(d, type, n)
      expect_warning(b <- fit(thin, type), paste0("C1 = 2 \\(n = ", n, "\\)"))
      expect_identical(b@reason, untested)
      expect_warning(cc <- check(thin, type), "1 of ")
      expect_identical(cc@compatible, NA)
      expect_identical(cc@n_untested_cells, 1L)
      expect_gt(cc@n_constraints_total, 0L)
    }
    enough <- with_thin_level(d, type, 5)
    expect_no_warning(b <- fit(enough, type))
    expect_false(identical(b@reason, untested))
    expect_gt(b@n_evaluated, 0L)
    expect_no_warning(cc <- check(enough, type))
    expect_identical(cc@n_untested_cells, 0L)
    expect_false(is.na(cc@compatible))
  })

  test_that(paste("min_cell_size sets the limit in every function:", type), {
    thin <- with_thin_level(simulated(type), type, 4)
    expect_no_warning(b <- fit(thin, type, min_cell_size = 4))
    expect_gt(b@n_evaluated, 0L)
    expect_identical(b@min_cell_size, 4L)
    expect_no_warning(cc <- check(thin, type, min_cell_size = 4))
    expect_identical(cc@n_untested_cells, 0L)
    n_cells <- if (type == "exposure") 12L else 6L
    expect_length(cc@stratum_details, n_cells)
    expect_false(anyNA(vapply(cc@stratum_details, `[[`, NA, "compatible")))
    # An empty cell is untested whatever the limit
    empty <- with_thin_level(simulated(type), type, 0)
    expect_warning(b <- fit(empty, type, min_cell_size = 1), "n = 0")
    expect_identical(b@reason, untested)
    # A higher limit
    expect_warning(b <- fit(simulated(type), type, min_cell_size = 900), "fewer than 900 rows")
    expect_identical(b@reason, untested)
  })

  test_that(paste("a violation in a tested cell is FALSE despite untested cells:", type), {
    thin <- with_thin_level(simulated(type), type, 4)
    bad <- list(sn0 = 0.51, sp0 = 0.5, psi_sn = 1, psi_sp = 1)
    expect_no_warning(cc <- check(thin, type, psi_test = bad))
    expect_false(cc@compatible)
    expect_identical(cc@n_untested_cells, 1L)
  })
}

test_that("real falsification keeps its reason", {
  # A = 0, Y = 1 has no M_star = 1, which rejects every specificity below 1
  d <- rbind(
    data.frame(A = 0, Y = 1, M_star = rep(0, 10)),
    data.frame(A = 0, Y = 0, M_star = rep(c(0, 1), 10)),
    data.frame(A = 1, Y = rep(c(0, 1), each = 20), M_star = rep(c(0, 1), 20))
  )
  b <- fit(d, "mediator", confounders = NULL)
  expect_identical(b@reason, "infeasible_no_compatible_sets")
  expect_identical(b@falsified_proportion, 1)
  expect_output(print(b), "Infeasible: no compatible parameter sets")
  ci <- bound_ci(b, d, "A", "M_star", "Y", NULL, "mediator", n_boot = 5)
  expect_identical(ci$NIE_reason, "infeasible_no_compatible_sets")
})

test_that("a small sample without confounders is untested, with fitting advice", {
  d <- simulated("mediator")[1:6, ]
  d$A <- c(0, 0, 0, 1, 1, 1)
  w <- expect_warning(
    suppressWarnings(b <- fit(d, "mediator", confounders = NULL), classes = "simpleWarning"),
    "2 of 2 cells"
  )
  expect_no_match(conditionMessage(w), "confounder")
  expect_identical(b@reason, untested)
  expect_warning(cc <- check(d, "mediator", confounders = NULL), "2 of 2 cells")
  expect_identical(cc@compatible, NA)
})

test_that("the reason reaches bound_ci(), the printout, the summaries and the plot", {
  d <- simulated("mediator", n = 300, conf_type = "continuous")
  b <- suppressWarnings(fit(d, "mediator"))
  ci <- bound_ci(b, d, "A", "M_star", "Y", "C1", "mediator", n_boot = 5)
  expect_identical(ci$NIE_reason, untested)
  expect_identical(ci$NDE_reason, untested)
  expect_true(all(is.na(ci$NIE)))

  expect_output(print(b), "Not tested: some cells have fewer than 5 rows")
  expect_no_match(capture.output(print(b)), "NA%|Infeasible")
  expect_no_error(capture.output(summary(b)))
  expect_identical(as.data.frame(b)$falsified_proportion, NA_real_)
  expect_error(falsification_summary(b), "fewer than 5 rows")
  for (type in c("bounds", "heatmap", "contour")) {
    expect_error(sensitivity_plot(b, param = c("sn0", "sp0")[seq_len(1 + (type != "bounds"))],
                                  plot_type = type), "fewer than 5 rows")
  }
  expect_output(suppressWarnings(fit(d, "mediator", verbose = TRUE)), "Not tested")

  cc <- suppressWarnings(check(d, "mediator"))
  expect_output(print(cc), "RESULT: Not tested \\[NA\\]")
  expect_output(print(cc), "600")
  expect_no_error(capture.output(summary(cc)))
})

test_that("bound_ci() applies the limit stored in the bounds", {
  thin <- with_thin_level(simulated("mediator"), "mediator", 12)
  fails <- function(limit) {
    .endpoint_se(function(d) .effect_at_psi_mediator(
      d, "A", "M_star", "Y", "C1", 0.95, 0.95, 1, 1, "OR", min_cell_size = limit
    ), thin, "nie", n_boot = 40, seed = 1) |> attr("n_failed")
  }
  expect_gt(fails(12), fails(1))
  d <- simulated("mediator")
  b <- fit(d, "mediator")
  ci <- function(b) bound_ci(b, d, "A", "M_star", "Y", "C1", "mediator", n_boot = 5, seed = 1)
  expect_null(ci(b)$NIE_reason)
  b@min_cell_size <- 900L
  expect_warning(low <- ci(b), class = "medrobust_lost_resamples")
  expect_match(low$NIE_reason, "endpoint_se_na")
})

test_that("the bootstrap is skipped when nothing was tested, and passes the limit on", {
  d <- simulated("mediator", n = 300, conf_type = "continuous")
  with_mocked_bindings(
    expect_warning(b <- fit(d, "mediator", bootstrap = TRUE), "300 groups"),
    compute_bootstrap_ci = function(...) stop("the bootstrap ran")
  )
  expect_null(b@bootstrap_results)

  # bound_ne() -> bootstrap -> BCa -> bound_ne() all use the same limit
  d <- simulated("mediator")
  limits <- integer(0)
  original <- bound_ne
  refit <- fit(d, "mediator")
  local_mocked_bindings(bound_ne = function(...) {
    limits <<- c(limits, list(...)$min_cell_size)
    refit
  })
  suppressWarnings(original(
    d[1:300, ], "A", "M_star", "Y", "C1", "mediator", region, n_grid = 10, verbose = FALSE,
    min_cell_size = 7, bootstrap = TRUE, bootstrap_reps = 3, bootstrap_method = "bca",
    grid_method = "lhs"                            # "edges" does not call bound_ne() again
  ))
  expect_identical(length(limits), 3L + 1L + 200L)
  expect_true(all(limits == 7L))
})

test_that("bootstrap samples with thin cells count as failed, without a warning each", {
  d <- simulated("mediator")
  w <- capture_warnings(res <- compute_bootstrap_ci(
    d, "A", "M_star", "Y", "C1", "mediator", region, 10, "OR", 10, 0.95,
    FALSE, NULL, FALSE, min_cell_size = 900
  ))
  expect_identical(res$n_failed, 10L)
  expect_no_match(w, "tested no parameter set")
})

test_that("test_multiple_hypotheses() counts the untested cells", {
  thin <- with_thin_level(simulated("mediator"), "mediator", 4)
  out <- suppressWarnings(test_multiple_hypotheses(
    thin, "A", "M_star", "Y", "C1", list(
      good = psi, bad = list(sn0 = 0.51, sp0 = 0.5, psi_sn = 1, psi_sp = 1)
    ), "mediator"
  ))
  expect_identical(out$compatible, c(NA, FALSE))
  expect_identical(out$n_untested, c(1L, 1L))
})

test_that("data without a complete row give no verdict", {
  d <- simulated("exposure")[1:20, ]
  d$C1 <- NA
  expect_warning(cc <- check(d, "exposure"), "no complete rows")
  expect_identical(cc@compatible, NA)
})

test_that("min_cell_size must be a whole number of at least 1", {
  d <- simulated("mediator")
  for (bad in list(0, 2.5, NA, "5", c(5, 6), Inf, 3e9, NULL)) {
    expect_error(fit(d, "mediator", min_cell_size = bad), "min_cell_size")
    expect_error(check(d, "mediator", min_cell_size = bad), "min_cell_size")
  }
})

test_that("cell counts match a direct count, for factor and several confounders", {
  d <- data.frame(A = c(0, 0, 1, 0, 1, 1, 1), C1 = factor(c("a", "a", "a", "b", "b", "b", "b"),
                  levels = c("a", "b", "unused")), C2 = c(1, 1, 1, 2, 2, 2, 3))
  s <- thin_cells(d, "A", c("C1", "C2"), 2)
  expect_identical(c(s$n_cells, s$n_groups, s$n_rows), c(6L, 3L, 7L))
  got <- with(s$thin, paste(A, C1, C2, s$size))
  expect_setequal(got, c("1 a 1 1", "0 b 2 1", "0 b 3 0", "1 b 3 1"))
})

for (type in c("exposure", "mediator")) {
  test_that(paste("a column name used inside the package changes nothing:", type), {
    d <- simulated(type)
    v <- c(vars(type), "C1")
    all_results <- function(d, v) {
      b <- bound_ne(d, v[1], v[2], v[3], v[4], type, region, n_grid = 10, verbose = FALSE)
      ci <- bound_ci(b, d, v[1], v[2], v[3], v[4], type, n_boot = 3, seed = 1)
      cc <- check_compatibility(d, v[1], v[2], v[3], v[4], psi, type)
      list(b@compatible_sets, b@naive_estimates, ci, cc@compatible, cc@implied_probabilities)
    }
    expected <- all_results(d, v)
    expect_gt(nrow(expected[[1]]), 0L)
    for (name in c("s", "a", "n", "stratum_id")) {
      for (j in seq_along(v)) {
        renamed <- d
        names(renamed)[names(d) == v[j]] <- name
        expect_equal(all_results(renamed, replace(v, j, name)), expected,
                     info = paste(v[j], "->", name))
      }
    }
    # Also as a column the model does not use
    expect_equal(all_results(cbind(d, s = 1, a = 0, n = 2, stratum_id = 9), v), expected)
  })
}

test_that("the warning shows the size of a cell when a confounder is called n", {
  thin <- with_thin_level(simulated("mediator"), "mediator", 4)
  names(thin)[names(thin) == "C1"] <- "n"
  expect_warning(fit(thin, "mediator", confounders = "n"), "A = 0, n = 2 \\(n = 4\\)")
})
