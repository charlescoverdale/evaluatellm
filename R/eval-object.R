#' Name the Columns of an Evaluation
#'
#' Says which columns of your results hold the scores, the questions, the models
#' and the groups. Every other function starts from the object this returns.
#'
#' The *question* is the unit that counts. An evaluation is treated as a sample
#' from all the questions someone could have written (Miller 2024). Several
#' responses to one question are averaged first, so asking a model the same thing
#' ten times does not make the evaluation look ten times as big.
#'
#' @param data A data frame with one row for each scored response. Or a plain
#'   vector of scores from one model, one for each question.
#' @param score Column with the score: a number, or `TRUE` and `FALSE`. Give the
#'   column's name, with or without quotes.
#' @param item Column that identifies the question. Left out, each row counts as a
#'   question of its own. An id stands for one question everywhere. If questions
#'   are numbered afresh in each cluster, paste the cluster and the number
#'   together first.
#' @param model Column that identifies the model. Leave it out for a single model.
#' @param cluster Column that identifies groups of related questions, such as
#'   those about one passage or versions of one prompt. Give it whenever there is
#'   one: without it, standard errors are too small, often by a lot. Every row
#'   needs a value. Give a question that stands alone a cluster of its own.
#' @param sample Column that numbers repeated responses to the same question. It
#'   is only used to check that no response appears twice.
#'
#' @return An `evaluatellm_eval` object: a data frame with columns `item`, `model`
#'   and `score`, and `cluster` and `sample` if you named them.
#'
#' @references
#' Miller, E. (2024). Adding Error Bars to Evals: A Statistical Approach to
#' Language Model Evaluations. \doi{10.48550/arXiv.2411.00640}
#'
#' @examples
#' # Simulated: 100 questions about 20 passages, answered by two models
#' set.seed(1)
#' d <- data.frame(
#'   q       = rep(1:100, times = 2),
#'   passage = rep(rep(1:20, each = 5), times = 2),
#'   m       = rep(c("a", "b"), each = 100),
#'   correct = rbinom(200, 1, 0.6)
#' )
#' as_eval(d, score = correct, item = q, model = m, cluster = passage)
#'
#' @family scores
#' @export
as_eval <- function(data, score = NULL, item = NULL, model = NULL,
                    cluster = NULL, sample = NULL) {
  named <- list(score = substitute(score), item = substitute(item),
                model = substitute(model), cluster = substitute(cluster),
                sample = substitute(sample))
  named <- named[!vapply(named, is.null, logical(1))]

  if (inherits(data, "evaluatellm_eval")) {
    if (length(named)) {
      cli_abort(c(
        "{.arg {names(named)}} cannot be named again: {.arg data} already comes from {.fn as_eval}.",
        i = "Name all the columns in one call to {.fn as_eval}, on the original data frame."
      ))
    }
    return(check_eval(data))
  }

  if (is.numeric(data) || is.logical(data)) {
    if (length(named)) {
      cli_abort("{.arg {names(named)}} names a column, but {.arg data} is a vector, not a data frame.")
    }
    s <- validate_scores(as.vector(data), "data")
    out <- data.frame(item = seq_along(s), model = "model", score = s)
    return(structure(out, class = c("evaluatellm_eval", "data.frame")))
  }
  if (!is.data.frame(data)) {
    cli_abort("{.arg data} must be a data frame or a vector of scores, not {.cls {class(data)[1]}}.")
  }
  if (!nrow(data)) cli_abort("{.arg data} has no rows.")
  if (is.null(named$score)) {
    cli_abort(c(
      "{.arg score} is required: name the column that holds the scores.",
      i = "Columns: {.val {names(data)}}."
    ))
  }

  nm <- lapply(stats::setNames(names(named), names(named)),
               function(arg) col_name(named[[arg]], arg, data))
  out <- data.frame(
    item  = if (is.null(nm$item)) seq_len(nrow(data)) else label(data[[nm$item]], "item"),
    model = if (is.null(nm$model)) "model" else as.character(label(data[[nm$model]], "model")),
    score = validate_scores(data[[nm$score]], nm$score)
  )
  if (!is.null(nm$cluster)) out$cluster <- label(data[[nm$cluster]], "cluster")
  if (!is.null(nm$sample)) out$sample <- label(data[[nm$sample]], "sample")

  # Each row counts as its own item here, so repeated draws would too
  if (is.null(nm$item) && length(unique(out$sample)) > 1L) {
    cli_warn(c(
      "{.arg sample} was given without {.arg item}, so each of the {nrow(out)} rows counts as a separate question.",
      i = "Name the column that identifies the question in {.arg item}."
    ))
  }
  check_eval(out, nm)
  structure(out, class = c("evaluatellm_eval", "data.frame"))
}

# Factors become text, so that a level no row uses is not a cluster
label <- function(x, arg) {
  if (is.factor(x)) x <- as.character(x)
  if (!is.atomic(x)) cli_abort("The {arg} column must hold plain values, not a {.cls {class(x)[1]}}.")
  x
}

# The name of the column that an unquoted or quoted argument refers to
col_name <- function(sub, arg, data) {
  nm <- if (is.character(sub)) sub else paste(deparse(sub), collapse = " ")
  if (!nm %in% names(data)) {
    cli_abort(c(
      "{.arg {arg}}: there is no column {.val {nm}} in {.arg data}.",
      i = "Columns: {.val {names(data)}}."
    ))
  }
  nm
}

# Stop on labels that would silently drop rows or merge different questions.
# `nm` holds the user's own column names, for the messages.
check_eval <- function(x, nm = list()) {
  lost <- setdiff(c("item", "model", "score"), names(x))
  if (length(lost)) {
    cli_abort("{.arg data} has lost its {.val {lost}} column{?s}. Run {.fn as_eval} on the original data frame again.")
  }
  if (!nrow(x)) cli_abort("{.arg data} has no rows.")
  validate_scores(x$score)

  for (arg in intersect(c("item", "model", "cluster", "sample"), names(x))) {
    n_miss <- sum(is.na(x[[arg]]))
    if (n_miss > 0L) {
      cli_abort(c(
        "The {arg} column {.val {nm[[arg]] %||% arg}} has {n_miss} missing value{?s}.",
        i = if (arg == "cluster") {
          "Give a question that stands alone a cluster of its own, such as its item id. If its cluster is unknown, leave it out."
        } else {
          "Fill them in, or leave those rows out."
        }
      ))
    }
  }

  item <- as.character(x$item)
  if (!is.null(x$cluster)) {
    cl <- as.character(x$cluster)
    split_ids <- unique(item[cl != cl[match(item, item)]])
    if (length(split_ids) > 0L) {
      show <- utils::head(split_ids, 3)
      both <- paste0("(", nm$cluster %||% "cluster", ", ", nm$item %||% "item", ")")
      cli_abort(c(
        "{length(split_ids)} item id{?s} appear{?s/} in more than one cluster, such as {.val {show}}.",
        x = "Different questions would be merged into one. This happens when questions are numbered afresh in each cluster.",
        i = "Make the ids unique first, for example with {.code paste{both}}."
      ))
    }
  }
  if (!is.null(x$sample)) {
    twice <- sum(duplicated(data.frame(item, x$model, x$sample)))
    if (twice > 0L) {
      cli_abort(c(
        "{twice} row{?s} repeat{?s/} an item, model and sample that already appeared.",
        i = "Either the same responses are in the data twice, or different questions share an id."
      ))
    }
  }
  x
}

# The rows of one model
one_model <- function(x, model = NULL, arg = "model") {
  models <- unique(x$model)
  if (length(model) > 1L) cli_abort("{.arg {arg}} must name one model, not {length(model)}.")
  if (is.null(model)) {
    if (length(models) > 1L) {
      cli_abort(c(
        "{.arg data} holds {length(models)} models, so say which one in {.arg {arg}}.",
        i = "Models: {.val {models}}."
      ))
    }
    model <- models[1L]
  }
  if (!model %in% models) {
    cli_abort(c(
      "{.arg {arg}}: model {.val {model}} not found.",
      i = "Models: {.val {models}}.",
      # The placeholder as_eval() uses when no model column was named
      i = if (identical(models, "model")) {
        "To name the column that holds the models, use {.code as_eval(data, model = <column>)} first."
      }
    ))
  }
  x[x$model == model, , drop = FALSE]
}

# The two models of a comparison. One can be left out when there are two.
two_models <- function(models, model_a, model_b) {
  if (is.null(model_a) || is.null(model_b)) {
    if (length(models) != 2L) {
      cli_abort(c(
        "Name the two models in {.arg model_a} and {.arg model_b}: the data hold {length(models)}.",
        i = "Models: {.val {models}}."
      ))
    }
    if (is.null(model_a) && is.null(model_b)) return(as.list(models))
    given <- model_a %||% model_b
    other <- setdiff(models, given)
    if (length(other) != 1L) one_model(data.frame(model = models), given)
    model_a <- model_a %||% other
    model_b <- model_b %||% other
  }
  if (identical(model_a, model_b)) {
    cli_abort("{.arg model_a} and {.arg model_b} must be different models.")
  }
  list(model_a, model_b)
}

# One row for each question: the mean of its responses, and its cluster
item_level <- function(d) {
  key <- as.character(d$item)
  first <- which(!duplicated(key))
  id <- match(key, key[first])
  k <- tabulate(id)
  list(
    item      = key[first],
    score     = if (all(k == 1L)) d$score else as.numeric(rowsum(d$score, id)) / k,
    cluster   = d$cluster[first],
    k         = k,
    pass_fail = is_pass_fail(d$score)
  )
}

# The questions that two models share, matched, with a warning about the rest
shared_items <- function(a, b, least, hint = NULL) {
  common <- intersect(a$item, b$item)
  if (length(common) < least) {
    cli_abort(c(
      "Found {length(common)} question{?s} answered by both models, and at least {least} are needed.",
      i = hint
    ))
  }
  dropped <- length(union(a$item, b$item)) - length(common)
  if (dropped > 0L) {
    cli_warn("Left out {dropped} question{?s} that only one of the models answered.")
  }
  ia <- match(common, a$item)
  list(a = a$score[ia], b = b$score[match(common, b$item)], cluster = a$cluster[ia])
}

#' @export
print.evaluatellm_eval <- function(x, ...) {
  n_item  <- length(unique(x$item))
  models <- unique(x$model)
  cat("<evaluatellm_eval>\n")
  cat("  rows      ", nrow(x), "\n", sep = "")
  cat("  questions ", n_item, "\n", sep = "")
  cat("  models    ", length(models), " (", paste(utils::head(models, 4), collapse = ", "),
      if (length(models) > 4) ", ...", ")\n", sep = "")
  if (!is.null(x$cluster)) {
    cat("  clusters  ", length(unique(x$cluster)), "\n", sep = "")
  }
  k <- nrow(x) / (n_item * length(models))
  if (k > 1) cat("  responses to each question ", format(round(k, 1)), "\n", sep = "")
  invisible(x)
}
