# How often does the 95% interval of ev_judge_debias() hold the truth when the labels hold
# fewer than five fails, but people saw the judge make five mistakes or more? The figures
# are behind the warning about few fails. About two minutes; run from the package folder.
suppressMessages(pkgload::load_all(".", quiet = TRUE))
set.seed(20261230)

designs <- data.frame(
  labels      = c(60, 60, 100, 200, 60, 40),
  pass_rate   = c(0.95, 0.95, 0.97, 0.985, 0.90, 0.93),
  passes_good = c(0.95, 0.90, 0.93, 0.95, 0.85, 0.80), # the judge passes this share of right answers
  passes_bad  = c(0.95, 0.20, 0.30, 0.30, 0.30, 0.20)  # and this share of wrong ones
)
answers <- 3000

one <- function(d) {
  truth <- rbinom(answers, 1, d$pass_rate)
  judge <- rbinom(answers, 1, ifelse(truth == 1, d$passes_good, d$passes_bad))
  seen <- seq_len(d$labels)
  gold <- replace(rep(NA, answers), seen, truth[seen])
  r <- suppressWarnings(ev_judge_debias(judge, gold))
  c(fails = sum(truth[seen] == 0), mistakes = sum(judge[seen] != truth[seen]),
    held = r$conf_low <= mean(truth) && r$conf_high >= mean(truth))
}

for (i in seq_len(nrow(designs))) {
  runs <- replicate(1500, one(designs[i, ]))
  few  <- runs["fails", ] < 5 & runs["mistakes", ] >= 5
  many <- runs["fails", ] >= 5 & runs["mistakes", ] >= 5
  cat(sprintf("%3d labels, %4.1f%% pass, judge passes %2.0f%% and %2.0f%%: held %.1f%% with few fails (%d samples), %.1f%% with five or more (%d)\n",
              designs$labels[i], 100 * designs$pass_rate[i], 100 * designs$passes_good[i], 100 * designs$passes_bad[i],
              100 * mean(runs["held", few]), sum(few), 100 * mean(runs["held", many]), sum(many)))
}
