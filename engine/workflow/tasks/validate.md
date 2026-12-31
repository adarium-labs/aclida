# Task: Validate

## Purpose

Run the whole verification pipeline on the feature worktree and report. You
validate; you do not fix. The outcome feeds the human's merge decision.

## Inputs

- `workflow/<feature>/plan.md` and `notes.md` (whether string handling changed,
  whether `prove` ran).
- The feature worktree as the earlier tasks left it.

## Outputs

- `meta.status: implemented` on the feature's HLR and LLR statements (they were
  `approved` while the feature was in flight) — the one requirements edit this
  task makes, so that the report reflects the delivered state.
- A results table in `workflow/<feature>/notes.md`: step → pass/fail → key
  output lines; from the trace and the report, every gap (untested statement,
  untagged routine, unresolved `implemented_by`) as a finding.
- The verification report under `reports/report/` (`gmake report`).

## Procedure

1. Set `meta.status: implemented` on the feature's statements; check with
   `gmake validate-reqs`.
2. Run the oracle steps in order and capture each output.
3. **UTF-8 string gate** (`AGENTS.md` § String representation): when string
   handling changed, also run `gmake test` and the end-to-end scenarios with
   `gmake e2e`. There is no backend matrix since ADR-0045.
4. Record the table and the findings. Do not fix anything: the orchestrator
   decides the remediation path (usually back to `ads` or `implementation`).

## Oracle

```bash
gmake format && git diff --exit-code   # formatting leaves the tree clean
gmake build
gmake test
gmake e2e
gmake trace-check
gmake report
```

**Done when every step is green.**

**Human gate:** the merge decision rests with the human, after `review`.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if a failure has
no obvious owner task, or if the report shows an open item a human must accept
(a waiver, a `review`-verified statement).

## Paseo dispatch

- **Profile:** `codeur-pi`; `codeur-omp` as the fallback for fine-grained edit
  trouble.
- **Workspace:** the feature worktree workspace.
- **Agent:** `title: "[validate] <feature>"`, `notifyOnFinish: true`; the prompt
  names the feature slug, whether string handling changed, and this spec.
- **Heavy runs:** through the runner packet, `engine/workflow/runner.md`. A `closing` gate expands as
  `AGENTS.md` § Remote hosts says (`build-all-crates` included, `prove` cold).
- **DO NOT:** fix code, tests, docs or formatting drift — report only; remove
  `.ai/.impl-lock` or `.ai/.dev-state.json` (orchestrator cleanup); write
  `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word.
