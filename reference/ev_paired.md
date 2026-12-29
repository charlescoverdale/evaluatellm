# Is One Model Better, on the Same Questions?

Compares two models that answered the same questions. This is the
comparison to use whenever you can.

## Usage

``` r
ev_paired(
  data,
  model_a = NULL,
  model_b = NULL,
  level = 0.95,
  cluster = TRUE,
  model = NULL,
  ...
)
```

## Arguments

- data:

  The result of
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  with both models in it, or a data frame with its columns named here
  and in `...`.

- model_a, model_b:

  The two models. The difference is `model_a` less `model_b`. When the
  data hold only two, you can leave out one or both.

- level:

  Confidence level.

- cluster:

  `TRUE` or `FALSE`: allow for clusters when the data have them? `FALSE`
  is only useful to see what difference they make.

- model:

  Column that identifies the model, when `data` is a plain data frame.
  Leave it out after
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md).

- ...:

  Columns of a plain data frame, passed to
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  such as `score = correct, item = q`. An argument listed above keeps
  its own meaning, so to name a `model` or `cluster` column, call
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  first.

## Value

An `evaluatellm_paired` object: a list with `estimate`, `se`,
`se_unpaired`, `conf_low`, `conf_high`, `statistic`, `p_value`,
`correlation`, `variance_reduction`, `mean_a`, `mean_b`, `model_a`,
`model_b`, `n_items`, `n_clusters`, `clustered`, `df` and `level`. Three
more are for planning with
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md):
`sd_diff`, the standard deviation of the difference on one question, and
with clusters `icc`, how alike the differences are within one, and
`cluster_sizes`, the number of questions in each.

## Details

It works with the difference between the two scores on each question.
That takes out how hard the question is, which both models face, so the
margin of error is usually smaller than for two separate sets of
questions (Miller 2024, equations 7 and 8). `variance_reduction` says by
how much: the variance of an unpaired comparison over the variance of
this one.

Without clusters the result is that of a paired t test, as in
`t.test(a, b, paired = TRUE)`. With a cluster column, the standard error
and the degrees of freedom allow for the clusters, as in
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md).

## How far to trust it

For pass or fail scores with no true difference, the test finds one at
most 5.4% of the time at the 5% level. That is for 20 to 200 questions,
and models that disagree on up to half of them. With clusters, see
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md).

## References

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

## See also

Other comparisons:
[`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md),
[`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)

## Examples

``` r
# Simulated: two models face the same 500 questions, some harder than others
set.seed(6)
hard <- rnorm(500)
d <- data.frame(
  q = rep(1:500, 2),
  m = rep(c("new", "old"), each = 500),
  correct = rbinom(1000, 1, plogis(rep(c(0.9, 0.7), each = 500) - rep(hard, 2)))
)
ev_paired(as_eval(d, score = correct, item = q, model = m), "new", "old")
#> 
#> Same questions: new against old
#> 
#>   new          0.6900
#>   old          0.6200
#>   Difference   0.0700  95% CI [0.0174, 0.1226] (p = 0.009)
#> 
#>   Std. error   0.0268
#>   t = 2.62 on 499 degrees of freedom
#>   Questions    500
#>   Correlation  0.21
#>   On different questions the standard error would be 0.0300
#> 
```
