# Put Results in a Table

Turns one or more results into a plain data frame, one row each.

## Usage

``` r
ev_table(...)
```

## Arguments

- ...:

  Results, or one list of them. Names become the `label` column.

## Value

A data frame with columns `label`, `term` (what kind of estimate it is),
`estimate`, `se`, `conf_low`, `conf_high`, `p_value` (`NA` for a score)
and `n`: the number of questions, or for
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
of human labels.

## Details

It takes any result that is one estimate with a standard error: from
[`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md),
[`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md),
[`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md),
[`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md),
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md),
[`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)
and
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md).
The result of
[`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md)
has a table of its own, in `$tasks`.

## See also

Other results:
[`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md)

## Examples

``` r
# Simulated: two models, 300 questions
set.seed(14)
d <- data.frame(
  q = rep(1:300, 2),
  m = rep(c("new", "old"), each = 300),
  correct = rbinom(600, 1, rep(c(0.74, 0.68), each = 300))
)
e <- as_eval(d, score = correct, item = q, model = m)
ev_table(new = ev_score(e, "new"), old = ev_score(e, "old"),
         gain = ev_paired(e, "new", "old"))
#>   label                term   estimate         se     conf_low conf_high
#> 1   new               score 0.75333333 0.02492948  0.704273869 0.8023928
#> 2   old               score 0.69000000 0.02674667  0.637364425 0.7426356
#> 3  gain difference (paired) 0.06333333 0.03530354 -0.006141542 0.1328082
#>      p_value   n
#> 1         NA 300
#> 2         NA 300
#> 3 0.07382889 300
```
