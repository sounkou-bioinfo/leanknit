#' leanknit: a knitr engine for Lean 4 proof chunks
#'
#' `leanknit` registers a `lean` language engine with knitr. A `lean` chunk is
#' appended to a per-document session buffer, compiled against a configured
#' `lake` project with `lake env lean`, and its output (including the result of
#' `#print axioms`) is captured into the rendered document. A failing Lean
#' check fails the render, so a generated document cannot claim a proof that
#' does not check.
#'
#' Configuration via options:
#' - `leanknit.project`: path to the lake project (default `"proofs"`).
#' - `leanknit.lake`: path to the `lake` binary (default: search `PATH`, then
#'   `~/.elan/bin/lake`).
#'
#' Chunk options understood by the engine: `eval`, `error`, `session`,
#' `timeout` (milliseconds), and `axioms` (one or more theorem names; each gets
#' a `#print axioms <name>` appended so missing-`sorry` is asserted in-document).
#'
#' @keywords internal
"_PACKAGE"

# Internal mutable state, in the duckknit style: environment objects living in
# the namespace; their *contents* are mutated, the bindings themselves are not.
.state <- new.env(parent = emptyenv())
.sessions <- new.env(parent = emptyenv())

`%||%` <- function(x, y) if (is.null(x)) y else x

.onLoad <- function(libname, pkgname) {
  .state$counter <- 0L
  .state$last_session <- NULL
  .state$built <- new.env(parent = emptyenv())
  if (requireNamespace("knitr", quietly = TRUE)) {
    knitr::knit_engines$set(lean = eng_lean)
  }
}
