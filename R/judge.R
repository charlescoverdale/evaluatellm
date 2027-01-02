#' Correct a Model Judge with a Few Human Labels
#'
#' Marking answers with another model is cheap, but the judge may be too generous
#' or too harsh, and marking more answers does not make that go away. Marking by
#' hand is right but slow. This combines the two: the judge's average over
#' everything, corrected by its average error on the answers that people also
#' marked.
#'
#' `estimate = lambda * mean(judge, unlabelled) + mean(gold - lambda * judge, labelled)`
#'
#' With `lambda = 1` this is prediction-powered inference (Angelopoulos and others
#' 2023). `lambda` says how much weight the judge gets. Choosing it from the data,
#' to make the variance as small as possible, is PPI++ (Angelopoulos, Duchi and
#' Zrnic 2026: example 6.1 in the version on arXiv, 2311.01453). The estimate is
#' unbiased for any fixed `lambda`, so
#' nothing is assumed about how good the judge is. A useless judge gets a `lambda`
#' near zero. Then the result is close to the human labels alone, with a variance
#' about 6% larger at 20 labels and 2% at 50.
#'
#' Two details differ from the papers. They use the normal distribution, which
#' gives intervals that are too narrow with few labels. This uses the t
#' distribution on the number of labels less two, or less one if you fix `lambda`.
#' And PPI++ measures the spread of the judge's scores on all the answers, where
#' this uses the labelled ones, as a regression does.
#'
#' @section How far to trust the interval:
#' **Labels must be a random sample.** If people marked the answers that looked
#' hard, the result is wrong. The function warns when the judge's scores on
#' labelled and unlabelled answers are too different to be chance, but it cannot
#' see every way of choosing.
#'
#' **You need to see the judge make mistakes.** Suppose the judge never fails a
#' right answer but passes 5% of wrong ones, and the true pass rate is 0.6. With
#' 20 labels, people will often see no mistake at all. If the judge marked 3,000
#' answers, the 95% interval held the truth only 62% of the time. It was 78% with
#' 50 labels, 91% with 100 and 94% with 200. **More answers make this worse:** the
#' interval gets narrower, but not better. With 100,000 answers the four figures
#' were 33%, 63%, 86% and 91%. A judge that errs both ways, but seldom, has the same
#' problem: with one that passes 90% of right answers and 5% of wrong ones it was 79%
#' with 20 labels and 93% with 50, and with 98% and 10% it was 69% and 89%. With a judge
#' that is wrong about a fifth of the answers it was 93 to 94% from 20 labels up. As a
#' rough guide, five disagreements give about 90%, and ten give 93%. The function warns when people disagreed with the judge on
#' fewer than five labels, or gave fewer than five fails (or fewer than five passes). If
#' the labels are pass or fail and the judge's marks are not, such as 1 to 5 or a
#' probability, it first cuts the marks in two where they agree best with the labels. If
#' neither is pass or fail there is no such warning.
#'
#' **Pass rates near 0 or 1 need more labels.** At a true rate of 0.9, with a judge
#' that passes 90% of right answers and 15% of wrong ones, the interval held the truth
#' 75% of the time with 20 labels, 89% with 50, 92% with 100 and 94% with 200. A better
#' judge makes few mistakes for people to see. With one that passes 95% and 10%, it was
#' 60%, 84%, 92% and 94%.
#'
#' **Answers are taken as independent.** If they come in groups, such as several
#' about one passage, the interval is too narrow. With 100 groups of 10 and 20
#' groups marked, it held the truth 81% of the time. For groups of equal size,
#' mark whole groups and give the function each group's average, in both `judge`
#' and `gold`: that brought it to 95%.
#'
#' @param judge The judge's score for every answer: numbers, or `TRUE` and `FALSE`.
#' @param gold The human score for the same answers, in the same order, with `NA`
#'   where nobody marked it.
#' @param lambda A fixed weight for the judge. Left out, it is estimated. `1` gives
#'   the 2023 estimator and `0` the human labels alone. It can be above 1, for a
#'   judge that uses only part of the scale, or below 0, for one that runs against
#'   the human labels.
#' @param level Confidence level.
#'
#' @return An `evaluatellm_debias` object: a list with `estimate`, `se`,
#'   `conf_low`, `conf_high`, `lambda`, `lambda_estimated`, `estimate_classical`
#'   and `se_classical` (human labels alone), `estimate_judge` (judge alone),
#'   `judge_bias` (its average error on the labelled answers), `effective_n` (how
#'   many human labels alone would do as well), `precision_gain`, `n_total`,
#'   `n_labelled`, `n_unlabelled`, `correlation`, `sd_gold`, `sd_judge`, `df` and
#'   `level`.
#'
#' @references
#' Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I. and Zrnic, T.
#' (2023). Prediction-powered inference. \emph{Science}, 382(6671), 669-674.
#' \doi{10.1126/science.adi6000}
#'
#' Angelopoulos, A. N., Duchi, J. C. and Zrnic, T. (2026). PPI++: Efficient
#' prediction-powered inference. \emph{The Annals of Applied Statistics}, 20(3),
#' 2235-2252. \doi{10.1214/26-AOAS2215}
#'
#' @examples
#' # Simulated: a judge that passes 30% of wrong answers and fails 5% of right ones
#' set.seed(11)
#' truth <- rbinom(5000, 1, 0.62)
#' judge <- rbinom(5000, 1, ifelse(truth == 1, 0.95, 0.30))
#'
#' # People mark a random 250 of the 5,000
#' gold <- rep(NA, 5000)
#' marked <- sample(5000, 250)
#' gold[marked] <- truth[marked]
#'
#' ev_judge_debias(judge, gold)
#'
#' @family judge functions
#' @export
ev_judge_debias <- function(judge, gold, lambda = NULL, level = 0.95) {
  level <- validate_level(level)
  judge <- validate_scores(judge, "judge")
  if (is.logical(gold)) gold <- as.numeric(gold)
  if (!is.numeric(gold)) {
    cli_abort("{.arg gold} must be numeric or logical, with {.code NA} where there is no human label.")
  }
  if (length(judge) != length(gold)) {
    cli_abort("{.arg judge} has {length(judge)} value{?s} and {.arg gold} has {length(gold)}. They must match, answer by answer.")
  }
  if (any(is.infinite(gold))) cli_abort("{.arg gold} has infinite values.")
  if (!is.null(lambda) && !is_number(lambda)) cli_abort("{.arg lambda} must be a single number.")

  lab <- !is.na(gold)
  n <- sum(lab)
  nu <- sum(!lab)
  if (n < 3L) cli_abort("{.arg gold} has {n} human label{?s}, and at least 3 are needed.")
  y <- gold[lab]
  fl <- judge[lab]
  fu <- judge[!lab]
  var_f <- stats::var(fl)

  tuned <- is.null(lambda) && nu > 0L
  if (nu == 0L) {
    cli_warn("Every answer has a human label, so the judge adds nothing. This is the mean of the human labels.")
    lam <- 0
  } else if (tuned) {
    lam <- if (var_f > 0) stats::cov(y, fl) * nu / (var_f * (n + nu)) else 0
  } else {
    lam <- lambda
    # The spread of the judge's scores on unlabelled answers counts in full
    if (lam != 0 && nu == 1L) {
      cli_abort(c(
        "Only one answer has no human label, so the margin of error cannot be worked out with a {.arg lambda} of your own.",
        i = "Leave {.arg lambda} out."
      ))
    }
    if (lam != 0 && nu < 10L) {
      cli_warn(c(
        "Only {nu} answers have no human label. With a {.arg lambda} of your own the interval can be far too narrow.",
        i = "Leave {.arg lambda} out, which gives the judge little weight here."
      ))
    }
  }

  # Estimating lambda uses up one more degree of freedom of the labelled sample
  df <- if (tuned) n - 2 else n - 1
  resid <- y - lam * fl
  est <- mean(resid) + if (nu > 0L) lam * mean(fu) else 0
  v <- sum((resid - mean(resid))^2) / df / n
  if (nu > 1L) v <- v + lam^2 * stats::var(fu) / nu
  se <- drop_rounding(sqrt(v), c(y, fl))
  half <- stats::qt((1 + level) / 2, df) * se
  warn_interval(est, se, half, level, what = "human label less the judge's score",
                pass_fail = is_pass_fail(y))
  if (nu > 0L) {
    warn_few(judge_mistakes(y, fl), y, level)
    warn_not_random(judge, lab)
  }
  se_classical <- sqrt(stats::var(y) / n)
  gain <- if (se > 0) (se_classical / se)^2 else NA_real_

  new_ev_result(list(
    estimate           = est,
    se                 = se,
    conf_low           = est - half,
    conf_high          = est + half,
    lambda             = lam,
    lambda_estimated   = is.null(lambda),
    estimate_classical = mean(y),
    se_classical       = se_classical,
    estimate_judge     = mean(judge),
    judge_bias         = mean(fl) - mean(y),
    effective_n        = n * gain,
    precision_gain     = gain,
    n_total            = length(judge),
    n_labelled         = n,
    n_unlabelled       = nu,
    correlation        = correlation(y, fl),
    sd_gold            = stats::sd(y),
    sd_judge           = stats::sd(judge),
    df                 = df,
    level              = level
  ), "evaluatellm_debias")
}

# On how many labels does the judge disagree with people? Marks on another scale, such
# as 1 to 5 or a probability, never equal a pass or a fail. Then the judge's marks are cut
# in two where they agree best with the labels.
judge_mistakes <- function(y, fl) {
  if (all(fl %in% y) || !is_two_valued(y)) return(sum(y != fl))
  passed <- y == max(y)
  wrong <- vapply(unique(fl), function(cut) sum((fl >= cut) != passed), 0)
  min(wrong, length(y) - wrong)
}

is_two_valued <- function(y) length(unique(y)) == 2L

# No mistakes in the labelled sample reads as a perfect judge, and a few say little about
# how often it is wrong. The bound is the exact binomial one, as in binom.test(0, n).
# If most answers pass, a judge that passes them all agrees with most labels too. Few
# fails are then what is missing, and the interval is too narrow whatever the judge is like.
warn_few <- function(k, y, level) {
  n <- length(y)
  passes <- if (is_two_valued(y)) sum(y == max(y)) else NA
  rarer <- min(passes, n - passes)
  if (k > 0L && !is.na(rarer) && rarer < 5L) {
    cli_warn(c(
      "People {if (passes == rarer) 'passed' else 'failed'} only {rarer} of {n} answers, so the interval can be too narrow.",
      i = "Label more answers, until at least five {if (passes == rarer) 'pass' else 'fail'}."
    ))
    return(invisible(NULL))
  }
  if (k >= 5L || k == n) return(invisible(NULL))
  if (k > 0L) {
    cli_warn(c(
      "People disagreed with the judge on only {k} of {n} labels, so the interval can be too narrow.",
      i = "Label more answers, until at least five disagree."
    ))
    return(invisible(NULL))
  }
  most <- round(100 * (1 - ((1 - level) / 2)^(1 / n)), 1)
  cli_warn(c(
    "People agreed with the judge on all {n} labels, so the interval treats the judge as perfect.",
    i = "With {n} labels, the judge could still be wrong on up to {most}% of answers.",
    i = "Label more answers, until some disagree."
  ))
}

# A random sample of answers should have ordinary judge scores
warn_not_random <- function(judge, lab) {
  n <- sum(lab)
  s <- stats::sd(judge) * sqrt(1 / n + 1 / sum(!lab))
  if (s == 0 || n < 10L) return(invisible(NULL))
  z <- (mean(judge[lab]) - mean(judge[!lab])) / s
  if (abs(z) > 4) {
    cli_warn(c(
      "The judge scored labelled answers {fmt(mean(judge[lab]), 2)} on average and the others {fmt(mean(judge[!lab]), 2)}.",
      i = "That is too far apart for a random sample. If people chose which answers to mark, this result is wrong."
    ))
  }
  invisible(NULL)
}

#' How Many Human Labels Are Needed?
#'
#' Human labels cost time and money. This says how many [ev_judge_debias()] needs
#' for the precision you want, given how closely the judge follows people.
#'
#' With `n` labels among `N` answers and a correlation of `r` between judge and
#' human scores, the variance of the estimate is about
#' `sd_gold^2 / n * (1 - r^2 * (N - n) / N)`. This follows from the best `lambda` in
#' PPI++ (Angelopoulos, Duchi and Zrnic 2026: example 6.1 in the version on arXiv,
#' 2311.01453). The function returns the smallest `n` that reaches the target. When
#' `N` is large, a judge with a correlation of 0.8 saves up to 64% of the labels,
#' and one with 0.4 up to 16%.
#'
#' With `target_mde`, it returns the smallest `n` at which the t test behind
#' [ev_judge_debias()], on `n - 2` degrees of freedom, finds the difference with the
#' `power` you ask for. In simulations asking for 80%, the power came out at 78 to 83%
#' for scores on a scale, from 7 labels up. For pass or fail scores it was 76 to 86%
#' with 27 labels and 78 to 84% with 70 to 100. The lower figures are for a true rate
#' above the value you compare it with.
#'
#' The formula leaves out the small cost of estimating `lambda`: about 1.5% of the
#' standard error with 37 labels, and less with more. The advice in
#' [ev_judge_debias()] matters more: have enough labels to see the judge make
#' several mistakes, whatever this says.
#'
#' @param n_total Number of answers the judge will score.
#' @param correlation Correlation between judge and human scores, from a pilot.
#' @param target_se The standard error you want.
#' @param target_mde Instead of `target_se`: the smallest difference from a fixed
#'   value that you want to be able to detect, given `power` and `alpha`.
#' @param sd_gold Standard deviation of the human scores. The default, 0.5, is the
#'   largest it can be for pass or fail scores.
#' @param sd_judge Standard deviation of the judge's scores, if it differs. It
#'   changes `lambda` but not the number of labels.
#' @param pilot A result from [ev_judge_debias()] to take the correlation and the
#'   standard deviations from. Values you give yourself come first.
#' @param power,alpha Used only with `target_mde`.
#'
#' @return An `evaluatellm_judge_power` object: a list with `n_labels`,
#'   `n_labels_without_judge`, `saving`, `achieved_se`, `best_possible_se` (with a
#'   human label on every answer), `target_se`, `target_mde`, `correlation`, `lambda`,
#'   `sd_gold`, `sd_judge` and `n_total`. With `target_mde`, `target_se` is the
#'   standard error that finds it with this many labels. If no number of labels
#'   reaches the target, `n_labels` is `NA` and a warning says so.
#'
#' @references
#' Angelopoulos, A. N., Duchi, J. C. and Zrnic, T. (2026). PPI++: Efficient
#' prediction-powered inference. \emph{The Annals of Applied Statistics}, 20(3),
#' 2235-2252. \doi{10.1214/26-AOAS2215}
#'
#' @examples
#' # 20,000 answers, a judge with a correlation of 0.8, a standard error of 0.01
#' ev_judge_power(n_total = 20000, correlation = 0.8, target_se = 0.01)
#'
#' @family judge functions
#' @export
ev_judge_power <- function(n_total, correlation = NULL, target_se = NULL,
                           target_mde = NULL, sd_gold = 0.5, sd_judge = NULL,
                           pilot = NULL, power = 0.8, alpha = 0.05) {
  validate_whole(n_total, "n_total", 10)
  validate_prob(power, "power")
  validate_prob(alpha, "alpha")
  if (!is.null(pilot)) {
    if (!inherits(pilot, "evaluatellm_debias")) {
      cli_abort("{.arg pilot} must be a result from {.fn ev_judge_debias}.")
    }
    correlation <- correlation %||% pilot$correlation
    if (is.na(correlation[1])) {
      cli_abort("{.arg pilot} has no correlation, because the judge or the human labels never vary in it.")
    }
    if (missing(sd_gold)) sd_gold <- pilot$sd_gold
    sd_judge <- sd_judge %||% pilot$sd_judge
  }
  if (!is_number(correlation) || abs(correlation) > 1) {
    cli_abort("{.arg correlation} must be a single number between -1 and 1.")
  }
  if (is.null(target_se) == is.null(target_mde)) {
    cli_abort("Give one of {.arg target_se} and {.arg target_mde}, and not both.")
  }
  if (!is.null(target_se)) validate_positive(target_se, "target_se")
  if (!is.null(target_mde)) validate_positive(target_mde, "target_mde")
  validate_positive(sd_gold, "sd_gold")
  sd_judge <- validate_positive(sd_judge %||% sd_gold, "sd_judge")
  # The standard error that will do. For a difference to be found, it depends on the
  # degrees of freedom of the t test in ev_judge_debias().
  wanted <- function(df) target_se %||% (target_mde / needed_ncp(power, alpha, df))
  if (wanted(Inf) >= sd_gold) {
    cli_abort(c(
      "A standard error of {signif(wanted(Inf), 3)} is no smaller than the spread of single scores, {signif(sd_gold, 3)}.",
      i = "Write one percentage point as {.code 0.01}."
    ))
  }

  vy <- sd_gold^2
  r2 <- correlation^2
  se_at <- function(n) sqrt(vy / n * (1 - r2 * (n_total - n) / n_total))
  # Labels less two, as lambda is estimated. With a label on every answer the judge is
  # not used, and it is less one.
  df_at <- function(n) if (n < n_total) n - 2 else n - 1
  best <- se_at(n_total)
  n_lab <- smallest_whole(function(n) se_at(n) <= wanted(df_at(n)) * (1 + 1e-9), 3, n_total)
  goal <- wanted(df_at(if (is.na(n_lab)) n_total else n_lab))
  if (is.na(n_lab)) {
    cli_warn(c(
      "No number of labels gives a standard error of {signif(goal, 3)} with {n_total} answers.",
      i = "The best possible is {signif(best, 3)}, with a human label on every one."
    ))
  }
  n_plain <- smallest_whole(function(n) sd_gold / sqrt(n) <= wanted(n - 1) * (1 + 1e-9), 3)

  new_ev_result(list(
    n_labels               = n_lab,
    n_labels_without_judge = n_plain,
    saving                 = 1 - n_lab / n_plain,
    achieved_se            = if (is.na(n_lab)) best else se_at(n_lab),
    best_possible_se       = best,
    target_se              = goal,
    target_mde             = target_mde %||% NA_real_,
    correlation            = correlation,
    lambda                 = correlation * sd_gold / sd_judge * (n_total - n_lab) / n_total,
    sd_gold                = sd_gold,
    sd_judge               = sd_judge,
    n_total                = n_total
  ), "evaluatellm_judge_power")
}

#' @export
print.evaluatellm_debias <- function(x, ...) {
  cat("\nJudge corrected with human labels\n\n")
  cat("  Corrected     ", fmt(x$estimate), "  ", format(100 * x$level), "% CI ",
      fmt_ci(x$conf_low, x$conf_high), "\n", sep = "")
  cat("  Judge alone   ", fmt(x$estimate_judge), "\n", sep = "")
  cat("  Humans alone  ", fmt(x$estimate_classical), "\n", sep = "")
  cat("  Std. error    ", fmt(x$se), "  (humans alone: ", fmt(x$se_classical), ")\n", sep = "")
  cat("\n  ", x$n_total, " answers, ", x$n_labelled, " with a human label\n", sep = "")
  cat("  On those, the judge scored ", fmt(abs(x$judge_bias)),
      if (x$judge_bias >= 0) " above" else " below", " people on average.\n", sep = "")
  cat("  Weight on the judge (lambda) ", fmt(x$lambda, 2),
      if (x$lambda_estimated) "" else " (fixed)", "\n", sep = "")
  if (is.finite(x$effective_n)) {
    cat("  This is as precise as ", round(x$effective_n), " human labels alone.\n", sep = "")
  }
  cat("\n")
  invisible(x)
}

#' @export
print.evaluatellm_judge_power <- function(x, ...) {
  cat("\nHuman labels needed\n\n")
  if (is.na(x$n_labels)) {
    cat("  No number of labels is enough with ", x$n_total, " answers.\n", sep = "")
    cat("  Std. error wanted  ", fmt(x$target_se), "\n", sep = "")
    cat("  Best possible      ", fmt(x$best_possible_se), "\n\n", sep = "")
    return(invisible(x))
  }
  cat("  With the judge     ", x$n_labels, "\n", sep = "")
  cat("  Without it         ", x$n_labels_without_judge, "\n", sep = "")
  cat("\n  ", if (is.na(x$target_mde)) paste("For a standard error of", fmt(x$target_se)) else
        paste("To find a difference of", fmt(x$target_mde)), ", with ",
      format(x$n_total, big.mark = ",", scientific = FALSE),
      " answers and a correlation of ", fmt(x$correlation, 2), "\n\n", sep = "")
  invisible(x)
}
