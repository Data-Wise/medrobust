# 0/1 variables stored as a factor, character or logical give the results of
# 0/1 numbers (#72).

type_data <- local({
  set.seed(1)
  n <- 1000
  A <- rbinom(n, 1, 0.5)
  M <- rbinom(n, 1, plogis(-0.5 + A))
  Y <- rbinom(n, 1, plogis(-1 + 0.5 * A + M))
  data.frame(A, M, Y)
})

types <- list(factor = factor, character = as.character, logical = as.logical,
              reversed = function(x) factor(x, levels = c(1, 0)))

# Each variable in turn, stored as each type
stored_as <- function(check) {
  for (type in names(types)) {
    for (v in names(type_data)) {
      d <- type_data
      d[[v]] <- types[[type]](d[[v]])
      check(d, paste(v, "as", type))
    }
  }
}

type_bounds <- function(d, path) {
  bound_ne(
    data = d, exposure = "A", mediator = "M", outcome = "Y", confounders = NULL,
    misclassified_variable = path,
    sensitivity_region = list(sn0_range = c(0.9, 1), sp0_range = c(0.9, 1),
                              psi_sn_range = c(1, 1.2), psi_sp_range = c(1, 1.2)),
    n_grid = 10, bootstrap = FALSE, verbose = FALSE
  )
}

for (path in c("exposure", "mediator")) {
  local({
    path <- path
    test_that(paste("bound_ne() and bound_ci() accept every type,", path, "path"), {
      results <- function(d) {
        b <- type_bounds(d, path)
        list(b@compatible_sets, b@naive_estimates, b@NIE_lower, b@NDE_upper,
             bound_ci(b, d, "A", "M", "Y", NULL, path, n_boot = 5, seed = 1))
      }
      expected <- results(type_data)
      expect_gt(expected[[5]]$NDE[["se_lower"]], 0)
      stored_as(function(d, info) expect_equal(results(d), expected, info = info))
    })

    test_that(paste("check_compatibility() accepts every type,", path, "path"), {
      results <- function(d, sn0) {
        r <- check_compatibility(
          d, "A", "M", "Y", misclassified_variable = path,
          psi = list(sn0 = sn0, sp0 = sn0, psi_sn = 1.1, psi_sp = 1.1)
        )
        list(r@compatible, r@n_constraints_violated, r@implied_probabilities)
      }
      # One compatible and one incompatible parameter set
      expect_true(results(type_data, 0.97)[[1]])
      expect_false(results(type_data, 0.52)[[1]])
      for (sn0 in c(0.97, 0.52)) {
        expected <- results(type_data, sn0)
        stored_as(function(d, info) expect_equal(results(d, sn0), expected, info = info))
      }
    })
  })
}

test_that("other values stop with a clear message", {
  psi <- list(sn0 = 0.97, sp0 = 0.97, psi_sn = 1.1, psi_sp = 1.1)
  b <- type_bounds(type_data, "exposure")
  for (bad in list(type_data$A + 1, factor(type_data$A, labels = c("no", "yes")))) {
    d <- type_data
    d$A <- bad
    expect_error(check_compatibility(d, "A", "M", "Y", psi = psi), "'A' must be binary \\(0/1\\)")
    expect_error(bound_ci(b, d, "A", "M", "Y", NULL, "exposure"), "'A' must be binary \\(0/1\\)")
    expect_error(type_bounds(d, "exposure"), "must be binary \\(0/1\\)")
  }
})

test_that("every kind of missing value is treated as missing", {
  psi <- list(sn0 = 0.97, sp0 = 0.97, psi_sn = 1.1, psi_sp = 1.1)
  with_missing <- function(f) {
    d <- type_data
    d$A[1:20] <- NA
    d$A <- f(d$A)
    expect_warning(b <- type_bounds(d, "exposure"), "contains missing values")
    list(b@compatible_sets, bound_ci(b, d, "A", "M", "Y", NULL, "exposure", n_boot = 5, seed = 1),
         check_compatibility(d, "A", "M", "Y", psi = psi)@implied_probabilities)
  }
  expected <- with_missing(identity)
  expect_equal(with_missing(function(x) replace(as.numeric(x), is.na(x), NaN)), expected)
  expect_equal(with_missing(factor), expected)
  expect_equal(with_missing(function(x) addNA(factor(x))), expected)
})
