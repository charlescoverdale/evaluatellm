# Draw Results with their Margins of Error

A dot for each estimate and a line for its interval.

## Usage

``` r
ev_plot(
  x,
  ...,
  reference = NULL,
  xlab = "Estimate",
  main = NULL,
  col = "#1f4e79"
)
```

## Arguments

- x:

  A result, a list of them, a table from
  [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md),
  or the result of
  [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md).

- ...:

  More results, or settings for
  [`graphics::plot()`](https://rdrr.io/r/graphics/plot.default.html)
  such as `xlim`.

- reference:

  Where to draw a dashed line, such as `0` for differences.

- xlab, main:

  Axis label and title.

- col:

  Colour of the dots and lines.

## Value

The data frame that was drawn, invisibly.

## See also

Other results:
[`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md)

## Examples

``` r
# Simulated: five tasks
set.seed(15)
runs <- lapply(1:5, function(i) {
  d <- data.frame(
    q = rep(1:200, 2),
    m = rep(c("new", "old"), each = 200),
    correct = rbinom(400, 1, rep(c(0.74, 0.66), each = 200))
  )
  ev_paired(as_eval(d, score = correct, item = q, model = m), "new", "old")
})
names(runs) <- paste("task", 1:5)
ev_plot(runs, reference = 0, xlab = "New less old")

```
