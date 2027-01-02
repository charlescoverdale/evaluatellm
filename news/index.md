# Changelog

## evaluatellm (development version)

### Cut to 13 functions

The package had 19 functions. The six that went gave weak margins of
error, had no published source, repeated another function, or did what
others do better. Each of the 13 that stay now has a check of how often
its interval or test is right, and the help pages give the results.

| Removed | Use instead |
|----|----|
| `ev_cluster()` | `ev_score(as_eval(d, score = , item = , cluster = ))`, which gives the same figures. Name the column of the groups in [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md): without it, [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md) treats the questions as unrelated and says nothing. [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md) has how alike the questions in a group are |
| `ev_bootstrap()` | `boot()` in the boot package. With groups, resample the groups: `boot(split(score, group), function(x, i) median(unlist(x[i])), R = 999)` |
| `ev_rank()` | [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md) for each pair and [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md) for all the pairs together, or `csranks()` in the csranks package for margins of error on ranks |
| `ev_elo()` | `BTm()` and `BTabilities()` in the BradleyTerry2 package |
| `ev_variance_reduction()` | With one row for each question, `predict(lm(new ~ reference), data.frame(reference = known), interval = "confidence")`, where `known` is the reference model’s score on the full benchmark |
| `ev_judge_agreement()` | `kappa2()` and `agree()` in the irr package, and [`mcnemar.test()`](https://rdrr.io/r/stats/mcnemar.test.html). Or the judgeaudit package |

### If you used a removed function

These faults are in version 0.1.0, the one on CRAN:

- `ev_elo()` read any winner it did not know as a tie, so a name spelt
  another way, such as `"A"` for `"a"`, gave wrong ratings without a
  message. A model that never lost got an arbitrary rating, 3882 in one
  example. `n_games` counted only the games listed under `model_a`.
- `ev_bootstrap()` gave intervals that were too narrow with few
  clusters. With 10, a 95% interval held the truth about 90% of the
  time.
- `ev_rank()` gave rank intervals that are not valid when models are
  nearly level, and dropped questions that not every model had answered
  without a message.
- `ev_variance_reduction()` did not allow for estimating `theta`, so its
  interval was too narrow with few questions: a 95% interval held the
  truth 92% of the time with
  10. It also left the cluster column out.
- `ev_judge_agreement()` treated marks such as 0, 0.5 and 1 as
  measurements and not as categories. Its McNemar statistic was 0.1
  instead of 0 when the disagreements were balanced. Limits of agreement
  were always at 95%, whatever `level` said.

### Corrections from the last check

- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  warns that people saw few mistakes whatever the scale of the judge’s
  marks. The warning came only if they were on the scale of the labels.
  A judge that passes 5% of wrong answers gave a 95% interval that held
  the truth 48% of the time with 20 labels, with a warning for marks of
  0 and 1 and none for the same marks as 1 and 5.
- It also warns when fewer than five of the labels are fails, or fewer
  than five are passes. Even when people saw the judge make five
  mistakes or more, the 95% interval then held the truth 79 to 89% of
  the time in five of six simulated designs (`data-raw/few-fails.R`).
- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  stops if you set `lambda` and only one answer has no label, and warns
  if fewer than ten have none. With one, it reported a standard error of
  0.04 where 0.49 was right.
- The help of
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  says how badly the interval does with a good judge and few labels: 69
  to 79% with 20 labels for two judges that err both ways, but seldom.
  The help of
  [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  says that two or three clusters with most of the questions bring a 95%
  interval down to 87 to 92%.
- [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  stops if `power` is half of `alpha` or less. It gave a negative
  difference.
- The description no longer mentions `ev_variance_reduction()`, which is
  gone. The help names the sources of the methods in
  [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  and of the design effect.

### Corrections: results change

- **Planning from a pilot with clusters.**
  [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  took the pilot’s clusters to be the size of the planned ones, without
  saying so. With 2 questions to a passage in the pilot and 16 in the
  plan,
  [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  could ask for about half of the questions needed: in one simulation
  the power was 47% instead of 80%. They now work out from the pilot how
  alike the questions in a cluster are, and apply that to
  `cluster_size`. Left out, `cluster_size` is the average in the pilot.
  With clusters of the same size in both, the answer is as before, up to
  rounding.

- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  rounds up to whole clusters. It said 133 clusters of 8 and 1,058
  questions, which is now 1,064.

- `ev_judge_power(target_mde = )` asked for too few labels, because it
  used the normal distribution where
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  uses t. The power was 51% with 5 labels and 75% with 18, instead of
  80%. It now asks for 7 and 20 in those cases. With about 70 labels or
  more it adds two. Plans made with `target_se` don’t change.

- **Clusters of different sizes.**
  [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  and `ev_cluster()` gave standard errors that were too small. In a
  simulation with 20 clusters, one of them holding half the questions, a
  95% interval held the truth about 76% of the time. It is now 94%. They
  use the “CR2” variance with Satterthwaite degrees of freedom, and give
  the same answer as the clubSandwich package. Nothing changes when
  clusters are the same size.

- [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  and
  [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  now allow for clusters. They left the cluster column out.

- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  uses the t distribution and allows for tuning `lambda`, so intervals
  are wider with few human labels. The old 95% interval held the truth
  88% of the time with 10 labels and 93% with 20, on continuous scores.

- [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  no longer understates luck when some questions have one response. In
  one example, with half of them at one response, the variance between
  questions was 0.185 against a true value of 0.090. It is now 0.091.

- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  uses the clusters in `se_unpaired` and on both sides of
  `variance_reduction`. In one example with two unrelated models, where
  that should be about 1, it was 0.17 and is now 0.92.

- [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  gives no average for results that compare different pairs of models.

- The warning for a standard error of zero quotes the Wilson interval at
  the `level` you ask for. It was always the 95% one. It is no longer
  quoted for clustered data, which it does not allow for.

### New errors and warnings

Each of these used to give a wrong or empty answer without saying so.

- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  stops when a question id appears in more than one cluster. Questions
  numbered afresh in each cluster were merged: 20 passages with
  questions 1 to 30 were read as 30 questions in one cluster, with a
  standard error of zero instead of 0.044. Paste the cluster and the
  number together first.
- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  stops on missing clusters, questions or models. Rows without a cluster
  made the standard error too small. It warns when `sample` is given
  without `item`.
- Naming columns again for data that has been through
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  is an error. The names were ignored.
- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  warns when people agree with the judge on every label, as the interval
  then takes the judge to be perfect, and when they disagree on fewer
  than five, as it can then be too narrow. It also warns when the
  labelled answers are plainly not a random sample, and stops on
  infinite values, which it read as unlabelled.
- [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  stops when the same two models are compared in opposite directions,
  which cancelled them out. It stops on a missing `df`, which it read as
  infinite, and on
  [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  results.
- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  stop when given more than one source for the spread of the difference,
  when `correlation` is impossible for `p_a` and `p_b`, and when `delta`
  looks like a percentage. They warn when `icc` has no effect, when
  `cluster_size` is given without `icc`, and when a pilot is too small
  to show that the questions in a cluster are alike.
- [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  stops when given both `target_se` and `target_mde`, and warns when no
  number of labels will do.
- [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md)
  stops when there is nothing to work it out from. It returned `NA`.
- `cluster` must be `TRUE` or `FALSE` in
  [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  and
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md).
  A column name there was ignored.
- One cluster is always an error.

### Fixes

- A `cluster` column stored as a factor with unused levels, as after
  taking a subset, no longer stops with a message about missing values.
- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  and
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  take a plain data frame, as documented. They have a new argument,
  `model`, for the model column. With two models in the data, you need
  to name only one or neither.
- [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md)
  stops for results that are not one estimate with a standard error. It
  gave rows of `NA`.
- [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md)
  passes settings such as `xlim` on, as documented, and joins its axes.
- [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  works with very few questions and a small `alpha`.
- [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  is no longer slow for a large `n_total`.
- The help says more about when not to trust a result:
  [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  for several marks on the same answers,
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  with few questions, and
  [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  with clusters and
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  at high pass rates.
- The package needs rlang and now says so. Without it, every error
  message was replaced by one about a missing package.
- The description credited Miller (2024) with the adjustment for a
  reference model and the one for many tasks. Neither is in that paper.
- The README and the guide are rewritten, and every figure in them is
  worked out by code.

## evaluatellm 0.1.1

A correctness release. Several results change; each change is listed
with the reason.

- The power-tuned prediction-powered estimator (PPI++) was credited to
  Angelopoulos, Bates and Jordan in the DESCRIPTION, the help for
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  and the README. Its authors are Angelopoulos, Duchi and Zrnic, and it
  is now published in *The Annals of Applied Statistics*

  2026. <doi:10.1214/26-AOAS2215>. All three references are corrected.

- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  no longer clips the tuned `lambda` to `[0, 1]`. PPI++ allows any real
  value, and the estimator is unbiased for all of them. Clipping threw
  away part of the gain from a judge that reports probabilities or works
  on a compressed scale. Results change whenever the tuned value fell
  outside `[0, 1]`.
  [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  is unclipped to match.

- [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  now takes `sd_gold` and `sd_judge` from `pilot`, as its documentation
  always said. It previously took only the correlation and fell back to
  the defaults for both standard deviations. Explicit arguments still
  take precedence.
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  results now carry `sd_gold` and `sd_judge` to make this possible.

- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  now use the non-central t distribution, exactly as
  [`stats::power.t.test()`](https://rdrr.io/r/stats/power.t.test.html)
  does, with degrees of freedom of items minus one, or clusters minus
  one when questions are clustered. The normal approximation used before
  was optimistic, badly so with few clusters. Required sizes rise
  slightly; minimum detectable effects rise slightly. Results gain a
  `df` element.

- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  now refuse a cluster-robust `pilot` together with a positive `icc`.
  The pilot’s standard deviation already includes the design effect, so
  the combination counted clustering twice. The help now says the `icc`
  to plan with is that of the per-item differences, which is usually
  much smaller than the ICC of the scores.

- `ev_judge_agreement()` computed limits of agreement with 1.96 whatever
  `level` was set to. They now follow `level`. The help now says plainly
  that agreement is not validation.

- The print method for `ev_elo()` flagged the top two models as inside
  the noise band using the root sum of their squared standard errors and
  a fixed 1.96. Their strengths are estimated jointly and are
  correlated, so it now uses the standard error of the gap from the full
  covariance matrix, at the requested `level`. Results carry that matrix
  as `vcov`.

- [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md),
  [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  and `ev_variance_reduction()` do not use a cluster column, and now
  warn when one is present rather than silently reporting an
  independent-items standard error.

- Documentation: `ev_rank()` now says its bootstrap rank intervals are
  not valid confidence sets near ties and that `p_best` favours the
  observed leader. The README Limitations section gives simulated
  coverage for the interval near 0 and 1 and for few, uneven clusters.
  The README no longer claims vitals results pass straight into
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md):
  vitals scores are ordered factors and need converting first, and the
  README shows how.

## evaluatellm 0.1.0

CRAN release: 2026-09-15

Pre-submission audit fixes, ahead of the first CRAN release.

- `ev_bootstrap()` and `ev_rank()` called
  [`set.seed()`](https://rdrr.io/r/base/Random.html) on the global
  random stream and left it altered. A user who passed `seed` to make
  one call reproducible found every later random draw in their session
  silently shifted. The seed now applies for the duration of the call
  only and the user’s `.Random.seed` is restored on exit. Seeded calls
  remain reproducible and unseeded calls still vary.

- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  and `ev_cluster()` now warn when the interval has degenerated. A slice
  where every item passes gives a zero standard error, so the Wald
  interval collapses to a point and appears to claim certainty: 50 of 50
  correct reported `[1.0000, 1.0000]` where Wilson gives about
  `[0.93, 1.00]`. Too few clusters pushes a pass rate’s interval outside
  `[0, 1]`. Both are properties of the normal approximation rather than
  errors, so they warn rather than abort, and the binary case quotes the
  Wilson interval for comparison.

- README gains a Limitations section covering the interval method and
  where it degrades, the cluster-count requirement, the random-sampling
  assumption behind prediction-powered inference, and the difference
  between judge agreement and judge accuracy.

First release.

Statistical inference for language model evaluations, following Miller
(2024) <doi:10.48550/arXiv.2411.00640> for the core standard error and
experiment design results, and the prediction-powered inference
literature for the model judge functions.

### Scoring

- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  builds the long-format evaluation object every other function
  consumes, from a data frame or a bare vector of scores.
- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  reports a mean score with a central limit theorem standard error and
  confidence interval, switching to cluster-robust inference
  automatically when a cluster column is present.
- `ev_cluster()` gives the cluster-robust standard error with the design
  effect and intra-cluster correlation that explain it, and
  [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md)
  returns the intra-cluster correlation on its own.
- [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  separates between-item variance from response sampling noise when
  several responses are drawn per question, and projects the standard
  error achievable at any number of responses per item.
- `ev_bootstrap()` provides a cluster bootstrap for statistics that are
  not means.

### Comparison

- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  compares two models on the same questions and reports the variance
  saved by pairing.
- [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  handles disjoint question sets with a Welch interval.
- `ev_variance_reduction()` applies a control variate from a reference
  model with a known score on the full question bank.
- [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  adjusts across a benchmark suite, pools by inverse variance, and tests
  heterogeneity.

### Planning

- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  size a comparison and report its minimum detectable effect, both
  accounting for clustering.

### Model judges

- `ev_judge_agreement()` reports accuracy, Cohen’s kappa, and a McNemar
  test for systematic judge bias.
- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  implements the power-tuned prediction-powered estimator, combining
  many judge scores with a small human sample.
- [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  sizes the human labelling budget.

### Leaderboards

- `ev_rank()` gives bootstrap rank intervals and the probability each
  model is best.
- `ev_elo()` fits Bradley-Terry ratings with standard errors on the Elo
  scale.

### Reporting

- [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md)
  and
  [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md)
  collect results into a table and draw them with error bars.
