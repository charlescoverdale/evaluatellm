# Faults found by the December 2026 audit. Expected values come from hand
# formulas or from base R, not from the package.

clustered <- function(G = 20, m = 10, sd = 1, seed = 1) {
  set.seed(seed)
  cl <- rep(seq_len(G), each = m)
  data.frame(q = seq_len(G * m), p = cl,
             s = rbinom(G * m, 1, plogis(rnorm(G, 0, sd)[cl])))
}

games <- function(...) {
  do.call(rbind, lapply(list(...), function(g) {
    data.frame(l = g[[1]], r = g[[2]],
               w = rep(c(1, 0), c(g[[3]], g[[4]])))
  }))
}
elo <- function(d, ...) ev_elo(d, model_a = l, model_b = r, winner = w, ...)

# Items and clusters ------------------------------------------------------

test_that("an item id in two clusters is an error that says how to fix it", {
  d <- clustered()
  d$k <- rep(1:10, 20)
  expect_error(as_eval(d, score = s, item = k, cluster = p),
               "more than one cluster")
  expect_error(as_eval(d, score = s, item = k, cluster = p), "paste\\(p, k\\)")
  d$id <- paste(d$p, d$k)
  r <- ev_score(as_eval(d, score = s, item = id, cluster = p))
  expect_equal(r$n_items, 200L)
  expect_equal(r$n_clusters, 20L)
  expect_equal(r$se, sd(tapply(d$s, d$p, mean)) / sqrt(20))
})

test_that("a cluster column added to an existing object is checked too", {
  e <- as_eval(data.frame(q = c(1, 1, 2, 2), s = c(1, 0, 1, 1)), score = s, item = q)
  e$cluster <- c("a", "b", "a", "a")
  expect_error(ev_score(e), "more than one cluster")
})

test_that("a missing cluster is an error, and a cluster of its own works", {
  d <- clustered()
  d$p[101:200] <- NA
  expect_error(as_eval(d, score = s, item = q, cluster = p), "100 missing values")
  own <- ifelse(is.na(d$p), paste("item", d$q), d$p)
  d$p <- own
  r <- ev_score(as_eval(d, score = s, item = q, cluster = p))
  G <- length(unique(own))
  u <- tapply(d$s - mean(d$s), own, sum)
  expect_equal(r$se, sqrt(G / (G - 1) * sum(u^2)) / 200)
})

test_that("missing item and model labels are errors", {
  d <- data.frame(q = 1:20, m = "a", s = rep(0:1, 10))
  no_model <- d; no_model$m[1] <- NA
  no_item <- d; no_item$q[1:3] <- NA
  expect_error(as_eval(no_model, score = s, item = q, model = m), "1 missing value")
  expect_error(as_eval(no_item, score = s, item = q, model = m), "3 missing values")
})

test_that("sample without item gives a warning", {
  d <- data.frame(q = rep(1:10, each = 4), draw = rep(1:4, 10), s = rep(0:1, 20))
  expect_warning(as_eval(d, score = s, sample = draw), "separate question")
  expect_no_warning(as_eval(d, score = s, item = q, sample = draw))
  expect_no_warning(as_eval(d[d$draw == 1, ], score = s, sample = draw))
})

test_that("one cluster is an error wherever clusters are used", {
  d <- data.frame(q = rep(1:30, 2), m = rep(c("a", "b"), each = 30), p = 1,
                  s = rep(c(0, 1, 1, 0, 1), 12))
  e <- as_eval(d, score = s, item = q, model = m, cluster = p)
  expect_error(ev_score(e, "a"), "at least 2 clusters")
  expect_error(ev_cluster(e, "a"), "at least 2 clusters")
  expect_error(ev_paired(e, "a", "b"), "at least 2 clusters")
  expect_error(ev_bootstrap(e, "a", R = 10), "at least 2 clusters")
  expect_error(ev_rank(e, R = 10), "at least 2 clusters")
  expect_equal(ev_score(e, "a", cluster = FALSE)$se, sd(d$s[1:30]) / sqrt(30))
})

test_that("a column name in the cluster switch is an error", {
  d <- clustered()
  expect_error(ev_score(d, score = "s", item = "q", cluster = "p"),
               "TRUE.*FALSE")
  two <- rbind(cbind(d, m = "a"), cbind(d, m = "b"))
  e <- as_eval(two, score = s, item = q, model = m, cluster = p)
  expect_error(ev_paired(e, "a", "b", cluster = "p"), "TRUE.*FALSE")
})

test_that("comparisons take a plain data frame", {
  set.seed(2)
  a <- rbinom(100, 1, 0.7); b <- rbinom(100, 1, 0.6)
  d <- data.frame(q = rep(1:100, 2), m = rep(c("a", "b"), each = 100), s = c(a, b))
  p <- ev_paired(d, "a", "b", score = s, item = q, model = m)
  expect_equal(p$p_value, t.test(a, b, paired = TRUE)$p.value)
  expect_equal(ev_paired(d, "a", "b", score = "s", item = "q", model = "m")$se, p$se)
  d$q <- 1:200
  u <- ev_unpaired(d, "a", "b", score = s, item = q, model = m)
  expect_equal(u$p_value, t.test(a, b)$p.value)
  expect_error(ev_score(d, model = "a", score = s, item = q), "as_eval\\(data, model")
})

# Leaderboards ------------------------------------------------------------

test_that("n_games counts both sides of a comparison", {
  d <- games(list("x", "y", 60, 40), list("z", "x", 20, 30))
  m <- elo(d)$models
  expect_equal(m$n_games[match(c("x", "y", "z"), m$model)], c(150L, 100L, 50L))
})

test_that("an unknown winner is an error", {
  d <- data.frame(l = "a", r = "b", w = rep(c("a", "b", "tie", NA), c(12, 8, 3, 2)))
  # Two models: the gap is the log odds of the decided games
  expect_equal(diff(range(elo(d)$models$strength)), log(12 / 8), tolerance = 1e-6)
  bad <- d; bad$w[bad$w == "a"] <- "A"
  expect_error(elo(bad), "12 values of `winner`")
  side <- d; side$w <- ifelse(side$w == "a", "model_a", "model_b")
  expect_error(elo(side, ties = "split"), "model_a")
  code <- d; code$w <- rep(1:2, length.out = 25)
  expect_error(elo(code), "such as \"2\"")
})

test_that("unbeaten and winless models are infinite and the rest keep their ratings", {
  core <- games(list("b", "c", 30, 20), list("c", "d", 25, 15), list("b", "d", 18, 12))
  d <- rbind(core, games(list("a", "b", 10, 0), list("d", "e", 10, 0)))
  expect_warning(r <- elo(d), "no finite rating")
  m <- r$models
  expect_equal(m$elo[m$model == "a"], Inf)
  expect_equal(m$elo[m$model == "e"], -Inf)
  expect_true(all(is.na(m$se[m$model %in% c("a", "e")])))
  expect_false(r$converged)

  # The three linked models, fitted directly with b as the reference
  x <- cbind(c = (core$l == "c") - (core$r == "c"), d = -(core$r == "d"))
  cf <- c(0, coef(glm(core$w ~ x - 1, family = binomial())))
  expect_equal(m$elo[match(c("b", "c", "d"), m$model)],
               unname(1500 + 400 / log(10) * (cf - mean(cf))), tolerance = 1e-6)
  expect_output(print(r), "Inf")
})

test_that("a model placed by nothing is NA, and two models can be infinite", {
  expect_warning(r <- elo(games(list("a", "b", 6, 6), list("a", "m", 5, 0),
                                list("u", "m", 5, 0))), "not placed")
  expect_true(is.na(r$models$elo[r$models$model == "u"]))
  expect_warning(r2 <- elo(games(list("x", "y", 12, 0))), "no gap between models")
  expect_equal(r2$models$elo, c(Inf, -Inf))
})

test_that("groups that cannot share a scale are named", {
  apart <- games(list("a", "b", 10, 8), list("c", "d", 9, 7))
  expect_error(elo(apart), "\\(a, b\\).*\\(c, d\\)")
  one_way <- rbind(apart, games(list("a", "c", 5, 0)))
  expect_error(elo(one_way), "\\(a, b\\).*\\(c, d\\)")
  tied <- rbind(apart, data.frame(l = "a", r = "c", w = 0.5))
  expect_error(elo(tied), "1 tie was dropped")
  expect_true(all(is.finite(elo(tied, ties = "split")$models$elo)))
})

test_that("dropped items are reported", {
  set.seed(3)
  d <- data.frame(q = c(1:60, 1:60, 1:20), m = rep(c("a", "b", "c"), c(60, 60, 20)),
                  s = rbinom(140, 1, 0.6))
  e <- as_eval(d, score = s, item = q, model = m)
  expect_warning(r <- ev_rank(e, R = 50, seed = 1), "Dropped 40 items")
  expect_equal(r$n_items, 20L)
  expect_warning(ev_variance_reduction(e, model = "a", reference = "c",
                                       mu_reference = 0.6), "Dropped 40 items")
})

test_that("rank limits are whole ranks", {
  set.seed(4)
  d <- do.call(rbind, lapply(letters[1:6], function(m) {
    data.frame(q = 1:40, m = m, s = rbinom(40, 1, 0.6))
  }))
  e <- as_eval(d, score = s, item = q, model = m)
  lims <- unlist(lapply(1:10, function(i) {
    unlist(ev_rank(e, R = 41, seed = i)$models[c("rank_low", "rank_high")])
  }))
  expect_true(all(lims == round(lims)))
})

# Estimates and tests -----------------------------------------------------

test_that("items with one response count towards sampling noise", {
  # Item variances 0.5, 0.5, 0 and 2 / 9 * 3 / 2 from hand; item 5 has one draw
  s <- list(c(0, 1), c(1, 0), c(1, 1), c(0, 0, 1), 1)
  d <- data.frame(q = rep(1:5, lengths(s)), s = unlist(s))
  v <- c(0.5, 0.5, 0, 1 / 3)
  noise <- mean(c(v, mean(v)) / c(2, 2, 2, 3, 1))
  r <- ev_resample(as_eval(d, score = s, item = q))
  expect_equal(r$var_between_raw, var(c(0.5, 0.5, 1, 1 / 3, 1)) - noise)
})

test_that("variance_reduction is clustered on both sides", {
  d <- clustered(sd = 1.5)
  set.seed(5)
  b <- rbinom(200, 1, plogis(rnorm(20, 0, 1.5)[d$p]))
  two <- data.frame(q = rep(d$q, 2), p = rep(d$p, 2), m = rep(c("a", "b"), each = 200),
                    s = c(d$s, b))
  r <- ev_paired(as_eval(two, score = s, item = q, model = m, cluster = p), "a", "b")
  # Equal clusters: the clustered variance of a mean is that of the cluster means
  v <- function(z) var(tapply(z, d$p, mean)) / 20
  expect_equal(r$se_unpaired^2, v(d$s) + v(b))
  expect_equal(r$variance_reduction, (v(d$s) + v(b)) / v(d$s - b))
})

test_that("the type of judge scores does not depend on their units", {
  set.seed(6)
  g <- sample(c(0, 0.5, 1), 200, TRUE)
  j <- ifelse(runif(200) < 0.8, g, sample(c(0, 0.5, 1), 200, TRUE))
  half <- ev_judge_agreement(j, g)
  expect_equal(half$type, "categorical")
  expect_equal(half$accuracy, mean(j == g))
  p_e <- sum(prop.table(table(j)) * prop.table(table(g)))
  expect_equal(half$kappa, (mean(j == g) - p_e) / (1 - p_e))
  # Rounding error does not make a new category
  expect_equal(ev_judge_agreement(rep(c(0.1 + 0.2, 0.6, 0.9), 5),
                                  rep(c(0.3, 0.6, 0.9), 5))$accuracy, 1)
  # Continuous scores stay continuous however few there are
  for (n in 3:5) {
    expect_equal(ev_judge_agreement(runif(n), runif(n))$type, "continuous")
  }
})

test_that("McNemar matches mcnemar.test for balanced and unbalanced counts", {
  for (k in list(c(5, 5), c(6, 5), c(9, 2), c(1, 1))) {
    g <- c(rep(0, k[1]), rep(1, k[2]), rep(0:1, 20))
    j <- c(rep(1, k[1]), rep(0, k[2]), rep(0:1, 20))
    r <- ev_judge_agreement(j, g)
    ref <- mcnemar.test(table(j, g))
    expect_equal(r$mcnemar_statistic, unname(ref$statistic))
    expect_equal(r$mcnemar_p_value, ref$p.value)
  }
})

test_that("ev_multi takes comparisons, not scores", {
  a <- ev_score(rep(c(1, 0, 0), 20))
  expect_error(ev_multi(list(a, a)), "must come from")
  expect_error(ev_multi(list()), "is empty")
  expect_error(ev_multi(data.frame(estimate = numeric(0), se = numeric(0))), "is empty")
})

test_that("ev_multi keeps the names it is given", {
  z <- list(estimate = 0.1, se = 0.05)
  expect_equal(ev_multi(list(maths = z, z, law = z))$tasks$task,
               c("maths", "task_2", "law"))
})

test_that("the zero standard error warning uses the level asked for", {
  lo <- prop.test(50, 50, conf.level = 0.99, correct = FALSE)$conf.int[1]
  expect_warning(ev_score(rep(1, 50), level = 0.99), sprintf("%.4f", lo), fixed = TRUE)
})

test_that("a zero-width interval always comes with a warning", {
  d <- data.frame(q = rep(1:10, 2), m = rep(c("a", "b"), each = 10),
                  s = rep(1:0, each = 10))
  e <- as_eval(d, score = s, item = q, model = m)
  expect_warning(r <- ev_paired(e, "a", "b"), "Every difference is identical")
  expect_equal(c(r$conf_low, r$conf_high), c(1, 1))
  expect_warning(ev_unpaired(e, "a", "b"), "interval has no width")
  w <- testthat::capture_warnings(ev_bootstrap(e, "a", R = 20))
  expect_match(w, "interval has no width", all = FALSE)
})

test_that("a standard error made of rounding error is zero", {
  d <- data.frame(q = rep(1:3, 2), m = rep(c("a", "b"), each = 3),
                  s = c(0.9, 0.8, 0.7, 0.8, 0.7, 0.6))
  e <- as_eval(d, score = s, item = q, model = m)
  expect_warning(r <- ev_paired(e, "a", "b"), "Every difference is identical")
  expect_equal(r$se, 0)
  expect_true(is.na(r$p_value))
})

test_that("icc without cluster_size gives a warning", {
  expect_warning(ev_power(delta = 0.1, sd_diff = 0.5, icc = 0.2), "no effect")
  expect_warning(ev_mde(n_items = 200, sd_diff = 0.5, icc = 0.2), "no effect")
  expect_no_warning(ev_power(delta = 0.1, sd_diff = 0.5, icc = 0.2, cluster_size = 8))
})

test_that("ev_mde works for few items and a small alpha", {
  r <- ev_mde(n_items = 3, sd_diff = 1, alpha = 1e-4)
  # Power at the reported effect, from the non-central t
  crit <- qt(5e-5, 2, lower.tail = FALSE)
  expect_equal(pt(crit, 2, ncp = r$mde * sqrt(3), lower.tail = FALSE), 0.8,
               tolerance = 1e-6)
})

# Reporting ---------------------------------------------------------------

test_that("ev_table refuses results that are not one estimate", {
  set.seed(7)
  g <- rbinom(100, 1, 0.5)
  agree <- ev_judge_agreement(ifelse(runif(100) < 0.8, g, 1 - g), g)
  expect_error(ev_table(judge = agree), "not one estimate")
  expect_error(ev_table(elo(games(list("a", "b", 8, 6)))), "not one estimate")
  expect_error(ev_table(ev_power(delta = 0.1, sd_diff = 0.5)), "not one estimate")
  expect_error(ev_table(ev_mde(n_items = 100, sd_diff = 0.5)), "not one estimate")
})

test_that("ev_table gives the size of an unpaired comparison", {
  d <- data.frame(q = 1:50, m = rep(c("a", "b"), c(30, 20)), s = rep(0:1, 25))
  u <- ev_unpaired(as_eval(d, score = s, item = q, model = m), "a", "b")
  expect_equal(ev_table(u)$n, 50L)
})

test_that("ev_plot passes graphical parameters on", {
  z <- ev_score(rep(c(1, 1, 0), 20))
  f <- tempfile(fileext = ".pdf")
  grDevices::pdf(f)
  on.exit({ grDevices::dev.off(); unlink(f) })
  # Base graphics adds 4 per cent at each end
  ev_plot(z, xlim = c(0, 1))
  expect_equal(graphics::par("usr")[1:2], c(-0.04, 1.04))
  ev_plot(ev_table(z), xlim = c(0, 2))
  expect_equal(graphics::par("usr")[1:2], c(-0.08, 2.08))
  expect_equal(nrow(ev_plot(z, b = z, xlim = c(0, 1))), 2L)
  expect_error(ev_plot(z, 3), "named graphical parameter")
  expect_error(ev_plot(ev_table(z), z), "cannot be added")
  expect_error(ev_plot(ev_power(delta = 0.1, sd_diff = 0.5)), "not one estimate")
  expect_equal(nrow(ev_plot(suppressWarnings(
    elo(games(list("a", "b", 8, 6), list("c", "a", 5, 0)))))), 3L)
})
