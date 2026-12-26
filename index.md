# evaluatellm

Language model evaluations are experiments, and experiments have
standard errors. Almost no published evaluation reports one.
`evaluatellm` supplies the inference: standard errors that respect how
questions were sampled, model comparisons that use the pairing you
already have, power calculations that tell you whether an evaluation can
answer its question before you run it, and prediction-powered estimators
that let a small set of human labels correct a large set of model-judge
scores.

It is a pure computation package. It runs no evaluations and calls no
APIs: give it scores from any harness and it gives you the statistics.

## Installation

``` r

install.packages("evaluatellm")
```

Development version:

``` r

# install.packages("pak")
pak::pak("charlescoverdale/evaluatellm")
```

## The problem in one number

Reading comprehension evaluations ask several questions about each
passage. Those questions are not independent draws, so the usual
standard error is wrong. Across 1,500 simulated evaluations of 30
passages with 10 questions each, nominal 95 per cent intervals actually
covered the true value:

| Method                                            | Coverage  | Mean width |
|---------------------------------------------------|-----------|------------|
| Cluster-robust (`ev_score` with a cluster column) | **95.1%** | 0.191      |
| Ignoring clustering                               | **74.5%** | 0.112      |

One evaluation in four was reporting an interval that did not contain
the answer.

## Usage

``` r

library(evaluatellm)

e <- as_eval(results, score = correct, item = q, model = model, cluster = passage)

ev_score(e, "new")
#> Evaluation score: new
#>
#>   Estimate   0.6950
#>   Std. error 0.0401
#>   95% CI     [0.6144, 0.7756]
#>
#>   Items      400
#>   Clusters   50
#>   Design eff 3.03 (SE is 1.74x the independent estimate)
#>   Cluster-robust standard error, t on 49 df.
```

Comparing two models uses the pairing automatically:

``` r

ev_paired(e, model_a = "new", model_b = "old")
#> Paired comparison: new vs old
#>
#>   new  0.6950
#>   old  0.6350
#>
#>   Difference   0.0600  [-0.0035, 0.1235] (p = 0.063)
#>   Std. error   0.0316  (cluster-robust, 50 clusters)
#>   t = 1.899 on 49 df
```

Run the same comparison without the cluster column and it reports
`0.0600 [0.0000, 0.1200], p = 0.050`. The naive analysis clears the bar
and the honest one does not. Note also that clustering inflates the
standard error on the *level* by 1.74 times but the *difference* by much
less, because pairing has already removed the passage difficulty both
models faced.

## Before you run an evaluation

``` r

ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7,
       icc = 0.25, cluster_size = 8)
#> Minimum detectable effect
#> 
#>   MDE            0.0742
#> 
#>   Questions      500 (effective 182)
#>   SD of diff     0.3515 (binary scores)
#>   Power          80%
#>   Alpha          0.05 two-sided
#>   Test           paired t on 62 df
#>   Design effect  2.75
#> 
#>   A true difference below 0.0742 will usually be missed.
```

Five hundred clustered questions cannot detect a two point gain.
Reporting a null result from that evaluation says nothing about the
models. Report the minimum detectable effect alongside it, or run
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
first and buy enough questions.

## Model judges

A judge that is biased stays biased however many items it grades.
Measure it, then correct it:

``` r

ev_judge_agreement(judge, human)     # accuracy, Cohen's kappa, McNemar bias test
ev_judge_debias(judge, gold)         # prediction-powered estimate
ev_judge_power(n_total = 20000, correlation = 0.8, target_se = 0.01)
```

[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
takes judge scores for every item and human labels for a random subset,
marked `NA` elsewhere. It returns an estimate of what a full human
evaluation would have found, with valid intervals, and reports how many
human labels the result is worth:

    #>   Your 250 human labels carry the precision of 400.

The estimator is tuned so that, in large samples, it is never less
precise than using the human labels alone. Including a useless judge
costs a little when labels are few: the variance is about 6 per cent
larger at 20 labels and 2 per cent at 50.

## Function reference

|  |  |
|----|----|
| [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md) | Build the evaluation object |
| [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md) | Mean score with a standard error and interval |
| [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md), [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md) | Cluster-robust inference, design effect, intra-cluster correlation |
| [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md) | Split between-item variance from response sampling noise |
| [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md) | Cluster bootstrap for statistics that are not means |
| [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md), [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md) | Compare two models |
| [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md) | Control variate from a reference model |
| [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md) | Multiplicity adjustment, pooling and heterogeneity across a suite |
| [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md), [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md) | Size an evaluation, or find what it can detect |
| [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md) | Judge against a human gold standard |
| [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md) | Prediction-powered inference for judge-scored evaluations |
| [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md) | Size the human labelling budget |
| [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md), [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md) | Leaderboards with rank intervals and Bradley-Terry ratings |
| [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md), [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md) | Collect and draw results |

## Validation

Every analytic result is checked against an independent implementation
or a simulation in the test suite:

- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  and
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  reproduce [`stats::t.test()`](https://rdrr.io/r/stats/t.test.html) to
  machine precision, including Welch degrees of freedom.
- [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md)
  reproduces `sandwich::vcovCL(type = "HC0", cadjust = TRUE)` exactly.
- Cohen’s kappa uses the Fleiss, Cohen and Everitt (1969) asymptotic
  variance, checked against a bootstrap.
- [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
  recovers a known between and within variance decomposition.
- [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  is checked over 300 replications for unbiasedness, standard error
  accuracy and interval coverage.
- [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  reproduce
  [`stats::power.t.test()`](https://rdrr.io/r/stats/power.t.test.html)
  exactly when there is no clustering.
- The Bradley-Terry gap standard error matches a direct refit with the
  other model as the reference level.

## Limitations

**The interval for a pass rate fails near 0 and 1.** Following Miller
(2024), standard errors and intervals use the central limit theorem on
the t distribution. That holds for mid-range scores but not near the
boundary, which is where frontier models now score. In simulation, a
nominal 95 per cent interval for a pass rate of 0.95 on 100 items
covered the truth 87.9 per cent of the time, and for 0.99 on 500 items
88.1 per cent. A Wilson interval covered 96.6 per cent in both cases.
For binary scores near the boundary, report a Wilson interval alongside,
for example `prop.test(sum(x), length(x), correct = FALSE)$conf.int`. A
slice where every item passes collapses the interval to a point, and
very few clusters can push it outside \[0, 1\]: both warn.

**Cluster-robust inference needs many clusters, and more when they are
uneven.** The asymptotics are in the number of clusters, not items. With
clusters of unequal size, the cluster-robust standard error on G - 1
degrees of freedom covered about 88 per cent with 5 to 12 clusters, 90
per cent with 20 and 93 per cent with 40, where a wild cluster bootstrap
held 95 per cent throughout. With fewer than about 40 clusters, or very
uneven ones, check the interval with a small-sample method such as CR2
from [clubSandwich](https://CRAN.R-project.org/package=clubSandwich) or
a wild cluster bootstrap.
[`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md),
[`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
and
[`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
do not use the cluster column and warn when one is present;
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
takes plain vectors and assumes independent items.

**Leaderboard ranks are descriptive near ties.** Bootstrap rank
intervals are not valid confidence sets when models are tied or nearly
so, and `p_best` flatters whichever model leads in the sample: with
three models tied for first it averages about 0.66 for the observed
leader, not one third. Test a specific claim with
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
and adjust for the number of pairs with
[`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md).

**Prediction-powered inference assumes the labelled subset is random.**
If the human-labelled items were chosen because they looked hard, or
interesting, or were the first 200 in the file,
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
will produce a confident answer to the wrong question. The guarantee
comes from the sampling design, which the package cannot check.

**Judge agreement is not judge accuracy.** High kappa between a model
judge and a human means they agree, including where they are both wrong
in the same direction. It is a necessary condition for trusting a judge,
not a sufficient one.

**The package does not run evaluations.** It takes scores that already
exist. Anything about prompting, sampling temperature, or harness
configuration is out of scope and upstream of everything here.

## Working with other tools

`evaluatellm` consumes scores, so it sits downstream of whatever
produced them. The [vitals](https://vitals.tidyverse.org/) package runs
evaluations in R. Its built-in scorers return an ordered factor (`I`,
`P`, `C` for incorrect, partial and correct), so convert it to a number
first:

``` r

s <- task$get_samples()
s$correct <- c(I = 0, P = 0.5, C = 1)[as.character(s$score)]
e <- as_eval(s, score = correct, item = id)   # add sample = epoch if epochs > 1
```

Scores exported from Inspect, lm-eval-harness or a bespoke pipeline work
the same way once they are numeric or logical.

## Related packages

| Package | Description |
|----|----|
| [`predictset`](https://github.com/charlescoverdale/predictset) | Conformal prediction intervals |
| [`aieconindex`](https://github.com/charlescoverdale/aieconindex) | Anthropic Economic Index data in R |
| [`ivcheck`](https://github.com/charlescoverdale/ivcheck) | IV diagnostics and LATE-assumption falsification |

## References

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations. <https://doi.org/10.48550/arXiv.2411.00640>

Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I., and Zrnic,
T. (2023). Prediction-powered inference. *Science*.
<https://doi.org/10.1126/science.adi6000>

Angelopoulos, A. N., Duchi, J. C., and Zrnic, T. (2026). PPI++:
Efficient Prediction-Powered Inference. *The Annals of Applied
Statistics*, 20(3), 2235-2252. <https://doi.org/10.1214/26-AOAS2215>

Bradley, R. A. and Terry, M. E. (1952). Rank Analysis of Incomplete
Block Designs: I. The Method of Paired Comparisons. *Biometrika*.
<https://doi.org/10.2307/2334029>

Fleiss, J. L., Cohen, J., and Everitt, B. S. (1969). Large sample
standard errors of kappa and weighted kappa. *Psychological Bulletin*.

## Licence

MIT
