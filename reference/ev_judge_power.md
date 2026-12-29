# How Many Human Labels Are Needed?

Human labels cost time and money. This says how many
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
needs for the precision you want, given how closely the judge follows
people.

## Usage

``` r
ev_judge_power(
  n_total,
  correlation = NULL,
  target_se = NULL,
  target_mde = NULL,
  sd_gold = 0.5,
  sd_judge = NULL,
  pilot = NULL,
  power = 0.8,
  alpha = 0.05
)
```

## Arguments

- n_total:

  Number of answers the judge will score.

- correlation:

  Correlation between judge and human scores, from a pilot.

- target_se:

  The standard error you want.

- target_mde:

  Instead of `target_se`: the smallest difference from a fixed value
  that you want to be able to detect, given `power` and `alpha`.

- sd_gold:

  Standard deviation of the human scores. The default, 0.5, is the
  largest it can be for pass or fail scores.

- sd_judge:

  Standard deviation of the judge's scores, if it differs. It changes
  `lambda` but not the number of labels.

- pilot:

  A result from
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  to take the correlation and the standard deviations from. Values you
  give yourself come first.

- power, alpha:

  Used only with `target_mde`.

## Value

An `evaluatellm_judge_power` object: a list with `n_labels`,
`n_labels_without_judge`, `saving`, `achieved_se`, `best_possible_se`
(with a human label on every answer), `target_se`, `correlation`,
`lambda`, `sd_gold`, `sd_judge` and `n_total`. If no number of labels
reaches the target, `n_labels` is `NA` and a warning says so.

## Details

With `n` labels among `N` answers and a correlation of `r` between judge
and human scores, the variance of the estimate is about
`sd_gold^2 / n * (1 - r^2 * (N - n) / N)`. This follows from the best
`lambda` in PPI++ (Angelopoulos, Duchi and Zrnic 2026: example 6.1 in
the version on arXiv, 2311.01453). The function returns the smallest `n`
that reaches the target. When `N` is large, a judge with a correlation
of 0.8 saves up to 64% of the labels, and one with 0.4 up to 16%.

The formula leaves out the small cost of estimating `lambda`: about 1.5%
of the standard error with 37 labels, and less with more. The advice in
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
matters more: have enough labels to see the judge make several mistakes,
whatever this says.

## References

Angelopoulos, A. N., Duchi, J. C. and Zrnic, T. (2026). PPI++: Efficient
prediction-powered inference. *The Annals of Applied Statistics*, 20(3),
2235-2252.
[doi:10.1214/26-AOAS2215](https://doi.org/10.1214/26-AOAS2215)

## See also

Other judge functions:
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)

## Examples

``` r
# 20,000 answers, a judge with a correlation of 0.8, a standard error of 0.01
ev_judge_power(n_total = 20000, correlation = 0.8, target_se = 0.01)
#> 
#> Human labels needed
#> 
#>   With the judge     979
#>   Without it         2500
#> 
#>   For a standard error of 0.0100, with 20,000 answers and a correlation of 0.80
#> 
```
