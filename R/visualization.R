#' Create Sensitivity Analysis Plots
#'
#' @description
#' Generate publication-quality visualizations of partial identification bounds
#' as a function of sensitivity parameters.
#'
#' @param bounds_object An object of class \code{medrobust_bounds} returned
#'   by \code{\link{bound_ne}}.
#' @param param Character string: the parameter on the x-axis, one of "psi_sn"
#'   (default), "psi_sp", "sn0" or "sp0".
#' @param effect Character string: "NIE", "NDE", or "both" (default).
#' @param plot_type Character string. Only "bounds" (default), a plot of the lower and
#'   upper bounds, is available. "heatmap" and "contour" are not implemented and
#'   give an error.
#' @param show_naive Logical indicating whether to overlay the naive estimate
#'   (assuming no misclassification). Default is TRUE.
#' @param show_null Logical indicating whether to show horizontal line at null
#'   value (effect = 1 for OR/RR, effect = 0 for RD). Default is TRUE.
#' @param color_scheme Not implemented. It has no effect; a value other than
#'   "default" gives a warning.
#' @param theme Character string for ggplot2 theme: "bw" (default), "minimal",
#'   "classic", "void".
#' @param ... Not used. Anything here gives a warning. To change the plot, add
#'   ggplot2 layers to the result.
#'
#' @return A ggplot2 object that can be further customized or saved.
#'
#' @details
#' The plot shows how the lower and upper bounds vary as a function
#' of one sensitivity parameter. At each value, the band runs from the lowest to
#' the highest effect among the compatible sets, over all values of the other
#' parameters. The sample of the default search and the searches
#' \code{"lhs"} and \code{"sobol"} of \code{\link{bound_ne}} use each value only once, so neighboring values are
#' grouped (at most 20 groups) and the band is drawn in steps; the caption says so.
#' The band covers only the points evaluated, so the full bounds at a value can be
#' wider. Use \code{grid_method = "regular"} for a band at exact values.
#'
#' With the default search, \code{grid_method = "edges"}, the band shows the sample of the region, and
#' long-dashed lines show the bounds, which are wider.
#'
#' @examples
#' \donttest{
#' # Compute bounds to plot (see ?bound_ne)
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
#'     sn0_range = c(0.80, 0.99), sp0_range = c(0.80, 0.99),
#'     psi_sn_range = c(0.8, 1.5), psi_sp_range = c(0.8, 1.5)
#'   ),
#'   n_grid = 10
#' )
#'
#' # Basic bounds plot
#' sensitivity_plot(bounds, param = "psi_sn", effect = "NIE")
#'
#' # Show both effects
#' sensitivity_plot(bounds, param = "psi_sn", effect = "both")
#'
#' # Customize the returned ggplot object
#' p <- sensitivity_plot(bounds, param = "psi_sn") +
#'   ggplot2::labs(title = "My Custom Title") +
#'   ggplot2::theme(legend.position = "bottom")
#' p
#' }
#'
#' @export
#' @importFrom ggplot2 ggplot aes geom_line geom_ribbon labs theme_bw
sensitivity_plot <- function(bounds_object,
                            param = "psi_sn",
                            effect = c("both", "NIE", "NDE"),
                            plot_type = c("bounds", "heatmap", "contour"),
                            show_naive = TRUE,
                            show_null = TRUE,
                            color_scheme = "default",
                            theme = "bw",
                            ...) {

  # Match arguments
  effect <- match.arg(effect)
  plot_type <- match.arg(plot_type)

  # Validate input
  if (!is_s7_class(bounds_object, "medrobust_bounds")) {
    stop("bounds_object must be of class 'medrobust_bounds'")
  }
  stop_if_untested(bounds_object)

  # Placeholders until they are implemented
  if (plot_type != "bounds") {
    stop("plot_type = \"", plot_type, "\" is not available yet; use \"bounds\".",
         call. = FALSE)
  }
  if (length(param) != 1) {
    stop("'param' must be one parameter; make one plot for each.", call. = FALSE)
  }
  dots <- names(list(...))
  if (is.null(dots)) dots <- rep("", ...length())
  warn_no_effect(c(
    if (!identical(color_scheme, "default")) "color_scheme",
    ifelse(dots == "", "...", dots)
  ), "sensitivity_plot()")

  p <- plot_bounds_line(bounds_object, param, effect, show_naive, show_null)
  p <- apply_plot_theme(p, theme)

  return(p)
}


#' Line plot of bounds vs single parameter
#'
#' @keywords internal
#' @noRd
plot_bounds_line <- function(bounds_object, param, effect, show_naive, show_null) {

  # Extract compatible sets data
  if (is.null(bounds_object@compatible_sets) || nrow(bounds_object@compatible_sets) == 0) {
    if (!.no_bounds(bounds_object)) {
      stop("None of the ", bounds_object@n_evaluated, " sampled parameter sets is compatible, ",
           "although compatible ones exist. Use a larger n_grid or a narrower region.",
           call. = FALSE)
    }
    stop("No compatible parameter sets found in bounds_object. Cannot create sensitivity plot.")
  }

  compat_data <- bounds_object@compatible_sets

  # Check if the requested parameter exists in compatible_sets
  if (!param %in% names(compat_data)) {
    stop("Parameter '", param, "' not found in compatible_sets. ",
         "Available parameters: ", paste(names(compat_data), collapse = ", "))
  }

  # The band: the lowest and highest effect in each group of compatible sets
  wanted <- if (effect == "both") c("NIE", "NDE") else effect
  defined <- vapply(wanted, function(e) any(!is.na(compat_data[[e]])), logical(1))
  if (!any(defined)) {
    stop("The effect is not defined for any compatible parameter set. Cannot create sensitivity plot.")
  }
  compat_data <- compat_data[rowSums(!is.na(compat_data[wanted])) > 0, ]
  x <- compat_data[[param]]
  group <- .band_groups(x)
  by_group <- function(v, f) {
    as.numeric(tapply(v, group, function(u) if (all(is.na(u))) NA else f(u, na.rm = TRUE)))
  }
  plot_data <- data.frame(
    param_value = by_group(x, min),
    nie_lower = by_group(compat_data$NIE, min),
    nie_upper = by_group(compat_data$NIE, max),
    nde_lower = by_group(compat_data$NDE, min),
    nde_upper = by_group(compat_data$NDE, max)
  )

  # A group of several values is drawn as a step, from edge to edge
  caption <- NULL
  if (nrow(plot_data) < length(unique(x))) {
    n_steps <- nrow(plot_data)
    last <- by_group(x, max)
    edges <- c(min(x), (last[-n_steps] + plot_data$param_value[-1]) / 2, max(x))
    plot_data <- plot_data[rep(seq_len(n_steps), each = 2), ]
    plot_data$param_value <- c(rbind(edges[-(n_steps + 1)], edges[-1]))
    rownames(plot_data) <- NULL
    caption <- paste0(
      "Each step: lowest and highest effect among at least ", min(table(group)),
      " compatible\nsets with nearby values. The full bounds can be wider."
    )
  }

  # The band comes from the sample of the region, the bounds from the edges (#67)
  extremes <- .edge_property(bounds_object, "extremes")
  if (!is.null(extremes)) {
    caption <- paste(c(
      caption, "Long-dashed lines: the bounds over the whole region, from the search of its edges."
    ), collapse = "\n")
    limits <- .edge_values(extremes)
    limits <- limits[sub("_.*", "", names(limits)) %in% wanted[defined]]
    limits <- limits[is.infinite(limits)]
    if (length(limits) > 0) {
      caption <- paste0(caption, "\nNot drawn, because infinite: ",
                        paste(sub("_", " ", names(limits)), collapse = ", "), " bound.")
    }
  }
  if (!all(defined)) {
    caption <- paste(c(caption, paste0("The ", wanted[!defined], " is not defined.")), collapse = "\n")
  }
  if (effect == "both" && !all(defined)) effect <- wanted[defined]

  # Create parameter label
  param_label <- switch(param,
    "sn0" = "Sensitivity (Y=0)",
    "sp0" = "Specificity (Y=0)",
    "psi_sn" = "Sensitivity Odds Ratio",
    "psi_sp" = "Specificity Odds Ratio",
    param
  )

  # Create base plot
  p <- ggplot2::ggplot(plot_data, ggplot2::aes(x = param_value)) +
    ggplot2::labs(
      x = param_label,
      y = paste("Effect (", bounds_object@effect_scale, ")", sep = ""),
      title = "Sensitivity Analysis: Bounds vs. Misclassification Parameter",
      caption = caption
    )

  # Add NIE bounds if requested
  if (effect %in% c("NIE", "both")) {
    p <- p +
      ggplot2::geom_ribbon(ggplot2::aes(ymin = nie_lower, ymax = nie_upper),
                          alpha = 0.3, fill = "steelblue") +
      ggplot2::geom_line(ggplot2::aes(y = nie_lower), color = "steelblue",
                        linewidth = 1, linetype = "dashed") +
      ggplot2::geom_line(ggplot2::aes(y = nie_upper), color = "steelblue",
                        linewidth = 1, linetype = "dashed")
  }

  # Add NDE bounds if requested
  if (effect %in% c("NDE", "both")) {
    p <- p +
      ggplot2::geom_ribbon(ggplot2::aes(ymin = nde_lower, ymax = nde_upper),
                          alpha = 0.3, fill = "coral") +
      ggplot2::geom_line(ggplot2::aes(y = nde_lower), color = "coral",
                        linewidth = 1, linetype = "dashed") +
      ggplot2::geom_line(ggplot2::aes(y = nde_upper), color = "coral",
                        linewidth = 1, linetype = "dashed")
  }

  if (!is.null(extremes)) {
    values <- .edge_values(extremes)
    values <- values[is.finite(values)]
    shown <- effect == "both" | startsWith(names(values), effect)
    p <- p + ggplot2::geom_hline(
      yintercept = values[shown], linetype = "longdash", linewidth = 0.4,
      color = ifelse(startsWith(names(values)[shown], "NIE"), "steelblue", "coral")
    )
  }

  # Add null hypothesis line if requested
  if (show_null) {
    null_value <- ifelse(bounds_object@effect_scale == "RD", 0, 1)
    p <- p + ggplot2::geom_hline(yintercept = null_value,
                                 linetype = "dotted", color = "red", alpha = 0.7)
  }

  # Add naive estimates if available and requested
  naive <- bounds_object@naive_estimates
  if (show_naive && length(naive) > 0) {
    if (effect %in% c("NIE", "both")) {
      p <- p + ggplot2::geom_hline(yintercept = naive$nie,
                                   linetype = "solid", color = "steelblue",
                                   alpha = 0.5, linewidth = 0.5)
    }
    if (effect %in% c("NDE", "both")) {
      p <- p + ggplot2::geom_hline(yintercept = naive$nde,
                                   linetype = "solid", color = "coral",
                                   alpha = 0.5, linewidth = 0.5)
    }
  }

  return(p)
}


#' Group the compatible sets along one parameter
#'
#' A search that repeats the parameter values ("regular", "adaptive") gives one
#' group per value. A search that uses each value once ("lhs", "sobol") gives
#' groups of neighboring values, with about as many sets in each: a group of one
#' set has equal bounds, so the band would have no width (#67).
#'
#' @param x Numeric vector: the parameter value of each compatible set.
#' @return Integer vector: the group of each set, numbered in the order of x.
#' @keywords internal
#' @noRd
.band_groups <- function(x, min_sets = 20L, max_groups = 20L) {
  values <- sort(unique(x))
  value <- match(x, values)
  counts <- tabulate(value, length(values))
  if (stats::median(counts) >= 2) return(value)

  n_groups <- max(1L, min(max_groups, length(x) %/% min_sets))
  # Place each value by the sets below it, so equal values stay together
  below <- cumsum(counts) - counts
  group <- floor(below * n_groups / length(x))
  match(group, unique(group))[value]
}


#' Apply ggplot2 theme
#'
#' @keywords internal
#' @noRd
apply_plot_theme <- function(p, theme) {

  theme_func <- switch(theme,
    "bw" = ggplot2::theme_bw,
    "minimal" = ggplot2::theme_minimal,
    "classic" = ggplot2::theme_classic,
    "void" = ggplot2::theme_void,
    ggplot2::theme_bw  # default
  )

  p <- p + theme_func()
  return(p)
}


# Note: falsification_summary() function has been moved to R/falsification_summary.R
# The full implementation is now in that file.
