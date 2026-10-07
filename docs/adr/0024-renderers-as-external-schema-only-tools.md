# Man-Page and Markdown Renderers as External Schema-Only Tools

* Status: accepted, partially superseded
* Deciders: Project maintainers
* Date: 2026-09-24
* Superseded by: ADR-0025 (`aclida-man` binary name and packaging), ADR-0028 (rule 2, for the argv surface), ADR-0033 (`aclida-1` schema marker)
* Extended by: ADR-0035 (documentation facts read from the IR)

## Context and Problem Statement

ADR-0023 fixed the Command IR export shape: the hidden `__dump-registry`
subcommand emits, from day one, a single lossless document in the OpenCLI +
Aclida superset schema (`"schema": "aclida-1"`), with Aclida-only facets
under `x-aclida-*` keys. MAN-PAGE-GEN (now `status=next` in the roadmap)
and MARKDOWN-DOC-GEN are the next two consumers in the T3 doc band.

> Superseded by ADR-0033 §2: the dump carries `"schema": "aclida-2"` (`libs/cli/src/aclida-cli-command-serialization.ads:201`).

During the ENV-PREFIX-RUNTIME-BINDING wrap-up (2026-09-24), the maintainer
raised the question of *where* the man-page renderer should live:

1. Should the **shipping program itself** generate its man page at runtime
   (e.g., a hidden `__dump-man` subcommand, or a library API an app calls
   from its own subcommand)?
2. Or should generation be an **external utility** — and if so, should that
   utility live inside the Aclida mono-repo, in its own repository, or next
   to the Deno renderer prototypes in the OpenCLI pivot proposal
   (`existing/spec-cli/`, separate git repo)?

The same questions apply, with even less rust on the hinges, to the
markdown renderer.

## Decision Drivers

* The renderer has **one mandatory runtime input**: the dump. Everything it
  needs (env bindings via the `x-aclida-env` facet, exit-status semantics
  via `exitCodes`, help topics) is already in the document — nothing
  requires the live registry.
* Doc-generation code inside every app binary is dead weight in production:
  roff/markdown emission is a packaging-time concern (Debian, Homebrew, and
  BSD ports generate pages during package build, never at run time).
* The renderer's format conventions (mdoc macros, roff escaping) evolve
  faster than the CLI library's API stability; coupling them would force
  noise churn on a pre-release core.
* Aclida's pivot story: renderers written against the superset schema are
  ecosystem tools, usable by any OpenCLI-compatible producer once the spec
  is published (DOC-PIVOT). One renderer should serve all Aclida apps —
  in-binary generation would duplicate it per app.
* Ecosystem precedent is unanimous: `clap_mangen` (separate crate, build
  time), picocli's `ManPageGenerator` (`picocli-codegen` artifact), cobra's
  `cobra/doc` package (maintainer-invoked), click's `click-man` (external
  package). No major framework emits roff from the shipping binary.
* The workbench (`existing/spec-cli/`) already prototyped man/mdoc/markdown
  renderers against the superset schema with golden fixtures — a ready-made
  conformance oracle for an Ada port.
* Publishing a schema spec (DOC-PIVOT) before writing real consumers risks
  discovering missing fields after publication; writing renderers *now*
  is the cheapest schema audit available.
* Pre-release reality: single maintainer, no external users — a second
  repository doubles CI/release overhead while the schema is still moving.

## Considered Options

* **Option A — in-program generation.** Hidden `__dump-man` subcommand (or
  a docs library package invoked from the app) emits roff from the live
  registry. Good, because `myapp man` needs no external tool. Bad, because
  doc-gen code ships in every binary; the renderer is duplicated per app;
  format evolution couples to the library; and the pivot story collapses.
* **Option B — external tool linked against `Aclida.CLI`.** A utility that
  reuses the library's Serialization/Arguments machinery to parse the dump.
  Good, because parsing comes for free. Bad, because it welds the renderer
  to Aclida's release cadence and internal API — the exact coupling the
  dump seam exists to avoid; extraction to any other repo later becomes a
  port, not a move.
* **Option C — external schema-only tool in the Aclida mono-repo** (chosen).
* **Option D — external schema-only tool in a separate repository** (the
  deferred variant of Option C: own repo, or co-located with the Deno
  prototypes in `existing/spec-cli/`).

## Decision Outcome

Chosen option: **Option C**, deferring Option D to DOC-PIVOT — because the
renderers can be written so that *repo placement is a packaging detail with
zero code impact*.

1. **Renderers are external utilities.** The shipping program's only
   runtime role in documentation generation is the dump seam it already
   provides (`myapp __dump-registry`). The pipeline recipe is:
   `myapp __dump-registry | aclida-man > myapp.1`. Aclida's own in-framework
   help/markdown rendering keeps using the in-memory Help IR (ADR-0023);
   these tools serve *external* consumers and package builds.

   > Superseded by ADR-0025 §1 and §5: one multi-format tool, crate `libs/docgen`, binary `aclida-doc` (`libs/docgen/aclida_docgen.gpr:20`), format chosen with `--format man|markdown`.
2. **Schema-only implementation — no UI-library coupling.** The renderer
   parses the published document and nothing else: `"opencli": "0.1"`,
   `"schema": "aclida-1"`, the superset fields, and `x-aclida-*` extension
   keys. It MUST NOT import `Aclida.CLI.*` (Arguments, Serialization, or
   any registry type); where shared code is convenient, only the common
   utilities crate (`libs/common`) is permitted. The hand-rolled JSON
   reader is a strict, purpose-built reader of this known schema,
   consistent with the emitter's no-JSON-dependency decision (ADR-0023).

   > Superseded by ADR-0033 §2: the schema marker is `aclida-2`; `aclida-doc` rejects `aclida-1` (`libs/docgen/src/aclida_docgen-json_reader.adb:2648-2653`).

   > Superseded by ADR-0028 §1 and §6: the tool's command-line surface (`aclida_docgen-command`, `-command_handlers`, `-options`) is built with `Aclida.CLI.*` (`libs/docgen/src/aclida_docgen-command.ads:43-46`); only the dump data path stays schema-only.
3. **In-repo today, extraction is a move, not a port.** The tool ships as a
   tool crate in the mono-repo while Aclida is pre-release with a moving
   schema (single CI, no cross-repo sync). Because of rule 2, extraction —
   to a standalone repo, or upstream alongside the Deno prototypes in the
   pivot repository — requires no code change; the trigger for revisiting
   is DOC-PIVOT publishing the schema to external producers.
4. **Golden fixtures are the conformance contract.** Each renderer is tested
   byte-stably against fixtures; the reference shapes come from the
   workbench renderers' output for the worked superset example
   (`examples/aclida-showcase.yaml`), per backend-independent reasoning
   (the tool's output is pure ASCII text and thus backend-independent by
   construction).
5. **Presence is a requirement, not an afterthought: renderers double as
   the schema audit.** Implementing MAN-PAGE-GEN and MARKDOWN-DOC-GEN
   before spec publication is deliberate — a missing field found by an
   em-dash in `groff` is a cheap fix; the same gap found after upstream
   engagement is a spec amendment.

## Consequences

### Positive

* No doc-generation code in any shipped app binary; the tool can evolve its
  output on its own cadence.
* One renderer serves every Aclida app and — post-pivot — any superset
  producer; the goldens already exist (workbench) and carry over.
* The dump's *losslessness claim* is now actually verified by independent
  consumers instead of asserted.
* Packaging integrates with one pipe and one tool, matching ecosystem
  practice (`clap_mangen`, `picocli-codegen`, `cobra/doc`).

### Negative

* `myapp man` convenience at runtime is not built-in; app authors who want
  it follow the documented pipe recipe (or ship a wrapper).
* Until extraction, a renderer-only code defect costs a full mono-repo
  CI cycle instead of an isolated one — acceptable at current scale.
* The tool crate must maintain its own strict JSON reader instead of
  reusing the (internal) emitter's writer machinery.

## Links

* [ADR-0023](0023-pivot-first-command-ir-export.md) — pivot-first dump; the artifact these tools consume.
* [ADR-0025](0025-multi-format-doc-tool-crate.md) — supersedes the `aclida-man` binary name and per-format packaging (one crate, one `aclida-doc` binary, `--format`).
* [ADR-0028](0028-docgen-dogfooding-cli-dependency.md) — supersedes rule 2 for the tool's argv surface (docgen depends on `aclida_cli`).
* [ADR-0033](0033-ir-dialect-alignment-aclida-2.md) — supersedes the `aclida-1` schema marker (`aclida-2`).
* [ADR-0035](0035-documentation-facts-in-the-ir.md) — extends this decision: documentation facts are read from the IR.
* [ADR-0006](0006-generic-string-abstraction.md) — String abstraction for the core libs; the schema-only tool is not bound to `Aclida.CLI` APIs (see rule 2).
* Roadmap: MAN-PAGE-GEN (next), MARKDOWN-DOC-GEN, DOC-PIVOT (owns spec publication and the extraction trigger).
* `existing/spec-cli/` (separate repo, read-only reference) — superset schema annex, worked example, workbench renderers and goldens.
