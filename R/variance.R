#' A Sharper Score, with Help from a Model Whose Score Is Known
#'
#' Suppose you can only afford to run a new model on some of the questions in a
#' large benchmark, but an older model has been run on all of them. If the older
#' model does better than usual on your questions, they are probably easy ones, and
#' the new model's score can be adjusted to match.
#'
#' `estimate = mean(new) - theta * (mean(reference) - mu_reference)`
#'
#' `theta` is estimated as `cov(new, reference) / var(reference)`. The result is
#' then the prediction of a regression of the new model's scores on the reference
#' model's, read off at `mu_reference`, as `predict(lm(new ~ reference),
#' interval = "confidence")` gives. The variance falls by about the square of the
#' correlation between the two models' scores: 25% at a correlation of 0.5 and 64%
#' at 0.8. With a cluster column, the standard error allows for the clusters, as
#' in [ev_cluster()].
#'
#' `mu_reference` has to come from outside your data, such as the reference
#' model's published score on the full benchmark. Its mean on your own questions
#' would adjust nothing. It must be the score on the same questions your sample
#' was drawn from: if it is wrong by some amount, the estimate is wrong by
#' `theta` times that.
#'
#' @section How far to trust the interval:
#' For pass or fail scores the 95% interval held the truth 94 to 97% of the time
#' with 10 to 200 questions, and 93 to 98% with 5 to 40 clusters, even or not.
#'
#' @inheritParams ev_score
#' @param data The result of [as_eval()], with both models in it.
#' @param model The model to score. Only questions that both models answered are
#'   used. The rest are left out with a warning.
#' @param reference The model whose score on the full benchmark is known.
#' @param mu_reference That score, on the same scale as the data: 0.63, not 63, for
#'   pass or fail scores.
#' @param theta A fixed value to use instead of the estimate. The estimate is
#'   unbiased for any fixed value.
#'
#' @return An `evaluatellm_vr` object: a list with `estimate`, `se`, `conf_low`,
#'   `conf_high`, `estimate_raw` and `se_raw` (without the adjustment), `theta`,
#'   `theta_estimated`, `correlation`, `mu_reference`, `mean_reference`,
#'   `variance_reduction` (the old variance over the new), `effective_n` (how many
#'   questions would do as well without the adjustment), `n_items`, `n_clusters`,
#'   `df`, `level`, `model` and `reference`.
#'
#' @examples
#' # Simulated: the reference model is known to score 0.63 on the full benchmark
#' set.seed(8)
#' hard <- rnorm(200)
#' d <- data.frame(
#'   q = rep(1:200, 2),
#'   m = rep(c("new", "ref"), each = 200),
#'   correct = rbinom(400, 1, plogis(rep(c(1.0, 0.6), each = 200) - rep(hard, 2)))
#' )
#' e <- as_eval(d, score = correct, item = q, model = m)
#' ev_variance_reduction(e, model = "new", reference = "ref", mu_reference = 0.63)
#'
#' @family scores
#' @export
ev_variance_reduction <- function(data, model = NULL, reference = NULL,
                                  mu_reference = NULL, theta = NULL,
                                  level = 0.95, ...) {
  x <- as_eval(data, ...)
  level <- validate_level(level)
  if (length(reference) != 1L) {
    cli_abort("{.arg reference} must name one model: the one whose score is known.")
  }
  if (!is_number(mu_reference)) {
    cli_abort(c(
      "{.arg mu_reference} must be a single number: the reference model's score on the full benchmark.",
      i = "It has to come from outside these data. Their own mean would adjust nothing."
    ))
  }
  if (!is.null(theta) && !is_number(theta)) cli_abort("{.arg theta} must be a single number.")
  if (is.null(model)) {
    model <- setdiff(unique(x$model), reference)
    if (length(model) != 1L) {
      cli_abort(c(
        "Say which model to score in {.arg model}.",
        i = "Models: {.val {unique(x$model)}}."
      ))
    }
  }
  if (identical(model, reference)) {
    cli_abort("{.arg model} and {.arg reference} must be different models.")
  }

  a <- item_level(one_model(x, model))
  both <- shared_items(a, item_level(one_model(x, reference, "reference")), 3L)
  y <- both$a
  z <- both$b
  n <- length(y)
  vz <- stats::var(z)
  if (vz <= 0) {
    cli_abort("The reference model scored the same on every question, so it says nothing about which are hard.")
  }
  # A mean outside the sample's range can happen by chance, a percentage cannot
  room <- if (all(z >= 0 & z <= 1)) c(0, 1) else range(z) + c(-1, 1) * diff(range(z))
  if (mu_reference < room[1] || mu_reference > room[2]) {
    cli_abort(c(
      "{.arg mu_reference} is {mu_reference}, but the reference model's scores run from {signif(min(z), 3)} to {signif(max(z), 3)}.",
      i = "Give its known mean on the same scale as the scores."
    ))
  }

  th <- theta %||% (stats::cov(y, z) / vz)
  adj <- y - th * z
  est <- mean(adj) + th * mu_reference
  v <- mean_var(adj, both$cluster)
  df <- v$df
  if (is.null(theta)) {
    # Estimating theta costs a degree of freedom and adds its own error, which
    # makes this the variance of a regression prediction at mu_reference
    if (!is.null(both$cluster) && v$n_clusters < 3L) {
      cli_abort("Need at least 3 clusters to estimate {.arg theta}, found {v$n_clusters}.")
    }
    v$var <- v$var * (n - 1) / (n - 2) * (1 + n * (mean(z) - mu_reference)^2 / ((n - 1) * vz))
    df <- max(v$df - 1, 1)
  }
  se <- drop_rounding(sqrt(v$var), c(y, z))
  se_raw <- sqrt(mean_var(y, both$cluster)$var)
  half <- stats::qt((1 + level) / 2, df) * se
  warn_interval(est, se, half, level, what = "adjusted score",
                same = is.null(both$cluster), pass_fail = a$pass_fail)
  gain <- if (se > 0) (se_raw / se)^2 else NA_real_

  new_ev_result(list(
    estimate           = est,
    se                 = se,
    conf_low           = est - half,
    conf_high          = est + half,
    estimate_raw       = mean(y),
    se_raw             = se_raw,
    theta              = th,
    theta_estimated    = is.null(theta),
    correlation        = correlation(y, z),
    mu_reference       = mu_reference,
    mean_reference     = mean(z),
    variance_reduction = gain,
    effective_n        = n * gain,
    n_items            = n,
    n_clusters         = v$n_clusters,
    df                 = df,
    level              = level,
    model              = model,
    reference          = reference
  ), "evaluatellm_vr")
}

#' @export
print.evaluatellm_vr <- function(x, ...) {
  cat("\nAdjusted score: ", x$model, "\n\n", sep = "")
  cat("  Adjusted     ", fmt(x$estimate), "  ", format(100 * x$level), "% CI ",
      fmt_ci(x$conf_low, x$conf_high), "\n", sep = "")
  cat("  Unadjusted   ", fmt(x$estimate_raw), "\n", sep = "")
  cat("  Std. error   ", fmt(x$se), "  (unadjusted: ", fmt(x$se_raw), ")\n", sep = "")
  cat("\n  ", x$reference, " scored ", fmt(x$mean_reference), " on these ", x$n_items,
      " questions and ", fmt(x$mu_reference), " on the full benchmark.\n", sep = "")
  cat("  Theta ", fmt(x$theta, 2), if (x$theta_estimated) " (estimated)" else " (fixed)",
      ", correlation ", if (is.finite(x$correlation)) fmt(x$correlation, 2) else "none", "\n", sep = "")
  if (is.finite(x$effective_n)) {
    cat("  This is as precise as ", round(x$effective_n), " questions without the adjustment.\n", sep = "")
  }
  cat("\n")
  invisible(x)
}
