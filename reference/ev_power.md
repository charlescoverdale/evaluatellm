# How Many Questions Are Needed?

Works out how many questions two models must both answer for a real
difference of a given size to be found. Do this before you run the
evaluation.

## Usage

``` r
ev_power(
  delta,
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

- delta:

  The difference you want to find, on the scale of the scores: 0.02 for
  two percentage points of pass or fail scores.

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

An `evaluatellm_power` object: a list with `n_items`, `n_clusters` (`NA`
without clusters), `df`, `delta`, `sd_diff`, `sd_source`, `power`,
`alpha`, `design_effect` (how many times as many questions the clusters
take), `icc` and `cluster_size`.

## Details

It finds the smallest number at which the test in
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
has the power you ask for, as
[`stats::power.t.test()`](https://rdrr.io/r/stats/power.t.test.html)
does. Miller (2024, equation 9) uses the normal distribution, which asks
for about two questions fewer at the 5% level. If questions come in
clusters, the number is multiplied by `1 + (cluster_size - 1) * icc` and
rounded up to whole clusters, and the degrees of freedom are the number
of clusters less one.

The answer depends most on how much the *difference* between the models
varies from question to question. The best source is a small pilot,
given in `pilot`. For pass or fail scores you can give the two pass
rates and their correlation instead.

## Planning from a pilot

If the pilot has clusters, `icc` is worked out from it. Its clusters
need not be the size you plan: give that in `cluster_size`. Uneven
clusters are taken to be as uneven in the real evaluation. Ask each
question as many times in the pilot as you will later, because the
average of several answers varies less than one answer.

A small pilot gives a rough number. In simulations asking for 80%, plans
from pilots of 40 clusters of 8 had a power of 78 to 79% on average, but
one in ten had less than 62 to 68%. The further the planned size is from
the pilot's, the rougher it gets. From pilots of 100 clusters of 2,
plans for clusters of 16 had 75 to 78% on average, and one in ten had
less than 45 to 61%.

## How far to trust the number

In simulations asking for 80%, the power came out at 80 to 83%, with and
without clusters of equal size. With `icc` given by hand and the same
number of questions in clusters of very uneven size it was 69 to 73%,
and from a `pilot` in which a few clusters held most of the questions 72
to 77%. Ask for more if yours are uneven.

## References

Kish, L. (1965). *Survey Sampling*. Wiley. For the design effect of
clusters, `1 + (cluster_size - 1) * icc`.

Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
Language Model Evaluations.
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)

## See also

Other planning:
[`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md),
[`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md)

## Examples

``` r
# To find a gain of two points between models that pass about 70% of questions
ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#> 
#> Questions needed: 2,427
#> 
#>   Spread of the difference 0.3515 (binary scores)
#>   Power                    80%, at the 5% level
#>   To find a difference of  0.0200
#> 

# The same, with 8 questions on each passage
ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7,
         icc = 0.05, cluster_size = 8)
#> 
#> Questions needed: 3,288
#> 
#>   Clusters                 411 of 8, which takes 1.35 times as many questions
#>   Spread of the difference 0.3515 (binary scores)
#>   Power                    80%, at the 5% level
#>   To find a difference of  0.0200
#> 

# The icc to use is that of the differences in a pilot (simulated here)
set.seed(1)
passage <- rep(1:40, each = 8)
skill <- rnorm(40)[passage]
a <- rbinom(320, 1, plogis(1.0 + skill))
b <- rbinom(320, 1, plogis(0.9 + skill))
diffs <- data.frame(q = 1:320, passage = passage, d = a - b)
ev_icc(as_eval(diffs, score = d, item = q, cluster = passage))
#> [1] 0
#> attr(,"raw")
#> [1] -0.01325448
```
