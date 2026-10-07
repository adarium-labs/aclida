# Multi-Format External Documentation Tool Crate (One Crate, Format Selector)

* Status: accepted, partially superseded
* Deciders: Project maintainers
* Date: 2026-09-25
* Supersedes: ADR-0024 (`aclida-man` binary name and packaging)
* Superseded by: ADR-0028 (rule 3)

## Context and Problem Statement

ADR-0024 fixed the *placement* of documentation renderers (Option C: an
external, schema-only tool crate in the Aclida mono-repo) and its framing was
implicitly **one tool per output format**: MAN-PAGE-GEN shipped the
`aclida-man` crate rendering groff `man(7)`; MARKDOWN-DOC-GEN was scoped as
"a NEW renderer sibling in the SAME crate" or a sibling tool `aclida-mkdn`.

At the MARKDOWN-DOC-GEN Phase 1 gate (2026-09-25), the maintainer directed a
stronger shape: man, markdown, and future formats should live in **one
generic crate** that consumes the OpenCLI + Aclida dump and dispatches to
format renderers, so that the schema reader, model, writer, option surface,
and exit-code contract are shared rather than re-established per format.

The question this ADR answers: is the mono-repo's external doc tool a
**per-format tool** (with a shared core), or a **single multi-format tool**
with a format selector?

## Decision Drivers

* The schema reader and in-memory dump model (ADR-0024 rule 2) are
  format-independent and expensive to get right once; duplicating them per
  format re-opens the drift channel ADR-0023/0024 exist to close.
* The CLI surface (input source, output directory, date/reproducibility,
  verbose, exit-code contract 0/1/2/3) is likewise format-independent; N
  binaries multiply parsing and packaging for no semantic gain.
* The T3 doc band will keep growing (mdoc(7) is an already-reserved follow-up,
  FUNC-MAN-027; markdown has table/definition-list variants; i18n is the next
  band). "Adding a format" should be an **additive renderer module**, not a
  new crate, binary, manifest, CI job, and golden root.
* Extraction to another repo (ADR-0024 Option D, deferred to DOC-PIVOT)
  remains a *move* either way, because the schema-only rule is unchanged;
  a single crate is in fact easier to move than several that share a core.
* ADR-0024's decision substance — external, schema-only, no
  `Aclida.CLI.*` imports, dump-only input — is orthogonal to how many
  formats one binary offers. This ADR refines packaging, not the seam.

  > Superseded by ADR-0028: the "no `Aclida.CLI.*` imports" part no longer holds for the tool's argv surface (see rule 3 below).

## Considered Options

* **Option A — per-format tool crates over a shared core crate.**
  `aclida-man`, `aclida-mkdn`, and a shared `aclida-doc-core`. Rejected: the
  shared core is the real boundary; the extra crates add manifests, version
  sync, and duplicated CLI/exit-code surfaces while buying nothing.
* **Option B — one crate, one binary per format.** Shared code, multiple
  `Main` units. Rejected: each entry point re-implements option parsing and
  exit mapping, and packaging ships N binaries that must stay in lockstep.
* **Option C — one crate, one binary, format selector** (chosen).

## Decision Outcome

Chosen option: **Option C**, refining ADR-0024's packaging shape (its Option
C placement decision remains the governing one).

1. **One generic external doc tool crate.** The crate currently at
   `libs/man` becomes a format-neutral documentation tool crate (exact
   directory/binary name is a technical-specification decision; the current
   `aclida-man` name and binary are superseded). It exposes **one binary**
   with a format selector (e.g. `--format man|markdown`; exact spelling is a
   technical-specification decision).
   Resolved: the crate is `libs/docgen` and its binary is `aclida-doc`
   (`libs/docgen/aclida_docgen.gpr:20`); the selector is `--format`.
2. **Renderers are siblings over a shared schema core.** The strict
   `Json_Reader`, `Model`, `Writer`, `Options`/exit-code surface, and
   `Errors` are shared; each format is a renderer module (e.g.
   `...-roff`/`...-markdown_renderer`) selected at dispatch. Adding a format
   is additive: a renderer module plus a format value, with no new crate,
   binary, or manifest.
3. **Schema-only rule unchanged (ADR-0024 rule 2).** No `Aclida.CLI.*`
   import; only `libs/common` permitted; hand-rolled strict reader; the
   existing no-coupling check covers every renderer's closure.

   > Superseded by ADR-0028 §1 and §6: docgen depends on `aclida_cli` for its command-line surface (`libs/docgen/src/aclida_docgen-command.ads:43-46`); `libs/docgen/scripts/check_no_coupling.sh` now checks that the dump data path stays schema-only and that cli never depends on docgen.
4. **Golden and gate discipline unchanged.** One `test-data/` root holds the
   pinned producer dumps and per-format golden trees; real-producer fixtures,
   explicit reviewed regeneration, best-effort parse/lint gates with visible
   graceful skips, and backend-independent single golden sets all carry over.
5. **Pipe recipe generalises.** `myapp __dump-registry | <tool> --format
   markdown` (man is the corresponding `--format man`; the default format is
   a technical-specification decision).
6. **MAN-PAGE-GEN requirement reconciliation.** `REQ-MAN-003`'s clause fixing
   the binary name `aclida-man` is superseded by this decision (recorded as a
   reconciliation comment there); the man renderer's behaviour requirements
   are otherwise unaffected.

## Consequences

### Positive

* Single schema implementation and single option/exit-code surface for all
  formats; a defect fixed once is fixed everywhere.
* Adding a format (mdoc, or a future help/markdown variant) is a renderer
  module, not an ecosystem of crates and CI jobs.
* Extraction to a standalone repo or upstream beside the workbench remains a
  move, and moves one crate.

### Negative

* MAN-PAGE-GEN's shipped name/surface changes while pre-release (accepted:
  no external users, no compat shims — `AGENTS.md` pre-release policy).
* The crate's module set grows; the renderer boundary must stay disciplined
  so format-specific logic does not leak into the shared core.
* READMEs, scripts, and the documented pipe recipe must be updated in the
  same change as the rename.

## Links

* [ADR-0023](0023-pivot-first-command-ir-export.md) — the dump artifact this tool consumes.
* [ADR-0024](0024-renderers-as-external-schema-only-tools.md) — external, schema-only placement (Option C); refined here from per-format to multi-format.
* [ADR-0028](0028-docgen-dogfooding-cli-dependency.md) — supersedes rule 3: the tool's argv surface is built with `aclida_cli`.
* Roadmap: MARKDOWN-DOC-GEN (the feature that triggers this refactor), MAN-PAGE-GEN (reconciled), DOC-PIVOT (extraction trigger).
* lineage: `docs/requirements/markdown-docs.sdoc` (live: `requirements/llr/llr_23_markdown_docs.yaml`) — REQ-MKDN-001/003/006 realize this decision.
