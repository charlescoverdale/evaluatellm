# How Alike Questions in One Cluster Are

The correlation between scores on two questions from the same cluster: 0
if clusters make no difference, 1 if every question in a cluster gets
the same score.
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)
needs it to plan an evaluation whose questions come in groups.

## Usage

``` r
ev_icc(data, model = NULL, ...)
```

## Arguments

- data:

  The result of
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  with a cluster column.

- model:

  Which model. Not needed when there is only one.

- ...:

  Columns of a plain data frame, passed to
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  such as `score = correct, item = q`. An argument listed above keeps
  its own meaning, so to name a `model` or `cluster` column, call
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  first.

## Value

A number between 0 and 1. Its attribute `raw` holds the figure before
values below zero were set to zero.

## Details

It compares the spread between clusters (`MSB`) with the spread within
them (`MSW`): `(MSB - MSW) / (MSB + (m - 1) * MSW)`, where `m` is the
average cluster size, corrected for clusters of different sizes. A value
below zero is reported as zero.

It is a rough figure when there are few clusters. With 8 questions in
each and a true value of 0.2, half of the estimates fell between 0.11
and 0.27 with 10 clusters, and between 0.16 and 0.23 with 50.

## See also

Other scores:
[`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md),
[`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
[`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)

## Examples

``` r
# Simulated: 30 passages that differ in difficulty, 10 questions on each
set.seed(3)
passage <- rep(1:30, each = 10)
d <- data.frame(q = 1:300, passage = passage,
                correct = rbinom(300, 1, plogis(0.5 + rnorm(30)[passage])))
ev_icc(as_eval(d, score = correct, item = q, cluster = passage))
#> [1] 0.127525
#> attr(,"raw")
#> [1] 0.127525
```
