# Remediation packet W2-RJ2 — exact blocking classification, docgen "fatal", IR text (Q14 / A14)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rj`,
branch `track2/w2-rj-validation-fatal`, on top of `141e20d` (W2-RJ). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR may be edited (A8) through `engine/workflow/tasks/llr.md` / `hlr.md`, each
change with a `meta.decision` citing Track 2 A14.

## GOAL

Validation stops on a framework-classified blocking failure ONLY when the failing rule's
outcome actually depended on a value that could not be converted; docgen understands the
new `fatal` severity; every text that lists rule severities includes it.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RJ-report.md`; findings + decision in
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q14, A14):
- RRJ-F1: `Rule_References_Unusable_Argument` (`libs/cli/src/aclida-cli-commands-root_command.adb`
  ~3495) is structural — any conversion-failed handle among the rule's members / described
  nodes stops validation, including a short-circuited branch
  (`Always or else Value_Comparison (Bad)`) and a presence-only relationship that merely
  names the option → false stops.
- RRJ-F2: the IR serializer emits `severity: "fatal"`
  (`libs/cli/src/aclida-cli-command-serialization.adb` ~1417-1420) but docgen accepts only
  "warning" / "error" (`libs/docgen/src/aclida_docgen-json_reader.adb` ~1135).
- RRJ-F3: `requirements/llr/llr_21_command_ir_json_dump.yaml` (REQ-IRJSON-021 "severity —
  always: error | warning"), ADR-0033 §9 (`docs/adr/0033*`), `llr_9_val.16` (only
  `As_Warning`) do not list `fatal` / `As_Fatal`.

## SPEC (human A14: option A)

1. Exact classification: condition evaluation gains a third outcome for a value-dependent
   leaf that reads an argument whose conversion failed ("unknown"); combinators propagate it
   with short-circuit semantics (a branch not evaluated contributes nothing; `or else` with a
   True left side is True, etc. — define and document the truth table); presence-only leaves
   never read the value. A rule failure is framework-blocking iff its evaluated outcome was
   "unknown" on the failing path. Remove the structural `Rule_References_Unusable_Argument`
   test. Keep declared `Fatal` as is.
2. docgen: the model / JSON reader / renderers accept and render `fatal` (no unknown-value
   warning), with docgen tests (`libs/docgen/tests`).
3. Text: amend REQ-IRJSON-021 (llr_21), ADR-0033 §9 and `llr_9_val.16` to list fatal /
   `As_Fatal`; keep HLR / llr_9_val.17 consistent with the exact rule.
4. Tests FIRST (fail on `141e20d`, then pass): `Always or else Value_Comparison (Bad)` with a
   later failing error rule → no stop, both reported; a presence-only `Requires` naming a
   conversion-failed option → no stop; a value comparison that actually reads the failed
   value and fails → stop; docgen reads a dump with `"fatal"` without warnings.

## GATE (tails into `workflow/track2-review-campaign/W2-RJ-report.md`, section "## W2-RJ2")

1. `cd libs/cli && alr build` — zero compiler messages; `cd libs/docgen && alr build`.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures; docgen
   test suite — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (incl. `libs/docgen/tests/e2e`).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rj-validation-fatal` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change declared-`Fatal` semantics, collect-by-default, warnings; touch hooks, help,
  `Run_Core`, prerequisites.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or anything outside the
  repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, masking
  exception handlers, `Ada.Text_IO`. Delete, skip or weaken a test.
