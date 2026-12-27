#' Bootstrap for an Arbitrary Statistic
#'
#' Resamples items, or whole clusters of items when a cluster column is present,
#' and recomputes a user-supplied statistic on each replicate. Use this when the
#' quantity of interest is not a mean and the analytic standard errors elsewhere
#' in the package do not apply: medians, quantiles, pass rates above a
#' threshold, or any custom score aggregation.
#'
#' Resampling clusters rather than items preserves the dependence structure.
#' These intervals are still too narrow when there are few clusters, because they
#' make no small-sample correction. In simulations with equal clusters of 8, the
#' 95% interval for a mean covered 89% of the time with 10 clusters, 91% with 20
#' and 94% with 40, where [ev_cluster()] covered 94% throughout. With fewer than
#' 20 clusters, or 20 items when there are none, the function warns.
#'
#' @inheritParams ev_score
#' @param statistic A function taking a numeric vector of item scores and
#'   returning a single number. Default [mean()].
#'   Resamples where it returns `NA` are left out, with a warning.
#' @param R Number of bootstrap replicates. Default `2000`.
#' @param type Interval type, `"percentile"` (default) or `"basic"`.
#' @param seed Optional integer seed for reproducibility.
#'
#' @return An `evaluatellm_bootstrap` object with elements `estimate`, `se`,
#'   `conf_low`, `conf_high`, `replicates`, `R`, `type`, and `level`.
#'
#' @examples
#' set.seed(5)
#' e <- as_eval(rbeta(300, 6, 3))
#' ev_bootstrap(e, statistic = median, R = 500, seed = 1)
#'
#' @family single model
#' @export
ev_bootstrap <- function(data, model = NULL, statistic = mean, R = 2000,
                         level = 0.95, type = c("percentile", "basic"),
                         seed = NULL, ...) {
  x <- as_eval(data, ...)
  level <- validate_level(level)
  type <- match.arg(type)
  if (!is.function(statistic)) cli_abort("{.arg statistic} must be a function.")
  R <- validate_whole(R, "R", 2)
  local_seed(seed)

  d <- one_model(x, model)
  il <- item_level(d)
  n <- length(il$score)
  if (n < 2L) cli_abort("Need at least 2 items, found {n}.")

  est <- statistic(il$score)
  if (length(est) != 1L || !is.numeric(est)) {
    cli_abort("{.arg statistic} must return a single number.")
  }

  if (!is.null(il$cluster)) {
    groups <- split(seq_len(n), il$cluster)
    G <- length(groups)
    check_n_clusters(G)
    reps <- vapply(seq_len(R), function(i) {
      idx <- unlist(groups[base::sample.int(G, G, replace = TRUE)], use.names = FALSE)
      statistic(il$score[idx])
    }, numeric(1))
    unit <- "clusters"
    n_unit <- G
  } else {
    reps <- vapply(seq_len(R), function(i) {
      statistic(il$score[base::sample.int(n, n, replace = TRUE)])
    }, numeric(1))
    unit <- "items"
    n_unit <- n
  }

  if (n_unit < 20L) {
    cli_warn(c(
      "Only {n_unit} {unit} to resample, so the interval is likely to be too narrow.",
      i = "For a mean, use {.fn ev_score} or {.fn ev_cluster}."
    ))
  }
  n_bad <- sum(!is.finite(reps))
  if (n_bad > R - 2L) cli_abort("{.arg statistic} gave no usable value on {n_bad} of {R} resamples.")
  if (n_bad > 0L) {
    reps[!is.finite(reps)] <- NA_real_
    cli_warn("{.arg statistic} gave no usable value on {n_bad} of {R} resamples, which are left out.")
  }

  a <- (1 - level) / 2
  qs <- stats::quantile(reps, c(a, 1 - a), names = FALSE, na.rm = TRUE)
  ci <- if (type == "percentile") qs else c(2 * est - qs[2], 2 * est - qs[1])
  se <- stats::sd(reps, na.rm = TRUE)
  warn_degenerate_ci(est, se, ci[1], ci[2], reps[!is.na(reps)], n, level, what = "replicate")

  out <- list(
    estimate   = est,
    se         = se,
    conf_low   = ci[1],
    conf_high  = ci[2],
    replicates = reps,
    R          = R,
    type       = type,
    level      = level,
    unit       = unit,
    n_units    = n_unit,
    n_items    = n,
    model      = unique(d$model)
  )
  new_ev_result(out, "evaluatellm_bootstrap")
}

#' @export
print.evaluatellm_bootstrap <- function(x, ...) {
  cat("\nBootstrap", if (!is.null(x$model)) paste0(": ", x$model), "\n\n", sep = "")
  cat("  Estimate   ", fmt(x$estimate), "\n", sep = "")
  cat("  Boot SE    ", fmt(x$se), "\n", sep = "")
  cat("  ", format(100 * x$level), "% CI     ", fmt_ci(x$conf_low, x$conf_high),
      " (", x$type, ")\n", sep = "")
  cat("\n  Replicates ", x$R, "\n", sep = "")
  cat("  Resampled  ", x$n_units, " ", x$unit, "\n\n", sep = "")
  invisible(x)
}
