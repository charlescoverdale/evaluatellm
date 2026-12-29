# evaluatellm: Margins of Error for Language Model Evaluations

Works out standard errors, confidence intervals and sample sizes for
evaluations of language models, from scores that any tool has produced.
Scores, paired and unpaired comparisons of two models, repeated
responses and sample sizes follow Miller (2024)
[doi:10.48550/arXiv.2411.00640](https://doi.org/10.48550/arXiv.2411.00640)
. Questions that come in groups are allowed for with clustered standard
errors, corrected for few or uneven groups (Pustejovsky and Tipton 2018)
[doi:10.1080/07350015.2016.1247004](https://doi.org/10.1080/07350015.2016.1247004)
. Scores given by a model judge are corrected with a small set of human
labels by prediction-powered inference (Angelopoulos and others 2023)
[doi:10.1126/science.adi6000](https://doi.org/10.1126/science.adi6000) ,
tuned as in Angelopoulos, Duchi and Zrnic (2026)
[doi:10.1214/26-AOAS2215](https://doi.org/10.1214/26-AOAS2215) . Also
adjusts for testing many tasks, and for how hard a sample of questions
is when a reference model's score on the full benchmark is known.

## See also

Useful links:

- <https://charlescoverdale.github.io/evaluatellm/>

- <https://github.com/charlescoverdale/evaluatellm>

- Report bugs at
  <https://github.com/charlescoverdale/evaluatellm/issues>

## Author

**Maintainer**: Charles Coverdale <charlesfcoverdale@gmail.com>
([ORCID](https://orcid.org/0009-0005-0405-6153)) \[copyright holder\]

Authors:

- Charles Coverdale <charlesfcoverdale@gmail.com>
  ([ORCID](https://orcid.org/0009-0005-0405-6153)) \[copyright holder\]
