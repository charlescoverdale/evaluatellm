# Correct a Model Judge with a Few Human Labels

Marking answers with another model is cheap, but the judge may be too
generous or too harsh, and marking more answers does not make that go
away. Marking by hand is right but slow. This combines the two: the
judge's average over everything, corrected by its average error on the
answers that people also marked.

## Usage

``` r
ev_judge_debias(judge, gold, lambda = NULL, level = 0.95)
```

## Arguments

- judge:

  The judge's score for every answer: numbers, or `TRUE` and `FALSE`.

- gold:

  The human score for the same answers, in the same order, with `NA`
  where nobody marked it.

- lambda:

  A fixed weight for the judge. Left out, it is estimated. `1` gives the
  2023 estimator and `0` the human labels alone. It can be above 1, for
  a judge that uses only part of the scale, or below 0, for one that
  runs against the human labels.

- level:

  Confidence level.

## Value

An `evaluatellm_debias` object: a list with `estimate`, `se`,
`conf_low`, `conf_high`, `lambda`, `lambda_estimated`,
`estimate_classical` and `se_classical` (human labels alone),
`estimate_judge` (judge alone), `judge_bias` (its average error on the
labelled answers), `effective_n` (how many human labels alone would do
as well), `precision_gain`, `n_total`, `n_labelled`, `n_unlabelled`,
`correlation`, `sd_gold`, `sd_judge`, `df` and `level`.

## Details

`estimate = lambda * mean(judge, unlabelled) + mean(gold - lambda * judge, labelled)`

With `lambda = 1` this is prediction-powered inference (Angelopoulos and
others 2023). `lambda` says how much weight the judge gets. Choosing it
from the data, to make the variance as small as possible, is PPI++
(Angelopoulos, Duchi and Zrnic 2026: example 6.1 in the version on
arXiv, 2311.01453). The estimate is unbiased for any fixed `lambda`, so
nothing is assumed about how good the judge is. A useless judge gets a
`lambda` near zero. Then the result is close to the human labels alone,
with a variance about 6% larger at 20 labels and 2% at 50.

Two details differ from the papers. They use the normal distribution,
which gives intervals that are too narrow with few labels. This uses the
t distribution on the number of labels less two, or less one if you fix
`lambda`. And PPI++ measures the spread of the judge's scores on all the
answers, where this uses the labelled ones, as a regression does.

## How far to trust the interval

**Labels must be a random sample.** If people marked the answers that
looked hard, the result is wrong. The function warns when the judge's
scores on labelled and unlabelled answers are too different to be
chance, but it cannot see every way of choosing.

**You need to see the judge make mistakes.** Suppose the judge never
fails a right answer but passes 5% of wrong ones, and the true pass rate
is 0.6. With 20 labels, people will often see no mistake at all. If the
judge marked 3,000 answers, the 95% interval held the truth only 62% of
the time. It was 78% with 50 labels, 91% with 100 and 94% with 200.
**More answers make this worse:** the interval gets narrower, but not
better. With 100,000 answers the four figures were 33%, 63%, 86% and
91%. A judge that errs both ways, but seldom, has the same problem: with
one that passes 90% of right answers and 5% of wrong ones it was 79%
with 20 labels and 93% with 50, and with 98% and 10% it was 69% and 89%.
With a judge that is wrong about a fifth of the answers it was 93 to 94%
from 20 labels up. As a rough guide, five disagreements give about 90%,
and ten give 93%. The function warns when people disagreed with the
judge on fewer than five labels, or gave fewer than five fails (or fewer
than five passes). If the labels are pass or fail and the judge's marks
are not, such as 1 to 5 or a probability, it first cuts the marks in two
where they agree best with the labels. If neither is pass or fail there
is no such warning.

**Pass rates near 0 or 1 need more labels.** At a true rate of 0.9, with
a judge that passes 90% of right answers and 15% of wrong ones, the
interval held the truth 75% of the time with 20 labels, 89% with 50, 92%
with 100 and 94% with 200. A better judge makes few mistakes for people
to see. With one that passes 95% and 10%, it was 60%, 84%, 92% and 94%.

**Answers are taken as independent.** If they come in groups, such as
several about one passage, the interval is too narrow. With 100 groups
of 10 and 20 groups marked, it held the truth 81% of the time. For
groups of equal size, mark whole groups and give the function each
group's average, in both `judge` and `gold`: that brought it to 95%.

## References

Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I. and Zrnic,
T. (2023). Prediction-powered inference. *Science*, 382(6671), 669-674.
[doi:10.1126/science.adi6000](https://doi.org/10.1126/science.adi6000)

Angelopoulos, A. N., Duchi, J. C. and Zrnic, T. (2026). PPI++: Efficient
prediction-powered inference. *The Annals of Applied Statistics*, 20(3),
2235-2252.
[doi:10.1214/26-AOAS2215](https://doi.org/10.1214/26-AOAS2215)

## See also

Other judge functions:
[`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)

## Examples

``` r
# Simulated: a judge that passes 30% of wrong answers and fails 5% of right ones
set.seed(11)
truth <- rbinom(5000, 1, 0.62)
judge <- rbinom(5000, 1, ifelse(truth == 1, 0.95, 0.30))

# People mark a random 250 of the 5,000
gold <- rep(NA, 5000)
marked <- sample(5000, 250)
gold[marked] <- truth[marked]

ev_judge_debias(judge, gold)
#> 
#> Judge corrected with human labels
#> 
#>   Corrected     0.6288  95% CI [0.5844, 0.6731]
#>   Judge alone   0.7022
#>   Humans alone  0.6360
#>   Std. error    0.0225  (humans alone: 0.0305)
#> 
#>   5000 answers, 250 with a human label
#>   On those, the judge scored 0.0760 above people on average.
#>   Weight on the judge (lambda) 0.70
#>   This is as precise as 459 human labels alone.
#> 
```
