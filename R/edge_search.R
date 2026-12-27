# Search of the edges of the compatible set: grid_method = "edges".
# See SPEC-edge-search-2026-12-26.md (#82).
#
# With Sn_y + Sp_y > 1, a parameter set fits the observed proportions exactly when,
# for both outcomes y, Sp_y >= 1 - min(q) and Sn_y >= max(q). Here q is the share
# recorded as 1 in each cell with outcome y. The compatible part of the region is
# therefore the image of the cube [0, 1]^4, and its faces are the edges of the
# region or limits set by the data. The search looks for the extremes on that cube.

.edge_eligible <- 1e-6      # smallest probability of a group the effect conditions on
.edge_ineligible <- 1000    # value of the objective where the effect is not defined

#' Count the Rows in Each Cell
#'
#' @return Array of counts, \code{[exposure, mediator, outcome, group]}, with the
#'   confounder values of each group in the attribute \code{groups}.
#' @keywords internal
#' @noRd
.cell_counts <- function(data, exposure, mediator, outcome, confounders) {
  grouped <- dplyr::group_by(data, across(all_of(confounders)))
  groups <- as.data.frame(dplyr::group_keys(grouped))
  id <- factor(dplyr::group_indices(grouped), levels = seq_len(nrow(groups)))
  binary <- lapply(data[c(exposure, mediator, outcome)], factor, levels = 0:1)
  counts <- unclass(table(c(unname(binary), list(id))))
  counts <- array(as.numeric(counts), dim(counts))
  attr(counts, "groups") <- groups
  counts
}

#' Describe the Search Problem
#'
#' @param counts Array from \code{.cell_counts()}
#' @param type \code{"mediator"} or \code{"exposure"}
#' @param region Sensitivity region
#' @return List with, for cell \code{i} (value of the correctly measured variable),
#'   outcome \code{y} and group \code{c}: the share \code{q} recorded as 1 and the
#'   probability \code{p} of the cell; the group weights; and the lower limits
#'   \code{sn_min} and \code{sp_min} at y = 0 and y = 1
#' @keywords internal
#' @noRd
.edge_problem <- function(counts, type, region) {
  counts <- counts[, , , apply(counts, 4, sum) > 0, drop = FALSE]
  # [recorded value, value of the other variable, outcome, group]
  if (type == "mediator") counts <- aperm(counts, c(2, 1, 3, 4))
  size <- apply(counts, 2:4, sum)
  one <- array(counts[2, , , ], dim(size))
  q <- one / size                                  # NaN in a cell without rows
  total <- apply(size, if (type == "mediator") c(1, 3) else 3, sum)
  p <- if (type == "mediator") sweep(size, c(1, 3), total, "/") else sweep(size, 3, total, "/")
  # Without any row at an outcome, that outcome sets no limit
  limit <- function(f, y, none) if (all(is.nan(q[, y, ]))) none else f(q[, y, ], na.rm = TRUE)
  cell <- function(f, y) c(f(q[, y, ]), NA)[1]
  prob <- list(
    type = type,
    p = p,
    weight = apply(size, 3, sum) / sum(size),
    sn_min = c(limit(max, 1, 0), limit(max, 2, 0)),
    sp_min = 1 - c(limit(min, 1, 1), limit(min, 2, 1)),
    sn_cell = c(cell(which.max, 1), cell(which.max, 2)),
    sp_cell = c(cell(which.min, 1), cell(which.min, 2)),
    region = list(sn0 = region@sn0_range, sp0 = region@sp0_range,
                  psi_sn = region@psi_sn_range, psi_sp = region@psi_sp_range)
  )
  q[size == 0] <- 0                                # such a cell has p = 0
  prob$q <- q
  prob$sn0_low <- .edge_low(prob$sn_min, prob$region$sn0, prob$region$psi_sn)
  prob$sp0_low <- .edge_low(prob$sp_min, prob$region$sp0, prob$region$psi_sp)
  slack <- 1e-9
  prob$empty <- prob$sn0_low > prob$region$sn0[2] + slack ||
    prob$sp0_low > prob$region$sp0[2] + slack
  prob
}

# Probability after its odds are multiplied by psi; also right for prob = 1
.scale_odds <- function(prob, psi) psi * prob / (1 - prob + psi * prob)

# Smallest baseline value from which some psi in its range reaches both limits
.edge_low <- function(limits, range, psi_range) {
  max(range[1], limits[1], .scale_odds(limits[2], 1 / psi_range[2]))
}

#' Map Positions in the Cube to Parameter Sets
#'
#' @param u Matrix with four columns of positions in \code{[0, 1]}
#' @return List of vectors \code{sn0}, \code{sp0}, \code{psi_sn}, \code{psi_sp}: a data frame
#'   would take a third of the time of the search
#' @keywords internal
#' @noRd
.edge_map <- function(u, prob) {
  one <- function(u_base, u_psi, low, limit, range, psi_range) {
    base <- pmin(low, range[2]) + u_base * max(0, range[2] - low)
    psi_low <- if (limit <= 0 || limit >= 1) 0 else limit * (1 - base) / ((1 - limit) * base)
    psi_low <- pmin(psi_range[2], pmax(psi_range[1], psi_low))
    list(base = base, psi = psi_low + u_psi * (psi_range[2] - psi_low))
  }
  r <- prob$region
  sn <- one(u[, 1], u[, 3], prob$sn0_low, prob$sn_min[2], r$sn0, r$psi_sn)
  sp <- one(u[, 2], u[, 4], prob$sp0_low, prob$sp_min[2], r$sp0, r$psi_sp)
  list(sn0 = sn$base, sp0 = sp$base, psi_sn = sn$psi, psi_sp = sp$psi)
}

#' Counterfactual Means at Many Parameter Sets
#'
#' @param sets List or data frame with \code{sn0}, \code{sp0}, \code{psi_sn}, \code{psi_sp}
#' @return List with the matrix \code{means} (columns E[Y(1, M(1))], E[Y(1, M(0))] and
#'   E[Y(0, M(0))]), \code{informative} (Sn + Sp - 1 above 0.01 at both outcomes, as in
#'   the other searches) and \code{defined} (every mean conditions on groups of
#'   positive probability)
#' @keywords internal
#' @noRd
.edge_means <- function(sets, prob) {
  n <- length(sets$sn0)
  sn <- cbind(sets$sn0, .scale_odds(sets$sn0, sets$psi_sn))
  sp <- cbind(sets$sp0, .scale_odds(sets$sp0, sets$psi_sp))
  det <- sn + sp - 1
  informative <- det[, 1] > 0.01 & det[, 2] > 0.01
  det[det <= 0] <- NA

  # P(true value = 1, cell i, y) for all points (rows) and groups (columns).
  # Rounding at a data limit can leave a tiny negative value.
  cell <- function(i, y) {
    p <- rep(prob$p[i, y, ], each = n)
    one <- p * (rep(prob$q[i, y, ], each = n) - (1 - sp[, y])) / det[, y]
    list(one = matrix(pmin(p, pmax(0, one)), n), p = matrix(p, n))
  }
  cells <- list(list(cell(1, 1), cell(1, 2)), list(cell(2, 1), cell(2, 2)))
  # joint(a, m, y): the mediator is the true value on one path, the exposure on the other
  joint <- function(a, m, y) {
    x <- if (prob$type == "mediator") cells[[a]][[y]] else cells[[m]][[y]]
    if ((if (prob$type == "mediator") m else a) == 2) x$one else x$p - x$one
  }
  arms <- lapply(1:2, function(a) {
    m1 <- joint(a, 2, 1) + joint(a, 2, 2)
    m0 <- joint(a, 1, 1) + joint(a, 1, 2)
    list(total = m1 + m0, pi = m1 / (m1 + m0),
         g1 = joint(a, 2, 2) / pmax(m1, .Machine$double.xmin),
         g0 = joint(a, 1, 2) / pmax(m0, .Machine$double.xmin))
  })
  # Y(1, .) needs both mediator values among the exposed; each arm must exist
  defined <- arms[[1]]$total > .edge_eligible & arms[[2]]$total > .edge_eligible &
    arms[[2]]$pi > .edge_eligible & arms[[2]]$pi < 1 - .edge_eligible
  average <- function(y, m) {
    drop((m$pi * y$g1 + (1 - m$pi) * y$g0) %*% prob$weight)
  }
  means <- cbind(average(arms[[2]], arms[[2]]), average(arms[[2]], arms[[1]]),
                 average(arms[[1]], arms[[1]]))
  list(means = means, informative = informative,
       defined = rowSums(is.na(defined) | !defined) == 0 & !is.na(rowSums(means)))
}

# NIE and NDE from the means
.edge_effects <- function(means, scale) {
  g <- switch(scale, OR = function(p) p / (1 - p), RR = , RD = identity)
  compare <- if (scale == "RD") `-` else `/`
  list(NIE = compare(g(means[, 1]), g(means[, 2])), NDE = compare(g(means[, 2]), g(means[, 3])))
}

# The objective: the effect, as a log ratio on the OR and RR scales; NA if not eligible
.edge_objective <- function(u, prob, scale, effect) {
  x <- .edge_means(.edge_map(u, prob), prob)
  i <- if (effect == "NIE") 1:2 else 2:3
  p <- x$means[, i, drop = FALSE]
  if (scale != "RD") {
    p[p[, 1] == p[, 2] & (p[, 1] == 0 | p[, 1] == 1), ] <- NA    # 0 / 0
    p <- pmin(pmax(p, 1e-12), 1 - 1e-12)           # p first: keeps the dimensions
    p <- if (scale == "OR") stats::qlogis(p) else log(p)
  }
  value <- p[, 1] - p[, 2]
  value[!(x$informative & x$defined)] <- NA
  value
}

# 625 combinations of five positions
.edge_grid <- function() {
  unname(as.matrix(expand.grid(rep(list(c(0, 0.05, 0.5, 0.95, 1)), 4))))
}

# The grid and 8,000 points of a Halton sequence. A second sequence decides which
# coordinates are moved close to a face: a quarter to 0 and a quarter to 1, at
# distances down to 1e-6. An extreme can lie on a narrow ridge next to a face.
.edge_points <- function(n = 8000L) {
  halton <- function(base) {
    i <- seq_len(n)
    x <- numeric(n)
    f <- 1
    while (any(i > 0)) {
      f <- f / base
      x <- x + f * (i %% base)
      i <- i %/% base
    }
    x
  }
  u <- vapply(c(2, 3, 5, 7), halton, numeric(n))
  move <- vapply(c(11, 13, 17, 19), halton, numeric(n))
  points <- u
  points[move < 0.25] <- 10^(-6 * u[move < 0.25])
  high <- move >= 0.25 & move < 0.5
  points[high] <- 1 - 10^(-6 * u[high])
  rbind(.edge_grid(), points)
}

#' Search the Cube for the Four Bounds
#'
#' @param points Matrix of positions to evaluate
#' @param n_starts Number of the best points from which the optimizer starts
#' @return Data frame with one row per bound: its name, the parameter set and the
#'   positions that attain it, both effects there, and whether it is infinite (or 0
#'   on a ratio scale). The rows of an effect that is not defined at any point are
#'   \code{NA}; \code{NULL} if neither effect is.
#' @keywords internal
#' @noRd
.edge_search <- function(prob, scale, points = .edge_points(), n_starts = 12L) {
  bounds <- data.frame(effect = c("NIE", "NIE", "NDE", "NDE"), sign = c(1, -1, 1, -1))
  start <- lapply(c(NIE = "NIE", NDE = "NDE"), function(e) .edge_objective(points, prob, scale, e))
  if (all(is.na(unlist(start)))) return(NULL)

  cut <- .edge_uninformative(prob)
  best <- vapply(1:4, function(j) {
    effect <- bounds$effect[j]
    sign <- bounds$sign[j]
    objective <- function(u) {
      v <- sign * .edge_objective(matrix(u, ncol = 4), prob, scale, effect)
      v[is.na(v)] <- .edge_ineligible
      v
    }
    # Differences at all eight neighbors in one call, kept inside the cube
    gradient <- function(u) {
      up <- pmin(1, u + 1e-5)
      down <- pmax(0, u - 1e-5)
      around <- matrix(u, 8, 4, byrow = TRUE)
      around[cbind(1:8, 1:4)] <- c(up, down)
      v <- objective(around)
      (v[1:4] - v[5:8]) / (up - down)
    }
    values <- sign * start[[effect]]
    from <- utils::head(order(values, na.last = NA), n_starts)
    if (length(from) == 0) return(rep(NA_real_, 4))
    at <- points[from[1], ]
    value <- values[from[1]]
    for (i in from) {
      fit <- tryCatch(
        stats::optim(points[i, ], objective, gradient, method = "L-BFGS-B", lower = 0,
                     upper = 1, control = list(factr = 1e4, maxit = 100)),
        error = function(e) NULL
      )
      if (!is.null(fit) && fit$value < value) {
        value <- fit$value
        at <- fit$par
      }
    }
    # The part left out as uninformative ends inside the cube, where slopes mislead
    if (cut) {
      inside <- function(u) objective(pmin(1, pmax(0, u)))
      for (round in 1:3) {
        fit <- stats::optim(at, inside, method = "Nelder-Mead", control = list(maxit = 1000))
        if (fit$value < value) {
          value <- fit$value
          at <- pmin(1, pmax(0, fit$par))
        }
      }
    }
    at
  }, numeric(4))

  position <- t(best)
  sets <- .edge_map(position, prob)
  means <- .edge_means(sets, prob)$means
  effects <- .edge_effects(means, scale)
  own <- ifelse(bounds$effect == "NIE", effects$NIE, effects$NDE)

  # A mean that runs into 0 or 1 makes a ratio 0 or infinite. It must be far closer to
  # 0 or 1 than at most points: a rare outcome alone is not a reason.
  typical <- .edge_means(.edge_map(points, prob), prob)
  typical <- typical$means[typical$informative & typical$defined, , drop = FALSE]
  for (j in 1:3) {
    means[which(means[, j] < 1e-4 * stats::median(typical[, j])), j] <- 0
    means[which(1 - means[, j] < 1e-4 * stats::median(1 - typical[, j])), j] <- 1
  }
  limit <- .edge_effects(means, scale)
  limit <- ifelse(bounds$effect == "NIE", limit$NIE, limit$NDE)
  infinite <- scale != "RD" & !is.na(limit) & (limit == 0 | limit == Inf)
  own[infinite] <- limit[infinite]
  effects$NIE[bounds$effect == "NIE"] <- own[bounds$effect == "NIE"]
  effects$NDE[bounds$effect == "NDE"] <- own[bounds$effect == "NDE"]

  colnames(position) <- paste0("position_", names(sets))
  data.frame(bound = c("NIE_lower", "NIE_upper", "NDE_lower", "NDE_upper"),
             sets, effects, position, infinite = infinite)
}

# The bounds as a named vector, in the order of .edge_search()
.edge_values <- function(extremes) {
  stats::setNames(ifelse(startsWith(extremes$bound, "NIE"), extremes$NIE, extremes$NDE),
                  extremes$bound)
}

#' The Lower Limits Set by the Data, With the Cell Behind Each
#'
#' @param labels Names of the correctly measured variable and the confounders
#' @keywords internal
#' @noRd
.data_limits <- function(prob, groups, labels) {
  n_i <- dim(prob$q)[1]
  cell <- c(prob$sn_cell, prob$sp_cell)
  i <- (cell - 1) %% n_i
  group <- groups[(cell - 1) %/% n_i + 1, , drop = FALSE]
  value <- c(list(i), lapply(group, as.character))
  text <- Map(function(name, v) paste(name, "=", v), labels, value)
  text <- do.call(paste, c(unname(text), sep = ", "))
  text[is.na(cell)] <- "no rows with this outcome"
  data.frame(parameter = c("sn0", "sn1", "sp0", "sp1"),
             outcome = c(0, 1, 0, 1),
             lower_limit = c(prob$sn_min, prob$sp_min),
             cell = text)
}

#' Bounds From the Edges of the Compatible Set
#'
#' @param model Result of \code{with_safe_names()}
#' @param labels Original names of the correctly measured variable and the confounders
#' @return List as from \code{bound_ne_mediator()}, with \code{extremes} and
#'   \code{data_limits}. The evaluated and compatible sets are a Latin hypercube sample
#'   of the region: shares of the region need an even sample.
#' @keywords internal
#' @noRd
bound_ne_edges <- function(model, type, sensitivity_region, n_grid, effect_scale, labels) {
  counts <- .cell_counts(model$data, model$exposure, model$mediator, model$outcome,
                         model$confounders)
  prob <- .edge_problem(counts, type, sensitivity_region)
  extremes <- if (prob$empty) NULL else .edge_search(prob, effect_scale)
  bounds <- if (is.null(extremes)) {
    stats::setNames(rep(NA_real_, 4), c("NIE_lower", "NIE_upper", "NDE_lower", "NDE_upper"))
  } else {
    .edge_values(extremes)
  }
  if (!prob$empty) .warn_uninformative(prob)

  sets <- .lhs_points(sensitivity_region, ceiling(n_grid^2))
  sampled <- .edge_means(sets, prob)
  sn1 <- .scale_odds(sets$sn0, sets$psi_sn)
  sp1 <- .scale_odds(sets$sp0, sets$psi_sp)
  slack <- 1e-9
  fits <- sampled$informative &
    sets$sn0 >= prob$sn_min[1] - slack & sn1 >= prob$sn_min[2] - slack &
    sets$sp0 >= prob$sp_min[1] - slack & sp1 >= prob$sp_min[2] - slack
  effects <- .edge_effects(sampled$means, effect_scale)
  compatible <- cbind(sets, NIE = effects$NIE, NDE = effects$NDE)
  compatible[!sampled$defined, c("NIE", "NDE")] <- NA
  compatible <- compatible[fits, ]
  rownames(compatible) <- NULL

  c(as.list(bounds), list(
    compatible_sets = compatible,
    n_compatible = sum(fits),
    n_evaluated = nrow(sets),
    falsified_proportion = 1 - mean(fits),
    naive_estimates = compute_naive_effects(model$data, model$exposure, model$mediator,
                                            model$outcome, model$confounders, effect_scale),
    evaluated_sets = cbind(sets, compatible = fits),
    reason = if (prob$empty) {
      "infeasible_no_compatible_sets"
    } else if (anyNA(bounds)) {
      "no_defined_effect"
    },
    extremes = extremes,
    data_limits = .data_limits(prob, attr(counts, "groups"), labels)
  ))
}

# Parameter sets with Sn + Sp - 1 <= 0.01 are left out although they fit the data (#42)
.edge_uninformative <- function(prob) {
  r <- prob$region
  lowest <- c(
    prob$sn0_low + prob$sp0_low,
    max(prob$sn_min[2], .scale_odds(prob$sn0_low, r$psi_sn[1])) +
      max(prob$sp_min[2], .scale_odds(prob$sp0_low, r$psi_sp[1]))
  ) - 1
  any(lowest <= 0.01)
}

.warn_uninformative <- function(prob) {
  if (!.edge_uninformative(prob)) return(invisible())
  warning(structure(
    class = c("medrobust_uninformative", "warning", "condition"),
    list(message = paste0(
      "Part of the sensitivity region has sensitivity + specificity of at most 1.01, where the ",
      "recorded values say almost nothing about the true ones. That part was left out, although ",
      "it fits the data, so the bounds do not cover it. Raise the lower limits of the region."
    ), call = NULL)
  ))
}

#' The Bounds of Resampled Cells, by a Short Search
#'
#' Evaluates the grid and the positions that attained the bounds, and makes one optimizer
#' start per bound. An extreme at a limit set by the data therefore moves with the data.
#'
#' @param drawn List of arrays of counts
#' @param extremes Result of \code{.edge_search()} for the data
#' @return Matrix with one row per array and one column per bound; \code{NA} where a cell is
#'   too small, the compatible set is empty or the effect is not defined
#' @keywords internal
#' @noRd
.edge_short <- function(drawn, type, region, scale, extremes, min_cell_size) {
  positions <- unname(as.matrix(extremes[startsWith(names(extremes), "position_")]))
  points <- rbind(.edge_grid(), positions[!is.na(positions[, 1]), , drop = FALSE])
  checked <- if (type == "mediator") c(1, 4) else 2:4      # as in thin_cells()
  out <- vapply(drawn, function(counts) {
    kept <- counts[, , , apply(counts, 4, sum) > 0, drop = FALSE]
    if (any(apply(kept, checked, sum) < min_cell_size)) return(rep(NA_real_, 4))
    prob <- .edge_problem(kept, type, region)
    found <- if (prob$empty) NULL else .edge_search(prob, scale, points, n_starts = 1L)
    if (is.null(found)) rep(NA_real_, 4) else unname(.edge_values(found))
  }, numeric(4))
  matrix(out, ncol = 4, byrow = TRUE, dimnames = list(NULL, extremes$bound))
}

# Resamples of the rows, as counts
.edge_draws <- function(counts, n_boot) {
  drawn <- stats::rmultinom(n_boot, sum(counts), counts)
  lapply(seq_len(n_boot), function(b) array(drawn[, b], dim(counts)))
}

# Counts and full search of a data frame, for the bootstrap
.edge_fit <- function(data, exposure, mediator, outcome, confounders, type, region, scale) {
  data <- prepare_data(data, exposure, mediator, outcome, confounders, stratify_by = NULL)
  model <- with_safe_names(data, exposure, mediator, outcome, confounders)
  counts <- .cell_counts(model$data, model$exposure, model$mediator, model$outcome,
                         model$confounders)
  prob <- .edge_problem(counts, type, region)
  list(counts = counts, extremes = if (prob$empty) NULL else .edge_search(prob, scale))
}

# The jackknife: leaving out any row of a cell gives the same data, so one short
# search per cell is enough. One row per row of the data.
.edge_jackknife <- function(fit, type, region, scale, min_cell_size) {
  cells <- which(fit$counts > 0)
  drawn <- lapply(cells, function(i) {
    counts <- fit$counts
    counts[i] <- counts[i] - 1
    array(counts, dim(counts))
  })
  one <- .edge_short(drawn, type, region, scale, fit$extremes, min_cell_size)
  one[rep(seq_along(cells), fit$counts[cells]), , drop = FALSE]
}
