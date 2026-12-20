# evaluatellm 0.1.1

A correctness release. Several results change; each change is listed with the
reason.

* The power-tuned prediction-powered estimator (PPI++) was credited to
  Angelopoulos, Bates and Jordan in the DESCRIPTION, the help for
  `ev_judge_debias()` and the README. Its authors are Angelopoulos, Duchi and
  Zrnic, and it is now published in *The Annals of Applied Statistics*
  (2026) <doi:10.1214/26-AOAS2215>. All three references are corrected.

* `ev_judge_debias()` no longer clips the tuned `lambda` to `[0, 1]`. PPI++
  allows any real value, and the estimator is unbiased for all of them.
  Clipping threw away most of the gain from a judge that reports
  probabilities or works on a compressed scale: in one such case the
  unclipped standard error is 0.013 where the clipped one was 0.024. Results
  change whenever the tuned value fell outside `[0, 1]`. `ev_judge_power()`
  is unclipped to match.

* `ev_judge_power()` now takes `sd_gold` and `sd_judge` from `pilot`, as its
  documentation always said. It previously took only the correlation and fell
  back to the defaults for both standard deviations. Explicit arguments still
  take precedence. `ev_judge_debias()` results now carry `sd_gold` and
  `sd_judge` to make this possible.

* `ev_power()` and `ev_mde()` now use the non-central t distribution, exactly
  as `stats::power.t.test()` does, with degrees of freedom of items minus one,
  or clusters minus one when questions are clustered. The normal
  approximation used before was optimistic, badly so with few clusters.
  Required sizes rise slightly; minimum detectable effects rise slightly.
  Results gain a `df` element.

* `ev_power()` and `ev_mde()` now refuse a cluster-robust `pilot` together
  with a positive `icc`. The pilot's standard deviation already includes the
  design effect, so the combination counted clustering twice. The help now
  says the `icc` to plan with is that of the per-item differences, which is
  usually much smaller than the ICC of the scores.

* `ev_judge_agreement()` computed limits of agreement with 1.96 whatever
  `level` was set to. They now follow `level`. The help now says plainly that
  agreement is not validation.

* The print method for `ev_elo()` flagged the top two models as inside the
  noise band using the root sum of their squared standard errors and a fixed
  1.96. Their strengths are estimated jointly and are correlated, so it now
  uses the standard error of the gap from the full covariance matrix, at the
  requested `level`. Results carry that matrix as `vcov`.

* `ev_unpaired()`, `ev_resample()` and `ev_variance_reduction()` do not use a
  cluster column, and now warn when one is present rather than silently
  reporting an independent-items standard error.

* Documentation: `ev_rank()` now says its bootstrap rank intervals are not
  valid confidence sets near ties and that `p_best` favours the observed
  leader. The README Limitations section gives simulated coverage for the
  interval near 0 and 1 and for few, uneven clusters. The README no longer
  claims vitals results pass straight into `as_eval()`: vitals scores are
  ordered factors and need converting first, and the README shows how.

# evaluatellm 0.1.0

Pre-submission audit fixes, ahead of the first CRAN release.

* `ev_bootstrap()` and `ev_rank()` called `set.seed()` on the global random
  stream and left it altered. A user who passed `seed` to make one call
  reproducible found every later random draw in their session silently
  shifted. The seed now applies for the duration of the call only and the
  user's `.Random.seed` is restored on exit. Seeded calls remain
  reproducible and unseeded calls still vary.

* `ev_score()` and `ev_cluster()` now warn when the interval has
  degenerated. A slice where every item passes gives a zero standard error,
  so the Wald interval collapses to a point and appears to claim certainty:
  50 of 50 correct reported `[1.0000, 1.0000]` where Wilson gives about
  `[0.93, 1.00]`. Too few clusters pushes a pass rate's interval outside
  `[0, 1]`. Both are properties of the normal approximation rather than
  errors, so they warn rather than abort, and the binary case quotes the
  Wilson interval for comparison.

* README gains a Limitations section covering the interval method and where
  it degrades, the cluster-count requirement, the random-sampling assumption
  behind prediction-powered inference, and the difference between judge
  agreement and judge accuracy.

First release.

Statistical inference for language model evaluations, following Miller (2024)
<doi:10.48550/arXiv.2411.00640> for the core standard error and experiment
design results, and the prediction-powered inference literature for the model
judge functions.

## Scoring

* `as_eval()` builds the long-format evaluation object every other function
  consumes, from a data frame or a bare vector of scores.
* `ev_score()` reports a mean score with a central limit theorem standard error
  and confidence interval, switching to cluster-robust inference automatically
  when a cluster column is present.
* `ev_cluster()` gives the cluster-robust standard error with the design effect
  and intra-cluster correlation that explain it, and `ev_icc()` returns the
  intra-cluster correlation on its own.
* `ev_resample()` separates between-item variance from response sampling noise
  when several responses are drawn per question, and projects the standard
  error achievable at any number of responses per item.
* `ev_bootstrap()` provides a cluster bootstrap for statistics that are not
  means.

## Comparison

* `ev_paired()` compares two models on the same questions and reports the
  variance saved by pairing.
* `ev_unpaired()` handles disjoint question sets with a Welch interval.
* `ev_variance_reduction()` applies a control variate from a reference model
  with a known score on the full question bank.
* `ev_multi()` adjusts across a benchmark suite, pools by inverse variance, and
  tests heterogeneity.

## Planning

* `ev_power()` and `ev_mde()` size a comparison and report its minimum
  detectable effect, both accounting for clustering.

## Model judges

* `ev_judge_agreement()` reports accuracy, Cohen's kappa, and a McNemar test
  for systematic judge bias.
* `ev_judge_debias()` implements the power-tuned prediction-powered estimator,
  combining many judge scores with a small human sample.
* `ev_judge_power()` sizes the human labelling budget.

## Leaderboards

* `ev_rank()` gives bootstrap rank intervals and the probability each model is
  best.
* `ev_elo()` fits Bradley-Terry ratings with standard errors on the Elo scale.

## Reporting

* `ev_table()` and `ev_plot()` collect results into a table and draw them with
  error bars.
