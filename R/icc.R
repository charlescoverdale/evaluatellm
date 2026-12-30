need_cluster <- function(x) {
  if (is.null(x$cluster)) {
    cli_abort(c(
      "{.arg data} has no cluster column.",
      i = "Name it with {.code as_eval(data, cluster = <column>)}."
    ))
  }
}

#' How Alike Questions in One Cluster Are
#'
#' The correlation between scores on two questions from the same cluster: 0 if
#' clusters make no difference, 1 if every question in a cluster gets the same
#' score. [ev_power()] needs it to plan an evaluation whose questions come in
#' groups.
#'
#' It compares the spread between clusters (`MSB`) with the spread within them
#' (`MSW`): `(MSB - MSW) / (MSB + (m - 1) * MSW)`, where `m` is the average cluster
#' size, corrected for clusters of different sizes. A value below zero is reported
#' as zero.
#'
#' It is a rough figure when there are few clusters. With 8 questions in each and
#' a true value of 0.2, half of the estimates fell between 0.11 and 0.27 with 10
#' clusters, and between 0.16 and 0.23 with 50.
#'
#' @inheritParams ev_score
#' @param data The result of [as_eval()], with a cluster column.
#'
#' @return A number between 0 and 1. Its attribute `raw` holds the figure before
#'   values below zero were set to zero.
#'
#' @examples
#' # Simulated: 30 passages that differ in difficulty, 10 questions on each
#' set.seed(3)
#' passage <- rep(1:30, each = 10)
#' d <- data.frame(q = 1:300, passage = passage,
#'                 correct = rbinom(300, 1, plogis(0.5 + rnorm(30)[passage])))
#' ev_icc(as_eval(d, score = correct, item = q, cluster = passage))
#'
#' @family scores
#' @export
ev_icc <- function(data, model = NULL, ...) {
  x <- as_eval(data, ...)
  need_cluster(x)
  il <- item_level(one_model(x, model))
  G <- length(unique(il$cluster))
  if (G < 2L) cli_abort("Need at least 2 clusters, found {G}.")
  if (G == length(il$score)) {
    cli_abort("Every cluster has a single question, so there is nothing to compare within a cluster.")
  }
  icc <- icc_oneway(il$score, il$cluster)
  if (is.na(icc)) cli_abort("Every score is the same, so there is no correlation to work out.")
  icc
}

# One-way analysis of variance, for clusters of any size: the variance of one score
# (`total`) and the share of it that questions in a cluster have in common (`raw`)
one_way <- function(score, cluster) {
  id <- match(cluster, unique(cluster))
  m <- tabulate(id)
  G <- length(m)
  n <- length(score)
  if (G < 2L || n <= G) return(list(total = NA_real_, raw = NA_real_))
  means <- as.numeric(rowsum(score, id)) / m
  msb <- sum(m * (means - mean(score))^2) / (G - 1)
  msw <- sum((score - means[id])^2) / (n - G)
  m0 <- (n - sum(m^2) / n) / (G - 1)
  denom <- msb + (m0 - 1) * msw
  list(total = denom / m0,
       raw = if (denom > 1e-24 * max(abs(score))^2) (msb - msw) / denom else NA_real_)
}

icc_oneway <- function(score, cluster) {
  raw <- one_way(score, cluster)$raw
  structure(min(max(raw, 0), 1), raw = raw)
}
