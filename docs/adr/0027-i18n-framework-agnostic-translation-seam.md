# Framework-Agnostic Translation Seam for User-Visible Messages

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-09-26
* Extended by: ADR-0030 (`Tr_Text`, severity and label msgctxt)

## Context and Problem Statement

I18N-LOCALIZATION (roadmap tier T3) adds message localization for
user-visible framework text — help sections, annotation labels, error
messages, suggestion phrasing — under five approved requirements
(FUNC-I18N-001..005). The requirements carry a **master constraint**: Aclida
depends on NO i18n framework (no gettext linkage, no new Alire dependency);
the feature is an extension point a host gettext-style workflow plugs into.
Translations are keyed by `msgid` = the canonical en-US source string, with
an optional `msgctxt` and an exposed plural tuple. By default the mapping is
identity, so output stays byte-identical and help goldens remain green.

The design question is where the seam lives, what its callback contract is,
and how much metadata enters the Help/Command IR — without pulling a
translation engine, plural-rule tables, or placeholder syntaxes into the
framework (FUNC-I18N-004: the framework never formats).

## Decision Drivers

* **Zero dependency**: no gettext binding, no catalog loader, no `.pot`
  support in `libs/cli` (ADR-0023/0024/0025 already put extraction in the
  external workbench).
* **Byte-identity default**: no callback ⇒ exactly today's output
  (FUNC-I18N-003); the 1300+ existing tests and help goldens must stay green
  unmodified.
* **No formatting in the framework**: parameters travel to the callback
  AS-IS in a documented per-msgid order; the framework never interpolates,
  expands `{0}`/`%s` tokens, or picks plural forms (FUNC-I18N-004) —
  plural rules, number/date formatting, and placeholder syntax are
  locale-specific and belong to host tooling.
* **Locale is metadata only** (FUNC-I18N-002): environment-detected
  (`LC_ALL` > `LC_MESSAGES` > `LANG`, normalized), overridable, readable;
  the callback never receives it; rendering never varies with it.
* **Established precedents**: `Renderer_Func` access-to-function override
  with `SPARK_Mode => Off` call islands (Help IR tech-spec §5),
  root-command `Set_*` builder pattern, `String_Types.Environment` bridge
  (Completion.Shells.Detect), and the process-level `Current_Root` active
  state in `Root_Command`.
* **picocli is the counter-model**: its ResourceBundles need an invented-key
  registry per command and framework-side `${VAR}` interpolation — both
  costs the requirements deliberately avoid.

## Considered Options

* **Option A — in-framework i18n engine** (gettext binding, or picocli-style
  keyed ResourceBundles with interpolation and plural rules inside Aclida).
* **Option B — application post-processing** (no seam; applications re-wrap
  `Run`/`Generate_Help` output strings after the fact).
* **Option C — gettext-friendly callback seam** (chosen): single
  access-to-function over a `Translation_Request` record
  (`msgid`, `msgctxt`, `msgid_plural`, `n`, ordered params), stored on the
  root command via the builder pattern, activated at pipeline entry,
  consulted at first-composition sites; identity when absent; locale
  detection/normalization as read-only metadata; msgid = source string so
  no key registry exists.

## Decision Outcome

Chosen option: **Option C** — a framework-agnostic translation seam
(`Aclida.CLI.I18n`) with identity-by-default, root-command builder API, and
environment-derived locale metadata. Because the source string is the
msgid, no key registry, no catalog loader, and no in-memory metadata beyond
what call sites already know structurally are needed.

1. **One callback, one request record.** `Translation_Func` (access-to-
   function, `Renderer_Func` naming precedent) receives a flat
   `Translation_Request` (Kind: Simple/Contextual/Plural; Msgid; Msgctxt;
   Msgid_Plural; N; ordered Params). `Kind` maps 1:1 onto the gettext
   primitives (`gettext`, `pgettext`, `ngettext`) without three separate
   access types or tagged-dispatch machinery. The framework renders the
   callback's result verbatim — no post-processing, ever.
2. **Storage on the root, activation at the pipeline.** `Set_Translation_
   Function` / `Set_Locale` / `Get_Locale` follow the `Set_*` builder
   pattern on `Root_Command` (authoritative config, like every other
   `Set_*`); the active seam is process-level state in `Aclida.CLI.I18n`
   installed at `Run`/`Generate_Help` entry — the same architecture as the
   existing `Current_Root` variable. Consultation sites (Help.Builder,
   Help.Renderer, `Get_Arity_Description`, Aclida.CLI.Errors, Run error
   paths) call `Translate`, which is identity when no callback is active —
   the byte-identity guarantee lives in one function.
3. **The Help IR gains no fields.** msgid = the existing source string;
   `msgctxt` is supplied at call sites (every rendering site knows the
   node's semantic role statically), so `Definition_Entry`, `Section_Group`,
   `Help_Section`, and their equality functions are untouched. A parallel
   msgctxt table keyed by node identity was rejected (IR nodes are value
   records in vectors with no stable identity). Identifier-like text (flag
   names, `<META>` placeholders, usage syntax) is not routed through the
   seam.
4. **Parameterized messages use pre-decomposed canonical templates.** Each
   framework-owned parameterized message has an en-US template with `{N}`
   positional slots and a fixed, documented parameter order — published as
   the framework's message inventory (tech-spec §4.6). Without a callback
   the framework composes en-US exactly as today (byte-identical); with a
   callback it passes template + ordered params and renders the answer
   verbatim. Application-composed strings pass as single plain msgids — the
   documented limitation that only framework-owned messages are parameter-
   translatable.
5. **Locale: detection only, via the anystrings bridge.** `LC_ALL` >
   `LC_MESSAGES` > `LANG` read through `String_Types.Environment`
   (`Env_Exists`/`Get_Env`, the Completion.Shells.Detect pattern — never
   `Ada.Environment_Variables`), normalized to the primary language subtag
   (`fr_FR.UTF-8` → `fr`; `C`/`POSIX` → empty), lazily cached, never
   mutating the environment. `Set_Locale (Root, "")` restores detection.
   The callback structurally cannot receive the locale.
6. **Extraction stays external.** The `__dump-registry` dump keeps emitting
   plain strings (ADR-0023); the emitted strings are the msgids for
   IR-carried text, with JSON field paths as the disambiguation reference
   (the `.pot` `#:` analogue). Framework-owned constants (implicit titles,
   annotation labels, error templates) are published via the message
   inventory, not the dump. The interim `x-aclida-msgctxt` facet is
   specified but not emitted; node-level `TranslatableText {msgid, default}`
   remains a DOC-PIVOT decision (gap REQ-IRJSON-007). No `.pot` extractor
   enters `libs/cli`.

### Positive Consequences

* Byte-identical output by default; the entire existing test/golden corpus
  validates the identity path for free.
* Hosts integrate with standard gettext tooling (msgctxt, plural tuple,
  source-string msgids) without Aclida shipping or linking any of it.
* The framework stays free of plural-rule tables, number/date formatting,
  and placeholder syntaxes — all locale-specific concerns (FUNC-I18N-004).
* SPARK surface grows by one provable pure function (`Normalize_Locale`)
  plus two `SPARK_Mode => Off` islands, following the established seam
  pattern.
* A future interactive-prompt API reuses the same seam (no second
  mechanism), as FUNC-I18N-001 requires.

### Negative Consequences

* Fragment-boundary reordering (Error prefix + body + suffix; annotation
  envelopes) is not expressible for languages that reorder across those
  boundaries; a future whole-message-template refinement can lift this.
* Expected-type words ("integer", ...) travel untranslated inside
  translated templates until a type-name glossary lands (mixed-language
  risk for translated error messages).
* Framework-owned message text is not enumerable from the dump (it is not
  IR-carried); catalog authors rely on the published inventory document,
  which must be kept in sync manually.
* The duplicate suggestion-phrasing implementations (`Aclida.CLI.Errors`
  and `Root_Command.Format_Suggestions`) must be unified, or the inventory
  would publish near-duplicate msgids. *(Resolved: `Format_Suggestions` is
  now declared only in `libs/cli/src/aclida-cli-errors.ads`.)*

## Pros and Cons of the Options

### Option A — in-framework i18n engine

Embed gettext linkage or picocli-style keyed bundles + interpolation +
plural rules inside Aclida.

* Good, because applications get working localization out of the box.
* Bad, because it violates the master constraint (no i18n framework, no new
  dependencies).
* Bad, because plural rules, placeholder expansion, and number/date
  formatting are locale-specific logic the framework must then own and
  maintain (FUNC-I18N-004 forbids exactly this).
* Bad, because invented keys require a parallel key registry beside every
  translatable string — the maintenance burden picocli carries.

### Option B — application post-processing

No seam; applications translate after the framework has rendered.

* Good, because the framework changes nothing.
* Bad, because translated help would be re-wrapped, re-styled, or broken by
  post-hoc string surgery over styled output (ANSI spans, wrapped
  definition lists); parameterized messages cannot be reassembled
  positionally after composition.
* Bad, because it pushes FUNC-I18N-004's clean boundary (params AS-IS)
  onto hosts as regex work.

### Option C — gettext-friendly callback seam (chosen)

Single callback over a request record; identity default; locale metadata;
no IR fields; extraction external.

* Good, because it satisfies all five requirements with one new leaf unit
  and thin call-site changes.
* Good, because msgid = source string makes extraction mechanical and the
  catalog authoring contract documentable (the message inventory).
* Bad, because the framework's own message inventory must be curated and
  published (done in tech-spec §4.6) rather than discovered by a tool.
* Bad, because composition happens part-by-part; cross-fragment reordering
  is out of reach this slice.

## Amendment note (2026-11-17): exception policy of the seam

The seam's "no failure path" statement holds for `Translate` without a callback only. A translator that raises is contained at the call site by the helpers of `Call_Sites` under the `Fallback` policy: the default text is rendered and the failure is recorded (exit code 3). Outside a run the policy is `Propagate` and the exception propagates unchanged. The helpers and the policy are in place; the run installs `Fallback` when its lifecycle lands (T3-11 lot 4). The rule and its entry points are recorded in [ADR-0042](0042-callback-carriers-documented-off-boundary.md) (amendment of 2026-11-17). The translator is a carrier of that ADR, not "not a carrier" as the 2026-11-13 boundary text said.

## Links

* Implements: FUNC-I18N-001 .. FUNC-I18N-005
  (lineage: `docs/requirements/02-functional/cli/i18n.sdoc` (live:
  `requirements/llr/llr_16_i18n.yaml`)).
* Extended by: ADR-0030 (`Aclida.CLI.I18n.Call_Sites.Tr_Text`, declared in
  `libs/cli/src/aclida-cli-i18n-call_sites.ads`; severity and label
  msgctxt).
* Tech-spec: `docs/tech-specs/i18n.md` (type design, call-site integration,
  published message inventory, SPARK strategy).
* [ADR-0006](0006-generic-string-abstraction.md) — `String_Type`-only
  public API; `String_Types.Environment` as the sole env bridge.
* [ADR-0003](0003-spark-gold-target.md) — SPARK_Mode island pattern for
  access-to-function seams.
* [ADR-0015](0015-ban-name-and-index-lookups-in-handlers.md) — captured
  callback handles, no name/index lookup.
* [ADR-0023](0023-pivot-first-command-ir-export.md) — plain-string dump;
  `x-aclida-*` namespace; TranslatableText deferred to DOC-PIVOT.
* [ADR-0024](0024-renderers-as-external-schema-only-tools.md) /
  [ADR-0025](0025-multi-format-doc-tool-crate.md) — extraction and doc
  localization stay in external tools.
* Roadmap: I18N-LOCALIZATION (tier T3); workbench extractor:
  `existing/spec-cli/workbench` (`pot.ts`/`i18n.ts`).
