#' Cells With Too Few Rows to Test
#'
#' The testable implications are checked cell by cell. A cell combines the
#' correctly measured variables of the misclassification model with one observed
#' combination of the confounders: (mediator, outcome) under exposure
#' misclassification, (exposure) under mediator misclassification.
#'
#' @param data Prepared data, with \code{cell_vars} stored as 0 and 1
#' @param cell_vars Names of the variables whose values define a cell
#' @param confounders Confounder names, or \code{NULL}
#' @param min_cell_size Smallest number of rows for a cell to be tested
#'
#' @return List with \code{thin}, a data frame with one row per cell below the
#'   limit, their numbers of rows \code{size} (0 for a combination that never occurs), and
#'   the counts \code{n_cells}, \code{n_groups} (confounder combinations) and \code{n_rows}
#' @keywords internal
#' @noRd
thin_cells <- function(data, cell_vars, confounders, min_cell_size) {
  # The grouping of the bound and compatibility functions
  grouped <- dplyr::group_by(data, across(all_of(confounders)))
  groups <- as.data.frame(dplyr::group_keys(grouped))
  id <- factor(dplyr::group_indices(grouped), levels = seq_len(nrow(groups)))
  n <- table(c(list(id), lapply(data[cell_vars], factor, levels = 0:1)))
  cells <- do.call(expand.grid, c(
    list(group = seq_len(nrow(groups))),
    stats::setNames(rep(list(0:1), length(cell_vars)), cell_vars)
  ))
  n <- as.integer(n)
  thin <- which(n < min_cell_size)

  list(
    thin = cbind(cells[thin, 1 + seq_along(cell_vars), drop = FALSE],
                 groups[cells[thin, 1], , drop = FALSE]),
    size = n[thin],
    n_cells = length(n),
    n_groups = nrow(groups),
    n_rows = nrow(data)
  )
}

#' Warn About Cells That Were Not Tested
#'
#' @param support Result of \code{thin_cells()}
#' @param verdict First sentence of the message
#' @keywords internal
#' @noRd
warn_untested <- function(verdict, support, confounders, min_cell_size, max_cells = 10L) {
  if (support$n_rows == 0) {
    text <- paste(verdict, "The data have no complete rows.")
  } else {
    thin <- support$thin
    shown <- utils::head(thin, max_cells)
    labels <- lapply(seq_along(shown), function(j) {
      paste(names(shown)[j], "=", format(shown[[j]], digits = 4, trim = TRUE))
    })
    advice <- if (length(confounders) > 0) {
      paste0("Confounders are matched on their exact values, here ", support$n_groups,
             " groups for ", support$n_rows, " rows. Group continuous confounders, for ",
             "example with cut(), or use fewer; see ?bound_ne.")
    } else {
      "The sample is too small for this analysis."
    }
    text <- paste0(
      verdict, " ", nrow(thin), " of ", support$n_cells, " cells have fewer than ",
      min_cell_size, " rows. ", advice, "\nCells:\n",
      paste0("  ", do.call(paste, c(labels, sep = ", ")), " (n = ", utils::head(support$size, max_cells), ")",
             collapse = "\n"),
      if (nrow(thin) > max_cells) paste0("\n  ... and ", nrow(thin) - max_cells, " more")
    )
  }
  warning(structure(
    class = c("medrobust_untested", "warning", "condition"),
    list(message = text, call = NULL)
  ))
}

#' Stop When a Bounds Object Holds No Tested Parameter Set
#' @keywords internal
#' @noRd
stop_if_untested <- function(bounds_object) {
  if (identical(bounds_object@reason, "insufficient_stratum_support")) {
    stop("bound_ne() tested no parameter set, because some cells have fewer than ",
         bounds_object@min_cell_size, " rows; see ?bound_ne.", call. = FALSE)
  }
}

#' Properties That an Object Saved by an Older Version Does Not Have
#' @keywords internal
#' @noRd
.edge_property <- function(bounds_object, name) {
  tryCatch(S7::prop(bounds_object, name), error = function(e) NULL)
}

#' Does a Bounds Object Hold No Bounds?
#'
#' The search of the edges can find bounds although no point of the sample of the
#' region is compatible, so the number of compatible sets does not tell.
#'
#' @keywords internal
#' @noRd
.no_bounds <- function(bounds_object) {
  is.na(bounds_object@NIE_lower) && is.na(bounds_object@NDE_lower)
}

#' Check min_cell_size
#' @keywords internal
#' @noRd
check_min_cell_size <- function(x) {
  if (!is.numeric(x) || length(x) != 1 || !is.finite(x) || x < 1 || x != round(x) ||
      x > .Machine$integer.max) {
    stop("'min_cell_size' must be a whole number of at least 1", call. = FALSE)
  }
  as.integer(x)
}
