#' Check Compatibility of Misclassification Parameters
#'
#' @description
#' Tests whether a specific set of misclassification parameters is compatible
#' with the observed data by checking testable implications. Returns detailed
#' diagnostics about which constraints are satisfied or violated.
#'
#' @param data Data frame containing the observed variables
#' @param exposure Character string. Name of exposure variable
#' @param mediator Character string. Name of mediator variable
#' @param outcome Character string. Name of outcome variable
#' @param confounders Character vector. Names of confounding variables
#' @param psi Named list containing misclassification parameters:
#'   \itemize{
#'     \item \code{sn0}: Baseline sensitivity
#'     \item \code{sp0}: Baseline specificity
#'     \item \code{psi_sn}: Differential sensitivity (odds ratio)
#'     \item \code{psi_sp}: Differential specificity (odds ratio)
#'   }
#'   \code{\link{bound_ne}} defines them.
#' @param misclassified_variable Character string. Either "exposure" or "mediator"
#' @param return_details Logical. If TRUE, returns detailed stratum-level diagnostics.
#'   Default is TRUE.
#' @param tolerance Numeric. Tolerance for numerical precision when checking
#'   constraints. Default is 1e-6. On the mediator path, \code{\link{bound_ne}}
#'   applies the same constraints with no tolerance, so this function is the more
#'   lenient of the two there: a \code{psi} whose implied probabilities fall
#'   outside [0, 1] by less than \code{tolerance} is reported compatible here but
#'   rejected by \code{bound_ne()}.
#' @param min_cell_size Whole number, at least 1. A cell with fewer rows is not
#'   tested. Default is 5.
#'
#' @return An S7 object of class \code{compatibility_test}. Read its properties with
#'   \code{@}. Test the verdict with \code{isTRUE(result@compatible)}, because it can
#'   be \code{NA}:
#'   \item{compatible}{\code{FALSE} if a tested cell violates a constraint,
#'     \code{TRUE} if every cell was tested and none does, and \code{NA}, with a
#'     warning, if none does but some cells have too few rows to be tested}
#'   \item{psi}{The tested parameter set}
#'   \item{sn1, sp1}{Sensitivity and specificity when Y=1, implied by \code{psi}}
#'   \item{n_constraints_total}{Total number of testable constraints}
#'   \item{n_constraints_satisfied}{Number of satisfied constraints}
#'   \item{n_constraints_violated}{Number of violated constraints}
#'   \item{violated_constraints}{Data frame of violated constraints (if any)}
#'   \item{implied_probabilities}{Solved true probabilities (if compatible)}
#'   \item{stratum_details}{Stratum-level diagnostics (if return_details=TRUE)}
#'   \item{n_untested_cells}{Number of cells with fewer than \code{min_cell_size} rows;
#'     0 when \code{psi} is rejected before any cell is checked, as when Sn + Sp <= 1}
#'   \item{reason}{Why the result is not \code{TRUE}, where one reason covers it;
#'     \code{"insufficient_stratum_support"} when \code{compatible} is \code{NA}}
#'   \item{misclassified_variable}{\code{"exposure"} or \code{"mediator"}}
#'
#' @details
#' The testable implications are described in the article at
#' \url{https://data-wise.github.io/medrobust/articles/identification-math.html}.
#' For mediator misclassification, it checks whether the
#' observed data can be explained by any true causal parameters given the specified
#' misclassification mechanism. For exposure misclassification, it checks the
#' likelihood ratio constraints on observed probabilities.
#'
#' The constraints are checked within each exact combination of confounder values.
#' Group continuous confounders first; see the section on confounders in
#' \code{\link{bound_ne}}, which also defines a cell.
#'
#' The function is useful for:
#' \itemize{
#'   \item Testing specific hypotheses about misclassification parameters
#'   \item Understanding which constraints are most informative
#'   \item Debugging sensitivity analyses
#'   \item Generating diagnostic plots
#' }
#'
#' @examples
#' \donttest{
#' data("gesthtn")
#'
#' check <- function(sp0, psi_sn) {
#'   check_compatibility(
#'     data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
#'     confounders = "C1", misclassified_variable = "mediator",
#'     psi = list(sn0 = 0.90, sp0 = sp0, psi_sn = psi_sn, psi_sp = 1)
#'   )
#' }
#'
#' # Accurate, non-differential measurement is compatible with the data
#' baseline <- check(sp0 = 0.95, psi_sn = 1)
#' print(baseline)
#'
#' # So is strong differential sensitivity
#' check(sp0 = 0.95, psi_sn = 3)@compatible
#'
#' # A specificity of 0.85 is not
#' low_specificity <- check(sp0 = 0.85, psi_sn = 1)
#' print(low_specificity)
#'
#' # The verdict is NA when cells were too small to test, so use isTRUE()
#' if (isTRUE(baseline@compatible)) cat("Compatible\n")
#' }
#'
#' @seealso \code{\link{bound_ne}}, \code{\link{falsification_summary}}
#'
#' @export
check_compatibility <- function(data,
                               exposure,
                               mediator,
                               outcome,
                               confounders = NULL,
                               psi,
                               misclassified_variable = c("exposure", "mediator"),
                               return_details = TRUE,
                               tolerance = 1e-6,
                               min_cell_size = 5) {

  # Match arguments
  misclassified_variable <- match.arg(misclassified_variable)
  min_cell_size <- check_min_cell_size(min_cell_size)

  # Validate psi parameter list
  required_params <- c("sn0", "sp0", "psi_sn", "psi_sp")
  missing_params <- setdiff(required_params, names(psi))
  if (length(missing_params) > 0) {
    stop("psi must contain: ", paste(required_params, collapse = ", "))
  }

  # Extract parameters
  sn0 <- psi$sn0
  sp0 <- psi$sp0
  psi_sn <- psi$psi_sn
  psi_sp <- psi$psi_sp

  # Compute sn1 and sp1
  sn1 <- odds_to_prob(psi_sn * prob_to_odds(sn0))
  sp1 <- odds_to_prob(psi_sp * prob_to_odds(sp0))

  # Validate that these are valid probabilities
  if (any(c(sn1, sp1) < 0 | c(sn1, sp1) > 1)) {
    return(compatibility_test(
      compatible = FALSE,
      psi = psi,
      sn1 = sn1,
      sp1 = sp1,
      n_constraints_total = 0L,
      n_constraints_satisfied = 0L,
      n_constraints_violated = 0L,
      violated_constraints = data.frame(),
      implied_probabilities = NULL,
      stratum_details = NULL,
      misclassified_variable = misclassified_variable,
      reason = "Invalid probabilities: sn1 or sp1 outside [0,1]"
    ))
  }

  # Check informativeness condition
  if ((sn0 + sp0 - 1) <= tolerance || (sn1 + sp1 - 1) <= tolerance) {
    return(compatibility_test(
      compatible = FALSE,
      psi = psi,
      sn1 = sn1,
      sp1 = sp1,
      n_constraints_total = 0L,
      n_constraints_satisfied = 0L,
      n_constraints_violated = 0L,
      violated_constraints = data.frame(),
      implied_probabilities = NULL,
      stratum_details = NULL,
      misclassified_variable = misclassified_variable,
      reason = "Non-informative misclassification (Sn + Sp <= 1)"
    ))
  }

  # Prepare data
  prepared_data <- prepare_data(data, exposure, mediator, outcome,
                                confounders, stratify_by = NULL)
  model <- with_safe_names(prepared_data, exposure, mediator, outcome, confounders)

  # Dispatch to appropriate method
  if (misclassified_variable == "mediator") {
    result <- check_compatibility_mediator(
      data = model$data,
      exposure = model$exposure,
      mediator = model$mediator,
      outcome = model$outcome,
      confounders = model$confounders,
      sn0 = sn0, sp0 = sp0, sn1 = sn1, sp1 = sp1,
      return_details = return_details,
      tolerance = tolerance,
      min_cell_size = min_cell_size
    )
  } else {
    result <- check_compatibility_exposure(
      data = model$data,
      exposure = model$exposure,
      mediator = model$mediator,
      outcome = model$outcome,
      confounders = model$confounders,
      sn0 = sn0, sp0 = sp0, sn1 = sn1, sp1 = sp1,
      return_details = return_details,
      tolerance = tolerance,
      min_cell_size = min_cell_size
    )
  }

  # Without a violation, untested cells leave the verdict open
  support <- thin_cells(
    prepared_data,
    if (misclassified_variable == "exposure") c(mediator, outcome) else exposure,
    confounders, min_cell_size
  )
  n_untested <- nrow(support$thin)
  if (result$compatible && (n_untested > 0 || result$n_constraints_total == 0)) {
    result$compatible <- NA
    result$implied_probabilities <- NULL
    result$reason <- "insufficient_stratum_support"
    warn_untested("check_compatibility() found no violation, but could not test every cell, so it returns NA.",
                  support, confounders, min_cell_size)
  }

  # Convert result to S7 compatibility_test object
  return(compatibility_test(
    compatible = result$compatible,
    psi = psi,
    sn1 = sn1,
    sp1 = sp1,
    n_constraints_total = as.integer(result$n_constraints_total),
    n_constraints_satisfied = as.integer(result$n_constraints_satisfied),
    n_constraints_violated = as.integer(result$n_constraints_violated),
    violated_constraints = if (is.null(result$violated_constraints)) {
      data.frame()
    } else {
      result$violated_constraints
    },
    implied_probabilities = result$implied_probabilities,
    stratum_details = result$stratum_details,
    misclassified_variable = misclassified_variable,
    reason = result$reason,
    n_untested_cells = n_untested
  ))
}


#' Check Compatibility for Mediator Misclassification
#'
#' @keywords internal
#' @noRd
check_compatibility_mediator <- function(data,
                                        exposure,
                                        mediator,
                                        outcome,
                                        confounders,
                                        sn0, sp0, sn1, sp1,
                                        return_details,
                                        tolerance,
                                        min_cell_size) {

  # Get strata
  if (is.null(confounders) || length(confounders) == 0) {
    strata <- data.frame(stratum_id = 1)
    data$stratum_id <- 1
  } else {
    data <- data |>
      dplyr::group_by(across(all_of(confounders))) |>
      dplyr::mutate(stratum_id = cur_group_id()) |>
      dplyr::ungroup()
    strata <- data |>
      dplyr::select(stratum_id, all_of(confounders)) |>
      dplyr::distinct()
  }

  # Initialize storage
  all_compatible <- TRUE
  violated_constraints <- list()
  implied_probs_list <- list()
  stratum_details_list <- list()

  n_constraints_total <- 0
  n_constraints_satisfied <- 0

  # Loop over exposure levels and strata
  for (a in c(0, 1)) {
    for (s in strata$stratum_id) {
      # Get data for this (a, stratum) combination
      data_as <- data |>
        dplyr::filter(!!sym(exposure) == a, stratum_id == s)

      if (nrow(data_as) < min_cell_size) {
        # Sparse stratum - not tested
        if (return_details) {
          stratum_details_list[[paste0("a", a, "_s", s)]] <- list(
            compatible = NA,
            reason = sprintf("Sparse stratum (n < %d)", min_cell_size)
          )
        }
        next
      }

      # Compute observed joint probabilities
      obs_probs <- data_as |>
        dplyr::group_by(!!sym(outcome), !!sym(mediator)) |>
        dplyr::summarise(n = n(), .groups = "drop") |>
        dplyr::mutate(prob = n / sum(n)) |>
        dplyr::select(-n)

      # Extract P_11, P_10, P_01, P_00
      P <- matrix(0, nrow = 2, ncol = 2)
      for (j in 1:nrow(obs_probs)) {
        y_val <- obs_probs[[outcome]][j]
        m_val <- obs_probs[[mediator]][j]
        P[y_val + 1, m_val + 1] <- obs_probs$prob[j]
      }
      P_11 <- P[2, 2]
      P_10 <- P[2, 1]
      P_01 <- P[1, 2]
      P_00 <- P[1, 1]

      # Solve system of equations
      # System for Y=1
      A_mat_1 <- matrix(c(
        sn1, (1-sp1),
        (1-sn1), sp1
      ), nrow = 2, byrow = TRUE)

      b_vec_1 <- c(P_11, P_10)

      # System for Y=0
      A_mat_0 <- matrix(c(
        sn0, (1-sp0),
        (1-sn0), sp0
      ), nrow = 2, byrow = TRUE)

      b_vec_0 <- c(P_01, P_00)

      # Solve
      stratum_compatible <- TRUE
      reason <- NULL

      tryCatch({
        # Solve for Y=1
        theta_sol_1 <- solve(A_mat_1, b_vec_1)
        pi_gamma1 <- theta_sol_1[1]  # P(M=1, Y=1 | A=a, C)
        oneminuspi_gamma0_y1 <- theta_sol_1[2]  # P(M=0, Y=1 | A=a, C)

        # Solve for Y=0
        theta_sol_0 <- solve(A_mat_0, b_vec_0)
        pi_oneminusgamma1 <- theta_sol_0[1]  # P(M=1, Y=0 | A=a, C)
        oneminuspi_gamma0_y0 <- theta_sol_0[2]  # P(M=0, Y=0 | A=a, C)

        # Recover pi_a
        pi_a <- pi_gamma1 + pi_oneminusgamma1

        # Check constraint: 0 <= pi_a <= 1
        n_constraints_total <- n_constraints_total + 1
        if (pi_a < -tolerance || pi_a > 1 + tolerance) {
          stratum_compatible <- FALSE
          reason <- sprintf("pi_a = %.3f violates [0,1]", pi_a)
          violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
            stratum = s,
            exposure = a,
            constraint = "pi_a in [0,1]",
            value = pi_a,
            lower = 0,
            upper = 1
          )
        } else {
          n_constraints_satisfied <- n_constraints_satisfied + 1
        }

        # Ensure non-negative (with tolerance)
        pi_a <- max(0, min(1, pi_a))

        # Recover gamma parameters, as in bound_ne_mediator():
        #   gamma_a1 = P(Y=1 | M=1, a, C) = P(M=1, Y=1) / pi_a
        #   gamma_a0 = P(Y=1 | M=0, a, C) = P(M=0, Y=1) / (1 - pi_a)
        # Summing over Y in the numerator (#39) gives pi_a / pi_a = 1.
        # The "undefined" cut-off is fixed at 1e-6, as there, not `tolerance`:
        # tolerance = 0 would divide 0 by 0, and a large tolerance would skip
        # a real gamma check.
        if (pi_a < 1e-6) {
          gamma_a1 <- 0.5  # Undefined
          gamma_a0 <- oneminuspi_gamma0_y1 / (1 - pi_a)
        } else if (pi_a > 1 - 1e-6) {
          gamma_a1 <- pi_gamma1 / pi_a
          gamma_a0 <- 0.5  # Undefined
        } else {
          gamma_a1 <- pi_gamma1 / pi_a
          gamma_a0 <- oneminuspi_gamma0_y1 / (1 - pi_a)
        }

        # Check constraints: 0 <= gamma_a0, gamma_a1 <= 1
        n_constraints_total <- n_constraints_total + 2

        if (gamma_a0 < -tolerance || gamma_a0 > 1 + tolerance) {
          stratum_compatible <- FALSE
          reason <- sprintf("gamma_a0 = %.3f violates [0,1]", gamma_a0)
          violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
            stratum = s,
            exposure = a,
            constraint = "gamma_a0 in [0,1]",
            value = gamma_a0,
            lower = 0,
            upper = 1
          )
        } else {
          n_constraints_satisfied <- n_constraints_satisfied + 1
        }

        if (gamma_a1 < -tolerance || gamma_a1 > 1 + tolerance) {
          stratum_compatible <- FALSE
          reason <- sprintf("gamma_a1 = %.3f violates [0,1]", gamma_a1)
          violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
            stratum = s,
            exposure = a,
            constraint = "gamma_a1 in [0,1]",
            value = gamma_a1,
            lower = 0,
            upper = 1
          )
        } else {
          n_constraints_satisfied <- n_constraints_satisfied + 1
        }

        # Store implied probabilities if compatible
        if (stratum_compatible) {
          implied_probs_list[[paste0("a", a, "_s", s)]] <- list(
            pi_a = max(0, min(1, pi_a)),
            gamma_a0 = max(0, min(1, gamma_a0)),
            gamma_a1 = max(0, min(1, gamma_a1)),
            stratum_id = s,
            exposure = a
          )
        }

      }, error = function(e) {
        stratum_compatible <<- FALSE
        reason <<- paste("Matrix inversion failed:", e$message)
      })

      # Update overall compatibility
      if (!stratum_compatible) {
        all_compatible <- FALSE
      }

      # Store stratum details
      if (return_details) {
        stratum_details_list[[paste0("a", a, "_s", s)]] <- list(
          compatible = stratum_compatible,
          reason = reason,
          n_obs = nrow(data_as),
          observed_probs = list(P_11 = P_11, P_10 = P_10, P_01 = P_01, P_00 = P_00)
        )
      }
    }
  }

  # Compile results
  result <- list(
    compatible = all_compatible,
    n_constraints_total = n_constraints_total,
    n_constraints_satisfied = n_constraints_satisfied,
    n_constraints_violated = n_constraints_total - n_constraints_satisfied,
    violated_constraints = if (length(violated_constraints) > 0) {
      do.call(rbind, violated_constraints)
    } else {
      NULL
    },
    implied_probabilities = if (all_compatible) implied_probs_list else NULL,
    stratum_details = if (return_details) stratum_details_list else NULL
  )

  return(result)
}


#' Check Compatibility for Exposure Misclassification
#'
#' @keywords internal
#' @noRd
check_compatibility_exposure <- function(data,
                                        exposure,
                                        mediator,
                                        outcome,
                                        confounders,
                                        sn0, sp0, sn1, sp1,
                                        return_details,
                                        tolerance,
                                        min_cell_size) {

  # Get strata
  if (is.null(confounders) || length(confounders) == 0) {
    strata <- data.frame(stratum_id = 1)
    data$stratum_id <- 1
  } else {
    data <- data |>
      dplyr::group_by(across(all_of(confounders))) |>
      dplyr::mutate(stratum_id = cur_group_id()) |>
      dplyr::ungroup()
    strata <- data |>
      dplyr::select(stratum_id, all_of(confounders)) |>
      dplyr::distinct()
  }

  # Initialize storage
  all_compatible <- TRUE
  violated_constraints <- list()
  implied_probs_list <- list()
  stratum_details_list <- list()

  n_constraints_total <- 0
  n_constraints_satisfied <- 0

  # Loop over (M, Y, stratum) combinations
  for (m in c(0, 1)) {
    for (y in c(0, 1)) {
      for (s in strata$stratum_id) {
        # Get data for this combination
        data_mys <- data |>
          dplyr::filter(!!sym(mediator) == m, !!sym(outcome) == y, stratum_id == s)

        if (nrow(data_mys) < min_cell_size) {
          if (return_details) {
            stratum_details_list[[paste0("m", m, "_y", y, "_s", s)]] <- list(
              compatible = NA,
              reason = sprintf("Sparse cell (n < %d)", min_cell_size)
            )
          }
          next
        }

        # Compute observed P*(A*=a* | M=m, Y=y, C=c)
        obs_probs <- data_mys |>
          dplyr::group_by(!!sym(exposure)) |>
          dplyr::summarise(n = n(), .groups = "drop") |>
          dplyr::mutate(prob = n / sum(n))

        P_star_1 <- obs_probs$prob[obs_probs[[exposure]] == 1]
        P_star_0 <- obs_probs$prob[obs_probs[[exposure]] == 0]

        if (length(P_star_1) == 0) P_star_1 <- 0
        if (length(P_star_0) == 0) P_star_0 <- 0

        # Select sensitivity/specificity based on Y
        sn_y <- if (y == 1) sn1 else sn0
        sp_y <- if (y == 1) sp1 else sp0

        # Check testable implications of exposure misclassification
        stratum_compatible <- TRUE
        reason <- NULL

        # Constraint 1: P*_1 / P*_0 >= (1-sp_y) / sp_y
        n_constraints_total <- n_constraints_total + 1
        if (P_star_0 > tolerance) {
          ratio_1 <- P_star_1 / P_star_0
          lower_bound_1 <- (1 - sp_y) / sp_y

          if (ratio_1 < lower_bound_1 - tolerance) {
            stratum_compatible <- FALSE
            reason <- sprintf("Constraint 1 violated: %.3f < %.3f", ratio_1, lower_bound_1)
            violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
              stratum = s,
              mediator = m,
              outcome = y,
              constraint = "P*_1/P*_0 >= (1-Sp)/Sp",
              value = ratio_1,
              lower = lower_bound_1,
              upper = Inf
            )
          } else {
            n_constraints_satisfied <- n_constraints_satisfied + 1
          }
        } else {
          n_constraints_satisfied <- n_constraints_satisfied + 1
        }

        # Constraint 2: P*_0 / P*_1 >= (1-sn_y) / sn_y
        n_constraints_total <- n_constraints_total + 1
        if (P_star_1 > tolerance) {
          ratio_2 <- P_star_0 / P_star_1
          lower_bound_2 <- (1 - sn_y) / sn_y

          if (ratio_2 < lower_bound_2 - tolerance) {
            stratum_compatible <- FALSE
            reason <- sprintf("Constraint 2 violated: %.3f < %.3f", ratio_2, lower_bound_2)
            violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
              stratum = s,
              mediator = m,
              outcome = y,
              constraint = "P*_0/P*_1 >= (1-Sn)/Sn",
              value = ratio_2,
              lower = lower_bound_2,
              upper = Inf
            )
          } else {
            n_constraints_satisfied <- n_constraints_satisfied + 1
          }
        } else {
          n_constraints_satisfied <- n_constraints_satisfied + 1
        }

        # If compatible, solve for true probabilities
        if (stratum_compatible) {
          denom <- sn_y + sp_y - 1
          P_1 <- (sp_y * P_star_1 - (1 - sp_y) * P_star_0) / denom
          P_0 <- (sn_y * P_star_0 - (1 - sn_y) * P_star_1) / denom

          # Additional check: non-negativity
          n_constraints_total <- n_constraints_total + 2

          if (P_1 < -tolerance) {
            stratum_compatible <- FALSE
            reason <- sprintf("P(A=1|M,Y,C) = %.3f < 0", P_1)
            violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
              stratum = s,
              mediator = m,
              outcome = y,
              constraint = "P(A=1) >= 0",
              value = P_1,
              lower = 0,
              upper = 1
            )
          } else {
            n_constraints_satisfied <- n_constraints_satisfied + 1
          }

          if (P_0 < -tolerance) {
            stratum_compatible <- FALSE
            reason <- sprintf("P(A=0|M,Y,C) = %.3f < 0", P_0)
            violated_constraints[[length(violated_constraints) + 1]] <- data.frame(
              stratum = s,
              mediator = m,
              outcome = y,
              constraint = "P(A=0) >= 0",
              value = P_0,
              lower = 0,
              upper = 1
            )
          } else {
            n_constraints_satisfied <- n_constraints_satisfied + 1
          }

          # Store implied probabilities
          if (stratum_compatible) {
            implied_probs_list[[paste0("m", m, "_y", y, "_s", s)]] <- c(
              P_1 = max(0, P_1),
              P_0 = max(0, P_0),
              stratum_id = s,
              M = m,
              Y = y
            )
          }
        }

        # Update overall compatibility
        if (!stratum_compatible) {
          all_compatible <- FALSE
        }

        # Store stratum details
        if (return_details) {
          stratum_details_list[[paste0("m", m, "_y", y, "_s", s)]] <- list(
            compatible = stratum_compatible,
            reason = reason,
            n_obs = nrow(data_mys),
            observed_probs = list(P_star_1 = P_star_1, P_star_0 = P_star_0)
          )
        }
      }
    }
  }

  # Compile results
  result <- list(
    compatible = all_compatible,
    n_constraints_total = n_constraints_total,
    n_constraints_satisfied = n_constraints_satisfied,
    n_constraints_violated = n_constraints_total - n_constraints_satisfied,
    violated_constraints = if (length(violated_constraints) > 0) {
      do.call(rbind, violated_constraints)
    } else {
      NULL
    },
    implied_probabilities = if (all_compatible) implied_probs_list else NULL,
    stratum_details = if (return_details) stratum_details_list else NULL
  )

  return(result)
}
