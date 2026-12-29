#' How Much Clusters Widen the Margin of Error
#'
#' Questions often come in groups: several about one passage, or many versions of
#' one prompt. If a passage is hard, all its questions are, so ten questions on
#' one passage say less than ten questions on ten passages. This gives a model's
#' score with a standard error that allows for that, beside the one that ignores
#' it.
#'
#' `design_effect` is the ratio of the two variances. With 8 questions to a
#' passage and a correlation of 0.3 between questions on the same passage, it is
#' about `1 + 7 * 0.3 = 3.1`, so the interval should be 1.8 times as wide.
#'
#' The standard error adds up the deviations from the mean within each cluster,
#' as in Miller (2024, equation 4). That formula suits many clusters of similar
#' size. This one also corrects for few clusters and for uneven ones, with the
#' "CR2" variance and the Satterthwaite degrees of freedom described by
#' Pustejovsky and Tipton (2018). It gives the same answer as the clubSandwich
#' package, which goes with that paper. When clusters are the same size, the
#' degrees of freedom are the number of clusters less one.
#'
#' @section How far to trust the interval:
#' In simulations of pass or fail scores with 5, 10, 20 and 40 clusters and a pass
#' rate of about 0.6, the 95% interval held the truth 93 to 96% of the time. That is
#' with 8 questions in each cluster, with very uneven clusters, and with half of the
#' questions in one cluster. Without the correction for uneven clusters, the last
#' figure fell to about 90% with 5 clusters and 70% with 40.
#'
#' Pass rates near 0 or 1 need more clusters. At a rate of 0.9, with 8 questions in
#' each cluster and a correlation of 0.3, the interval held the truth about 90% of the
#' time with 20 clusters, 92% with 40 and 94% with 100.
#'
#' @inheritParams ev_score
#' @param data The result of [as_eval()], with a cluster column.
#'
#' @return An `evaluatellm_cluster` object: a list with `estimate`, `se`,
#'   `se_naive` (without clusters), `conf_low`, `conf_high`, `design_effect`,
#'   `icc` (see [ev_icc()]), `n_items`, `n_clusters`, `mean_cluster_size`, `df`,
#'   `level` and `model`.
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
#' @examples
#' # Simulated: 40 passages that differ in difficulty, 10 questions on each
#' set.seed(2)
#' passage <- rep(1:40, each = 10)
#' d <- data.frame(q = 1:400, passage = passage,
#'                 correct = rbinom(400, 1, plogis(0.9 + rnorm(40)[passage])))
#' ev_cluster(as_eval(d, score = correct, item = q, cluster = passage))
#'
#' @family scores
#' @export
ev_cluster <- function(data, model = NULL, level = 0.95, ...) {
  x <- as_eval(data, ...)
  level <- validate_level(level)
  need_cluster(x)
  s <- score_stats(one_model(x, model), level)
  s$se_naive <- sqrt(s$v_plain)
  s$design_effect <- if (s$v_plain > 0) s$se^2 / s$v_plain else NA_real_
  s$icc <- icc_oneway(s$items$score, s$items$cluster)
  s$mean_cluster_size <- s$n_items / s$n_clusters
  new_ev_result(s[c("estimate", "se", "se_naive", "conf_low", "conf_high",
                    "design_effect", "icc", "n_items", "n_clusters",
                    "mean_cluster_size", "df", "level", "model")],
                "evaluatellm_cluster")
}

need_cluster <- function(x) {
  if (is.null(x$cluster)) {
    cli_abort(c(
      "{.arg data} has no cluster column.",
      i = "Name it with {.code as_eval(data, cluster = <column>)}."
    ))
  }
}

#' How Alike Questions in One Cluster Are
#'
#' The correlation between scores on two questions from the same cluster: 0 if
#' clusters make no difference, 1 if every question in a cluster gets the same
#' score. [ev_power()] needs it to plan an evaluation whose questions come in
#' groups.
#'
#' It compares the spread between clusters (`MSB`) with the spread within them
#' (`MSW`): `(MSB - MSW) / (MSB + (m - 1) * MSW)`, where `m` is the average cluster
#' size, corrected for clusters of different sizes. A value below zero is reported
#' as zero.
#'
#' It is a rough figure when there are few clusters. With 8 questions in each and
#' a true value of 0.2, half of the estimates fell between 0.11 and 0.27 with 10
#' clusters, and between 0.16 and 0.23 with 50.
#'
#' @inheritParams ev_cluster
#'
#' @return A number between 0 and 1. Its attribute `raw` holds the figure before
#'   values below zero were set to zero.
#'
#' @examples
#' # Simulated: 30 passages that differ in difficulty, 10 questions on each
#' set.seed(3)
#' passage <- rep(1:30, each = 10)
#' d <- data.frame(q = 1:300, passage = passage,
#'                 correct = rbinom(300, 1, plogis(0.5 + rnorm(30)[passage])))
#' ev_icc(as_eval(d, score = correct, item = q, cluster = passage))
#'
#' @family scores
#' @export
ev_icc <- function(data, model = NULL, ...) {
  x <- as_eval(data, ...)
  need_cluster(x)
  il <- item_level(one_model(x, model))
  G <- length(unique(il$cluster))
  if (G < 2L) cli_abort("Need at least 2 clusters, found {G}.")
  if (G == length(il$score)) {
    cli_abort("Every cluster has a single question, so there is nothing to compare within a cluster.")
  }
  icc <- icc_oneway(il$score, il$cluster)
  if (is.na(icc)) cli_abort("Every score is the same, so there is no correlation to work out.")
  icc
}

# One-way analysis of variance, for clusters of any size: the variance of one score
# (`total`) and the share of it that questions in a cluster have in common (`raw`)
one_way <- function(score, cluster) {
  id <- match(cluster, unique(cluster))
  m <- tabulate(id)
  G <- length(m)
  n <- length(score)
  if (G < 2L || n <= G) return(list(total = NA_real_, raw = NA_real_))
  means <- as.numeric(rowsum(score, id)) / m
  msb <- sum(m * (means - mean(score))^2) / (G - 1)
  msw <- sum((score - means[id])^2) / (n - G)
  m0 <- (n - sum(m^2) / n) / (G - 1)
  denom <- msb + (m0 - 1) * msw
  list(total = denom / m0,
       raw = if (denom > 1e-24 * max(abs(score))^2) (msb - msw) / denom else NA_real_)
}

icc_oneway <- function(score, cluster) {
  raw <- one_way(score, cluster)$raw
  structure(min(max(raw, 0), 1), raw = raw)
}

#' @export
print.evaluatellm_cluster <- function(x, ...) {
  cat("\nScore allowing for clusters: ", x$model, "\n\n", sep = "")
  cat("  Estimate       ", fmt(x$estimate), "\n", sep = "")
  cat("  Std. error     ", fmt(x$se), "  (ignoring clusters: ", fmt(x$se_naive), ")\n", sep = "")
  cat("  ", formatC(paste0(format(100 * x$level), "% CI"), width = -13), "  ",
      fmt_ci(x$conf_low, x$conf_high), "\n", sep = "")
  cat("\n  Questions      ", x$n_items, "\n", sep = "")
  cat("  Clusters       ", x$n_clusters, " (", fmt(x$mean_cluster_size, 1),
      " questions each on average)\n", sep = "")
  if (is.finite(x$design_effect)) {
    cat("  Design effect  ", fmt(x$design_effect, 2), "  (the interval is ",
        fmt(sqrt(x$design_effect), 2), " times as wide)\n", sep = "")
  }
  if (is.finite(x$icc)) cat("  Correlation within clusters  ", fmt(x$icc, 2), "\n", sep = "")
  cat("  t distribution on ", fmt_df(x$df), " degrees of freedom\n\n", sep = "")
  invisible(x)
}
