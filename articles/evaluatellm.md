# An evaluation from start to finish

This guide takes one evaluation from the first trial run to the final
table. The README answers single questions. Here they come in the order
you would meet them.

The evaluation asks 8 questions about each of a set of passages, and
compares a new model with an old one. The data are simulated, so we know
the truth: the new model is a little better.

``` r

library(evaluatellm)
set.seed(3)

# Answers of two models to 8 questions on each passage. Hard passages are hard
# for both models.
simulate <- function(passages) {
  n <- 8 * passages
  d <- expand.grid(question = 1:n, model = c("new", "old"), stringsAsFactors = FALSE)
  d$passage <- (d$question - 1) %/% 8 + 1
  hard <- rnorm(passages, sd = 1.3)[d$passage] + rep(rnorm(n, sd = 0.8), 2)
  d$correct <- rbinom(2 * n, 1, plogis(ifelse(d$model == "new", 1.25, 0.85) - hard))
  d
}
```

## Start with a small trial

Forty passages are too few to settle anything. They are enough to show
how much the results vary, which is what you need to plan the real
thing.

``` r

trial <- as_eval(simulate(40), score = correct, item = question, model = model,
                 cluster = passage)
trial
#> <evaluatellm_eval>
#>   rows      640
#>   questions 320
#>   models    2 (new, old)
#>   clusters  40
pilot <- ev_paired(trial, "new", "old")
pilot
#> 
#> Same questions: new against old
#> 
#>   new          0.7250
#>   old          0.6750
#>   Difference   0.0500  95% CI [-0.0152, 0.1152] (p = 0.129)
#> 
#>   Std. error   0.0322  (allowing for clusters)
#>   t = 1.55 on 39 degrees of freedom
#>   Questions    320 in 40 clusters
#>   Correlation  0.33
#>   On different questions the standard error would be 0.0566
```

`cluster = passage` is the important part. Questions on one passage tend
to go right or wrong together, and from here on every comparison allows
for it.

## Decide how many questions to ask

Say that a gain of 5 points would matter to you. The trial says how much
the difference varies, so pass it on:

``` r

plan <- ev_power(delta = 0.05, pilot = pilot, cluster_size = 8)
plan
#> 
#> Questions needed: 1,064
#> 
#>   Clusters                 133 of 8, which takes 1.19 times as many questions
#>   Spread of the difference 0.5289 (pilot comparison)
#>   Power                    80%, at the 5% level
#>   To find a difference of  0.0500
```

If you can only afford half as many, ask what you could still find:

``` r

ev_mde(n_items = 8 * round(passages / 2), pilot = pilot, cluster_size = 8)
#> 
#> Smallest difference you can expect to find: 0.0713
#> 
#>   Questions                528
#>   Clusters                 66 of 8, which takes 1.19 times as many questions
#>   Spread of the difference 0.5289 (pilot comparison)
#>   Power                    80%, at the 5% level
```

If that is more than you expect to gain, save the money, or find
questions that separate the models better.

## Run it and compare

``` r

full <- as_eval(simulate(passages), score = correct, item = question, model = model,
                cluster = passage)
gain <- ev_paired(full, "new", "old")
gain
#> 
#> Same questions: new against old
#> 
#>   new          0.7237
#>   old          0.6560
#>   Difference   0.0677  95% CI [0.0345, 0.1008] (p < 0.001)
#> 
#>   Std. error   0.0167  (allowing for clusters)
#>   t = 4.04 on 132 degrees of freedom
#>   Questions    1064 in 133 clusters
#>   Correlation  0.27
#>   On different questions the standard error would be 0.0306
```

The whole interval is above zero, so the new model is better on
questions like these. How much better is less certain: anywhere from 3
to 10 points.

The score of one model is less certain than the gap between two:

``` r

ev_cluster(full, "new")
#> 
#> Score allowing for clusters: new
#> 
#>   Estimate       0.7237
#>   Std. error     0.0201  (ignoring clusters: 0.0137)
#>   95% CI         [0.6839, 0.7635]
#> 
#>   Questions      1064
#>   Clusters       133 (8.0 questions each on average)
#>   Design effect  2.15  (the interval is 1.47 times as wide)
#>   Correlation within clusters  0.16
#>   t distribution on 132 degrees of freedom
```

A design effect of 2.15 means that these questions say as much as a list
of unrelated ones 2.15 times shorter. Much of that cancels out in the
comparison, because both models saw the same passages.

## Ask again, or ask something new?

Models give different answers to the same question. Here each of 200
questions is asked 6 times:

``` r

chance <- plogis(rnorm(200, 0.7, 1.1))
repeated <- data.frame(question = rep(1:200, each = 6), run = rep(1:6, 200),
                       correct = rbinom(1200, 1, rep(chance, each = 6)))
again <- ev_resample(as_eval(repeated, score = correct, item = question, sample = run))
again
#> 
#> Repeated responses: model
#> 
#>   Estimate    0.5925  95% CI [0.5514, 0.6336]
#>   Std. error  0.0209
#>   Questions   200, with 6.0 responses each on average
#>   Luck in the responses is 36% of the variance of the score.
#> 
#>   Responses to each question    Std. error
#>                            1    0.0348
#>                            2    0.0273
#>                            4    0.0226
#>                            8    0.0199
#>                           16    0.0184
#>                   any number    0.0167
#> 
#>   Only more questions can take it below 0.0167.
```

Asking many more times would take the standard error no lower than
0.017. After a few repeats, new questions are the better buy.

## When a model does the marking

Pass or fail is easy to mark for multiple choice, and slow for essays,
so you might use a second model. Let it mark everything, and have people
mark a random sample. First, how many should people mark?

``` r

ev_judge_power(n_total = 5000, correlation = 0.7, target_se = 0.02, sd_gold = 0.48)
#> 
#> Human labels needed
#> 
#>   With the judge     312
#>   Without it         576
#> 
#>   For a standard error of 0.0200, with 5,000 answers and a correlation of 0.70
```

The correlation, between the judge’s marks and people’s, is a guess
here. Once you have some marks from both, take it from them with
`pilot`. Then combine the two:

``` r

truth <- rbinom(5000, 1, 0.62)
judge <- rbinom(5000, 1, ifelse(truth == 1, 0.95, 0.35))   # too generous

people <- rep(NA, 5000)
sampled <- sample(5000, 400)
people[sampled] <- truth[sampled]

fixed <- ev_judge_debias(judge, people)
fixed
#> 
#> Judge corrected with human labels
#> 
#>   Corrected     0.6123  95% CI [0.5728, 0.6519]
#>   Judge alone   0.7284
#>   Humans alone  0.6150
#>   Std. error    0.0201  (humans alone: 0.0244)
#> 
#>   5000 answers, 400 with a human label
#>   On those, the judge scored 0.1175 above people on average.
#>   Weight on the judge (lambda) 0.60
#>   This is as precise as 587 human labels alone.
```

People would have passed 63 per cent of all 5,000 answers. The judge
passed 73.

If the answers come in groups of the same size, mark whole groups, and
give the function each group’s average instead of each answer. The help
page of
[`ev_judge_debias()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_judge_debias.md)
explains why.

## Report it

[`ev_table()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_table.md)
puts results of any kind side by side, with the margin of error next to
every score.
[`ev_plot()`](https://charlescoverdale.github.io/evaluatellm/reference/ev_plot.md)
draws them.

``` r

results <- ev_table("New model" = ev_score(full, "new"), "Old model" = ev_score(full, "old"),
                    "Gain" = gain)
results[c("label", "estimate", "conf_low", "conf_high", "p_value", "n")]
#>       label   estimate   conf_low conf_high      p_value    n
#> 1 New model 0.72368421 0.68391715 0.7634513           NA 1064
#> 2 Old model 0.65601504 0.61034930 0.7016808           NA 1064
#> 3      Gain 0.06766917 0.03454721 0.1007911 8.977101e-05 1064
```

``` r

ev_plot(results[1:2, ], xlab = "Share of questions right")
```

![Dots with margins of error for the new model's score and the old
model's score](evaluatellm_files/figure-html/unnamed-chunk-15-1.png)

The two intervals overlap, and yet the gain is clear. That is no
contradiction: much of the doubt about each score comes from which
passages were picked, and both models got the same ones. To compare
models, look at the gain and not at whether the bars overlap.
