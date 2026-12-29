test_that("ev_paired() is a paired t test", {
  a <- uneven$s[1:16]; b <- uneven$s[17:32]
  r <- ev_paired(uneven, score = s, item = q, model = m)
  t <- t.test(a, b, paired = TRUE)
  expect_equal(c(r$estimate, r$se, r$p_value, r$conf_low, r$conf_high),
               c(t$estimate, t$stderr, t$p.value, t$conf.int), ignore_attr = TRUE)
  expect_equal(r$se_unpaired^2, var(a) / 16 + var(b) / 16)
  # The order of the rows does not matter
  expect_equal(ev_paired(uneven[32:1, ], "a", "b", score = s, item = q, model = m), r)
})

test_that("ev_unpaired() is Welch's t test, or allows for clusters", {
  d <- uneven; d$q <- 1:32
  u <- ev_unpaired(d, score = s, item = q, model = m)
  t <- t.test(d$s[1:16], d$s[17:32])
  expect_equal(c(u$se, u$df, u$p_value), c(t$stderr, t$parameter, t$p.value), ignore_attr = TRUE)
  e <- as_eval(d, score = s, item = q, model = m, cluster = cl)
  u <- ev_unpaired(e)
  a <- quiet(ev_score(e, "a")); b <- quiet(ev_score(e, "b"))
  expect_equal(u$se, sqrt(a$se^2 + b$se^2))
  expect_equal(u$df, u$se^4 / (a$se^4 / a$df + b$se^4 / b$df))
})

test_that("questions that only one model answered are left out, aloud", {
  e <- pair(rep(c(1, 0, 1, 1, 0), 8))
  part <- e[!(e$model == "b" & e$item > 12), ]
  expect_match(capture_warnings(r <- ev_paired(part)), "Left out 8 questions", all = FALSE)
  expect_equal(r$n_items, 12)
  part$item[part$model == "b"] <- 101:112
  expect_error(ev_paired(part), "ev_unpaired")
})

test_that("a constant difference is not certainty, and rounding error is zero", {
  expect_warning(r <- ev_paired(pair(c(0.9, 0.8, 0.7, 0.8, 0.7, 0.6))), "Every difference is the same")
  expect_equal(r$se, 0)
  expect_identical(r$p_value, NA_real_)
  expect_warning(ev_unpaired(pair(rep(1:0, each = 5))), "no width")
})

test_that("the paired test holds its size when models rarely disagree", {
  # Exact, over every outcome of 50 pass or fail questions with 10% disagreement
  size <- sum(vapply(0:50, function(k) {
    if (k == 0) return(0)
    p <- vapply(0:k, function(a) quiet(ev_paired(pair(c(rep(1:0, c(a, 50 - a)),
                                                        rep(c(0, 1, 0), c(a, k - a, 50 - k))))))$p_value, 0)
    dbinom(k, 50, 0.1) * sum(dbinom(0:k, k, 0.5) * (is.na(p) | p < 0.05))
  }, 0)[0:15 + 1])
  expect_gt(size, 0.03)
  expect_lt(size, 0.055)
})

test_that("ev_variance_reduction() is the prediction of a regression", {
  y <- uneven$s[1:16] + 0:15 / 50; z <- uneven$s[17:32]
  e <- pair(c(y, z))
  r <- ev_variance_reduction(e, "a", "b", mu_reference = 0.6)
  p <- predict(lm(y ~ z), data.frame(z = 0.6), interval = "confidence", se.fit = TRUE)
  expect_equal(c(r$estimate, r$conf_low, r$conf_high, r$se), c(p$fit, p$se.fit))
  # A fixed theta is an ordinary mean of adjusted scores
  k <- ev_variance_reduction(e, "a", "b", mu_reference = 0.6, theta = 0.3)
  expect_equal(c(k$conf_low, k$conf_high), as.numeric(t.test(y - 0.3 * (z - 0.6))$conf.int))
  # One question in each cluster changes nothing
  one <- ev_variance_reduction(pair(c(y, z), cl = 1:16), "a", "b", mu_reference = 0.6)
  expect_equal(one[c("se", "df")], r[c("se", "df")])
  # A fixed theta of 0 with clusters is the clustered mean
  cl <- pair(c(y, z), cl = uneven$cl[1:16])
  expect_equal(ev_variance_reduction(cl, "a", "b", mu_reference = 0.6, theta = 0)[c("se", "df")],
               ev_score(cl, "a")[c("se", "df")])

  expect_error(ev_variance_reduction(e, "a", "b"), "outside these data")
  expect_error(ev_variance_reduction(e, "a", "b", mu_reference = 63), "same scale")
  expect_error(ev_variance_reduction(e, "a", mu_reference = 0.6), "`reference`")
  expect_error(ev_variance_reduction(pair(c(y, rep(1, 16))), "a", "b", mu_reference = 1), "same on every")
})

test_that("ev_multi() gives the figures of metafor 's fixed-effect model", {
  # rma(estimate, sei = se, method = "FE")
  m <- ev_multi(data.frame(estimate = c(0.02, 0.05, -0.01, 0.08), se = c(0.02, 0.03, 0.015, 0.04)))
  expect_equal(c(m$pooled, m$pooled_se, m$q_statistic, m$q_p_value),
               c(0.0128, 0.01073313, 6.8, 0.07855316), tolerance = 1e-6)
  expect_equal(m$tasks$p_adjusted, p.adjust(2 * pnorm(-c(1, 5 / 3, 2 / 3, 2)), "holm"))
  expect_equal(m$tasks$sim_high, m$tasks$estimate + qnorm(1 - 0.05 / 8) * m$tasks$se)
})

test_that("ev_multi() does not average what should not be averaged", {
  e <- as_eval(rbind(uneven, transform(uneven[1:16, ], m = "c", s = rev(s))),
               score = s, item = q, model = m)
  ab <- ev_paired(e, "a", "b")
  expect_error(ev_multi(list(ab, ev_paired(e, "b", "a"))), "same order")
  m <- ev_multi(list(ab, ev_paired(e, "a", "c")))
  expect_identical(c(m$pooled, m$i_squared), c(NA_real_, NA_real_))
  expect_identical(m$tasks$task, c("a - b", "a - c"))
  expect_equal(ev_multi(ab)$pooled, ab$estimate)
  expect_identical(ev_multi(list(maths = ab, ab))$tasks$task, c("maths", "task_2"))
})

test_that("ev_multi() says what is wrong with its input", {
  expect_error(ev_multi(list()), "is empty")
  expect_error(ev_multi(list(ev_mde(100, sd_diff = 1))), "Element 1 is something else")
  expect_error(ev_multi(data.frame(estimate = 1)), "no column \"se\"")
  expect_error(ev_multi(data.frame(estimate = "a", se = 1)), "must be numeric")
  expect_error(ev_multi(data.frame(task = "law", estimate = 1, se = 0)), "\"law\" has a standard error of zero")
  expect_error(ev_multi(data.frame(estimate = 1, se = 1, df = NA_real_)), "positive")
  expect_error(ev_multi(data.frame(estimate = 1, se = 1), method = "tukey"), "method")
})
