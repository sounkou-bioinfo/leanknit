# Session management. A leanknit session is an accumulating buffer of Lean code
# plus the output of the last successful compile (used to show per-chunk deltas).
# Unlike duckknit, there is no live process: Lean "state" is just definitions,
# so accumulating source and recompiling is deterministic and dependency-free.

new_session <- function(name) {
  s <- new.env(parent = emptyenv())
  s$name <- name
  s$code <- character()
  s$prev_out <- ""
  s
}

next_session_name <- function() {
  .state$counter <- (.state$counter %||% 0L) + 1L
  paste0("session-", .state$counter)
}

resolve_session <- function(session) {
  if (!is.null(session)) {
    return(session)
  }
  if (!is.null(.state$last_session)) {
    return(.state$last_session)
  }
  next_session_name()
}

#' Start (or reset) a leanknit session
#'
#' @param name Session name.
#' @return The session environment, invisibly.
#' @export
leanknit_start_session <- function(name) {
  s <- new_session(name)
  .sessions[[name]] <- s
  invisible(s)
}

#' Get a leanknit session, creating it if absent
#'
#' @param name Session name.
#' @return The session environment, invisibly.
#' @export
leanknit_get_session <- function(name) {
  if (name %in% ls(.sessions)) {
    return(invisible(.sessions[[name]]))
  }
  leanknit_start_session(name)
}

#' List active leanknit sessions
#'
#' @return A data frame of session names, accumulated chunk counts, and which
#'   session is active.
#' @export
leanknit_list_sessions <- function() {
  names <- ls(.sessions)
  if (length(names) == 0L) {
    return(data.frame(
      session = character(), chunks = integer(), active = logical(),
      stringsAsFactors = FALSE
    ))
  }
  data.frame(
    session = names,
    chunks = vapply(names, function(nm) length(.sessions[[nm]]$code), integer(1)),
    active = names == (.state$last_session %||% ""),
    stringsAsFactors = FALSE
  )
}
