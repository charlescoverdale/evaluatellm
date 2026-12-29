# Would Asking Each Question More Often Help?

Models do not always give the same answer twice. When you have several
responses to each question, this splits the spread of the scores in two:
real differences between questions, and luck in the responses. It then
shows what the standard error would be with more or fewer responses to
each question.

## Usage

``` r
ev_resample(
  data,
  model = NULL,
  level = 0.95,
  k_grid = c(1, 2, 4, 8, 16, Inf),
  ...
)
```

## Arguments

- data:

  The result of
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  with several responses to at least some questions, or a data frame
  with its columns named in `...`.

- model:

  Which model. Not needed when there is only one.

- level:

  Confidence level.

- k_grid:

  Numbers of responses to each question to work out the standard error
  for. `Inf` gives the floor.

- ...:

  Columns of a plain data frame, passed to
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  such as `score = correct, item = q`. An argument listed above keeps
  its own meaning, so to name a `model` or `cluster` column, call
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md)
  first.

## Value

An `evaluatellm_resample` object: a list with `estimate`, `se`,
`se_floor`, `conf_low`, `conf_high`, `var_between`, `var_between_raw`
(before a negative value is set to zero), `var_within`, `share_within`
(the share of the variance of the mean that is luck), `n_items`,
`n_responses`, `n_clusters`, `k_mean`, `projection` (a data frame with
`k`, `se` and `responses`), `df`, `level` and `model`.

## Details

More responses only reduce the luck. There is a floor that no number of
responses can beat, and going below it takes more questions (Miller
2024, section 3.1).

The variance of the mean over `n` questions with `k` responses each is
`(var_between + var_within / k) / n`. `var_within` is the average
variance of responses to one question. `var_between` is what is left of
the variance of the question means once `var_within / k` is taken out,
or zero if that is negative. A question with one response shows no
spread of its own, so it is given the average of the others. With a
cluster column, the standard errors allow for the clusters, as in
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md).

## References

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

## See also

Other planning:
[`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md),
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md)

## Examples

``` r
# Simulated: 150 questions, some harder than others, 8 responses to each
set.seed(4)
chance <- plogis(rnorm(150, 0.8, 1.1))
d <- data.frame(q = rep(1:150, each = 8),
                correct = rbinom(1200, 1, rep(chance, each = 8)))
ev_resample(as_eval(d, score = correct, item = q))
#> 
#> Repeated responses: model
#> 
#>   Estimate    0.6667  95% CI [0.6234, 0.7099]
#>   Std. error  0.0219
#>   Questions   150, with 8.0 responses each on average
#>   Luck in the responses is 30% of the variance of the score.
#> 
#>   Responses to each question    Std. error
#>                            1    0.0385
#>                            2    0.0302
#>                            4    0.0250
#>                            8    0.0219
#>                           16    0.0202
#>                   any number    0.0183
#> 
#>   Only more questions can take it below 0.0183.
#> 
```
