# Wilson score interval for a proportion.
wilson_ci <- function(x, n, level = 0.95) {
  z <- stats::qnorm(1 - (1 - level) / 2)
  p <- x / n
  d <- 1 + z^2 / n
  centre <- (p + z^2 / (2 * n)) / d
  half <- z / d * sqrt(p * (1 - p) / n + z^2 / (4 * n^2))
  c(max(0, centre - half), min(1, centre + half))
}

# Cohen's kappa with the Fleiss, Cohen and Everitt (1969) asymptotic variance.
cohen_kappa <- function(a, b) {
  lev <- sort(unique(c(a, b)))
  tab <- table(factor(a, lev), factor(b, lev))
  N <- sum(tab)
  p <- tab / N
  pi_ <- rowSums(p)   # marginals for rater 1
  p_j <- colSums(p)   # marginals for rater 2

  p_o <- sum(diag(p))
  p_e <- sum(pi_ * p_j)
  if (isTRUE(all.equal(p_e, 1))) {
    return(list(kappa = NA_real_, se = NA_real_, p_o = p_o, p_e = p_e))
  }
  k <- (p_o - p_e) / (1 - p_e)

  m <- length(lev)
  A <- sum(vapply(seq_len(m), function(i) {
    p[i, i] * ((1 - p_e) - (pi_[i] + p_j[i]) * (1 - p_o))^2
  }, numeric(1)))

  B <- 0
  for (i in seq_len(m)) {
    for (j in seq_len(m)) {
      if (i != j) B <- B + p[i, j] * (p_j[i] + pi_[j])^2
    }
  }
  B <- B * (1 - p_o)^2

  C <- (p_o * p_e - 2 * p_e + p_o)^2

  v <- (A + B - C) / (N * (1 - p_e)^4)
  list(kappa = as.numeric(k), se = sqrt(max(v, 0)), p_o = p_o, p_e = p_e)
}

#' Agreement Between a Model Judge and a Human Gold Standard
#'
#' Quantifies how far a model judge can be trusted, by comparing its scores
#' against human labels on the items where both exist. Reports agreement,
#' chance-corrected agreement, and whether the judge is systematically generous
#' or harsh.
#'
#' Raw agreement flatters a judge whenever one label dominates: a judge that
#' passes everything agrees 90 per cent of the time with a gold standard that
#' passes 90 per cent of the time, while carrying no information at all. Cohen's
#' kappa corrects for that and is the number to read.
#'
#' Systematic bias matters more than noise, because noise averages out over items
#' while bias does not. For binary scores the McNemar test asks whether the
#' judge's disagreements run in one direction; a significant result means the
#' judge's mean score is wrong, not merely noisy, and every evaluation graded by
#' it inherits that error. The fix is [ev_judge_debias()], not a better prompt.
#'
#' Agreement is not validation. A judge can agree with humans at a "substantial"
#' kappa and still be biased, and statistics computed on raw judge scores inherit
#' that bias however good the agreement looks. Use this function to understand
#' the judge, and [ev_judge_debias()] to produce the number you report.
#'
#' The measurement type is detected from the data. Scores are binary when they
#' take two distinct values across both scorers. They are categorical when they
#' take at most ten, and either all are whole numbers or each scorer uses at most
#' half as many distinct values as there are items, so that values repeat, as
#' with 0, 0.5 and 1. Otherwise they are continuous, and the limits of agreement
#' are `bias +/- q * sd(judge - gold)`, with `q` the normal quantile for `level`.
#'
#' @param judge Numeric or logical vector of judge scores.
#' @param gold Numeric or logical vector of human scores, the same length as
#'   `judge`. Entries may be `NA` where no human label exists; those items are
#'   ignored here.
#' @param level Confidence level. Default `0.95`.
#'
#' @return An `evaluatellm_agreement` object. Always carries `n`, `type`, `bias`,
#'   `bias_conf_low`, `bias_conf_high`, `bias_p_value`, `correlation`,
#'   `mean_judge`, and `mean_gold`. Binary and categorical scores add
#'   `accuracy`, `accuracy_conf_low`, `accuracy_conf_high`, `kappa`, `kappa_se`,
#'   and, for binary, `sensitivity` and `specificity`.
#'
#' @examples
#' set.seed(10)
#' truth <- rbinom(400, 1, 0.6)
#' # A judge that is right 85 per cent of the time and slightly too generous
#' judge <- ifelse(runif(400) < 0.85, truth, 1 - truth)
#' judge[truth == 0 & runif(400) < 0.1] <- 1
#' ev_judge_agreement(judge, truth)
#'
#' @family judge
#' @export
ev_judge_agreement <- function(judge, gold, level = 0.95) {
  level <- validate_level(level)
  if (is.logical(judge)) judge <- as.numeric(judge)
  if (is.logical(gold)) gold <- as.numeric(gold)
  if (!is.numeric(judge) || !is.numeric(gold)) {
    cli_abort("{.arg judge} and {.arg gold} must be numeric or logical.")
  }
  if (length(judge) != length(gold)) {
    cli_abort("{.arg judge} ({length(judge)}) and {.arg gold} ({length(gold)}) must be the same length.")
  }
  ok <- is.finite(judge) & is.finite(gold)
  j <- judge[ok]; g <- gold[ok]
  n <- length(j)
  if (n < 3L) cli_abort("Need at least 3 items scored by both, found {n}.")

  # 0.1 + 0.2 and 0.3 are the same score
  jc <- signif(j, 12); gc <- signif(g, 12)
  vals <- unique(c(jc, gc))
  whole <- all(vals == round(vals))
  repeats <- max(length(unique(jc)), length(unique(gc))) <= n / 2
  type <- if (length(vals) == 2L) "binary" else
    if (length(vals) <= 10L && (whole || repeats)) "categorical" else "continuous"

  d <- j - g
  bias <- mean(d)
  se_bias <- stats::sd(d) / sqrt(n)
  tcrit <- crit_value(level, n - 1)
  tstat <- if (se_bias > 0) bias / se_bias else NA_real_

  out <- list(
    n             = n,
    type          = type,
    mean_judge    = mean(j),
    mean_gold     = mean(g),
    bias          = bias,
    bias_se       = se_bias,
    bias_conf_low = bias - tcrit * se_bias,
    bias_conf_high = bias + tcrit * se_bias,
    bias_p_value  = p_from_t(tstat, n - 1),
    correlation   = if (stats::sd(j) > 0 && stats::sd(g) > 0) stats::cor(j, g) else NA_real_,
    level         = level
  )

  if (type %in% c("binary", "categorical")) {
    agree <- sum(jc == gc)
    ci <- wilson_ci(agree, n, level)
    kp <- cohen_kappa(gc, jc)
    out$accuracy <- agree / n
    out$accuracy_conf_low <- ci[1]
    out$accuracy_conf_high <- ci[2]
    out$kappa <- kp$kappa
    out$kappa_se <- kp$se
    if (is.finite(kp$kappa) && is.finite(kp$se) && kp$se > 0) {
      z <- stats::qnorm(1 - (1 - level) / 2)
      out$kappa_conf_low <- kp$kappa - z * kp$se
      out$kappa_conf_high <- kp$kappa + z * kp$se
    }
    if (type == "binary") {
      pos <- max(vals); neg <- min(vals)
      b <- sum(jc == pos & gc == neg)   # judge says yes, human says no
      c_ <- sum(jc == neg & gc == pos)  # judge says no, human says yes
      out$sensitivity <- if (sum(gc == pos) > 0) sum(jc == pos & gc == pos) / sum(gc == pos) else NA_real_
      out$specificity <- if (sum(gc == neg) > 0) sum(jc == neg & gc == neg) / sum(gc == neg) else NA_real_
      # The continuity correction cannot take the difference below zero
      out$mcnemar_statistic <- if (b + c_ > 0) max(abs(b - c_) - 1, 0)^2 / (b + c_) else NA_real_
      out$mcnemar_p_value <- if (is.finite(out$mcnemar_statistic)) {
        stats::pchisq(out$mcnemar_statistic, 1, lower.tail = FALSE)
      } else NA_real_
      out$discordant <- c(judge_high = b, judge_low = c_)
    }
  } else {
    out$spearman <- suppressWarnings(stats::cor(j, g, method = "spearman"))
    lim <- stats::qnorm(1 - (1 - level) / 2) * stats::sd(d)
    out$loa_low <- bias - lim
    out$loa_high <- bias + lim
  }

  new_ev_result(out, "evaluatellm_agreement")
}

#' Debias a Model Judge with a Small Human Sample
#'
#' Combines a large set of judge-scored items with a small set of human-labelled
#' items to estimate the score a full human evaluation would have produced. This
#' is prediction-powered inference.
#'
#' Grading with a model judge is cheap but biased, and the bias does not shrink
#' as more items are judged. Grading by hand is unbiased but small. The
#' prediction-powered estimator takes the judge's mean over everything and
#' subtracts the judge's measured error on the human-labelled subset:
#'
#' `estimate = lambda * mean(judge, unlabelled) + mean(gold - lambda * judge, labelled)`
#'
#' This is unbiased for any fixed `lambda`, so it makes no assumption about how
#' good the judge is. The default tunes `lambda` to minimise variance
#' (Angelopoulos, Duchi and Zrnic 2026), so in large samples the result is never
#' less precise than ignoring the judge and using the human labels alone. When
#' the judge is uninformative `lambda` goes to zero and the estimator falls back
#' to the human-only mean, though estimating `lambda` has a small cost when labels
#' are few: with a useless judge the variance is about 6 per cent larger at 20
#' labels and 2 per cent at 50. With many judged items, labels are worth
#' `1 / (1 - r^2)` times their number, where `r` is the correlation between judge
#' and human scores: 2.8 times at 0.8 and 5.3 times at 0.9.
#'
#' Intervals use the t distribution on the number of human labels less one, or
#' less two when `lambda` is tuned, and the standard error allows for the tuning.
#' The published interval uses the normal distribution, which suits large samples
#' and is too narrow with few labels. In simulations of the 95% interval with
#' continuous scores, the normal one covered 88% of the time with 10 labels and
#' 93% with 20, and this one 94% and 95%. Pass or fail scores with a mean near 0
#' or 1 need more labels: at a mean of 0.85 it covered 84% with 20 labels, 91%
#' with 50 and 94% with 100.
#'
#' The reported `effective_n` is the headline: the number of human labels that
#' would have been needed to reach this precision without the judge.
#'
#' `gold` is expected to be `NA` for items that were not labelled by a human. The
#' labelled items must be a random sample of the evaluated items. If humans were
#' asked to label the cases the judge found hard, this estimator is not valid.
#'
#' The standard error treats items as independent. If items come in clusters,
#' such as several questions about one passage, it will be too small, and by a
#' wide margin when clusters are large: treat the interval as a lower bound on
#' the uncertainty.
#'
#' @param judge Numeric or logical vector of judge scores for every item.
#' @param gold Numeric or logical vector of human scores, the same length as
#'   `judge`, with `NA` where no human label exists.
#' @param lambda Optional fixed tuning coefficient. Default `NULL`, meaning the
#'   variance-minimising value is estimated. `lambda = 1` gives the original
#'   prediction-powered estimator, `lambda = 0` the human-only mean. Any real
#'   value gives an unbiased estimator. The tuned value is not restricted to
#'   `[0, 1]`: a judge that reports probabilities or works on a compressed scale
#'   needs `lambda` above 1 to use its information fully, and a judge that runs
#'   against the human labels needs it below 0.
#' @param level Confidence level. Default `0.95`.
#'
#' @return An `evaluatellm_debias` object with elements `estimate`, `se`,
#'   `conf_low`, `conf_high`, `lambda`, `estimate_classical`, `se_classical`,
#'   `estimate_judge`, `judge_bias`, `effective_n`, `precision_gain`,
#'   `n_labelled`, `n_unlabelled`, `correlation`, `sd_gold`, `sd_judge`, `df`,
#'   and `level`.
#'
#' @references
#' Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I., and Zrnic, T.
#' (2023). Prediction-powered inference. \emph{Science}.
#' \doi{10.1126/science.adi6000}
#'
#' Angelopoulos, A. N., Duchi, J. C., and Zrnic, T. (2026). PPI++: Efficient
#' Prediction-Powered Inference. \emph{The Annals of Applied Statistics},
#' 20(3), 2235-2252. \doi{10.1214/26-AOAS2215}
#'
#' @examples
#' set.seed(11)
#' n_total <- 5000
#' truth <- rbinom(n_total, 1, 0.62)
#' # Judge agrees 88 per cent of the time and leans generous
#' judge <- ifelse(runif(n_total) < 0.88, truth, 1 - truth)
#' judge[truth == 0 & runif(n_total) < 0.12] <- 1
#'
#' # Humans labelled a random 250 of them
#' gold <- rep(NA_real_, n_total)
#' idx <- sample(n_total, 250)
#' gold[idx] <- truth[idx]
#'
#' ev_judge_debias(judge, gold)
#'
#' @family judge
#' @export
ev_judge_debias <- function(judge, gold, lambda = NULL, level = 0.95) {
  level <- validate_level(level)
  if (is.logical(judge)) judge <- as.numeric(judge)
  if (is.logical(gold)) gold <- as.numeric(gold)
  if (!is.numeric(judge) || !is.numeric(gold)) {
    cli_abort("{.arg judge} and {.arg gold} must be numeric or logical.")
  }
  if (length(judge) != length(gold)) {
    cli_abort("{.arg judge} ({length(judge)}) and {.arg gold} ({length(gold)}) must be the same length.")
  }
  if (any(!is.finite(judge))) {
    cli_abort("{.arg judge} must be scored for every item, with no missing values.")
  }

  lab <- !is.na(gold) & is.finite(gold)
  n <- sum(lab)
  nu <- sum(!lab)
  if (n < 3L) {
    cli_abort(c(
      "Found {n} human-labelled item{?s}; need at least 3.",
      i = "{.arg gold} should be {.code NA} for unlabelled items and a score for labelled ones."
    ))
  }

  y <- gold[lab]
  fl <- judge[lab]
  fu <- judge[!lab]

  var_y <- stats::var(y)
  se_classical <- sqrt(var_y / n)

  if (nu == 0L) {
    cli_warn(c(
      "Every item is human-labelled, so the judge adds nothing.",
      i = "Returning the human-only mean."
    ))
    lam <- 0
  } else {
    var_f <- stats::var(fl)
    cov_yf <- stats::cov(y, fl)
    if (is.null(lambda)) {
      # PPI++ optimal coefficient. Deliberately unclipped: clipping to [0, 1]
      # forfeits most of the gain from a judge on a compressed scale.
      lam <- if (var_f > 0) cov_yf * nu / (var_f * (n + nu)) else 0
    } else {
      if (!is.numeric(lambda) || length(lambda) != 1L || !is.finite(lambda)) {
        cli_abort("{.arg lambda} must be a single finite number.")
      }
      lam <- lambda
    }
  }

  mean_fu <- if (nu > 0L) mean(fu) else 0
  est <- lam * mean_fu + mean(y - lam * fl)

  # Tuning lambda uses up one more degree of freedom of the labelled sample
  tuned <- is.null(lambda) && nu > 0L
  df <- if (tuned) n - 2 else n - 1
  resid <- y - lam * fl
  v <- if (nu > 1L) lam^2 * stats::var(fu) / nu else 0
  v <- v + sum((resid - mean(resid))^2) / df / n
  se <- drop_rounding(sqrt(v), c(y, fl))

  tcrit <- crit_value(level, df)
  warn_degenerate_ci(est, se, est - tcrit * se, est + tcrit * se,
                     0, n, level, what = "human label less the judge's score")
  gain <- if (se > 0) (se_classical / se)^2 else NA_real_

  out <- list(
    estimate           = est,
    se                 = se,
    conf_low           = est - tcrit * se,
    conf_high          = est + tcrit * se,
    lambda             = lam,
    lambda_estimated   = is.null(lambda),
    estimate_classical = mean(y),
    se_classical       = se_classical,
    estimate_judge     = mean(judge),
    judge_bias         = mean(fl) - mean(y),
    effective_n        = if (is.finite(gain)) n * gain else NA_real_,
    precision_gain     = gain,
    n_total            = length(judge),
    n_labelled         = n,
    n_unlabelled       = nu,
    correlation        = if (stats::sd(y) > 0 && stats::sd(fl) > 0) stats::cor(y, fl) else NA_real_,
    sd_gold            = stats::sd(y),
    sd_judge           = stats::sd(judge),
    df                 = df,
    level              = level
  )
  new_ev_result(out, "evaluatellm_debias")
}

#' How Many Human Labels a Debiased Evaluation Needs
#'
#' Sizes the human-labelling budget for an evaluation graded by a model judge.
#' Given how many items the judge will score and how well it tracks human
#' labels, returns the number of human labels needed to hit a target precision.
#'
#' This is the question that actually has a budget attached, since human labels
#' are the expensive input. With `n` human labels, `N` judged items and a
#' correlation of `r`, the variance of the tuned prediction-powered estimator is
#' `sd_gold^2 / n * (1 - r^2 * (N - n) / N)`. The function returns the smallest
#' `n` that meets the target, alongside the number of labels needed without a
#' judge.
#'
#' With many judged items, a judge correlated at 0.8 with human labels saves up
#' to 64% of the labels and one at 0.4 up to 16%.
#'
#' @param n_total Number of items the judge will score.
#' @param correlation Correlation between judge and human scores, from a pilot.
#'   A fitted [ev_judge_debias()] result may be passed instead via `pilot`.
#' @param target_se Target standard error for the final estimate. Supply this or
#'   `target_mde`.
#' @param target_mde Target minimum detectable effect, converted to a standard
#'   error at the given `power` and `alpha`.
#' @param sd_gold Standard deviation of the human scores. Defaults to `0.5`, the
#'   maximum for a binary score, which is conservative.
#' @param sd_judge Standard deviation of the judge scores. Defaults to `sd_gold`.
#'   It changes `lambda` but not the number of labels.
#' @param pilot Optional [ev_judge_debias()] result to take `correlation`,
#'   `sd_gold` and `sd_judge` from.
#' @param power,alpha Used only when `target_mde` is supplied. Defaults `0.8`
#'   and `0.05`.
#'
#' @return An `evaluatellm_judge_power` object with elements `n_labels`,
#'   `n_labels_without_judge`, `saving`, `achieved_se`, `target_se`,
#'   `correlation`, `lambda`, and `n_total`.
#'
#' @examples
#' # 20,000 judge-scored items, judge correlates 0.8 with humans,
#' # want a standard error of 0.01
#' ev_judge_power(n_total = 20000, correlation = 0.8, target_se = 0.01)
#'
#' # A weaker judge needs far more human labels
#' ev_judge_power(n_total = 20000, correlation = 0.4, target_se = 0.01)
#'
#' @family judge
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
    if (missing(sd_gold) && is.finite(pilot$sd_gold %||% NA_real_)) {
      sd_gold <- pilot$sd_gold
    }
    if (is.null(sd_judge) && is.finite(pilot$sd_judge %||% NA_real_)) {
      sd_judge <- pilot$sd_judge
    }
  }
  if (is.null(correlation) || !is.numeric(correlation) ||
      length(correlation) != 1L || abs(correlation) > 1) {
    cli_abort("{.arg correlation} must be a single number between -1 and 1.")
  }
  if (is.null(target_se) && is.null(target_mde)) {
    cli_abort("Supply one of {.arg target_se} or {.arg target_mde}.")
  }
  if (is.null(target_se)) {
    if (!is.numeric(target_mde) || length(target_mde) != 1L || target_mde <= 0) {
      cli_abort("{.arg target_mde} must be a single positive number.")
    }
    z <- stats::qnorm(1 - alpha / 2) + stats::qnorm(power)
    target_se <- target_mde / z
  }
  if (!is.numeric(target_se) || length(target_se) != 1L || target_se <= 0) {
    cli_abort("{.arg target_se} must be a single positive number.")
  }
  sd_judge <- sd_judge %||% sd_gold
  for (s in list(sd_gold, sd_judge)) {
    if (!is.numeric(s) || length(s) != 1L || !is.finite(s) || s <= 0) {
      cli_abort("{.arg sd_gold} and {.arg sd_judge} must each be a single positive number.")
    }
  }
  if (target_se >= sd_gold) {
    cli_abort(c(
      "A target standard error of {signif(target_se, 3)} is no smaller than the spread of single scores, {signif(sd_gold, 3)}.",
      i = "Write one percentage point as {.code 0.01}."
    ))
  }
  vy <- sd_gold^2

  # Variance of the tuned estimator with n human labels. It falls as n rises, so
  # the smallest n that meets the target has a closed form.
  r2 <- correlation^2
  var_at <- function(n) vy / n * (1 - r2 * (n_total - n) / n_total)
  best <- sqrt(var_at(n_total))
  # ev_judge_debias() needs three labels
  n_lab <- if (target_se < best * (1 - 1e-12)) NA_integer_ else {
    n <- vy * (1 - r2) / (target_se^2 - vy * r2 / n_total)
    min(max(3, ceiling(n - 1e-9)), n_total)
  }

  n_plain <- max(3, ceiling(vy / target_se^2 - 1e-9))
  lam <- if (is.na(n_lab)) 0 else {
    correlation * sd_gold / sd_judge * (n_total - n_lab) / n_total
  }

  out <- list(
    n_labels               = n_lab,
    n_labels_without_judge = n_plain,
    saving                 = if (is.na(n_lab)) NA_real_ else 1 - n_lab / n_plain,
    achieved_se            = if (is.na(n_lab)) best else sqrt(var_at(n_lab)),
    best_possible_se       = best,
    target_se              = target_se,
    correlation            = correlation,
    lambda                 = lam,
    sd_gold                = sd_gold,
    sd_judge               = sd_judge,
    n_total                = n_total
  )
  new_ev_result(out, "evaluatellm_judge_power")
}

#' @export
print.evaluatellm_agreement <- function(x, ...) {
  cat("\nJudge agreement (", x$type, ", n = ", x$n, ")\n\n", sep = "")
  cat("  Mean judge   ", fmt(x$mean_judge), "\n", sep = "")
  cat("  Mean human   ", fmt(x$mean_gold), "\n", sep = "")
  if (!is.null(x$accuracy)) {
    cat("\n  Agreement    ", fmt(x$accuracy, 3), "  ",
        fmt_ci(x$accuracy_conf_low, x$accuracy_conf_high, 3), "\n", sep = "")
    if (is.finite(x$kappa)) {
      cat("  Kappa        ", fmt(x$kappa, 3), sep = "")
      if (!is.null(x$kappa_conf_low)) {
        cat("  ", fmt_ci(x$kappa_conf_low, x$kappa_conf_high, 3), sep = "")
      }
      cat("\n")
    }
  }
  if (!is.null(x$sensitivity)) {
    cat("  Sensitivity  ", fmt(x$sensitivity, 3), "\n", sep = "")
    cat("  Specificity  ", fmt(x$specificity, 3), "\n", sep = "")
  }
  if (is.finite(x$correlation)) {
    cat("  Correlation  ", fmt(x$correlation, 3), "\n", sep = "")
  }
  if (!is.null(x$spearman) && is.finite(x$spearman)) {
    cat("  Spearman     ", fmt(x$spearman, 3), "\n", sep = "")
  }
  cat("\n  Bias         ", fmt(x$bias), "  ",
      fmt_ci(x$bias_conf_low, x$bias_conf_high), p_note(x$bias_p_value), "\n", sep = "")
  if (!is.null(x$mcnemar_p_value) && is.finite(x$mcnemar_p_value)) {
    cat("  McNemar      chi-sq ", fmt(x$mcnemar_statistic, 2),
        p_note(x$mcnemar_p_value), "\n", sep = "")
    cat("               judge higher on ", x$discordant[["judge_high"]],
        " items, lower on ", x$discordant[["judge_low"]], "\n", sep = "")
  }
  if (!is.null(x$loa_low)) {
    cat("  Limits of agreement  ", fmt_ci(x$loa_low, x$loa_high), "\n", sep = "")
  }
  sig <- !is.na(x$bias_p_value) && x$bias_p_value < (1 - x$level)
  if (sig) {
    cat("\n  The judge is systematically ",
        if (x$bias > 0) "generous" else "harsh",
        ". Every score it grades inherits this.\n", sep = "")
    cat("  Correct it with ev_judge_debias() rather than reprompting.\n")
  }
  cat("\n")
  invisible(x)
}

#' @export
print.evaluatellm_debias <- function(x, ...) {
  cat("\nPrediction-powered evaluation score\n\n")
  cat("  Estimate     ", fmt(x$estimate), "  ",
      fmt_ci(x$conf_low, x$conf_high), "\n", sep = "")
  cat("  Std. error   ", fmt(x$se), "  (t on ", x$df, " df)\n", sep = "")
  cat("\n  For comparison:\n")
  cat("    humans only    ", fmt(x$estimate_classical),
      "  (SE ", fmt(x$se_classical), ")\n", sep = "")
  cat("    judge only     ", fmt(x$estimate_judge),
      "  (biased by ", fmt(x$judge_bias), ")\n", sep = "")
  cat("\n  Items        ", x$n_total, " judged, ", x$n_labelled,
      " human-labelled\n", sep = "")
  cat("  Lambda       ", fmt(x$lambda, 3),
      if (isTRUE(x$lambda_estimated)) " (tuned)" else " (fixed)", "\n", sep = "")
  if (is.finite(x$correlation)) {
    cat("  Correlation  ", fmt(x$correlation, 3), "\n", sep = "")
  }
  if (is.finite(x$precision_gain)) {
    cat("\n  Your ", x$n_labelled, " human labels carry the precision of ",
        round(x$effective_n), ".\n", sep = "")
  }
  cat("\n")
  invisible(x)
}

#' @export
print.evaluatellm_judge_power <- function(x, ...) {
  cat("\nHuman labels required\n\n")
  if (is.na(x$n_labels)) {
    cat("  Target standard error ", fmt(x$target_se),
        " is unreachable with ", x$n_total, " items.\n", sep = "")
    cat("  Best possible SE      ", fmt(x$best_possible_se), "\n\n", sep = "")
    return(invisible(x))
  }
  cat("  Human labels     ", x$n_labels, "\n", sep = "")
  cat("  Without a judge  ", x$n_labels_without_judge, "\n", sep = "")
  cat("  Saving           ", format(round(100 * x$saving)), "%\n", sep = "")
  cat("\n  Target SE        ", fmt(x$target_se), "\n", sep = "")
  cat("  Achieved SE      ", fmt(x$achieved_se), "\n", sep = "")
  cat("  Judge-scored     ", x$n_total, "\n", sep = "")
  cat("  Correlation      ", fmt(x$correlation, 2), "\n", sep = "")
  cat("  Lambda           ", fmt(x$lambda, 3), "\n\n", sep = "")
  invisible(x)
}
