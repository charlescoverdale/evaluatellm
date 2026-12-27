#' Bootstrap Rank Intervals for a Leaderboard
#'
#' Resamples questions to ask how stable a leaderboard actually is. Returns each
#' model's score, its bootstrap rank interval, and the share of resamples in
#' which it comes first.
#'
#' Leaderboards are read as though the ordering were a fact, when it is an
#' estimate like any other. Two models separated by half a point on a
#' 400-question evaluation will often swap places on a different 400 questions.
#' The rank interval shows how far each position moves under resampling, and
#' `p_best` how often each model comes out on top.
#'
#' Read both as descriptive when models are close. Bootstrap rank intervals are
#' not valid confidence sets near ties (Hall and Miller 2009): with three models
#' exactly tied for first, simulation shows one of them is routinely given an
#' interval that excludes first place. `p_best` is not the probability a model
#' is best either. It favours whichever model happens to lead in this sample, so
#' with three models tied it averages around 0.66 for the observed leader rather
#' than one third. Before claiming one model beats another, test the pair with
#' [ev_paired()] and adjust for the number of pairs with [ev_multi()].
#'
#' Clusters are resampled whole where a cluster column exists, matching the
#' dependence structure that [ev_cluster()] handles analytically.
#'
#' Models are compared on the questions all of them answered. Other questions
#' are left out with a warning, so one model with few answers changes the scores
#' reported for the rest.
#'
#' @references
#' Hall, P. and Miller, H. (2009). Using the bootstrap to quantify the
#' authority of an empirical ranking. \emph{The Annals of Statistics}, 37(6B),
#' 3929-3959. \doi{10.1214/09-AOS699}
#'
#' @inheritParams ev_bootstrap
#' @param data An `evaluatellm_eval` object holding several models, or a data frame
#'   passed to [as_eval()] along with `...`.
#' @param R Number of bootstrap replicates. Default `2000`.
#' @param higher_better Logical. Whether a larger score means a better model.
#'   Default `TRUE`.
#'
#' @return An `evaluatellm_rank` object with element `models`, a data frame ordered
#'   best first with columns `model`, `estimate`, `se`, `conf_low`, `conf_high`,
#'   `rank`, `rank_low`, `rank_high`, and `p_best`.
#'
#' @examples
#' set.seed(12)
#' difficulty <- rnorm(300)
#' skill <- c(a = 1.0, b = 0.95, c = 0.6, d = 0.2)
#' d <- do.call(rbind, lapply(names(skill), function(m) {
#'   data.frame(q = 1:300, m = m,
#'              correct = rbinom(300, 1, plogis(skill[[m]] - difficulty)))
#' }))
#' ev_rank(as_eval(d, score = correct, item = q, model = m), R = 500, seed = 1)
#'
#' @family leaderboard
#' @export
ev_rank <- function(data, R = 2000, level = 0.95, higher_better = TRUE,
                    seed = NULL, ...) {
  x <- as_eval(data, ...)
  level <- validate_level(level)
  R <- validate_whole(R, "R", 2)
  validate_flag(higher_better, "higher_better")
  local_seed(seed)

  models <- unique(x$model)
  if (length(models) < 2L) {
    cli_abort("Need at least 2 models to rank, found {length(models)}.")
  }

  # Item by model score matrix over items every model attempted.
  per <- lapply(models, function(m) item_level(one_model(x, m)))
  names(per) <- models
  common <- Reduce(intersect, lapply(per, function(z) as.character(z$item)))
  if (length(common) < 3L) {
    cli_abort(c(
      "Found {length(common)} item{?s} attempted by every model; need at least 3.",
      i = "Ranking requires a shared question set."
    ))
  }
  n_all <- length(unique(unlist(lapply(per, function(z) as.character(z$item)))))
  dropped <- n_all - length(common)
  if (dropped > 0L) {
    cli_warn("Dropped {dropped} item{?s} not scored by every model.")
  }
  mat <- vapply(per, function(z) z$score[match(common, as.character(z$item))],
                numeric(length(common)))
  mat <- matrix(mat, nrow = length(common), dimnames = list(NULL, models))

  cl <- per[[1L]]$cluster
  cl <- if (!is.null(cl)) cl[match(common, as.character(per[[1L]]$item))] else NULL

  n <- nrow(mat)
  est <- colMeans(mat)

  if (!is.null(cl)) {
    groups <- split(seq_len(n), cl)
    G <- length(groups)
    check_n_clusters(G)
    draw <- function() unlist(groups[base::sample.int(G, G, replace = TRUE)],
                              use.names = FALSE)
  } else {
    draw <- function() base::sample.int(n, n, replace = TRUE)
  }

  boot <- matrix(NA_real_, nrow = R, ncol = length(models),
                 dimnames = list(NULL, models))
  ranks <- matrix(NA_real_, nrow = R, ncol = length(models),
                  dimnames = list(NULL, models))
  sgn <- if (higher_better) -1 else 1
  for (r in seq_len(R)) {
    idx <- draw()
    m <- colMeans(mat[idx, , drop = FALSE])
    boot[r, ] <- m
    ranks[r, ] <- rank(sgn * m, ties.method = "min")
  }

  a <- (1 - level) / 2
  out <- data.frame(
    model     = models,
    estimate  = as.numeric(est),
    se        = apply(boot, 2, stats::sd),
    conf_low  = apply(boot, 2, stats::quantile, probs = a, names = FALSE),
    conf_high = apply(boot, 2, stats::quantile, probs = 1 - a, names = FALSE),
    rank      = as.integer(rank(sgn * est, ties.method = "min")),
    # type = 1 returns a rank that occurred, not a point between two ranks
    rank_low  = apply(ranks, 2, stats::quantile, probs = a, names = FALSE, type = 1),
    rank_high = apply(ranks, 2, stats::quantile, probs = 1 - a, names = FALSE, type = 1),
    p_best    = colMeans(ranks == 1),
    stringsAsFactors = FALSE
  )
  out <- out[order(out$rank, -out$estimate * (if (higher_better) 1 else -1)), ]
  rownames(out) <- NULL

  new_ev_result(list(
    models  = out,
    R       = R,
    level   = level,
    n_items = n,
    clustered = !is.null(cl),
    higher_better = higher_better
  ), "evaluatellm_rank")
}

#' Bradley-Terry Ratings from Pairwise Preferences
#'
#' Fits a Bradley-Terry model to head-to-head comparison data, the format used
#' by arena-style evaluations where a judge or a human picks a winner between
#' two responses. Returns each model's strength with a standard error, on both
#' the log-odds and the Elo scale.
#'
#' An Elo rating without an interval hides how little may separate two models.
#' Fitting the model by maximum likelihood gives standard errors, so a gap inside
#' the noise can be recognised as such. The fit is a logistic regression of
#' the win indicator on signed model indicators with no intercept, estimated by
#' maximum likelihood, with the first model fixed at zero for identification.
#' Strengths are centred to sum to zero and Elo is the linear rescaling
#' `anchor + (400 / log(10)) * strength`, so `anchor` is the rating of an average
#' model. Every model carries a standard error, obtained by the delta method from
#' the fitted covariance, including the one held out for identification.
#'
#' Ties are dropped by default, since Bradley-Terry has no tie term. Set
#' `ties = "split"` to count each tie as half a win to each side.
#'
#' Finite ratings exist only when a chain of wins leads from every model to every
#' other (Ford 1957). This is checked before fitting:
#'
#' * A model that never lost to the others has an infinite rating, and one that
#'   never beat them has a rating of minus infinity. They are reported as `Inf`
#'   and `-Inf`, with no interval and a warning. The rest are rated on the
#'   comparisons among themselves, and `anchor` is their average.
#' * A model that the results place neither above nor below the rest gets `NA`.
#' * If the models split into groups that cannot be put on one scale, because
#'   they never met or because one group won every comparison with the other,
#'   the function stops and names the groups.
#'
#' @param data A data frame of pairwise comparisons.
#' @param model_a,model_b Columns naming the two models in each comparison.
#' @param winner Column giving the outcome. Either the name of the winning
#'   model, or a numeric or logical column that is `1` or `TRUE` when `model_a`
#'   won. Ties are `NA`, `"tie"`, or `0.5`. Anything else is an error.
#' @param ties How to treat ties, `"drop"` (default) or `"split"`.
#' @param anchor Elo rating of the average model. Strengths are centred, so this
#'   fixes the level of the whole table. Default `1500`.
#' @param level Confidence level. Default `0.95`.
#'
#' @return An `evaluatellm_elo` object with element `models`, a data frame ordered
#'   best first with columns `model`, `strength` (centred), `se`, `elo`,
#'   `elo_low`, `elo_high`, and `n_games`, and element `vcov`, the covariance
#'   matrix of the centred strengths. Use `vcov` for any comparison between two
#'   models: their strengths are correlated, so the standard error of a gap is
#'   not the root sum of the two squared standard errors.
#'
#' @references
#' Bradley, R. A. and Terry, M. E. (1952). Rank Analysis of Incomplete Block
#' Designs: I. The Method of Paired Comparisons. \emph{Biometrika}.
#' \doi{10.2307/2334029}
#'
#' Ford, L. R. (1957). Solution of a Ranking Problem from Binary Comparisons.
#' \emph{The American Mathematical Monthly}, 64(8), 28-33.
#' \doi{10.2307/2308513}
#'
#' @examples
#' set.seed(13)
#' strength <- c(a = 0.9, b = 0.5, c = 0.0, d = -0.6)
#' pairs <- t(replicate(1200, sample(names(strength), 2)))
#' p <- plogis(strength[pairs[, 1]] - strength[pairs[, 2]])
#' d <- data.frame(
#'   left  = pairs[, 1],
#'   right = pairs[, 2],
#'   won   = rbinom(1200, 1, p)
#' )
#' ev_elo(d, model_a = left, model_b = right, winner = won)
#'
#' @family leaderboard
#' @export
ev_elo <- function(data, model_a, model_b, winner, ties = c("drop", "split"),
                   anchor = 1500, level = 0.95) {
  ties <- match.arg(ties)
  level <- validate_level(level)
  if (!is.data.frame(data)) cli_abort("{.arg data} must be a data frame.")
  if (!is.numeric(anchor) || length(anchor) != 1L || !is.finite(anchor)) {
    cli_abort("{.arg anchor} must be a single number.")
  }

  a_nm <- col_name(substitute(model_a), "model_a", data, required = TRUE)
  b_nm <- col_name(substitute(model_b), "model_b", data, required = TRUE)
  w_nm <- col_name(substitute(winner), "winner", data, required = TRUE)

  a <- as.character(data[[a_nm]])
  b <- as.character(data[[b_nm]])
  w <- data[[w_nm]]

  # Normalise the outcome to 1 (a won), 0 (b won), 0.5 (tie). NA marks a label
  # that is none of these.
  y <- if (is.character(w) || is.factor(w)) {
    wc <- as.character(w)
    ifelse(is.na(wc), 0.5,
           ifelse(wc == a, 1, ifelse(wc == b, 0, ifelse(wc == "tie", 0.5, NA))))
  } else {
    yy <- as.numeric(w)
    ifelse(is.na(yy), 0.5, ifelse(yy %in% c(0, 0.5, 1), yy, NA))
  }

  keep <- !is.na(a) & !is.na(b) & a != b
  bad <- keep & is.na(y)
  if (any(bad)) {
    labels <- utils::head(unique(as.character(w[bad])), 3)
    cli_abort(c(
      "{sum(bad)} value{?s} of {.arg winner} {?does/do} not name either model or a tie, such as {.val {labels}}.",
      i = "Use the winning model's name exactly as it appears in {.arg model_a} or {.arg model_b}, {.val tie}, or {.code NA}.",
      i = "Otherwise use numbers: 1 if {.arg model_a} won, 0 if {.arg model_b} won, 0.5 for a tie."
    ))
  }
  n_ties <- sum(keep & y == 0.5)
  if (ties == "drop") keep <- keep & y != 0.5
  a <- a[keep]; b <- b[keep]; y <- y[keep]
  if (length(y) < 10L) {
    cli_abort("Need at least 10 usable comparisons, found {length(y)}.")
  }

  models <- sort(unique(c(a, b)))
  if (length(models) < 2L) cli_abort("Need at least 2 models.")

  # glm() reports convergence even when no finite maximum exists, so the
  # condition for one is checked on the results themselves.
  place <- place_models(a, b, y, models, if (ties == "drop") n_ties else 0L)
  strength <- place$strength
  Vc <- matrix(NA_real_, length(models), length(models),
               dimnames = list(models, models))
  rated <- models[place$rated]
  converged <- length(rated) == length(models)

  if (length(rated)) {
    among <- a %in% rated & b %in% rated
    n_among <- sum(among)
    # Signed design matrix, reference model dropped for identification.
    X <- matrix(0, nrow = n_among, ncol = length(rated),
                dimnames = list(NULL, rated))
    X[cbind(seq_len(n_among), match(a[among], rated))] <- 1
    X[cbind(seq_len(n_among), match(b[among], rated))] <- -1
    Xd <- X[, -1L, drop = FALSE]

    fit <- suppressWarnings(
      stats::glm(y[among] ~ Xd - 1, family = stats::binomial())
    )
    if (!isTRUE(fit$converged)) {
      converged <- FALSE
      cli_warn("The Bradley-Terry fit did not converge.")
    }

    # Refit-free identification: the dropped model sits at zero, so build the
    # full coefficient vector and covariance, then centre. Centring by the delta
    # method gives every model a standard error, including the one held out, which
    # a bare reference parameterisation reports as an impossible zero.
    M <- length(rated)
    beta <- c(0, unname(stats::coef(fit)))
    V <- matrix(0, M, M)
    V[-1L, -1L] <- as.matrix(stats::vcov(fit))
    C <- diag(M) - matrix(1 / M, M, M)
    strength[place$rated] <- as.numeric(C %*% beta)
    Vc[place$rated, place$rated] <- C %*% V %*% t(C)
  }
  se_all <- sqrt(pmax(diag(Vc), 0))
  names(strength) <- names(se_all) <- models

  scale <- 400 / log(10)
  z <- stats::qnorm(1 - (1 - level) / 2)
  games <- as.integer(table(factor(c(a, b), levels = models)))

  out <- data.frame(
    model    = models,
    strength = strength,
    se       = se_all,
    elo      = anchor + scale * strength,
    elo_low  = anchor + scale * (strength - z * se_all),
    elo_high = anchor + scale * (strength + z * se_all),
    n_games  = games,
    stringsAsFactors = FALSE
  )
  out <- out[order(-out$strength), ]
  rownames(out) <- NULL

  new_ev_result(list(
    models      = out,
    n_games     = length(y),
    n_models    = length(models),
    reference   = if (length(rated)) rated[1L] else NA_character_,
    anchor      = anchor,
    level       = level,
    ties        = ties,
    converged   = converged,
    vcov        = Vc
  ), "evaluatellm_elo")
}

# Which models have a finite Bradley-Terry rating? Ford (1957): all of them, if
# and only if a chain of wins leads from every model to every other. Otherwise
# the one set of models linked that way is rated and the rest are placed above it
# (Inf), below it (-Inf) or nowhere (NA). A tie counts as a win for both sides.
place_models <- function(a, b, y, models, n_dropped_ties = 0L) {
  M <- length(models)
  ia <- match(a, models)
  ib <- match(b, models)
  beat <- diag(M) == 1
  beat[cbind(ia, ib)[y > 0, , drop = FALSE]] <- TRUE
  beat[cbind(ib, ia)[y < 1, , drop = FALSE]] <- TRUE

  follow <- function(m) {
    for (k in seq_len(M)) m <- m | outer(m[, k], m[k, ], "&")
    m
  }
  name_groups <- function(members) {
    vapply(members, function(m) {
      paste0("(", paste(models[m], collapse = ", "), ")")
    }, "")
  }
  tie_hint <- if (n_dropped_ties > 0L) {
    "{n_dropped_ties} tie{?s} {?was/were} dropped. {.code ties = \"split\"} keeps {?it/them}, which may link the models."
  }

  linked <- follow(beat | t(beat))
  if (!all(linked)) {
    groups <- name_groups(unique(lapply(seq_len(M), function(i) which(linked[i, ]))))
    cli_abort(c(
      "The models split into {length(groups)} groups with no win or loss between them: {groups}.",
      i = "Nothing fixes the gap between the groups. Rate each one separately, or add comparisons that link them.",
      i = tie_hint
    ))
  }

  above <- follow(beat)
  same <- above & t(above)
  strength <- rep(NA_real_, M)
  if (all(same)) return(list(rated = seq_len(M), strength = strength))

  members <- unique(lapply(seq_len(M), function(i) which(same[i, ])))
  members <- members[lengths(members) > 1L]
  if (length(members) > 1L) {
    groups <- name_groups(members)
    cli_abort(c(
      "The models split into {length(groups)} groups that cannot be put on one scale: {groups}.",
      x = "Every win between two of the groups went the same way, so the gap between them has no finite estimate.",
      i = "Rate each group separately, or add comparisons between them.",
      i = tie_hint
    ))
  }

  if (length(members)) {
    rated <- members[[1L]]
    ref <- rated[1L]
    strength[above[, ref] & !above[ref, ]] <- Inf
    strength[above[ref, ] & !above[, ref]] <- -Inf
    rest <- "The other models are rated on the comparisons among themselves."
  } else {
    rated <- integer(0)
    strength[colSums(beat) == 1] <- Inf
    strength[rowSums(beat) == 1] <- -Inf
    rest <- "No two models have each beaten the other, so no gap between models can be estimated."
  }

  out <- setdiff(seq_len(M), rated)
  up <- models[which(strength == Inf)]
  down <- models[which(strength == -Inf)]
  lost <- models[setdiff(out, which(is.infinite(strength)))]
  cli_warn(c(
    "{length(out)} of {M} models {cli::qty(length(out))}{?has/have} no finite rating.",
    i = if (length(up)) "Rated Inf, never beaten by the models below: {.val {up}}.",
    i = if (length(down)) "Rated -Inf, never won against the models above: {.val {down}}.",
    i = if (length(lost)) "Rated NA, not placed by the wins and losses: {.val {lost}}.",
    i = rest,
    i = tie_hint
  ))
  list(rated = rated, strength = strength)
}

#' @export
print.evaluatellm_rank <- function(x, ...) {
  cat("\nLeaderboard with bootstrap rank intervals\n\n")
  m <- x$models
  w <- max(nchar(m$model), 5)
  cat("  ", formatC("model", width = -w), "  score     ",
      format(100 * x$level), "% CI          rank   p(best)\n", sep = "")
  for (i in seq_len(nrow(m))) {
    cat("  ", formatC(m$model[i], width = -w), "  ",
        fmt(m$estimate[i]), "  ",
        formatC(fmt_ci(m$conf_low[i], m$conf_high[i]), width = -18), " ",
        formatC(paste0(m$rank_low[i], "-", m$rank_high[i]), width = 5), "  ",
        formatC(fmt(m$p_best[i], 2), width = 6), "\n", sep = "")
  }
  cat("\n  Items      ", x$n_items, "\n", sep = "")
  cat("  Replicates ", x$R, if (x$clustered) " (clusters resampled)" else "", "\n", sep = "")
  top <- m$p_best[1L]
  if (top < 0.9) {
    cat("\n  The top position is not settled: ", m$model[1L],
        " leads on only ", format(round(100 * top)),
        "% of resamples.\n", sep = "")
  }
  cat("\n")
  invisible(x)
}

#' @export
print.evaluatellm_elo <- function(x, ...) {
  cat("\nBradley-Terry ratings (", x$n_games, " comparisons, ",
      x$n_models, " models)\n\n", sep = "")
  m <- x$models
  w <- max(nchar(m$model), 5)
  cat("  ", formatC("model", width = -w), "   elo      ",
      format(100 * x$level), "% CI           games\n", sep = "")
  for (i in seq_len(nrow(m))) {
    cat("  ", formatC(m$model[i], width = -w), "  ",
        formatC(format(round(m$elo[i])), width = 5), "   ",
        formatC(paste0("[", round(m$elo_low[i]), ", ", round(m$elo_high[i]), "]"),
                width = -16), " ",
        formatC(m$n_games[i], width = 5), "\n", sep = "")
  }
  cat("\n  Centred    average model at ", x$anchor, "\n", sep = "")
  cat("  Ties       ", x$ties, "\n", sep = "")
  if (nrow(m) >= 2) {
    gap <- m$elo[1L] - m$elo[2L]
    se_gap <- elo_contrast_se(x, m$model[1L], m$model[2L])
    band <- stats::qnorm(1 - (1 - x$level) / 2) * se_gap
    if (is.finite(band) && band > 0 && gap < band) {
      cat("\n  The top two are ", round(gap),
          " Elo apart, inside the ", round(band),
          " point noise band.\n", sep = "")
    }
  }
  cat("\n")
  invisible(x)
}

# Standard error of the Elo gap between two models. The two strengths are
# estimated jointly and are correlated, so the gap's variance needs the
# covariance term rather than the sum of the two variances.
elo_contrast_se <- function(x, a, b) {
  V <- x$vcov
  if (is.null(V)) {
    m <- x$models
    se <- m$se[match(c(a, b), m$model)]
    return(sqrt(sum(se^2)) * 400 / log(10))
  }
  v <- V[a, a] + V[b, b] - 2 * V[a, b]
  sqrt(max(v, 0)) * 400 / log(10)
}
