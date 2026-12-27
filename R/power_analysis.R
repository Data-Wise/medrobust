#' Simulate the Bounds for Different Sample Sizes
#'
#' @description
#' Simulates data sets of several sizes, computes the bounds in each, and reports how
#' wide they are and how often they exclude no effect. Use it to see what bound
#' width to expect when planning a study.
#'
#' \strong{This is not a power calculation.} The share \code{excludes_null} counts
#' samples whose estimated bounds do not contain 1. The bounds make no allowance for
#' sampling error, so there is no significance level: the share can be high even
#' when the true effect is 1. Do not choose a sample size from it.
#'
#' @param true_params Named list of true causal parameters (see \code{\link{simulate_dm_data}})
#' @param dm_params Named list of misclassification parameters
#' @param sensitivity_region Named list defining Theta_Psi for bound_ne
#' @param misclass_type Character string. "exposure" or "mediator"
#' @param sample_sizes Integer vector. Sample sizes to evaluate. Default is
#'   \code{seq(500, 2500, by = 500)}. In small samples many simulated data sets have a
#'   cell with fewer than 5 rows and give no bounds; see the section on confounders in
#'   \code{\link{bound_ne}}.
#' @param target_width Numeric. Target bound width. If specified, finds the smallest
#'   of \code{sample_sizes} at which the median width is at most this. Default is NULL.
#' @param target_power,alpha Deprecated. They have no effect; setting either gives a
#'   warning.
#' @param effect Character string. Which effect to report: "NIE" or "NDE", on the
#'   odds ratio scale. Default is "NIE".
#' @param n_sim Integer. Number of simulation replicates per sample size.
#'   Default is 100.
#' @param n_grid Integer. Passed to \code{\link{bound_ne}}, which uses its default search,
#'   so it does not affect the bounds. Default is 30.
#' @param confounders Integer. Number of confounders. Default is 1.
#' @param parallel Logical. Use parallel processing? Default is TRUE.
#' @param n_cores Integer. Number of cores. Default is NULL (auto-detect).
#' @param verbose Logical. Print progress? Default is TRUE.
#' @param seed Integer. Random seed. Default is 12345.
#'
#' @return An S7 object of class \code{power_analysis_result} containing:
#'   \item{power_curve}{Data frame with one row per sample size: \code{n};
#'     \code{n_usable}, the number of the \code{n_sim} samples that gave bounds (the
#'     others had a cell with too few rows, or falsified every parameter set);
#'     and, over the usable samples, \code{excludes_null}, the share whose bounds do not
#'     contain 1; \code{coverage}, the share whose bounds contain the true effect;
#'     \code{mean_width}, \code{median_width} and \code{sd_width}; and
#'     \code{mean_lower} and \code{mean_upper}. If a sample has an infinite bound, the means
#'     that use it are infinite and \code{sd_width} is \code{NA}; use the median width}
#'   \item{true_effect}{True effect value}
#'   \item{target_width}{Target bound width (if specified)}
#'   \item{recommended_n_width}{Smallest sample size whose median width meets the target}
#'   \item{simulation_params}{Parameters used for simulation}
#'
#' @examples
#' \donttest{
#' # Exposure misclassification with moderate effects. Very few samples,
#' # to run quickly; use n_sim = 100 or more.
#' result <- power_analysis(
#'   true_params = list(beta_AM = 0.405, theta_AY = 0.405, theta_MY = 0.405),
#'   dm_params = list(sn0 = 0.85, sp0 = 0.85, psi_sn = 1.5, psi_sp = 1.0),
#'   sensitivity_region = list(
#'     sn0_range = c(0.80, 0.90),
#'     sp0_range = c(0.80, 0.90),
#'     psi_sn_range = c(1.0, 2.0),
#'     psi_sp_range = c(1.0, 1.0)
#'   ),
#'   misclass_type = "exposure",
#'   sample_sizes = c(500, 1000),
#'   target_width = 0.3,
#'   n_sim = 5, n_grid = 10, parallel = FALSE, verbose = FALSE
#' )
#'
#' print(result)
#' plot(result)
#' }
#'
#' @seealso \code{\link{simulate_dm_data}}, \code{\link{bound_ne}}
#'
#' @importFrom parallel detectCores makeCluster stopCluster clusterExport clusterEvalQ parLapply
#' @export
power_analysis <- function(true_params,
                          dm_params,
                          sensitivity_region,
                          misclass_type = c("exposure", "mediator"),
                          sample_sizes = seq(500, 2500, by = 500),
                          target_width = NULL,
                          target_power = NULL,
                          alpha = NULL,
                          effect = c("NIE", "NDE"),
                          n_sim = 100,
                          n_grid = 30,
                          confounders = 1,
                          parallel = TRUE,
                          n_cores = NULL,
                          verbose = TRUE,
                          seed = 12345) {

  # Match arguments
  misclass_type <- match.arg(misclass_type)
  effect <- match.arg(effect)
  warn_no_effect(c(if (!is.null(target_power)) "target_power", if (!is.null(alpha)) "alpha"),
                 "power_analysis()")

  # Set master seed
  set.seed(seed)

  if (verbose) {
    cat("\n")
    cat(strrep("=", 70), "\n")
    cat("SIMULATED BOUNDS BY SAMPLE SIZE\n")
    cat(strrep("=", 70), "\n\n")
    cat("Sample sizes:", paste(sample_sizes, collapse = ", "), "\n")
    cat("Simulations per sample size:", n_sim, "\n")
    if (!is.null(target_width)) {
      cat("Target bound width:", target_width, "\n")
    }
    cat("\n")
  }

  # Compute true effect for reference
  sim_large <- simulate_dm_data(
    n = 10000,
    true_params = true_params,
    dm_params = dm_params,
    misclass_type = misclass_type,
    confounders = confounders,
    seed = seed
  )

  true_effect_value <- sim_large@true_effects[[effect]]
  null_value <- 1

  if (verbose) {
    cat("True", effect, "=", sprintf("%.3f", true_effect_value), "\n\n")
  }

  # Create function to run simulations for one sample size
  run_one_n <- function(n_idx) {
    n <- sample_sizes[n_idx]

    if (verbose) {
      cat("Sample size n =", n, "...\n")
    }

    sim_results <- run_power_simulations(
      n = n,
      n_sim = n_sim,
      true_params = true_params,
      dm_params = dm_params,
      sensitivity_region = sensitivity_region,
      misclass_type = misclass_type,
      confounders = confounders,
      effect = effect,
      true_effect_value = true_effect_value,
      null_value = null_value,
      n_grid = n_grid,
      parallel = parallel,
      n_cores = n_cores,
      verbose = verbose,
      seed = seed + n_idx
    )

    if (verbose) {
      cat("  Usable samples:", sim_results$n_usable, "of", n_sim, "\n")
      cat("  Bounds exclude no effect:", sprintf("%.3f", sim_results$excludes_null), "\n")
      cat("  Bounds contain the true effect:", sprintf("%.3f", sim_results$coverage), "\n")
      cat("  Median width:", sprintf("%.3f", sim_results$median_width), "\n\n")
    }

    data.frame(
      n = n,
      n_usable = sim_results$n_usable,
      excludes_null = sim_results$excludes_null,
      coverage = sim_results$coverage,
      mean_width = sim_results$mean_width,
      median_width = sim_results$median_width,
      sd_width = sim_results$sd_width,
      mean_lower = sim_results$mean_lower,
      mean_upper = sim_results$mean_upper
    )
  }

  # Run all sample sizes (use lapply instead of for loop)
  results_list <- lapply(seq_along(sample_sizes), run_one_n)

  # Combine results (more efficient than rbind in loop)
  power_curve <- do.call(rbind, results_list)

  # Smallest sample size that meets the target width
  if (!is.null(target_width)) {
    # which(): the width is NA when no sample was usable
    adequate_n <- power_curve$n[which(power_curve$median_width <= target_width)]
    if (length(adequate_n) > 0) {
      recommended_n_width <- as.integer(min(adequate_n))
    } else {
      recommended_n_width <- NA_integer_
    }
  } else {
    recommended_n_width <- NA_integer_
  }

  # Return S7 object
  result <- power_analysis_result(
    power_curve = power_curve,
    true_effect = true_effect_value,
    target_width = target_width,
    recommended_n_width = recommended_n_width,
    simulation_params = list(
      true_params = true_params,
      dm_params = dm_params,
      sensitivity_region = sensitivity_region,
      misclass_type = misclass_type,
      effect = effect,
      n_sim = n_sim,
      seed = seed
    )
  )

  return(result)
}


#' Run Power Simulations for One Sample Size
#'
#' @keywords internal
#' @noRd
run_power_simulations <- function(n, n_sim, true_params, dm_params,
                                  sensitivity_region, misclass_type,
                                  confounders, effect, true_effect_value,
                                  null_value, n_grid, parallel, n_cores,
                                  verbose, seed) {

  # Simulation function
  run_one_sim <- function(sim_idx) {
    # Generate data
    sim_data <- suppressWarnings(simulate_dm_data(
      n = n,
      true_params = true_params,
      dm_params = dm_params,
      misclass_type = misclass_type,
      confounders = confounders,
      seed = seed + sim_idx * 1000,
      return_truth = FALSE,
      return_params = FALSE
    ), classes = "medrobust_unknown_params")  # power_analysis() has warned already

    # Get variable names
    if (misclass_type == "exposure") {
      exposure_var <- "A_star"
      mediator_var <- "M"
    } else {
      exposure_var <- "A"
      mediator_var <- "M_star"
    }

    confounder_vars <- if (confounders > 0) {
      paste0("C", 1:confounders)
    } else {
      NULL
    }

    # Compute bounds
    # Note: Disable parallel in bound_ne to avoid nested parallelism issues
    tryCatch({
      bounds <- suppressWarnings(bound_ne(
        data = sim_data@observed,
        exposure = exposure_var,
        mediator = mediator_var,
        outcome = "Y",
        confounders = confounder_vars,
        misclassified_variable = misclass_type,
        sensitivity_region = sensitivity_region,
        n_grid = n_grid,
        effect_scale = "OR",
        bootstrap = FALSE,
        verbose = FALSE
      ), classes = "medrobust_untested")  # left out of n_usable

      # Extract bounds for specified effect
      if (effect == "NIE") {
        lower <- bounds@NIE_lower
        upper <- bounds@NIE_upper
      } else {
        lower <- bounds@NDE_lower
        upper <- bounds@NDE_upper
      }

      covers <- (true_effect_value >= lower) && (true_effect_value <= upper)
      excludes <- (lower > null_value) || (upper < null_value)
      width <- upper - lower

      c(covers = as.numeric(covers),
        excludes = as.numeric(excludes),
        width = width,
        lower = lower,
        upper = upper,
        success = 1)

    }, error = function(e) {
      c(covers = NA_real_,
        excludes = NA_real_,
        width = NA_real_,
        lower = NA_real_,
        upper = NA_real_,
        success = 0)
    })
  }

  # Run simulations (parallel or sequential)
  if (parallel && n_sim >= 10) {
    if (is.null(n_cores)) {
      n_cores <- max(1, parallel::detectCores() - 1)
    }

    cl <- parallel::makeCluster(n_cores)
    on.exit(parallel::stopCluster(cl), add = TRUE)

    # Export objects
    parallel::clusterExport(cl,
                           c("n", "true_params", "dm_params", "sensitivity_region",
                             "misclass_type", "confounders", "effect",
                             "true_effect_value", "null_value", "n_grid", "seed"),
                           envir = environment())

    # Load package
    parallel::clusterEvalQ(cl, {
      library(medrobust)
    })

    sim_results <- parallel::parLapply(cl, 1:n_sim, run_one_sim)

  } else {
    sim_results <- lapply(1:n_sim, run_one_sim)
  }

  # Vectorized extraction - convert list to matrix
  results_matrix <- do.call(rbind, sim_results)

  # Extract columns
  covers_truth <- results_matrix[, "covers"]
  excludes_null <- results_matrix[, "excludes"]
  widths <- results_matrix[, "width"]
  lower_bounds <- results_matrix[, "lower"]
  upper_bounds <- results_matrix[, "upper"]
  success <- results_matrix[, "success"]

  # Filter valid results (vectorized)
  valid <- success == 1 & !is.na(covers_truth)
  n_usable <- sum(valid)
  n_failed <- n_sim - n_usable

  # Only warn if both: (1) >30% failed AND (2) at least 10 failures (avoid warnings for small n_sim in tests)
  if (n_usable < n_sim * 0.7 && n_failed >= 10) {
    warning("More than 30% of simulated samples gave no bounds for n=", n, " (",
            n_failed, " of ", n_sim, "); they are left out of the results.", call. = FALSE)
  }

  # Compute summary statistics (vectorized operations)
  if (n_usable > 0) {
    share_excluding <- mean(excludes_null[valid])
    coverage <- mean(covers_truth[valid])
    mean_width <- mean(widths[valid])
    median_width <- median(widths[valid])
    sd_width <- if (all(is.finite(widths[valid]))) sd(widths[valid]) else NA_real_
    mean_lower <- mean(lower_bounds[valid])
    mean_upper <- mean(upper_bounds[valid])
  } else {
    # No usable sample
    share_excluding <- NA_real_
    coverage <- NA_real_
    mean_width <- NA_real_
    median_width <- NA_real_
    sd_width <- NA_real_
    mean_lower <- NA_real_
    mean_upper <- NA_real_
  }

  list(
    excludes_null = share_excluding,
    coverage = coverage,
    mean_width = mean_width,
    median_width = median_width,
    sd_width = sd_width,
    mean_lower = mean_lower,
    mean_upper = mean_upper,
    n_usable = n_usable
  )
}
