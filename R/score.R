#' A Model's Score, with its Margin of Error
#'
#' Gives a model's mean score, its standard error and a confidence interval. Few
#' benchmarks report one: in a review of 445, Bean et al. (2025) found that 16%
#' used uncertainty estimates or statistical tests to compare results.
#'
#' The standard error is `sd(score) / sqrt(n)`, where `n` counts questions, not
#' responses (Miller 2024, equation 1).
#'
#' Miller's interval is the mean plus or minus 1.96 standard errors. This one uses
#' the t distribution, which is slightly wider and does better with few questions.
#' It is the interval that [stats::t.test()] gives.
#'
#' @section Questions that come in groups:
#' Questions often come in groups, or clusters: several about one passage, or many
#' versions of one prompt. If a passage is hard, all its questions are, so ten
#' questions on one passage say less than ten questions on ten passages. If the data
#' have a cluster column, the standard error allows for that.
#'
#' It adds up the deviations from the mean within each cluster, as in Miller (2024,
#' equation 4). That formula suits many clusters of similar size. This one also
#' corrects for few clusters and for uneven ones, with the "CR2" variance and the
#' Satterthwaite degrees of freedom described by Pustejovsky and Tipton (2018). It
#' gives the same answer as the clubSandwich package, which goes with that paper. When
#' clusters are the same size, the degrees of freedom are the number of clusters less
#' one.
#'
#' `design_effect` is the ratio of the variance with clusters to the one without. With
#' 8 questions to a passage and a correlation of 0.3 between questions on the same
#' passage, it is about `1 + 7 * 0.3 = 3.1`, so the interval should be 1.8 times as
#' wide. [ev_icc()] gives the correlation.
#'
#' @section How far to trust the interval:
#' **Pass rates near 0 or 1.** The interval is too narrow. With 100 questions,
#' the 95% interval holds the truth 93% of the time when the true rate is 0.90,
#' 88% at 0.95 and 63% at 0.99. With 500 it is 94%, 93% and 87%. For a single
#' pass rate near the ends, use
#' `prop.test(sum(x), length(x), correct = FALSE)$conf.int`.
#'
#' **Clusters.** In simulations of pass or fail scores with 5, 10, 20 and 40 clusters
#' and a pass rate of about 0.6, the 95% interval held the truth 93 to 96% of the time.
#' That is with 8 questions in each cluster, with very uneven clusters, and with half of
#' the questions in one cluster. Without the correction for uneven clusters, the last
#' figure fell to about 90% with 5 clusters and 70% with 40. Two or three clusters that
#' hold most of the questions are the hard case: with two of 152 questions among 38 of 8,
#' or three of 100 among 20 of 5, the interval held the truth 87 to 92% of the time.
#'
#' Pass rates near 0 or 1 need more clusters. At a rate of 0.9, with 8 questions in
#' each cluster and a correlation of 0.3, the interval held the truth about 90% of the
#' time with 20 clusters, 92% with 40 and 94% with 100.
#'
#' @param data The result of [as_eval()], or a vector of scores, or a data frame
#'   with its columns named in `...`.
#' @param model Which model. Not needed when there is only one.
#' @param level Confidence level.
#' @param cluster `TRUE` or `FALSE`: allow for clusters when the data have them?
#'   `FALSE` is only useful to see what difference they make.
#' @param ... Columns of a plain data frame, passed to [as_eval()], such as
#'   `score = correct, item = q`. An argument listed above keeps its own meaning,
#'   so to name a `model` or `cluster` column, call [as_eval()] first.
#'
#' @return An `evaluatellm_score` object: a list with `estimate`, `se`, `conf_low`,
#'   `conf_high`, `n_items`, `n_responses`, `n_clusters`, `design_effect`, `df`,
#'   `level`, `clustered` and `model`. `n_clusters` and `design_effect` are `NA`
#'   without clusters.
#'
#' @references
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' Pustejovsky, J. E. and Tipton, E. (2018). Small-Sample Methods for
#' Cluster-Robust Variance Estimation and Hypothesis Testing in Fixed Effects
#' Models. \emph{Journal of Business & Economic Statistics}, 36(4), 672-683.
#' \doi{10.1080/07350015.2016.1247004}
#'
#' Bean, A. M. et al. (2025). Measuring what Matters: Construct Validity in Large
#' Language Model Benchmarks. \doi{10.48550/arXiv.2511.04703}
#'
#' @examples
#' # Simulated: 400 questions, about 72% answered correctly
#' set.seed(1)
#' ev_score(rbinom(400, 1, 0.72))
#'
#' # The same, but with 8 questions about each of 50 passages
#' passage <- rep(1:50, each = 8)
#' d <- data.frame(q = 1:400, passage = passage,
#'                 correct = rbinom(400, 1, plogis(1.2 + rnorm(50)[passage])))
#' ev_score(as_eval(d, score = correct, item = q, cluster = passage))
#'
#' @family scores
#' @export
ev_score <- function(data, model = NULL, level = 0.95, cluster = TRUE, ...) {
  x <- as_eval(data, ...)
  level <- validate_level(level)
  cluster <- validate_cluster_switch(cluster)
  d <- one_model(x, model)
  s <- score_stats(d, level, cluster)
  s$design_effect <- if (s$clustered && s$v_plain > 0) s$se^2 / s$v_plain else NA_real_
  new_ev_result(s[c("estimate", "se", "conf_low", "conf_high", "n_items",
                    "n_responses", "n_clusters", "design_effect", "df", "level",
                    "clustered", "model")], "evaluatellm_score")
}

# The mean of one model's item scores with its interval, and the same variance
# without clusters
score_stats <- function(d, level, cluster = TRUE) {
  il <- item_level(d)
  n <- length(il$score)
  if (n < 2L) cli_abort("Need at least 2 questions to work out a standard error, found {n}.")
  clustered <- cluster && !is.null(il$cluster)
  v <- mean_var(il$score, if (clustered) il$cluster)
  est <- mean(il$score)
  se <- drop_rounding(sqrt(v$var), il$score)
  half <- stats::qt((1 + level) / 2, v$df) * se
  warn_interval(est, se, half, level,
                same = max(il$score) - min(il$score) <= 1e-12 * max(abs(il$score)),
                pass_fail = il$pass_fail,
                n_wilson = if (il$pass_fail && !clustered && all(il$k == 1L)) n)
  list(estimate = est, se = se, conf_low = est - half, conf_high = est + half,
       n_items = n, n_responses = nrow(d), n_clusters = v$n_clusters, df = v$df,
       level = level, clustered = clustered, model = unique(d$model),
       v_plain = stats::var(il$score) / n, items = il)
}

#' @export
print.evaluatellm_score <- function(x, ...) {
  cat("\nScore: ", x$model, "\n\n", sep = "")
  cat("  Estimate    ", fmt(x$estimate), "\n", sep = "")
  cat("  Std. error  ", fmt(x$se), "\n", sep = "")
  cat("  ", formatC(paste0(format(100 * x$level), "% CI"), width = -10), "  ",
      fmt_ci(x$conf_low, x$conf_high), "\n", sep = "")
  cat("\n  Questions   ", x$n_items, sep = "")
  if (x$n_responses > x$n_items) cat(" (", x$n_responses, " responses)", sep = "")
  cat("\n")
  if (x$clustered) {
    cat("  Clusters    ", x$n_clusters, "\n", sep = "")
    if (is.finite(x$design_effect)) {
      cat("  The standard error is ", fmt(sqrt(x$design_effect), 2),
          " times what it would be without clusters.\n", sep = "")
    }
  }
  cat("  t distribution on ", fmt_df(x$df), " degrees of freedom\n\n", sep = "")
  invisible(x)
}
