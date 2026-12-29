# The package against established ones, on the same data. The numbers recorded in
# tests/testthat come from here. Needs clubSandwich, sandwich, lme4, survey, pwr,
# ipd, metafor and ICC, which the package itself does not use.
library(evaluatellm)
same <- function(what, a, b, tol = 1e-6) cat(if (isTRUE(all.equal(as.numeric(a), as.numeric(b), tolerance = tol))) "same     " else "DIFFERENT", what, signif(as.numeric(a), 7), "|", signif(as.numeric(b), 7), "\n")

set.seed(1)
size <- c(1, 2, 3, 5, 8, 13, 21, 40)
cl <- rep(1:8, size)
d <- data.frame(q = seq_along(cl), cl = cl, a = rbinom(93, 1, plogis(0.4 + rnorm(8)[cl])))
d$b <- rbinom(93, 1, plogis(rnorm(8)[cl]))
two <- data.frame(q = rep(d$q, 2), cl = rep(d$cl, 2), m = rep(c("a", "b"), each = 93), s = c(d$a, d$b))
e <- as_eval(two, score = s, item = q, model = m, cluster = cl)

club <- function(y, id) { f <- lm(y ~ 1); V <- clubSandwich::vcovCR(f, cluster = id, type = "CR2")
  unlist(clubSandwich::coef_test(f, V, test = "Satterthwaite")[c("SE", "df_Satt", "p_Satt")]) }
r <- ev_cluster(e, "a"); k <- club(d$a, d$cl)
same("ev_cluster() and clubSandwich, uneven clusters", c(r$se, r$df), k[1:2])
r <- ev_paired(e, "a", "b"); k <- club(d$a - d$b, d$cl)
same("ev_paired() and clubSandwich", c(r$se, r$df, r$p_value), k)
s <- plogis(rnorm(12))[rep(1:12, each = 6)] > runif(72)
g <- as_eval(data.frame(q = 1:72, cl = rep(1:12, each = 6), s = s), score = s, item = q, cluster = cl)
same("ev_score() and sandwich, equal clusters", ev_score(g)$se,
     sqrt(sandwich::vcovCL(lm(g$score ~ 1), cluster = g$cluster, type = "HC0", cadjust = TRUE)))
same("ev_score() and survey, equal clusters", ev_score(g)$se,
     survey::SE(survey::svymean(~score, survey::svydesign(~cluster, data = as.data.frame(g), weights = ~1))))
v <- as.data.frame(lme4::VarCorr(lme4::lmer(score ~ 1 + (1 | cluster), as.data.frame(unclass(g)))))$vcov
same("ev_icc() and lme4, equal clusters", ev_icc(g), v[1] / sum(v), 1e-4)
same("ev_icc() and ICC, uneven clusters", attr(ev_icc(e, "a"), "raw"), ICC::ICCbare(factor(cl), a, d))
same("ev_power() and pwr", ev_power(0.1, sd_diff = 0.5)$n_items, ceiling(pwr::pwr.t.test(d = 0.2, power = 0.8, type = "one.sample")$n))
same("ev_mde() and pwr", ev_mde(120, sd_diff = 0.5)$mde, 0.5 * pwr::pwr.t.test(n = 120, power = 0.8, type = "one.sample")$d, 1e-4)

t <- rnorm(400); j <- 0.8 * t + 0.6 * rnorm(400); lab <- 1:60
r <- ev_judge_debias(j, replace(t, 61:400, NA)); Y <- matrix(t[lab]); f <- matrix(j[lab]); u <- matrix(j[-lab])
same("ev_judge_debias() and ipd, same lambda", r$estimate, ipd::ppi_plusplus_mean_est(Y, f, u, lhat = r$lambda))
ci <- ipd::ppi_plusplus_mean(Y, f, u, lhat = r$lambda)
cat("  95% interval, ipd (normal):", round(ci, 4), " here (t):", round(c(r$conf_low, r$conf_high), 4), "\n")
cat("  lambda, ipd's way (all answers):", round(cov(t[lab], j[lab]) * 340 / 400 / var(j), 4), " here (labelled):", round(r$lambda, 4), "\n")
one <- ev_judge_debias(j, replace(t, 61:400, NA), lambda = 1)
same("ev_judge_debias(lambda = 1) and ipd's 2023 estimator", one$estimate, ipd::ppi_mean(Y, f, u)[1] / 2 + ipd::ppi_mean(Y, f, u)[2] / 2)

x <- data.frame(estimate = c(0.02, 0.05, -0.01, 0.08), se = c(0.02, 0.03, 0.015, 0.04))
m <- ev_multi(x); f <- metafor::rma(x$estimate, sei = x$se, method = "FE")
same("ev_multi() and metafor", c(m$pooled, m$pooled_se, m$q_statistic, m$q_p_value), c(f$beta, f$se, f$QE, f$QEp))
z <- metafor::rma(x$estimate, sei = x$se)
cat("  metafor's average when tasks truly differ:", round(c(z$beta, z$ci.lb, z$ci.ub), 4), "\n")
