# Provisioning a Lean toolchain, in the spirit of torch::install_torch().

#' Install the Lean 4 toolchain
#'
#' Downloads and runs the official [elan](https://github.com/leanprover/elan)
#' installer, which provisions `elan`, `lake`, and a Lean toolchain under
#' `~/.elan`. This mirrors the convenience of `torch::install_torch()`: the
#' heavy external toolchain is fetched on demand rather than vendored.
#'
#' After installation `lake` lives at `~/.elan/bin/lake`, which [find_lake()]
#' discovers automatically. To use `lake` from an interactive shell, add
#' `~/.elan/bin` to your `PATH` (the installer can do this for you).
#'
#' @param toolchain Lean toolchain channel or version to install as default,
#'   e.g. `"stable"` (default) or `"leanprover/lean4:v4.30.0"`.
#' @param modify_path If `TRUE`, let the installer modify shell profiles to add
#'   `~/.elan/bin` to `PATH`. Defaults to `FALSE` (non-invasive).
#' @param quiet Suppress installer output.
#' @return The path to the `elan` bin directory, invisibly.
#' @export
install_lean <- function(toolchain = "stable", modify_path = FALSE, quiet = FALSE) {
  if (.Platform$OS.type == "windows") {
    stop(
      "Automatic install is not supported on Windows. Install elan from ",
      "https://github.com/leanprover/elan/releases and ensure lake is on PATH.",
      call. = FALSE
    )
  }

  url <- "https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh"
  script <- tempfile(fileext = ".sh")
  on.exit(unlink(script), add = TRUE)
  utils::download.file(url, script, quiet = quiet, mode = "wb")

  args <- c(script, "-y", "--default-toolchain", toolchain)
  if (!modify_path) {
    args <- c(args, "--no-modify-path")
  }
  res <- processx::run(
    "sh", args,
    echo = !quiet, error_on_status = FALSE
  )
  if (res$status != 0L) {
    stop("elan install failed (status ", res$status, "):\n", res$stderr, call. = FALSE)
  }

  if (!quiet) {
    message("Lean toolchain installed. lake: ", tryCatch(find_lake(), error = function(e) "<not found>"))
  }
  invisible(path.expand("~/.elan/bin"))
}

#' Report the installed Lean version
#'
#' @return The `lean --version` string, or `NA` if Lean is not available.
#' @export
lean_version <- function() {
  if (!leanknit_available()) {
    return(NA_character_)
  }
  lake <- find_lake()
  lean <- file.path(dirname(lake), "lean")
  bin <- if (file.exists(lean)) lean else "lean"
  tryCatch(
    trimws(processx::run(bin, "--version", error_on_status = FALSE)$stdout),
    error = function(e) NA_character_
  )
}

#' A disposable copy of the bundled example lake project
#'
#' Copies the small Lean project shipped under `inst/lean` to a fresh temporary
#' directory and returns its path. Used by the vignette and tests so that build
#' artifacts never land in the installed package. Point `leanknit.project` at the
#' returned path.
#'
#' @return Path to a writable copy of the example project.
#' @export
leanknit_example_project <- function() {
  src <- system.file("lean", package = "leanknit")
  if (!nzchar(src)) {
    stop("bundled example project not found; is leanknit installed?", call. = FALSE)
  }
  dst <- tempfile("leanknit-proj-")
  dir.create(dst)
  file.copy(list.files(src, full.names = TRUE), dst, recursive = TRUE)
  dst
}
