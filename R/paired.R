#' Is One Model Better, on the Same Questions?
#'
#' Compares two models that answered the same questions. This is the comparison to
#' use whenever you can.
#'
#' It works with the difference between the two scores on each question. That takes
#' out how hard the question is, which both models face, so the margin of error is
#' usually smaller than for two separate sets of questions (Miller 2024, equations
#' 7 and 8). `variance_reduction` says by how much: the variance of an unpaired
#' comparison over the variance of this one.
#'
#' Without clusters the result is that of a paired t test, as in
#' `t.test(a, b, paired = TRUE)`. With a cluster column, the standard error and
#' the degrees of freedom allow for the clusters, as in [ev_cluster()].
#'
#' @section How far to trust it:
#' For pass or fail scores with no true difference, the test finds one at most
#' 5.4% of the time at the 5% level. That is for 20 to 200 questions, and models
#' that disagree on up to half of them. With clusters, see [ev_cluster()].
#'
#' @inheritParams ev_score
#' @param data The result of [as_eval()] with both models in it, or a data frame
#'   with its columns named here and in `...`.
#' @param model_a,model_b The two models. The difference is `model_a` less
#'   `model_b`. When the data hold only two, you can leave out one or both.
#' @param model Column that identifies the model, when `data` is a plain data
#'   frame. Leave it out after [as_eval()].
#'
#' @return An `evaluatellm_paired` object: a list with `estimate`, `se`,
#'   `se_unpaired`, `conf_low`, `conf_high`, `statistic`, `p_value`,
#'   `correlation`, `variance_reduction`, `mean_a`, `mean_b`, `model_a`,
#'   `model_b`, `n_items`, `n_clusters`, `clustered`, `df` and `level`. Three more are
#'   for planning with [ev_power()]: `sd_diff`, the standard deviation of the
#'   difference on one question, and with clusters `icc`, how alike the differences are
#'   within one, and `cluster_sizes`, the number of questions in each.
#'
#' @references
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' @examples
#' # Simulated: two models face the same 500 questions, some harder than others
#' set.seed(6)
#' hard <- rnorm(500)
#' d <- data.frame(
#'   q = rep(1:500, 2),
#'   m = rep(c("new", "old"), each = 500),
#'   correct = rbinom(1000, 1, plogis(rep(c(0.9, 0.7), each = 500) - rep(hard, 2)))
#' )
#' ev_paired(as_eval(d, score = correct, item = q, model = m), "new", "old")
#'
#' @family comparisons
#' @export
ev_paired <- function(data, model_a = NULL, model_b = NULL, level = 0.95,
                      cluster = TRUE, model = NULL, ...) {
  x <- eval(bquote(as_eval(data, model = .(substitute(model)), ...)))
  level <- validate_level(level)
  cluster <- validate_cluster_switch(cluster)
  pair <- two_models(unique(x$model), model_a, model_b)
  a <- item_level(one_model(x, pair[[1L]], "model_a"))
  b <- item_level(one_model(x, pair[[2L]], "model_b"))
  both <- shared_items(a, b, 2L, "For two different sets of questions, use {.fn ev_unpaired}.")

  dif <- both$a - both$b
  cl <- if (cluster) both$cluster
  v <- mean_var(dif, cl)
  est <- mean(dif)
  se <- drop_rounding(sqrt(v$var), c(both$a, both$b))
  se_unpaired <- sqrt(mean_var(both$a, cl)$var + mean_var(both$b, cl)$var)
  half <- stats::qt((1 + level) / 2, v$df) * se
  warn_interval(est, se, half, level, what = "difference",
                same = max(dif) - min(dif) <= 1e-12 * max(abs(c(both$a, both$b))))
  tstat <- if (se > 0) est / se else NA_real_
  parts <- if (is.null(cl)) list(total = NA, raw = NA) else one_way(dif, cl)

  new_ev_result(list(
    estimate           = est,
    se                 = se,
    se_unpaired        = se_unpaired,
    conf_low           = est - half,
    conf_high          = est + half,
    statistic          = tstat,
    p_value            = p_from_t(tstat, v$df),
    correlation        = correlation(both$a, both$b),
    variance_reduction = if (se > 0) (se_unpaired / se)^2 else NA_real_,
    mean_a             = mean(both$a),
    mean_b             = mean(both$b),
    model_a            = pair[[1L]],
    model_b            = pair[[2L]],
    n_items            = length(dif),
    n_clusters         = v$n_clusters,
    clustered          = !is.null(cl),
    sd_diff            = drop_rounding(sqrt(if (is.na(parts$raw)) stats::var(dif) else parts$total),
                                       c(both$a, both$b)),
    icc                = if (is.na(parts$raw)) NA_real_ else max(parts$raw, 0),
    cluster_sizes      = if (is.null(cl)) NA_integer_ else tabulate(match(cl, unique(cl))),
    df                 = v$df,
    level              = level
  ), "evaluatellm_paired")
}

# NA when one side never varies
correlation <- function(a, b) {
  if (stats::sd(a) > 0 && stats::sd(b) > 0) stats::cor(a, b) else NA_real_
}

#' Is One Model Better, on Different Questions?
#'
#' Compares two models that answered different questions. If they answered the same
#' ones, use [ev_paired()]: it is more precise.
#'
#' Without clusters the result is that of Welch's t test, as in `t.test(a, b)`,
#' which does not assume that the two sets of scores are equally spread. With a
#' cluster column, each model's variance allows for its clusters, as in
#' [ev_cluster()]. The clusters of the two models are taken as separate. If both
#' sets of questions share passages, the interval is wider than it needs to be.
#'
#' @section How far to trust it:
#' With as many questions for each model, and at least 35, a test at the 5% level
#' finds a difference in pass rates that is not there at most 6% of the time. With 25
#' each it can be 6.5%, and with 8 each 7.7%. Take care when one model
#' has far fewer questions and pass rates are high. With 500 and 50 questions it
#' is 8% at a pass rate of 0.90 and 9% at 0.95. With 200 and 20 it is 13% and
#' 36%. With 6 or 20 clusters for each model it was 4 to 7%, the highest when one
#' cluster held half of each model's questions.
#'
#' @inheritParams ev_paired
#'
#' @return An `evaluatellm_unpaired` object: a list with `estimate`, `se`,
#'   `conf_low`, `conf_high`, `statistic`, `p_value`, `mean_a`, `mean_b`,
#'   `model_a`, `model_b`, `n_a`, `n_b`, `clustered`, `df` and `level`.
#'
#' @references
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' @examples
#' # Simulated: 300 questions for each model
#' set.seed(7)
#' d <- data.frame(
#'   q = 1:600,
#'   m = rep(c("a", "b"), each = 300),
#'   correct = rbinom(600, 1, rep(c(0.72, 0.65), each = 300))
#' )
#' ev_unpaired(as_eval(d, score = correct, item = q, model = m), "a", "b")
#'
#' @family comparisons
#' @export
ev_unpaired <- function(data, model_a = NULL, model_b = NULL, level = 0.95,
                        model = NULL, ...) {
  x <- eval(bquote(as_eval(data, model = .(substitute(model)), ...)))
  level <- validate_level(level)
  pair <- two_models(unique(x$model), model_a, model_b)
  a <- item_level(one_model(x, pair[[1L]], "model_a"))
  b <- item_level(one_model(x, pair[[2L]], "model_b"))
  if (min(length(a$score), length(b$score)) < 2L) {
    cli_abort("Each model needs at least 2 questions.")
  }

  va <- mean_var(a$score, a$cluster)
  vb <- mean_var(b$score, b$cluster)
  est <- mean(a$score) - mean(b$score)
  se <- drop_rounding(sqrt(va$var + vb$var), c(a$score, b$score))
  # Welch-Satterthwaite degrees of freedom
  df <- if (se > 0) {
    (va$var + vb$var)^2 / (va$var^2 / va$df + vb$var^2 / vb$df)
  } else NA_real_
  half <- if (se > 0) stats::qt((1 + level) / 2, df) * se else 0
  warn_interval(est, se, half, level, what = "score within each model",
                same = is.null(a$cluster))
  tstat <- if (se > 0) est / se else NA_real_

  new_ev_result(list(
    estimate  = est,
    se        = se,
    conf_low  = est - half,
    conf_high = est + half,
    statistic = tstat,
    p_value   = p_from_t(tstat, df),
    mean_a    = mean(a$score),
    mean_b    = mean(b$score),
    model_a   = pair[[1L]],
    model_b   = pair[[2L]],
    n_a       = length(a$score),
    n_b       = length(b$score),
    clustered = !is.null(a$cluster),
    df        = df,
    level     = level
  ), "evaluatellm_unpaired")
}

#' @export
print.evaluatellm_paired <- function(x, ...) {
  print_pair(x, "Same questions", paste0("  Questions    ", x$n_items, if (x$clustered) {
    paste0(" in ", x$n_clusters, " clusters")
  }))
  if (is.finite(x$variance_reduction)) {
    cat("  Correlation  ", if (is.finite(x$correlation)) fmt(x$correlation, 2) else "none",
        "\n  On different questions the standard error would be ", fmt(x$se_unpaired),
        "\n", sep = "")
  }
  cat("\n")
  invisible(x)
}

#' @export
print.evaluatellm_unpaired <- function(x, ...) {
  print_pair(x, "Different questions", paste0("  Questions    ", x$n_a, " and ", x$n_b))
  cat("\n  If both models saw the same questions, use ev_paired().\n\n")
  invisible(x)
}

print_pair <- function(x, title, questions) {
  w <- max(nchar(c(x$model_a, x$model_b, "Difference")))
  row <- function(name) formatC(name, width = -w)
  cat("\n", title, ": ", x$model_a, " against ", x$model_b, "\n\n", sep = "")
  cat("  ", row(x$model_a), "  ", formatC(fmt(x$mean_a), width = 7), "\n", sep = "")
  cat("  ", row(x$model_b), "  ", formatC(fmt(x$mean_b), width = 7), "\n", sep = "")
  cat("  ", row("Difference"), "  ", formatC(fmt(x$estimate), width = 7), "  ",
      format(100 * x$level), "% CI ", fmt_ci(x$conf_low, x$conf_high),
      p_note(x$p_value), "\n", sep = "")
  cat("\n  Std. error   ", fmt(x$se), sep = "")
  if (x$clustered) cat("  (allowing for clusters)")
  if (is.finite(x$df)) cat("\n  t = ", fmt(x$statistic, 2), " on ", fmt_df(x$df), " degrees of freedom", sep = "")
  cat("\n", questions, "\n", sep = "")
}
