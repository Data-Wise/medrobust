#' Partial Identification Bounds for Natural Effects Under Differential Misclassification
#'
#' @description
#' Computes partial identification bounds for the Natural Direct Effect (NDE) and
#' Natural Indirect Effect (NIE) when either the exposure or mediator is subject
#' to differential misclassification. The method does not require validation data.
#'
#' @param data A data frame containing the observed variables.
#' @param exposure Character string. Name of the exposure variable (A or A*).
#' @param mediator Character string. Name of the mediator variable (M or M*).
#' @param outcome Character string. Name of the outcome variable (Y).
#' @param confounders Character vector. Names of confounding variables. They must be
#'   discrete; see the section on confounders.
#' @param misclassified_variable Character string. Either "exposure" or "mediator"
#'   to indicate which variable is subject to misclassification.
#' @param sensitivity_region A named list defining the sensitivity region Theta_Psi.
#'   Should contain: \code{sn0_range}, \code{sp0_range}, \code{psi_sn_range},
#'   \code{psi_sp_range}. Each element should be a numeric vector of length 2
#'   giving the minimum and maximum values; see \code{\link{sensitivity_region}} for the
#'   rules. If NULL, the default is 0.70 to 0.95 for \code{sn0} and \code{sp0}, 0.5 to 2
#'   for \code{psi_sn}, and exactly 1 for \code{psi_sp}: the default allows no
#'   differential specificity.
#' @param n_grid Integer from 10 to 200. With the default search, \code{"edges"}, it does not
#'   affect the bounds: it sets the size, \code{ceiling(n_grid^2)}, of the sample that shows how
#'   much of the region the data contradict. For the other searches it sets how many parameter
#'   sets are evaluated: \code{ceiling(n_grid^2)} in all for \code{"lhs"} and \code{"sobol"},
#'   and \code{n_grid} values per parameter, so \code{n_grid^4} sets, for \code{"regular"}. See
#'   \code{grid_method} for the others. Default is 50.
#' @param effect_scale Character string. Scale for reporting effects: "OR" (odds ratio),
#'   "RR" (risk ratio), or "RD" (risk difference). Default is "OR".
#' @param confidence_level Numeric. Confidence level for confidence intervals. Default is 0.95.
#' @param ci_method Character. \code{"none"} (default) or \code{"analytic"}. If \code{"analytic"},
#'   attaches Imbens-Manski confidence intervals (see \code{\link{bound_ci}()}) to the result's
#'   \code{@analytic_ci} slot, with the number of resamples used at each endpoint. A
#'   warning says when many resamples could not be used.
#' @param ci_n_boot Integer. Resamples for the analytic CI endpoint SEs. Default 200.
#' @param bootstrap Logical. Whether to compute bootstrap confidence intervals. Default is FALSE.
#' @param bootstrap_reps Integer. Number of bootstrap replicates if bootstrap=TRUE. Default is 1000.
#' @param bootstrap_method Character string. Bootstrap CI method: "percentile" (default) or "bca"
#'   (bias-corrected and accelerated). The percentile method is faster and adequate for most
#'   applications. BCa provides second-order accurate intervals but requires jackknife estimation,
#'   which is computationally intensive for large datasets.
#' @param parallel Logical. Whether to use parallel processing. It applies to
#'   \code{grid_method = "regular"} and to the bootstrap with 100 or more replicates.
#'   The default search does not need it and ignores it. Default is FALSE.
#' @param n_cores Integer. Number of cores for parallel processing. If NULL, uses
#'   detectCores() - 1. Default is NULL.
#' @param cache,cache_dir Not implemented. They have no effect; setting either gives a
#'   warning.
#' @param verbose Logical. Whether to print progress messages. Default is TRUE.
#' @param stratify_by Not implemented. It has no effect; setting it gives a warning. To
#'   stratify by a variable, add it to \code{confounders}.
#' @param use_adaptive_grid Logical. Whether \code{grid_method = "adaptive"} may run.
#'   With \code{FALSE}, \code{"adaptive"} falls back to the regular grid, and on the
#'   exposure path \code{"auto"} uses its corner probe instead of adaptive refinement.
#'   Adaptive refinement does not reduce the number of evaluations (see
#'   \code{grid_method}). Default is TRUE.
#' @param grid_method Character string specifying which points of the sensitivity
#'   region are evaluated. The lowest and highest effects usually lie on an edge of the
#'   region, or where the data begin to contradict it. Only \code{"edges"}, the default,
#'   searches there. The other methods report the minimum and maximum over the
#'   compatible points they evaluate, which can be much too narrow. Use them to reproduce
#'   an analysis made with version 0.5.0 or earlier, where \code{"lhs"} was the default.
#'   Every one of them except \code{"binary"} tends to report wider bounds as
#'   \code{n_grid} grows, but that \code{"lhs"} gives the same bounds at a larger
#'   \code{n_grid} does not show that they are wide enough.
#'   \itemize{
#'     \item \code{"edges"} (default): works out which parameter sets the data allow, evaluates 8,625
#'       fixed points of that part of the region, many of them on or near its edges, and
#'       improves the best ones with an optimizer. Deterministic. See the section on this search.
#'     \item \code{"lhs"}: Latin hypercube sample of \code{ceiling(n_grid^2)}
#'       points (McKay et al., 1979; 2,500 at the default \code{n_grid = 50}), from a
#'       fixed internal design, so the bounds are reproducible. It evaluates no corners,
#'       and with few points (small \code{n_grid}) its bounds can be much narrower than
#'       a denser search's.
#'     \item \code{"regular"}: every combination of \code{n_grid} equally spaced values
#'       per parameter (\code{n_grid^4} points, including all corners). The only method
#'       that uses \code{parallel = TRUE}.
#'     \item \code{"sobol"}: a Halton low-discrepancy sequence (van der Corput in
#'       bases 2, 3, 5 and 7) of \code{ceiling(n_grid^2)} points; despite the name, not a Sobol'
#'       sequence. Deterministic; evaluates no corners.
#'     \item \code{"adaptive"}: a coarse grid, then a full \code{n_grid^4} grid over the
#'       bounding box of the compatible coarse points. Never evaluates fewer points than
#'       \code{"regular"}; stops with an error if no coarse point is compatible. Requires
#'       \code{use_adaptive_grid = TRUE}.
#'     \item \code{"binary"}: despite the name, no binary search. Evaluates the 16 corners;
#'       if none or all are compatible, adds a 50-point Latin hypercube, otherwise 10,000
#'       random points with Beta(0.5, 0.5) coordinates (concentrated near the edges).
#'       Ignores \code{n_grid}; call \code{set.seed()} first for reproducible bounds.
#'     \item \code{"auto"}: on the exposure path with \code{use_adaptive_grid = TRUE}, runs
#'       \code{"adaptive"}. Otherwise evaluates the 16 corners and uses the regular grid
#'       (all compatible), \code{"binary"} (more than 75\%), \code{"sobol"} (fewer than
#'       25\%, but not none) or \code{"lhs"} (none, or 25\% to 75\%).
#'   }
#'   See the grid-search article at
#'   \url{https://data-wise.github.io/medrobust/articles/grid-search-algorithms.html}
#'   for a benchmark.
#' @param min_cell_size Whole number, at least 1. A cell with fewer rows is not
#'   tested; see the section on confounders. Default is 5.
#'
#' @return An S7 object of class \code{medrobust_bounds}. Read its properties with
#'   \code{@}, for example \code{bounds@NIE_lower}:
#'   \item{NIE_lower}{Lower bound for Natural Indirect Effect}
#'   \item{NIE_upper}{Upper bound for Natural Indirect Effect}
#'   \item{NDE_lower}{Lower bound for Natural Direct Effect}
#'   \item{NDE_upper}{Upper bound for Natural Direct Effect}
#'   \item{compatible_sets}{Data frame of compatible parameter sets}
#'   \item{falsified_proportion}{Proportion of sensitivity region falsified;
#'     \code{NA} when nothing was tested}
#'   \item{effect_scale}{Scale used for reporting}
#'   \item{misclassified_variable}{\code{"exposure"} or \code{"mediator"}}
#'   \item{sensitivity_region}{The sensitivity region used}
#'   \item{naive_estimates}{List with the effects \code{nie} and \code{nde} of an analysis
#'     that ignores misclassification}
#'   \item{analytic_ci}{Result of \code{\link{bound_ci}} if \code{ci_method = "analytic"};
#'     otherwise an empty list}
#'   \item{n_evaluated}{Number of parameter sets evaluated}
#'   \item{evaluated_sets}{Every evaluated parameter set with a logical
#'     \code{compatible} column; see \code{\link{extract_falsified_region}}}
#'   \item{n_compatible}{Number of compatible parameter sets}
#'   \item{reason}{\code{NULL}, or why there are no bounds:
#'     \code{"insufficient_stratum_support"} (some cells have too few rows, so nothing
#'     was tested), \code{"infeasible_no_compatible_sets"} (every parameter set
#'     evaluated was falsified; with \code{"edges"}, no set in the region fits the observed
#'     proportions) or \code{"no_defined_effect"} (only with \code{"edges"}: the effects
#'     are not defined at any set that fits)}
#'   \item{call}{Original function call}
#'   \item{data_summary}{Summary statistics of the data, and the
#'     \code{computation_time} in seconds}
#'   \item{bootstrap_results}{Bootstrap results if bootstrap=TRUE}
#'   \item{min_cell_size}{The limit used for the size of a cell}
#'   \item{extremes}{For \code{grid_method = "edges"}, a data frame with one row per bound:
#'     the parameter set that attains it, both effects there, its position between the lowest
#'     (0) and highest (1) value allowed, and whether the bound is \code{infinite}. Otherwise
#'     \code{NULL}}
#'   \item{data_limits}{For \code{grid_method = "edges"}, a data frame with the lowest
#'     sensitivity and specificity that the data allow at each outcome, and the cell that
#'     sets each limit. Otherwise \code{NULL}}
#'
#' @details
#' The method derives bounds on causal mediation effects by
#' specifying a plausible range for misclassification parameters and using
#' testable implications to rule out empirically inconsistent values. Tofighi (2026)
#' describes it for a misclassified mediator; the article at
#' \url{https://data-wise.github.io/medrobust/articles/identification-math.html}
#' also derives the case of a misclassified exposure.
#'
#' The sensitivity region Theta_Psi is defined by four parameters:
#' \itemize{
#'   \item \code{sn0}: Baseline sensitivity (probability of correct classification
#'     when Y=0)
#'   \item \code{sp0}: Baseline specificity (when Y=0)
#'   \item \code{psi_sn}: Odds of correct classification of a true 1 when Y=1, divided
#'     by the odds when Y=0
#'   \item \code{psi_sp}: The same ratio for a true 0
#' }
#' The sensitivity when Y=1 is therefore \code{plogis(qlogis(sn0) + log(psi_sn))}, and
#' the specificity \code{plogis(qlogis(sp0) + log(psi_sp))}. Values above 1 mean better
#' classification when Y=1.
#'
#' Non-differential misclassification corresponds to psi_sn = psi_sp = 1.
#'
#' @section Data requirements:
#' The exposure, mediator and outcome must be binary with the values 0 and 1, stored as
#' numbers, logical values, text or a factor with these labels. Rows with a missing
#' value in any model variable are removed. There is a warning for the exposure,
#' mediator and outcome, but none for the confounders; \code{bounds@data_summary$n} gives
#' the number of rows used. If missing values of a factor confounder are a level of their
#' own (see \code{\link{addNA}}), those rows are kept as a group.
#'
#' @section Effects and assumptions:
#' With Y(a, M(a')) the outcome under exposure a and the mediator value under exposure
#' a', the effects compare these means, averaged over the confounders:
#' \itemize{
#'   \item Natural indirect effect (NIE): E[Y(1, M(1))] with E[Y(1, M(0))]
#'   \item Natural direct effect (NDE): E[Y(1, M(0))] with E[Y(0, M(0))]
#' }
#' On the OR scale each effect is the ratio of the two odds, on the RR scale the ratio
#' and on the RD scale the difference of the two means.
#'
#' The bounds describe these effects only if, within levels of the confounders:
#' \itemize{
#'   \item no unmeasured variable confounds exposure and outcome, mediator and outcome,
#'     or exposure and mediator, and no confounder of mediator and outcome is
#'     affected by the exposure (cross-world independence);
#'   \item consistency and positivity hold;
#'   \item only one of exposure and mediator is misclassified, its error depends on its
#'     true value and the outcome alone, and its sensitivity and specificity lie in
#'     \code{sensitivity_region}.
#' }
#'
#' @section The search of the edges:
#' Among the cells with outcome \code{y}, let \code{q} be the share recorded as 1. The data
#' allow a parameter set exactly when the specificity at \code{y} is at least 1 minus the
#' smallest share, and the sensitivity at least the largest. \code{grid_method = "edges"}
#' uses these limits, which are in \code{bounds@data_limits}.
#' \itemize{
#'   \item The search is numerical. It is not a proof that no lower or higher effect exists.
#'   \item A bound of 0 or \code{Inf} on the OR or RR scale is the true limit: a mean outcome
#'     reaches 0 or 1 there. Either the region is too wide for the data to bound the effect on
#'     that side, which happens above all without confounders, or an exposure group has no
#'     events.
#'   \item The limits are the smallest and largest of several shares that vary by chance. With
#'     many groups or few rows the bounds are therefore too narrow on average, and the region
#'     can be reported as falsified although it contains the truth.
#'   \item \code{compatible_sets}, \code{evaluated_sets}, \code{n_compatible},
#'     \code{n_evaluated} and \code{falsified_proportion} describe a separate Latin hypercube
#'     sample of \code{ceiling(n_grid^2)} points of the region, not the search. There can be
#'     bounds although no point of the sample is compatible.
#'   \item Points where sensitivity and specificity add up to 1.01 or less are left out, as by
#'     the other methods, with a warning.
#' }
#'
#' @section Confounders:
#' The method is defined for discrete confounders. Rows are grouped by the exact
#' combination of confounder values, and every cell must have at least
#' \code{min_cell_size} rows. A cell is a combination of mediator, outcome and
#' confounder group when the exposure is misclassified, and of exposure and
#' confounder group when the mediator is.
#'
#' A continuous confounder puts nearly every row in its own group. Group it first,
#' for example into fifths:
#' \preformatted{data$age5 <- cut(data$age, quantile(data$age, 0:5 / 5), include.lowest = TRUE)}
#' Fewer, wider groups leave more confounding uncontrolled; more, narrower groups
#' leave fewer rows in each cell.
#'
#' If any cell is too small, \code{bound_ne()} evaluates no parameter set. It warns
#' and returns \code{NA} bounds with \code{reason = "insufficient_stratum_support"}.
#' That is not evidence against the sensitivity region.
#'
#' Passing this check does not rule out chance. The implications are compared with
#' the observed proportions without allowance for sampling error, so in small cells
#' the true parameter values can be falsified by chance.
#'
#' @examples
#' \donttest{
#' # Simulate data with a known mediator-misclassification mechanism
#' sim <- simulate_dm_data(
#'   n = 8000,
#'   true_params = list(beta_AM = log(2.5), theta_AY = log(1.5), theta_MY = log(2.5)),
#'   dm_params = list(sn0 = 0.9, sp0 = 0.9, psi_sn = 1, psi_sp = 1),
#'   misclass_type = "mediator", confounders = 1, seed = 1
#' )
#'
#' # Sensitivity region containing the (here non-differential) truth
#' sens_region <- list(
#'   sn0_range = c(0.80, 0.99),
#'   sp0_range = c(0.80, 0.99),
#'   psi_sn_range = c(0.8, 1.5),
#'   psi_sp_range = c(0.8, 1.5)
#' )
#'
#' # Compute partial-identification bounds for mediator misclassification.
#' # The raw bound [L, U] is consistent but is NOT a confidence set; at finite n
#' # it can under-cover the truth, so we add Imbens-Manski confidence intervals
#' # in the same fit via ci_method = "analytic".
#' set.seed(1)
#' bounds <- bound_ne(
#'   data = sim@observed,
#'   exposure = "A",
#'   mediator = "M_star",
#'   outcome = "Y",
#'   confounders = "C1",
#'   misclassified_variable = "mediator",
#'   sensitivity_region = sens_region,
#'   ci_method = "analytic", ci_n_boot = 50
#' )
#'
#' # View results
#' print(bounds)
#' summary(bounds)
#' bounds@analytic_ci$NDE   # raw [L, U] plus Imbens-Manski confidence interval
#'
#' # Visualize
#' sensitivity_plot(bounds, param = "psi_sn")
#' }
#'
#' @references
#' Tofighi, D. (2026). A Semiparametric Bounding Framework for Causal Mediation Effects
#' Under Differential Misclassification of the Mediator. Manuscript in preparation.
#'
#' McKay, M. D., Beckman, R. J., & Conover, W. J. (1979). A comparison of three
#' methods for selecting values of input variables in the analysis of output from
#' a computer code. \emph{Technometrics}, 21(2), 239-245.
#' \doi{10.1080/00401706.1979.10489755}
#'
#' @seealso \code{\link{bound_ci}}, \code{\link{check_compatibility}}, \code{\link{sensitivity_plot}},
#'   \code{\link{falsification_summary}}
#'
#' @export
bound_ne <- function(data,
                     exposure,
                     mediator,
                     outcome,
                     confounders = NULL,
                     misclassified_variable = c("exposure", "mediator"),
                     sensitivity_region = NULL,
                     n_grid = 50,
                     effect_scale = c("OR", "RR", "RD"),
                     confidence_level = 0.95,
                     ci_method = c("none", "analytic"),
                     ci_n_boot = 200L,
                     bootstrap = FALSE,
                     bootstrap_reps = 1000,
                     bootstrap_method = c("percentile", "bca"),
                     parallel = FALSE,
                     n_cores = NULL,
                     cache = FALSE,
                     cache_dir = NULL,
                     verbose = TRUE,
                     stratify_by = NULL,
                     use_adaptive_grid = TRUE,
                     grid_method = c("edges", "lhs", "auto", "regular", "adaptive", "sobol", "binary"),
                     min_cell_size = 5) {

  # Match arguments
  grid_method <- match.arg(grid_method)
  bootstrap_method <- match.arg(bootstrap_method)
  ci_method <- match.arg(ci_method)
  min_cell_size <- check_min_cell_size(min_cell_size)
  warn_no_effect(c("cache", "cache_dir", "stratify_by")[
    c(!isFALSE(cache), !is.null(cache_dir), !is.null(stratify_by))
  ], "bound_ne()")

  # Record start time
  start_time <- Sys.time()

  # Match other arguments
  misclassified_variable <- match.arg(misclassified_variable)
  effect_scale <- match.arg(effect_scale)

  # Validate inputs
  if (verbose) cat("Validating inputs...\n")
  validate_inputs(data, exposure, mediator, outcome, confounders,
                  misclassified_variable, sensitivity_region, n_grid)

  # Set default sensitivity region if not provided
  if (is.null(sensitivity_region)) {
    if (verbose) cat("Using default sensitivity region...\n")
    sensitivity_region <- get_default_sensitivity_region()
  }

  # Validate sensitivity region
  sensitivity_region <- validate_sensitivity_region(sensitivity_region)

  # Prepare data
  if (verbose) cat("Preparing data...\n")
  prepared_data <- prepare_data(data, exposure, mediator, outcome,
                                confounders, stratify_by = NULL)

  # Get data summary
  data_summary <- get_data_summary(prepared_data, exposure, mediator,
                                   outcome, confounders)

  # Check for common issues
  check_data_quality(prepared_data, exposure, mediator, outcome, verbose)

  # Every cell must have enough rows to be tested, whatever the parameter set
  support <- thin_cells(
    prepared_data,
    if (misclassified_variable == "exposure") c(mediator, outcome) else exposure,
    confounders, min_cell_size
  )
  tested <- nrow(support$thin) == 0
  model <- with_safe_names(prepared_data, exposure, mediator, outcome, confounders)

  # Dispatch to appropriate method
  if (verbose && tested) {
    cat("\nComputing bounds for", misclassified_variable, "misclassification...\n")
    # The other searches choose their number of sets as they go
    searched <- if (grid_method == "adaptive" && !use_adaptive_grid) "regular" else grid_method
    n_sets <- switch(searched, lhs = , sobol = , edges = ceiling(n_grid^2), regular = n_grid^4)
    label <- if (searched == "edges") "Parameter sets to sample besides the search:" else "Parameter sets to evaluate:"
    cat("Search method:", grid_method, "\n")
    if (!is.null(n_sets)) {
      cat(label, format(n_sets, scientific = FALSE), "\n")
    }
    cat("\n")
  }

  if (!tested) {
    warn_untested("bound_ne() tested no parameter set, so this is not evidence against the sensitivity region.",
                  support, confounders, min_cell_size)
    bounds_result <- list(
      NIE_lower = NA_real_,
      NIE_upper = NA_real_,
      NDE_lower = NA_real_,
      NDE_upper = NA_real_,
      compatible_sets = data.frame(),
      n_compatible = 0L,
      n_evaluated = 0L,
      falsified_proportion = NA_real_,
      naive_estimates = compute_naive_effects(model$data, model$exposure, model$mediator,
                                              model$outcome, model$confounders, effect_scale),
      evaluated_sets = .as_verdict_frame(list()),
      reason = "insufficient_stratum_support"
    )
  } else if (grid_method == "edges") {
    bounds_result <- bound_ne_edges(
      model, misclassified_variable, sensitivity_region, n_grid, effect_scale,
      labels = c(if (misclassified_variable == "mediator") exposure else mediator, confounders)
    )
  } else if (misclassified_variable == "mediator") {
    bounds_result <- bound_ne_mediator(
      data = model$data,
      exposure = model$exposure,
      mediator = model$mediator,
      outcome = model$outcome,
      confounders = model$confounders,
      sensitivity_region = sensitivity_region,
      n_grid = n_grid,
      effect_scale = effect_scale,
      parallel = parallel,
      n_cores = n_cores,
      cache = cache,
      cache_dir = cache_dir,
      verbose = verbose,
      use_adaptive_grid = use_adaptive_grid,
      grid_method = grid_method
    )
  } else {
    bounds_result <- bound_ne_exposure(
      data = model$data,
      exposure = model$exposure,
      mediator = model$mediator,
      outcome = model$outcome,
      confounders = model$confounders,
      sensitivity_region = sensitivity_region,
      n_grid = n_grid,
      effect_scale = effect_scale,
      parallel = parallel,
      n_cores = n_cores,
      cache = cache,
      cache_dir = cache_dir,
      verbose = verbose,
      use_adaptive_grid = use_adaptive_grid,
      grid_method = grid_method
    )
  }

  # Add bootstrap CIs if requested
  if (bootstrap && tested) {
    if (verbose) cat("\nComputing bootstrap confidence intervals...\n")
    bootstrap_results <- compute_bootstrap_ci(
      data = data,
      exposure = exposure,
      mediator = mediator,
      outcome = outcome,
      confounders = confounders,
      misclassified_variable = misclassified_variable,
      sensitivity_region = sensitivity_region,
      n_grid = n_grid,
      effect_scale = effect_scale,
      bootstrap_reps = bootstrap_reps,
      confidence_level = confidence_level,
      parallel = parallel,
      n_cores = n_cores,
      verbose = verbose,
      grid_method = grid_method,
      bootstrap_method = bootstrap_method,
      min_cell_size = min_cell_size
    )
    bounds_result$bootstrap_results <- bootstrap_results
  }

  # Compute elapsed time
  end_time <- Sys.time()
  computation_time <- difftime(end_time, start_time, units = "secs")

  # Convert sensitivity_region to S7 class if needed
  if (!inherits(sensitivity_region, "S7_object") ||
      !any(grepl("sensitivity_region", class(sensitivity_region)))) {
    sens_region_s7 <- as_sensitivity_region(sensitivity_region)
  } else {
    sens_region_s7 <- sensitivity_region
  }

  # Convert bootstrap results to S7 class if available
  bootstrap_s7 <- NULL
  if (bootstrap && tested && !is.null(bootstrap_results)) {
    bootstrap_s7 <- bootstrap_results(
      method = bootstrap_results$method,
      n_reps = as.integer(bootstrap_results$n_reps),
      n_failed = as.integer(bootstrap_results$n_failed),
      confidence_level = bootstrap_results$confidence_level,
      nie_lower_ci = bootstrap_results$nie_lower_ci,
      nie_upper_ci = bootstrap_results$nie_upper_ci,
      nde_lower_ci = bootstrap_results$nde_lower_ci,
      nde_upper_ci = bootstrap_results$nde_upper_ci,
      boot_nie_lower = bootstrap_results$boot_nie_lower,
      boot_nie_upper = bootstrap_results$boot_nie_upper,
      boot_nde_lower = bootstrap_results$boot_nde_lower,
      boot_nde_upper = bootstrap_results$boot_nde_upper,
      z0 = bootstrap_results$z0,
      acceleration = bootstrap_results$acceleration
    )
  }

  # Signal an infeasible condition when no compatible parameter sets were
  # found. This degrades gracefully (NA bounds + machine-readable reason)
  # instead of aborting, so simulations can record the rep rather than lose it.
  no_bounds <- is.na(bounds_result$NIE_lower) && is.na(bounds_result$NDE_lower)
  if (no_bounds) {
    signalCondition(
      structure(
        list(
          message = if (identical(bounds_result$reason, "no_defined_effect")) {
            "The effects are not defined at any compatible parameter set."
          } else if (tested) {
            "No compatible parameter sets found. Consider widening sensitivity_region."
          } else {
            "No parameter set was tested: some cells have too few rows."
          },
          call = match.call(),
          reason = bounds_result$reason
        ),
        class = c("medrobust_infeasible", "condition")
      )
    )
  }

  # Reason is only set by dispatchers on the infeasible path; default to NULL
  # safely so feasible runs (which never set `reason`) are unaffected.
  bounds_reason <- if (is.null(bounds_result$reason)) NULL else bounds_result$reason

  # Construct S7 output object
  output <- medrobust_bounds(
    NIE_lower = bounds_result$NIE_lower,
    NIE_upper = bounds_result$NIE_upper,
    NDE_lower = bounds_result$NDE_lower,
    NDE_upper = bounds_result$NDE_upper,
    compatible_sets = bounds_result$compatible_sets,
    n_compatible = as.integer(bounds_result$n_compatible),
    n_evaluated = as.integer(bounds_result$n_evaluated),
    falsified_proportion = bounds_result$falsified_proportion,
    effect_scale = effect_scale,
    misclassified_variable = misclassified_variable,
    sensitivity_region = sens_region_s7,
    naive_estimates = bounds_result$naive_estimates,
    reason = bounds_reason,
    bootstrap_results = bootstrap_s7,
    data_summary = c(data_summary, list(computation_time = as.numeric(computation_time))),
    evaluated_sets = bounds_result$evaluated_sets,
    min_cell_size = min_cell_size,
    extremes = bounds_result$extremes,
    data_limits = bounds_result$data_limits,
    call = match.call()
  )

  # Analytic (Imbens-Manski) confidence intervals, if requested
  if (ci_method == "analytic" && !no_bounds) {
    if (verbose) cat("\nComputing analytic (Imbens-Manski) confidence intervals...\n")
    output@analytic_ci <- tryCatch(
      bound_ci(output, data, exposure, mediator, outcome, confounders,
               misclassified_variable = misclassified_variable,
               n_boot = ci_n_boot, level = confidence_level),
      error = function(e) {
        warning("The analytic confidence intervals could not be computed: ",
                conditionMessage(e), call. = FALSE)
        list()
      })
  }

  if (verbose) {
    cat("\n" , strrep("=", 60), "\n")
    cat("COMPUTATION COMPLETE\n")
    cat(strrep("=", 60), "\n")
    cat("Time elapsed:", round(computation_time, 2), "seconds\n")
    if (!tested) {
      cat("Not tested: some cells have fewer than ", min_cell_size, " rows (reason: ",
          bounds_result$reason, ")\n", sep = "")
    } else if (no_bounds) {
      # Infeasible path: avoid a NaN% (0/0) and "NA" bound lines.
      cat("Compatible parameter sets:", bounds_result$n_compatible, "/",
          bounds_result$n_evaluated, "\n")
      cat("No bounds (reason: ",
          if (is.null(bounds_result$reason)) "unknown" else bounds_result$reason,
          ")\n", sep = "")
    } else {
      cat("Compatible parameter sets:", bounds_result$n_compatible, "/",
          bounds_result$n_evaluated,
          sprintf("(%.1f%%)\n", 100 * bounds_result$n_compatible / bounds_result$n_evaluated))
      cat("\nNIE Bounds (", effect_scale, " scale): [",
          sprintf("%.3f", bounds_result$NIE_lower), ", ",
          sprintf("%.3f", bounds_result$NIE_upper), "]\n", sep = "")
      cat("NDE Bounds (", effect_scale, " scale): [",
          sprintf("%.3f", bounds_result$NDE_lower), ", ",
          sprintf("%.3f", bounds_result$NDE_upper), "]\n", sep = "")
    }
    cat(strrep("=", 60), "\n\n")
  }

  return(output)
}


#' Validate inputs for bound_ne function
#'
#' @keywords internal
#' @noRd
validate_inputs <- function(data, exposure, mediator, outcome, confounders,
                           sensitivity_region, n_grid, confidence_level) {

  # Check data is a data frame
  if (!is.data.frame(data)) {
    stop("'data' must be a data frame")
  }

  # Check all variables exist in data
  all_vars <- c(exposure, mediator, outcome, confounders)
  missing_vars <- setdiff(all_vars, names(data))
  if (length(missing_vars) > 0) {
    stop("Variables not found in data: ", paste(missing_vars, collapse = ", "))
  }

  # Check variables are binary (0/1)
  check_binary <- function(var_name) {
    vals <- unique(data[[var_name]])
    vals <- vals[!is.na(vals)]
    if (!all(vals %in% c(0, 1))) {
      stop(var_name, " must be binary (0/1), found values: ",
           paste(vals, collapse = ", "))
    }
  }

  check_binary(exposure)
  check_binary(mediator)
  check_binary(outcome)

  # Check sensitivity_region structure
  required_params <- c("sn0_range", "sp0_range", "psi_sn_range", "psi_sp_range")
  missing_params <- setdiff(required_params, names(sensitivity_region))
  if (length(missing_params) > 0) {
    stop("sensitivity_region must contain: ", paste(required_params, collapse = ", "))
  }

  # Check range validity
  for (param in required_params) {
    range_vals <- sensitivity_region[[param]]
    if (length(range_vals) != 2) {
      stop(param, " must be a numeric vector of length 2")
    }
    if (range_vals[1] > range_vals[2]) {
      stop(param, " must have lower bound <= upper bound")
    }
  }

  # Check n_grid
  if (!is.numeric(n_grid) || n_grid < 1) {
    stop("'n_grid' must be a positive integer")
  }

  # Check confidence_level
  if (!is.numeric(confidence_level) || confidence_level <= 0 || confidence_level >= 1) {
    stop("'confidence_level' must be between 0 and 1")
  }

  invisible(TRUE)
}
