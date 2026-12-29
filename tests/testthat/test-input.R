test_that("a column can be named with or without quotes", {
  a <- as_eval(uneven, score = s, item = q, model = m, cluster = cl)
  expect_identical(a, as_eval(uneven, score = "s", item = "q", model = "m", cluster = "cl"))
  expect_identical(as_eval(a), a)
  expect_equal(as_eval(c(TRUE, FALSE, TRUE))$score, c(1, 0, 1))
})

test_that("bad data stop with a message that names the argument", {
  expect_error(as_eval(letters), "`data` must be a data frame or a vector")
  expect_error(as_eval(c(1, NA, 1)), "`data` has 1 missing")
  expect_error(as_eval(numeric(0)), "`data` is empty")
  expect_error(as_eval(uneven[0, ], score = s), "no rows")
  expect_error(as_eval(uneven, item = q), "`score` is required")
  expect_error(as_eval(uneven, score = nope), "`score`: there is no column \"nope\"")
  expect_error(as_eval(data.frame(g = factor(c("C", "I"))), score = g), "1 for right and 0 for wrong")
  expect_error(as_eval(c(1, 0), item = q), "`data` is a vector")
  e <- as_eval(uneven, score = s, item = q, model = m)
  expect_error(ev_score(e, "a", item = q), "cannot be named again")
  expect_error(ev_score(e[e$model == "z", ]), "no rows")
  expect_error(ev_score(e[c("item", "score")]), "lost its \"model\" column")
  for (gap in c("q", "m", "cl")) {
    d <- uneven; d[[gap]][1:2] <- NA
    expect_error(as_eval(d, score = s, item = q, model = m, cluster = cl), "2 missing values")
  }
})

test_that("question ids that start again in each cluster are an error", {
  d <- data.frame(p = rep(1:20, each = 5), k = rep(1:5, 20), s = rep(c(1, 0, 1, 1), 25))
  expect_error(as_eval(d, score = s, item = k, cluster = p), "paste\\(p, k\\)")
  d$id <- paste(d$p, d$k)
  r <- ev_score(as_eval(d, score = s, item = id, cluster = p))
  expect_equal(c(r$n_items, r$n_clusters), c(100, 20))
  # Without a cluster column, the number of the response gives it away
  d$draw <- 1
  expect_error(as_eval(d, score = s, item = k, sample = draw), "95 rows repeat")
  d$draw <- 1:100
  expect_warning(as_eval(d, score = s, sample = draw), "separate question")
})

test_that("a level that no row uses is not a cluster", {
  d <- uneven[uneven$m == "a", ]
  d$cl <- factor(d$cl, levels = 1:9)
  a <- quiet(ev_score(as_eval(d, score = s, item = q, cluster = cl)))
  d$cl <- as.integer(d$cl)
  expect_equal(a, quiet(ev_score(as_eval(d, score = s, item = q, cluster = cl))))
  expect_equal(a$n_clusters, 5)
})

test_that("models and settings are checked", {
  e <- as_eval(uneven, score = s, item = q, model = m, cluster = cl)
  expect_error(ev_score(e), "holds 2 models")
  expect_error(ev_score(e, "z"), "\"z\" not found")
  expect_error(ev_score(e, c("a", "b")), "one model, not 2")
  expect_error(ev_score(e, "a", level = 95), "such as 0.95")
  expect_error(ev_score(e, "a", cluster = "cl"), "TRUE.*FALSE")
  expect_error(ev_score(1), "at least 2 questions")
  expect_error(ev_cluster(c(1, 0, 1)), "no cluster column")
  expect_error(ev_paired(e, "a", "a"), "different models")
  expect_identical(ev_paired(e, model_b = "a")$model_a, "b")
})
