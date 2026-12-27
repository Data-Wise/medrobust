#' Summarize Falsification Results
#'
#' @description
#' Provides a detailed summary of which regions of the sensitivity parameter
#' space are empirically falsified by the data. Helps understand which
#' assumptions about misclassification are most constrained by the observed data.
#'
#' @param bounds_object An object of class \code{medrobust_bounds} returned by
#'   \code{\link{bound_ne}}
#' @param by_parameter Logical. If TRUE, breaks down falsification by each
#'   parameter dimension. Default is TRUE.
#' @param n_bins Integer. Number of bins for discretizing parameters when
#'   computing falsification rates. Default is 10.
#' @param plot Logical. If TRUE, generates visualization of falsification patterns.
#'   Default is TRUE.
#'
#' @return An S7 object of class \code{falsification_summary}. Read its properties with
#'   \code{@}:
#'   \item{overall}{Overall falsification rate}
#'   \item{n_evaluated, n_compatible, n_falsified}{Numbers of parameter sets}
#'   \item{by_parameter}{Parameter-specific falsification rates (if by_parameter=TRUE)}
#'   \item{joint_falsification}{2D falsification patterns}
#'   \item{most_constrained, least_constrained}{Up to two parameters each, with the highest
#'     and the lowest mean falsification rate over the bins; empty when all means are
#'     equal. They are always equal for the default search of \code{\link{bound_ne}} when
#'     \code{n_bins} divides the number of evaluated sets, because each bin then holds
#'     as many sets. Compare the rates across the bins in \code{by_parameter} instead}
#'   \item{plot}{The figure (if plot=TRUE)}
#'
#' @details
#' This function uses every parameter set \code{bound_ne()} evaluated (its
#' \code{evaluated_sets} property) to show which regions of the sensitivity
#' space are ruled out by the testable implications. The falsification rate of a
#' bin is the share of the sets evaluated in that bin that the data falsified;
#' a bin in which no set was evaluated has rate \code{NA}.
#' High falsification rates indicate that the data are informative about that
#' particular parameter.
#'
#' The falsification analysis is useful for:
#' \itemize{
#'   \item Understanding which misclassification assumptions are most constrained
#'   \item Identifying whether bounds are wide due to weak data vs. wide sensitivity region
#'   \item Guiding choice of sensitivity parameters for future studies
#'   \item Assessing whether additional data would meaningfully narrow bounds
#' }
#'
#' @examples
#' \donttest{
#' # Compute bounds first (see ?bound_ne)
#' sim <- simulate_dm_data(
#'   n = 8000,
#'   true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
#'   dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
#'   misclass_type = "mediator", confounders = 1, seed = 1
#' )
#' set.seed(1)
#' bounds <- bound_ne(
#'   data = sim@observed, exposure = "A", mediator = "M_star", outcome = "Y",
#'   confounders = "C1", misclassified_variable = "mediator",
#'   sensitivity_region = list(
#'     sn0_range = c(0.60, 0.99), sp0_range = c(0.60, 0.99),
#'     psi_sn_range = c(0.8, 1.5), psi_sp_range = c(0.8, 1.5)
#'   ),
#'   n_grid = 10, verbose = FALSE
#' )
#'
#' falsif <- falsification_summary(bounds)  # also draws the figure
#' print(falsif)
#' }
#'
#' @seealso \code{\link{bound_ne}}, \code{\link{check_compatibility}}
#'
#' @export
falsification_summary <- function(bounds_object,
                                  by_parameter = TRUE,
                                  n_bins = 10,
                                  plot = TRUE) {

  if (!is_s7_class(bounds_object, "medrobust_bounds")) {
    stop("bounds_object must be of class 'medrobust_bounds'")
  }

  stop_if_untested(bounds_object)

  # Extract compatible sets and sensitivity region (use @ for S7 objects)
  compat <- bounds_object@compatible_sets
  sens_region <- bounds_object@sensitivity_region

  if (is.null(compat) || nrow(compat) == 0) {
    if (!.no_bounds(bounds_object)) {
      stop("None of the ", bounds_object@n_evaluated, " sampled parameter sets is compatible, ",
           "although compatible ones exist. Use a larger n_grid or a narrower region.",
           call. = FALSE)
    }
    stop("No compatible parameter sets found")
  }

  evaluated <- bounds_object@evaluated_sets
  if (is.null(evaluated)) {
    stop("bounds_object has no record of the evaluated parameter sets; ",
         "refit it with the current version of bound_ne().", call. = FALSE)
  }

  # Overall falsification
  overall_falsif <- bounds_object@falsified_proportion
  n_evaluated <- bounds_object@n_evaluated
  n_compatible <- bounds_object@n_compatible
  n_falsified <- n_evaluated - n_compatible

  # Parameter-specific falsification
  param_falsif <- NULL
  most_constrained <- character(0)
  least_constrained <- character(0)

  if (by_parameter) {
    param_falsif <- compute_parameter_falsification(
      evaluated = evaluated,
      sens_region = sens_region,
      n_bins = n_bins
    )

    # Identify most/least constrained
    avg_falsif <- sapply(param_falsif, function(x) {
      mean(x$falsification_rate, na.rm = TRUE)
    })
    # Equal rates, up to rounding, are not ranked, and no parameter is in both
    avg_falsif <- round(avg_falsif, 8)
    most_constrained <- head(names(sort(avg_falsif[avg_falsif > min(avg_falsif)],
                                        decreasing = TRUE)), 2)
    least_constrained <- setdiff(
      head(names(sort(avg_falsif[avg_falsif < max(avg_falsif)])), 2), most_constrained
    )
  }

  # Joint falsification patterns (2D)
  joint_falsif <- compute_joint_falsification(
    evaluated = evaluated,
    sens_region = sens_region,
    n_bins = n_bins
  )

  # Generate plot
  plot_obj <- NULL
  if (plot) {
    # Create temporary result list for plot_falsification
    temp_result <- list(
      overall = overall_falsif,
      n_evaluated = n_evaluated,
      n_compatible = n_compatible,
      n_falsified = n_falsified,
      by_parameter = param_falsif,
      joint_falsification = joint_falsif,
      most_constrained = most_constrained,
      least_constrained = least_constrained
    )
    plot_obj <- plot_falsification(temp_result, bounds_object)
  }

  # Return S7 falsification_summary object
  return(.falsification_summary_class(
    overall = overall_falsif,
    n_evaluated = as.integer(n_evaluated),
    n_compatible = as.integer(n_compatible),
    n_falsified = as.integer(n_falsified),
    by_parameter = param_falsif,
    joint_falsification = joint_falsif,
    most_constrained = most_constrained,
    least_constrained = least_constrained,
    plot = plot_obj
  ))
}


#' Compute Parameter-Specific Falsification Rates
#'
#' The rate in a bin is the share of the parameter sets evaluated in that bin
#' that the data falsified. A bin with no evaluated sets has rate NA.
#'
#' @keywords internal
#' @noRd
compute_parameter_falsification <- function(evaluated, sens_region, n_bins) {

  params <- c("sn0", "sp0", "psi_sn", "psi_sp")
  param_falsif <- list()

  for (param in params) {
    breaks <- .param_breaks(sens_region, param, n_bins)
    bin_centers <- (breaks[-1] + breaks[-(n_bins + 1)]) / 2

    bin <- .bin_index(evaluated[[param]], breaks)
    n_eval <- tabulate(bin, nbins = n_bins)
    n_compat <- tabulate(bin[evaluated$compatible], nbins = n_bins)

    param_falsif[[param]] <- data.frame(
      parameter = param,
      value = bin_centers,
      falsification_rate = ifelse(n_eval > 0, 1 - n_compat / n_eval, NA_real_),
      n_evaluated = n_eval,
      n_compatible = n_compat
    )
  }

  return(param_falsif)
}


#' Compute Joint Falsification Patterns
#'
#' Same rate as compute_parameter_falsification(), on a 2D grid of bins.
#'
#' @keywords internal
#' @noRd
compute_joint_falsification <- function(evaluated, sens_region, n_bins) {

  # Focus on key parameter pairs
  param_pairs <- list(
    c("psi_sn", "sn0"),
    c("psi_sn", "psi_sp"),
    c("sn0", "sp0")
  )

  joint_falsif <- list()

  for (pair in param_pairs) {
    param1 <- pair[1]
    param2 <- pair[2]

    breaks1 <- .param_breaks(sens_region, param1, n_bins)
    breaks2 <- .param_breaks(sens_region, param2, n_bins)

    bin1 <- .bin_index(evaluated[[param1]], breaks1)
    bin2 <- .bin_index(evaluated[[param2]], breaks2)
    inside <- bin1 > 0 & bin1 <= n_bins & bin2 > 0 & bin2 <= n_bins
    cell <- (bin2[inside] - 1L) * n_bins + bin1[inside]
    n_eval <- matrix(tabulate(cell, nbins = n_bins^2), n_bins, n_bins)
    n_compat <- matrix(tabulate(cell[evaluated$compatible[inside]],
                                nbins = n_bins^2), n_bins, n_bins)

    falsif_rate_2d <- 1 - n_compat / n_eval
    falsif_rate_2d[n_eval == 0] <- NA_real_

    joint_falsif[[paste0(param1, "_", param2)]] <- list(
      param1 = param1,
      param2 = param2,
      bin_centers1 = (breaks1[-1] + breaks1[-(n_bins + 1)]) / 2,
      bin_centers2 = (breaks2[-1] + breaks2[-(n_bins + 1)]) / 2,
      falsification_rate = falsif_rate_2d,
      n_evaluated = n_eval
    )
  }

  return(joint_falsif)
}


# Equal-width bin edges spanning one parameter's sensitivity range.
.param_breaks <- function(sens_region, param, n_bins) {
  range <- S7::prop(sens_region, paste0(param, "_range"))
  seq(range[1], range[2], length.out = n_bins + 1)
}

# Bin index 1..n_bins; values on the upper edge go in the last bin, not
# outside it (findInterval()'s default drops them).
.bin_index <- function(x, breaks) {
  findInterval(x, breaks, rightmost.closed = TRUE)
}


#' Plot Falsification Summary
#'
#' @keywords internal
#' @noRd
plot_falsification <- function(falsif_summary, bounds_object) {

  if (!requireNamespace("ggplot2", quietly = TRUE)) {
    warning("ggplot2 not available. Skipping plot.")
    return(NULL)
  }

  # Create multi-panel plot
  plots <- list()

  # 1. Overall falsification bar
  overall_data <- data.frame(
    category = c("Compatible", "Falsified"),
    proportion = c(1 - falsif_summary$overall, falsif_summary$overall),
    count = c(falsif_summary$n_compatible, falsif_summary$n_falsified)
  )

  p_overall <- ggplot2::ggplot(overall_data,
                               ggplot2::aes(x = "", y = proportion, fill = category)) +
    ggplot2::geom_bar(stat = "identity", width = 1) +
    ggplot2::coord_flip() +
    ggplot2::scale_fill_manual(values = c("Compatible" = "steelblue",
                                          "Falsified" = "coral")) +
    ggplot2::labs(
      title = "Overall Falsification",
      subtitle = sprintf("%.1f%% of sensitivity region falsified",
                        100 * falsif_summary$overall),
      x = "",
      y = "Proportion"
    ) +
    ggplot2::theme_bw() +
    ggplot2::theme(legend.position = "right")

  plots$overall <- p_overall

  # 2. Parameter-specific falsification
  if (!is.null(falsif_summary$by_parameter)) {
    param_data_list <- lapply(names(falsif_summary$by_parameter), function(param) {
      df <- falsif_summary$by_parameter[[param]]
      df$parameter <- param
      df
    })

    param_data <- do.call(rbind, param_data_list)

    param_labels <- c(
      "sn0" = "Sn0",
      "sp0" = "Sp0",
      "psi_sn" = "psi_Sn",
      "psi_sp" = "psi_Sp"
    )

    param_data$parameter_label <- param_labels[param_data$parameter]

    p_params <- ggplot2::ggplot(param_data,
                                ggplot2::aes(x = value,
                                            y = falsification_rate,
                                            color = parameter_label)) +
      ggplot2::geom_line(linewidth = 1, na.rm = TRUE) +
      ggplot2::geom_point(size = 2, na.rm = TRUE) +
      ggplot2::facet_wrap(~ parameter_label, scales = "free_x", nrow = 1) +
      ggplot2::scale_y_continuous(labels = scales::percent_format()) +
      ggplot2::labs(
        title = "Parameter-Specific Falsification Rates",
        subtitle = "Share of evaluated parameter sets falsified in each bin",
        x = "Parameter Value",
        y = "Falsification Rate"
      ) +
      ggplot2::theme_bw() +
      ggplot2::theme(
        legend.position = "none",
        strip.text = ggplot2::element_text(size = 12, face = "bold")
      )

    plots$by_parameter <- p_params
  }

  # 3. Joint falsification heatmap (first pair)
  if (!is.null(falsif_summary$joint_falsification) &&
      length(falsif_summary$joint_falsification) > 0) {

    joint <- falsif_summary$joint_falsification[[1]]

    # Convert to long format for ggplot
    heatmap_data <- expand.grid(
      x = joint$bin_centers1,
      y = joint$bin_centers2
    )
    heatmap_data$falsification_rate <- as.vector(joint$falsification_rate)

    param_labels <- c(
      "sn0" = "Sn0", "sp0" = "Sp0",
      "psi_sn" = "psi_Sn", "psi_sp" = "psi_Sp"
    )

    p_joint <- ggplot2::ggplot(heatmap_data,
                               ggplot2::aes(x = x, y = y, fill = falsification_rate)) +
      ggplot2::geom_tile() +
      ggplot2::scale_fill_gradient2(
        low = "white", mid = "orange", high = "red",
        midpoint = 0.5,
        labels = scales::percent_format(),
        na.value = "gray80",
        name = "Falsification\nRate"
      ) +
      ggplot2::labs(
        title = "Joint Falsification Pattern",
        subtitle = "White: none falsified. Gray: no parameter set evaluated",
        x = param_labels[joint$param1],
        y = param_labels[joint$param2]
      ) +
      ggplot2::theme_bw() +
      ggplot2::theme(legend.position = "right")

    plots$joint <- p_joint
  }

  # Combine plots if gridExtra available. The titles and axes take a fixed
  # height, so the bar gets less room and the panels keep theirs.
  if (requireNamespace("gridExtra", quietly = TRUE) && length(plots) > 1) {
    combined_plot <- gridExtra::grid.arrange(
      grobs = plots,
      ncol = 1,
      heights = c(overall = 1.2, by_parameter = 1.7, joint = 1.6)[names(plots)]
    )
    return(combined_plot)
  } else {
    return(plots)
  }
}


# Note: S3 print method for falsification_summary has been removed
# The print method is now defined as an S7 method in R/s7-methods.R


#' Extract Compatible Parameter Sets
#'
#' @description
#' Extract the compatible parameter sets from a bounds analysis.
#'
#' @param bounds_object An object of class \code{medrobust_bounds}
#'
#' @return A data frame containing compatible parameter sets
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
#' head(extract_bounds(bounds))
#' }
#' @export
extract_bounds <- function(bounds_object) {

  if (!is_s7_class(bounds_object, "medrobust_bounds")) {
    stop("bounds_object must be of class 'medrobust_bounds'")
  }

  return(bounds_object@compatible_sets)
}


#' Extract Falsified Region
#'
#' @description
#' Extract the parameter sets that the grid search evaluated and the data
#' falsified. Works for every \code{grid_method}, because \code{\link{bound_ne}}
#' records each evaluated set with its verdict.
#'
#' @param bounds_object An object of class \code{medrobust_bounds}
#'
#' @return A data frame with columns \code{sn0}, \code{sp0}, \code{psi_sn} and
#'   \code{psi_sp}, one row per falsified parameter set.
#' @examples
#' \donttest{
#' bounds <- bound_ne(
#'   data = gesthtn, exposure = "A", mediator = "M_star", outcome = "Y",
#'   confounders = "C1", misclassified_variable = "mediator",
#'   sensitivity_region = sensitivity_region(
#'     sn0_range = c(0.50, 0.90), sp0_range = c(0.80, 0.99),
#'     psi_sn_range = c(1, 3), psi_sp_range = c(1, 1)
#'   ),
#'   n_grid = 10, verbose = FALSE
#' )
#' falsified <- extract_falsified_region(bounds)
#' summary(falsified)  # the falsified sets have low specificity
#' }
#' @export
extract_falsified_region <- function(bounds_object) {

  if (!is_s7_class(bounds_object, "medrobust_bounds")) {
    stop("bounds_object must be of class 'medrobust_bounds'")
  }

  sets <- bounds_object@evaluated_sets
  if (is.null(sets)) {
    stop("bounds_object has no record of the evaluated parameter sets; ",
         "refit it with bound_ne() from this version of medrobust.")
  }

  falsified <- sets[!sets$compatible, c("sn0", "sp0", "psi_sn", "psi_sp"),
                    drop = FALSE]
  rownames(falsified) <- NULL
  falsified
}


#' Check Several Parameter Sets
#'
#' @description
#' Calls \code{\link{check_compatibility}} for each of several sets of misclassification
#' parameters. Despite its name this is not a statistical test: it gives a verdict for
#' each set, with no p-value and no control of error rates. A cell needs at least 5 rows
#' to be tested; use \code{\link{check_compatibility}} to change that limit.
#'
#' @param data Data frame
#' @param exposure Character string
#' @param mediator Character string
#' @param outcome Character string
#' @param confounders Character vector
#' @param psi_list List of parameter sets to test, each a list with \code{sn0},
#'   \code{sp0}, \code{psi_sn} and \code{psi_sp}. Names label the rows of the result; unnamed
#'   entries are labeled \code{H1}, \code{H2}, ... by position.
#' @param misclassified_variable Character string
#'
#' @return Data frame with test results for each hypothesis. \code{compatible} is
#'   \code{NA} when no tested cell violates a constraint but \code{n_untested} cells have
#'   too few rows to be tested; see \code{\link{check_compatibility}}.
#' @examples
#' sim <- simulate_dm_data(
#'   n = 2000,
#'   true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
#'   dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
#'   misclass_type = "mediator", confounders = 1, seed = 1
#' )
#'
#' # The names label the rows of the result
#' test_multiple_hypotheses(
#'   data = sim@observed, exposure = "A", mediator = "M_star", outcome = "Y",
#'   confounders = "C1", misclassified_variable = "mediator",
#'   psi_list = list(
#'     accurate = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
#'     poor     = list(sn0 = 0.6, sp0 = 0.6, psi_sn = 1, psi_sp = 1)
#'   )
#' )
#' @export
test_multiple_hypotheses <- function(data,
                                     exposure,
                                     mediator,
                                     outcome,
                                     confounders,
                                     psi_list,
                                     misclassified_variable) {

  labels <- names(psi_list)
  if (is.null(labels)) labels <- rep("", length(psi_list))
  unnamed <- is.na(labels) | labels == ""
  labels[unnamed] <- paste0("H", seq_along(psi_list))[unnamed]

  results <- lapply(seq_along(psi_list), function(i) {
    psi <- psi_list[[i]]

    test_result <- check_compatibility(
      data = data,
      exposure = exposure,
      mediator = mediator,
      outcome = outcome,
      confounders = confounders,
      psi = psi,
      misclassified_variable = misclassified_variable,
      return_details = FALSE
    )

    data.frame(
      hypothesis = labels[i],
      sn0 = psi$sn0,
      sp0 = psi$sp0,
      psi_sn = psi$psi_sn,
      psi_sp = psi$psi_sp,
      compatible = test_result@compatible,
      n_violated = test_result@n_constraints_violated,
      n_untested = test_result@n_untested_cells
    )
  })

  results_df <- do.call(rbind, results)

  return(results_df)
}
