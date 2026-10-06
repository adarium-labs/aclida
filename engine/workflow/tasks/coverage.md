# Task: Coverage (gnatcov stmt+mcdc)

## Purpose

Close the structural-coverage gaps the feature leaves in the units it touched:
add or extend AUnit tests until gnatcov reports no non-exempted violation at
`stmt+mcdc` in the feature's source files. Optional in the chain: the plan says
whether the feature needs it.

An uncovered line is a line no requirement demonstrably exercises, so this is
requirements work: every routine added here verifies an LLR statement, with its
expected values transcribed from the requirement, never from the code.

## Inputs

- `workflow/<feature>/notes.md` and `.ai/.dev-state.json` — the feature's
  `.adb`/`.ads` files (their base names are the gate's scope) and its LLR ids.
- The per-file XML of the last run: `reports/coverage/xml/<file>.xml` (each
  `<message kind="violation">` names the line and the obligation: statement
  not executed, decision outcome never exercised, condition without an
  independent-influence pair).
- The crate's existing tests under `libs/<crate>/tests/src/` — extend these.
- `engine/requirements/docs/README.md` — the `--@covers` tagging rules.

## Outputs

- New or extended routines under `libs/<crate>/tests/src/` that exercise the
  uncovered statements and both outcomes of each decision (MC/DC: each
  condition shown to flip the outcome on its own), each routine tagged
  `--@covers <llr id>` as the first line of its body.

## Procedure

1. Run the oracle with `COVERAGE_FILES` set to the feature's source base names;
   each reported file has its violations itemized in its XML.
2. For each violation, find the LLR statement that governs the code and add or
   extend the routine for that statement (new inputs, boundary values, error
   paths, the missing decision outcome or condition pair).
3. If no LLR governs the code, that is the finding — escalate instead of
   writing a routine that tests the code against itself.
4. Re-run until the oracle passes.

`COVERAGE_CRATES` (Makefile) lists the crates `gmake all-coverage` measures; a
file outside them cannot be gated.

## Oracle

```bash
gmake all-coverage
gmake check-coverage COVERAGE_FILES="<the feature's .adb/.ads base names>"
gmake trace-check
```

**Done when all three exit 0** — the suites pass under instrumentation, no
non-exempted violation remains in the feature's files, every new routine
traces to an LLR.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop, rather than
writing a contrived routine purely to touch a line, if:

- the line is genuinely unreachable (defensive or impossible code — a human
  decides whether to restructure it, exempt it with a written justification, or
  accept it);
- no LLR statement governs the uncovered code, so covering it would mean
  transcribing the expectation from the code itself;
- a file of the feature is not measured (its crate is outside
  `COVERAGE_CRATES`).

## Paseo dispatch

- **Profile:** `codeur-pi`; `codeur-omp` as the fallback for fine-grained edit
  trouble.
- **Workspace:** the feature worktree workspace.
- **Agent:** `title: "[coverage] <feature>"`, `notifyOnFinish: true`; the
  prompt names the feature slug, the `COVERAGE_FILES` list, the LLR ids and
  this spec.
- **DO NOT:** edit anything outside `libs/*/tests/src/**` (no library source,
  no `requirements/**`, no Makefile or `COVERAGE_CRATES` change); add coverage
  exemptions or `--@covers none` to dodge a gap; weaken or delete an existing
  assertion; write `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it also reads the diff to confirm every new expectation comes from an
  LLR statement. It never trusts the agent's word.
