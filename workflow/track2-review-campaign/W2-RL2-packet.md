# Remediation packet W2-RL2 — opaque owning help-document handle, exception-safe free, docs (Q22 / A22)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rl`,
branch `track2/w2-rl-legacy-help`, on top of `fab9c42` (W2-RL). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR / docs may be edited (A8), each requirement change with a `meta.decision`
citing Track 2 A22. Breaking public API changes are free pre-release (update the
`docs/features.md` migration note).

## CONTEXT

`workflow/track2-review-campaign/W2-RL-report.md` and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q20 / A20, Q22 / A22).
Measured: `Help_Document` 12,074,016 bytes (standard / wide_wide_string), ~31 MB (vss);
`Help_Section` 754,624 bytes. Users of `Help_Document` / Builder / Renderer: the framework
(`Root_Command`, Help children), the test suite (~10 files), `help_demo` uses only
`Help_Section` (custom section renderer). Applications reach help through
`Root_Command.Generate_Help` and custom section renderers (`Help_Section`).

## SPEC

1. R2 (A22 option A — opaque owning handle): the application-visible document type is a SMALL
   private handle that owns the heap IR. An application can no longer declare, copy, return or
   pass the 12-31 MB record: its full view is reachable only by the framework (Help package
   private part / children bodies) and an internal test-seam child (same convention as
   `Help.Builder.Test_Seam`: explicitly internal, undocumented). Ownership: the builder
   allocates; the handle frees exactly once (choose limited controlled finalization or an
   explicit `Free` + documented ownership; justify, considering SPARK_Mode of the units and
   AoRTE — no double free, no use after free, copying a handle must not alias ownership:
   prefer `limited`). Builder and Renderer keep public entry points that take the handle.
   `Help_Section` stays as is (custom section renderers), but check no public subprogram
   passes it or any larger IR object by copy where a by-reference mode is not guaranteed.
2. R1: the three `Root_Command.Generate_Help` overloads (`root_command.adb` ~2540-2610) are
   factored onto one helper; the IR is released exactly once on every path, normal and
   exceptional (build, `I18n.Activate`, render, an application section renderer that raises);
   the original exception propagates unchanged. With the handle design this may come from
   finalization — then show it. Test FIRST: a section renderer that raises → the exception
   propagates, and an observable seam (e.g. a live-document counter in the internal test seam)
   shows no live document left; a normal call leaves no live document.
3. The 8 MiB stack probe keeps passing on every backend; add a probe that drives the public
   Builder / Renderer handle API in an 8 MiB task (root + subcommand, populated groups).
4. Tests that used the full IR move to the internal test-seam view; no assertion weakened
   (list each migrated file).
5. R3: update or explicitly retire the passages describing deleted units as live:
   `docs/architecture/03-building-blocks.md` (~247, ~410), `docs/adr/0011-...md` (~121, as a
   dated note), `docs/tech-specs/environment-variable-mapping.md` (~40, ~170),
   `docs/tech-specs/help-pipeline-redesign.md` (~64, ~619, ~648 and the rest); grep `docs/`
   for `Help.Formatters`, `Format_Argument`, `Format_Option_Or_Flag`, `Help_Template`,
   `Help_Config`, `Help_Text`, `Generate_Help (Registry` — historical mentions only when
   clearly labelled historical.
6. R4: the `help-builder.ads` header describes the handle-filling operation truthfully.
7. Requirements: amend the help LLR(s) that describe the document type / builder interface
   (`meta.decision` A22); `gmake validate-reqs` / `trace-check` clean.

## GATE (tails into `workflow/track2-review-campaign/W2-RL-report.md`, section "## W2-RL2")

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages; every
   example under `libs/cli/examples/` and every other library crate builds.
2. `libs/cli/tests/scripts/run-all-backends.sh` (all 5 backends) — 0 failures.
3. `tools/run_e2e.sh --all-backends` under `TERM=dumb` (and `TERM=xterm-256color` if any help
   output path changed) — no golden change.
4. `gmake test`, `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow` — 0 errors;
   `.pot --check` up to date (regenerate with `--no-build` as before if needed).
5. `tools/prove.sh cli` — no new unproved check vs `fab9c42`.

Commit on `track2/w2-rl-legacy-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change production help output, the overflow policy, `Is_Overflow`, group order, the custom
  section renderer contract beyond what the handle requires, the capacity defaults.
- Raise any task / runner stack size.
- Merge, rebase, push, touch `main`, `track2/w2-integration`, other branches,
  `config/*_config.*`, lockfiles, or anything outside the repository.
- `pragma Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO` in library code; weaken a
  test without explaining it.
