# grid_method = "edges" (#82): the bounds lie on edges of the region or on limits set
# by the data, which a sample of the region does not reach.

region_of <- function(sn0 = c(0.7, 0.95), sp0 = c(0.8, 0.98), psi_sn = c(0.5, 2), psi_sp = c(1, 1)) {
  suppressWarnings(sensitivity_region(sn0_range = sn0, sp0_range = sp0, psi_sn_range = psi_sn,
                                      psi_sp_range = psi_sp))
}
gest_region <- region_of(c(0.3, 0.7), c(0.9, 0.99), c(1, 3))

# One row per person from counts [exposure, mediator, outcome, group]
rows_of <- function(counts) {
  if (length(dim(counts)) == 3) dim(counts) <- c(dim(counts), 1)
  cell <- expand.grid(A = 0:1, M = 0:1, Y = 0:1, C1 = seq_len(dim(counts)[4]))
  d <- cell[rep(seq_len(nrow(cell)), as.vector(counts)), ]
  rownames(d) <- NULL
  d
}
fit_edges <- function(d, type = "mediator", region, scale = "OR", confounders = "C1", ...) {
  suppressWarnings(bound_ne(d, "A", "M", "Y", confounders, type, region, n_grid = 10, effect_scale = scale,
                            grid_method = "edges", verbose = FALSE, ...))
}
limits_of <- function(b) c(b@NIE_lower, b@NIE_upper, b@NDE_lower, b@NDE_upper)

# Expected counts under a mechanism, large enough for rounding not to matter
true_counts <- function(type, sn, sp, n = 1e6) {
  p <- array(0, c(2, 2, 2, 2))
  for (c in 1:2) for (a in 0:1) for (m in 0:1) for (y in 0:1) {
    pa <- c(0.4, 0.6)[c]
    pm <- plogis(-0.8 + 0.7 * a + 0.4 * (c == 2))
    py <- plogis(-1.2 + 0.4 * a + 0.8 * m + 0.3 * (c == 2))
    q <- 0.5 * (if (a) pa else 1 - pa) * (if (m) pm else 1 - pm) * (if (y) py else 1 - py)
    true <- if (type == "mediator") m else a
    for (o in 0:1) {
      r <- if (true) sn[y + 1] else 1 - sp[y + 1]
      r <- q * (if (o) r else 1 - r)
      if (type == "mediator") p[a + 1, o + 1, y + 1, c] <- p[a + 1, o + 1, y + 1, c] + r
      else p[o + 1, m + 1, y + 1, c] <- p[o + 1, m + 1, y + 1, c] + r
    }
  }
  round(p * n)
}
true_effects <- function(scale) {
  e <- function(a, a2) mean(vapply(1:2, function(c) {
    pm <- plogis(-0.8 + 0.7 * a2 + 0.4 * (c == 2))
    py <- plogis(-1.2 + 0.4 * a + 0.8 * 0:1 + 0.3 * (c == 2))
    (1 - pm) * py[1] + pm * py[2]
  }, numeric(1)))
  f <- list(OR = function(x, y) x / (1 - x) / (y / (1 - y)), RR = `/`, RD = `-`)[[scale]]
  c(NIE = f(e(1, 1), e(1, 0)), NDE = f(e(1, 0), e(0, 0)))
}

test_that("the count-based effects and verdicts equal those of the other searches", {
  set.seed(1)
  for (type in c("mediator", "exposure")) for (scale in c("OR", "RR", "RD")) {
    d <- rows_of(true_counts(type, c(0.85, 0.9), c(0.9, 0.9), 2e4))
    region <- region_of(c(0.5, 0.99), c(0.5, 0.99), c(0.5, 2), c(0.5, 2))
    old <- bound_ne(d, "A", "M", "Y", "C1", type, region, n_grid = 10, effect_scale = scale, verbose = FALSE)
    new <- fit_edges(d, type, region, scale)
    expect_equal(new@evaluated_sets$compatible, old@evaluated_sets$compatible)
    expect_gt(old@n_compatible, 10)
    expect_lt(old@n_compatible, 100)
    expect_equal(as.matrix(new@compatible_sets), as.matrix(old@compatible_sets),
                 tolerance = 1e-7, ignore_attr = TRUE)
  }
})

test_that("the bounds of gesthtn are found, and no other search is wider", {
  b <- bound_ne(gesthtn, "A", "M_star", "Y", "C1", "mediator", gest_region, n_grid = 10,
                grid_method = "edges", verbose = FALSE) |> suppressWarnings()
  expect_equal(round(limits_of(b), 3), c(1.032, 1.579, 0.846, 1.295))
  # The lowest direct effect: least sensitive, not differential, and at the limit of the data
  low <- b@extremes[b@extremes$bound == "NDE_lower", ]
  expect_equal(c(low$sn0, low$psi_sn), c(0.3, 1))
  n <- table(gesthtn$A, gesthtn$M_star, gesthtn$Y, gesthtn$C1)
  expect_equal(low$sp0, 1 - min(n[, "1", "0", ] / (n[, "0", "0", ] + n[, "1", "0", ])))
  # NIE x NDE is the total effect, whatever the mechanism
  expect_equal(b@NIE_lower * b@NDE_upper, b@NIE_upper * b@NDE_lower)
})

test_that("no point of a dense grid is outside the bounds, and every bound is attained", {
  for (type in c("mediator", "exposure")) for (scale in c("OR", "RR", "RD")) {
    counts <- true_counts(type, c(0.8, 0.85), c(0.9, 0.9), 1e4)
    region <- region_of(c(0.7, 0.95), c(0.7, 0.98), c(0.6, 1.8), c(0.7, 1.5))
    d <- rows_of(counts)
    b <- fit_edges(d, type, region, scale)

    # The region itself, without the map to the compatible part
    prob <- .edge_problem(.cell_counts(d, "A", "M", "Y", "C1"), type, region)
    grid <- expand.grid(sn0 = seq(0.7, 0.95, length.out = 16), sp0 = seq(0.7, 0.98, length.out = 16),
                        psi_sn = seq(0.6, 1.8, length.out = 16), psi_sp = seq(0.7, 1.5, length.out = 16))
    grid <- grid[grid$sn0 >= prob$sn_min[1] & grid$sp0 >= prob$sp_min[1] &
                   .scale_odds(grid$sn0, grid$psi_sn) >= prob$sn_min[2] &
                   .scale_odds(grid$sp0, grid$psi_sp) >= prob$sp_min[2], ]
    expect_gt(nrow(grid), 1000)
    e <- .edge_effects(.edge_means(grid, prob)$means, scale)
    expect_true(all(c(-1, 1, -1, 1) * (limits_of(b) - c(range(e$NIE), range(e$NDE))) >= -1e-9))

    # The code behind bound_ci() gives the same effect just inside each extreme
    one <- if (type == "mediator") .effect_at_psi_mediator else .effect_at_psi_exposure
    u <- as.matrix(b@extremes[startsWith(names(b@extremes), "position_")])
    inside <- .edge_map(pmin(pmax(u, 1e-7), 1 - 1e-7), prob)
    attained <- vapply(1:4, function(i) {
      x <- do.call(one, c(list(d, "A", "M", "Y", "C1"), lapply(inside, `[`, i), list(effect_scale = scale)))
      if (i <= 2) x$nie else x$nde
    }, numeric(1))
    expect_equal(attained, limits_of(b), tolerance = 1e-4)
  }
})

test_that("the bounds contain the truth", {
  for (type in c("mediator", "exposure")) for (scale in c("OR", "RR", "RD")) {
    b <- fit_edges(rows_of(true_counts(type, c(0.8, 0.8), c(0.9, 0.9), 4e4)), type, region_of(), scale)
    truth <- true_effects(scale)
    expect_true(b@NIE_lower < truth[["NIE"]] && truth[["NIE"]] < b@NIE_upper)
    expect_true(b@NDE_lower < truth[["NDE"]] && truth[["NDE"]] < b@NDE_upper)
  }
})

# --- special cases ------------------------------------------------------------

one_group <- function(share, n = c(300, 200)) {
  counts <- array(0, c(2, 2, 2))
  for (a in 1:2) for (y in 1:2) counts[a, , y] <- n[y] * c(1 - share[a, y], share[a, y])
  round(counts)
}

test_that("a bound that is truly infinite is reported as 0 or Inf", {
  d <- rows_of(one_group(rbind(c(0.55, 0.60), c(0.40, 0.35))))
  region <- region_of(c(0.5, 0.95), c(0.5, 0.95), c(0.5, 2), c(0.5, 2))
  b <- fit_edges(d, region = region, confounders = NULL)
  expect_equal(limits_of(b), c(0, Inf, 0, Inf))
  expect_true(all(b@extremes$infinite))
  expect_output(print(b), "true limit")
  ci <- bound_ci(b, d, "A", "M", "Y", n_boot = 10, seed = 1)
  expect_equal(unname(ci$NDE[c("ci_lower", "ci_upper")]), c(0, Inf))
  expect_match(ci$NDE_reason, "infinite_bound")
  # A difference of means stays finite
  rd <- fit_edges(d, region = region, confounders = NULL, scale = "RD")
  expect_true(all(is.finite(limits_of(rd))))
  expect_false(any(rd@extremes$infinite))
})

test_that("a cell without a recorded 1 needs perfect specificity", {
  counts <- one_group(rbind(c(0.10, 0.20), c(0, 0.30)))
  d <- rows_of(counts)
  below <- fit_edges(d, region = region_of(c(0.6, 0.95), c(0.8, 0.99)), confounders = NULL)
  expect_true(all(is.na(limits_of(below))))
  expect_identical(below@reason, "infeasible_no_compatible_sets")
  expect_identical(below@data_limits$cell[3], "A = 1")
  expect_equal(below@data_limits$lower_limit[3], 1)

  reaching <- region_of(c(0.6, 0.95), c(0.8, 1))
  b <- fit_edges(d, region = reaching, confounders = NULL)
  expect_equal(b@extremes$sp0, rep(1, 4))
  # The code behind bound_ci() on a grid of the other two parameters
  grid <- expand.grid(sn0 = seq(0.6, 0.95, length.out = 8), psi = seq(0.5, 2, length.out = 8))
  e <- Map(function(sn0, psi) .effect_at_psi_mediator(d, "A", "M", "Y", NULL, sn0, 1, psi, 1), grid$sn0, grid$psi)
  e <- e[!vapply(e, is.null, logical(1))]
  expect_gt(length(e), 30)
  expect_equal(limits_of(b), c(range(vapply(e, `[[`, 0, "nie")), range(vapply(e, `[[`, 0, "nde"))),
               tolerance = 1e-6)
})

test_that("a combination without rows sets no limit", {
  counts <- array(c(200, 150, 60, 70, 80, 60, 40, 50, 210, 160, 50, 60, 0, 70, 0, 40), c(2, 2, 2, 2))
  counts[1, , 2, 2] <- 0
  b <- fit_edges(rows_of(counts), region = region_of(c(0.6, 0.95), c(0.6, 0.95)))
  expect_true(all(is.finite(limits_of(b))))
  q <- counts[, 2, , ] / (counts[, 1, , ] + counts[, 2, , ])
  expect_equal(b@data_limits$lower_limit[2], max(q[, 2, ], na.rm = TRUE))
})

test_that("an uninformative part of the region gives a warning and no error", {
  d <- rows_of(one_group(rbind(c(0.5, 0.5), c(0.5, 0.5))))
  all_out <- region_of(c(0.5, 0.504), c(0.5, 0.504), c(1, 1))
  expect_warning(b <- bound_ne(d, "A", "M", "Y", NULL, "mediator", all_out, n_grid = 10,
                               grid_method = "edges", verbose = FALSE),
                 class = "medrobust_uninformative")
  expect_true(all(is.na(limits_of(b))))
  expect_identical(b@reason, "no_defined_effect")
  expect_output(print(b), "not defined")
  ci <- bound_ci(b, d, "A", "M", "Y", n_boot = 5)
  expect_identical(ci$NIE_reason, "no_defined_effect")

  part <- fit_edges(d, region = region_of(c(0.5, 0.9), c(0.5, 0.9), c(1, 1)), confounders = NULL)
  expect_equal(limits_of(part), rep(1, 4), tolerance = 1e-6)      # no effect is a valid bound
})

test_that("bounds are reported when no sampled set is compatible", {
  # Compatible only where sp0 is above 0.9797, 2% of its range
  d <- rows_of(one_group(rbind(c(0.0200, 0.40), c(0.0201, 0.45)), n = c(60000, 20000)))
  region <- region_of(c(0.41, 0.95), c(0.05, 0.981), c(1.2, 1.4))
  b <- fit_edges(d, region = region, confounders = NULL)
  expect_identical(b@n_compatible, 0L)
  expect_equal(b@falsified_proportion, 1)
  expect_true(all(is.finite(limits_of(b))))
  expect_null(b@reason)
  expect_output(print(b), "separate")
  expect_true(all(is.finite(unlist(bound_ci(b, d, "A", "M", "Y", n_boot = 5, seed = 1)$NDE))))
  expect_error(sensitivity_plot(b), "larger n_grid")
  expect_error(falsification_summary(b, plot = FALSE), "larger n_grid")
})

test_that("check_compatibility() accepts every parameter set behind a bound", {
  for (type in c("mediator", "exposure")) {
    d <- rows_of(true_counts(type, c(0.8, 0.85), c(0.9, 0.9), 1e4))
    b <- fit_edges(d, type, region_of(c(0.5, 0.99), c(0.5, 0.99), c(0.5, 2), c(0.5, 2)))
    for (i in 1:4) {
      psi <- as.list(b@extremes[i, c("sn0", "sp0", "psi_sn", "psi_sp")])
      expect_true(check_compatibility(d, "A", "M", "Y", "C1", psi = psi,
                                      misclassified_variable = type)@compatible)
    }
  }
})

test_that("a limit at Y = 1 also limits the baseline sensitivity and specificity", {
  # Sn1 >= 0.60 with psi_sn <= 1.2 needs sn0 >= 0.5556; Sp1 >= 0.90 with psi_sp <= 1.1 needs sp0 >= 0.8911
  d <- rows_of(one_group(rbind(c(0.20, 0.60), c(0.25, 0.10)), n = c(1000, 1000)))
  region <- region_of(c(0.3, 0.9), c(0.75, 0.98), c(0.8, 1.2), c(0.9, 1.1))
  b <- fit_edges(d, region = region, confounders = NULL)
  expect_equal(min(b@extremes$sn0), 0.6 / (0.6 + 1.2 * 0.4))
  expect_true(all(b@extremes$sp0 >= 0.9 / (0.9 + 1.1 * 0.1) - 1e-9))
  for (i in 1:4) {
    psi <- as.list(b@extremes[i, c("sn0", "sp0", "psi_sn", "psi_sp")])
    expect_true(check_compatibility(d, "A", "M", "Y", psi = psi,
                                    misclassified_variable = "mediator")@compatible)
  }
})

test_that("the bounds do not depend on the order of rows, groups or confounders", {
  d <- rows_of(true_counts("mediator", c(0.8, 0.85), c(0.9, 0.9), 1e4))
  set.seed(3)
  d$C2 <- rbinom(nrow(d), 1, 0.4)
  region <- region_of(c(0.5, 0.95), c(0.5, 0.95))
  fit <- function(d, conf) limits_of(suppressWarnings(bound_ne(
    d, "A", "M", "Y", conf, "mediator", region, n_grid = 10, grid_method = "edges", verbose = FALSE)))
  state <- .Random.seed
  b <- fit(d, c("C1", "C2"))
  expect_identical(.Random.seed, state)
  d2 <- d[sample(nrow(d)), ]
  d2$C1 <- 3 - d2$C1
  expect_equal(fit(d2, c("C2", "C1")), b, tolerance = 1e-7)
})

test_that("the hard case of the review is found", {
  # Exposure, 8 groups, wide region: the largest NIE is on a narrow ridge near two faces.
  # 625 points and six optimizer starts gave a log odds ratio of 0.090.
  counts <- c(
    32.9847191771347, 27.135958534641, 60.7500225162832, 49.7614590868385, 12.9812965103356,
    9.71566173988187, 26.321899872858, 18.6675265456869, 84.1108005271275, 69.0584901970652,
    114.109911336502, 93.3606071212912, 24.1920360255506, 17.4240881126631, 36.1393491208207,
    24.9047810324988, 107.355264131554, 87.9136933812878, 89.364895628709, 73.0037350927036,
    18.7577110003615, 12.8186542348344, 17.1969071678064, 11.3987822846863, 35.6153961721509,
    29.1813365264513, 33.137457125347, 27.0791517424464, 6.96955466038562, 4.81603557686728,
    7.14160029657587, 4.77282578955998, 16.1049701481486, 13.2934005190143, 44.8623201167148,
    36.8197889237625, 9.70982419063574, 7.72237788363237, 29.7708570066513, 22.1177661398426,
    25.4996111145884, 20.966001977821, 43.2143603005214, 35.3857392718081, 9.21321617399536,
    6.82053519936524, 17.1906157878627, 12.0918629125688, 50.277310180858, 41.2969434399358,
    72.9991843114361, 59.7397732390762, 15.5016446020552, 11.2559701500012, 24.7825007532428,
    17.1818720737329, 11.0272707256546, 9.07866665987282, 22.4795134795333, 18.4213869215479,
    4.81751151241617, 3.65594740536379, 10.8113976460431, 7.74825096339058
  )
  region <- region_of(c(0.335504977906, 0.879003940311), c(0.542848231224, 0.944125450418),
                      c(0.774575730297, 7.229150723387), c(0.403050053655, 2.195017844066))
  prob <- .edge_problem(array(counts, c(2, 2, 2, 8)), "exposure", region)
  b <- .edge_values(.edge_search(prob, "OR"))
  expect_gt(log(b[["NIE_upper"]]), 0.384)
})

test_that("an object saved by version 0.5.0 still works", {
  # bound_ne() of 0.5.0 on gesthtn[1:1500, ], gest_region and n_grid = 10
  old <- readRDS(test_path("fixtures", "bounds-0.5.0.rds"))
  expect_error(S7::prop(old, "extremes"))
  expect_output(print(old), "Parameter sets evaluated")
  expect_output(summary(old), "Compatible Parameter Sets")
  expect_null(as.list(old)$extremes)
  expect_s3_class(sensitivity_plot(old), "ggplot")
  expect_s3_class(plot(old), "ggplot")
  expect_no_error(falsification_summary(old, plot = FALSE))
  ci <- suppressWarnings(bound_ci(old, gesthtn[1:1500, ], "A", "M_star", "Y", n_boot = 10, seed = 1))
  expect_equal(ci$NDE[["lower"]], old@NDE_lower)
})

test_that("a rare outcome is not mistaken for an infinite bound", {
  # Risk 2e-5 in the unexposed and 0.5 in the exposed, whatever the mediator
  counts <- array(c(5e5, 2e5, 5e5, 2e5, 10, 2e5, 10, 2e5), c(2, 2, 2))
  prob <- .edge_problem(array(counts, c(2, 2, 2, 1)), "mediator", region_of(psi_sn = c(1, 1)))
  e <- .edge_search(prob, "OR")
  expect_false(any(e$infinite))
  expect_equal(e$NDE[3:4], rep(50000, 2), tolerance = 1e-3)
})

test_that("data without events give NA or a stated limit, not an error", {
  region <- region_of(c(0.6, 0.95), c(0.6, 0.95))
  none <- rows_of(array(c(60, 50, 40, 50, 0, 0, 0, 0), c(2, 2, 2)))
  b <- fit_edges(none, region = region, confounders = NULL)
  expect_true(all(is.na(limits_of(b))))
  expect_identical(b@reason, "no_defined_effect")
  expect_equal(limits_of(fit_edges(none, region = region, confounders = NULL, scale = "RD")), rep(0, 4))

  # No events among the exposed: the NIE compares 0 with 0, the NDE is 0
  d <- rows_of(array(c(60, 50, 40, 50, 20, 0, 30, 0), c(2, 2, 2)))
  b <- fit_edges(d, region = region, confounders = NULL)
  expect_equal(limits_of(b), c(NA, NA, 0, 0))
  expect_identical(b@reason, "no_defined_effect")
  expect_output(print(b), "No bounds for the NIE")
  ci <- bound_ci(b, d, "A", "M", "Y", n_boot = 10, seed = 1)
  expect_true(all(is.na(ci$NIE[c("ci_lower", "ci_upper")])))
  expect_match(ci$NIE_reason, "no_defined_effect")

  # Few events: some resamples have none
  few <- rows_of(array(c(96, 104, 60, 100, 2, 1, 1, 1), c(2, 2, 2)))
  b <- fit_edges(few, region = region_of(c(0.6, 0.99), c(0.6, 0.99), psi_sp = c(0.5, 2)),
                 confounders = NULL, scale = "RD")
  expect_no_error(ci <- suppressWarnings(bound_ci(b, few, "A", "M", "Y", n_boot = 200, seed = 1)))
  expect_true(all(is.finite(ci$NDE)))
})

test_that("an extreme next to the uninformative part is found", {
  d <- rows_of(array(c(156, 217, 143, 193, 62, 100, 44, 85), c(2, 2, 2)))
  b <- fit_edges(d, region = region_of(c(0.408296, 0.663082), c(0.472271, 0.898019),
                                       c(0.558468, 1.764845), c(0.635275, 4.106147)), confounders = NULL)
  # An allowed point that a search by slopes alone misses
  at <- .effect_at_psi_mediator(d, "A", "M", "Y", NULL, 0.4807492, 0.52926829268293, 0.9180737, 4.106147)
  expect_gte(b@NDE_upper, at$nde - 1e-6)
})

# --- intervals, bootstrap and plots -------------------------------------------

test_that("the standard errors are those of the full search in every resample", {
  region <- region_of(c(0.3, 0.7), c(0.9, 0.99), c(1, 3))
  b <- suppressWarnings(bound_ne(gesthtn, "A", "M_star", "Y", "C1", "mediator", region, n_grid = 10,
                                 grid_method = "edges", verbose = FALSE))
  expect_no_warning(ci <- bound_ci(b, gesthtn, "A", "M_star", "Y", n_boot = 60, seed = 4))
  expect_equal(unname(c(ci$NIE[c("lower", "upper")], ci$NDE[c("lower", "upper")])), limits_of(b))
  expect_equal(unname(ci$NDE[c("n_used_lower", "n_used_upper")]), c(60, 60))

  counts <- .cell_counts(gesthtn, "A", "M_star", "Y", "C1")
  set.seed(4)
  drawn <- rmultinom(60, sum(counts), counts)
  full <- apply(drawn, 2, function(x) {
    .edge_values(.edge_search(.edge_problem(array(x, dim(counts)), "mediator", region), "OR"))
  })
  se <- unname(c(ci$NIE[c("se_lower", "se_upper")], ci$NDE[c("se_lower", "se_upper")]))
  expect_equal(se, unname(apply(full, 1, sd)), tolerance = 0.02)

  # With the error rates kept fixed, most resamples are lost at the limit of the data
  low <- b@extremes[3, ]
  kept <- vapply(1:60, function(i) {
    prob <- .edge_problem(array(drawn[, i], dim(counts)), "mediator", region)
    low$sp0 >= prob$sp_min[1] && low$sp0 >= prob$sp_min[2]
  }, logical(1))
  expect_lt(mean(kept), 0.8)
})

test_that("resamples without a compatible set are counted and give a warning", {
  d <- rows_of(true_counts("mediator", c(0.8, 0.8), c(0.95, 0.95), 600))
  # The upper limit of specificity is close to the lower limit of the data
  sp_low <- max(fit_edges(d, region = region_of())@data_limits$lower_limit[3:4])
  b <- fit_edges(d, region = region_of(sp0 = c(0.7, sp_low + 0.002)))
  expect_warning(ci <- bound_ci(b, d, "A", "M", "Y", n_boot = 40, seed = 1),
                 class = "medrobust_lost_resamples")
  expect_lt(ci$NDE[["n_used_lower"]], 36)
  expect_gt(ci$NDE[["n_used_lower"]], 2)
})

test_that("ci_method and both bootstrap intervals work", {
  d <- rows_of(one_group(rbind(c(0.30, 0.40), c(0.35, 0.50)), n = c(40, 30)))
  region <- region_of(c(0.7, 0.95), c(0.8, 0.98), c(1, 1.5))
  set.seed(1)
  b <- fit_edges(d, region = region, confounders = NULL, ci_method = "analytic", ci_n_boot = 10)
  expect_true(all(is.finite(b@analytic_ci$NDE)))
  for (method in c("percentile", "bca")) {
    b <- fit_edges(d, region = region, confounders = NULL, bootstrap = TRUE,
                   bootstrap_reps = 5, bootstrap_method = method)
    expect_true(all(is.finite(b@bootstrap_results@nde_lower_ci)))
    expect_true(all(is.finite(b@bootstrap_results@boot_nie_upper)))
  }
})

test_that("exposure resamples with a cell that is too small are not used", {
  counts <- true_counts("exposure", c(0.8, 0.85), c(0.9, 0.9), 400)
  drawn <- counts
  drawn[, 2, 2, 1] <- c(1, 3)
  e <- fit_edges(rows_of(counts), "exposure", region_of(), min_cell_size = 1)@extremes
  short <- .edge_short(list(counts, drawn), "exposure", region_of(), "OR", e, 5L)
  expect_true(all(is.finite(short[1, ])))
  expect_true(all(is.na(short[2, ])))
})

test_that("the bootstrap equals the full search, and copes with infinite bounds", {
  d <- rows_of(one_group(rbind(c(0.30, 0.40), c(0.35, 0.50)), n = c(40, 30)))
  region <- region_of(c(0.7, 0.95), c(0.8, 0.98), c(1, 1.5))
  fit <- .edge_fit(d, "A", "M", "Y", NULL, "mediator", region, "OR")
  jack <- .edge_jackknife(fit, "mediator", region, "OR", 1L)
  expect_equal(nrow(jack), nrow(d))
  left_out <- fit_edges(d[-1, ], region = region, confounders = NULL)
  expect_equal(unname(jack[1, ]), limits_of(left_out), tolerance = 1e-5)

  wide <- region_of(c(0.5, 0.95), c(0.5, 0.95), c(0.5, 2), c(0.5, 2))
  d <- rows_of(one_group(rbind(c(0.55, 0.60), c(0.40, 0.35))))
  for (method in c("percentile", "bca")) {
    b <- fit_edges(d, region = wide, confounders = NULL, bootstrap = TRUE, bootstrap_reps = 20,
                   bootstrap_method = method, parallel = TRUE)
    expect_equal(b@bootstrap_results@nde_upper_ci, c(Inf, Inf))
    expect_equal(b@bootstrap_results@nde_lower_ci, c(0, 0))
  }
})

test_that("sensitivity_plot() shows the bounds next to the band of the sample", {
  b <- suppressWarnings(bound_ne(gesthtn, "A", "M_star", "Y", "C1", "mediator", gest_region, n_grid = 30,
                                 grid_method = "edges", verbose = FALSE))
  p <- sensitivity_plot(b, "sn0", show_naive = FALSE, show_null = FALSE)
  lines <- unlist(lapply(p$layers, function(l) if (inherits(l$geom, "GeomHline")) l$data$yintercept))
  expect_equal(unname(lines), limits_of(b))
  expect_match(p$labels$caption, "Long-dashed")
  expect_s3_class(as.list(b)$extremes, "data.frame")
  expect_output(summary(b), "Lower Limits Set by the Data")
})

test_that("bound_ne() and power_analysis() use this search by default", {
  expect_identical(eval(formals(bound_ne)$grid_method)[1], "edges")

  # The bounds of a sampling search would change with n_grid
  power <- function(n_grid) {
    suppressWarnings(power_analysis(
      true_params = list(beta_AM = 0.5, theta_AY = 0.3, theta_MY = 0.8),
      dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1),
      misclass_type = "exposure", sample_sizes = 500, n_sim = 3, n_grid = n_grid,
      sensitivity_region = region_of(c(0.8, 0.95), c(0.8, 0.95), c(1, 2)), parallel = FALSE, verbose = FALSE
    ))@power_curve
  }
  expect_identical(power(10), power(20))
})

test_that("one undefined effect does not spoil the other", {
  d <- rows_of(array(c(60, 50, 40, 50, 20, 0, 30, 0), c(2, 2, 2)))
  region <- region_of(c(0.6, 0.95), c(0.6, 0.95))
  for (method in c("percentile", "bca")) {
    b <- fit_edges(d, region = region, confounders = NULL, bootstrap = TRUE, bootstrap_reps = 100,
                   bootstrap_method = method)
    r <- b@bootstrap_results
    expect_equal(c(r@nde_lower_ci, r@nde_upper_ci), rep(0, 4))
    expect_true(all(is.na(c(r@nie_lower_ci, r@nie_upper_ci))))
    expect_identical(r@n_failed, 0L)
  }

  draw <- function(effect) sensitivity_plot(b, "psi_sn", effect = effect, show_naive = FALSE)
  expect_no_warning(ggplot2::ggplot_build(draw("NDE")))
  expect_no_warning(p <- draw("both"))
  expect_match(p$labels$caption, "The NIE is not defined")
  expect_error(draw("NIE"), "not defined")
})

test_that("sensitivity_plot() names the infinite bounds that it cannot draw", {
  d <- rows_of(one_group(rbind(c(0.55, 0.60), c(0.40, 0.35))))
  b <- fit_edges(d, region = region_of(c(0.5, 0.95), c(0.5, 0.95), c(0.5, 2), c(0.5, 2)), confounders = NULL)
  caption <- function(effect) sensitivity_plot(b, "psi_sn", effect = effect)$labels$caption
  expect_match(caption("NDE"), "Not drawn, because infinite: NDE upper bound")
  expect_no_match(caption("NDE"), "NIE")
  expect_match(caption("both"), "NIE upper, NDE upper bound")
})
