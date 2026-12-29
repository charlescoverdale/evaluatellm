# Checks on arguments ------------------------------------------------------

is_number <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x)

validate_level <- function(level) {
  if (!is_number(level) || level <= 0 || level >= 1) {
    cli_abort("{.arg level} must be a single number strictly between 0 and 1, such as 0.95.")
  }
  level
}

validate_scores <- function(x, arg = "score") {
  if (is.logical(x)) x <- as.numeric(x)
  if (!is.numeric(x)) {
    cli_abort(c(
      "{.arg {arg}} must be numeric or logical, not {.cls {class(x)[1]}}.",
      i = "Turn grades into numbers first, such as 1 for right and 0 for wrong."
    ))
  }
  if (length(x) == 0L) cli_abort("{.arg {arg}} is empty.")
  if (any(!is.finite(x))) {
    cli_abort(c(
      "{.arg {arg}} has {sum(!is.finite(x))} missing or infinite value{?s}.",
      i = "Leave those rows out, or give them a score, before you start."
    ))
  }
  as.numeric(x)
}

validate_positive <- function(x, arg) {
  if (!is_number(x) || x <= 0) cli_abort("{.arg {arg}} must be a single positive number.")
  x
}

validate_whole <- function(x, arg, min) {
  if (!is_number(x) || x < min || x != round(x)) {
    cli_abort("{.arg {arg}} must be a single whole number of at least {min}.")
  }
  x
}

# A probability typed as a percentage, such as power = 80, is an error.
validate_prob <- function(x, arg) {
  if (!is_number(x) || x <= 0 || x >= 1) {
    cli_abort("{.arg {arg}} must be a single number strictly between 0 and 1.")
  }
  x
}

# ev_score() and ev_paired() switch clustering on and off here. A column name
# would otherwise be read as FALSE.
validate_cluster_switch <- function(cluster) {
  if (!isTRUE(cluster) && !isFALSE(cluster)) {
    cli_abort(c(
      "{.arg cluster} must be {.code TRUE} or {.code FALSE}.",
      i = "To name the column that holds the clusters, use {.code as_eval(data, cluster = <column>)} first."
    ))
  }
  cluster
}

# The variance of a mean ---------------------------------------------------

# Every interval in the package starts here. Without clusters it is the usual
# var / n on n - 1 degrees of freedom. With clusters it is the CR2 variance with
# Satterthwaite degrees of freedom (Pustejovsky and Tipton 2018), which has a
# closed form for a mean. With m[g] questions in cluster g, the square of each
# cluster's sum of deviations is scaled by 1 / (1 - m[g] / n).
# For clusters of equal size that is G / (G - 1) on G - 1 degrees of freedom.
mean_var <- function(score, cluster = NULL) {
  n <- length(score)
  if (is.null(cluster)) {
    return(list(var = stats::var(score) / n, df = n - 1, n_clusters = NA_integer_))
  }
  id <- match(cluster, unique(cluster))
  m <- tabulate(id)
  G <- length(m)
  if (G < 2L) {
    cli_abort(c(
      "Need at least 2 clusters, found {G}.",
      i = "Clusters are the independent draws, so one cluster gives no measure of the sampling error."
    ))
  }
  sums <- as.numeric(rowsum(score - mean(score), id))
  a <- 1 / (1 - m / n)
  # The variance is a quadratic form in independent draws with matrix entries
  # sqrt(a[g] a[h]) * (m[g] * (g == h) - m[g] * m[h] / n), so the degrees of
  # freedom are trace^2 / trace of the square.
  df <- n^2 / (sum(a^2 * (m^2 - 2 * m^3 / n)) + sum(a * m^2)^2 / n^2)
  list(var = sum(a * sums^2) / n^2, df = df, n_clusters = G)
}

# 0.9 - 0.8 and 0.8 - 0.7 differ by 1e-16, so a standard error at the level of
# rounding error is zero, not a sign of great precision.
drop_rounding <- function(se, score) {
  if (is.finite(se) && se < 1e-12 * max(abs(score))) 0 else se
}

p_from_t <- function(t, df) {
  if (!is.finite(t) || !is.finite(df) || df <= 0) return(NA_real_)
  2 * stats::pt(-abs(t), df = df)
}

# Wilson score interval for a proportion.
wilson_ci <- function(x, n, level = 0.95) {
  z <- stats::qnorm(1 - (1 - level) / 2)
  p <- x / n
  d <- 1 + z^2 / n
  centre <- (p + z^2 / (2 * n)) / d
  half <- z / d * sqrt(p * (1 - p) / n + z^2 / (4 * n^2))
  c(max(0, centre - half), min(1, centre + half))
}

is_pass_fail <- function(x) all(x %in% c(0, 1))

# Two intervals that must not pass without comment. A standard error of zero
# claims certainty. And an interval for a pass rate that runs past 0 or 1 comes
# from too few questions or clusters for the normal approximation.
#
# `pass_fail`: is the estimate a pass rate? `n_wilson`: the number of independent
# pass or fail scores behind it, when a Wilson interval would be right.
warn_interval <- function(est, se, half, level, what = "score", same = TRUE,
                          pass_fail = FALSE, n_wilson = NULL) {
  lo <- est - half
  hi <- est + half
  if (is.finite(se) && se == 0) {
    why <- if (same) paste("Every", what, "is the same.") else
      paste("The mean", what, "is the same in every cluster.")
    w <- if (!is.null(n_wilson)) wilson_ci(est * n_wilson, n_wilson, level)
    cli_warn(c(
      "The standard error is zero, so the interval has no width.",
      i = "{why} That does not make the estimate certain.",
      i = if (!is.null(w)) {
        "The {100 * level}% Wilson interval on the same scores is {fmt_ci(w[1], w[2])}."
      }
    ))
  } else if (pass_fail && is.finite(lo) && (lo < 0 || hi > 1)) {
    cli_warn(c(
      "The interval {fmt_ci(lo, hi)} runs past 0 or 1, which a pass rate cannot.",
      i = "There are too few questions or clusters for this method. Treat the interval as uninformative."
    ))
  }
  invisible(NULL)
}

# Printing -----------------------------------------------------------------

fmt <- function(x, digits = 4) formatC(x, digits = digits, format = "f")

fmt_ci <- function(lo, hi, digits = 4) {
  paste0("[", fmt(lo, digits), ", ", fmt(hi, digits), "]")
}

# Degrees of freedom are whole unless clusters differ in size
fmt_df <- function(df) {
  if (abs(df - round(df)) < 1e-6) format(round(df)) else fmt(df, 1)
}

p_note <- function(p) {
  if (is.na(p)) return("")
  if (p < 0.001) return(" (p < 0.001)")
  paste0(" (p = ", formatC(p, digits = 3, format = "f"), ")")
}

new_ev_result <- function(x, class) structure(x, class = c(class, "ev_result"))

`%||%` <- function(x, y) if (is.null(x)) y else x
