#' Put Results in a Table
#'
#' Turns one or more results into a plain data frame, one row each.
#'
#' It takes any result that is one estimate with a standard error: from
#' [ev_score()], [ev_cluster()], [ev_resample()], [ev_variance_reduction()],
#' [ev_paired()], [ev_unpaired()] and [ev_judge_debias()]. The result of
#' [ev_multi()] has a table of its own, in `$tasks`.
#'
#' @param ... Results, or one list of them. Names become the `label` column.
#'
#' @return A data frame with columns `label`, `term` (what kind of estimate it is),
#'   `estimate`, `se`, `conf_low`, `conf_high`, `p_value` (`NA` for a score) and
#'   `n`: the number of questions, or for [ev_judge_debias()] of human labels.
#'
#' @examples
#' # Simulated: two models, 300 questions
#' set.seed(14)
#' d <- data.frame(
#'   q = rep(1:300, 2),
#'   m = rep(c("new", "old"), each = 300),
#'   correct = rbinom(600, 1, rep(c(0.74, 0.68), each = 300))
#' )
#' e <- as_eval(d, score = correct, item = q, model = m)
#' ev_table(new = ev_score(e, "new"), old = ev_score(e, "old"),
#'          gain = ev_paired(e, "new", "old"))
#'
#' @family results
#' @export
ev_table <- function(...) {
  dots <- list(...)
  if (length(dots) == 1L && is.list(dots[[1L]]) && !inherits(dots[[1L]], "ev_result")) {
    dots <- dots[[1L]]
  }
  if (!length(dots)) cli_abort("Give at least one result.")
  nms <- names(dots) %||% rep("", length(dots))
  rows <- lapply(seq_along(dots), function(i) one_row(dots[[i]], nms[i], i))
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

one_row <- function(z, label, i) {
  term <- switch(
    class(z)[1L],
    evaluatellm_score    = ,
    evaluatellm_cluster  = ,
    evaluatellm_resample = "score",
    evaluatellm_vr       = "score (adjusted)",
    evaluatellm_debias   = "score (debiased)",
    evaluatellm_paired   = "difference (paired)",
    evaluatellm_unpaired = "difference (unpaired)",
    cli_abort(c(
      "Result {i} is a {.cls {class(z)[1L]}}, not one estimate with a standard error.",
      i = "See {.fn ev_table} for the results it takes."
    ))
  )
  if (is.na(label) || !nzchar(label)) {
    label <- if (!is.null(z$model_a)) paste(z$model_a, "-", z$model_b) else
      z$model %||% paste0("result_", i)
  }
  data.frame(
    label     = label,
    term      = term,
    estimate  = z$estimate,
    se        = z$se,
    conf_low  = z$conf_low,
    conf_high = z$conf_high,
    p_value   = z$p_value %||% NA_real_,
    n         = as.integer(if (!is.null(z$n_a)) z$n_a + z$n_b else z$n_items %||% z$n_labelled)
  )
}

#' Draw Results with their Margins of Error
#'
#' A dot for each estimate and a line for its interval.
#'
#' @param x A result, a list of them, a table from [ev_table()], or the result of
#'   [ev_multi()].
#' @param ... More results, or settings for [graphics::plot()] such as `xlim`.
#' @param reference Where to draw a dashed line, such as `0` for differences.
#' @param xlab,main Axis label and title.
#' @param col Colour of the dots and lines.
#'
#' @return The data frame that was drawn, invisibly.
#'
#' @examples
#' # Simulated: five tasks
#' set.seed(15)
#' runs <- lapply(1:5, function(i) {
#'   d <- data.frame(
#'     q = rep(1:200, 2),
#'     m = rep(c("new", "old"), each = 200),
#'     correct = rbinom(400, 1, rep(c(0.74, 0.66), each = 200))
#'   )
#'   ev_paired(as_eval(d, score = correct, item = q, model = m), "new", "old")
#' })
#' names(runs) <- paste("task", 1:5)
#' ev_plot(runs, reference = 0, xlab = "New less old")
#'
#' @family results
#' @export
ev_plot <- function(x, ..., reference = NULL, xlab = "Estimate", main = NULL,
                    col = "#1f4e79") {
  dots <- list(...)
  is_result <- vapply(dots, inherits, logical(1), what = "ev_result")
  more <- dots[is_result]
  settings <- dots[!is_result]
  if (length(settings) && (is.null(names(settings)) || any(names(settings) == ""))) {
    cli_abort("Everything in {.arg ...} must be a result, or a named setting for {.fn graphics::plot}.")
  }
  if (!is.null(reference) && !is_number(reference)) {
    cli_abort("{.arg reference} must be a single number.")
  }
  if (length(more) && (is.data.frame(x) || inherits(x, "evaluatellm_multi"))) {
    cli_abort("More results cannot be added to a table. Put them all in {.fn ev_table} first.")
  }

  tab <- if (is.data.frame(x)) {
    lost <- setdiff(c("label", "estimate", "conf_low", "conf_high"), names(x))
    if (length(lost)) cli_abort("{.arg x} has no column {.val {lost}}. Use a table from {.fn ev_table}.")
    x
  } else if (inherits(x, "evaluatellm_multi")) {
    data.frame(label = x$tasks$task, x$tasks[c("estimate", "conf_low", "conf_high")])
  } else if (inherits(x, "ev_result")) {
    do.call(ev_table, c(list(x), more))
  } else if (is.list(x)) {
    do.call(ev_table, c(x, more))
  } else {
    cli_abort("{.arg x} must be a result, a list of results or a table from {.fn ev_table}.")
  }
  ends <- c(tab$conf_low, tab$conf_high, reference)
  if (!nrow(tab) || !any(is.finite(ends))) cli_abort("There is nothing to draw.")

  k <- nrow(tab)
  y <- rev(seq_len(k))
  range <- range(ends[is.finite(ends)])
  pad <- if (diff(range) > 0) 0.05 * diff(range) else 0.01
  left <- max(graphics::strwidth(tab$label, units = "inches", cex = 1)) + 0.3
  old <- graphics::par(mai = c(0.9, min(left, 0.5 * graphics::par("din")[1]), 0.5, 0.2),
                       las = 1, bty = "l")
  on.exit(graphics::par(old), add = TRUE)

  frame <- list(NA, xlim = range + c(-pad, pad), ylim = c(0.5, k + 0.5), yaxs = "i",
                yaxt = "n", xlab = xlab, ylab = "")
  frame[names(settings)] <- settings
  do.call(graphics::plot, frame)
  if (!is.null(main)) graphics::title(main, adj = 0, font.main = 1)
  graphics::axis(2, at = y, labels = tab$label, tick = FALSE)
  if (!is.null(reference)) graphics::abline(v = reference, lty = 2, col = "grey50")
  graphics::segments(tab$conf_low, y, tab$conf_high, y, col = col, lwd = 2)
  graphics::points(tab$estimate, y, pch = 19, col = col, cex = 1.2)
  invisible(tab)
}
