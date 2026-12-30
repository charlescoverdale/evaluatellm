# What ev_power() and ev_mde() share ----------------------------------------

# The standard deviation of the difference on one question, from whichever of the
# three sources was given
find_sd_diff <- function(sd_diff, pilot, p_a, p_b, correlation) {
  given <- c(!is.null(sd_diff), !is.null(pilot), !is.null(p_a) || !is.null(p_b))
  if (sum(given) != 1L) {
    cli_abort(c(
      if (any(given)) "Give only one of {.arg sd_diff}, {.arg pilot}, or {.arg p_a} and {.arg p_b}." else
        "How much does the difference vary from question to question?",
      i = "Give {.arg sd_diff}, or a {.arg pilot} from {.fn ev_paired}, or for pass or fail scores {.arg p_a} and {.arg p_b}."
    ))
  }
  if (!is.null(correlation) && !given[3]) {
    cli_abort("{.arg correlation} is only used with {.arg p_a} and {.arg p_b}.")
  }
  if (given[1]) {
    return(list(sd = validate_positive(sd_diff, "sd_diff"), source = "supplied"))
  }
  if (given[2]) {
    if (!inherits(pilot, "evaluatellm_paired")) {
      cli_abort("{.arg pilot} must be a result from {.fn ev_paired}.")
    }
    if (is.null(pilot$sd_diff)) {
      cli_abort("{.arg pilot} was made by an older version of evaluatellm. Run {.fn ev_paired} again.")
    }
    if (pilot$sd_diff == 0) {
      cli_abort("In {.arg pilot} the difference was the same on every question, so it says nothing about how much it varies.")
    }
    return(list(sd = pilot$sd_diff, source = "pilot comparison", icc = pilot$icc,
                cluster_sizes = pilot$cluster_sizes))
  }
  rho <- correlation %||% 0
  if (!is_number(p_a) || !is_number(p_b) || min(p_a, p_b) < 0 || max(p_a, p_b) > 1) {
    cli_abort("{.arg p_a} and {.arg p_b} must each be a single number between 0 and 1.")
  }
  if (!is_number(rho) || abs(rho) > 1) {
    cli_abort("{.arg correlation} must be a single number between -1 and 1.")
  }
  check_binary_correlation(p_a, p_b, rho)
  va <- p_a * (1 - p_a)
  vb <- p_b * (1 - p_b)
  v <- va + vb - 2 * rho * sqrt(va * vb)
  if (v <= 0) cli_abort("With these values the two models never differ, so there is nothing to detect.")
  list(sd = sqrt(v), source = "binary scores")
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

# How many questions to a cluster, how alike they are, and how much that raises the
# variance of the mean. `s` comes from find_sd_diff().
#
# Say the difference on one question has variance v, of which its cluster shares icc * v.
# With m[g] questions in cluster g and n in all, the mean over the questions has variance
#   sum(m[g] * (1 - icc) * v + m[g]^2 * icc * v) / n^2
#     = v / n * (1 + (sum(m^2) / n - 1) * icc).
# sum(m^2) / n is the size of the clusters when they are equal, and mean(m) * uneven in
# general, with uneven = mean(m^2) / mean(m)^2. The plan takes `uneven` from the pilot.
plan_clusters <- function(icc, cluster_size, s) {
  if (!is.null(icc) && (!is_number(icc) || icc < 0 || icc > 1)) {
    cli_abort("{.arg icc} must be a single number between 0 and 1.")
  }
  if (!is.null(cluster_size) && (!is_number(cluster_size) || cluster_size < 1)) {
    cli_abort("{.arg cluster_size} must be a single number of at least 1.")
  }
  uneven <- 1
  # NA for a pilot without clusters, or with a single question in each
  if (is_number(s$icc)) {
    if (!is.null(icc)) {
      cli_abort(c(
        "The {.arg pilot} has clusters, so {.arg icc} is worked out from it.",
        i = "Leave {.arg icc} out. To use another value, give {.arg sd_diff} and {.arg icc} instead of {.arg pilot}."
      ))
    }
    icc <- s$icc
    pilot_size <- mean(s$cluster_sizes)
    uneven <- mean(s$cluster_sizes^2) / pilot_size^2
    cluster_size <- cluster_size %||% pilot_size
    if (icc == 0 && cluster_size > pilot_size) {
      cli_warn(c(
        "The {.arg pilot} shows no likeness between questions in a cluster, so the plan takes them as unrelated.",
        i = "It had {round(pilot_size, 1)} questions in a cluster and you plan {round(cluster_size, 1)}. A weak likeness that a small pilot misses can matter a lot in larger clusters."
      ))
    }
  } else {
    cluster_size <- cluster_size %||% 1
    if (is.null(icc) && cluster_size > 1) {
      cli_warn(c(
        "{.arg cluster_size} is {cluster_size} but {.arg icc} is missing, so the plan takes questions in a cluster as unrelated.",
        i = "If they are alike, it asks for too few. Give {.arg icc}, or a {.arg pilot} with clusters. If they are not, set {.code icc = 0}."
      ))
    }
    icc <- icc %||% 0
    if (icc > 0 && cluster_size == 1) {
      cli_warn(c(
        "{.arg icc} has no effect because {.arg cluster_size} is 1.",
        i = "Give the number of questions in each cluster in {.arg cluster_size}."
      ))
    }
  }
  list(icc = icc, size = cluster_size,
       deff = if (cluster_size > 1) 1 + (cluster_size * uneven - 1) * icc else 1)
}

# How many standard errors from zero the true difference must be for the two-sided t
# test to find it with this power: from the noncentral t distribution, as
# stats::power.t.test() does it (strict = FALSE).
needed_ncp <- function(power, alpha, df) {
  if (power <= alpha / 2) {
    cli_abort("{.arg power} must be more than half of {.arg alpha}: with no true difference the test has that much.")
  }
  tcrit <- stats::qt(alpha / 2, df, lower.tail = FALSE)
  f <- function(ncp) stats::pt(tcrit, df, ncp = ncp, lower.tail = FALSE) - power
  # Few questions and a small alpha need more than 100, so let the range grow
  stats::uniroot(f, c(0, 100), tol = 1e-12, extendInt = "upX")$root
}

# The smallest whole number from `lo` up for which `ok()` holds, when it holds for every
# number after that. NA if it does not hold at `hi`.
smallest_whole <- function(ok, lo, hi = Inf) {
  if (!is.finite(hi)) {
    hi <- lo
    while (!ok(hi)) {
      hi <- 2 * hi
      if (hi > 1e12) cli_abort("The number needed is above 1e12.")
    }
  }
  if (!ok(hi)) return(NA_integer_)
  while (hi > lo) {
    mid <- floor((lo + hi) / 2)
    if (ok(mid)) hi <- mid else lo <- mid + 1
  }
  hi
}

#' How Many Questions Are Needed?
#'
#' Works out how many questions two models must both answer for a real difference of
#' a given size to be found. Do this before you run the evaluation.
#'
#' It finds the smallest number at which the test in [ev_paired()] has the power you
#' ask for, as [stats::power.t.test()] does. Miller (2024, equation 9) uses the
#' normal distribution, which asks for about two questions fewer at the 5% level.
#' If questions come in clusters, the number is multiplied by
#' `1 + (cluster_size - 1) * icc` and rounded up to whole clusters, and the degrees of
#' freedom are the number of clusters less one.
#'
#' The answer depends most on how much the *difference* between the models varies
#' from question to question. The best source is a small pilot, given in `pilot`.
#' For pass or fail scores you can give the two pass rates and their correlation
#' instead.
#'
#' @section Planning from a pilot:
#' If the pilot has clusters, `icc` is worked out from it. Its clusters need not be the
#' size you plan: give that in `cluster_size`. Uneven clusters are taken to be as
#' uneven in the real evaluation. Ask each question as many times in the pilot as you
#' will later, because the average of several answers varies less than one answer.
#'
#' A small pilot gives a rough number. In simulations asking for 80%, plans from
#' pilots of 40 clusters of 8 had a power of 78 to 79% on average, but one in ten had
#' less than 62 to 68%. The further the planned size is from the pilot's, the rougher
#' it gets. From pilots of 100 clusters of 2, plans for clusters of 16 had 75 to 78% on
#' average, and one in ten had less than 45 to 61%.
#'
#' @section How far to trust the number:
#' In simulations asking for 80%, the power came out at 80 to 83%, with and
#' without clusters of equal size. With `icc` given by hand and the same number of
#' questions in clusters of very uneven size it was 69 to 73%, and from a `pilot` in
#' which a few clusters held most of the questions 72 to 77%. Ask for more if yours are
#' uneven.
#'
#' @param delta The difference you want to find, on the scale of the scores: 0.02
#'   for two percentage points of pass or fail scores.
#' @param sd_diff Standard deviation of the difference on one question. Give this,
#'   or `pilot`, or `p_a` and `p_b`.
#' @param pilot A result from [ev_paired()].
#' @param p_a,p_b Pass rates you expect. They are only used to work out how much the
#'   difference varies.
#' @param correlation Correlation between the two models' scores, used with `p_a`
#'   and `p_b`. The default, 0, is the cautious choice. At 0.7 you need less than
#'   half the questions you need at 0.3, so take it from a pilot if you can.
#' @param power Chance of finding the difference if it is real.
#' @param alpha Chance of finding one that is not there (two-sided).
#' @param icc How alike the *differences* are within a cluster. It can be much lower
#'   than for the scores themselves. Leave it out when `pilot` has clusters. To work
#'   it out yourself, use [ev_icc()] as in the examples.
#' @param cluster_size Questions in each cluster of the evaluation you plan. Left out,
#'   it is the average in `pilot` if that has clusters, and otherwise 1.
#'
#' @return An `evaluatellm_power` object: a list with `n_items`, `n_clusters`
#'   (`NA` without clusters), `df`, `delta`, `sd_diff`, `sd_source`, `power`,
#'   `alpha`, `design_effect` (how many times as many questions the clusters take),
#'   `icc` and `cluster_size`.
#'
#' @references
#' Kish, L. (1965). \emph{Survey Sampling}. Wiley. For the design effect of clusters,
#' `1 + (cluster_size - 1) * icc`.
#'
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' @examples
#' # To find a gain of two points between models that pass about 70% of questions
#' ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#'
#' # The same, with 8 questions on each passage
#' ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7,
#'          icc = 0.05, cluster_size = 8)
#'
#' # The icc to use is that of the differences in a pilot (simulated here)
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
                     icc = NULL, cluster_size = NULL) {
  if (!is_number(delta) || delta == 0) cli_abort("{.arg delta} must be a single number other than 0.")
  if (is.null(sd_diff) && is.null(pilot) && abs(delta) > 1) {
    cli_abort(c(
      "{.arg delta} is {delta}, but pass or fail scores cannot differ by more than 1.",
      i = "Write two percentage points as {.code 0.02}."
    ))
  }
  validate_prob(power, "power")
  validate_prob(alpha, "alpha")

  s <- find_sd_diff(sd_diff, pilot, p_a, p_b, correlation)
  cl <- plan_clusters(icc, cluster_size, s)

  # Whole clusters, each of `size` questions: without clusters, that is one question
  k <- smallest_whole(lo = 2, function(k) {
    ncp <- abs(delta) / s$sd * sqrt(k * cl$size / cl$deff)
    stats::pt(stats::qt(alpha / 2, k - 1, lower.tail = FALSE), k - 1, ncp = ncp,
              lower.tail = FALSE) >= power
  })

  out <- list(
    # 27 clusters of 7 / 3 questions are 63, but 27 * (7 / 3) is a hair above
    n_items       = ceiling(k * cl$size - 1e-6),
    n_clusters    = if (cl$size > 1) k else NA_integer_,
    df            = k - 1,
    delta         = delta,
    sd_diff       = s$sd,
    sd_source     = s$source,
    power         = power,
    alpha         = alpha,
    design_effect = cl$deff,
    icc           = cl$icc,
    cluster_size  = cl$size
  )
  new_ev_result(out, "evaluatellm_power")
}

#' What Is the Smallest Difference an Evaluation Can Find?
#'
#' The reverse of [ev_power()]: given the number of questions you have, the smallest
#' true difference you have a good chance of finding.
#'
#' Look at this before you run an evaluation. If the answer is larger than the gain
#' you expect, finding nothing will say little about the models. Report it beside
#' any result that finds no difference. Miller (2024, equation 10) gives the same
#' calculation with the normal distribution.
#'
#' @inheritParams ev_power
#' @param n_items Number of questions.
#'
#' @return An `evaluatellm_mde` object: a list with `mde`, `n_items`, `df`,
#'   `n_effective` (the number of independent questions that would say as much),
#'   `sd_diff`, `sd_source`, `power`, `alpha`, `design_effect`, `icc` and
#'   `cluster_size`.
#'
#' @references
#' Kish, L. (1965). \emph{Survey Sampling}. Wiley. For the design effect of clusters,
#' `1 + (cluster_size - 1) * icc`.
#'
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' @examples
#' ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#'
#' # The same number of questions, 8 on each passage
#' ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7,
#'        icc = 0.05, cluster_size = 8)
#'
#' @family planning
#' @export
ev_mde <- function(n_items, sd_diff = NULL, pilot = NULL, p_a = NULL, p_b = NULL,
                   correlation = NULL, power = 0.8, alpha = 0.05,
                   icc = NULL, cluster_size = NULL) {
  validate_whole(n_items, "n_items", 2)
  validate_prob(power, "power")
  validate_prob(alpha, "alpha")

  s <- find_sd_diff(sd_diff, pilot, p_a, p_b, correlation)
  cl <- plan_clusters(icc, cluster_size, s)
  n_eff <- n_items / cl$deff

  df <- n_items / cl$size - 1
  if (df < 1) {
    cli_abort("{.arg n_items} must span at least 2 clusters of {round(cl$size, 1)} questions.")
  }

  out <- list(
    mde           = needed_ncp(power, alpha, df) * s$sd / sqrt(n_eff),
    n_items       = n_items,
    df            = df,
    n_effective   = n_eff,
    sd_diff       = s$sd,
    sd_source     = s$source,
    power         = power,
    alpha         = alpha,
    design_effect = cl$deff,
    icc           = cl$icc,
    cluster_size  = cl$size
  )
  new_ev_result(out, "evaluatellm_mde")
}

#' @export
print.evaluatellm_power <- function(x, ...) {
  cat("\nQuestions needed: ", format(x$n_items, big.mark = ",", scientific = FALSE), "\n\n", sep = "")
  print_plan(x)
  cat("  To find a difference of  ", fmt(x$delta), "\n\n", sep = "")
  invisible(x)
}

#' @export
print.evaluatellm_mde <- function(x, ...) {
  cat("\nSmallest difference you can expect to find: ", fmt(x$mde), "\n\n", sep = "")
  cat("  Questions                ", x$n_items, "\n", sep = "")
  print_plan(x)
  cat("\n")
  invisible(x)
}

print_plan <- function(x) {
  if (x$cluster_size > 1) {
    # The smallest number of clusters that holds the questions, when the average size
    # need not be whole: 83 clusters of 7.175 hold 596
    k <- x$n_clusters %||% (floor((x$n_items - 1) / x$cluster_size + 1e-6) + 1)
    cat("  Clusters                 ", k, " of ",
        format(round(x$cluster_size, 1)), if (x$design_effect > 1) {
          paste0(", which takes ", fmt(x$design_effect, 2), " times as many questions")
        }, "\n", sep = "")
  }
  cat("  Spread of the difference ", fmt(x$sd_diff), " (", x$sd_source, ")\n", sep = "")
  cat("  Power                    ", format(100 * x$power), "%, at the ",
      format(100 * x$alpha), "% level\n", sep = "")
}
