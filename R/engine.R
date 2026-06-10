# The knitr engine and the Lean invocation it drives.

# Assemble a compilable Lean source from a list of chunk strings. Lean requires
# all `import` statements before any other command, so we hoist (and de-dup)
# import lines to the top while preserving the order of everything else.
assemble_source <- function(parts) {
  txt <- paste(parts, collapse = "\n")
  lines <- strsplit(txt, "\n", fixed = TRUE)[[1]]
  is_import <- grepl("^[[:space:]]*import[[:space:]]", lines)
  imports <- unique(lines[is_import])
  rest <- lines[!is_import]
  paste(c(imports, rest), collapse = "\n")
}

# Output for the current chunk = the suffix of the full compile output that was
# not already produced by the previous (successful) compile of this session.
# Lean emits messages in source order and we only ever append, so the previous
# output is a stable prefix.
delta_output <- function(prev, full) {
  if (is.null(prev) || !nzchar(prev)) {
    return(full)
  }
  if (startsWith(full, prev)) {
    return(sub("^\n+", "", substring(full, nchar(prev) + 1L)))
  }
  full
}

#' Compile a Lean source string against a lake project
#'
#' Writes `code` to a temporary `.lean` file inside `project` (so `import`
#' resolves) and runs `lake env lean` on it.
#'
#' @param project Path to the lake project.
#' @param code Lean source as a single string.
#' @param timeout Timeout in milliseconds.
#' @return A list with `stdout`, `stderr`, and integer `status`.
#' @export
leanknit_exec <- function(project, code, timeout = 120000L) {
  ensure_built(project)
  f <- tempfile(pattern = "leanknit_", tmpdir = project, fileext = ".lean")
  on.exit(unlink(f), add = TRUE)
  writeLines(code, f)
  lake <- find_lake()
  res <- processx::run(
    lake, c("env", "lean", basename(f)),
    wd = project, error_on_status = FALSE, timeout = timeout / 1000
  )
  # Diagnostics reference the temp file; replace its name with a stable label.
  # (Line numbers are relative to the assembled session buffer, not the chunk.)
  stdout <- gsub(basename(f), "<lean>", res$stdout, fixed = TRUE)
  list(stdout = stdout, stderr = res$stderr, status = res$status)
}

#' The `lean` knitr engine
#'
#' Registered as `knitr::knit_engines$get("lean")` on package load. Not normally
#' called directly.
#'
#' @param options A knitr chunk options list.
#' @return Rendered chunk output (from [knitr::engine_output()]).
#' @export
eng_lean <- function(options) {
  if (!isTRUE(options$eval)) {
    return(knitr::engine_output(options, code = options$code, out = ""))
  }
  if (!leanknit_available()) {
    return(knitr::engine_output(
      options, options$code,
      "## leanknit: lake not found; chunk not evaluated."
    ))
  }

  project <- lean_project()
  timeout <- options$timeout %||% 120000L
  session_name <- resolve_session(options$session)
  session <- leanknit_get_session(session_name)
  .state$last_session <- session_name

  chunk_code <- paste(options$code, collapse = "\n")

  # Optional `#print axioms` assertions for the named theorems.
  extra <- character()
  if (!is.null(options$axioms)) {
    ax <- unlist(strsplit(as.character(options$axioms), "[,[:space:]]+"))
    ax <- ax[nzchar(ax)]
    if (length(ax)) extra <- paste0("#print axioms ", ax)
  }

  is_error_chunk <- isTRUE(options$error)
  trial <- c(session$code, chunk_code, extra)
  res <- leanknit_exec(project, assemble_source(trial), timeout)
  out <- delta_output(session$prev_out, res$stdout)

  if (res$status != 0L && !is_error_chunk) {
    stop(
      "leanknit: Lean check failed in chunk '",
      options$label %||% "<unlabelled>", "':\n", res$stdout,
      call. = FALSE
    )
  }

  # Persist only clean, non-error chunks so error demos do not poison later
  # chunks in the same session.
  if (res$status == 0L && !is_error_chunk) {
    session$code <- trial
    session$prev_out <- res$stdout
  }

  knitr::engine_output(options, code = c(options$code, extra), out = out)
}
