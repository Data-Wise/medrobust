test_that("the \"sobol\" search reaches every part of the region", {
  x <- generate_sobol_sequence(10000, 4)
  part <- function(col, k) cut(x[, col], seq(0, 1, length.out = k + 1))
  # With bases 3, 4, 5 and 6 most of these cells stayed empty at any n
  expect_gt(min(table(part(1, 3), part(4, 6))), 400)
  expect_gt(min(table(part(2, 4), part(4, 6))), 300)
  r <- cor(x)
  expect_lt(max(abs(r[upper.tri(r)])), 0.02)
})
