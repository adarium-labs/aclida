# Pivot-First Command IR Export: Single Lossless JSON Artifact, `x-aclida-*` Namespace

* Status: accepted, partially superseded
* Deciders: Project maintainers
* Date: 2026-09-24
* Superseded by: ADR-0033 (point 1 field-name list, 1024 arity convention, `aclida-1` envelope, `parsingMode`/`x-aclida-topic` topic encoding)

## Context and Problem Statement

COMMAND-IR-JSON-DUMP (roadmap T3, after EXIT-CODE-DECLARATION and
HELP-TOPICS) gives external tooling — doc renderers, LLM consumers, and the
forthcoming DOC-PIVOT engagement with OpenCLI — machine-readable access to
the complete Command IR. The engagement artifact is already studied: the
OpenCLI pivot proposal (`existing/spec-cli/`, separate git repository)
defines an OpenCLI superset schema (annex `schema-delta.md`: four
contributions — i18n TranslatableText, relational constraints, man-page
sections, traceability — plus an `x-aclida-*` extension namespace), with a
worked example (`examples/aclida-showcase.yaml`) holding an 84/84
workbench-conformance score.

Two shapes for the dump were on the table:

1. **Internal dump first**: emit a framework-private registry document now,
   and translate to the OpenCLI superset later (a second feature, and a
   permanent translation layer).
2. **Pivot-first**: ship the superset shape directly as the one and only
   dump, with Aclida-only facets parked under `x-aclida-*` keys.

The former internal-only dump plan was merged into COMMAND-IR-JSON-DUMP by
the 2026-09-24 orchestrator/user decision; this ADR records the resulting
architectural commitments.

## Decision Drivers

* The dump has **no internal consumer**: HELP- and doc-generation in Aclida
  renders from the in-memory Help IR/Command IR directly, so a private dump
  format would exist only to be translated.
* The superset shape is already proven lossless for the Aclida IR (84/84
  conformance on the worked example), so going pivot-first does not trade
  away information.
* A duplicate format doubles maintenance (two emitters, two goldens, two
  round-trip audits) and creates a semantic drift channel that the
  translator must reconcile forever.
* The engagement outcome governs which parts migrate upstream (OpenCLI) and
  which remain Aclida dialect — but that is a *publication* concern
  (DOC-PIVOT's job), not an emitter-shape concern: the dump reads the same
  either way.

## Considered Options

* Option A — internal dump now, translate later. Rejected: translation
  layer with no consumer; the drift cost outlives the convenience.
* Option B — emit both formats side by side. Rejected: two goldens and two
  emitter audits for zero added information.
* Option C — **pivot-first, JSON canonical** (chosen).

## Decision Outcome

1. **Single lossless interop artifact.** The framework ships *only* the
   OpenCLI + Aclida superset document — from day one, no internal-then-
   translate staging. Anything without an upstream OpenCLI field goes under
   an `x-aclida-*` key (topics: `x-aclida-topic`, categories,
   envNames, unknown-params, prerequisites, ...); where a concept coincides
   with OpenCLI, the exact upstream field name is reused
   (`name`, `description`, `longDescription`, `aliases`, `hidden`,
   `deprecated`, `deprecationMessage`, `parsingMode`, `options`,
   `arguments`, `subcommands`, `exitCodes`, `info`, `examples`).

   > Superseded by ADR-0033 §1 and §3: only keys OpenCLI 0.1 defines stay unprefixed (`subcommands` became `commands`; `longDescription`, `deprecated`, `deprecationMessage`, `parsingMode` and `examples` became `x-aclida-*` keys; `x-aclida-topic` is removed).
2. **JSON is the canonical syntax.** YAML is deferred (a valid YAML data
   model is cross-convertible later by consumers; the emitter stays
   single-syntax, hand-rolled, and dependency-free — no JSON/YAML library
   enters the dependency graph). Envelope markers: `"opencli": "0.1"`
   (matching the worked example the 84/84 conformance chain is maintained
   against) and `"schema": "aclida-1"` (the superset annex marker).

   > Superseded by ADR-0033 §2: the marker is `"schema": "aclida-2"` (`libs/cli/src/aclida-cli-command-serialization.ads:201`), and `aclida-doc` rejects `aclida-1` (`libs/docgen/src/aclida_docgen-json_reader.adb:2648-2653`).
3. **The engagement outcome governs upstream vs. dialect, not the emitter.**
   If OpenCLI accepts a contribution, downstream migration for consumers is
   a mechanical prefix-strip (`x-aclida-topic` → `topic`); the dump needs no
   re-emission. DOC-PIVOT owns spec publication and upstream engagement;
   this feature emitted the artifact.

## Consequences

* `Aclida.CLI.Command.Serialization` is the sole IR→document seam
  (`Serialize_To_JSON`, `To_Json_String` with a uniform lowercase-`\uXXXX`
  non-ASCII normalization so output is pure-ASCII UTF-8 and byte-identical
  across all four `STRING_TYPE` backends; astral code points escape as
  surrogate pairs). The hidden `__dump-registry` root subcommand (mirroring
  `__complete`) is the user-facing entry point: stdout, exit 0, excluded
  from help/completions, never contains itself in the document.
* man/mdoc/markdown renderers (MAN-PAGE-GEN / MARKDOWN-DOC-GEN) consume
  this dump as **external-tool input**; Aclida's own renderers deliberately
  keep using the in-memory Help IR (no self-translation of hot paths).
* I18n `msgid` objects (Contribution 1) are out of this slice: the dump
  emits plain strings; TranslatableText is a schema-shape concern for
  DOC-PIVOT.
* Non-ASCII data cannot be emitted as raw UTF-8 on every backend by this
  emitter (see REQ-IRJSON-009's amended uniform-escape policy and the
  tech-spec §4.3); byte-exact cross-backend goldens outweigh readability of
  raw non-ASCII text in the dump.

## Validation

* 1383/1383 AUnit tests per backend (standard, wide_string/utf_8,
  uxstring), including the byte-exact two-command golden and structural
  balance/escape identity checks (REQ-IRJSON-001..010).
* End-to-end: `showcase_app __dump-registry` emits a 22.6 KB document,
  externally parsed as valid JSON, exits 0, absent from `--help` and
  completion candidates.
* `gnatprove` shows no new findings in touched files (only the
  pre-existing accepted-baseline `aclida-terminal` exclusions).

## Related Decisions

* ADR-0006 (String abstraction) — public API uses `String_Type` only.
* ADR-0015 (captured handles, no name/index lookups) — the supplemental
  feed carries captured `Argument_Access` handles and pre-captured
  exclusion Ids; the walker never resolves by name.
* ADR-0022 (explicit topic declaration) — topics surface in the dump as
  `parsingMode: "topic"` + `x-aclida-topic: true`.

  > Superseded by ADR-0033 §3: topics surface as `"x-aclida-parsing-mode": "topic"` (`libs/cli/src/aclida-cli-command-serialization.adb:1612`); `x-aclida-topic` is not emitted.
* [ADR-0033](0033-ir-dialect-alignment-aclida-2.md) (IR dialect `aclida-2`) —
  supersedes point 1, the 1024 arity convention, the `aclida-1` envelope and
  the topic encoding.
