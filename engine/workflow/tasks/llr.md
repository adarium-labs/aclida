# Task: Elaborate low-level requirements (LLR)

## Purpose

Refine the HLRs into implementable low-level requirements: the mechanism and the
API the HLR deliberately omits (types, subprograms, error paths, algorithms,
`Result` failures). Every LLR statement traces up to an HLR via `parent_req`;
an LLR never references the CONOPS. The tests of the `test-generation` task are
derived from these statements before any body exists — write them precise
enough to test.

## Inputs

- `workflow/<feature>/notes.md` — the HLR task's summary.
- The feature's HLR statements in `requirements/hlr/*.yaml`.
- `requirements/llr/*.yaml` and `requirements/backlog/llr/*.yaml` — existing
  LLRs; backlog statements the feature realizes are reused, not rewritten.
- `requirements/README.md` — containers, backlog, `meta` vocabulary, the LLR
  trace fields.
- `engine/requirements/HLR.drafting.md` (LLR vs HLR) and
  `engine/requirements/docs/{README,rules,ears}.md`, worked examples in
  `engine/requirements/docs/examples/*/llr_*.yaml`.
- `docs/adr/` and `docs/architecture/` — the API constraints (Result pattern,
  captured handles only, `Aclida.UTF_8.UTF_8_String` in public APIs, ADR-0045).

## Outputs

- New or edited `requirements/llr/*.yaml`. Backlog statements the feature takes
  on move from `requirements/backlog/llr/` to the traced container (new id;
  `meta.legacy` keeps the lineage).
- Notes for the next tasks in `workflow/<feature>/notes.md`: the statements
  added or moved, and which are not yet implemented by code.

## Procedure

1. For each HLR the feature touches, write the refining statements in EARS, one
   `shall` each, in the LLR container the README's container table names.
2. Set `parent_req` on every statement (full HLR statement ids).
3. Declare `verification:` on every statement, one entry per method: `test`,
   `proof` or `static_check`. The evidence cites the statement with a
   `--@covers <id>` tag — the first editable line of a test body, or the line
   above a contract aspect or pragma (`requirements/README.md` § Layers,
   `engine/requirements/docs/README.md`). `review` only when no machine
   evidence is possible, with a `justification:`. `@relation` tags are retired.
4. Name the code in `implemented_by:` — fully qualified package or subprogram
   names, spelled as the `.ads` the `ads` task writes will spell them.
5. Fill `meta` (`priority`, `status: approved` until the feature merges,
   `legacy` / `decision` per the vocabulary).
6. Run the oracle until clean; update `workflow/<feature>/notes.md` (drop the
   entries the LLRs now capture, add what the implementation needs).

## Oracle

```bash
gmake validate-reqs
```

**Done when it exits 0 with no diagnostics** — schema, EARS, migration lineage
and CONOPS→HLR→LLR traceability all clean.

**Human gate:** the human reviews the LLR statements before the chain moves on.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if the HLR is too
vague to refine without inventing behavior (the fix belongs in the HLR task), or
if a mechanism choice has externally observable consequences the HLR does not
cover.

## Paseo dispatch

- **Profile:** `quotidien`.
- **Workspace:** the orchestrator's own workspace (no `workspaceId`); the
  requirements phase ends with a commit of `requirements/` and `docs/` there.
- **Agent:** `create_agent` with `title: "[llr] <feature>"`,
  `notifyOnFinish: true`; the prompt names the feature slug, the HLR ids and
  this spec — never the orchestrator conversation.
- **DO NOT:** touch `libs/`, `docs/`, `tools/`, the roadmap or
  `requirements/conops.md`; write `requirements/signoffs.yaml`; run
  `gmake signoff`; use `ears:skip`, `rs3:skip` or `@relation`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word.
