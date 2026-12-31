# Task: Implementation

## Purpose

Write the `.adb` bodies that realize the LLRs behind the specs, so that the
tests written by `test-generation` pass — without touching those tests.

## Inputs

- `workflow/<feature>/implementation.md` — the blueprint; follow it.
- `workflow/<feature>/notes.md` — hand-over notes.
- The feature's LLR statements (`requirements/llr/*.yaml`).
- The `.ads` specs (do not change their interface) and the tests to satisfy.
- The tech spec `docs/tech-specs/<slug>.md`.
- `AGENTS.md` § CONVENTIONS, § ANTI-PATTERNS; the coding
  style `existing/CODING_STYLE.md` when available.

## Outputs

- `.adb` bodies under `libs/*/src/` (flat, dash-encoded), Result pattern
  (`Aclida.Results`) — no exceptions for control flow; `Aclida.UTF_8.UTF_8_String`
  in anything public, plain `String` only for local conversion inside bodies
  (ADR-0045: no `String_Type`, no `Ada.Strings.Unbounded` in public specs).
- A compile-time check that is the evidence of a `static_check` LLR statement
  carries `--@covers <id>` on the line directly above the pragma.
- `workflow/<feature>/notes.md` updated: addressed entries removed; anything
  the `prove` or `validate` task needs added; whether string handling changed.

## Procedure

1. **Impl-lock.** `.ai/.impl-lock` exists for the whole task — tests are
   read-only while it does. The orchestrator creates it before dispatch and
   removes it after, **always, also on failure** (a dangling lock blocks the
   next test-generation run).
2. Implement each LLR statement in the package its `implemented_by` names.
3. Build and run the suite; iterate on the bodies until green. If a test looks
   wrong, stop and escalate — never edit it.
4. **String representation** (`AGENTS.md`): one UTF-8 representation (ADR-0045); no backend run.
5. Run the code trace gate.

## Oracle

```bash
gmake test

gmake trace-check-code
```

**Done when `gmake test` reports 0 failures and 0 errors,
and `gmake trace-check-code` is clean.**

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if an LLR cannot
be implemented as written (an LLR/HLR gap, not something to code around), if a
test contradicts its requirement, or if the `.ads` interface cannot be honored
(return to `ads`).

## Paseo dispatch

- **Profile:** `codeur-pi`; `codeur-omp` as the fallback for fine-grained edit
  trouble.
- **Workspace:** the feature worktree workspace.
- **Agent:** `title: "[implementation] <feature>"`, `notifyOnFinish: true`; the
  prompt names the feature slug, the `.ads` and test files and this spec.
- **Impl-lock:** the orchestrator runs `touch .ai/.impl-lock` in the feature
  workspace before dispatch and `rm -f .ai/.impl-lock` after the agent
  finishes — always, also when it fails or is cancelled.
- **DO NOT:** edit `libs/*/tests/src/**` (if a test looks wrong, stop and
  report); edit `requirements/**`, docs, ADRs or the roadmap; change a `.ads`
  interface; add dependencies; use `gprbuild` directly; write
  `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and
  reads the raw output; it never
  trusts the agent's word.
