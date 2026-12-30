#' Many Tasks at Once
#'
#' Run a model on twelve tasks and look for the ones it wins, and luck will give you
#' some. With no true difference anywhere, twelve separate tests at the 5% level
#' find at least one 46% of the time (`1 - 0.95^12`). This puts the comparisons in
#' one table, adjusts the p-values for how many there are, and averages the
#' differences.
#'
#' Holm's method, the default, keeps the chance of any false win at 5%.
#' `"BH"` (Benjamini and Hochberg) allows more: it limits the share of wins that
#' are false. Both come from [stats::p.adjust()].
#'
#' The average gives more weight to tasks measured more precisely (`1 / se^2`).
#' It makes sense if the true difference is about the same on every task.
#' `i_squared` is the share of the variation between tasks that is more than
#' chance, and `q_p_value` tests whether there is any. When `i_squared` is large,
#' read the tasks one by one. The interval for the average takes the difference
#' to be the same on every task. When it varies, the interval is too narrow: with
#' 8 tasks and an average `i_squared` of 0.68, the 95% interval held the mean
#' difference 67% of the time. `rma()` in the metafor package allows for that.
#' With few questions it is a little narrow too: 90% with 10 questions a task,
#' and 95% with 100.
#'
#' The average also takes the tasks to have different questions. Several marks for the
#' same answers, such as correct, clear and polite, are not separate evidence. With
#' four marks that were alike at about 0.6, on the same 200 questions, the 95%
#' interval held the truth only about 76% of the time. For an overall gain, average the marks
#' of each answer first and use [ev_paired()] on that. Holm's method allows for such
#' links between the tests, so the adjusted p-values stand.
#'
#' Comparisons of different pairs of models get adjusted p-values but no average,
#' which would mean nothing. The same two models taken in opposite directions are
#' an error.
#'
#' @param results A list of results from [ev_paired()] or [ev_unpaired()], with
#'   the names of the tasks. Or a data frame with columns `estimate` and `se`, and
#'   if you like `task` and `df`.
#' @param method How to adjust the p-values: `"holm"`, `"BH"`, `"bonferroni"`,
#'   `"hochberg"`, `"hommel"`, `"BY"`, `"fdr"` or `"none"`.
#' @param level Confidence level.
#'
#' @return An `evaluatellm_multi` object: a list with `tasks`, `pooled`,
#'   `pooled_se`, `pooled_conf_low`, `pooled_conf_high`, `pooled_p_value`,
#'   `q_statistic`, `q_df`, `q_p_value`, `i_squared`, `n_tasks`, `n_significant`
#'   (after adjustment), `n_nominal` (before), `method` and `level`. `tasks` is a
#'   data frame with one row for each task: `task`, `estimate`, `se`, `df`,
#'   `p_value`, `p_adjusted`, `conf_low`, `conf_high`, and `sim_low` and
#'   `sim_high`, wider intervals that hold for all tasks at once (Bonferroni).
#'   The average and the test of variation are `NA` when the results compare
#'   different pairs of models.
#'
#' @references
#' Benjamini, Y. and Hochberg, Y. (1995). Controlling the false discovery rate: a
#' practical and powerful approach to multiple testing. \emph{Journal of the Royal
#' Statistical Society: Series B}, 57(1), 289-300.
#' \doi{10.1111/j.2517-6161.1995.tb02031.x}
#'
#' Higgins, J. P. T. and Thompson, S. G. (2002). Quantifying heterogeneity in a
#' meta-analysis. \emph{Statistics in Medicine}, 21(11), 1539-1558.
#' \doi{10.1002/sim.1186}
#'
#' Holm, S. (1979). A simple sequentially rejective multiple test procedure.
#' \emph{Scandinavian Journal of Statistics}, 6(2), 65-70.
#'
#' @examples
#' # Simulated: six tasks, and a small true gain on each
#' set.seed(9)
#' runs <- lapply(1:6, function(i) {
#'   hard <- rnorm(250)
#'   d <- data.frame(
#'     q = rep(1:250, 2),
#'     m = rep(c("new", "old"), each = 250),
#'     correct = rbinom(500, 1, plogis(rep(c(0.8, 0.55), each = 250) - rep(hard, 2)))
#'   )
#'   ev_paired(as_eval(d, score = correct, item = q, model = m), "new", "old")
#' })
#' names(runs) <- paste("task", 1:6)
#' ev_multi(runs)
#'
#' @family comparisons
#' @export
ev_multi <- function(results, method = "holm", level = 0.95) {
  level <- validate_level(level)
  valid <- c("holm", "BH", "bonferroni", "hochberg", "hommel", "BY", "fdr", "none")
  if (!is.character(method) || length(method) != 1L || !method %in% valid) {
    cli_abort("{.arg method} must be one of {.val {valid}}.")
  }
  if (inherits(results, "ev_result")) results <- list(results)
  tab <- effect_table(results)
  one_pair <- is.data.frame(results) || same_pair(results)
  k <- nrow(tab)

  # On infinite degrees of freedom t is the normal distribution
  tab$p_value <- 2 * stats::pt(-abs(tab$estimate / tab$se), tab$df)
  tab$p_adjusted <- stats::p.adjust(tab$p_value, method = method)
  half <- stats::qt((1 + level) / 2, tab$df) * tab$se
  tab$conf_low  <- tab$estimate - half
  tab$conf_high <- tab$estimate + half
  wide <- stats::qt(1 - (1 - level) / (2 * k), tab$df) * tab$se
  tab$sim_low  <- tab$estimate - wide
  tab$sim_high <- tab$estimate + wide

  w <- 1 / tab$se^2
  pooled <- if (one_pair) sum(w * tab$estimate) / sum(w) else NA_real_
  pooled_se <- if (one_pair) sqrt(1 / sum(w)) else NA_real_
  half <- stats::qnorm((1 + level) / 2) * pooled_se
  q <- sum(w * (tab$estimate - pooled)^2)

  new_ev_result(list(
    tasks            = tab,
    pooled           = pooled,
    pooled_se        = pooled_se,
    pooled_conf_low  = pooled - half,
    pooled_conf_high = pooled + half,
    pooled_p_value   = 2 * stats::pnorm(-abs(pooled / pooled_se)),
    q_statistic      = q,
    q_df             = k - 1,
    q_p_value        = if (k > 1L) stats::pchisq(q, k - 1, lower.tail = FALSE) else NA_real_,
    i_squared        = if (is.na(q)) NA_real_ else if (q > 0) max(0, (q - (k - 1)) / q) else 0,
    n_tasks          = k,
    n_significant    = sum(tab$p_adjusted < 1 - level),
    n_nominal        = sum(tab$p_value < 1 - level),
    method           = method,
    level            = level
  ), "evaluatellm_multi")
}

# Are all the comparisons between the same two models? An average means nothing
# otherwise, and averaging a - b with b - a cancels them out.
same_pair <- function(results) {
  ab <- lapply(results, function(z) c(z[["model_a"]], z[["model_b"]]))
  ab <- ab[lengths(ab) == 2L]
  if (length(ab) < 2L) return(TRUE)
  key <- vapply(ab, paste, "", collapse = "\r")
  back <- vapply(ab, function(p) paste(rev(p), collapse = "\r"), "")
  turned <- match(TRUE, back %in% key)
  if (!is.na(turned)) {
    p <- ab[[turned]]
    cli_abort(c(
      "Some results are {.val {p[1]}} less {.val {p[2]}} and others {.val {p[2]}} less {.val {p[1]}}.",
      i = "Give {.arg model_a} and {.arg model_b} in the same order in every comparison."
    ))
  }
  length(unique(key)) == 1L
}

# Task, estimate, standard error and degrees of freedom, one row each
effect_table <- function(results) {
  if (is.data.frame(results)) {
    miss <- setdiff(c("estimate", "se"), names(results))
    if (length(miss)) cli_abort("{.arg results} has no column {.val {miss}}.")
    if (!nrow(results)) cli_abort("{.arg results} is empty.")
    numbers <- intersect(c("estimate", "se", "df"), names(results))
    bad <- numbers[!vapply(results[numbers], is.numeric, logical(1))]
    if (length(bad)) cli_abort("Column{?s} {.val {bad}} of {.arg results} must be numeric.")
    tab <- data.frame(
      task     = as.character(results[["task"]] %||% paste0("task_", seq_len(nrow(results)))),
      estimate = results[["estimate"]],
      se       = results[["se"]],
      df       = results[["df"]] %||% Inf
    )
  } else if (is.list(results)) {
    if (!length(results)) cli_abort("{.arg results} is empty.")
    ok <- vapply(results, inherits, logical(1),
                 what = c("evaluatellm_paired", "evaluatellm_unpaired"))
    if (!all(ok)) {
      cli_abort(c(
        "{.arg results} must hold results of {.fn ev_paired} or {.fn ev_unpaired}.",
        i = "{cli::qty(sum(!ok))}Element{?s} {which(!ok)} {?is/are} something else."
      ))
    }
    nms <- names(results) %||% rep("", length(results))
    default <- if (same_pair(results)) paste0("task_", seq_along(results)) else
      vapply(results, function(z) paste0(z$model_a, " - ", z$model_b), "")
    blank <- is.na(nms) | nms == ""
    nms[blank] <- default[blank]
    tab <- data.frame(
      task     = nms,
      estimate = vapply(results, `[[`, 0, "estimate"),
      se       = vapply(results, `[[`, 0, "se"),
      df       = vapply(results, function(z) as.numeric(z$df), 0)
    )
  } else {
    cli_abort("{.arg results} must be a list of comparisons or a data frame.")
  }

  zero <- which(tab$se == 0)
  if (length(zero)) {
    cli_abort(c(
      "{.val {tab$task[zero]}} {?has/have} a standard error of zero, so {?it/they} cannot be tested or averaged.",
      i = "The gap between the models was the same on every question. {cli::qty(length(zero))}Leave {?it/them} out, and say so."
    ))
  }
  if (any(!is.finite(tab$estimate)) || any(!is.finite(tab$se)) || any(tab$se < 0) ||
      anyNA(tab$df) || any(tab$df <= 0)) {
    cli_abort("In {.arg results}, every {.field estimate} must be a number, and every {.field se} and {.field df} a positive one.")
  }
  rownames(tab) <- NULL
  tab
}

#' @export
print.evaluatellm_multi <- function(x, ...) {
  cat("\n", x$n_tasks, " task", if (x$n_tasks > 1) "s", "\n\n", sep = "")
  t <- x$tasks
  p3 <- function(p) ifelse(p < 0.001, "<0.001", formatC(p, digits = 3, format = "f"))
  tab <- data.frame(fmt(t$estimate), fmt_ci(t$conf_low, t$conf_high), p3(t$p_value), p3(t$p_adjusted))
  names(tab) <- c("difference", paste0(format(100 * x$level), "% CI"), "p", "adjusted p")
  rows <- utils::capture.output(print(`rownames<-`(tab, make.unique(t$task))))
  cat(paste0("  ", rows, "\n"), sep = "")
  cat("\n  Significant: ", x$n_nominal, " before adjustment, ", x$n_significant,
      " after (", x$method, ")\n", sep = "")
  if (is.na(x$pooled)) {
    cat("  No average: these compare different pairs of models.\n\n")
    return(invisible(x))
  }
  cat("  Average ", fmt(x$pooled), "  ", format(100 * x$level), "% CI ",
      fmt_ci(x$pooled_conf_low, x$pooled_conf_high), p_note(x$pooled_p_value), "\n", sep = "")
  if (x$n_tasks > 1) {
    cat("  Variation between tasks beyond chance (I2): ", round(100 * x$i_squared), "%",
        p_note(x$q_p_value), "\n", sep = "")
  }
  if (x$i_squared > 0.5) cat("  The tasks differ a lot. Read them one by one, not the average.\n")
  cat("\n")
  invisible(x)
}
