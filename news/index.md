# Changelog

## evaluatellm (development version)

### Intervals and checks

- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  uses the t distribution and allows for tuning `lambda`. **Results
  change**: intervals are wider with few human labels. The old 95%
  interval covered 88% of the time with 10 labels and 93% with 20, on
  continuous scores. Results gain `df`.

- [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
  allows for estimating `theta`, and gives the interval of a regression
  prediction from [`lm()`](https://rdrr.io/r/stats/lm.html). **Results
  change** slightly: the old 95% interval covered 92% of the time with
  10 questions. A `mu_reference` typed as a percentage, such as 63 for
  0.63, is an error.

- [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  stops when results compare the same two models in opposite directions.
  Pooling `new - old` with `old - new` cancelled them out and gave 0.
  Results for different pairs of models get adjusted p-values but no
  pooled effect.

- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  stop when `correlation` is impossible for `p_a` and `p_b`. Pass or
  fail scores averaging 0.9 and 0.5 cannot have a correlation above
  0.33. A value of 0.7 was accepted, and gave a sample size that was too
  small. A `delta` of 2, meant as two percentage points, is also an
  error.

- [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  works from a formula, so a large `n_total` is no longer slow. It
  checks `power`, `alpha`, `sd_gold` and `sd_judge`, and never returns
  fewer than the 3 labels that
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  needs.

- [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md)
  warns with fewer than 20 clusters or items, where its intervals are
  too narrow, and when `statistic` gives no value on some resamples. The
  help said its intervals protect as well as those of
  [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md).
  They do not with few clusters: 89% coverage against 94% with 10.

- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  and
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  accept either model name alone when the data hold two models.
  [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  accepts a single result.

- `rlang` is declared as a dependency. Without it, every error message
  was replaced by one about a missing package.

- The README is built from code. The help and the guide no longer say
  that pairing usually halves the standard error, that a correlation of
  0.7 is typical, or that Elo ratings are usually published without
  intervals. None had a source.

### Bug fixes

These came from an audit of every exported function against independent
calculations. The formulas for means, standard errors, kappa,
prediction-powered inference, Bradley-Terry strengths and power all
matched reference packages. The faults were in how items and clusters
are identified, in
[`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
and in the reporting functions.

#### Items and clusters

- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  stops when one item id appears in more than one cluster. Questions
  numbered afresh within each cluster were merged: 20 subjects with
  questions 1 to 30 were read as 30 items in one cluster, with a
  standard error of zero instead of 0.044. Paste the cluster and the
  number together first.

- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  stops on a missing cluster. Such rows were left out of the clustered
  standard error but still counted as items, which made it too small:
  0.018 instead of 0.028 with 300 of 400 clusters missing, and 95%
  intervals that covered 78% of the time. Give those questions a cluster
  of their own, or leave them out.

- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  stops on missing item or model labels. One missing model label turned
  every estimate into `NA`, and missing item ids dropped rows without a
  message.

- [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  warns when `sample` is given without `item`, because every draw then
  counts as a separate question. The check meant to catch this could
  never fire.

- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md),
  [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md)
  and
  [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
  stop when there is only one cluster, as
  [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md)
  already did. They reported a standard error of about zero.

- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  and
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  stop when `cluster` is not `TRUE` or `FALSE`. A column name, as in
  `ev_score(d, cluster = "passage")`, was ignored and gave the
  independent standard error. Name the column in
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md).

- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  and
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  take a plain data frame, as documented. They gain a `model` argument
  that names the model column: without it, R could not tell `model` from
  `model_a` and `model_b`. The help for the other functions says when
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  is needed first.

#### Leaderboards

- [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
  counts every game a model played in `n_games`. It counted only those
  listed under `model_a`. **Results change**: in a set of 1,200
  comparisons the first model showed 318 games instead of 614. Ratings
  were not affected.

- [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
  stops on a `winner` it does not recognise. Any unknown label was
  treated as a tie, so labels such as `"model_a"`, or `"A"` for a model
  called `"a"`, gave wrong ratings without a message.

- [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
  checks that finite ratings exist (Ford 1957). A model that never lost
  got an arbitrary rating, 3882 in one example, with a fit reported as
  converged. **Results change**: it is now rated `Inf`, one that never
  won is `-Inf`, and a warning names them. The rest are rated on the
  comparisons among themselves. If the models fall into groups that
  cannot be put on one scale, the function stops and names the groups,
  where it returned `NA` for every model.

- [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
  and
  [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
  warn when they drop items that not every model answered, as
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  does.

- [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
  rank limits are whole ranks. **Results change** where a limit fell
  between two ranks, such as 2.525.

#### Estimates and tests

- [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  no longer understates sampling noise when some items have one
  response. Those items were left out of the noise term. **Results
  change** in that case only: with half the items at one response, the
  variance between items was 0.185 against a true value of 0.090, and is
  now 0.091.

- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  uses the clusters on both sides of `variance_reduction` and in
  `se_unpaired`. **Results change** for clustered data: for two
  unrelated models, where the ratio should be about 1, it was 0.17 and
  is now 0.92.

- [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md)
  treats scores such as 0, 0.5 and 1 as categorical and reports accuracy
  and kappa. Only whole numbers were. The help gives the rule.

- [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md)
  gives a McNemar statistic of 0 when the disagreements are balanced, as
  [`mcnemar.test()`](https://rdrr.io/r/stats/mcnemar.test.html) does.
  **Results change**: 5 against 5 gave 0.1 with p = 0.75, and now gives
  0 with p = 1.

- [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  refuses
  [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  results. It tested whether each accuracy was zero and called the
  models significantly different.

- The warning for a zero standard error quotes the Wilson interval at
  the `level` asked for. It was always the 95% one: for 50 of 50 at
  `level = 0.99` it gave \[0.93, 1\] and now gives \[0.88, 1\].
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md),
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md),
  [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md),
  [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md)
  and
  [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
  give the warning too, and a standard error made only of rounding error
  counts as zero.

- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  warn when `icc` is given without `cluster_size`, since it then has no
  effect.
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  works for very few items with a small `alpha`.

#### Reporting

- [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md)
  stops for results that are not one estimate with a standard error,
  such as those from
  [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
  and
  [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md).
  They gave rows of `NA`, and
  [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md)
  had its sensitivity shown as a standard error.
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  results now show the number of items.

- [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md)
  passes graphical parameters such as `xlim` on, as documented. They
  were an error or were ignored.

- [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
  keeps the task names given when only some are missing, and says so
  when `results` is empty.

- Documentation: with 12 tasks and no true difference, the chance of a
  false win is 46%, not more than half
  ([`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)).
  A design effect of 3.1 widens an interval 1.8 times, not 1.6
  ([`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md)).
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  is never less precise than the human labels alone in large samples
  only: with a useless judge its variance is about 6% larger at 20
  labels and 2% at 50.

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
  away most of the gain from a judge that reports probabilities or works
  on a compressed scale: in one such case the unclipped standard error
  is 0.013 where the clipped one was 0.024. Results change whenever the
  tuned value fell outside `[0, 1]`.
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

- [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md)
  computed limits of agreement with 1.96 whatever `level` was set to.
  They now follow `level`. The help now says plainly that agreement is
  not validation.

- The print method for
  [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
  flagged the top two models as inside the noise band using the root sum
  of their squared standard errors and a fixed 1.96. Their strengths are
  estimated jointly and are correlated, so it now uses the standard
  error of the gap from the full covariance matrix, at the requested
  `level`. Results carry that matrix as `vcov`.

- [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md),
  [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  and
  [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
  do not use a cluster column, and now warn when one is present rather
  than silently reporting an independent-items standard error.

- Documentation:
  [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
  now says its bootstrap rank intervals are not valid confidence sets
  near ties and that `p_best` favours the observed leader. The README
  Limitations section gives simulated coverage for the interval near 0
  and 1 and for few, uneven clusters. The README no longer claims vitals
  results pass straight into
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md):
  vitals scores are ordered factors and need converting first, and the
  README shows how.

## evaluatellm 0.1.0

CRAN release: 2026-09-15

Pre-submission audit fixes, ahead of the first CRAN release.

- [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md)
  and
  [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
  called [`set.seed()`](https://rdrr.io/r/base/Random.html) on the
  global random stream and left it altered. A user who passed `seed` to
  make one call reproducible found every later random draw in their
  session silently shifted. The seed now applies for the duration of the
  call only and the user’s `.Random.seed` is restored on exit. Seeded
  calls remain reproducible and unseeded calls still vary.

- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)
  and
  [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md)
  now warn when the interval has degenerated. A slice where every item
  passes gives a zero standard error, so the Wald interval collapses to
  a point and appears to claim certainty: 50 of 50 correct reported
  `[1.0000, 1.0000]` where Wilson gives about `[0.93, 1.00]`. Too few
  clusters pushes a pass rate’s interval outside `[0, 1]`. Both are
  properties of the normal approximation rather than errors, so they
  warn rather than abort, and the binary case quotes the Wilson interval
  for comparison.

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
- [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md)
  gives the cluster-robust standard error with the design effect and
  intra-cluster correlation that explain it, and
  [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md)
  returns the intra-cluster correlation on its own.
- [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  separates between-item variance from response sampling noise when
  several responses are drawn per question, and projects the standard
  error achievable at any number of responses per item.
- [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md)
  provides a cluster bootstrap for statistics that are not means.

### Comparison

- [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  compares two models on the same questions and reports the variance
  saved by pairing.
- [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  handles disjoint question sets with a Welch interval.
- [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
  applies a control variate from a reference model with a known score on
  the full question bank.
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

- [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md)
  reports accuracy, Cohen’s kappa, and a McNemar test for systematic
  judge bias.
- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  implements the power-tuned prediction-powered estimator, combining
  many judge scores with a small human sample.
- [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
  sizes the human labelling budget.

### Leaderboards

- [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
  gives bootstrap rank intervals and the probability each model is best.
- [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md)
  fits Bradley-Terry ratings with standard errors on the Elo scale.

### Reporting

- [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md)
  and
  [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md)
  collect results into a table and draw them with error bars.
