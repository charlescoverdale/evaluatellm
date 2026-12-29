# evaluatellm

Margins of error, model comparisons and sample sizes for evaluations of
language models.

## 75.6 beats 72.0. Or does it?

A new language model answers 500 test questions and gets 75.6 per cent
right. The old one got 72.0. Is the new one better?

You can’t tell from the scores alone. Another 500 questions, just as
fair, would have given two other scores. So the gap has a margin of
error: here it runs from -1.4 to +8.6 points. (The scores are simulated.
More on that below.) An opinion poll would print its margin. Evaluations
rarely do: [Bean and others
(2025)](https://doi.org/10.48550/arXiv.2511.04703) reviewed 445
benchmarks and found that 16 per cent used uncertainty estimates or
statistical tests to compare results.

Getting the margin right takes some care:

- **Both models saw the same questions.** That makes the comparison
  sharper, if you use it
- **Questions come in groups.** Eight questions about one passage are
  not eight separate pieces of evidence
- **Models answer differently each time.** Asking again tells you about
  luck, not about harder or easier questions
- **Another model may do the marking.** It has its own habits, and
  marking more answers doesn’t remove them
- **Try enough tests and you will win some.** With twelve tasks and no
  real difference, the chance of at least one false win is 46 per cent

`evaluatellm` deals with each of these. It runs no models and calls no
service: bring the scores from any tool, and it does the statistics.

## How is this different from what already exists?

If each question has one score and the questions are unrelated, base R
is enough, and gives the same answer as this package:

``` r

t.test(new, old, paired = TRUE)
```

`evaluatellm` is for when they are not. Name the columns once, and every
function that follows allows for the groups and the repeated answers:

``` r

e <- as_eval(results, score = correct, item = question, model = model, cluster = passage)
ev_paired(e, "new", "old")
```

Other tools cover parts of this, and some go further on their part:

- [Inspect](https://inspect.aisi.org.uk/metrics.html) (Python) and
  [vitals](https://CRAN.R-project.org/package=vitals) (R) run
  evaluations. Inspect can also report a confidence interval for a
  score, with groups if you ask
- [clubSandwich](https://CRAN.R-project.org/package=clubSandwich)
  handles groups in regressions of many kinds. For a score, or two
  models on the same questions, the two packages agree
- [ipd](https://CRAN.R-project.org/package=ipd) corrects predictions
  with a few true labels, for medians and regressions too. For an
  average with the same weight on the judge, the estimates agree
- [judgeaudit](https://CRAN.R-project.org/package=judgeaudit) plans and
  analyses a check of a model judge against people

## Installation

``` r

install.packages("evaluatellm")

# Or install the development version from GitHub
# install.packages("devtools")
devtools::install_github("charlescoverdale/evaluatellm")
```

This page describes the development version. **Some results differ from
the version on CRAN**, which gives margins of error that are too small
in several cases: the [change
log](https://charlescoverdale.github.io/evaluatellm/news/) lists them.

## Examples

Five questions you might ask with a table of results in front of you.
All the figures are simulated, so that we know the right answer. They
say nothing about any real model.

### 1. Is the new model better than the old one?

Here are the 500 questions from the top of the page. `results` has a row
for each answer: the question, the model, and 1 for right or 0 for
wrong.

``` r

library(evaluatellm)
head(results, 3)
#>   question model correct
#> 1        1   new       1
#> 2        2   new       1
#> 3        3   new       1

e <- as_eval(results, score = correct, item = question, model = model)
gap <- ev_paired(e, "new", "old")
gap
#> 
#> Same questions: new against old
#> 
#>   new          0.7560
#>   old          0.7200
#>   Difference   0.0360  95% CI [-0.0143, 0.0863] (p = 0.160)
#> 
#>   Std. error   0.0256
#>   t = 1.41 on 499 degrees of freedom
#>   Questions    500
#>   Correlation  0.15
#>   On different questions the standard error would be 0.0278
```

Not proven. The new model may be 9 points better or slightly worse. That
is not the same as “no difference”: the test may just be too small,
which is question 3.

### 2. What if the questions come in groups?

Reading tests ask several questions about each passage. If a passage is
hard, all its questions are. Here are 50 passages with 8 questions each:

``` r

set.seed(3)
skill <- rep(rnorm(50, sd = 1.3), each = 8)
reading <- data.frame(question = 1:400, passage = rep(1:50, each = 8),
                      correct = rbinom(400, 1, plogis(0.9 + skill)))

r <- as_eval(reading, score = correct, item = question, cluster = passage)
grouped <- ev_score(r)
ignored <- ev_score(r, cluster = FALSE)
ev_table(counted = grouped, ignored = ignored)[c("label", "estimate", "se", "conf_low", "conf_high")]
#>     label estimate         se  conf_low conf_high
#> 1 counted    0.645 0.03751870 0.5696033 0.7203967
#> 2 ignored    0.645 0.02395563 0.5979050 0.6920950
```

The score is the same, but the true margin is 1.6 times as wide. We ran
this 1,500 times to see how often a “95 per cent” interval held the
right answer. Counting the passages, it was 94 per cent of the time.
Ignoring them, 76.

### 3. How many questions do I need?

Ask before you run anything. With two models that each get about 70 per
cent right, this is the smallest gap you have a good chance (80 per
cent) of finding:

``` r

n <- c(seq(100, 1000, 50), seq(1100, 5000, 100))
smallest <- function(n, ...) {
  100 * ev_mde(n, p_a = 0.72, p_b = 0.70, correlation = 0.5, ...)$mde
}
single <- sapply(n, smallest)
groups <- sapply(n, smallest, icc = 0.1, cluster_size = 8)

par(mar = c(4, 4, 2.5, 1.5), las = 1, bty = "l")
plot(n, groups, type = "l", lwd = 2.5, col = "#c0562f", xlim = c(0, 5000), ylim = c(0, 20),
     xaxs = "i", yaxs = "i", xaxt = "n", xlab = "Questions", ylab = "Percentage points")
axis(1, 0:5 * 1000, format(0:5 * 1000, big.mark = ",", trim = TRUE))
lines(n, single, lwd = 2.5, col = "#1f4e79")
abline(h = 2, lty = 2, col = "grey50")
text(4950, 1.2, "A gap of 2 points", adj = 1, col = "grey40")
title("The smallest gap you can expect to find", adj = 0, font.main = 1)
legend("topright", c("In groups of 8", "Separate questions"), lwd = 2.5,
       col = c("#c0562f", "#1f4e79"), bty = "n")
```

![Line chart of the smallest gap that can be found, in percentage
points, against the number of questions, for separate questions and for
groups of eight](reference/figures/README-size-1.png)

``` r

ev_power(delta = 0.02, p_a = 0.72, p_b = 0.70, correlation = 0.5)
#> 
#> Questions needed: 4,042
#> 
#>   Spread of the difference 0.4537 (binary scores)
#>   Power                    80%, at the 5% level
#>   To find a difference of  0.0200
```

With 500 questions you can expect to find a gap of 6 points, not 2. For
2 points you need about 4,000. The answer depends on how alike the two
models’ scores are (`correlation`), so take that from a small trial run
if you can: `ev_power(pilot = )` does it for you.

### 4. What if another model did the marking?

Marking by machine is cheap. But suppose the judge is generous: it
passes 3 in 10 wrong answers, and fails only 1 in 20 right ones. Ask
people to mark a random 250 of the 5,000 answers too:

``` r

set.seed(11)
truth <- rbinom(5000, 1, 0.62)
judge <- rbinom(5000, 1, ifelse(truth == 1, 0.95, 0.30))

human <- rep(NA, 5000)
marked <- sample(5000, 250)
human[marked] <- truth[marked]

fixed <- ev_judge_debias(judge, human)
fixed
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
```

The right answer is 0.6166. The judge alone is well above it, however
many answers it marks. Together, the judge and the 250 human marks land
close to it, with a smaller margin than the human marks alone.
[`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md)
says how many human marks to pay for.

### 5. I tried ten tasks. Which wins are real?

``` r

set.seed(8)
gain <- c(0.9, rep(0, 9))     # only task A has a true gain
tasks <- lapply(gain, function(g) {
  hard <- rnorm(300)
  d <- data.frame(question = rep(1:300, 2), model = rep(c("new", "old"), each = 300),
                  correct = rbinom(600, 1, plogis(rep(c(0.8 + g, 0.8), each = 300) - rep(hard, 2))))
  ev_paired(as_eval(d, score = correct, item = question, model = model), "new", "old")
})
names(tasks) <- paste("Task", LETTERS[1:10])

all <- ev_multi(tasks)
ev_plot(all, reference = 0, xlab = "Share right, new less old", main = "Ten tasks, one real gain")
```

![Dot chart of the difference between two models on ten tasks, with 95
per cent margins of error](reference/figures/README-tasks-1.png)

``` r

all$tasks[all$tasks$p_value < 0.05, c("task", "estimate", "p_value", "p_adjusted")]
#>     task  estimate      p_value  p_adjusted
#> 1 Task A 0.1166667 0.0004483975 0.004483975
#> 6 Task F 0.0700000 0.0480386563 0.432347907
```

Taken one at a time, two tasks look like real differences. Adjusted for
having tried ten, only task A does, and that is the one we gave a true
gain.

## Functions

### Start here

| Function | Description |
|----|----|
| [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md) | Say which columns hold the scores, questions, models, groups and repeated answers |

### One model

| Function | Description |
|----|----|
| [`ev_score()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_score.md) | A score with its margin of error |
| [`ev_cluster()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_cluster.md) | The same, with how much the groups matter |
| [`ev_icc()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_icc.md) | How alike the questions in a group are |
| [`ev_resample()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_resample.md) | How much of the spread is luck in the answers, and what more answers would buy |
| [`ev_variance_reduction()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_variance_reduction.md) | A sharper score, using a model whose score on the full benchmark is known |

### Two models or more

| Function | Description |
|----|----|
| [`ev_paired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_paired.md) | Compare two models on the same questions |
| [`ev_unpaired()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_unpaired.md) | Compare two models on different questions |
| [`ev_multi()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_multi.md) | Many tasks at once: adjust for the number of tests, and average |

### Planning

| Function | Description |
|----|----|
| [`ev_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_power.md) | How many questions you need |
| [`ev_mde()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_mde.md) | The smallest gap you can expect to find |

### Marking by a model

| Function | Description |
|----|----|
| [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md) | Correct a model judge with a few human marks |
| [`ev_judge_power()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_power.md) | How many human marks you need |

### Tables and charts

| Function | Description |
|----|----|
| [`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md) | Results in a data frame |
| [`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md) | Results as dots with margins of error |

### Good to know

- **Scores near 0 or 100 per cent.** The margin comes out too small.
  With 100 questions and a true rate of 95 per cent, a 95 per cent
  interval holds the truth 88 per cent of the time. For a single pass
  rate use `prop.test(sum(x), length(x), correct = FALSE)$conf.int`
- **What counts is the number of groups,** not of questions. Name them
  with `cluster` in
  [`as_eval()`](https://charlescoverdale.github.io/evaluatellm/reference/as_eval.md),
  and every function that uses those scores allows for them. The two for
  model judges don’t: the help page of
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  says what to do
- **Question numbers that start again** in each group are an error.
  Paste the group and the number together first
- **Human marks must be a random sample.** If people marked the answers
  that looked hard, the correction is wrong. And they must catch the
  judge in several mistakes. With none, the margin is far too small, and
  you get a warning
- **Margins are for new questions of the same kind.** They don’t tell
  you whether the questions measure the right thing, or were in the
  model’s training data
- **How far to trust each interval** is in its help page, with figures
  from simulations. The code for them is in
  [data-raw](https://github.com/charlescoverdale/evaluatellm/tree/main/data-raw)
- **Scores from vitals** are the letters C, P and I. Turn them into
  numbers first: `c(I = 0, P = 0.5, C = 1)[as.character(x$score)]`

## Academic references

- Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach
  to Language Model Evaluations.
  [doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640).
  The place to start. Sets out standard errors, groups of questions,
  paired comparisons and sample sizes for evaluations.
- Angelopoulos, A. N., Bates, S., Fannjiang, C., Jordan, M. I. and
  Zrnic, T. (2023). Prediction-powered inference. *Science*, 382(6671),
  669-674.
  [doi:10.1126/science.adi6000](https://doi.org/10.1126/science.adi6000).
  How to combine many machine predictions with a few true labels and
  still get a valid interval.
- Angelopoulos, A. N., Duchi, J. C. and Zrnic, T. (2026). PPI++:
  Efficient prediction-powered inference. *The Annals of Applied
  Statistics*, 20(3), 2235-2252.
  [doi:10.1214/26-AOAS2215](https://doi.org/10.1214/26-AOAS2215). Sets
  how much weight the predictions get, from the data.
  [`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
  uses this.
- Pustejovsky, J. E. and Tipton, E. (2018). Small-Sample Methods for
  Cluster-Robust Variance Estimation and Hypothesis Testing in Fixed
  Effects Models. *Journal of Business & Economic Statistics*, 36(4),
  672-683.
  [doi:10.1080/07350015.2016.1247004](https://doi.org/10.1080/07350015.2016.1247004).
  Why few or uneven groups need a correction. This package uses it for
  groups of questions.

## Related packages

| Package | What it adds |
|----|----|
| [predictset](https://github.com/charlescoverdale/predictset) | Prediction intervals and sets for any model |
| [vitals](https://CRAN.R-project.org/package=vitals) | Runs evaluations of language models from R |
| [ipd](https://CRAN.R-project.org/package=ipd) | Corrects predictions with true labels, for more than averages |
| [clubSandwich](https://CRAN.R-project.org/package=clubSandwich) | Standard errors with few groups, for regressions |
| [BradleyTerry2](https://CRAN.R-project.org/package=BradleyTerry2) | Ratings from “which answer is better?” votes |
| [csranks](https://CRAN.R-project.org/package=csranks) | Margins of error for places in a league table |
| [irr](https://CRAN.R-project.org/package=irr) | Agreement between people, or between a judge and people |

## Licence

MIT. The package contains no data.

Please report problems at [GitHub
Issues](https://github.com/charlescoverdale/evaluatellm/issues).

## Keywords

language models, LLM evaluation, benchmarks, standard errors, confidence
intervals, clustered data, paired comparison, statistical power, sample
size, model judges, prediction-powered inference, multiple testing
