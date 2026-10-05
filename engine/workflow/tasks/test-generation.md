# Task: Test generation

## Purpose

Write the AUnit tests of the feature from the LLR statements and the `.ads`
contracts, **before any body exists**. This is a deliberate divergence from the
foundry chain (tests after implementation): the tests specify correct behavior,
so implementation knowledge must not reach them. The run is expected red.

## Inputs

- `workflow/<feature>/implementation.md` (the test plan) and `notes.md`.
- The feature's LLR statements (`requirements/llr/*.yaml`) — the expected
  values come from here.
- The `.ads` specs the `ads` task wrote — the only view of the code you get.
- Existing suites in `libs/*/tests/src/` — match their naming, registration and
  backend-agnostic bodies; `libs/cli/tests/AGENTS.md`.

## Outputs

- New or extended suites under `libs/*/tests/src/`, registered in the runner.
- Every test routine carries a `--@covers` tag as the **first editable line of
  its body**, naming the LLR statement id(s) it verifies:

  ```ada
  --@covers llr_1_cmd.12 llr_1_cmd.13
  ```

  A boundary or robustness test no requirement governs says
  `--@covers none: <reason>`. `@relation` tags are retired.
- The `--@covers` mapping (routine → ids) in the final report; the orchestrator
  records it in `workflow/<feature>/notes.md` (this task edits nothing outside
  `libs/*/tests/src/`).

## Procedure

1. The implementation lock must be **absent** during this task:
   `.ai/.impl-lock` is created only for the `implementation` task (tests then
   become read-only) and removed after it. If it exists, stop and escalate.
2. For every `test`-verified LLR statement, write the routine(s) the plan
   names. Transcribe the expected results from the statement, never from code.
   Cover error paths (`Result` failures) and backend-sensitive string cases.
3. Use `String_Type` and the anystrings helpers; no backend-specific branches.
4. Build the test crate; run the backend binary directly
   (`./bin/standard/aclida_cli_tests` — `alr run` fails with "Too many
   candidates"). New tests fail or error for missing bodies: expected. Compile
   errors are API findings.
5. Run the full trace gate: every routine tagged, every tag names an existing
   statement that declares `test`, every `test`-verified statement covered.

## Oracle

```bash
cd libs/<crate>/tests && alr build   # tests compile against the specs
gmake trace-check
```

**Done when the tests compile and `gmake trace-check` is clean.** The run itself
is expected red (no bodies yet); a compile error is not acceptable.

## Escalation

Raise a question and stop if the expected
result of a behavior is ambiguous from the LLRs (the test would encode a guess —
fix the LLR instead), or if a subprogram is untestable through its spec (an
`ads` / `architecture` change). This task cannot edit `workflow/`: put the
question, in the `questions.md` format, at the head of the final report under
`QUESTION:`; the orchestrator appends it to `workflow/<feature>/questions.md`.

## Paseo dispatch

- **Profile:** `codeur-pi`; `codeur-omp` as the fallback for fine-grained edit
  trouble.
- **Workspace:** the feature worktree workspace (`workspaceId` of the workspace
  created before `ads`).
- **Agent:** `title: "[test-generation] <feature>"`, `notifyOnFinish: true`; the
  prompt names the feature slug, the LLR ids, the `.ads` files and this spec.
- **Impl-lock:** the orchestrator makes sure `.ai/.impl-lock` does not exist
  before dispatching (`rm -f .ai/.impl-lock`).
- **DO NOT:** read `libs/*/src/*.adb` (implementation knowledge contaminates the
  tests); edit anything outside `libs/*/tests/src/`; edit existing tests except
  to register new suites; write `requirements/signoffs.yaml` or run
  `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word.
