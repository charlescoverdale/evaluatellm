# What Is the Smallest Difference an Evaluation Can Find?

The reverse of
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md):
given the number of questions you have, the smallest true difference you
have a good chance of finding.

## Usage

``` r
ev_mde(
  n_items,
  sd_diff = NULL,
  pilot = NULL,
  p_a = NULL,
  p_b = NULL,
  correlation = NULL,
  power = 0.8,
  alpha = 0.05,
  icc = NULL,
  cluster_size = NULL
)
```

## Arguments

- n_items:

  Number of questions.

- sd_diff:

  Standard deviation of the difference on one question. Give this, or
  `pilot`, or `p_a` and `p_b`.

- pilot:

  A result from
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md).

- p_a, p_b:

  Pass rates you expect. They are only used to work out how much the
  difference varies.

- correlation:

  Correlation between the two models' scores, used with `p_a` and `p_b`.
  The default, 0, is the cautious choice. At 0.7 you need less than half
  the questions you need at 0.3, so take it from a pilot if you can.

- power:

  Chance of finding the difference if it is real.

- alpha:

  Chance of finding one that is not there (two-sided).

- icc:

  How alike the *differences* are within a cluster. It can be much lower
  than for the scores themselves. Leave it out when `pilot` has
  clusters. To work it out yourself, use
  [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md)
  as in the examples.

- cluster_size:

  Questions in each cluster of the evaluation you plan. Left out, it is
  the average in `pilot` if that has clusters, and otherwise 1.

## Value

An `evaluatellm_mde` object: a list with `mde`, `n_items`, `df`,
`n_effective` (the number of independent questions that would say as
much), `sd_diff`, `sd_source`, `power`, `alpha`, `design_effect`, `icc`
and `cluster_size`.

## Details

Look at this before you run an evaluation. If the answer is larger than
the gain you expect, finding nothing will say little about the models.
Report it beside any result that finds no difference. Miller (2024,
equation 10) gives the same calculation with the normal distribution.

## References

Kish, L. (1965). *Survey Sampling*. Wiley. For the design effect of
clusters, `1 + (cluster_size - 1) * icc`.

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

## See also

Other planning:
[`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md),
[`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)

## Examples

``` r
ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#> 
#> Smallest difference you can expect to find: 0.0441
#> 
#>   Questions                500
#>   Spread of the difference 0.3515 (binary scores)
#>   Power                    80%, at the 5% level
#> 

# The same number of questions, 8 on each passage
ev_mde(n_items = 500, p_a = 0.72, p_b = 0.70, correlation = 0.7,
       icc = 0.05, cluster_size = 8)
#> 
#> Smallest difference you can expect to find: 0.0520
#> 
#>   Questions                500
#>   Clusters                 63 of 8, which takes 1.35 times as many questions
#>   Spread of the difference 0.3515 (binary scores)
#>   Power                    80%, at the 5% level
#> 
```
