# Name the Columns of an Evaluation

Says which columns of your results hold the scores, the questions, the
models and the groups. Every other function starts from the object this
returns.

## Usage

``` r
as_eval(
  data,
  score = NULL,
  item = NULL,
  model = NULL,
  cluster = NULL,
  sample = NULL
)
```

## Arguments

- data:

  A data frame with one row for each scored response. Or a plain vector
  of scores from one model, one for each question.

- score:

  Column with the score: a number, or `TRUE` and `FALSE`. Give the
  column's name, with or without quotes.

- item:

  Column that identifies the question. Left out, each row counts as a
  question of its own. An id stands for one question everywhere. If
  questions are numbered afresh in each cluster, paste the cluster and
  the number together first.

- model:

  Column that identifies the model. Leave it out for a single model.

- cluster:

  Column that identifies groups of related questions, such as those
  about one passage or versions of one prompt. Give it whenever there is
  one: without it, standard errors are too small, often by a lot. Every
  row needs a value. Give a question that stands alone a cluster of its
  own.

- sample:

  Column that numbers repeated responses to the same question. It is
  only used to check that no response appears twice.

## Value

An `evaluatellm_eval` object: a data frame with columns `item`, `model`
and `score`, and `cluster` and `sample` if you named them.

## Details

The *question* is the unit that counts. An evaluation is treated as a
sample from all the questions someone could have written (Miller 2024).
Several responses to one question are averaged first, so asking a model
the same thing ten times does not make the evaluation look ten times as
big.

## References

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

## See also

Other scores:
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md),
[`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md),
[`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
[`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md)

## Examples

``` r
# Simulated: 100 questions about 20 passages, answered by two models
set.seed(1)
d <- data.frame(
  q       = rep(1:100, times = 2),
  passage = rep(rep(1:20, each = 5), times = 2),
  m       = rep(c("a", "b"), each = 100),
  correct = rbinom(200, 1, 0.6)
)
as_eval(d, score = correct, item = q, model = m, cluster = passage)
#> <evaluatellm_eval>
#>   rows      200
#>   questions 100
#>   models    2 (a, b)
#>   clusters  20
```
