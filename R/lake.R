# Locating and driving the Lean build tool (lake).

#' Locate the `lake` binary
#'
#' Resolution order: the `leanknit.lake` option, then `lake` on `PATH`, then the
#' default elan install location `~/.elan/bin/lake`.
#'
#' @return Absolute path to `lake`.
#' @export
find_lake <- function() {
  path <- getOption("leanknit.lake", default = NULL)
  if (!is.null(path)) {
    if (!file.exists(path)) {
      stop("lake binary not found at: ", path, call. = FALSE)
    }
    return(path)
  }
  p <- Sys.which("lake")
  if (nzchar(p)) {
    return(unname(p))
  }
  cand <- path.expand("~/.elan/bin/lake")
  if (file.exists(cand)) {
    return(cand)
  }
  stop(
    "lake (the Lean build tool) was not found. Install elan/Lean, or set ",
    "options(leanknit.lake = '/path/to/lake').",
    call. = FALSE
  )
}

#' Is a usable Lean toolchain available?
#'
#' @return `TRUE` if [find_lake()] succeeds, otherwise `FALSE`.
#' @export
leanknit_available <- function() {
  tryCatch({
    find_lake()
    TRUE
  }, error = function(e) FALSE)
}

# Resolve the configured lake project to an absolute path.
lean_project <- function() {
  proj <- getOption("leanknit.project", default = "proofs")
  normalizePath(proj, mustWork = TRUE)
}

# Build the lake project once per session so `import` resolves to .olean files.
# `lake env lean` does not build dependencies itself, so we must.
ensure_built <- function(project) {
  key <- project
  if (isTRUE(.state$built[[key]])) {
    return(invisible())
  }
  lake <- find_lake()
  processx::run(
    lake, "build",
    wd = project, error_on_status = FALSE, timeout = 600
  )
  .state$built[[key]] <- TRUE
  invisible()
}
