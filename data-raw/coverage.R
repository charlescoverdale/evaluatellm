# How often do the intervals and tests hold? Built to break them: few clusters,
# very uneven clusters, scores that are all 0 or 1, few labels, a judge that errs
# one way. The figures in the help pages come from here.
#
#   Rscript data-raw/coverage.R exact clusters judge ...
#
# Each part takes a minute or a few. The sampling error of a 95% coverage from 2,000
# runs is 0.5 points.
library(evaluatellm)
q <- suppressWarnings
part <- commandArgs(TRUE)
pct <- function(x) sprintf("%5.1f", 100 * x)
hold <- function(r, truth) r$conf_low <= truth && r$conf_high >= truth
ev <- function(s, cl = NULL, m = NULL, q = seq_along(s)) {
  d <- data.frame(s = s, q = q, m = m %||% "m")
  if (is.null(cl)) return(as_eval(d, score = s, item = q, model = m))
  d$cl <- cl
  as_eval(d, score = s, item = q, model = m, cluster = cl)
}
`%||%` <- function(a, b) if (is.null(a)) b else a
sizes <- list(
  "8 each"     = function(G) rep(8, G),
  "uneven"     = function(G) pmax(1, round(exp(rnorm(G, log(5), 1)))),
  "one is half" = function(G) c(rep(4, G - 1), 4 * (G - 1))
)
# The pass rate when each cluster shifts the log odds by a standard normal
rate <- function(b) integrate(function(u) plogis(b + u) * dnorm(u), -8, 8)$value

if ("exact" %in% part) {
  cat("\nPass rate, t interval: exact coverage\n")
  one <- function(n, p) {
    x <- 0:n; h <- x / n
    sum(dbinom(x, n, p)[abs(h - p) <= qt(0.975, n - 1) * sqrt(h * (1 - h) / (n - 1)) + 1e-12])
  }
  for (n in c(20, 50, 100, 500)) cat(n, pct(sapply(c(0.5, 0.7, 0.9, 0.95, 0.99), one, n = n)), "\n")
  stopifnot(hold(ev_score(rep(1:0, c(90, 10))), 0.85), !hold(ev_score(rep(1:0, c(90, 10))), 0.83))

  cat("\nPaired test, pass or fail, no true difference: largest exact size while the models disagree on up to half of the questions\n")
  size <- function(n, d) sum(vapply(0:n, function(k) {
    a <- 0:k; gap <- (2 * a - k) / n
    se <- sqrt(pmax(k / n - gap^2, 0) / (n - 1))
    dbinom(k, n, d) * sum(dbinom(a, k, 0.5) * (abs(gap) > qt(0.975, n - 1) * se + 1e-12))
  }, 0))
  for (n in c(20, 25, 50, 100, 200)) cat(n, pct(max(sapply(seq(0.01, 0.5, 0.01), size, n = n))),
                                        " on every question", pct(size(n, 1)), "\n")

  cat("\nUnpaired test, no true difference: exact size at pass rates 0.5, 0.8, 0.9, 0.95\n")
  size2 <- function(n1, n2, p) {
    g <- expand.grid(a = 0:n1, b = 0:n2); w <- dbinom(g$a, n1, p) * dbinom(g$b, n2, p)
    pa <- g$a / n1; pb <- g$b / n2; va <- pa * (1 - pa) / (n1 - 1); vb <- pb * (1 - pb) / (n2 - 1)
    df <- (va + vb)^2 / (va^2 / (n1 - 1) + vb^2 / (n2 - 1)); df[is.nan(df)] <- 1
    sum(w[abs(pa - pb) > qt(0.975, df) * sqrt(va + vb) + 1e-12])
  }
  for (n in list(c(50, 50), c(100, 100), c(500, 50), c(200, 20)))
    cat(n, pct(sapply(c(0.5, 0.8, 0.9, 0.95), size2, n1 = n[1], n2 = n[2])), "\n")
  worst <- sapply(c(8, 25, 30:60, 80, 100), function(n) c(n, max(sapply(seq(0.05, 0.95, 0.05), size2, n1 = n, n2 = n))))
  cat("as many questions for each model, the largest at any rate:", paste0(worst[1, 1:2], ": ", pct(worst[2, 1:2])),
      " above 6% last at", max(worst[1, worst[2, ] > 0.06]), "\n")
}

if ("clusters" %in% part) {
  cat("\nPass rate with clusters: coverage of ev_score()\n"); set.seed(1); truth <- rate(0.6)
  for (nm in names(sizes)) for (G in c(5, 10, 20, 40)) {
    h <- replicate(4000, { cl <- rep(seq_len(G), sizes[[nm]](G)); u <- rnorm(G)
      y <- rbinom(length(cl), 1, plogis(0.6 + u[cl]))
      # Without the correction: the usual clustered variance times G / (G - 1), t on G - 1
      plain <- sqrt(sum(rowsum(y - mean(y), cl)^2) * G / (G - 1)) / length(y)
      c(hold(q(ev_score(ev(y, cl))), truth), abs(mean(y) - truth) <= qt(0.975, G - 1) * plain) })
    cat(nm, G, pct(mean(h[1, ])), " uncorrected", pct(mean(h[2, ])), "\n")
  }
  # A high pass rate: each cluster draws its own rate from a beta distribution, icc 0.3
  cat("rate 0.9, icc 0.3, 8 questions in each of 20, 40 and 100 clusters", pct(sapply(c(20, 40, 100), function(G)
    mean(replicate(4000, { cl <- rep(seq_len(G), each = 8)
      hold(q(ev_score(ev(rbinom(8 * G, 1, rbeta(G, 0.9 * 7 / 3, 0.1 * 7 / 3)[cl]), cl))), 0.9) })))), "\n")
}

if ("clusters2" %in% part) {
  cat("\nTwo models, clusters, no true difference: how often p < 0.05\n"); set.seed(2)
  for (nm in names(sizes)) for (G in c(6, 20)) {
    p <- replicate(1000, {
      cl <- rep(seq_len(G), sizes[[nm]](G)); n <- length(cl); u <- rnorm(G); v <- matrix(rnorm(2 * G, 0, 0.7), G)
      s <- c(rbinom(n, 1, plogis(0.6 + u[cl] + v[cl, 1])), rbinom(n, 1, plogis(0.6 + u[cl] + v[cl, 2])))
      m <- rep(c("a", "b"), each = n)
      w <- c(rbinom(n, 1, plogis(0.6 + u[cl])), rbinom(n, 1, plogis(0.6 + rnorm(G)[cl])))
      c(q(ev_paired(ev(s, c(cl, cl), m, rep(seq_len(n), 2))))$p_value,
        q(ev_unpaired(ev(w, c(cl, cl + G), m)))$p_value) })
    cat(nm, G, "paired", pct(mean(p[1, ] < 0.05, na.rm = TRUE)), "unpaired", pct(mean(p[2, ] < 0.05, na.rm = TRUE)), "\n")
  }
}

if ("reference" %in% part) {
  cat("\nev_variance_reduction(): coverage\n"); set.seed(3)
  t1 <- rate(1); t2 <- rate(0.6)
  run <- function(n, cl = NULL) {
    h <- if (is.null(cl)) rnorm(n) else rnorm(max(cl))[cl]
    s <- c(rbinom(n, 1, plogis(1 + h)), rbinom(n, 1, plogis(0.6 + h)))
    if (length(unique(s[-seq_len(n)])) < 2) return(NA)
    e <- ev(s, if (!is.null(cl)) c(cl, cl), rep(c("a", "b"), each = n), rep(seq_len(n), 2))
    hold(q(ev_variance_reduction(e, "a", "b", mu_reference = t2)), t1)
  }
  for (n in c(10, 20, 50, 200)) cat(n, "questions", pct(mean(replicate(1000, run(n)), na.rm = TRUE)), "\n")
  for (nm in names(sizes)) for (G in c(5, 10, 40)) {
    cat(nm, G, pct(mean(replicate(700, { m <- sizes[[nm]](G); run(sum(m), rep(seq_len(G), m)) }), na.rm = TRUE)), "\n")
  }
}

if ("useless" %in% part) {
  cat("\nev_judge_debias() with a useless judge: variance against the human labels alone\n"); set.seed(9)
  for (n in c(20, 50)) {
    x <- replicate(20000, { t <- rnorm(n); j <- rnorm(n); l <- cov(t, j) / var(j); c(mean(t) - l * mean(j), mean(t)) })
    cat(n, "labels", round(var(x[1, ]) / var(x[2, ]), 3), "\n")
  }
}

judge_run <- function(n, N, p, pass_right, pass_wrong) {
  t <- rbinom(N, 1, p); j <- rbinom(N, 1, ifelse(t == 1, pass_right, pass_wrong))
  q(ev_judge_debias(j, replace(t, (n + 1):N, NA)))
}
if ("judge" %in% part) {
  cat("\nev_judge_debias(): coverage at 20, 50, 100, 200 and 500 labels\n"); set.seed(4)
  cases <- list("errs both ways, 0.6" = c(0.6, 0.9, 0.15), "passes 5% of wrong answers, 0.6" = c(0.6, 1, 0.05),
                "passes 30% of wrong answers, 0.6" = c(0.6, 1, 0.3), "errs both ways, 0.9" = c(0.9, 0.9, 0.15))
  for (nm in names(cases)) {
    k <- cases[[nm]]
    cat(nm, pct(sapply(c(20, 50, 100, 200, 500), function(n)
      mean(replicate(2000, hold(judge_run(n, 3000, k[1], k[2], k[3]), k[1]))))), "\n")
  }
  # A judge that people rarely catch: more answers make the interval narrower, not better
  cat("passes 5% of wrong answers, 0.6, and 100,000 answers", pct(sapply(c(20, 50, 100, 200), function(n)
    mean(replicate(1000, hold(judge_run(n, 1e5, 0.6, 1, 0.05), 0.6))))), "\n")
  cat("continuous scores, 10 and 20 labels", pct(sapply(c(10, 20), function(n) mean(replicate(2000, {
    t <- rnorm(1000); hold(q(ev_judge_debias(0.8 * t + 0.6 * rnorm(1000), replace(t, (n + 1):1000, NA))), 0) })))), "\n")
  cat("passes 95% of right and 10% of wrong answers, 0.9", pct(sapply(c(20, 50, 100, 200), function(n)
    mean(replicate(2000, hold(judge_run(n, 3000, 0.9, 0.95, 0.1), 0.9))))), "\n")
}
if ("judge2" %in% part) {
  cat("\nev_judge_debias() with 100 groups of 10 answers, 20 groups labelled: coverage\n"); set.seed(5); truth <- rate(0.6)
  g <- rep(1:100, each = 10)
  h <- replicate(2000, {
    u <- rnorm(100); t <- rbinom(1000, 1, plogis(0.6 + u[g])); j <- rbinom(1000, 1, ifelse(t == 1, 0.9, 0.3))
    lab <- g <= 20
    avg <- function(x) as.numeric(rowsum(x, g)) / 10
    c(hold(q(ev_judge_debias(j, ifelse(lab, t, NA))), truth),
      hold(q(ev_judge_debias(avg(j), replace(avg(t), 21:100, NA))), truth)) })
  cat("answer by answer", pct(mean(h[1, ])), " group averages", pct(mean(h[2, ])), "\n")

  cat("\nev_judge_power(): standard error wanted, and the one that comes out\n")
  for (se in c(0.1, 0.05, 0.02)) {
    n <- ev_judge_power(5000, 0.8, target_se = se, sd_gold = 1)$n_labels
    est <- replicate(10000, { t <- rnorm(5000); q(ev_judge_debias(0.8 * t + 0.6 * rnorm(5000), replace(t, (n + 1):5000, NA)))$estimate })
    cat(se, "labels", n, "actual", round(sd(est), 4), "\n")
  }
  cat("\nev_judge_power(target_mde = ): the power that comes out, asking for 80%\n")
  finds <- function(j, gold, value) { r <- q(ev_judge_debias(j, gold)); !hold(r, value) }
  for (z in list(c(0.8, 0.8), c(0.8, 0.4), c(0.5, 0.5), c(0.8, 0.2))) {
    n <- ev_judge_power(5000, z[1], target_mde = z[2], sd_gold = 1)$n_labels
    cat("scale, correlation", z[1], "difference", z[2], "labels", n, pct(mean(replicate(4000, { t <- rnorm(5000)
      finds(z[1] * t + sqrt(1 - z[1]^2) * rnorm(5000), replace(t, (n + 1):5000, NA), z[2]) }))), "\n")
  }
  for (z in list(c(0.62, 0.2), c(0.62, 0.1), c(0.8, 0.1))) {   # a judge that passes 95% of right and 30% of wrong answers
    p <- z[1]; pass <- 0.95 * p + 0.3 * (1 - p); r <- 0.65 * sqrt(p * (1 - p) / (pass * (1 - pass)))
    n <- ev_judge_power(5000, r, target_mde = z[2], sd_gold = sqrt(p * (1 - p)))$n_labels
    x <- replicate(4000, { t <- rbinom(5000, 1, p); j <- rbinom(5000, 1, ifelse(t == 1, 0.95, 0.3)); g <- replace(t, (n + 1):5000, NA)
      c(finds(j, g, p - z[2]), finds(j, g, p + z[2])) })
    cat("pass or fail, rate", p, "difference", z[2], "labels", n, "from below", pct(mean(x[1, ])), " from above", pct(mean(x[2, ])), "\n")
  }
}

if ("multi" %in% part) {
  cat("\nev_multi(), 8 tasks, no true difference: any false win (Holm), and coverage of the average\n"); set.seed(6)
  task <- function(n, gap = 0) {
    h <- rnorm(n); s <- rbinom(2 * n, 1, plogis(c(0.6 + gap + h, 0.6 + h)))
    d <- s[1:n] - s[-(1:n)]; c(mean(d), sd(d) / sqrt(n), n - 1)
  }
  for (n in c(10, 20, 100)) {
    x <- replicate(1500, { z <- replicate(8, task(n)); z <- z[, z[2, ] > 0, drop = FALSE]
      r <- ev_multi(data.frame(estimate = z[1, ], se = z[2, ], df = z[3, ]))
      c(r$n_significant > 0, r$n_nominal > 0, r$pooled_conf_low <= 0 && r$pooled_conf_high >= 0) })
    cat(n, "questions: Holm", pct(mean(x[1, ])), " unadjusted", pct(mean(x[2, ])), " average", pct(mean(x[3, ])), "\n")
  }
  cat("true differences vary between tasks: coverage of their mean\n")
  x <- replicate(1500, { g <- rnorm(8, 0.3, 0.3); z <- sapply(g, task, n = 400)
    r <- ev_multi(data.frame(estimate = z[1, ], se = z[2, ], df = z[3, ])); c(r$i_squared, r$pooled_conf_low, r$pooled_conf_high) })
  truth <- mean(replicate(4000, task(2000, rnorm(1, 0.3, 0.3))[1]))
  cat("average I2", round(mean(x[1, ]), 2), "coverage", pct(mean(x[2, ] <= truth & x[3, ] >= truth)), "\n")
  cat("four marks on the same 200 questions, alike at about 0.6: coverage of the average", pct(mean(replicate(1500, {
    a <- rnorm(200) - rnorm(200)
    z <- replicate(4, { d <- 0.77 * a + 0.64 * (rnorm(200) - rnorm(200)); c(mean(d), sd(d) / sqrt(200)) })
    r <- ev_multi(data.frame(estimate = z[1, ], se = z[2, ], df = 199)); r$pooled_conf_low <= 0 && r$pooled_conf_high >= 0 }))), "\n")
}

if ("power" %in% part) {
  cat("\nPower at the size that ev_power() gives, asking for 80%\n"); set.seed(7)
  sim <- function(n, cl, sd_cl, delta) {
    h <- rnorm(n); g <- if (is.null(cl)) 0 else rnorm(max(cl), 0, sd_cl)[cl]
    d <- delta + g + rnorm(n, 0, sqrt(1 - sd_cl^2)); e <- ev(c(d, rep(0, n)), if (!is.null(cl)) c(cl, cl), rep(c("a", "b"), each = n), rep(seq_len(n), 2))
    q(ev_paired(e, "a", "b"))$p_value < 0.05
  }
  for (delta in c(0.8, 0.3)) { n <- ev_power(delta, sd_diff = 1)$n_items
    cat("no clusters,", n, "questions", pct(mean(replicate(1500, sim(n, NULL, 0, delta)))), "\n") }
  for (delta in c(0.5, 0.25)) {
    p <- ev_power(delta, sd_diff = 1, icc = 0.2, cluster_size = 8); G <- p$n_clusters
    cat("clusters of 8,", G, pct(mean(replicate(1200, sim(8 * G, rep(seq_len(G), each = 8), sqrt(0.2), delta)))), "\n")
    un <- mean(replicate(1200, { m <- pmax(1, round(exp(rnorm(G, 0, 0.8)))); m <- pmax(1, round(m * 8 * G / sum(m)))
      sim(sum(m), rep(seq_len(G), m), sqrt(0.2), delta) }))
    cat("  the same number of questions in uneven clusters", pct(un), "\n")
  }
  cat("pass or fail, rates 0.75 and 0.65, correlation 0.5: ")
  n <- ev_power(0.1, p_a = 0.75, p_b = 0.65, correlation = 0.5)$n_items
  both <- 0.75 * 0.65 + 0.5 * sqrt(0.75 * 0.25 * 0.65 * 0.35)
  z <- replicate(2000, { k <- rmultinom(1, n, c(0.75 - both, 0.65 - both, 1 - 1.4 + 2 * both)); d <- rep(c(1, -1, 0), k); t.test(d)$p.value < 0.05 })
  cat(n, "questions", pct(mean(z)), "\n")
}

if ("pilot" %in% part) {
  # Plan from a pilot whose clusters are not the size of the planned ones, then run the plan.
  cat("\nev_power(pilot = ): the power that comes out, asking for 80%, true gap 0.2 and spread 1\n"); set.seed(10)
  uneven <- function(G, mean) { m <- exp(rnorm(G, 0, 0.8)); pmax(1, round(m * mean * G / sum(m))) }
  made <- function(m, icc) { cl <- rep(seq_along(m), m); n <- length(cl)
    d <- 0.2 + rnorm(length(m), 0, sqrt(icc))[cl] + rnorm(n, 0, sqrt(1 - icc))
    ev(c(d, rep(0, n)), c(cl, cl), rep(c("a", "b"), each = n), rep(seq_len(n), 2)) }
  # For equal clusters the test is a t test on their means, so its power is known exactly
  known <- function(G, m, icc) { tc <- qt(0.975, G - 1); d <- 0.2 / sqrt((icc + (1 - icc) / m) / G)
    pt(tc, G - 1, d, lower.tail = FALSE) + pt(-tc, G - 1, d) }
  for (z in list(c(40, 8, 8), c(40, 8, 16), c(300, 2, 16), c(100, 2, 16), c(40, 16, 4))) for (icc in c(0.1, 0.3)) {
    x <- replicate(500, { p <- q(ev_power(0.2, pilot = q(ev_paired(made(rep(z[2], z[1]), icc), "a", "b")), cluster_size = z[3]))
      known(p$n_clusters, z[3], icc) })
    cat("pilot of", z[1], "clusters of", z[2], ", plan of", z[3], ", icc", icc, ": average", pct(mean(x)), " 1 in 10 below", pct(quantile(x, 0.1)), "\n")
  }
  cat("uneven clusters in the pilot and in the evaluation, icc 0.2\n")
  for (z in list(c(40, 8, 8), c(40, 4, 12))) {
    x <- replicate(700, { p <- q(ev_power(0.2, pilot = q(ev_paired(made(uneven(z[1], z[2]), 0.2), "a", "b")), cluster_size = z[3]))
      q(ev_paired(made(uneven(p$n_clusters, z[3]), 0.2), "a", "b"))$p_value < 0.05 })
    cat("pilot of", z[1], "clusters of about", z[2], ", plan of about", z[3], ": average", pct(mean(x)), "\n")
  }
}

if ("icc" %in% part) {
  cat("\nev_icc() when the truth is 0.2: middle half of the estimates\n"); set.seed(8)
  for (G in c(10, 20, 50)) { cl <- rep(seq_len(G), each = 8)
    x <- replicate(1500, ev_icc(ev(rnorm(G, 0, sqrt(0.2))[cl] + rnorm(8 * G, 0, sqrt(0.8)), cl)))
    cat(G, "clusters of 8:", round(quantile(x, c(0.25, 0.75)), 2), " mean", round(mean(x), 2), "\n") }
  cat("\nev_resample(): average estimate against the truth\n")
  x <- replicate(1500, { p <- plogis(rnorm(100)); k <- sample(1:5, 100, TRUE); id <- rep(1:100, k)
    r <- ev_resample(ev(rbinom(sum(k), 1, p[id]), q = id)); c(r$var_between, r$var_within, hold(r, 0.5)) })
  z <- plogis(rnorm(1e6)); cat("between", round(mean(x[1, ]), 4), "truth", round(var(z), 4), " within", round(mean(x[2, ]), 4), "truth", round(mean(z * (1 - z)), 4), " coverage", pct(mean(x[3, ])), "\n")
}
