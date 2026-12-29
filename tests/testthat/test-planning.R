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
  expect_equal(p$n_items, 8 * p$n_clusters)   # Whole clusters
  expect_equal(ev_mde(p$n_items, sd_diff = 0.35, icc = 0.25, cluster_size = 8)$mde, 0.02, tolerance = 1e-3)
  # Power from the noncentral t distribution, on clusters less one
  few <- ev_power(0.5, sd_diff = 1, icc = 0.2, cluster_size = 8)
  power <- function(k) pt(qt(0.975, k - 1), k - 1, 0.5 * sqrt(8 * k / 2.4), lower.tail = FALSE)
  expect_true(power(few$n_clusters) >= 0.8 && power(few$n_clusters - 1) < 0.8)
})

test_that("a pilot plans for clusters of another size than its own", {
  set.seed(4)
  cl <- rep(1:60, each = 2)
  d <- rnorm(60)[cl] + rnorm(120)
  pilot <- ev_paired(pair(c(d, rep(0, 120)), cl = cl))
  # From the analysis of variance: each question has a part of its own (ms[2]) and one
  # it shares with its cluster, which counts `size` times over
  ms <- anova(lm(d ~ factor(cl)))[["Mean Sq"]]
  v <- function(size) ms[2] + size * (ms[1] - ms[2]) / 2
  for (size in c(2, 5, 16)) {
    p <- ev_power(0.3, pilot = pilot, cluster_size = size)
    expect_equal(p$sd_diff^2 * p$design_effect, v(size))
    expect_equal(p$n_items, ev_power(0.3, sd_diff = sqrt(v(size)), icc = 0, cluster_size = size)$n_items)
    expect_equal(ev_mde(800, pilot = pilot, cluster_size = size)$mde,
                 ev_mde(800, sd_diff = sqrt(v(size)), icc = 0, cluster_size = size)$mde)
  }
  # With clusters of the same size, that is the variance behind the pilot's own standard error
  expect_equal(v(2) / 120, pilot$se^2)
  expect_equal(v(1), pilot$sd_diff^2)
  long <- data.frame(d, q = 1:120, cl)
  expect_equal(pilot$icc, as.numeric(ev_icc(long, score = d, item = q, cluster = cl)))
  # Left out, the size is the pilot's
  expect_identical(ev_power(0.3, pilot = pilot), ev_power(0.3, pilot = pilot, cluster_size = 2))
})

test_that("the printed number of clusters is the one in the result", {
  printed <- function(x) {
    line <- grep("Clusters", capture.output(print(x)), value = TRUE)
    as.numeric(sub("^ *Clusters +([0-9]+) of .*", "\\1", line))
  }
  # Average sizes that are not whole, as pilots with uneven clusters have
  for (size in c(7.175, 7 / 3, 2.6, 8)) {
    for (delta in c(0.05, 0.08, 0.13, 0.2, 0.37)) {
      p <- ev_power(delta, sd_diff = 1, icc = 0.1, cluster_size = size)
      expect_equal(printed(p), p$n_clusters)
      expect_lt(p$n_items - p$n_clusters * size, 1 - 1e-6)
      m <- ev_mde(p$n_items, sd_diff = 1, icc = 0.1, cluster_size = size)
      expect_equal(printed(m), p$n_clusters)
    }
  }
  # 62 clusters of 8 and one of 4
  expect_equal(printed(ev_mde(500, sd_diff = 1, icc = 0.1, cluster_size = 8)), 63)
})

test_that("uneven clusters in the pilot count in the plan", {
  grouped <- ev_paired(as_eval(uneven, score = s, item = q, model = m, cluster = cl))
  expect_equal(grouped$cluster_sizes, c(1, 2, 3, 4, 6))
  p <- quiet(ev_power(0.1, pilot = grouped, cluster_size = 32))
  # 16 questions in 5 clusters: the mean size is 3.2, and sum(m^2) / n is 4.125
  expect_equal(p$design_effect, 1 + (32 * 4.125 / 3.2 - 1) * grouped$icc)
})

test_that("groups that a plan leaves out get a warning", {
  expect_warning(ev_power(0.1, sd_diff = 1, cluster_size = 16), "`icc` is missing")
  expect_warning(ev_mde(500, p_a = 0.7, p_b = 0.6, cluster_size = 16), "`icc` is missing")
  plain <- ev_paired(uneven, score = s, item = q, model = m)
  expect_warning(ev_power(0.1, pilot = plain, cluster_size = 16), "`icc` is missing")
  expect_no_warning(ev_power(0.1, sd_diff = 1, icc = 0, cluster_size = 16))
  # A pilot whose clusters are no more alike than chance
  none <- quiet(ev_paired(pair(c(rep(c(1, 0, 0, 1), 10), rep(0, 40)), cl = rep(1:20, each = 2))))
  expect_equal(none$icc, 0)
  expect_warning(ev_power(0.1, pilot = none, cluster_size = 16), "shows no likeness")
  expect_no_warning(ev_power(0.1, pilot = none, cluster_size = 2))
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
  expect_error(ev_power(0.1, pilot = grouped, icc = 0.1, cluster_size = 4), "worked out from it")
  grouped$sd_diff <- NULL
  expect_error(ev_power(0.1, pilot = grouped), "older version")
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
  expect_error(ev_mde(10, sd_diff = 1, icc = 0.1, cluster_size = 8), "2 clusters")
})
