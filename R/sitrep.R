#' Report the leanknit / Lean toolchain situation
#'
#' Prints the resolved `lake` path and version, the configured project, and any
#' active sessions. Useful in a document setup chunk to confirm the engine can
#' run before relying on it.
#'
#' @return A list with `lake`, `version`, `project`, and `sessions`, invisibly.
#' @export
lean_sitrep <- function() {
  cat("leanknit situation report\n")
  cat("=========================\n\n")

  found <- leanknit_available()
  if (!found) {
    cat("lake: NOT FOUND\n")
    cat("  Install elan/Lean, or set options(leanknit.lake = '/path/to/lake').\n")
    return(invisible(list(lake = NA, version = NA, project = NA, sessions = character())))
  }

  lake <- find_lake()
  version <- tryCatch(
    trimws(processx::run(lake, "--version", error_on_status = FALSE)$stdout),
    error = function(e) NA_character_
  )
  project <- tryCatch(lean_project(), error = function(e) NA_character_)

  cat("lake\n")
  cat("  Path:   ", lake, "\n")
  cat("  Version:", version, "\n")
  cat("  Project:", project, "\n")

  names <- ls(.sessions)
  cat("\nSessions:", length(names), "\n")
  for (nm in names) {
    marker <- if (identical(nm, .state$last_session)) " *" else ""
    cat("  -", nm, paste0("(", length(.sessions[[nm]]$code), " chunks)"), marker, "\n")
  }

  invisible(list(lake = lake, version = version, project = project, sessions = names))
}
