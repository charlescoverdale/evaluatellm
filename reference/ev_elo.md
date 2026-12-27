# Bradley-Terry Ratings from Pairwise Preferences

Fits a Bradley-Terry model to head-to-head comparison data, the format
used by arena-style evaluations where a judge or a human picks a winner
between two responses. Returns each model's strength with a standard
error, on both the log-odds and the Elo scale.

## Usage

``` r
ev_elo(
  data,
  model_a,
  model_b,
  winner,
  ties = c("drop", "split"),
  anchor = 1500,
  level = 0.95
)
```

## Arguments

- data:

  A data frame of pairwise comparisons.

- model_a, model_b:

  Columns naming the two models in each comparison.

- winner:

  Column giving the outcome. Either the name of the winning model, or a
  numeric or logical column that is `1` or `TRUE` when `model_a` won.
  Ties are `NA`, `"tie"`, or `0.5`. Anything else is an error.

- ties:

  How to treat ties, `"drop"` (default) or `"split"`.

- anchor:

  Elo rating of the average model. Strengths are centred, so this fixes
  the level of the whole table. Default `1500`.

- level:

  Confidence level. Default `0.95`.

## Value

An `evaluatellm_elo` object with element `models`, a data frame ordered
best first with columns `model`, `strength` (centred), `se`, `elo`,
`elo_low`, `elo_high`, and `n_games`, and element `vcov`, the covariance
matrix of the centred strengths. Use `vcov` for any comparison between
two models: their strengths are correlated, so the standard error of a
gap is not the root sum of the two squared standard errors.

## Details

An Elo rating without an interval hides how little may separate two
models. Fitting the model by maximum likelihood gives standard errors,
so a gap inside the noise can be recognised as such. The fit is a
logistic regression of the win indicator on signed model indicators with
no intercept, estimated by maximum likelihood, with the first model
fixed at zero for identification. Strengths are centred to sum to zero
and Elo is the linear rescaling `anchor + (400 / log(10)) * strength`,
so `anchor` is the rating of an average model. Every model carries a
standard error, obtained by the delta method from the fitted covariance,
including the one held out for identification.

Ties are dropped by default, since Bradley-Terry has no tie term. Set
`ties = "split"` to count each tie as half a win to each side.

Finite ratings exist only when a chain of wins leads from every model to
every other (Ford 1957). This is checked before fitting:

- A model that never lost to the others has an infinite rating, and one
  that never beat them has a rating of minus infinity. They are reported
  as `Inf` and `-Inf`, with no interval and a warning. The rest are
  rated on the comparisons among themselves, and `anchor` is their
  average.

- A model that the results place neither above nor below the rest gets
  `NA`.

- If the models split into groups that cannot be put on one scale,
  because they never met or because one group won every comparison with
  the other, the function stops and names the groups.

## References

Bradley, R. A. and Terry, M. E. (1952). Rank Analysis of Incomplete
Block Designs: I. The Method of Paired Comparisons. *Biometrika*.
[doi:10.2307/2334029](https://doi.org/10.2307/2334029)

Ford, L. R. (1957). Solution of a Ranking Problem from Binary
Comparisons. *The American Mathematical Monthly*, 64(8), 28-33.
[doi:10.2307/2308513](https://doi.org/10.2307/2308513)

## See also

Other leaderboard:
[`ev_rank()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_rank.md)

## Examples

``` r
set.seed(13)
strength <- c(a = 0.9, b = 0.5, c = 0.0, d = -0.6)
pairs <- t(replicate(1200, sample(names(strength), 2)))
p <- plogis(strength[pairs[, 1]] - strength[pairs[, 2]])
d <- data.frame(
  left  = pairs[, 1],
  right = pairs[, 2],
  won   = rbinom(1200, 1, p)
)
ev_elo(d, model_a = left, model_b = right, winner = won)
#> 
#> Bradley-Terry ratings (1200 comparisons, 4 models)
#> 
#>   model   elo      95% CI           games
#>   a       1621   [1598, 1645]       604
#>   b       1535   [1513, 1557]       595
#>   c       1483   [1460, 1505]       594
#>   d       1361   [1337, 1385]       607
#> 
#>   Centred    average model at 1500
#>   Ties       drop
#> 
```
