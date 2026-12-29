test_that("ev_power() and ev_mde() agree with power.t.test()", {
  for (a in list(c(0.02, 0.35, 0.8), c(0.1, 0.5, 0.9), c(0.8, 1, 0.8))) {
    ref <- power.t.test(delta = a[1], sd = a[2], power = a[3], type = "one.sample")
    expect_equal(ev_power(a[1], sd_diff = a[2], power = a[3])$n_items, ceiling(ref$n))
  }
  ref <- power.t.test(n = 120, sd = 0.4, power = 0.9, type = "one.sample")
  expect_equal(ev_mde(120, sd_diff = 0.4, power = 0.9)$mde, ref$delta, tolerance = 1e-4)
})

test_that("clusters raise the number, and the two functions undo each other", {
  p <- ev_power(0.02, sd_diff = 0.35, icc = 0.25, cluster_size = 8)
  expect_equal(p$design_effect, 2.75)
  expect_equal(p$n_clusters, ceiling(p$n_items / 8))
  expect_equal(ev_mde(p$n_items, sd_diff = 0.35, icc = 0.25, cluster_size = 8)$mde, 0.02, tolerance = 1e-3)
  # Power from the noncentral t distribution, on clusters less one
  few <- ev_power(0.5, sd_diff = 1, icc = 0.2, cluster_size = 8)
  power <- function(n) pt(qt(0.975, n / 8 - 1), n / 8 - 1, 0.5 * sqrt(n / 2.4), lower.tail = FALSE)
  expect_true(power(few$n_items) >= 0.8 && power(few$n_items - 1) < 0.8)
})

test_that("the spread of the difference comes from one source", {
  sd <- sqrt(0.72 * 0.28 + 0.7 * 0.3 - 1.4 * sqrt(0.72 * 0.28 * 0.7 * 0.3))
  expect_equal(ev_power(0.02, p_a = 0.72, p_b = 0.7, correlation = 0.7)$sd_diff, sd)
  pilot <- ev_paired(uneven, score = s, item = q, model = m)
  expect_equal(ev_power(0.1, pilot = pilot)$sd_diff, sd(uneven$s[1:16] - uneven$s[17:32]))
  expect_error(ev_power(0.1), "How much does the difference vary")
  expect_error(ev_power(0.1, sd_diff = 0.5, pilot = pilot), "only one")
  expect_error(ev_power(0.1, sd_diff = 0.5, correlation = 0.5), "only used with")
  grouped <- ev_paired(as_eval(uneven, score = s, item = q, model = m, cluster = cl))
  expect_error(ev_power(0.1, pilot = grouped, icc = 0.1, cluster_size = 4), "count them twice")
  expect_equal(ev_power(0.1, pilot = grouped, cluster_size = 4)$design_effect, 1)
  expect_error(ev_mde(100, pilot = quiet(ev_paired(pair(rep(1:0, each = 5))))), "same on every")
})

test_that("impossible plans are refused", {
  # Rates of 0.9 and 0.5 allow a correlation of at most 1 / 3
  expect_equal(cor(rep(1:0, c(90, 10)), rep(1:0, c(50, 50))), 1 / 3)
  expect_error(ev_power(0.4, p_a = 0.9, p_b = 0.5, correlation = 0.7), "-0.33 to 0.33")
  expect_no_error(ev_power(0.4, p_a = 0.9, p_b = 0.5, correlation = 1 / 3))
  expect_error(ev_power(2, p_a = 0.72, p_b = 0.7), "0.02")
  expect_error(ev_power(0, sd_diff = 1), "`delta`")
  expect_error(ev_power(0.1, sd_diff = 1, power = 80), "`power`")
  expect_error(ev_power(0.1, sd_diff = 1, icc = NA), "`icc`")
  expect_warning(ev_power(0.1, sd_diff = 1, icc = 0.2), "no effect")
  expect_error(ev_mde(NA, sd_diff = 1), "`n_items`")
  expect_error(ev_mde(10, sd_diff = 1, cluster_size = 8), "2 clusters")
})
