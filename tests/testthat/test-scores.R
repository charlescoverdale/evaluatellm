test_that("without clusters a score is a t interval", {
  s <- rep(c(1, 0, 1, 1), 25)
  r <- ev_score(s)
  t <- t.test(s)
  expect_equal(c(r$estimate, r$se, r$conf_low, r$conf_high, r$df),
               c(t$estimate, t$stderr, t$conf.int, t$parameter), ignore_attr = TRUE)
})

test_that("several responses to a question count as one", {
  d <- data.frame(q = rep(1:3, c(1, 2, 4)), s = c(1, 1, 0, 0, 0, 0, 1))
  r <- quiet(ev_score(as_eval(d, score = s, item = q)))
  expect_equal(r[c("estimate", "se", "n_items", "n_responses")],
               list(estimate = mean(c(1, 0.5, 0.25)), se = sd(c(1, 0.5, 0.25)) / sqrt(3),
                    n_items = 3L, n_responses = 7L))
})

test_that("uneven clusters give the figures of clubSandwich 0.7.1", {
  # vcovCR(lm(s ~ 1), type = "CR2") and coef_test(test = "Satterthwaite")
  e <- as_eval(uneven, score = s, item = q, model = m, cluster = cl)
  r <- quiet(ev_cluster(e, "a"))
  expect_equal(c(r$se, r$df), c(0.1497479567455, 2.9618110805728), tolerance = 1e-10)
  expect_equal(quiet(ev_score(e, "a"))[c("se", "df", "conf_low")], r[c("se", "df", "conf_low")])
  p <- ev_paired(e, "a", "b")
  expect_equal(c(p$se, p$p_value), c(0.0644609942540, 0.0172511339596), tolerance = 1e-10)
})

test_that("equal clusters give the standard error of the cluster means", {
  s <- rep(c(1, 0, 1, 1, 0, 0, 1, 1, 1), 4)
  cl <- rep(1:9, each = 4)
  r <- ev_cluster(as_eval(data.frame(s, cl, q = 1:36), score = s, item = q, cluster = cl))
  m <- as.numeric(tapply(s, cl, mean))
  expect_equal(c(r$se, r$df), c(sd(m) / 3, 8))
  # And with one question each, the ordinary standard error
  one <- ev_cluster(as_eval(data.frame(s, q = 1:36), score = s, item = q, cluster = q))
  expect_equal(c(one$se, one$df, one$design_effect), c(sd(s) / 6, 35, 1))
})

test_that("clusters of any shape keep the interval honest", {
  skip_on_cran()
  # Half the questions in one of 20 clusters: 95% intervals used to hold 76%
  set.seed(1)
  cl <- rep(1:20, c(rep(4, 19), 76))
  hit <- replicate(500, {
    holds(ev_score(as_eval(data.frame(s = rnorm(20)[cl] + rnorm(152), cl, q = 1:152),
                           score = s, item = q, cluster = cl)), 0)
  })
  expect_gt(mean(hit), 0.91)
})

test_that("one cluster is an error", {
  e <- pair(rep(c(1, 0, 1), 4), cl = rep(1, 6))
  expect_error(ev_score(e, "a"), "at least 2 clusters")
  expect_error(ev_paired(e), "at least 2 clusters")
  expect_error(ev_unpaired(e), "at least 2 clusters")
  expect_error(ev_icc(e, "a"), "at least 2 clusters")
})

test_that("an interval that claims certainty comes with a warning", {
  lo <- prop.test(50, 50, conf.level = 0.99, correct = FALSE)$conf.int[1]
  expect_warning(ev_score(rep(1, 50), level = 0.99), sprintf("%.4f", lo), fixed = TRUE)
  expect_warning(ev_score(rep(1:0, c(1, 9))), "past 0 or 1")
  # Clusters are not independent questions, so no Wilson interval for them
  w <- capture_warnings(ev_score(pair(rep(1, 40), cl = rep(1:4, 5)), "a"))
  expect_match(w, "Every score is the same")
  expect_no_match(w, "Wilson")
})

test_that("ev_icc() matches the analysis of variance", {
  e <- as_eval(uneven, score = s, item = q, model = m, cluster = cl)
  d <- uneven[1:16, ]
  ms <- anova(lm(s ~ factor(cl), d))[["Mean Sq"]]
  m0 <- (16 - sum(table(d$cl)^2) / 16) / 4
  expect_equal(attr(ev_icc(e, "a"), "raw"), (ms[1] - ms[2]) / (ms[1] + (m0 - 1) * ms[2]))
  expect_equal(as.numeric(ev_icc(as_eval(data.frame(s = rep(0:1, 8), q = 1:16, cl = rep(1:8, each = 2)),
                                         score = s, item = q, cluster = cl))), 0)
  expect_error(ev_icc(as_eval(d, score = s, item = q, cluster = q)), "single question")
  d$s <- 1
  expect_error(ev_icc(as_eval(d, score = s, item = q, cluster = cl)), "Every score is the same")
})

test_that("ev_resample() splits luck from difficulty", {
  # Question 5 has one response, so it takes the average variance of the others
  s <- list(c(0, 1), c(1, 0), c(1, 1), c(0, 0, 1), 1)
  d <- data.frame(q = rep(1:5, lengths(s)), s = unlist(s))
  v <- c(0.5, 0.5, 0, 1 / 3)
  luck <- mean(c(v, mean(v)) / c(2, 2, 2, 3, 1))
  r <- quiet(ev_resample(as_eval(d, score = s, item = q), k_grid = c(2, Inf)))
  expect_equal(r$var_within, mean(v))
  expect_equal(r$var_between_raw, var(c(0.5, 0.5, 1, 1 / 3, 1)) - luck)
  expect_equal(r$projection$se, sqrt((r$var_between + mean(v) * c(1 / 2, 0)) / 5))
  # With k responses to every question, the projection at k is the standard error
  d <- data.frame(q = rep(1:12, each = 3), cl = rep(1:4, each = 9), s = c(rep(c(1, 1, 0), 6), rep(c(0, 0, 0, 1, 1, 1), 3)))
  r <- ev_resample(as_eval(d, score = s, item = q, cluster = cl), k_grid = 3)
  expect_equal(r$projection$se, r$se)
  expect_equal(r$se, ev_score(as_eval(d, score = s, item = q, cluster = cl))$se)
  expect_error(ev_resample(c(1, 0, 1)), "single response")
  expect_error(ev_resample(as_eval(d, score = s, item = q), k_grid = c(0, NA)), "k_grid")
})
