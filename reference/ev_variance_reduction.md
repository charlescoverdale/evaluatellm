# A Sharper Score, with Help from a Model Whose Score Is Known

Suppose you can only afford to run a new model on some of the questions
in a large benchmark, but an older model has been run on all of them. If
the older model does better than usual on your questions, they are
probably easy ones, and the new model's score can be adjusted to match.

## Usage

``` r
ev_variance_reduction(
  data,
  model = NULL,
  reference = NULL,
  mu_reference = NULL,
  theta = NULL,
  level = 0.95,
  ...
)
```

## Arguments

- data:

  The result of
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  with both models in it.

- model:

  The model to score. Only questions that both models answered are used.
  The rest are left out with a warning.

- reference:

  The model whose score on the full benchmark is known.

- mu_reference:

  That score, on the same scale as the data: 0.63, not 63, for pass or
  fail scores.

- theta:

  A fixed value to use instead of the estimate. The estimate is unbiased
  for any fixed value.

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

An `evaluatellm_vr` object: a list with `estimate`, `se`, `conf_low`,
`conf_high`, `estimate_raw` and `se_raw` (without the adjustment),
`theta`, `theta_estimated`, `correlation`, `mu_reference`,
`mean_reference`, `variance_reduction` (the old variance over the new),
`effective_n` (how many questions would do as well without the
adjustment), `n_items`, `n_clusters`, `df`, `level`, `model` and
`reference`.

## Details

`estimate = mean(new) - theta * (mean(reference) - mu_reference)`

`theta` is estimated as `cov(new, reference) / var(reference)`. The
result is then the prediction of a regression of the new model's scores
on the reference model's, read off at `mu_reference`, as
`predict(lm(new ~ reference), interval = "confidence")` gives. The
variance falls by about the square of the correlation between the two
models' scores: 25% at a correlation of 0.5 and 64% at 0.8. With a
cluster column, the standard error allows for the clusters, as in
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md).

`mu_reference` has to come from outside your data, such as the reference
model's published score on the full benchmark. Its mean on your own
questions would adjust nothing. It must be the score on the same
questions your sample was drawn from: if it is wrong by some amount, the
estimate is wrong by `theta` times that.

## How far to trust the interval

For pass or fail scores the 95% interval held the truth 94 to 97% of the
time with 10 to 200 questions, and 93 to 98% with 5 to 40 clusters, even
or not.

## See also

Other scores:
[`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md),
[`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md),
[`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md)

## Examples

``` r
# Simulated: the reference model is known to score 0.63 on the full benchmark
set.seed(8)
hard <- rnorm(200)
d <- data.frame(
  q = rep(1:200, 2),
  m = rep(c("new", "ref"), each = 200),
  correct = rbinom(400, 1, plogis(rep(c(1.0, 0.6), each = 200) - rep(hard, 2)))
)
e <- as_eval(d, score = correct, item = q, model = m)
ev_variance_reduction(e, model = "new", reference = "ref", mu_reference = 0.63)
#> 
#> Adjusted score: new
#> 
#>   Adjusted     0.6996  95% CI [0.6382, 0.7609]
#>   Unadjusted   0.7050
#>   Std. error   0.0311  (unadjusted: 0.0323)
#> 
#>   ref scored 0.6500 on these 200 questions and 0.6300 on the full benchmark.
#>   Theta 0.27 (estimated), correlation 0.28
#>   This is as precise as 216 questions without the adjustment.
#> 
```
