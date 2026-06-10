# Unit tests for leanknit. The pure helpers are tested unconditionally; the
# Lean-running tests are guarded by leanknit_available() so the suite passes on
# machines without a Lean toolchain (e.g. Windows CI).

# --- import hoisting -------------------------------------------------------

assemble <- leanknit:::assemble_source
src <- assemble(list(
  "def a := 1",
  "import Foo.Bar",
  "def b := 2",
  "import Foo.Bar"
))
lines <- strsplit(src, "\n", fixed = TRUE)[[1]]
# the single (de-duplicated) import is hoisted to the top
expect_equal(lines[1], "import Foo.Bar")
expect_equal(sum(grepl("^import", lines)), 1L)
expect_true(all(c("def a := 1", "def b := 2") %in% lines))

# --- per-chunk output delta ------------------------------------------------

delta <- leanknit:::delta_output
expect_equal(delta("", "5\n7"), "5\n7")
expect_equal(delta("5", "5\n7"), "7")
expect_equal(delta("5\n", "5\n7"), "7")
# unrelated previous output falls back to the full output
expect_equal(delta("zzz", "5\n7"), "5\n7")

# --- sessions --------------------------------------------------------------

leanknit:::leanknit_start_session("unit-A")
s <- leanknit:::leanknit_get_session("unit-A")
expect_equal(s$name, "unit-A")
expect_equal(length(s$code), 0L)
tbl <- leanknit_list_sessions()
expect_true("unit-A" %in% tbl$session)

# resolve_session: explicit name wins
expect_equal(leanknit:::resolve_session("explicit"), "explicit")

# --- lake discovery --------------------------------------------------------

expect_true(is.logical(leanknit_available()))

old <- options(leanknit.lake = "/definitely/not/here/lake")
expect_error(leanknit:::find_lake(), "not found")
options(old)

# --- engine: eval = FALSE just echoes --------------------------------------

opts <- knitr::opts_chunk$merge(list(
  engine = "lean", eval = FALSE,
  code = "theorem t : True := trivial", label = "x"
))
out <- eng_lean(opts)
expect_true(is.character(out))
expect_true(any(grepl("theorem t", out)))

# --- engine: real Lean run (only if a toolchain is present) ----------------

if (leanknit_available()) {
  proj <- leanknit_example_project()
  options(leanknit.project = proj)

  res <- leanknit_exec(proj, "#eval (1 + 1 : Nat)\n")
  expect_equal(res$status, 0L)
  expect_true(grepl("2", res$stdout))

  # the bundled theorem is real and axiom-free
  res2 <- leanknit_exec(proj, "import LeanknitDemo\n#print axioms LeanknitDemo.one_add_one\n")
  expect_equal(res2$status, 0L)
  expect_true(grepl("does not depend on any axioms|\\[\\]", res2$stdout))
}
