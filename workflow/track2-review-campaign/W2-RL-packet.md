# Remediation packet W2-RL — delete the legacy help surface; help IR never on the caller's stack (Q20 / A20)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rl`,
branch `track2/w2-rl-legacy-help`, created from `track2/w2-integration` at `482a8bd`.
ONE attempt: a gate still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR may be edited (A8), each change with a `meta.decision` citing Track 2 A20.
Breaking public API changes are free pre-release; record them in `docs/features.md`
(migration note: use `Root_Command.Generate_Help` / the Builder + Renderer pipeline).

## CONTEXT

`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q20, A20) and the
W2-INT report (`workflow/track2-review-campaign/W2-INT-report.md`, merge 5 + fix `d842caa`).
Measured by the reviewer (/tmp probes, `ulimit -s 8192`): `Help_Template` / `Help_Config` /
`Help_Document` are 12.07 MB each (standard, wide_wide_string) and 30.98 MB (vss) with the
W2-RC capacities (128 entries, 16 groups); the public legacy `Help.Formatters.Format_Terminal`
raises `Storage_Error` on an 8 MiB stack on all three backends; the production `--help` path is
safe because `Root_Command` heap-allocates the `Help_Document`
(`aclida-cli-commands-root_command.adb` ~2532-2560). `d842caa` raised the AUnit runner task
stack 64 → 512 MiB to hide the legacy overflow in tests.

## SPEC

1. Delete the legacy help surface (A20 reverses the A7 T7 ruling): `Aclida.CLI.Help.Formatters`
   (spec + body), and in `Aclida.CLI.Help` the legacy types and subprograms — `Help_Format`,
   `Help_Template`, `Default_Template`, `Minimal_Template`, `Help_Config`, `Default_Config`,
   `Make_Config`, `Help_Text` and its accessors, `Command_Help_Data`, `Example_Entry` if only
   legacy, the registry-based `Generate_Help` overloads, `Format_Argument`,
   `Format_Option_Or_Flag`, `Format_Flag`, the internal word-wrap helper and anything else
   only they use (the "Legacy Surface" section, ~393-560, and the bodies in `help.adb`
   ~100-563). Keep everything the Builder / Renderer / Layout pipeline and `Root_Command` use;
   let the compiler tell you. Correct the package headers.
2. Every user of the deleted surface moves to the production pipeline or goes: the
   `help_demo` example (`libs/cli/examples/help_demo`, its scenarios, `alire.toml` comments,
   `tests/help_demo.md` e2e scenario) uses the public `Root_Command` help entry points /
   `Run` with `--help` instead (keep the scenarios' intent: widths, styled / plain); legacy
   tests are deleted, NOT rewritten as no-ops — list each deleted test and say which
   production-pipeline test already covers the behavior (or add one if a behavior has none:
   e.g. the W2-RH2 R1 wide-label alignment has its Renderer / Layout counterparts). Grep docs
   (`docs/features.md`, `docs/adr`, tech specs, guides) and requirements (`requirements/`)
   for the deleted names: requirements describing the legacy surface are amended or retired
   with `meta.decision` (A20); `gmake validate-reqs` / `trace-check` must stay clean (no
   `implemented_by` naming a deleted unit, no `--@covers` left dangling).
3. `Build_Help_Document` is heap-safe: no public subprogram returns a `Help_Document` (or any
   other help IR object of that size) by value onto the caller's stack. Choose and justify the
   smallest design, e.g. the builder fills a caller-provided `in out` heap object / returns an
   access to a heap object owned by the caller (with its deallocation story), or the builder
   leaves the public surface (only `Root_Command` uses it). Same review for `Help.Renderer.Render`
   and `Help.Builder.Test_Seam` parameters (by-reference is fine; by-copy of a 12 MB record is
   not). `Root_Command` keeps heap allocation and must not copy the document onto the stack.
4. Stack regression probes: a test or e2e scenario that runs the production `--help` path
   (root and a subcommand, with categories so groups / entries are populated) in a process
   whose main stack is limited to 8 MiB (`ulimit -s 8192` in the e2e harness, or a task with
   `Storage_Size => 8 * 1024 * 1024` in the AUnit suite running the full `Run (Root, Argv)`
   path), executed on EVERY backend by `run-all-backends.sh` / `run_e2e.sh --all-backends`.
5. Revert `d842caa`'s runner stack bump to the previous 64 MiB if the suite passes on every
   backend; if not, report which test needs more and why (no silent bump).

## GATE (results into `workflow/track2-review-campaign/W2-RL-report.md`)

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages; every other
   library crate and every example under `libs/cli/examples/` builds (grep for users first).
2. `libs/cli/tests/scripts/run-all-backends.sh` (all 5 backends) — 0 failures.
3. `tools/run_e2e.sh --all-backends` under `TERM=dumb` and `TERM=xterm-256color` (golden
   changes only for the `help_demo` rewrite — list each).
4. `gmake test` (all suites), `gmake validate-reqs`, `gmake trace-check`,
   `gmake check-workflow` — 0 errors; `tools/i18n_extract/scripts/regen_pot.sh --no-build`
   (extractor from a sibling worktree, as W2-INT did) then `--check` if msgids disappear.
5. `tools/prove.sh cli` before / after if the touched units are proof targets — no new
   unproved check.

Commit on `track2/w2-rl-legacy-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the production help output (e2e goldens other than `help_demo`, Builder / Renderer
  behavior, the overflow policy, `Is_Overflow`, group order, the W2-RH / RH2 fixes in the
  production pipeline).
- Reduce the capacity defaults (A20 did not choose option C); touch `config/*_config.*`,
  lockfiles, or anything outside the repository.
- Merge, rebase, push, touch `main`, `track2/w2-integration` or other branches.
- `pragma Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO` in library code; weaken a
  test without explaining it.
