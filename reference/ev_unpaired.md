# Is One Model Better, on Different Questions?

Compares two models that answered different questions. If they answered
the same ones, use
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md):
it is more precise.

## Usage

``` r
ev_unpaired(
  data,
  model_a = NULL,
  model_b = NULL,
  level = 0.95,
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

An `evaluatellm_unpaired` object: a list with `estimate`, `se`,
`conf_low`, `conf_high`, `statistic`, `p_value`, `mean_a`, `mean_b`,
`model_a`, `model_b`, `n_a`, `n_b`, `clustered`, `df` and `level`.

## Details

Without clusters the result is that of Welch's t test, as in
`t.test(a, b)`, which does not assume that the two sets of scores are
equally spread. With a cluster column, each model's variance allows for
its clusters, as in
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md).
The clusters of the two models are taken as separate. If both sets of
questions share passages, the interval is wider than it needs to be.

## How far to trust it

With as many questions for each model, and at least 35, a test at the 5%
level finds a difference in pass rates that is not there at most 6% of
the time. With 25 each it can be 6.5%, and with 8 each 7.7%. Take care
when one model has far fewer questions and pass rates are high. With 500
and 50 questions it is 8% at a pass rate of 0.90 and 9% at 0.95. With
200 and 20 it is 13% and 36%. With 6 or 20 clusters for each model it
was 4 to 7%, the highest when one cluster held half of each model's
questions.

## References

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

## See also

Other comparisons:
[`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md),
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)

## Examples

``` r
# Simulated: 300 questions for each model
set.seed(7)
d <- data.frame(
  q = 1:600,
  m = rep(c("a", "b"), each = 300),
  correct = rbinom(600, 1, rep(c(0.72, 0.65), each = 300))
)
ev_unpaired(as_eval(d, score = correct, item = q, model = m), "a", "b")
#> 
#> Different questions: a against b
#> 
#>   a            0.6833
#>   b            0.6633
#>   Difference   0.0200  95% CI [-0.0553, 0.0953] (p = 0.602)
#> 
#>   Std. error   0.0383
#>   t = 0.52 on 597.9 degrees of freedom
#>   Questions    300 and 300
#> 
#>   If both models saw the same questions, use ev_paired().
#> 
```
