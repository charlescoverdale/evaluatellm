# Debias a Model Judge with a Small Human Sample

Combines a large set of judge-scored items with a small set of
human-labelled items to estimate the score a full human evaluation would
have produced. This is prediction-powered inference.

## Usage

``` r
ev_judge_debias(judge, gold, lambda = NULL, level = 0.95)
```

## Arguments

- judge:

  Numeric or logical vector of judge scores for every item.

- gold:

  Numeric or logical vector of human scores, the same length as `judge`,
  with `NA` where no human label exists.

- lambda:

  Optional fixed tuning coefficient. Default `NULL`, meaning the
  variance-minimising value is estimated. `lambda = 1` gives the
  original prediction-powered estimator, `lambda = 0` the human-only
  mean. Any real value gives an unbiased estimator. The tuned value is
  not restricted to `[0, 1]`: a judge that reports probabilities or
  works on a compressed scale needs `lambda` above 1 to use its
  information fully, and a judge that runs against the human labels
  needs it below 0.

- level:

  Confidence level. Default `0.95`.

## Value

An `evaluatellm_debias` object with elements `estimate`, `se`,
`conf_low`, `conf_high`, `lambda`, `estimate_classical`, `se_classical`,
`estimate_judge`, `judge_bias`, `effective_n`, `precision_gain`,
`n_labelled`, `n_unlabelled`, `correlation`, `sd_gold`, `sd_judge`,
`df`, and `level`.

## Details

Grading with a model judge is cheap but biased, and the bias does not
shrink as more items are judged. Grading by hand is unbiased but small.
The prediction-powered estimator takes the judge's mean over everything
and subtracts the judge's measured error on the human-labelled subset:

`estimate = lambda * mean(judge, unlabelled) + mean(gold - lambda * judge, labelled)`

This is unbiased for any fixed `lambda`, so it makes no assumption about
how good the judge is. The default tunes `lambda` to minimise variance
(Angelopoulos, Duchi and Zrnic 2026), so in large samples the result is
never less precise than ignoring the judge and using the human labels
alone. When the judge is uninformative `lambda` goes to zero and the
estimator falls back to the human-only mean, though estimating `lambda`
has a small cost when labels are few: with a useless judge the variance
is about 6 per cent larger at 20 labels and 2 per cent at 50. With many
judged items, labels are worth `1 / (1 - r^2)` times their number, where
`r` is the correlation between judge and human scores: 2.8 times at 0.8
and 5.3 times at 0.9.

Intervals use the t distribution on the number of human labels less one,
or less two when `lambda` is tuned, and the standard error allows for
the tuning. The published interval uses the normal distribution, which
suits large samples and is too narrow with few labels. In simulations of
the 95% interval with continuous scores, the normal one covered 88% of
the time with 10 labels and 93% with 20, and this one 94% and 95%. Pass
or fail scores with a mean near 0 or 1 need more labels: at a mean of
0.85 it covered 84% with 20 labels, 91% with 50 and 94% with 100.

The reported `effective_n` is the headline: the number of human labels
that would have been needed to reach this precision without the judge.

`gold` is expected to be `NA` for items that were not labelled by a
human. The labelled items must be a random sample of the evaluated
items. If humans were asked to label the cases the judge found hard,
this estimator is not valid.

The standard error treats items as independent. If items come in
clusters, such as several questions about one passage, it will be too
small, and by a wide margin when clusters are large: treat the interval
as a lower bound on the uncertainty.

## References

Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I., and Zrnic,
T. (2023). Prediction-powered inference. *Science*.
[doi:10.1126/science.adi6000](https://doi.org/10.1126/science.adi6000)

Angelopoulos, A. N., Duchi, J. C., and Zrnic, T. (2026). PPI++:
Efficient Prediction-Powered Inference. *The Annals of Applied
Statistics*, 20(3), 2235-2252.
[doi:10.1214/26-AOAS2215](https://doi.org/10.1214/26-AOAS2215)

## See also

Other judge:
[`ev_judge_agreement()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_agreement.md),
[`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)

## Examples

``` r
set.seed(11)
n_total <- 5000
truth <- rbinom(n_total, 1, 0.62)
# Judge agrees 88 per cent of the time and leans generous
judge <- ifelse(runif(n_total) < 0.88, truth, 1 - truth)
judge[truth == 0 & runif(n_total) < 0.12] <- 1

# Humans labelled a random 250 of them
gold <- rep(NA_real_, n_total)
idx <- sample(n_total, 250)
gold[idx] <- truth[idx]

ev_judge_debias(judge, gold)
#> 
#> Prediction-powered evaluation score
#> 
#>   Estimate     0.6139  [0.5625, 0.6653]
#>   Std. error   0.0261  (t on 248 df)
#> 
#>   For comparison:
#>     humans only    0.5920  (SE 0.0311)
#>     judge only     0.6270  (biased by -0.0040)
#> 
#>   Items        5000 judged, 250 human-labelled
#>   Lambda       0.533 (tuned)
#>   Correlation  0.562
#> 
#>   Your 250 human labels carry the precision of 356.
#> 
```
