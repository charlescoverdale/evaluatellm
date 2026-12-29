# How Much Clusters Widen the Margin of Error

Questions often come in groups: several about one passage, or many
versions of one prompt. If a passage is hard, all its questions are, so
ten questions on one passage say less than ten questions on ten
passages. This gives a model's score with a standard error that allows
for that, beside the one that ignores it.

## Usage

``` r
ev_cluster(data, model = NULL, level = 0.95, ...)
```

## Arguments

- data:

  The result of
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  with a cluster column.

- model:

  Which model. Not needed when there is only one.

- level:

  Confidence level.

- ...:

  Columns of a plain data frame, passed to
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  such as `score = correct, item = q`. An argument listed above keeps
  its own meaning, so to name a `model` or `cluster` column, call
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  first.

## Value

An `evaluatellm_cluster` object: a list with `estimate`, `se`,
`se_naive` (without clusters), `conf_low`, `conf_high`, `design_effect`,
`icc` (see
[`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md)),
`n_items`, `n_clusters`, `mean_cluster_size`, `df`, `level` and `model`.

## Details

`design_effect` is the ratio of the two variances. With 8 questions to a
passage and a correlation of 0.3 between questions on the same passage,
it is about `1 + 7 * 0.3 = 3.1`, so the interval should be 1.8 times as
wide.

The standard error adds up the deviations from the mean within each
cluster, as in Miller (2024, equation 4). That formula suits many
clusters of similar size. This one also corrects for few clusters and
for uneven ones, with the "CR2" variance and the Satterthwaite degrees
of freedom described by Pustejovsky and Tipton (2018). It gives the same
answer as the clubSandwich package, which goes with that paper. When
clusters are the same size, the degrees of freedom are the number of
clusters less one.

## How far to trust the interval

In simulations of pass or fail scores with 5, 10, 20 and 40 clusters and
a pass rate of about 0.6, the 95% interval held the truth 93 to 96% of
the time. That is with 8 questions in each cluster, with very uneven
clusters, and with half of the questions in one cluster. Without the
correction for uneven clusters, the last figure fell to about 90% with 5
clusters and 70% with 40.

Pass rates near 0 or 1 need more clusters. At a rate of 0.9, with 8
questions in each cluster and a correlation of 0.3, the interval held
the truth about 90% of the time with 20 clusters, 92% with 40 and 94%
with 100.

## References

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

Pustejovsky, J. E. and Tipton, E. (2018). Small-Sample Methods for
Cluster-Robust Variance Estimation and Hypothesis Testing in Fixed
Effects Models. *Journal of Business & Economic Statistics*, 36(4),
672-683.
[doi:10.1080/07350015.2016.1247004](https://doi.org/10.1080/07350015.2016.1247004)

## See also

Other scores:
[`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
[`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md),
[`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
[`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)

## Examples

``` r
# Simulated: 40 passages that differ in difficulty, 10 questions on each
set.seed(2)
passage <- rep(1:40, each = 10)
d <- data.frame(q = 1:400, passage = passage,
                correct = rbinom(400, 1, plogis(0.9 + rnorm(40)[passage])))
ev_cluster(as_eval(d, score = correct, item = q, cluster = passage))
#> 
#> Score allowing for clusters: model
#> 
#>   Estimate       0.7050
#>   Std. error     0.0372  (ignoring clusters: 0.0228)
#>   95% CI         [0.6298, 0.7802]
#> 
#>   Questions      400
#>   Clusters       40 (10.0 questions each on average)
#>   Design effect  2.66  (the interval is 1.63 times as wide)
#>   Correlation within clusters  0.18
#>   t distribution on 39 degrees of freedom
#> 
```
