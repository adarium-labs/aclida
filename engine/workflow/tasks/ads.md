# Task: Ada specifications (`.ads`)

## Purpose

Write the public interface of the feature — the `.ads` specifications — from the
LLRs and the approved tech spec, before any test or body exists. The tests and
examples of the next tasks are written against these specs only.

## Inputs

- `workflow/<feature>/implementation.md` — the blueprint; `notes.md`.
- The feature's LLR statements (`requirements/llr/*.yaml`): the names in
  `implemented_by` are the names the specs must declare.
- The approved tech spec `docs/tech-specs/<slug>.md` — package placement, type
  hierarchy, SPARK strategy.
- `AGENTS.md` § CONVENTIONS, § ANTI-PATTERNS; the coding
  style `existing/CODING_STYLE.md` when available.
- Existing specs in `libs/*/src/` near the change — match their header
  documentation and layout.

## Outputs

- New or edited `libs/*/src/*.ads` (flat `src/`, dash-encoded names), with the
  mandatory package header documentation, SPARK contracts per the tech spec,
  `Aclida.UTF_8.UTF_8_String` in every public profile (ADR-0045: no
  `Ada.Strings.Unbounded`, no `String_Type`, no anystrings).
- A contract that is the evidence of a `proof` or `static_check` LLR statement
  carries `--@covers <id>` on the line directly above the aspect or pragma.
- The list of `.ads` files and a one-line interface summary per file in
  `workflow/<feature>/notes.md`.

## Procedure

1. Declare every package, type and subprogram the LLRs' `implemented_by` name,
   exactly as spelled there.
2. Add the contracts the tech spec's SPARK strategy calls for; tag the ones that
   discharge an LLR statement.
3. Build the crate: missing bodies are expected (`alr build` reports them);
   compile errors in the specs are not.
4. Run the trace gate for the code layer.
5. Record the interface summary in `workflow/<feature>/notes.md`.

## Oracle

```bash
cd libs/<crate> && alr build    # specs compile; "body not found" is expected
gmake trace-check-code
```

**Done when every new or changed `.ads` compiles (bodies absent is fine) and
`gmake trace-check-code` resolves every `implemented_by` of the feature.**

**Checkpoint:** the orchestrator shows the human the `.ads` list and the
interface summary before tests are written.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if the LLRs and
the tech spec disagree on a name or a signature, or if the interface cannot
honor the conventions (Result pattern, captured handles, `UTF_8_String`) without a
design change.

## Paseo dispatch

- **Profile:** `codeur-pi`; `codeur-omp` (hashline edits) as the fallback when
  `codeur-pi` keeps failing on fine-grained edits.
- **Workspace:** the ONE feature worktree workspace. The orchestrator creates it
  before this task with `create_workspace` (`isolation: "worktree"`,
  `mode: "branch-off"`, `baseBranch: "origin/main"`) and passes its
  `workspaceId` to `create_agent` for `ads` and every later task.
- **Agent:** `title: "[ads] <feature>"`, `notifyOnFinish: true`; the prompt names
  the feature slug, the LLR ids, the tech spec path and this spec — never the
  orchestrator conversation.
- **DO NOT:** write `.adb` bodies, tests, examples, docs or requirements; add
  dependencies; use `gprbuild` directly (Alire only); resolve arguments by
  name or index (captured handles only, ADR-0015); write
  `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word. Pi/omp have no permission system:
  this DO NOT list and the fresh context are the guard.
