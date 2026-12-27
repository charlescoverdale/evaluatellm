# Shared engine for power and MDE ---------------------------------------

resolve_sd_diff <- function(sd_diff, pilot, p_a, p_b, correlation) {
  if (!is.null(sd_diff)) {
    if (!is.numeric(sd_diff) || length(sd_diff) != 1L || !is.finite(sd_diff) ||
        sd_diff <= 0) {
      cli_abort("{.arg sd_diff} must be a single positive number.")
    }
    return(list(sd = sd_diff, source = "supplied"))
  }
  if (!is.null(pilot)) {
    if (inherits(pilot, "evaluatellm_paired")) {
      return(list(sd = pilot$se * sqrt(pilot$n_items), source = "pilot comparison",
                  clustered = isTRUE(pilot$clustered)))
    }
    cli_abort("{.arg pilot} must be a result from {.fn ev_paired}.")
  }
  if (!is.null(p_a) && !is.null(p_b)) {
    rho <- correlation %||% 0
    p <- c(p_a, p_b)
    if (!is.numeric(p) || length(p) != 2L || anyNA(p) || any(p < 0) || any(p > 1)) {
      cli_abort("{.arg p_a} and {.arg p_b} must each be a single number between 0 and 1.")
    }
    if (!is.numeric(rho) || length(rho) != 1L || is.na(rho) || rho < -1 || rho > 1) {
      cli_abort("{.arg correlation} must be a single number between -1 and 1.")
    }
    check_binary_correlation(p_a, p_b, rho)
    va <- p_a * (1 - p_a)
    vb <- p_b * (1 - p_b)
    v <- va + vb - 2 * rho * sqrt(va * vb)
    if (v <= 0) cli_abort("The implied variance of the difference is not positive.")
    return(list(sd = sqrt(v), source = "binary scores"))
  }
  cli_abort(c(
    "Cannot determine the standard deviation of the per-item difference.",
    i = "Supply one of {.arg sd_diff}, {.arg pilot}, or {.arg p_a} and {.arg p_b}."
  ))
}

# Two pass or fail scores with different means cannot be perfectly correlated.
# Both pass on at most min(p_a, p_b) of the questions and at least p_a + p_b - 1.
check_binary_correlation <- function(p_a, p_b, rho) {
  s <- sqrt(p_a * (1 - p_a) * p_b * (1 - p_b))
  if (s == 0) return(invisible(NULL))
  top <- (min(p_a, p_b) - p_a * p_b) / s
  bottom <- (max(0, p_a + p_b - 1) - p_a * p_b) / s
  if (rho > top + 1e-9 || rho < bottom - 1e-9) {
    range <- paste(formatC(c(bottom, top), digits = 2, format = "f"), collapse = " to ")
    cli_abort(c(
      "Pass or fail scores averaging {p_a} and {p_b} cannot have a correlation of {rho}.",
      i = "The possible range is {range}. An impossible value makes the evaluation look more precise than it can be."
    ))
  }
  invisible(NULL)
}

design_effect <- function(icc, cluster_size) {
  if (!is.numeric(icc) || length(icc) != 1L || icc < 0 || icc > 1) {
    cli_abort("{.arg icc} must be a single number between 0 and 1.")
  }
  if (!is.numeric(cluster_size) || length(cluster_size) != 1L || cluster_size < 1) {
    cli_abort("{.arg cluster_size} must be a single number of at least 1.")
  }
  if (icc > 0 && cluster_size == 1) {
    cli_warn(c(
      "{.arg icc} has no effect because {.arg cluster_size} is 1.",
      i = "Give the number of questions per cluster in {.arg cluster_size}."
    ))
  }
  1 + (cluster_size - 1) * icc
}

# A cluster-robust pilot already carries its design effect in sd_diff, so an
# icc on top would count clustering twice.
check_pilot_icc <- function(s, icc) {
  if (isTRUE(s$clustered) && icc > 0) {
    cli_abort(c(
      "The pilot comparison is cluster-robust, so its standard deviation already includes the design effect.",
      i = "Setting {.arg icc} as well would count clustering twice.",
      i = "Drop {.arg icc} and keep {.arg cluster_size} for the degrees of freedom, or pass a pilot from {.code ev_paired(..., cluster = FALSE)} and supply {.arg icc}."
    ))
  }
  invisible(NULL)
}

# Degrees of freedom of the eventual paired test: items minus one, or clusters
# minus one when questions come in clusters, matching ev_paired().
power_df <- function(n, cluster_size) {
  if (cluster_size > 1) n / cluster_size - 1 else n - 1
}

# Power of the two-sided paired t test at `n` items, computed the way
# stats::power.t.test() does (non-central t, strict = FALSE) on the effective
# sample size n / deff.
power_at <- function(n, delta, sd, deff, alpha, cluster_size) {
  df <- power_df(n, cluster_size)
  ncp <- abs(delta) / sd * sqrt(n / deff)
  stats::pt(stats::qt(alpha / 2, df, lower.tail = FALSE), df, ncp = ncp,
            lower.tail = FALSE)
}

# Smallest (continuous) n reaching the target power.
solve_n <- function(delta, sd, deff, alpha, power, cluster_size) {
  lo <- if (cluster_size > 1) 2 * cluster_size else 2
  f <- function(n) power_at(n, delta, sd, deff, alpha, cluster_size) - power
  if (f(lo) >= 0) return(lo)
  hi <- 2 * lo
  while (f(hi) < 0) {
    hi <- hi * 2
    if (hi > 1e12) cli_abort("Required sample size exceeds 1e12 items.")
  }
  stats::uniroot(f, c(lo, hi), tol = 1e-10)$root
}

#' Number of Questions Needed to Detect a Difference
#'
#' Plans a paired model comparison: given the size of the gain worth detecting
#' and the variability of the per-item difference, returns how many questions
#' the evaluation needs.
#'
#' The calculation finds the smallest number of questions at which a two-sided
#' paired t test reaches the target power, using the non-central t distribution
#' exactly as [stats::power.t.test()] does, applied to the effective sample size
#' `n / design_effect` with design effect `1 + (cluster_size - 1) * icc`. The
#' degrees of freedom are `n - 1`, or the number of clusters minus one when
#' questions come in clusters, matching [ev_paired()]. With few clusters this
#' asks for noticeably more questions than the normal approximation
#' `(z_alpha/2 + z_beta)^2 * sd_diff^2 / delta^2 * design_effect`, which
#' versions before 0.1.1 used.
#'
#' Getting `sd_diff` right is the whole exercise. It is the standard deviation of
#' the per-question difference, not of the scores, and it is much smaller than
#' people expect because the two models face the same questions. The reliable
#' way to get it is a pilot run passed through [ev_paired()] and handed back here
#' as `pilot`. Failing that, supply `p_a`, `p_b` and a correlation for binary
#' scoring. The correlation matters: at 0.7 an evaluation needs less than half the
#' questions it needs at 0.3. Take it from a pilot if you can.
#'
#' @param delta The difference worth detecting, on the score scale: 0.02 for two
#'   percentage points of pass or fail scores.
#' @param sd_diff Standard deviation of the per-item difference.
#' @param pilot A result from [ev_paired()] to take `sd_diff` from. A
#'   cluster-robust pilot already includes the design effect, so it cannot be
#'   combined with a positive `icc`.
#' @param p_a,p_b Expected scores of the two models, for binary grading.
#' @param correlation Expected correlation between the two models' item scores.
#'   Used with `p_a` and `p_b`. Default `0`, which is conservative when the true
#'   correlation is positive. A value that two pass or fail scores with those
#'   averages cannot reach is an error.
#' @param power Target power. Default `0.8`.
#' @param alpha Two-sided significance level. Default `0.05`.
#' @param icc Intra-cluster correlation of the per-item *differences* between
#'   the two models. Default `0`. This is usually much smaller than the ICC of
#'   either model's scores, because pairing removes the difficulty both models
#'   share. Estimate it by passing the differences from a pilot through
#'   [ev_icc()], as in the examples; using the score ICC overstates the cost of
#'   clustering.
#' @param cluster_size Questions per cluster. Default `1`, meaning no clustering,
#'   in which case `icc` has no effect and a positive value gives a warning.
#'
#' @return An `evaluatellm_power` object with elements `n_items`, `n_clusters`,
#'   `df`, `delta`, `sd_diff`, `power`, `alpha`, `design_effect`, and `icc`.
#'
#' @examples
#' # Detect a 2 point gain, binary scoring, models correlated at 0.7
#' ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#'
#' # The same target, but questions come 8 to a passage
#' ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7,
#'          icc = 0.25, cluster_size = 8)
#'
#' # The ICC to plan with is that of the per-item differences in a pilot
#' set.seed(1)
#' passage <- rep(1:40, each = 8)
#' skill <- rnorm(40)[passage]
#' a <- rbinom(320, 1, plogis(1.0 + skill))
#' b <- rbinom(320, 1, plogis(0.9 + skill))
#' diffs <- data.frame(q = 1:320, passage = passage, d = a - b)
#' ev_icc(as_eval(diffs, score = d, item = q, cluster = passage))
#'
#' @family planning
#' @export
ev_power <- function(delta, sd_diff = NULL, pilot = NULL, p_a = NULL, p_b = NULL,
                     correlation = NULL, power = 0.8, alpha = 0.05,
                     icc = 0, cluster_size = 1) {
  if (!is.numeric(delta) || length(delta) != 1L || !is.finite(delta) || delta == 0) {
    cli_abort("{.arg delta} must be a single non-zero number.")
  }
  if (is.null(sd_diff) && is.null(pilot) && abs(delta) > 1) {
    cli_abort(c(
      "{.arg delta} is {delta}, but pass or fail scores cannot differ by more than 1.",
      i = "Write two percentage points as {.code 0.02}."
    ))
  }
  validate_prob(power, "power")
  validate_prob(alpha, "alpha")

  s <- resolve_sd_diff(sd_diff, pilot, p_a, p_b, correlation)
  deff <- design_effect(icc, cluster_size)
  check_pilot_icc(s, icc)

  n <- solve_n(delta, s$sd, deff, alpha, power, cluster_size)
  n_items <- ceiling(n)

  out <- list(
    n_items       = n_items,
    n_clusters    = if (cluster_size > 1) ceiling(n_items / cluster_size) else NA_integer_,
    df            = power_df(n_items, cluster_size),
    delta         = delta,
    sd_diff       = s$sd,
    sd_source     = s$source,
    power         = power,
    alpha         = alpha,
    design_effect = deff,
    icc           = icc,
    cluster_size  = cluster_size
  )
  new_ev_result(out, "evaluatellm_power")
}

#' Smallest Difference an Evaluation Can Detect
#'
#' The mirror of [ev_power()]. Given the number of questions available, returns
#' the smallest true difference the evaluation has a decent chance of detecting.
#'
#' Run this before an evaluation, not after. If the minimum detectable effect
#' comes back larger than the gain you expect, the evaluation cannot answer the
#' question and a null result will mean nothing. Reporting the minimum
#' detectable effect alongside a null finding is what separates "the models are
#' equivalent" from "this evaluation was too small to tell".
#'
#' @inheritParams ev_power
#' @param n_items Number of questions available.
#'
#' @return An `evaluatellm_mde` object with elements `mde`, `n_items`, `df`,
#'   `n_effective`, `sd_diff`, `power`, `alpha`, `design_effect`, and `icc`.
#'
#' @examples
#' # 500 questions, binary scoring, models correlated at 0.7
#' ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#'
#' # Same questions, but clustered 8 to a passage: the MDE is 1.7 times as large
#' ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7,
#'        icc = 0.25, cluster_size = 8)
#'
#' @family planning
#' @export
ev_mde <- function(n_items, sd_diff = NULL, pilot = NULL, p_a = NULL, p_b = NULL,
                   correlation = NULL, power = 0.8, alpha = 0.05,
                   icc = 0, cluster_size = 1) {
  if (!is.numeric(n_items) || length(n_items) != 1L || n_items < 2) {
    cli_abort("{.arg n_items} must be a single number of at least 2.")
  }
  validate_prob(power, "power")
  validate_prob(alpha, "alpha")

  s <- resolve_sd_diff(sd_diff, pilot, p_a, p_b, correlation)
  deff <- design_effect(icc, cluster_size)
  check_pilot_icc(s, icc)
  n_eff <- n_items / deff

  df <- power_df(n_items, cluster_size)
  if (df < 1) {
    cli_abort("{.arg n_items} must span at least 2 clusters of {.arg cluster_size}.")
  }
  # Non-centrality at which the two-sided t test reaches the target power.
  tcrit <- stats::qt(alpha / 2, df, lower.tail = FALSE)
  f <- function(ncp) stats::pt(tcrit, df, ncp = ncp, lower.tail = FALSE) - power
  # Few items and a small alpha need more than 100, so let the range grow
  ncp <- stats::uniroot(f, c(0, 100), tol = 1e-12, extendInt = "upX")$root
  mde <- ncp * s$sd / sqrt(n_eff)

  out <- list(
    mde           = mde,
    n_items       = n_items,
    df            = df,
    n_effective   = n_eff,
    sd_diff       = s$sd,
    sd_source     = s$source,
    power         = power,
    alpha         = alpha,
    design_effect = deff,
    icc           = icc,
    cluster_size  = cluster_size
  )
  new_ev_result(out, "evaluatellm_mde")
}

#' @export
print.evaluatellm_power <- function(x, ...) {
  cat("\nEvaluation size required\n\n")
  cat("  Questions      ", x$n_items, "\n", sep = "")
  if (!is.na(x$n_clusters)) {
    cat("  Clusters       ", x$n_clusters, " of ", x$cluster_size, "\n", sep = "")
  }
  cat("\n  To detect      ", fmt(x$delta), "\n", sep = "")
  cat("  SD of diff     ", fmt(x$sd_diff), " (", x$sd_source, ")\n", sep = "")
  cat("  Power          ", format(100 * x$power), "%\n", sep = "")
  cat("  Alpha          ", x$alpha, " two-sided\n", sep = "")
  cat("  Test           paired t on ", fmt(x$df, 0), " df\n", sep = "")
  if (x$design_effect > 1) {
    cat("  Design effect  ", fmt(x$design_effect, 2), " (ICC ", x$icc,
        ", ", x$cluster_size, " per cluster)\n", sep = "")
    cat("\n  Clustering costs ", ceiling(x$n_items - x$n_items / x$design_effect),
        " extra questions.\n", sep = "")
  }
  cat("\n")
  invisible(x)
}

#' @export
print.evaluatellm_mde <- function(x, ...) {
  cat("\nMinimum detectable effect\n\n")
  cat("  MDE            ", fmt(x$mde), "\n", sep = "")
  cat("\n  Questions      ", x$n_items, sep = "")
  if (x$design_effect > 1) {
    cat(" (effective ", fmt(x$n_effective, 0), ")", sep = "")
  }
  cat("\n")
  cat("  SD of diff     ", fmt(x$sd_diff), " (", x$sd_source, ")\n", sep = "")
  cat("  Power          ", format(100 * x$power), "%\n", sep = "")
  cat("  Alpha          ", x$alpha, " two-sided\n", sep = "")
  cat("  Test           paired t on ", fmt(x$df, 0), " df\n", sep = "")
  if (x$design_effect > 1) {
    cat("  Design effect  ", fmt(x$design_effect, 2), "\n", sep = "")
  }
  cat("\n  A true difference below ", fmt(x$mde),
      " will usually be missed.\n\n", sep = "")
  invisible(x)
}
