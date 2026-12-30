# Many Tasks at Once

Run a model on twelve tasks and look for the ones it wins, and luck will
give you some. With no true difference anywhere, twelve separate tests
at the 5% level find at least one 46% of the time (`1 - 0.95^12`). This
puts the comparisons in one table, adjusts the p-values for how many
there are, and averages the differences.

## Usage

``` r
ev_multi(results, method = "holm", level = 0.95)
```

## Arguments

- results:

  A list of results from
  [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
  or
  [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md),
  with the names of the tasks. Or a data frame with columns `estimate`
  and `se`, and if you like `task` and `df`.

- method:

  How to adjust the p-values: `"holm"`, `"BH"`, `"bonferroni"`,
  `"hochberg"`, `"hommel"`, `"BY"`, `"fdr"` or `"none"`.

- level:

  Confidence level.

## Value

An `evaluatellm_multi` object: a list with `tasks`, `pooled`,
`pooled_se`, `pooled_conf_low`, `pooled_conf_high`, `pooled_p_value`,
`q_statistic`, `q_df`, `q_p_value`, `i_squared`, `n_tasks`,
`n_significant` (after adjustment), `n_nominal` (before), `method` and
`level`. `tasks` is a data frame with one row for each task: `task`,
`estimate`, `se`, `df`, `p_value`, `p_adjusted`, `conf_low`,
`conf_high`, and `sim_low` and `sim_high`, wider intervals that hold for
all tasks at once (Bonferroni). The average and the test of variation
are `NA` when the results compare different pairs of models.

## Details

Holm's method, the default, keeps the chance of any false win at 5%.
`"BH"` (Benjamini and Hochberg) allows more: it limits the share of wins
that are false. Both come from
[`stats::p.adjust()`](https://rdrr.io/r/stats/p.adjust.html).

The average gives more weight to tasks measured more precisely
(`1 / se^2`). It makes sense if the true difference is about the same on
every task. `i_squared` is the share of the variation between tasks that
is more than chance, and `q_p_value` tests whether there is any. When
`i_squared` is large, read the tasks one by one. The interval for the
average takes the difference to be the same on every task. When it
varies, the interval is too narrow: with 8 tasks and an average
`i_squared` of 0.68, the 95% interval held the mean difference 67% of
the time. `rma()` in the metafor package allows for that. With few
questions it is a little narrow too: 90% with 10 questions a task, and
95% with 100.

The average also takes the tasks to have different questions. Several
marks for the same answers, such as correct, clear and polite, are not
separate evidence. With four marks that were alike at about 0.6, on the
same 200 questions, the 95% interval held the truth only about 76% of
the time. For an overall gain, average the marks of each answer first
and use
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md)
on that. Holm's method allows for such links between the tests, so the
adjusted p-values stand.

Comparisons of different pairs of models get adjusted p-values but no
average, which would mean nothing. The same two models taken in opposite
directions are an error.

## References

Benjamini, Y. and Hochberg, Y. (1995). Controlling the false discovery
rate: a practical and powerful approach to multiple testing. *Journal of
the Royal Statistical Society: Series B*, 57(1), 289-300.
[doi:10.1111/j.2517-6161.1995.tb02031.x](https://doi.org/10.1111/j.2517-6161.1995.tb02031.x)

Higgins, J. P. T. and Thompson, S. G. (2002). Quantifying heterogeneity
in a meta-analysis. *Statistics in Medicine*, 21(11), 1539-1558.
[doi:10.1002/sim.1186](https://doi.org/10.1002/sim.1186)

Holm, S. (1979). A simple sequentially rejective multiple test
procedure. *Scandinavian Journal of Statistics*, 6(2), 65-70.

## See also

Other comparisons:
[`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md),
[`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md)

## Examples

``` r
# Simulated: six tasks, and a small true gain on each
set.seed(9)
runs <- lapply(1:6, function(i) {
  hard <- rnorm(250)
  d <- data.frame(
    q = rep(1:250, 2),
    m = rep(c("new", "old"), each = 250),
    correct = rbinom(500, 1, plogis(rep(c(0.8, 0.55), each = 250) - rep(hard, 2)))
  )
  ev_paired(as_eval(d, score = correct, item = q, model = m), "new", "old")
})
names(runs) <- paste("task", 1:6)
ev_multi(runs)
#> 
#> 6 tasks
#> 
#>          difference            95% CI      p adjusted p
#>   task 1     0.0200 [-0.0593, 0.0993]  0.620      1.000
#>   task 2     0.0280 [-0.0455, 0.1015]  0.454      1.000
#>   task 3     0.1280  [0.0532, 0.2028] <0.001      0.005
#>   task 4    -0.0200 [-0.0985, 0.0585]  0.616      1.000
#>   task 5     0.0080 [-0.0685, 0.0845]  0.837      1.000
#>   task 6     0.0360 [-0.0392, 0.1112]  0.346      1.000
#> 
#>   Significant: 1 before adjustment, 1 after (holm)
#>   Average 0.0346  95% CI [0.0036, 0.0655] (p = 0.029)
#>   Variation between tasks beyond chance (I2): 42% (p = 0.128)
#> 
```
