# Fast confidence intervals for partial-identification bound endpoints.
# See SPEC-analytic-ci-2026-06-11.md. This file provides the building blocks:
#   .effect_at_psi_*  : the effect (NDE/NIE) at a SINGLE fixed Psi, no grid search
#   .imbens_manski_ci : the set CI [L - c*seL, U + c*seU] (Imbens & Manski 2004)
# The endpoint SEs are obtained by perturbing/resampling the observed cells and
# re-evaluating the effect at the argmin/argmax Psi (envelope theorem).

# --- single-Psi effect, EXPOSURE path -----------------------------------------
# Mirrors evaluate_param_set() in bound_ne_exposure.R but for one Psi, callable
# directly on a data frame. Returns list(nie, nde) or NULL if incompatible.
.effect_at_psi_exposure <- function(data, A_star_name, M_name, Y_name, C_names,
                                    sn0, sp0, psi_sn, psi_sp, effect_scale = "OR") {
  sn1 <- odds_to_prob(psi_sn * prob_to_odds(sn0))
  sp1 <- odds_to_prob(psi_sp * prob_to_odds(sp0))
  if ((sn0 + sp0 - 1) <= 1e-8 || (sn1 + sp1 - 1) <= 1e-8) return(NULL)

  pre <- precompute_observed_probs(data, A_star_name, M_name, Y_name, C_names,
                                   misclass_type = "exposure")
  obs_probs <- pre$obs_probs; strata <- pre$strata; stratum_sizes <- pre$stratum_sizes

  comb <- expand.grid(m = c(0, 1), y = c(0, 1), s = strata$stratum_id,
                      KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  comb$sn_y <- ifelse(comb$y == 1, sn1, sn0)
  comb$sp_y <- ifelse(comb$y == 1, sp1, sp0)
  comb$denom <- comb$sn_y + comb$sp_y - 1

  k1 <- paste0("m", comb$m, "_y", comb$y, "_s", comb$s, "_a1")
  k0 <- paste0("m", comb$m, "_y", comb$y, "_s", comb$s, "_a0")
  Ps1 <- vapply(k1, function(k) { v <- obs_probs[[k]]; if (is.null(v) || is.na(v)) 0 else v },
                numeric(1), USE.NAMES = FALSE)
  Ps0 <- vapply(k0, function(k) { v <- obs_probs[[k]]; if (is.null(v) || is.na(v)) 0 else v },
                numeric(1), USE.NAMES = FALSE)

  P1 <- (comb$sp_y * Ps1 - (1 - comb$sp_y) * Ps0) / comb$denom
  P0 <- (comb$sn_y * Ps0 - (1 - comb$sn_y) * Ps1) / comb$denom
  if (any(P1 < -1e-6) || any(P0 < -1e-6)) return(NULL)

  # conditional -> joint via observed P(M=m, Y=y | C=s)  (see bound_ne_exposure.R)
  Pmy <- vapply(seq_len(nrow(comb)), function(i) {
    sz <- stratum_sizes[stratum_sizes[[M_name]] == comb$m[i] &
                          stratum_sizes[[Y_name]] == comb$y[i] &
                          stratum_sizes$stratum_id == comb$s[i], ]
    n_s <- sum(stratum_sizes$n[stratum_sizes$stratum_id == comb$s[i]])
    if (nrow(sz) == 0 || n_s == 0) 0 else sz$n[1] / n_s
  }, numeric(1))
  P1 <- P1 * Pmy; P0 <- P0 * Pmy

  P_true_list <- lapply(seq_len(nrow(comb)), function(i) {
    c(P_1 = max(0, P1[i]), P_0 = max(0, P0[i]),
      stratum_id = comb$s[i], M = comb$m[i], Y = comb$y[i])
  })
  names(P_true_list) <- paste0("m", comb$m, "_y", comb$y, "_s", comb$s)

  eff <- compute_effects_from_joint_probs(P_true_list, pre$data, C_names, effect_scale)
  list(nie = eff$nie, nde = eff$nde)
}

# --- Imbens & Manski (2004) CI for an interval-identified parameter -----------
# Given estimated bounds [L, U] with SEs seL, seU, returns the level-CI
# [L - c*seL, U + c*seU], where c solves
#   Phi(c + Delta / max(seL,seU)) - Phi(-c) = level,   Delta = max(0, U - L).
# c -> z_{level} (one-sided) when Delta >> se; c -> z_{(1+level)/2} when Delta = 0.
.imbens_manski_ci <- function(L, U, seL, seU, level = 0.95) {
  # NA-safe: a non-finite endpoint SE means the resamples were infeasible.
  # Returning NA endpoints here avoids max(NA, ...) -> NaN and uniroot on a
  # NaN-valued function. The caller documents the reason separately.
  if (!is.finite(seL) || !is.finite(seU)) {
    return(c(lower = NA_real_, upper = NA_real_))
  }
  smax <- max(seL, seU, .Machine$double.eps)
  Delta <- max(0, U - L)
  f <- function(c) stats::pnorm(c + Delta / smax) - stats::pnorm(-c) - level
  lo <- stats::qnorm(level)            # one-sided critical value (Delta large)
  hi <- stats::qnorm((1 + level) / 2)  # two-sided critical value (Delta = 0)
  cc <- tryCatch(stats::uniroot(f, c(lo - 1e-6, hi + 1e-6))$root,
                 error = function(e) hi)
  c(lower = L - cc * seL, upper = U + cc * seU)
}

# --- single-Psi effect, MEDIATOR path ----------------------------------------
# Mirrors the per-(a, stratum) two-2x2 solve in bound_ne_mediator.R for one Psi.
.effect_at_psi_mediator <- function(data, A_name, M_star_name, Y_name, C_names,
                                    sn0, sp0, psi_sn, psi_sp, effect_scale = "OR",
                                    min_cell_size = 5L) {
  sn1 <- odds_to_prob(psi_sn * prob_to_odds(sn0))
  sp1 <- odds_to_prob(psi_sp * prob_to_odds(sp0))
  if (any(c(sn1, sp1) < 0 | c(sn1, sp1) > 1)) return(NULL)
  if ((sn0 + sp0 - 1) <= 1e-8 || (sn1 + sp1 - 1) <= 1e-8) return(NULL)

  if (is.null(C_names) || length(C_names) == 0) {
    data$stratum_id <- 1L; strata <- data.frame(stratum_id = 1L)
  } else {
    data <- data |>
      dplyr::group_by(dplyr::across(dplyr::all_of(C_names))) |>
      dplyr::mutate(stratum_id = dplyr::cur_group_id()) |> dplyr::ungroup()
    strata <- data |>
      dplyr::select(stratum_id, dplyr::all_of(C_names)) |> dplyr::distinct()
  }
  A1 <- matrix(c(sn1, 1 - sp1, 1 - sn1, sp1), 2, 2, byrow = TRUE)
  A0 <- matrix(c(sn0, 1 - sp0, 1 - sn0, sp0), 2, 2, byrow = TRUE)
  solved <- list()
  for (a in c(0, 1)) for (s in strata$stratum_id) {
    das <- data[data[[A_name]] == a & data$stratum_id == s, , drop = FALSE]
    if (nrow(das) < min_cell_size) return(NULL)
    tab <- table(factor(das[[Y_name]], 0:1), factor(das[[M_star_name]], 0:1))
    P <- as.numeric(tab) / sum(tab)         # column-major: Y0M0, Y1M0, Y0M1, Y1M1
    P_00 <- P[1]; P_10 <- P[2]; P_01 <- P[3]; P_11 <- P[4]
    xy1 <- tryCatch(solve(A1, c(P_11, P_10)), error = function(e) NULL)
    xy0 <- tryCatch(solve(A0, c(P_01, P_00)), error = function(e) NULL)
    if (is.null(xy1) || is.null(xy0)) return(NULL)
    x1 <- xy1[1]; x0 <- xy1[2]; z1 <- xy0[1]; pi_a <- x1 + z1
    if (pi_a < 0 || pi_a > 1) return(NULL)
    g1 <- if (pi_a < 1e-6) 0.5 else x1 / pi_a
    g0 <- if (pi_a > 1 - 1e-6) 0.5 else x0 / (1 - pi_a)
    if (any(c(g0, g1) < 0 | c(g0, g1) > 1)) return(NULL)
    solved[[paste0("a", a, "_s", s)]] <-
      list(pi_a = pi_a, gamma_a0 = g0, gamma_a1 = g1, stratum_id = s)
  }
  eff <- compute_effects_from_params(solved, data, C_names, effect_scale)
  list(nie = eff$nie, nde = eff$nde)
}

# --- generic endpoint SE + unified bound_ci ----------------------------------
# eval_fn(d) -> list(nie, nde) at the fixed Psi; resample d, take sd of `which`.
# The search is not repeated: by the envelope theorem the optimal Psi can stay fixed.
.endpoint_se <- function(eval_fn, data, which, n_boot = 200L, seed = NULL) {
  if (!is.null(seed)) set.seed(seed)
  n <- nrow(data)
  vals <- vapply(seq_len(n_boot), function(b) {
    e <- tryCatch(eval_fn(data[sample.int(n, n, replace = TRUE), , drop = FALSE]),
                  error = function(err) NULL)
    if (is.null(e)) NA_real_ else e[[which]]
  }, numeric(1))
  # An endpoint SE needs at least two finite resamples; otherwise sd() is NA or
  # degenerate. Return NA_real_ and expose the count of failed (non-finite)
  # resamples so the caller can report it.
  finite_vals <- vals[is.finite(vals)]
  n_failed <- n_boot - length(finite_vals)
  se <- if (length(finite_vals) < 2L) NA_real_ else stats::sd(finite_vals)
  attr(se, "n_failed") <- n_failed
  se
}

#' Confidence intervals for partial-identification bounds (Imbens-Manski)
#'
#' Computes a confidence interval for the partial-identification set returned by
#' \code{\link{bound_ne}()}. The raw estimated bound [L, U] is consistent but
#' is \emph{not} a confidence set: when the identified set is narrow relative to the
#' sampling uncertainty of its endpoints, it under-covers the true effect at small
#' samples. \code{bound_ci()} widens the endpoints by their standard errors using the
#' Imbens & Manski (2004) construction, restoring approximately nominal coverage of
#' the true effect.
#'
#' Endpoint standard errors are obtained by re-evaluating the effect at the fixed
#' minimizing/maximizing sensitivity parameter on resampled data (one evaluation per
#' resample, with no grid search), which is far cheaper than a full bootstrap of the
#' whole grid. Fits with \code{grid_method = "edges"} differ; see below.
#'
#' @section Resamples that cannot be used:
#' For fits with the other searches, a resample gives no effect at the fixed parameter when it falsifies that parameter, or
#' (under mediator misclassification) when one of its cells has too few rows. Such
#' resamples are left out, so the standard error describes only the resamples in which
#' the parameter is compatible. This is common, because the lowest and highest effects
#' often lie at the edge of the compatible region. The elements \code{n_used_lower} and \code{n_used_upper} give the number used. If more than
#' 10\% are lost at any endpoint, \code{bound_ci()} warns: the interval may then be too
#' narrow and can change with the seed. A larger \code{n_boot} makes it more stable but
#' does not remove the first problem.
#'
#' @section Fits that searched the edges:
#' For a fit with \code{grid_method = "edges"}, the default, the search is repeated in each resample, in a
#' short form. A bound at a limit set by the data then moves with the data, and a resample is
#' lost only when no parameter set in the region fits it, or a cell has too few rows. A bound
#' of 0 or \code{Inf} that is marked as infinite has no standard error: the interval ends
#' there, and the other end uses the one-sided critical value. The interval does not correct
#' for the bounds being too narrow on average with many groups or few rows
#' (see \code{\link{bound_ne}}).
#'
#' @param bounds A fitted \code{medrobust_bounds} object from \code{\link{bound_ne}()}.
#' @param data The data frame passed to \code{\link{bound_ne}()}. Rows with missing values
#'   are removed, as there. Data or column names that do not match \code{bounds} are an error.
#' @param exposure,mediator,outcome Column names, as in \code{\link{bound_ne}()}.
#' @param confounders,misclassified_variable The confounder names and
#'   \code{"exposure"} or \code{"mediator"}. Both can be omitted: \code{NULL} (the default)
#'   takes them from \code{bounds}. A value that differs from the one in \code{bounds} is
#'   an error.
#' @param n_boot Number of resamples for the endpoint standard errors (default 200).
#' @param level Confidence level (default 0.95).
#' @param seed Optional integer seed for reproducibility.
#'
#' @return A named list with elements \code{NIE} and \code{NDE}, each a numeric vector with
#'   \code{lower}, \code{upper} (the point bounds), \code{se_lower}, \code{se_upper} (endpoint SEs),
#'   \code{ci_lower}, \code{ci_upper} (the Imbens-Manski confidence interval), and
#'   \code{n_used_lower}, \code{n_used_upper} (the number of the \code{n_boot} resamples behind
#'   each endpoint SE). An interval that cannot be computed is \code{NA}, and the
#'   element \code{NIE_reason} or \code{NDE_reason} says why.
#'
#' @references Imbens, G. W. and Manski, C. F. (2004). Confidence Intervals for
#'   Partially Identified Parameters. \emph{Econometrica}, 72(6), 1845-1857.
#'   \doi{10.1111/j.1468-0262.2004.00555.x}
#' @seealso \code{\link{bound_ne}()}
#' @examples
#' \donttest{
#' sim <- simulate_dm_data(
#'   n = 2000,
#'   true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
#'   dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
#'   misclass_type = "mediator", confounders = 1, seed = 1
#' )
#' bounds <- bound_ne(
#'   data = sim@observed, exposure = "A", mediator = "M_star", outcome = "Y",
#'   confounders = "C1", misclassified_variable = "mediator",
#'   sensitivity_region = list(
#'     sn0_range = c(0.80, 0.99), sp0_range = c(0.80, 0.99),
#'     psi_sn_range = c(0.8, 1.5), psi_sp_range = c(0.8, 1.5)
#'   ),
#'   n_grid = 10, verbose = FALSE
#' )
#'
#' # Widen the raw bounds [L, U] into Imbens-Manski confidence intervals
#' ci <- bound_ci(
#'   bounds, data = sim@observed, exposure = "A", mediator = "M_star",
#'   outcome = "Y", n_boot = 50, seed = 1
#' )
#' ci$NDE
#' }
#' @export
bound_ci <- function(bounds, data, exposure, mediator, outcome, confounders = NULL,
                     misclassified_variable = NULL,
                     n_boot = 200L, level = 0.95, seed = NULL) {
  misclassified_variable <- .fit_misclassified_variable(bounds, misclassified_variable)
  confounders <- .fit_confounders(bounds, confounders)
  scale <- bounds@effect_scale

  # Short-circuit: an infeasible bounds object (no compatible parameter sets, so
  # NA bounds) has nothing to resample. Return NA endpoints with a reason and
  # skip all bootstrap work. Access the property defensively in case an older
  # object predates the n_compatible property.
  extremes <- .edge_property(bounds, "extremes")
  n_compatible <- tryCatch(bounds@n_compatible, error = function(e) NA_integer_)
  if (is.null(extremes) && ((!is.na(n_compatible) && n_compatible == 0) || .no_bounds(bounds))) {
    reason <- if (is.null(bounds@reason)) "infeasible_no_compatible_sets" else bounds@reason
    na_eff <- c(lower = NA_real_, upper = NA_real_,
                se_lower = NA_real_, se_upper = NA_real_,
                ci_lower = NA_real_, ci_upper = NA_real_,
                n_used_lower = NA_real_, n_used_upper = NA_real_)
    out <- list(
      NIE = na_eff, NDE = na_eff,
      NIE_reason = reason,
      NDE_reason = reason
    )
    return(out)
  }

  # The rows bound_ne() used: those without missing values
  data <- prepare_data(data, exposure, mediator, outcome, confounders, stratify_by = NULL)
  .check_same_data(bounds, data, exposure, mediator, outcome, confounders)
  model <- with_safe_names(data, exposure, mediator, outcome, confounders)
  # An object from an older version has no min_cell_size
  min_cell_size <- tryCatch(bounds@min_cell_size, error = function(e) 5L)
  if (!is.null(extremes)) {
    if (!is.null(seed)) set.seed(seed)
    out <- .edge_ci(model, misclassified_variable, bounds, extremes, min_cell_size, n_boot, level)
    .warn_lost_resamples(out, n_boot)
    return(out)
  }
  primitive <- if (misclassified_variable == "exposure")
    function(d, psi) .effect_at_psi_exposure(d, model$exposure, model$mediator, model$outcome, model$confounders,
                                             psi$sn0, psi$sp0, psi$psi_sn, psi$psi_sp, scale)
  else
    function(d, psi) .effect_at_psi_mediator(d, model$exposure, model$mediator, model$outcome, model$confounders,
                                             psi$sn0, psi$sp0, psi$psi_sn, psi$psi_sp, scale,
                                             min_cell_size)
  cs <- bounds@compatible_sets
  pick <- function(col, fun) cs[which(cs[[col]] == fun(cs[[col]]))[1], ]
  out <- list()
  for (eff in c("NIE", "NDE")) {
    w <- tolower(eff)
    lo_psi <- pick(eff, min); hi_psi <- pick(eff, max)
    seL <- .endpoint_se(function(d) primitive(d, lo_psi), model$data, w, n_boot, seed)
    seU <- .endpoint_se(function(d) primitive(d, hi_psi), model$data, w, n_boot, seed)
    n_used <- n_boot - c(n_used_lower = attr(seL, "n_failed"),
                         n_used_upper = attr(seU, "n_failed"))
    L <- min(cs[[eff]]); U <- max(cs[[eff]])
    if (!is.finite(seL) || !is.finite(seU)) {
      # At least one endpoint SE is non-finite (resamples infeasible). Emit a
      # documented NA confidence interval with a reason rather than letting NA
      # propagate silently through the Imbens-Manski construction.
      out[[eff]] <- c(lower = L, upper = U,
                      se_lower = as.numeric(seL), se_upper = as.numeric(seU),
                      ci_lower = NA_real_, ci_upper = NA_real_, n_used)
      out[[paste0(eff, "_reason")]] <-
        sprintf("endpoint_se_na: resamples infeasible (%d failed)",
                as.integer(2 * n_boot - sum(n_used)))
      next
    }
    ci <- .imbens_manski_ci(L, U, seL, seU, level)
    out[[eff]] <- c(lower = L, upper = U,
                    se_lower = as.numeric(seL), se_upper = as.numeric(seU),
                    ci_lower = unname(ci["lower"]), ci_upper = unname(ci["upper"]), n_used)
  }
  .warn_lost_resamples(out, n_boot)
  out
}

# --- fits with grid_method = "edges" -------------------------------------------
# The search is repeated in each resample, so an extreme at a limit set by the data
# moves with the data. An infinite bound has no standard error; the other end then
# uses the one-sided critical value, the limit for a wide set.
.edge_ci <- function(model, type, bounds, extremes, min_cell_size, n_boot, level) {
  counts <- .cell_counts(model$data, model$exposure, model$mediator, model$outcome,
                         model$confounders)
  drawn <- .edge_short(.edge_draws(counts, n_boot), type, bounds@sensitivity_region,
                       bounds@effect_scale, extremes, min_cell_size)
  values <- .edge_values(extremes)
  used <- unname(colSums(is.finite(drawn)))
  undefined <- is.na(values)
  se <- vapply(1:4, function(j) {
    if (extremes$infinite[j] || used[j] < 2) NA_real_ else stats::sd(drawn[is.finite(drawn[, j]), j])
  }, numeric(1))
  used[extremes$infinite | undefined] <- NA

  out <- list()
  for (eff in c("NIE", "NDE")) {
    j <- if (eff == "NIE") 1:2 else 3:4
    limit <- unname(values[j])
    infinite <- extremes$infinite[j]
    ci <- c(NA_real_, NA_real_)
    if (!any(infinite)) {
      ci <- unname(.imbens_manski_ci(limit[1], limit[2], se[j[1]], se[j[2]], level))
    } else {
      ci <- ifelse(infinite, limit, limit + c(-1, 1) * stats::qnorm(level) * se[j])
    }
    out[[eff]] <- c(lower = limit[1], upper = limit[2],
                    se_lower = se[j[1]], se_upper = se[j[2]],
                    ci_lower = ci[1], ci_upper = ci[2],
                    n_used_lower = used[j[1]], n_used_upper = used[j[2]])
    reason <- c(
      if (any(infinite)) "infinite_bound: no standard error on that side",
      if (any(undefined[j])) "no_defined_effect",
      if (any(is.na(se[j]) & !infinite & !undefined[j])) {
        sprintf("endpoint_se_na: resamples infeasible (%d failed)",
                as.integer(sum(n_boot - used[j], na.rm = TRUE)))
      }
    )
    if (!is.null(reason)) out[[paste0(eff, "_reason")]] <- paste(reason, collapse = "; ")
  }
  out
}

# --- arguments that the fit already knows -------------------------------------
# A value that contradicts the fit would give the interval of another analysis.
.fit_misclassified_variable <- function(bounds, supplied) {
  fitted <- bounds@misclassified_variable
  if (is.null(supplied)) return(fitted)
  supplied <- match.arg(supplied, c("exposure", "mediator"))
  if (supplied != fitted) {
    stop("'bounds' was computed with misclassified_variable = \"", fitted,
         "\", not \"", supplied, "\". Omit the argument to use the fitted value.",
         call. = FALSE)
  }
  fitted
}

.fit_confounders <- function(bounds, supplied) {
  fitted <- names(bounds@data_summary$confounder_summary)
  if (length(supplied) == 0) return(fitted)
  if (!setequal(supplied, fitted)) {
    stop("'bounds' was computed with ",
         if (length(fitted) == 0) "no confounders" else
           paste("confounders", paste(fitted, collapse = ", ")),
         ", not ", paste(supplied, collapse = ", "),
         ". Omit the argument to use the fitted value.", call. = FALSE)
  }
  supplied
}

# Other data, or exchanged column names, have another size or other prevalences.
.check_same_data <- function(bounds, data, exposure, mediator, outcome, confounders) {
  parts <- c("n", "exposure_prev", "mediator_prev", "outcome_prev")
  now <- get_data_summary(data, exposure, mediator, outcome, confounders)[parts]
  if (!isTRUE(all.equal(now, bounds@data_summary[parts]))) {
    stop("'data' or the column names differ from those 'bounds' was computed with.",
         call. = FALSE)
  }
}

# --- resamples without a finite effect are not in the SE ----------------------
.warn_lost_resamples <- function(ci, n_boot, max_lost = 0.10) {
  used <- unlist(lapply(c("NIE", "NDE"), function(eff) {
    stats::setNames(ci[[eff]][c("n_used_lower", "n_used_upper")],
                    paste(eff, c("lower", "upper")))
  }))
  used <- used[!is.na(used)]                      # NA at an infinite or undefined bound
  if (all(n_boot - used <= max_lost * n_boot)) return(invisible())
  warning(structure(
    class = c("medrobust_lost_resamples", "warning", "condition"),
    list(message = paste0(
      "Many resamples could not be used for the confidence intervals, because they ",
      "falsify the parameter set of the bound or have too few rows in a cell. Used of ",
      n_boot, ": ", paste(names(used), used, sep = " ", collapse = ", "),
      ". The intervals may be too narrow and can change with the seed; see ?bound_ci."
    ), call = NULL)
  ))
}
