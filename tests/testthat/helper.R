# Five clusters of 1, 2, 3, 4 and 6 questions, and two models
uneven <- data.frame(
  q = rep(1:16, 2), cl = rep(rep(1:5, c(1, 2, 3, 4, 6)), 2), m = rep(c("a", "b"), each = 16),
  s = c(1, 0, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0,
        0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 0, 0)
)
pair <- function(s, n = length(s) / 2, cl = NULL) {
  d <- data.frame(q = rep(seq_len(n), 2), m = rep(c("a", "b"), each = n), s = s)
  if (is.null(cl)) return(as_eval(d, score = s, item = q, model = m))
  d$cl <- rep(cl, 2)
  as_eval(d, score = s, item = q, model = m, cluster = cl)
}
quiet <- suppressWarnings
holds <- function(r, truth) r$conf_low <= truth && r$conf_high >= truth
