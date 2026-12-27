#' @keywords internal
"_PACKAGE"

# cli's cli_abort() and cli_warn() call rlang, which cli only suggests
#' @importFrom cli cli_abort cli_warn
#' @importFrom rlang abort
#' @importFrom stats sd var qt qnorm pt pnorm pchisq cor cov p.adjust glm
#'   binomial coef vcov quantile
#' @importFrom graphics abline axis par points segments
#' @importFrom grDevices grey
NULL
