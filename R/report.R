#' Collect Results into a Table
#'
#' Flattens one or more `evaluatellm` results into a plain data frame with a common
#' set of columns, ready for a paper table or a plot.
#'
#' It takes results that are one estimate with a standard error: those from
#' [ev_score()], [ev_cluster()], [ev_resample()], [ev_bootstrap()],
#' [ev_variance_reduction()], [ev_paired()], [ev_unpaired()] and
#' [ev_judge_debias()]. Anything else is an error. [ev_rank()], [ev_elo()] and
#' [ev_multi()] hold a table of their own, in `$models` or `$tasks`.
#'
#' @param ... One or more `evaluatellm` result objects, or a single list of them.
#'   Names, where given, become the `label` column.
#'
#' @return A data frame with columns `label`, `term`, `estimate`, `se`,
#'   `conf_low`, `conf_high`, `p_value`, and `n`, the number of items: human
#'   labels for [ev_judge_debias()], and both models together for
#'   [ev_unpaired()].
#'
#' @examples
#' set.seed(14)
#' d <- data.frame(
#'   q = rep(1:300, 2),
#'   m = rep(c("new", "old"), each = 300),
#'   correct = rbinom(600, 1, rep(c(0.74, 0.68), each = 300))
#' )
#' e <- as_eval(d, score = correct, item = q, model = m)
#' ev_table(
#'   new = ev_score(e, model = "new"),
#'   old = ev_score(e, model = "old"),
#'   gain = ev_paired(e, model_a = "new", model_b = "old")
#' )
#'
#' @family reporting
#' @export
ev_table <- function(...) {
  dots <- list(...)
  if (length(dots) == 1L && is.list(dots[[1L]]) && !inherits(dots[[1L]], "ev_result")) {
    dots <- dots[[1L]]
  }
  if (!length(dots)) cli_abort("Supply at least one result.")

  nms <- names(dots)
  if (is.null(nms)) nms <- rep("", length(dots))

  rows <- lapply(seq_along(dots), function(i) {
    z <- dots[[i]]
    if (!inherits(z, "ev_result")) {
      cli_abort("Element {i} is not an {.pkg evaluatellm} result.")
    }
    lab <- if (nzchar(nms[i])) nms[i] else default_label(z, i)
    one_row(z, lab)
  })
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

default_label <- function(z, i) {
  if (!is.null(z$model_a) && !is.null(z$model_b)) {
    return(paste0(z$model_a, " - ", z$model_b))
  }
  if (!is.null(z$model) && length(z$model) == 1L) return(as.character(z$model))
  paste0("result_", i)
}

one_row <- function(z, label) {
  term <- switch(
    class(z)[1L],
    evaluatellm_score     = "score",
    evaluatellm_cluster   = "score",
    evaluatellm_resample  = "score",
    evaluatellm_bootstrap = "score",
    evaluatellm_vr        = "score (adjusted)",
    evaluatellm_paired    = "difference (paired)",
    evaluatellm_unpaired  = "difference (unpaired)",
    evaluatellm_debias    = "score (debiased)",
    cli_abort(c(
      "Cannot show {.val {label}} here: a {.cls {class(z)[1L]}} result is not one estimate with a standard error.",
      i = "See {.fn ev_table} for the results it takes."
    ))
  )
  n <- if (!is.null(z[["n_a"]])) z[["n_a"]] + z[["n_b"]] else
    z[["n_items"]] %||% z[["n_labelled"]]
  # [[ ]], because $ would match a longer name: z$se found z$sensitivity
  data.frame(
    label     = label,
    term      = term,
    estimate  = as.numeric(z[["estimate"]]),
    se        = as.numeric(z[["se"]]),
    conf_low  = as.numeric(z[["conf_low"]]),
    conf_high = as.numeric(z[["conf_high"]]),
    p_value   = as.numeric(z[["p_value"]] %||% NA_real_),
    n         = as.integer(n),
    stringsAsFactors = FALSE
  )
}

#' Plot Results with Error Bars
#'
#' Draws the results as a horizontal interval plot, the format this package
#' exists to make routine. Accepts the same input as [ev_table()], and also
#' plots [ev_rank()], [ev_elo()] and [ev_multi()] objects directly.
#'
#' @param x An `evaluatellm` result, a list of them, or a data frame from
#'   [ev_table()].
#' @param ... Further results, or named graphical parameters passed to
#'   [graphics::plot()], such as `xlim`.
#' @param reference Optional vertical reference line, for example `0` for
#'   differences. Default `NULL`, which draws none.
#' @param xlab,main Axis and title labels.
#' @param col Colour for points and intervals.
#'
#' @return The plotted data frame, invisibly.
#'
#' @examples
#' set.seed(15)
#' runs <- lapply(1:5, function(i) {
#'   d <- data.frame(
#'     q = rep(1:200, 2),
#'     m = rep(c("new", "old"), each = 200),
#'     correct = rbinom(400, 1, rep(c(0.72, 0.68), each = 200))
#'   )
#'   ev_paired(as_eval(d, score = correct, item = q, model = m),
#'             model_a = "new", model_b = "old")
#' })
#' names(runs) <- paste0("task ", 1:5)
#' ev_plot(runs, reference = 0)
#'
#' @family reporting
#' @export
ev_plot <- function(x, ..., reference = NULL, xlab = NULL, main = NULL,
                    col = "#1b365d") {
  dots <- list(...)
  is_result <- vapply(dots, inherits, logical(1), what = "ev_result")
  more <- dots[is_result]
  graphics_args <- dots[!is_result]
  if (length(graphics_args) &&
      (is.null(names(graphics_args)) || any(names(graphics_args) == ""))) {
    cli_abort("Everything in {.arg ...} must be an {.pkg evaluatellm} result or a named graphical parameter.")
  }
  if (length(more) && (is.data.frame(x) || inherits(
    x, c("evaluatellm_rank", "evaluatellm_multi", "evaluatellm_elo")))) {
    cli_abort("Further results cannot be added to a table or a leaderboard. Put them in {.fn ev_table} together.")
  }

  tab <- if (is.data.frame(x) && all(c("estimate", "conf_low") %in% names(x))) {
    if (is.null(x$label)) x$label <- paste0("row_", seq_len(nrow(x)))
    x
  } else if (inherits(x, "evaluatellm_rank")) {
    m <- x$models
    data.frame(label = m$model, estimate = m$estimate,
               conf_low = m$conf_low, conf_high = m$conf_high,
               stringsAsFactors = FALSE)
  } else if (inherits(x, "evaluatellm_multi")) {
    m <- x$tasks
    data.frame(label = m$task, estimate = m$estimate,
               conf_low = m$conf_low, conf_high = m$conf_high,
               stringsAsFactors = FALSE)
  } else if (inherits(x, "evaluatellm_elo")) {
    m <- x$models
    data.frame(label = m$model, estimate = m$elo,
               conf_low = m$elo_low, conf_high = m$elo_high,
               stringsAsFactors = FALSE)
  } else {
    do.call(ev_table, c(list(x), more))
  }

  if (!nrow(tab)) cli_abort("Nothing to plot.")

  k <- nrow(tab)
  ypos <- rev(seq_len(k))
  ends <- c(tab$conf_low, tab$conf_high, reference)
  if (!any(is.finite(ends))) cli_abort("Nothing to plot: no interval is finite.")
  xr <- range(ends[is.finite(ends)])
  pad <- diff(xr) * 0.08
  if (!is.finite(pad) || pad == 0) pad <- 0.01

  op <- graphics::par(mar = c(4.5, max(6, max(nchar(tab$label)) * 0.6), 3, 2))
  on.exit(graphics::par(op), add = TRUE)

  frame <- list(NA, xlim = c(xr[1] - pad, xr[2] + pad), ylim = c(0.5, k + 0.5),
                yaxt = "n", xlab = xlab %||% "estimate", ylab = "", bty = "n")
  frame$main <- main
  frame[names(graphics_args)] <- graphics_args
  do.call(graphics::plot, frame)
  graphics::axis(2, at = ypos, labels = tab$label, las = 1, tick = FALSE,
                 cex.axis = 0.9)
  graphics::abline(h = ypos, col = grDevices::grey(0.94), lwd = 8)
  if (!is.null(reference)) {
    graphics::abline(v = reference, lty = 2, col = grDevices::grey(0.45))
  }
  graphics::segments(tab$conf_low, ypos, tab$conf_high, ypos, col = col, lwd = 2)
  graphics::points(tab$estimate, ypos, pch = 19, col = col, cex = 1.1)

  invisible(tab)
}
