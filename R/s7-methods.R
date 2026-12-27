#' S7 Methods for medrobust Classes
#'
#' @description
#' Generic methods (print, summary, format, etc.) for S7 classes in medrobust.
#'
#' @name s7-methods
#' @keywords internal
#' @noRd
NULL

#' @importFrom S7 method method<-
NULL

# =============================================================================
# Methods for medrobust_bounds
# =============================================================================

#' Print method for medrobust_bounds
#'
#' @param x A medrobust_bounds object
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(print, medrobust_bounds) <- function(x, ...) {
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("PARTIAL IDENTIFICATION BOUNDS\n")
  cat(strrep("=", 70), "\n\n")

  # Effect scale
  cat("Effect Scale:", x@effect_scale, "\n")
  cat("Misclassified Variable:", x@misclassified_variable, "\n\n")

  # Infeasible banner: no compatible parameter sets were found.
  tested <- !identical(x@reason, "insufficient_stratum_support")
  if (!tested) {
    cat(sprintf("Not tested: some cells have fewer than %d rows (reason: %s)\n",
                x@min_cell_size, x@reason))
    cat("See the section on confounders in ?bound_ne.\n\n")
  } else if (identical(x@reason, "no_defined_effect")) {
    missing <- c("NIE", "NDE")[is.na(c(x@NIE_lower, x@NDE_lower))]
    cat("No bounds for the ", paste(missing, collapse = " and "),
        ": not defined at any compatible parameter set\n\n", sep = "")
  } else if (.no_bounds(x)) {
    reason_txt <- if (is.null(x@reason)) "no compatible parameter sets" else x@reason
    cat(sprintf("Infeasible: no compatible parameter sets (reason: %s)\n\n", reason_txt))
  }
  extremes <- .edge_property(x, "extremes")

  # Bounds
  cat(strrep("-", 70), "\n")
  cat("NATURAL INDIRECT EFFECT (NIE)\n")
  cat(strrep("-", 70), "\n")
  cat(sprintf("  Lower Bound: %.4f\n", x@NIE_lower))
  cat(sprintf("  Upper Bound: %.4f\n", x@NIE_upper))
  cat(sprintf("  Width:       %.4f\n\n", x@NIE_upper - x@NIE_lower))

  cat(strrep("-", 70), "\n")
  cat("NATURAL DIRECT EFFECT (NDE)\n")
  cat(strrep("-", 70), "\n")
  cat(sprintf("  Lower Bound: %.4f\n", x@NDE_lower))
  cat(sprintf("  Upper Bound: %.4f\n", x@NDE_upper))
  cat(sprintf("  Width:       %.4f\n\n", x@NDE_upper - x@NDE_lower))
  if (any(extremes$infinite)) {
    cat("A bound of 0 or Inf is the true limit: a mean outcome reaches 0 or 1 there. Either\n")
    cat("the sensitivity region is too wide to bound the effect on that side, or an exposure\n")
    cat("group has no events (or only events).\n\n")
  }

  # Sensitivity analysis summary
  cat(strrep("-", 70), "\n")
  cat("SENSITIVITY ANALYSIS\n")
  cat(strrep("-", 70), "\n")
  if (is.null(.edge_property(x, "data_limits"))) {
    cat(sprintf("  Parameter sets evaluated: %d\n", x@n_evaluated))
  } else {
    cat("  The bounds come from a search of the edges. The counts describe a separate\n")
    cat("  even sample of the region.\n")
    cat(sprintf("  Parameter sets sampled:   %d\n", x@n_evaluated))
  }
  if (tested) {
    cat(sprintf("  Compatible sets:          %d (%.1f%%)\n",
                x@n_compatible, 100 * (1 - x@falsified_proportion)))
    cat(sprintf("  Falsified sets:           %d (%.1f%%)\n\n",
                x@n_evaluated - x@n_compatible, 100 * x@falsified_proportion))
  } else {
    cat("  Compatible sets:          not tested\n")
    cat("  Falsified sets:           not tested\n\n")
  }

  # Bootstrap CIs if available
  if (!is.null(x@bootstrap_results)) {
    cat(strrep("-", 70), "\n")
    cat("BOOTSTRAP CONFIDENCE INTERVALS\n")
    cat(strrep("-", 70), "\n")
    cat(sprintf("  Method: %s\n", x@bootstrap_results@method))
    cat(sprintf("  Replications: %d\n", x@bootstrap_results@n_reps))
    cat(sprintf("  Confidence Level: %.1f%%\n\n",
                100 * x@bootstrap_results@confidence_level))

    cat(sprintf("  NIE Lower: [%.4f, %.4f]\n",
                x@bootstrap_results@nie_lower_ci[1],
                x@bootstrap_results@nie_lower_ci[2]))
    cat(sprintf("  NIE Upper: [%.4f, %.4f]\n",
                x@bootstrap_results@nie_upper_ci[1],
                x@bootstrap_results@nie_upper_ci[2]))
    cat(sprintf("  NDE Lower: [%.4f, %.4f]\n",
                x@bootstrap_results@nde_lower_ci[1],
                x@bootstrap_results@nde_lower_ci[2]))
    cat(sprintf("  NDE Upper: [%.4f, %.4f]\n\n",
                x@bootstrap_results@nde_upper_ci[1],
                x@bootstrap_results@nde_upper_ci[2]))
  }

  cat(strrep("=", 70), "\n")
  cat("Use summary() for detailed diagnostics\n")
  cat(strrep("=", 70), "\n\n")

  invisible(x)
}


#' Summary method for medrobust_bounds
#'
#' @param object A medrobust_bounds object
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(summary, medrobust_bounds) <- function(object, ...) {
  # Print basic info
  print(object)

  # Additional diagnostics
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("DETAILED SUMMARY\n")
  cat(strrep("=", 70), "\n\n")

  # Sensitivity region
  cat("Sensitivity Region:\n")
  cat(sprintf("  Sn0:     [%.3f, %.3f]\n",
              object@sensitivity_region@sn0_range[1],
              object@sensitivity_region@sn0_range[2]))
  cat(sprintf("  Sp0:     [%.3f, %.3f]\n",
              object@sensitivity_region@sp0_range[1],
              object@sensitivity_region@sp0_range[2]))
  cat(sprintf("  psi_Sn:    [%.3f, %.3f]\n",
              object@sensitivity_region@psi_sn_range[1],
              object@sensitivity_region@psi_sn_range[2]))
  cat(sprintf("  psi_Sp:    [%.3f, %.3f]\n\n",
              object@sensitivity_region@psi_sp_range[1],
              object@sensitivity_region@psi_sp_range[2]))

  # Naive estimates if available
  naive <- object@naive_estimates
  if (length(naive) > 0) {
    cat("Naive Estimates (no measurement error correction):\n")
    cat(sprintf("  NIE: %.4f\n", naive$nie))
    cat(sprintf("  NDE: %.4f\n\n", naive$nde))
  }

  # Data summary if available
  if (!is.null(object@data_summary)) {
    cat("Data Summary:\n")
    cat(sprintf("  Sample size: %d\n", object@data_summary$n))
    if (!is.null(object@data_summary$n_strata)) {
      cat(sprintf("  Number of strata: %d\n", object@data_summary$n_strata))
    }
    cat("\n")
  }

  # Parameter sets behind the bounds
  extremes <- .edge_property(object, "extremes")
  if (!is.null(extremes)) {
    cat("Parameter Sets Behind the Bounds:\n")
    print(extremes[c("bound", "sn0", "sp0", "psi_sn", "psi_sp", "NIE", "NDE")], row.names = FALSE)
    cat("\n")
  }
  data_limits <- .edge_property(object, "data_limits")
  if (!is.null(data_limits)) {
    cat("Lower Limits Set by the Data:\n")
    print(data_limits, row.names = FALSE)
    cat("\n")
  }

  # Compatible sets preview
  if (nrow(object@compatible_sets) > 0) {
    cat("Compatible Parameter Sets (first 5):\n")
    print(head(object@compatible_sets, 5))
    cat("\n")
  }

  invisible(object)
}


#' Convert partial identification bounds to a data frame
#'
#' @description
#' \code{as.data.frame()} on a \code{\link{medrobust_bounds}} object (as returned by
#' \code{\link{bound_ne}}) returns a one-row data frame of the bounds and fit summary,
#' convenient for tabulating or combining results across analyses.
#'
#' This is an S7 method for the base generic; call it as \code{as.data.frame(bounds)}.
#'
#' @param x A \code{\link{medrobust_bounds}} object.
#' @param ... Ignored.
#'
#' @return A one-row \code{data.frame} with columns \code{NIE_lower}, \code{NIE_upper},
#'   \code{NDE_lower}, \code{NDE_upper}, \code{NIE_width}, \code{NDE_width} (upper minus lower),
#'   \code{effect_scale}, \code{misclassified_variable}, \code{n_compatible}, \code{n_evaluated},
#'   and \code{falsified_proportion}. If the object carries bootstrap results, it
#'   also has percentile-interval columns for each bound endpoint
#'   (\code{NIE_lower_ci_lower}, \code{NIE_lower_ci_upper}, ..., \code{NDE_upper_ci_upper})
#'   plus \code{bootstrap_method} and \code{bootstrap_n_reps}. Analytic (Imbens-Manski)
#'   intervals are not included; use \code{x@analytic_ci}.
#'
#' @seealso \code{\link{bound_ne}}, \code{\link{medrobust_bounds}}
#' @name as.data.frame.medrobust_bounds
NULL

# S7 method for the base S3 generic; documented above.
#' @noRd
#' @export
method(as.data.frame, medrobust_bounds) <- function(x, ...) {
  # Create wide-format data frame with one row
  result <- data.frame(
    NIE_lower = x@NIE_lower,
    NIE_upper = x@NIE_upper,
    NDE_lower = x@NDE_lower,
    NDE_upper = x@NDE_upper,
    NIE_width = x@NIE_upper - x@NIE_lower,
    NDE_width = x@NDE_upper - x@NDE_lower,
    effect_scale = x@effect_scale,
    misclassified_variable = x@misclassified_variable,
    n_compatible = x@n_compatible,
    n_evaluated = x@n_evaluated,
    falsified_proportion = x@falsified_proportion,
    stringsAsFactors = FALSE
  )

  # Add bootstrap CIs if available
  if (!is.null(x@bootstrap_results)) {
    result$NIE_lower_ci_lower <- x@bootstrap_results@nie_lower_ci[1]
    result$NIE_lower_ci_upper <- x@bootstrap_results@nie_lower_ci[2]
    result$NIE_upper_ci_lower <- x@bootstrap_results@nie_upper_ci[1]
    result$NIE_upper_ci_upper <- x@bootstrap_results@nie_upper_ci[2]
    result$NDE_lower_ci_lower <- x@bootstrap_results@nde_lower_ci[1]
    result$NDE_lower_ci_upper <- x@bootstrap_results@nde_lower_ci[2]
    result$NDE_upper_ci_lower <- x@bootstrap_results@nde_upper_ci[1]
    result$NDE_upper_ci_upper <- x@bootstrap_results@nde_upper_ci[2]
    result$bootstrap_method <- x@bootstrap_results@method
    result$bootstrap_n_reps <- x@bootstrap_results@n_reps
  }

  return(result)
}

#' Print, summarize and plot partial identification bounds
#'
#' @description
#' Methods for the result of \code{\link{bound_ne}}:
#' \itemize{
#'   \item \code{print(bounds)} shows the bounds, the number of compatible parameter sets
#'     and the bootstrap intervals, if any.
#'   \item \code{summary(bounds)} adds the sensitivity region, the naive estimates and the
#'     first compatible parameter sets.
#'   \item \code{plot(bounds)} draws the bounds of both effects as error bars, with the
#'     naive estimates as diamonds and a dashed line at no effect.
#' }
#' None of them shows the analytic confidence intervals; use \code{bounds@analytic_ci}.
#'
#' @return \code{print()} and \code{summary()} return the object invisibly;
#'   \code{plot()} returns a ggplot2 object.
#'
#' @examples
#' \donttest{
#' bounds <- bound_ne(
#'   data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
#'   confounders = "C1", misclassified_variable = "mediator",
#'   sensitivity_region = sensitivity_region(
#'     sn0_range = c(0.50, 0.70), sp0_range = c(0.90, 0.99),
#'     psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
#'   ),
#'   n_grid = 10, verbose = FALSE
#' )
#' summary(bounds)
#' plot(bounds)
#' }
#'
#' @seealso \code{\link{bound_ne}}, \code{\link{sensitivity_plot}},
#'   \code{\link{as.data.frame.medrobust_bounds}}
#' @name plot.medrobust_bounds
#' @aliases summary.medrobust_bounds print.medrobust_bounds
NULL

#' Plot method for medrobust_bounds
#'
#' @param x A medrobust_bounds object
#' @param ... Additional arguments (ignored)
#' @importFrom ggplot2 ggplot aes geom_errorbar geom_point geom_hline
#' @importFrom ggplot2 labs theme_bw coord_flip scale_color_manual annotate
#' @noRd
#' @export
method(plot, medrobust_bounds) <- function(x, ...) {

  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("ggplot2 required for plotting. Install with: install.packages('ggplot2')")
  }

  # Prepare data for plotting
  bounds_data <- data.frame(
    effect = c("NIE", "NDE"),
    lower = c(x@NIE_lower, x@NDE_lower),
    upper = c(x@NIE_upper, x@NDE_upper),
    stringsAsFactors = FALSE
  )

  # Add naive estimates if available
  naive <- x@naive_estimates
  if (length(naive) > 0) {
    bounds_data$naive <- c(
      naive$nie,
      naive$nde
    )
  }

  # Add bootstrap CIs if available
  if (!is.null(x@bootstrap_results)) {
    bounds_data$ci_lower_low <- c(
      x@bootstrap_results@nie_lower_ci[1],
      x@bootstrap_results@nde_lower_ci[1]
    )
    bounds_data$ci_lower_high <- c(
      x@bootstrap_results@nie_lower_ci[2],
      x@bootstrap_results@nde_lower_ci[2]
    )
    bounds_data$ci_upper_low <- c(
      x@bootstrap_results@nie_upper_ci[1],
      x@bootstrap_results@nde_upper_ci[1]
    )
    bounds_data$ci_upper_high <- c(
      x@bootstrap_results@nie_upper_ci[2],
      x@bootstrap_results@nde_upper_ci[2]
    )
  }

  # Determine null value based on effect scale
  null_value <- if (x@effect_scale == "RD") 0 else 1

  # Create main plot
  p <- ggplot2::ggplot(bounds_data, ggplot2::aes(x = effect)) +
    # Bounds intervals
    ggplot2::geom_errorbar(
      ggplot2::aes(ymin = lower, ymax = upper),
      width = 0.3, linewidth = 1.5, color = "steelblue"
    ) +
    # Points at bound endpoints
    ggplot2::geom_point(
      ggplot2::aes(y = lower),
      size = 3, color = "steelblue", shape = 16
    ) +
    ggplot2::geom_point(
      ggplot2::aes(y = upper),
      size = 3, color = "steelblue", shape = 16
    ) +
    # Null hypothesis line
    ggplot2::geom_hline(
      yintercept = null_value,
      linetype = "dashed", color = "red", alpha = 0.7
    ) +
    ggplot2::labs(
      title = "Partial Identification Bounds",
      subtitle = sprintf(
        "Sensitivity Analysis: %s misclassification (%d/%d compatible sets)",
        x@misclassified_variable, x@n_compatible, x@n_evaluated
      ),
      x = "Causal Effect",
      y = paste("Effect (", x@effect_scale, ")", sep = "")
    ) +
    ggplot2::theme_bw() +
    ggplot2::coord_flip()

  # Add naive estimates if available
  if (!is.null(naive)) {
    p <- p + ggplot2::geom_point(
      ggplot2::aes(y = naive),
      size = 3, color = "coral", shape = 18
    )
  }

  # Add bootstrap CIs if available
  if (!is.null(x@bootstrap_results)) {
    # Lower bound CI
    p <- p + ggplot2::geom_errorbar(
      ggplot2::aes(ymin = ci_lower_low, ymax = ci_lower_high),
      width = 0.15, linewidth = 0.8, color = "darkblue", alpha = 0.5
    )
    # Upper bound CI
    p <- p + ggplot2::geom_errorbar(
      ggplot2::aes(ymin = ci_upper_low, ymax = ci_upper_high),
      width = 0.15, linewidth = 0.8, color = "darkblue", alpha = 0.5
    )
  }

  return(p)
}


# =============================================================================
# Methods for compatibility_test
# =============================================================================

#' Print Method for compatibility_test
#'
#' @description
#' Prints a formatted report of a falsification test returned by
#' \code{\link{check_compatibility}}. This is an S7 method for the base
#' generic; call it as \code{print(x)}.
#'
#' @param x An object of class \code{\link{compatibility_test}}.
#' @param ... Additional arguments (currently unused).
#'
#' @return Invisibly returns the input object.
#'
#' @seealso \code{\link{check_compatibility}}, \code{\link{summary.compatibility_test}}
#' @name print.compatibility_test
NULL

# S7 method for the base S3 generic; documented above.
#' @noRd
#' @export
method(print, compatibility_test) <- function(x, ...) {
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("COMPATIBILITY TEST\n")
  cat(strrep("=", 70), "\n\n")

  # Tested parameters
  cat("Tested Parameters:\n")
  cat("  Sn0:", sprintf("%.3f", x@psi$sn0), "\n")
  cat("  Sp0:", sprintf("%.3f", x@psi$sp0), "\n")
  cat("  psi_Sn:", sprintf("%.3f", x@psi$psi_sn), "\n")
  cat("  psi_Sp:", sprintf("%.3f", x@psi$psi_sp), "\n")

  if (!is.null(x@sn1) && !is.null(x@sp1)) {
    cat("  -> Sn1:", sprintf("%.3f", x@sn1), "\n")
    cat("  -> Sp1:", sprintf("%.3f", x@sp1), "\n")
  }

  cat("\n")
  cat(strrep("-", 70), "\n")

  # Result
  if (is.na(x@compatible)) {
    cat("RESULT: Not tested [NA]\n")
    cat(strrep("-", 70), "\n\n")

    cat("No tested cell violates a constraint, but some cells have too few rows\n")
    cat("to be tested, so the data give no verdict on these parameters.\n\n")
    cat("Cells not tested:", x@n_untested_cells, "\n")
    cat("Constraints satisfied:", x@n_constraints_satisfied, "/",
        x@n_constraints_total, "\n")
    cat("Reason:", x@reason, "\n\n")

  } else if (x@compatible) {
    cat("RESULT: Compatible [PASS]\n")
    cat(strrep("-", 70), "\n\n")

    cat("The specified misclassification parameters are consistent with\n")
    cat("the observed data. All testable implications are satisfied.\n\n")

    if (x@n_constraints_total > 0) {
      cat("Constraints satisfied:", x@n_constraints_satisfied, "/",
          x@n_constraints_total, "\n\n")
    }

    if (!is.null(x@implied_probabilities)) {
      cat("Implied true causal parameters have been successfully solved.\n")
      cat("Use summary() to see detailed results.\n")
    }

  } else {
    cat("RESULT: NOT Compatible [FAIL]\n")
    cat(strrep("-", 70), "\n\n")

    if (!is.null(x@reason)) {
      cat("Reason:", x@reason, "\n\n")
    } else {
      cat("The specified misclassification parameters are NOT consistent\n")
      cat("with the observed data. Some testable implications are violated.\n\n")

      if (x@n_constraints_total > 0) {
        cat("Constraints satisfied:", x@n_constraints_satisfied, "/",
            x@n_constraints_total, "\n")
        cat("Constraints violated:", x@n_constraints_violated, "\n\n")
      }

      if (nrow(x@violated_constraints) > 0) {
        cat("Violated Constraints:\n")
        print(head(x@violated_constraints, 10), row.names = FALSE)
        if (nrow(x@violated_constraints) > 10) {
          cat("... and", nrow(x@violated_constraints) - 10, "more\n")
        }
        cat("\n")
      }
    }
  }

  cat(strrep("=", 70), "\n\n")

  invisible(x)
}


#' Summary Method for compatibility_test
#'
#' @description
#' Prints a detailed summary of a falsification test returned by
#' \code{\link{check_compatibility}}. This is an S7 method for the base
#' generic; call it as \code{summary(object)}.
#'
#' @param object An object of class \code{\link{compatibility_test}}.
#' @param ... Additional arguments (currently unused).
#'
#' @return Invisibly returns the input object.
#'
#' @seealso \code{\link{check_compatibility}}, \code{\link{print.compatibility_test}}
#' @name summary.compatibility_test
NULL

# S7 method for the base S3 generic; documented above.
#' @noRd
#' @export
method(summary, compatibility_test) <- function(object, ...) {
  # Print basic info
  print(object)

  # Additional details if available
  if (!is.null(object@stratum_details) && length(object@stratum_details) > 0) {
    cat("\n")
    cat(strrep("=", 70), "\n")
    cat("DETAILED COMPATIBILITY ANALYSIS\n")
    cat(strrep("=", 70), "\n\n")

    cat("STRATUM-LEVEL DETAILS\n")
    cat(strrep("-", 70), "\n\n")

    for (stratum_name in names(object@stratum_details)) {
      detail <- object@stratum_details[[stratum_name]]
      cat("Stratum:", stratum_name, "\n")
      if (!is.null(detail$satisfied)) {
        cat("  Satisfied:", detail$satisfied, "\n")
      }
      if (!is.null(detail$n_satisfied)) {
        cat("  Constraints satisfied:", detail$n_satisfied, "\n")
      }
      if (!is.null(detail$reason)) {
        cat("  Reason:", detail$reason, "\n")
      }
      if (!is.null(detail$n_obs)) {
        cat("  n =", detail$n_obs, "\n")
      }
      cat("\n")
    }
  }

  invisible(object)
}


# =============================================================================
# Methods for falsification_summary
# =============================================================================

#' Print method for falsification_summary
#'
#' @param x A falsification_summary object
#' @param digits Integer. Number of decimal places. Default is 3.
#' @noRd
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(print, .falsification_summary_class) <- function(x, digits = 3, ...) {
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("FALSIFICATION SUMMARY\n")
  cat(strrep("=", 70), "\n\n")

  # Overall
  cat("Overall Falsification:\n")
  cat("  Total parameter sets evaluated:", x@n_evaluated, "\n")
  cat("  Compatible sets:", x@n_compatible,
      sprintf("(%.1f%%)\n", 100 * (1 - x@overall)))
  cat("  Falsified sets:", x@n_falsified,
      sprintf("(%.1f%%)\n\n", 100 * x@overall))

  # Interpretation
  if (x@overall > 0.8) {
    cat("  -> High falsification: Data strongly constrain the parameter space\n")
    cat("     Bounds are relatively sharp given the sensitivity region.\n\n")
  } else if (x@overall > 0.5) {
    cat("  -> Moderate falsification: Data provide meaningful constraints\n")
    cat("     Some regions of parameter space are ruled out.\n\n")
  } else if (x@overall > 0.2) {
    cat("  -> Low falsification: Weak data constraints\n")
    cat("     Most of the sensitivity region remains compatible.\n\n")
  } else {
    cat("  -> Very low falsification: Minimal data constraints\n")
    cat("     Consider narrowing the sensitivity region or collecting more data.\n\n")
  }

  # Parameter-specific
  if (!is.null(x@by_parameter)) {
    cat(strrep("-", 70), "\n")
    cat("Parameter-Specific Falsification:\n")
    cat(strrep("-", 70), "\n\n")

    param_table <- data.frame(
      Parameter = names(x@by_parameter),
      Mean_Falsification = sapply(x@by_parameter, function(p) {
        mean(p$falsification_rate, na.rm = TRUE)
      }),
      Min_Falsification = sapply(x@by_parameter, function(p) {
        min(p$falsification_rate, na.rm = TRUE)
      }),
      Max_Falsification = sapply(x@by_parameter, function(p) {
        max(p$falsification_rate, na.rm = TRUE)
      })
    )

    param_table$Mean_Falsification <- sprintf(paste0("%.", digits, "f"),
                                              param_table$Mean_Falsification)
    param_table$Min_Falsification <- sprintf(paste0("%.", digits, "f"),
                                            param_table$Min_Falsification)
    param_table$Max_Falsification <- sprintf(paste0("%.", digits, "f"),
                                            param_table$Max_Falsification)

    print(param_table, row.names = FALSE)
    cat("\n")

    if (length(x@most_constrained) > 0) {
      cat("Most constrained parameters:",
          paste(x@most_constrained, collapse = ", "), "\n")
    }
    if (length(x@least_constrained) > 0) {
      cat("Least constrained parameters:",
          paste(x@least_constrained, collapse = ", "), "\n")
    }
    if (length(x@most_constrained) == 0) {
      cat("Most and least constrained parameters: none, all mean rates are equal\n")
    }
    cat("\n")
  }

  cat(strrep("=", 70), "\n\n")

  invisible(x)
}


#' Summary method for falsification_summary
#'
#' @param object A falsification_summary object
#' @noRd
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(summary, .falsification_summary_class) <- function(object, ...) {
  print(object)
  invisible(object)
}


# =============================================================================
# Methods for sensitivity_region
# =============================================================================

#' Print method for sensitivity_region
#'
#' @param x A sensitivity_region object
#' @noRd
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(print, .sensitivity_region_class) <- function(x, ...) {
  cat("\nSensitivity Region (Theta_psi):\n")
  cat(strrep("-", 40), "\n")
  cat(sprintf("  Sn0:  [%.3f, %.3f]\n", x@sn0_range[1], x@sn0_range[2]))
  cat(sprintf("  Sp0:  [%.3f, %.3f]\n", x@sp0_range[1], x@sp0_range[2]))
  cat(sprintf("  psi_Sn: [%.3f, %.3f]\n", x@psi_sn_range[1], x@psi_sn_range[2]))
  cat(sprintf("  psi_Sp: [%.3f, %.3f]\n", x@psi_sp_range[1], x@psi_sp_range[2]))
  cat(strrep("-", 40), "\n\n")

  invisible(x)
}


#' Convert a sensitivity region to a list
#'
#' @description
#' \code{as.list()} on a sensitivity region object (as returned by
#' \code{\link{sensitivity_region}}) returns its four parameter ranges as a
#' plain named list, the same shape accepted by the \code{sensitivity_region}
#' argument of \code{\link{bound_ne}}.
#'
#' This is an S7 method for the base generic; call it as \code{as.list(region)}.
#'
#' @param x A sensitivity region object created by \code{\link{sensitivity_region}}.
#' @param ... Ignored.
#'
#' @return A named list with elements \code{sn0_range}, \code{sp0_range},
#'   \code{psi_sn_range}, and \code{psi_sp_range}, each a length-2 numeric
#'   vector \code{c(lower, upper)}.
#'
#' @seealso \code{\link{sensitivity_region}}, \code{\link{bound_ne}}
#' @name as.list.sensitivity_region
NULL

# S7 method for the base S3 generic; documented above.
#' @noRd
#' @export
method(as.list, .sensitivity_region_class) <- function(x, ...) {
  list(
    sn0_range = x@sn0_range,
    sp0_range = x@sp0_range,
    psi_sn_range = x@psi_sn_range,
    psi_sp_range = x@psi_sp_range
  )
}


# =============================================================================
# Methods for bootstrap_results
# =============================================================================

#' Print method for bootstrap_results
#'
#' @noRd
#' @param x A bootstrap_results object
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(print, bootstrap_results) <- function(x, ...) {
  cat("\nBootstrap Confidence Intervals\n")
  cat(strrep("-", 50), "\n")
  cat(sprintf("Method: %s\n", x@method))
  cat(sprintf("Replications: %d (failed: %d)\n", x@n_reps, x@n_failed))
  cat(sprintf("Confidence Level: %.0f%%\n\n", 100 * x@confidence_level))

  cat(sprintf("NIE Lower: [%.4f, %.4f]\n", x@nie_lower_ci[1], x@nie_lower_ci[2]))
  cat(sprintf("NIE Upper: [%.4f, %.4f]\n", x@nie_upper_ci[1], x@nie_upper_ci[2]))
  cat(sprintf("NDE Lower: [%.4f, %.4f]\n", x@nde_lower_ci[1], x@nde_lower_ci[2]))
  cat(sprintf("NDE Upper: [%.4f, %.4f]\n", x@nde_upper_ci[1], x@nde_upper_ci[2]))
  cat(strrep("-", 50), "\n\n")

  invisible(x)
}

# =============================================================================
# Methods for simulated_dm_data
# =============================================================================

#' Print method for simulated_dm_data
#'
#' @noRd
#' @param x A simulated_dm_data object
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(print, simulated_dm_data) <- function(x, ...) {
  
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("SIMULATED DATA WITH DIFFERENTIAL MISCLASSIFICATION\n")
  cat(strrep("=", 70), "\n\n")
  
  # Sample size
  cat("Sample size: n =", nrow(x@observed), "\n")
  cat("Misclassified variable:", 
      tools::toTitleCase(x@generation_params$misclass_type), "\n\n")
  
  # Misclassification parameters
  cat(strrep("-", 70), "\n")
  cat("MISCLASSIFICATION PARAMETERS\n")
  cat(strrep("-", 70), "\n\n")
  
  dm <- x@generation_params$dm_params
  cat("Specified:\n")
  cat("  Sn0:", sprintf("%.3f", dm$sn0), "\n")
  cat("  Sp0:", sprintf("%.3f", dm$sp0), "\n")
  cat("  psi_Sn:", sprintf("%.3f", dm$psi_sn), "\n")
  cat("  psi_Sp:", sprintf("%.3f", dm$psi_sp), "\n\n")
  
  if (!is.null(x@misclassification_applied)) {
    emp <- x@misclassification_applied$empirical
    cat("Empirical (from simulated data):\n")
    cat("  Sn0:", sprintf("%.3f", emp$sn0), "\n")
    cat("  Sp0:", sprintf("%.3f", emp$sp0), "\n")
    cat("  Sn1:", sprintf("%.3f", emp$sn1), "\n")
    cat("  Sp1:", sprintf("%.3f", emp$sp1), "\n")
    cat("  Overall misclassification rate:", 
        sprintf("%.1f%%\n\n", 100 * x@misclassification_applied$misclassification_rate))
  }
  
  # True causal effects
  if (!is.null(x@true_effects)) {
    cat(strrep("-", 70), "\n")
    cat("TRUE CAUSAL EFFECTS\n")
    cat(strrep("-", 70), "\n\n")
    
    cat("Odds Ratio Scale:\n")
    cat("  NIE:", sprintf("%.3f", x@true_effects$NIE_OR), "\n")
    cat("  NDE:", sprintf("%.3f", x@true_effects$NDE_OR), "\n")
    cat("  TCE:", sprintf("%.3f", x@true_effects$TCE_OR), "\n")
    cat("  PM:", sprintf("%.3f", x@true_effects$PM_OR), "\n\n")
    
    cat("Risk Ratio Scale:\n")
    cat("  NIE:", sprintf("%.3f", x@true_effects$NIE_RR), "\n")
    cat("  NDE:", sprintf("%.3f", x@true_effects$NDE_RR), "\n")
    cat("  TCE:", sprintf("%.3f", x@true_effects$TCE_RR), "\n\n")
    
    cat("Risk Difference Scale:\n")
    cat("  NIE:", sprintf("%.3f", x@true_effects$NIE_RD), "\n")
    cat("  NDE:", sprintf("%.3f", x@true_effects$NDE_RD), "\n")
    cat("  TCE:", sprintf("%.3f", x@true_effects$TCE_RD), "\n\n")
  }
  
  # Data preview
  cat(strrep("-", 70), "\n")
  cat("DATA PREVIEW\n")
  cat(strrep("-", 70), "\n\n")
  
  cat("Observed data (first 6 rows):\n")
  print(head(x@observed))
  
  if (!is.null(x@truth)) {
    cat("\nTrue data (first 6 rows):\n")
    print(head(x@truth))
  }
  
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("Use x@observed for analysis with bound_ne()\n")
  cat("Use x@true_effects to check if true effects are in bounds\n")
  cat(strrep("=", 70), "\n\n")
  
  invisible(x)
}


#' Summary method for simulated_dm_data
#'
#' @param object A simulated_dm_data object
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(summary, simulated_dm_data) <- function(object, ...) {
  
  print(object)
  
  # Additional diagnostics
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("ADDITIONAL DIAGNOSTICS\n")
  cat(strrep("=", 70), "\n\n")
  
  # Variable distributions
  cat("Variable Distributions (Observed Data):\n\n")
  
  for (var in names(object@observed)) {
    if (is.numeric(object@observed[[var]])) {
      vals <- unique(object@observed[[var]])
      if (length(vals) <= 10) {
        # Categorical/binary
        tab <- table(object@observed[[var]])
        prop <- prop.table(tab)
        cat(var, ":\n")
        print(data.frame(Value = names(tab), Count = as.numeric(tab), 
                        Proportion = as.numeric(prop)))
        cat("\n")
      } else {
        # Continuous
        cat(var, ": mean =", sprintf("%.3f", mean(object@observed[[var]])),
            ", sd =", sprintf("%.3f", sd(object@observed[[var]])), "\n\n")
      }
    }
  }
  
  # Confusion matrix
  if (!is.null(object@misclassification_applied$confusion_matrix)) {
    cat("\nConfusion Matrix (True vs. Observed):\n")
    print(object@misclassification_applied$confusion_matrix)
    cat("\n")
  }
  
  invisible(object)
}


# =============================================================================
# Methods for power_analysis_result
# =============================================================================

#' Print method for power_analysis_result
#'
#' @param x A power_analysis_result object
#' @param ... Additional arguments (ignored)
#' @noRd
#' @export
method(print, power_analysis_result) <- function(x, ...) {
  
  cat("\n")
  cat(strrep("=", 70), "\n")
  cat("SIMULATED BOUNDS BY SAMPLE SIZE\n")
  cat(strrep("=", 70), "\n\n")
  
  cat("Effect:", x@simulation_params$effect, "\n")
  cat("True effect value:", sprintf("%.3f", x@true_effect), "\n")
  cat("Misclassified variable:", 
      tools::toTitleCase(x@simulation_params$misclass_type), "\n\n")
  
  cat(strrep("-", 70), "\n")
  cat("RESULTS\n")
  cat(strrep("-", 70), "\n\n")
  
  print(x@power_curve, row.names = FALSE)
  
  cat("\nn_usable:      samples that gave bounds; the other columns use only these\n")
  cat("excludes_null: share of samples whose bounds do not contain 1. It is\n")
  cat("               not statistical power: it can be high when the true effect is 1.\n")
  cat("coverage:      share of samples whose bounds contain the true effect\n\n")
  
  if (!is.null(x@target_width) && !is.na(x@recommended_n_width)) {
    cat("Smallest tested sample size with median width <= ", x@target_width, ": n = ",
        x@recommended_n_width, " (",
        x@power_curve$n_usable[match(x@recommended_n_width, x@power_curve$n)],
        " usable samples)\n\n", sep = "")
  } else if (!is.null(x@target_width)) {
    cat("Median width was above", x@target_width, "at every tested sample size\n")
    cat("  Consider: larger sample sizes or narrower sensitivity region\n\n")
  }
  
  cat(strrep("=", 70), "\n")
  cat("Use plot() to see the curves\n")
  cat(strrep("=", 70), "\n\n")
  
  invisible(x)
}


#' Plot method for power_analysis_result
#'
#' @param x A power_analysis_result object
#' @param ... Additional arguments (ignored)
#' @importFrom ggplot2 ggplot aes geom_line geom_point geom_hline geom_ribbon
#' @importFrom ggplot2 scale_y_continuous labs theme_bw
#' @noRd
#' @export
method(plot, power_analysis_result) <- function(x, ...) {
  
  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    stop("ggplot2 required for plotting")
  }
  
  # Share of samples whose bounds exclude no effect
  p1 <- ggplot2::ggplot(x@power_curve, 
                       ggplot2::aes(x = n, y = excludes_null)) +
    ggplot2::geom_line(linewidth = 1, color = "steelblue") +
    ggplot2::geom_point(size = 3, color = "steelblue") +
    ggplot2::scale_y_continuous(limits = c(0, 1), 
                               labels = function(x) paste0(100*x, "%")) +
    ggplot2::labs(
      title = "Bounds exclude no effect (not statistical power)",
      x = "Sample Size",
      y = "Samples"
    ) +
    ggplot2::theme_bw()
  
  # Width curve
  p2 <- ggplot2::ggplot(x@power_curve, 
                       ggplot2::aes(x = n, y = median_width)) +
    ggplot2::geom_line(linewidth = 1, color = "coral") +
    ggplot2::geom_point(size = 3, color = "coral") +
    ggplot2::geom_ribbon(ggplot2::aes(ymin = median_width - sd_width,
                                     ymax = median_width + sd_width),
                        alpha = 0.2, fill = "coral") +
    ggplot2::labs(
      title = paste("Width of the", x@simulation_params$effect,
                    "bounds: median +/- SD across samples"),
      x = "Sample Size",
      y = "Width"
    ) +
    ggplot2::theme_bw()
  
  if (!is.null(x@target_width)) {
    p2 <- p2 + ggplot2::geom_hline(yintercept = x@target_width,
                                   linetype = "dashed", color = "red")
  }
  
  # Coverage curve
  p3 <- ggplot2::ggplot(x@power_curve,
                       ggplot2::aes(x = n, y = coverage)) +
    ggplot2::geom_line(linewidth = 1, color = "darkgreen") +
    ggplot2::geom_point(size = 3, color = "darkgreen") +
    ggplot2::scale_y_continuous(limits = c(0, 1),
                               labels = function(x) paste0(100*x, "%")) +
    ggplot2::labs(
      title = "Bounds contain the true effect",
      x = "Sample Size",
      y = "Samples"
    ) +
    ggplot2::theme_bw()
  
  # Combine plots
  if (requireNamespace("gridExtra", quietly = TRUE)) {
    # Draws the figure, so do not print the object too
    return(invisible(gridExtra::grid.arrange(p1, p2, p3, ncol = 1)))
  } else if (requireNamespace("patchwork", quietly = TRUE)) {
    combined <- p1 / p2 / p3
  } else {
    combined <- list(power = p1, width = p2, coverage = p3)
    message("Install 'gridExtra' or 'patchwork' to display combined plot")
  }
  
  return(combined)
}

# =============================================================================
# Additional conversion methods
# =============================================================================

#' Convert medrobust_bounds to list
#' @noRd
#' @export
method(as.list, medrobust_bounds) <- function(x, ...) {
  list(
    NIE_lower = x@NIE_lower,
    NIE_upper = x@NIE_upper,
    NDE_lower = x@NDE_lower,
    NDE_upper = x@NDE_upper,
    effect_scale = x@effect_scale,
    misclassified_variable = x@misclassified_variable,
    sensitivity_region = as.list(x@sensitivity_region),
    compatible_sets = x@compatible_sets,
    n_compatible = x@n_compatible,
    n_evaluated = x@n_evaluated,
    naive_estimates = x@naive_estimates,
    extremes = .edge_property(x, "extremes"),
    data_limits = .edge_property(x, "data_limits")
  )
}

#' Convert compatibility_test to data.frame
#' @noRd
#' @export
method(as.data.frame, compatibility_test) <- function(x, ...) {
  base_df <- data.frame(
    compatible = x@compatible,
    sn0 = x@psi$sn0,
    sp0 = x@psi$sp0,
    psi_sn = x@psi$psi_sn,
    psi_sp = x@psi$psi_sp
  )
  
  if (!is.null(x@sn1) && !is.null(x@sp1)) {
    base_df$sn1 <- x@sn1
    base_df$sp1 <- x@sp1
  }
  
  base_df
}

#' Convert compatibility_test to list
#' @noRd
#' @export
method(as.list, compatibility_test) <- function(x, ...) {
  list(
    compatible = x@compatible,
    psi = x@psi,
    sn1 = x@sn1,
    sp1 = x@sp1,
    constraints = x@constraints,
    violated_constraints = x@violated_constraints,
    misclassified_variable = x@misclassified_variable
  )
}

#' Summary method for bootstrap_results
#' @noRd
#' @export
method(summary, bootstrap_results) <- function(object, ...) {
  print(object)
  
  cat("\nBootstrap Diagnostics:\n")
  cat(sprintf("  Success rate: %.1f%%\n", 
              100 * (1 - object@n_failed / object@n_reps)))
  
  # Compute widths
  nie_lower_width <- diff(object@nie_lower_ci)
  nie_upper_width <- diff(object@nie_upper_ci)
  nde_lower_width <- diff(object@nde_lower_ci)
  nde_upper_width <- diff(object@nde_upper_ci)
  
  cat("\nConfidence Interval Widths:\n")
  cat(sprintf("  NIE Lower: %.4f\n", nie_lower_width))
  cat(sprintf("  NIE Upper: %.4f\n", nie_upper_width))
  cat(sprintf("  NDE Lower: %.4f\n", nde_lower_width))
  cat(sprintf("  NDE Upper: %.4f\n", nde_upper_width))
  
  invisible(object)
}

#' Convert bootstrap_results to data.frame
#' @noRd
#' @export
method(as.data.frame, bootstrap_results) <- function(x, ...) {
  data.frame(
    parameter = c("NIE_lower", "NIE_upper", "NDE_lower", "NDE_upper"),
    lower_ci = c(x@nie_lower_ci[1], x@nie_upper_ci[1], 
                 x@nde_lower_ci[1], x@nde_upper_ci[1]),
    upper_ci = c(x@nie_lower_ci[2], x@nie_upper_ci[2], 
                 x@nde_lower_ci[2], x@nde_upper_ci[2]),
    method = x@method,
    confidence_level = x@confidence_level,
    n_reps = x@n_reps,
    n_failed = x@n_failed
  )
}

#' Convert bootstrap_results to list
#' @noRd
#' @export
method(as.list, bootstrap_results) <- function(x, ...) {
  list(
    method = x@method,
    n_reps = x@n_reps,
    n_failed = x@n_failed,
    confidence_level = x@confidence_level,
    nie_lower_ci = x@nie_lower_ci,
    nie_upper_ci = x@nie_upper_ci,
    nde_lower_ci = x@nde_lower_ci,
    nde_upper_ci = x@nde_upper_ci
  )
}

#' Convert simulated_dm_data to data.frame
#' @noRd
#' @export
method(as.data.frame, simulated_dm_data) <- function(x, ...) {
  # Return the observed data frame
  x@observed
}

#' Convert simulated_dm_data to list
#' @noRd
#' @export
method(as.list, simulated_dm_data) <- function(x, ...) {
  list(
    observed = x@observed,
    truth = x@truth,
    true_params = x@true_params,
    dm_params = x@dm_params,
    misclass_type = x@misclass_type,
    true_effects = x@true_effects,
    misclassification_applied = x@misclassification_applied
  )
}

#' Summary method for power_analysis_result
#' @noRd
#' @export
method(summary, power_analysis_result) <- function(object, ...) {
  print(object)
  
  cat("\nDetailed Statistics:\n")
  cat(strrep("-", 70), "\n\n")
  
  summary_df <- object@power_curve
  summary_df$excludes_null_pct <- paste0(round(100 * summary_df$excludes_null, 1), "%")
  summary_df$coverage_pct <- paste0(round(100 * summary_df$coverage, 1), "%")
  
  print(summary_df[, c("n", "n_usable", "excludes_null_pct", "coverage_pct", "median_width", 
                       "mean_lower", "mean_upper")])
  
  invisible(object)
}

#' Convert power_analysis_result to data.frame
#' @noRd
#' @export
method(as.data.frame, power_analysis_result) <- function(x, ...) {
  # Return the power curve data frame
  x@power_curve
}

#' Convert power_analysis_result to list
#' @noRd
#' @export
method(as.list, power_analysis_result) <- function(x, ...) {
  list(
    power_curve = x@power_curve,
    true_effect = x@true_effect,
    target_width = x@target_width,
    recommended_n_width = x@recommended_n_width,
    simulation_params = x@simulation_params
  )
}
