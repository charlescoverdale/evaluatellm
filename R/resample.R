#' Would Asking Each Question More Often Help?
#'
#' Models do not always give the same answer twice. When you have several responses
#' to each question, this splits the spread of the scores in two: real differences
#' between questions, and luck in the responses. It then shows what the standard
#' error would be with more or fewer responses to each question.
#'
#' More responses only reduce the luck. There is a floor that no number of
#' responses can beat, and going below it takes more questions (Miller 2024,
#' section 3.1).
#'
#' The variance of the mean over `n` questions with `k` responses each is
#' `(var_between + var_within / k) / n`. `var_within` is the average variance of
#' responses to one question. `var_between` is what is left of the variance of the
#' question means once `var_within / k` is taken out, or zero if that is negative.
#' A question with one response shows no spread of its own, so it is given the
#' average of the others. With a cluster column, the standard errors allow for the
#' clusters, as in [ev_cluster()].
#'
#' @inheritParams ev_score
#' @param data The result of [as_eval()], with several responses to at least some
#'   questions, or a data frame with its columns named in `...`.
#' @param k_grid Numbers of responses to each question to work out the standard
#'   error for. `Inf` gives the floor.
#'
#' @return An `evaluatellm_resample` object: a list with `estimate`, `se`,
#'   `se_floor`, `conf_low`, `conf_high`, `var_between`, `var_between_raw` (before
#'   a negative value is set to zero), `var_within`,
#'   `share_within` (the share of the variance of the mean that is luck),
#'   `n_items`, `n_responses`, `n_clusters`, `k_mean`, `projection` (a data frame
#'   with `k`, `se` and `responses`), `df`, `level` and `model`.
#'
#' @references
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' @examples
#' # Simulated: 150 questions, some harder than others, 8 responses to each
#' set.seed(4)
#' chance <- plogis(rnorm(150, 0.8, 1.1))
#' d <- data.frame(q = rep(1:150, each = 8),
#'                 correct = rbinom(1200, 1, rep(chance, each = 8)))
#' ev_resample(as_eval(d, score = correct, item = q))
#'
#' @family planning
#' @export
ev_resample <- function(data, model = NULL, level = 0.95,
                        k_grid = c(1, 2, 4, 8, 16, Inf), ...) {
  x <- as_eval(data, ...)
  level <- validate_level(level)
  if (!is.numeric(k_grid) || !length(k_grid) || anyNA(k_grid) || any(k_grid < 1)) {
    cli_abort("{.arg k_grid} must hold numbers of at least 1.")
  }
  d <- one_model(x, model)
  k <- item_level(d)$k
  if (all(k < 2L)) {
    cli_abort(c(
      "Every question has a single response, so luck cannot be told from difficulty.",
      i = "Use {.fn ev_score}, or ask each question at least twice."
    ))
  }
  s <- score_stats(d, level)
  n <- s$n_items

  id <- match(as.character(d$item), s$items$item)
  within <- as.numeric(rowsum((d$score - s$items$score[id])^2, id)) / (k - 1)
  var_within <- mean(within[k > 1])
  within[k == 1] <- var_within
  luck <- mean(within / k)
  between <- stats::var(s$items$score) - luck

  floor2 <- max(s$se^2 - luck / n, 0)
  se_at <- sqrt(floor2 + ifelse(is.finite(k_grid), var_within / k_grid, 0) / n)

  new_ev_result(list(
    estimate     = s$estimate,
    se           = s$se,
    se_floor     = sqrt(floor2),
    conf_low     = s$conf_low,
    conf_high    = s$conf_high,
    var_between  = max(between, 0),
    var_between_raw = between,
    var_within   = var_within,
    share_within = if (s$se > 0) min(luck / n / s$se^2, 1) else NA_real_,
    n_items      = n,
    n_responses  = s$n_responses,
    n_clusters   = s$n_clusters,
    k_mean       = mean(k),
    projection   = data.frame(k = k_grid, se = se_at,
                              responses = ifelse(is.finite(k_grid), n * k_grid, NA_real_)),
    df           = s$df,
    level        = level,
    model        = s$model
  ), "evaluatellm_resample")
}

#' @export
print.evaluatellm_resample <- function(x, ...) {
  cat("\nRepeated responses: ", x$model, "\n\n", sep = "")
  cat("  Estimate    ", fmt(x$estimate), "  ", format(100 * x$level), "% CI ",
      fmt_ci(x$conf_low, x$conf_high), "\n", sep = "")
  cat("  Std. error  ", fmt(x$se), "\n", sep = "")
  cat("  Questions   ", x$n_items, ", with ", fmt(x$k_mean, 1), " responses each on average\n", sep = "")
  if (is.finite(x$share_within)) {
    cat("  Luck in the responses is ", round(100 * x$share_within),
        "% of the variance of the score.\n", sep = "")
  }
  cat("\n  Responses to each question    Std. error\n")
  p <- x$projection
  for (i in seq_len(nrow(p))) {
    cat("  ", formatC(if (is.finite(p$k[i])) format(p$k[i]) else "any number", width = 26),
        "    ", fmt(p$se[i]), "\n", sep = "")
  }
  cat("\n  Only more questions can take it below ", fmt(x$se_floor), ".\n\n", sep = "")
  invisible(x)
}
