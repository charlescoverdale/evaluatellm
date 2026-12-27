# Number of Questions Needed to Detect a Difference

Plans a paired model comparison: given the size of the gain worth
detecting and the variability of the per-item difference, returns how
many questions the evaluation needs.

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
  icc = 0,
  cluster_size = 1
)
```

## Arguments

- delta:

  The difference worth detecting, on the score scale: 0.02 for two
  percentage points of pass or fail scores.

- sd_diff:

  Standard deviation of the per-item difference.

- pilot:

  A result from
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  to take `sd_diff` from. A cluster-robust pilot already includes the
  design effect, so it cannot be combined with a positive `icc`.

- p_a, p_b:

  Expected scores of the two models, for binary grading.

- correlation:

  Expected correlation between the two models' item scores. Used with
  `p_a` and `p_b`. Default `0`, which is conservative when the true
  correlation is positive. A value that two pass or fail scores with
  those averages cannot reach is an error.

- power:

  Target power. Default `0.8`.

- alpha:

  Two-sided significance level. Default `0.05`.

- icc:

  Intra-cluster correlation of the per-item *differences* between the
  two models. Default `0`. This is usually much smaller than the ICC of
  either model's scores, because pairing removes the difficulty both
  models share. Estimate it by passing the differences from a pilot
  through
  [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md),
  as in the examples; using the score ICC overstates the cost of
  clustering.

- cluster_size:

  Questions per cluster. Default `1`, meaning no clustering, in which
  case `icc` has no effect and a positive value gives a warning.

## Value

An `evaluatellm_power` object with elements `n_items`, `n_clusters`,
`df`, `delta`, `sd_diff`, `power`, `alpha`, `design_effect`, and `icc`.

## Details

The calculation finds the smallest number of questions at which a
two-sided paired t test reaches the target power, using the non-central
t distribution exactly as
[`stats::power.t.test()`](https://rdrr.io/r/stats/power.t.test.html)
does, applied to the effective sample size `n / design_effect` with
design effect `1 + (cluster_size - 1) * icc`. The degrees of freedom are
`n - 1`, or the number of clusters minus one when questions come in
clusters, matching
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md).
With few clusters this asks for noticeably more questions than the
normal approximation
`(z_alpha/2 + z_beta)^2 * sd_diff^2 / delta^2 * design_effect`, which
versions before 0.1.1 used.

Getting `sd_diff` right is the whole exercise. It is the standard
deviation of the per-question difference, not of the scores, and it is
much smaller than people expect because the two models face the same
questions. The reliable way to get it is a pilot run passed through
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
and handed back here as `pilot`. Failing that, supply `p_a`, `p_b` and a
correlation for binary scoring. The correlation matters: at 0.7 an
evaluation needs less than half the questions it needs at 0.3. Take it
from a pilot if you can.

## See also

Other planning:
[`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md)

## Examples

``` r
# Detect a 2 point gain, binary scoring, models correlated at 0.7
ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7)
#> 
#> Evaluation size required
#> 
#>   Questions      2427
#> 
#>   To detect      0.0200
#>   SD of diff     0.3515 (binary scores)
#>   Power          80%
#>   Alpha          0.05 two-sided
#>   Test           paired t on 2426 df
#> 

# The same target, but questions come 8 to a passage
ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.7,
         icc = 0.25, cluster_size = 8)
#> 
#> Evaluation size required
#> 
#>   Questions      6682
#>   Clusters       836 of 8
#> 
#>   To detect      0.0200
#>   SD of diff     0.3515 (binary scores)
#>   Power          80%
#>   Alpha          0.05 two-sided
#>   Test           paired t on 834 df
#>   Design effect  2.75 (ICC 0.25, 8 per cluster)
#> 
#>   Clustering costs 4253 extra questions.
#> 

# The ICC to plan with is that of the per-item differences in a pilot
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
