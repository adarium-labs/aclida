# Retire the global `Aclida.Defaults.Config` and `Help_Styles`: texts through the i18n seam, tunables and palettes per root

* Status: accepted (human design gate 2026-10-11, A1-A6)
* Deciders: Project maintainers (Track 2 design gate, decision A29; gate answers A1–A6 in
  `workflow/config-v2/questions.md`)
* Date: 2026-10-11

## Context and Problem Statement

`Aclida.Defaults.Config` (`unified-defaults-config.md`, 2026-05) is a public,
mutable, process-wide record of 40 fields. Its numeric fields tune help layout,
suggestions and completion; its 29 access-to-function fields override every
framework text. The W3-RE audit (Track 2, `track2/w3-re` `5e629f4`) showed
three defects:

* 27 of the 40 fields have no effect. They are either never read, frozen into
  package constants at elaboration, or read only when a translation callback
  is installed.
* The text fields duplicate the i18n seam (ADR-0027). Worse, the seam takes
  its msgid *from* the `Config` value, so overriding a text silently disables
  its translation.
* SPARK-On units (`Help.Builder`, `Help.Renderer`) read a SPARK-excluded
  global through Off islands.

The same package holds a second process-global mutable record,
`Help_Styles : Help_Styles_Configuration` (20 style roles). The gate brought it
into scope (A6). Of its roles, 13 colour help, 4 colour only the standalone
`Errors.Format_Error_Color` (one of them, `Command_Name`, is shared with
help), and 4 are never read.

How should runtime configuration be shaped so that every exposed knob has an
effect, each concern has exactly one customisation path, and no out-of-range
state can be reached?

## Decision Drivers

* **Every knob works.** A field that cannot be observed is a false promise.
* **One mechanism per concern.** Texts already have a replacement mechanism,
  the translation callback.
* **AoRTE.** Range-constrained types; callers prove; no defensive clamps.
* **SPARK.** No access-to-function data and no hidden global reads in proven
  units.
* **Isolation.** Two roots in one process (tests, multi-CLI hosts) must not
  share layout state.
* **Prior art.** No surveyed framework (clap, click, cobra, picocli,
  optparse-applicative) uses a mutable process-global configuration record.
  Layout knobs live on the command, the context or an explicitly passed prefs
  record. Texts go through gettext or a ResourceBundle (see
  `docs/tech-specs/config-v2.md` §2).
* Pre-release: breaking changes are free.

## Considered Options

* **A. Delete `Config`.** Texts go through the i18n seam only. The few useful
  numbers become per-root, range-constrained records (`Help_Layout`,
  `Suggestion_Policy`) with `Set_/Get_` subprograms on `Root_Command`. The
  layout is snapshotted into the Help IR. `Terminal_Width` stays a process
  global (ADR-0016).
* **B. Slim global record.** Keep `Aclida.Defaults.Config` but strip it to
  range-constrained scalars (no strings). Consumers read it at render/report
  time.
* **C. Private global with setters.** As B, but behind a private type with
  validated `Set_*` procedures.
* **D. Wire everything as specified.** Make every consumer read every
  `Config` field, strings included.

## Decision Outcome

Chosen option: **A**. It is the only option that removes the
text-override/translation conflict *and* the shared mutable state. It follows
the existing per-root tunables (`Set_Options_Format_Config`,
`Set_Section_Order`, `Set_Translation_Function`), and it makes the help
renderer a function of its input document. The field-by-field decision for
`Config` (5 wired, 1 kept, 34 removed) is in `docs/tech-specs/config-v2.md` §3.

**Scope extension (A6): `Help_Styles`.** It gets the same treatment
(`config-v2.md` §3.7, §4.7):

* The 13 help roles become the per-root palette `Aclida.CLI.Help.Help_Styles`
  (`Set_/Get_Help_Styles`), copied into the help document at build and exposed
  to section renderers through `Styles_Of`. `Usage_Prefix`, previously unread,
  now styles `Usage:`; its default output is byte-identical.
* The error roles become `Aclida.CLI.Errors.Error_Styles`, an explicit
  parameter of `Format_Error_Color` with a default. The standalone formatter
  has no root to hang a palette on.
* The 4 unread roles (`Error_Hint`, `Suggestion_Invalid`, `Example_Code`,
  `Hyperlink`) are removed.

After this ADR, `Aclida.Defaults.Terminal_Width` is the only process-global
mutable state in `Aclida.Defaults` (A4).

Gate outcome (2026-10-11): Q1–Q5 answered with option A (A1–A5). A6 approved
this ADR for implementation and added the `Help_Styles` scope.

### Positive Consequences

* Every remaining knob has a test that mutates it and observes a consumer.
* The msgid set is fixed and extractable. A text override is a translation
  callback that delegates to the new `Aclida.CLI.I18n.Compose_Identity`.
* `Aclida.Defaults` loses its SPARK-excluded part. `Suggestions` becomes a
  pure function of `(Input, Candidates, Policy)`.
* Tests no longer save and restore a global.

### Negative Consequences

* More API on `Root_Command` (four subprograms) and one query on the help
  facade (`Layout_Of`, an extension of ADR-0036).
* Renaming one framework text now requires a callback instead of an
  assignment. Installing any callback switches envelope annotations to
  whole-span styling (existing D4 behaviour).
* `Help_Styles` moves out of `Aclida.Defaults`. Restyling help is now
  per application (`Set_Help_Styles`), and the global "assign each field"
  recipe goes away.
* The `Run`-path diagnostics renderer keeps its private fixed palette, as
  today. Theming it is a possible new capability, not part of this decision.

## Pros and Cons of the Options

### A. Delete `Config`; per-root records; texts via i18n

* Good, because there is no global mutable state for layout or suggestions.
* Good, because the renderer reads layout from the IR it is given, which helps
  SPARK.
* Good, because it matches the per-root precedents and cobra/clap/picocli.
* Bad, because it adds API surface and needs a snapshot field in the Help IR.

### B. Slim global record of scalars

* Good, because it is the smallest diff and keeps one well-known name.
* Good, because SPARK can read it (scalars only) with `Global` contracts.
* Bad, because state is shared across roots and the tests keep the
  save/restore pattern.
* Bad, because there would be two homes for help-layout knobs
  (`Config.Indent` vs `Set_Options_Format_Config`).

### C. Private global with setters

* Good, because setters can check cross-field rules.
* Bad, because it has every drawback of B, and the range subtypes already make
  every value valid, so the setters would check nothing.

### D. Wire every field as specified

* Good, because no API changes.
* Bad, because it keeps two conflicting text-override paths.
* Bad, because it wires knobs nobody has (option width, completion cap,
  `--help` long-name string) and keeps access-to-function data in a global.

## Links

* Amends [ADR-0016](0016-discriminated-terminal-width-configuration.md): the
  variable is renamed from `Config.Terminal_Width` to `Terminal_Width`;
  substance unchanged.
* Strengthens [ADR-0027](0027-i18n-framework-agnostic-translation-seam.md):
  the seam becomes the only text-override path.
* Extends [ADR-0036](0036-help-extension-pull-facade.md): adds `Layout_Of` and `Styles_Of`.
* Supersedes the global-variable design of `docs/tech-specs/help-styles-defaults.md` (§3.3 D2, §4.3).
* Tech spec: `docs/tech-specs/config-v2.md`; supersedes parts of
  `docs/tech-specs/unified-defaults-config.md`.
