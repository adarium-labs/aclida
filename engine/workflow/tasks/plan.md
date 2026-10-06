# Task: Plan

## Purpose

Turn the LLRs and the approved tech spec into a concrete blueprint for the
`ads`, `test-generation`, `example` and `implementation` tasks: which files,
which declarations, which tests, in which order.

## Inputs

- `workflow/<feature>/notes.md` — hand-over notes (tech spec path, statements
  added).
- The feature's LLR statements (`requirements/llr/*.yaml`).
- The approved tech spec `docs/tech-specs/<slug>.md`.
- Existing `libs/*/src/` specs and `libs/*/tests/src/` suites near the change.

## Outputs

- `workflow/<feature>/implementation.md`, covering:
  - the `.ads` files to create or change, with the public declarations each
    carries and the LLR ids they realize (`implemented_by`);
  - the test plan: for every `test`-verified LLR statement, the suite and the
    routine(s) that will cite it with `--@covers <id>`, including error paths
    and backend-sensitive string cases;
  - the examples to add or update under `libs/cli/examples/`;
  - the `.adb` work, and whether string handling changes (it decides the
    backend-portability gate of `implementation` and `validate`);
  - whether the `prove` task is in the chain.
- `workflow/<feature>/notes.md` updated (entries now captured by the plan
  removed).

## Procedure

1. Read the notes, the LLRs and the tech spec.
2. Map every LLR statement to its declaration, its test and its body.
3. Write `workflow/<feature>/implementation.md`.
4. Tidy `workflow/<feature>/notes.md`.

## Oracle

```bash
[ -s workflow/<feature>/implementation.md ]
```

**Done when the plan file exists and is non-empty.**

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if an LLR cannot
be realized as written (infeasible, or contradicts another requirement — an
LLR/HLR gap, not something to plan around), or if the plan needs a design change
the tech spec does not make (return to the `architecture` task).

## Paseo dispatch

- **Profile:** `quotidien`.
- **Workspace:** the orchestrator's own workspace (no `workspaceId`); the
  requirements phase ends with a commit of `requirements/`, `docs/` and
  `workflow/<feature>/` there. The feature worktree is created from that
  commit for the `ads` task onwards.
- **Agent:** `create_agent` with `title: "[plan] <feature>"`,
  `notifyOnFinish: true`; the prompt names the feature slug and this spec —
  never the orchestrator conversation.
- **DO NOT:** write Ada, tests, examples or requirements; modify `existing/`;
  write `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself; it never trusts
  the agent's word.
