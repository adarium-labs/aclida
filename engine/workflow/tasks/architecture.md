# Task: Architecture (technical specification)

## Purpose

Decide where and how the feature lives in the code before any Ada is written:
package placement, public API shape, string handling, SPARK strategy,
dependencies. The decisions land in a technical specification,
`docs/tech-specs/<slug>.md`, and — when they move a boundary — in the arc42
architecture and an ADR.

## Inputs

- `workflow/<feature>/notes.md` and the feature's LLR statements
  (`requirements/llr/*.yaml`) — what the design must support.
- `docs/tech-specs/*.md` — read one or two first and match their format.
- `docs/architecture/` (arc42) and `docs/adr/` — the constraints. A design that
  contradicts an ADR needs an ADR proposal, not a silent deviation.
- `existing/frameworks/` (clap, click, cobra, optparse-applicative, picocli),
  when available — read-only reference implementations for the framework
  survey.
- `AGENTS.md` § CONVENTIONS and § String representation.

## Outputs

- `docs/tech-specs/<slug>.md` with a framework survey section and an explicit
  written conclusion for each of:
  1. package placement (flat `src/`, dash-encoded name, hierarchy level);
  2. type hierarchy and public API shape (Result pattern, captured handles —
     no name/index lookup);
  3. string handling (`Aclida.UTF_8.UTF_8_String` in public profiles, ADR-0045;
     no `Ada.Strings.Unbounded`, no `String_Type`);
  4. SPARK strategy (what is in the proof scope, which contracts, what stays
     out and why);
  5. dependencies (none without an ADR);
  6. open questions, numbered, each with the options considered.
- `docs/architecture/` edited in step when a boundary moves; a new
  `docs/adr/` record (status Proposed) when a decision needs one.
- A pointer to the tech spec (`tech_spec_path`) in `workflow/<feature>/notes.md`.

## Procedure

1. Read the LLRs, the arc42 sections and the ADRs the feature touches.
2. Survey how the reference frameworks solve the same problem (skip with a
   note when `existing/` is absent).
3. Write the tech spec; settle the six decisions; list the open questions.
4. Update arc42 / add the ADR when required.
5. Run the oracle (the tree must still build: this task writes no Ada, so a
   failure means the tree was already broken — escalate).

## Oracle

```bash
test -f docs/tech-specs/<slug>.md && gmake build
```

**Done when the tech spec exists and the build succeeds.**

**Human gate:** the orchestrator presents the six decisions and the open
questions; the human approves the design before the chain moves on.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop when two
structural options have materially different trade-offs a human should choose
between, when the design contradicts an accepted ADR, or when it would move the
SPARK proof boundary at the cost of provability.

## Paseo dispatch

- **Profile:** `quotidien` — Opus 5.5 suffices for ordinary feature design.
  Escalate to `architecte` (Fable 5.1) when the design carries heavy SPARK
  strategy or contradicts an accepted ADR on provability grounds.
- **Workspace:** the orchestrator's own workspace (no `workspaceId`); the
  requirements phase ends with a commit of `requirements/` and `docs/` there.
- **Agent:** `create_agent` with `title: "[architecture] <feature>"`,
  `notifyOnFinish: true`; the prompt names the feature slug, the LLR ids and
  this spec — never the orchestrator conversation.
- **DO NOT:** write Ada (`.ads`/`.adb`), tests, examples or requirements;
  modify `existing/`; add a dependency without an ADR; write
  `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word.
