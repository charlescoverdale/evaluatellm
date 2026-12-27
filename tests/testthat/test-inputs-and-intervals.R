quiet <- function(expr) suppressWarnings(expr)

two <- function(n = 60, seed = 1) {
  set.seed(seed)
  hard <- rnorm(n)
  data.frame(q = rep(seq_len(n), 2), m = rep(c("new", "ref"), each = n),
             s = rbinom(2 * n, 1, plogis(rep(c(1, 0.5), each = n) - rep(hard, 2))))
}

test_that("results for the same pair in opposite directions are not pooled", {
  e <- as_eval(two(), score = s, item = q, model = m)
  ab <- ev_paired(e, "new", "ref")
  ba <- ev_paired(e, "ref", "new")
  expect_error(ev_multi(list(ab, ba)), "same order")
  expect_equal(ev_multi(list(ab, ab))$pooled, ab$estimate)
})

test_that("results for different pairs get p-values but no pooled effect", {
  set.seed(2)
  d <- data.frame(q = rep(1:80, 3), m = rep(c("a", "b", "c"), each = 80),
                  s = rbinom(240, 1, 0.6))
  e <- as_eval(d, score = s, item = q, model = m)
  r <- list(ev_paired(e, "a", "b"), ev_paired(e, "a", "c"), ev_paired(e, "b", "c"))
  m <- ev_multi(r)
  expect_identical(m$pooled, NA_real_)
  expect_identical(m$q_p_value, NA_real_)
  expect_equal(m$tasks$p_adjusted, p.adjust(vapply(r, `[[`, 0, "p_value"), "holm"))
  expect_identical(m$tasks$task, c("a - b", "a - c", "b - c"))
  expect_output(print(m), "Not pooled")
})

test_that("a correlation that pass or fail scores cannot have is refused", {
  # Both pass on at most half the questions, so phi is at most 0.05 / 0.15
  expect_error(ev_power(0.4, p_a = 0.9, p_b = 0.5, correlation = 0.7), "-0.33 to 0.33")
  expect_no_error(ev_power(0.4, p_a = 0.9, p_b = 0.5, correlation = 1 / 3))
  expect_error(ev_mde(500, p_a = 0.95, p_b = 0.6, correlation = 0.9), "cannot have")
  expect_no_error(ev_mde(500, p_a = 0.7, p_b = 0.7, correlation = 1 - 1e-9))
  # The limit is the correlation of the most similar scores there can be
  a <- rep(1:0, c(90, 10))
  b <- rep(1:0, c(50, 50))
  expect_equal(cor(a, b), 1 / 3)
})

test_that("a difference typed in percentage points is refused", {
  expect_error(ev_power(2, p_a = 0.72, p_b = 0.70, correlation = 0.5), "0.02")
  expect_no_error(ev_power(2, sd_diff = 10))
})

test_that("ev_judge_power() checks what it is given", {
  expect_error(ev_judge_power(20000, 0.8, target_mde = 0.02, power = 80), "power")
  expect_error(ev_judge_power(20000, 0.8, target_mde = 0.02, alpha = 5), "alpha")
  expect_error(ev_judge_power(20000, 0.8, target_se = 0.01, sd_gold = -1), "positive")
  expect_error(ev_judge_power(20000, 0.8, target_se = 1), "0.01")
})

test_that("ev_judge_power() returns the smallest number of labels that will do", {
  # The variance written out from the estimator, with the best lambda put in
  v <- function(n, total, r, s) {
    lam <- r * (total - n) / total
    s^2 * (lam^2 / (total - n) + (1 - 2 * lam * r + lam^2) / n)
  }
  for (r in c(0, 0.4, 0.8, 0.95)) {
    p <- ev_judge_power(5000, r, target_se = 0.02)
    n <- p$n_labels
    expect_lte(sqrt(v(n, 5000, r, 0.5)), 0.02 * (1 + 1e-9))
    expect_gt(sqrt(v(n - 1, 5000, r, 0.5)), 0.02)
    expect_equal(p$achieved_se, sqrt(v(n, 5000, r, 0.5)))
  }
  expect_gte(ev_judge_power(5000, 1, target_se = 0.4)$n_labels, 3)
  expect_identical(ev_judge_power(100, 0.5, target_se = 0.01)$n_labels, NA_integer_)
  expect_lt(system.time(ev_judge_power(1e9, 0.8, target_se = 0.01))[["elapsed"]], 1)
})

test_that("ev_variance_reduction() is the regression prediction from lm()", {
  d <- two(40)
  e <- as_eval(d, score = s, item = q, model = m)
  r <- ev_variance_reduction(e, "new", "ref", mu_reference = 0.6)
  y <- d$s[d$m == "new"]
  z <- d$s[d$m == "ref"]
  p <- predict(lm(y ~ z), data.frame(z = 0.6), interval = "confidence", se.fit = TRUE)
  expect_equal(c(r$estimate, r$conf_low, r$conf_high), as.numeric(p$fit))
  expect_equal(r$se, p$se.fit)
  # A fixed theta is an ordinary mean of adjusted scores
  k <- ev_variance_reduction(e, "new", "ref", mu_reference = 0.6, theta = 0.3)
  t <- t.test(y - 0.3 * (z - 0.6))
  expect_equal(c(k$conf_low, k$conf_high), as.numeric(t$conf.int))
})

test_that("a reference mean typed as a percentage is refused", {
  e <- as_eval(two(), score = s, item = q, model = m)
  expect_error(ev_variance_reduction(e, "new", "ref", mu_reference = 63), "same scale")
})

test_that("ev_judge_debias() uses t and allows for tuning lambda", {
  set.seed(4)
  t <- rnorm(300)
  j <- 0.8 * t + 0.6 * rnorm(300)
  g <- c(t[1:20], rep(NA, 280))
  r <- ev_judge_debias(j, g)
  expect_equal(r$df, 18)
  expect_equal((r$conf_high - r$estimate) / r$se, qt(0.975, 18))
  k <- ev_judge_debias(j, g, lambda = 0)
  expect_equal(c(k$conf_low, k$conf_high), as.numeric(t.test(t[1:20])$conf.int))
})

test_that("intervals from ev_judge_debias() hold the truth often enough at 10 labels", {
  skip_on_cran()
  set.seed(5)
  hit <- replicate(1500, {
    t <- rnorm(500)
    j <- 0.8 * t + 0.6 * rnorm(500)
    r <- quiet(ev_judge_debias(j, c(t[1:10], rep(NA, 490))))
    r$conf_low <= 0 && r$conf_high >= 0
  })
  expect_gt(mean(hit), 0.915)   # 0.88 with the normal distribution
})

test_that("ev_bootstrap() says when resamples are lost or too few", {
  e <- as_eval(two(), score = s, item = q, model = m)
  first <- TRUE
  half <- function(x) if (stats::runif(1) < 0.5 && !first) NA_real_ else { first <<- FALSE; mean(x) }
  expect_warning(ev_bootstrap(e, "new", statistic = half, R = 100, seed = 1), "left out")
  small <- as_eval(two(8), score = s, item = q, model = m)
  expect_warning(ev_bootstrap(small, "new", R = 50, seed = 1), "too narrow")
  expect_error(ev_bootstrap(e, "new", R = 50.7), "whole number")
})

test_that("one model can be left out of a comparison of two, whichever it is", {
  e <- as_eval(two(), score = s, item = q, model = m)
  expect_identical(ev_paired(e, model_b = "new")$model_a, "ref")
  expect_identical(ev_paired(e, model_a = "ref")$model_b, "new")
  expect_identical(ev_paired(e)$model_a, "new")
  expect_error(ev_paired(e, model_b = "other"), "not found")
})

test_that("arguments of the wrong kind get a message that names them", {
  e <- as_eval(two(), score = s, item = q, model = m)
  expect_error(ev_score(e, c("new", "ref")), "one model, not 2")
  expect_error(ev_rank(e, R = 50, higher_better = "no"), "higher_better")
  expect_error(ev_multi(list(ev_paired(e)), method = c("holm", "BH")), "method")
  expect_error(ev_resample(e, "new", k_grid = c(0, NA)), "k_grid")
  g <- data.frame(l = rep(c("a", "b"), 10), r = rep(c("b", "a"), 10), w = rep(c(1, 1, 0), length.out = 20))
  expect_error(ev_elo(g, l, r, w, anchor = "x"), "anchor")
  expect_equal(ev_multi(ev_paired(e))$pooled, ev_paired(e)$estimate)
})
