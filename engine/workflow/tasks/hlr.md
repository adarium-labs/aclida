# Task: Elaborate high-level requirements (HLR)

## Purpose

Capture the externally observable behavior of the feature as HLR statements,
traced up to the CONOPS. HLRs describe *what* a user of the framework observes —
never the mechanism (that is the LLR's job).

## Inputs

- `workflow/<feature>/plan.md` and `workflow/<feature>/notes.md` — the chain and
  the hand-over notes, if they exist.
- The roadmap entry, when the feature comes from the roadmap:
  `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts show <ID> --pretty`
  (`summary`, `rationale`, `requirement_uids`, `doc_refs`).
- `requirements/conops.md` — the concept of operations, leaves `N.M`.
- `requirements/README.md` — the corpus rules: layering, containers, backlog,
  the `meta` vocabulary.
- `requirements/hlr/*.yaml` and `requirements/backlog/hlr/*.yaml` — existing
  HLRs; a roadmap feature is usually already described by backlog statements.
- `engine/requirements/HLR.drafting.md` — the drafting method (the
  manifestation test: an HLR names something observable).
- `engine/requirements/docs/{README,rules,ears,glossary}.md` — format,
  RS.1–RS.5, EARS grammar.

## Outputs

- New or edited `requirements/hlr/*.yaml`. Every statement carries `source:`
  with at least one `CONOPS §N.M`.
- Edited `requirements/trace_waivers.yaml` when a CONOPS leaf that was waived
  as `backlog: <ids>` is now realized by a traced statement (drop or narrow the
  waiver).
- A short summary in `workflow/<feature>/notes.md` (statements added or moved,
  the CONOPS leaves they trace to).

## Procedure

1. **CONOPS-coverage rule — check it first.** Find the leaf (or leaves) of
   `requirements/conops.md` that covers the behavior the feature adds. If no
   leaf covers it, **stop**: append a question to
   `workflow/<feature>/questions.md` proposing the new leaf (its number, its
   wording, where it sits in the CONOPS), set this task's line in
   `workflow/<feature>/plan.md` to `blocked`, and end. A human extends the
   CONOPS (and signs it off); only after that is the HLR written, on
   re-dispatch. Never edit `requirements/conops.md` yourself, and never mark a
   statement `derived: true` to close the trace.
2. Reuse before writing: when backlog HLR statements already describe the
   behavior, move them to the traced container of their domain (new id;
   `meta.legacy` keeps the lineage; `requirements/README.md` § Backlog).
   Otherwise add statements to the domain container the README's container
   table names.
3. Write each statement in EARS, one `shall` per statement, system `the
   framework` (or the library the README names). Fill `meta` per the
   vocabulary (`priority`, `status: approved` until the feature merges,
   `origin`/`decision` where required).
4. Run the oracle until clean.
5. Record the summary in `workflow/<feature>/notes.md`.

## Oracle

```bash
gmake validate-reqs TRACE_LAYERS=CONOPS,HLR
```

**Done when it exits 0 with no diagnostics** — schema (`--complete`), EARS,
migration lineage and CONOPS→HLR traceability all clean.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if:

- no CONOPS leaf covers the behavior (step 1 — propose the new leaf);
- an observable behavior is genuinely ambiguous (two readings with different
  user-visible results).

Do **not** invent a requirement to make the trace close — a missing upper node
is a real gap.

## Paseo dispatch

- **Profile:** `quotidien`.
- **Workspace:** the orchestrator's own workspace (no `workspaceId`). The
  requirements phase (`hlr`, `llr`, `architecture`, `plan`) ends with a commit
  of `requirements/` and `docs/` there.
- **Agent:** `create_agent` with `title: "[hlr] <feature>"`,
  `notifyOnFinish: true`; the prompt names the feature slug, the roadmap id and
  this spec — never the orchestrator conversation.
- **DO NOT:** touch `libs/`, `docs/`, `tools/`, the roadmap or
  `requirements/conops.md`; write `requirements/signoffs.yaml`; run
  `gmake signoff`; use `derived: true`, `ears:skip` or `rs3:skip`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word.
