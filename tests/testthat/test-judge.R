test_that("ev_judge_debias() gives the figures of ipd 0.4.1", {
  # ppi_plusplus_mean_est() with the same lambda, and ppi_mean() for lambda = 1
  y <- c(1, 0, 1, 1, 0, 1, 0, 1)
  f <- c(0.9, 0.2, 0.8, 0.6, 0.4, 0.7, 0.1, 0.5)
  u <- c(0.3, 0.8, 0.6, 0.9, 0.2, 0.7, 0.5, 0.4, 0.9, 0.6, 0.8, 0.1)
  r <- quiet(ev_judge_debias(c(f, u), c(y, rep(NA, 12))))
  expect_equal(c(r$lambda, r$estimate), c(0.945945945946, 0.664414414414), tolerance = 1e-10)
  # The variance written out, with t on two fewer than the labels
  e <- y - r$lambda * f
  expect_equal(r$se, sqrt(sum((e - mean(e))^2) / 6 / 8 + r$lambda^2 * var(u) / 12))
  expect_equal(r$conf_high - r$estimate, qt(0.975, 6) * r$se)
  one <- quiet(ev_judge_debias(c(f, u), c(y, rep(NA, 12)), lambda = 1))
  expect_equal(one$estimate, (0.416997318972 + 0.916336014362) / 2, tolerance = 1e-10)
  none <- quiet(ev_judge_debias(c(f, u), c(y, rep(NA, 12)), lambda = 0))
  expect_equal(c(none$conf_low, none$conf_high), as.numeric(t.test(y)$conf.int))
})

test_that("the interval holds the truth with few labels and a biased judge", {
  skip_on_cran()
  set.seed(5)
  hit <- replicate(1000, {
    t <- rbinom(1500, 1, 0.6)
    j <- rbinom(1500, 1, ifelse(t == 1, 0.95, 0.3))
    c(holds(quiet(ev_judge_debias(j, replace(t, 101:1500, NA))), 0.6),
      abs(mean(j) - 0.6) > 0.05)
  })
  expect_gt(mean(hit[1, ]), 0.925)
  expect_gt(mean(hit[2, ]), 0.95)   # The judge alone is always wrong
})

test_that("a judge with no mistakes on the labels is not taken as perfect in silence", {
  j <- rep(c(1, 1, 0, 1, 0), 60)
  gold <- replace(j, 21:300, NA)
  top <- 100 * binom.test(0, 20)$conf.int[2]
  expect_warning(ev_judge_debias(j, gold), sprintf("all 20 labels.*up to %.1f%%", top))
  gold[1] <- 0
  expect_warning(ev_judge_debias(j, gold), "disagreed with the judge on only 1 of 20 labels")
  gold[1:4] <- 1 - j[1:4]
  expect_warning(ev_judge_debias(j, gold), "only 4 of 20 labels")
  gold[5] <- 1 - j[5]
  expect_no_warning(ev_judge_debias(j, gold))
  # With scores on a scale, people and the judge hardly ever give the same number
  scale <- c(1.2, 2.1, 2.9, 4.2, 1:6)
  expect_no_warning(ev_judge_debias(scale, c(1, 2, 3, 4, rep(NA, 6))))
})

test_that("a lambda of one's own needs more than a few unlabelled answers", {
  set.seed(1)
  judge <- rbinom(100, 1, 0.6)
  gold <- judge
  gold[1:20] <- 1 - gold[1:20]
  one <- replace(gold, 100, NA)
  expect_error(ev_judge_debias(judge, one, lambda = 1), "Only one answer has no human label")
  five <- capture_warnings(ev_judge_debias(judge, replace(gold, 96:100, NA), lambda = 1))
  expect_match(five, "Only 5 answers have no human label", all = FALSE)
  twenty <- capture_warnings(ev_judge_debias(judge, replace(gold, 81:100, NA), lambda = 1))
  expect_no_match(twenty, "have no human label")
  # Left out, or 0, the judge has little weight or none
  expect_no_error(quiet(ev_judge_debias(judge, one)))
  expect_equal(quiet(ev_judge_debias(judge, one, lambda = 0))$estimate, mean(gold[-100]))
})

test_that("labels that are plainly not a random sample get a warning", {
  set.seed(2)
  t <- rbinom(2000, 1, 0.6); j <- ifelse(runif(2000) < 0.9, t, 1 - t)
  failed <- which(j == 0)[1:100]
  expect_warning(ev_judge_debias(j, replace(rep(NA, 2000), failed, t[failed])), "random sample")
  expect_no_warning(ev_judge_debias(j, replace(t, 101:2000, NA)))
})

test_that("judge and gold are checked", {
  expect_error(ev_judge_debias(1:10, 1:5), "10 values and `gold` has 5")
  expect_error(ev_judge_debias(c(1, NA), c(1, 1)), "`judge` has 1 missing")
  expect_error(ev_judge_debias(1:10, c(1, 0, rep(NA, 8))), "at least 3")
  expect_error(ev_judge_debias(1:5, c(1, 0, 1, Inf, NA)), "infinite")
  expect_error(ev_judge_debias(1:5, letters[1:5]), "`gold` must be numeric")
  expect_match(capture_warnings(r <- ev_judge_debias(c(0, 1, 1, 0), c(0, 1, 1, 1))), "Every answer has a human label", all = FALSE)
  expect_equal(r$estimate, 0.75)
})

test_that("ev_judge_power() gives the smallest number that will do", {
  # The variance written out from the estimator, with the best lambda put in
  se <- function(n, N, r) { l <- r * (N - n) / N; sqrt(0.25 * (l^2 / (N - n) + (1 - 2 * l * r + l^2) / n)) }
  for (r in c(0, 0.4, 0.8, 0.95)) {
    n <- ev_judge_power(5000, r, target_se = 0.02)$n_labels
    expect_true(se(n, 5000, r) <= 0.02 * (1 + 1e-9) && se(n - 1, 5000, r) > 0.02)
  }
  expect_warning(r <- ev_judge_power(100, 0.5, target_se = 0.01), "best possible is 0.05")
  expect_identical(r$n_labels, NA_integer_)
  j <- rep(c(0.2, 0.9, 0.6, 0.7, 0.1), 40)
  pilot <- suppressWarnings(ev_judge_debias(j, c(0, 1, 1, 0, 0, 0, 1, 0, 1, 0, rep(NA, 190))))
  p <- ev_judge_power(5000, pilot = pilot, target_mde = 0.1)
  expect_equal(p[c("correlation", "sd_gold", "sd_judge")], pilot[c("correlation", "sd_gold", "sd_judge")])
})

test_that("ev_judge_power(target_mde = ) plans for the t test that ev_judge_debias() makes", {
  se <- function(n, r) sqrt((1 - r^2 * (5000 - n) / 5000) / n)
  power <- function(n, r, gap) pt(qt(0.975, n - 2), n - 2, gap / se(n, r), lower.tail = FALSE)
  for (a in list(c(0.8, 0.8), c(0.8, 0.4), c(0.5, 0.5))) {
    p <- ev_judge_power(5000, a[1], target_mde = a[2], sd_gold = 1)
    expect_true(power(p$n_labels, a[1], a[2]) >= 0.8 && power(p$n_labels - 1, a[1], a[2]) < 0.8)
    expect_gte(p$target_se, p$achieved_se)
    plain <- power.t.test(delta = a[2], sd = 1, power = 0.8, type = "one.sample")$n
    expect_equal(p$n_labels_without_judge, ceiling(plain))
  }
  expect_warning(ev_judge_power(100, 0.5, target_mde = 0.02), "No number of labels")
  expect_output(print(p), "To find a difference of 0.5")
})

test_that("ev_judge_power() checks what it is given", {
  expect_error(ev_judge_power(20000, 0.8), "Give one of")
  expect_error(ev_judge_power(20000, 0.8, target_se = 0.01, target_mde = 0.1), "not both")
  expect_error(ev_judge_power(20000, NA, target_se = 0.01), "`correlation`")
  expect_error(ev_judge_power(20000, 0.8, target_se = NA_real_), "`target_se`")
  expect_error(ev_judge_power(20000, 0.8, target_se = 1), "0.01")
  expect_error(ev_judge_power(20000, 0.8, target_se = 0.01, pilot = 1), "`pilot`")
})

test_that("the warning about few mistakes does not depend on the scale of the judge's marks", {
  set.seed(1)
  truth <- rbinom(400, 1, 0.6)
  gold <- replace(rep(NA, 400), 1:40, truth[1:40])
  judge <- truth
  scales <- list(function(j) j, function(j) 0.02 + 0.96 * j, function(j) 1 + 4 * j,
                 function(j) j + seq(0, 0.4, length.out = 400), function(j) 5 - 4 * j)
  for (scale in scales) expect_warning(ev_judge_debias(scale(judge), gold), "agreed with the judge on all 40|same")
  judge[which(truth[1:40] == 0)[1:2]] <- 1
  for (scale in scales[-1]) {
    expect_warning(ev_judge_debias(scale(judge), gold), "disagreed with the judge on only 2 of 40")
  }
  # Ten mistakes are enough, on any scale
  judge <- truth
  judge[c(which(truth[1:40] == 0)[1:5], which(truth[1:40] == 1)[1:5])] <- rep(1:0, each = 5)
  for (scale in scales) expect_no_warning(ev_judge_debias(scale(judge), gold))
  # Few fails are too few to learn from, whatever the judge is like and on any scale
  few <- c(7, 25, 40, 55)
  gold <- replace(rep(NA, 400), 1:60, replace(rep(1, 60), few, 0))
  suppressWarnings(expect_warning(ev_judge_debias(runif(400), gold), "failed only 4 of 60"))
  misses <- replace(rep(1:0, c(390, 10)), few[1], 0)
  # (other warnings, such as an interval that runs past 1, are right here too)
  for (scale in scales) suppressWarnings(expect_warning(ev_judge_debias(scale(misses), gold), "failed only 4 of 60"))
  suppressWarnings(expect_warning(ev_judge_debias(runif(400), 1 - gold), "passed only 4 of 60"))
  # and a judge that sees them all
  expect_warning(ev_judge_debias(replace(runif(400, 0.6, 1), c(7, 25, 40, 55), 0.1), gold), "on all 60")
})

test_that("a power that no difference is needed for is refused", {
  expect_error(ev_mde(50, sd_diff = 1, power = 0.02), "more than half of")
  expect_gt(ev_mde(50, sd_diff = 1, power = 0.03)$mde, 0)
})
