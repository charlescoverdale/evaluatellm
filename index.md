# evaluatellm

Standard errors, comparisons and sample sizes for language model
evaluations.

An evaluation is an experiment, and its score has a standard error. Few
benchmarks report one: in a review of 445, [Bean et al.
(2025)](https://doi.org/10.48550/arXiv.2511.04703) found that 16 per
cent used uncertainty estimates or statistical tests to compare results.
`evaluatellm` works them out. It runs no evaluations and calls no APIs.
You give it scores from any harness, and it gives you the statistics.

## Installation

``` r

install.packages("evaluatellm")

# Development version
# install.packages("pak")
pak::pak("charlescoverdale/evaluatellm")
```

This page describes the development version. The version on CRAN has
faults that
[NEWS](https://github.com/charlescoverdale/evaluatellm/blob/main/NEWS.md)
lists.

## Why it matters

Reading comprehension evaluations ask several questions about each
passage. Those questions are not independent draws, so the usual
standard error is too small.

We simulated 1,500 evaluations of 30 passages with 10 questions each,
where passages differ in difficulty, and counted how often a 95 per cent
interval held the true score:

| Method | Held the true score | Mean width |
|----|----|----|
| [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md) with a cluster column | **94.5%** | 0.196 |
| Ignoring the passages | **72.1%** | 0.107 |

## Use

Two models answer the same 400 questions, eight on each of 50 passages.

``` r

library(evaluatellm)

set.seed(3)
passage_difficulty <- rnorm(50, 0, 1.3)
results <- expand.grid(question = 1:400, model = c("new", "old"),
                       stringsAsFactors = FALSE)
results$passage <- (results$question - 1) %/% 8 + 1
skill <- c(new = 0.95, old = 0.72)[results$model]
results$correct <- rbinom(800, 1, plogis(skill - passage_difficulty[results$passage]))

e <- as_eval(results, score = correct, item = question, model = model,
             cluster = passage)
ev_score(e, "new")
#> 
#> Evaluation score: new
#> 
#>   Estimate   0.6925
#>   Std. error 0.0347
#>   95% CI     [0.6228, 0.7622]
#> 
#>   Items      400
#>   Clusters   50
#>   Design eff 2.25 (SE is 1.50x the independent estimate)
#>   Cluster-robust standard error, t on 49 df.
```

Comparing the two models uses the fact that they answered the same
questions:

``` r

gain <- ev_paired(e, model_a = "new", model_b = "old")
gain
#> 
#> Paired comparison: new vs old
#> 
#>   new  0.6925
#>   old  0.6225
#> 
#>   Difference   0.0700  [0.0162, 0.1238] (p = 0.012)
#>   Std. error   0.0268  (cluster-robust, 50 clusters)
#>   t = 2.615 on 49 df
#> 
#>   Items        400
#>   Correlation  0.286
#>   Pairing cut the variance by 3.9x versus an unpaired comparison
#>   (unpaired SE would be 0.0531).
```

Because questions share passages, the standard error of the score is
1.50 times what it would otherwise be. The interval for the difference
is above zero, so on questions like these the new model does better. How
much better is much less clear.

## Before you run an evaluation

``` r

mde <- ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.5,
              icc = 0.05, cluster_size = 8)
mde
#> 
#> Minimum detectable effect
#> 
#>   MDE            0.0671
#> 
#>   Questions      500 (effective 370)
#>   SD of diff     0.4537 (binary scores)
#>   Power          80%
#>   Alpha          0.05 two-sided
#>   Test           paired t on 62 df
#>   Design effect  1.35
#> 
#>   A true difference below 0.0671 will usually be missed.
```

Five hundred questions like these cannot detect a gain of two points. If
the two models come out level, that says little about them.
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
gives the number of questions that would be enough. The correlation and
`icc` here are guesses: take both from a pilot with
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
and
[`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md).

## Model judges

A judge with a bias keeps it however many items it grades. Measure the
bias, then correct it with a random sample of human labels:

``` r

set.seed(11)
truth <- rbinom(5000, 1, 0.62)
# A generous judge: it passes 30% of wrong answers and fails 5% of right ones
judge <- rbinom(5000, 1, ifelse(truth == 1, 0.95, 0.30))

human <- rep(NA, 5000)                           # people label 250 at random
labelled <- sample(5000, 250)
human[labelled] <- truth[labelled]

fixed <- ev_judge_debias(judge, human)
fixed
#> 
#> Prediction-powered evaluation score
#> 
#>   Estimate     0.6288  [0.5844, 0.6731]
#>   Std. error   0.0225  (t on 248 df)
#> 
#>   For comparison:
#>     humans only    0.6360  (SE 0.0305)
#>     judge only     0.7022  (biased by 0.0760)
#> 
#>   Items        5000 judged, 250 human-labelled
#>   Lambda       0.700 (tuned)
#>   Correlation  0.694
#> 
#>   Your 250 human labels carry the precision of 459.
```

People would have given these 5,000 answers a pass rate of 0.617.

[`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md)
compares judge and human labels directly, and
[`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
says how many human labels to buy.

## Functions

|  |  |
|----|----|
| [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md) | Name the columns that hold scores, questions, models and clusters |
| [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md) | Mean score with a standard error and interval |
| [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md), [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md) | Effect of clustering, and the correlation within clusters |
| [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md) | Split differences between questions from noise between responses |
| [`ev_bootstrap()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_bootstrap.md) | Intervals for statistics that are not means |
| [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md), [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md) | Compare two models |
| [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md) | Use a reference model whose true score is known |
| [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md) | Adjust for testing many tasks, and pool them |
| [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md), [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md) | Size an evaluation, or find what it can detect |
| [`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md), [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md), [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md) | Check and correct a model judge |
| [`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md), [`ev_elo()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_elo.md) | Leaderboards with intervals, and Bradley-Terry ratings |
| [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md), [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md) | Collect and draw results |

## How it is tested

- [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  and
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
  give the same answers as
  [`t.test()`](https://rdrr.io/r/stats/t.test.html), and
  [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
  and
  [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)
  the same as
  [`power.t.test()`](https://rdrr.io/r/stats/power.t.test.html), when
  nothing is clustered.
- [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md)
  gives the same answer as
  `sandwich::vcovCL(type = "HC0", cadjust = TRUE)`.
- [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
  gives the interval of a regression prediction from
  [`lm()`](https://rdrr.io/r/stats/lm.html).
- The standard error of kappa (Fleiss, Cohen and Everitt 1969) is
  checked against a bootstrap, and
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  by simulation.

## Limits

**Pass rates near 0 and 1.** Standard errors and intervals follow Miller
(2024) in using the central limit theorem, which fails near the ends of
the scale. A 95 per cent interval for a pass rate of 0.95 on 100
questions holds the truth 87.7 per cent of the time, and for 0.99 on 500
questions 87.1 per cent. A Wilson interval holds it 96.6 and 96.2 per
cent. Near the ends, use
`prop.test(sum(x), length(x), correct = FALSE)$conf.int`.

**Few or uneven clusters.** Precision depends on the number of clusters,
not of questions. In simulations with clusters of very different sizes,
95 per cent intervals covered about 88 per cent with 5 to 12 clusters,
90 with 20 and 93 with 40. Below about 40 clusters, check against
[clubSandwich](https://CRAN.R-project.org/package=clubSandwich).
[`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md),
[`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)
and
[`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)
ignore the cluster column and warn when there is one.
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
assumes independent items.

**Close rankings.** Rank intervals from
[`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)
are not valid confidence sets when models are nearly tied, and `p_best`
favours whichever model leads in the sample. Test the pair with
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
before saying that one beats another.

**Human labels must be random.** If people labelled the cases that
looked hard,
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
gives a confident wrong answer, and it cannot tell.

## Scores from other tools

[vitals](https://vitals.tidyverse.org/) runs evaluations in R. Its
scorers return an ordered factor (`I`, `P` and `C` for incorrect,
partial and correct), so turn it into numbers first:

``` r

s <- task$get_samples()
s$correct <- c(I = 0, P = 0.5, C = 1)[as.character(s$score)]
e <- as_eval(s, score = correct, item = id)   # add sample = epoch if epochs > 1
```

Scores from Inspect, lm-evaluation-harness or your own pipeline work in
the same way once they are numeric or logical.

## References

Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I. and Zrnic,
T. (2023). Prediction-powered inference. *Science*, 382(6671).
<https://doi.org/10.1126/science.adi6000>

Angelopoulos, A. N., Duchi, J. C. and Zrnic, T. (2026). PPI++: Efficient
prediction-powered inference. *The Annals of Applied Statistics*, 20(3),
2235-2252. <https://doi.org/10.1214/26-AOAS2215>

Bean, A. M. et al. (2025). Measuring what Matters: Construct Validity in
Large Language Model Benchmarks.
<https://doi.org/10.48550/arXiv.2511.04703>

Bradley, R. A. and Terry, M. E. (1952). Rank analysis of incomplete
block designs: I. The method of paired comparisons. *Biometrika*,
39(3/4), 324. <https://doi.org/10.2307/2334029>

Fleiss, J. L., Cohen, J. and Everitt, B. S. (1969). Large sample
standard errors of kappa and weighted kappa. *Psychological Bulletin*,
72(5), 323-327. <https://doi.org/10.1037/h0028106>

Miller, E. (2024). Adding error bars to evals: a statistical approach to
language model evaluations. <https://doi.org/10.48550/arXiv.2411.00640>
