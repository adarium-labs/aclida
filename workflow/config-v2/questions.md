# config-v2 — questions

## Q1 [architecture] — Where do the surviving runtime tunables live?
Context: `docs/tech-specs/config-v2.md` §3–§4, ADR-0037. After removing the 29 string fields
(the i18n seam replaces them) and the dead numbers, five numbers stay tunable: help indent,
column gap, left-column cap %, suggestion max distance, suggestion max count.
Options:
- (A) Per-root records `Help_Layout` (in `Aclida.CLI.Help`, snapshotted into the Help IR at
  build) and `Suggestion_Policy` (in `Aclida.CLI.Suggestions`), with `Set_/Get_` on
  `Root_Command`; `Aclida.Defaults.Config` deleted. Pros: no shared mutable state, renderer is
  a function of its document (SPARK), same idiom as `Set_Options_Format_Config` /
  `Set_Translation_Function`, cobra/clap/picocli precedent, tests stop saving/restoring a
  global. Cons: four new subprograms, one facade query (`Layout_Of`), IR field.
- (B) Keep a public global `Aclida.Defaults.Config`, slimmed to range-constrained scalars,
  read at render/report time. Pros: smallest diff, one known name, SPARK-readable with
  `Global` contracts. Cons: shared across roots; two homes for help-layout knobs.
- (C) As B behind a private type with setters. Cons: B's drawbacks; setters would check
  nothing the range subtypes do not already enforce.
Recommendation: A.

## Q2 [architecture] — Built-in `--help` / `--version` long names
`Builtin_Help_Long` / `Builtin_Version_Long` are never read. `help`/`version` are hard-coded in
eight places (parser pre-scan, flag creation, completion, IR roles, help builder).
Options:
- (A) Remove the fields; the help builder reads the long names from the root's built-in flag
  objects (one source of truth, help cannot diverge from the parser). Renaming/disabling, if
  ever wanted, becomes its own roadmap item (clap `disable_help_flag` idiom).
- (B) Per-root `Set_Builtin_Long_Names (Root, Help, Version)`, honoured by parser, completion,
  IR and help. Larger change; no surveyed framework renames built-ins this way.
- (C) Do the disable-builtin feature now, in this episode.
Recommendation: A.

## Q3 [architecture] — `Aclida.CLI.I18n.Compose_Identity` helper
Installing any translation callback switches templated messages to the D4 path where the
framework does not substitute `{N}`; an app that only wants to rename "Options:" must then
handle every template.
Options:
- (A) Add `Compose_Identity (Request) return String_Type` (pure, SPARK On): msgid/plural pick
  with `{k}` → `Params (k + 1)`; an override callback delegates to it.
- (B) No new API; document the substitution recipe in the guide.
Recommendation: A (new `llr_16_i18n` statement).

## Q4 [architecture] — Scope of `Terminal_Width`
Options:
- (A) Keep it a process global (`Aclida.Defaults.Terminal_Width`, ADR-0016 unchanged apart from
  the name); it is the default expression of every `Width` parameter, and per-call `Width`
  already overrides it.
- (B) Move it per root as well, for full consistency with Q1-A (ADR-0016 superseded).
Recommendation: A (the width is a property of the terminal, not of the CLI definition).

## Q5 [architecture] — `Max_Completion_Items`
Never used; completion results are an unbounded vector; no surveyed framework caps candidates.
Options:
- (A) Remove.
- (B) Wire as a per-root cap truncating dynamic-provider results.
Recommendation: A.

A1: Option A — per-root range-constrained records (`Help_Layout`, `Suggestion_Policy`) on
Root_Command, copied into the help document at build. — human design gate, 2026-10-11
A2: Option A — remove the two built-in name fields; the help builder reads the names from the
actual built-in flags (renaming = possible later roadmap item). — human design gate, 2026-10-11
A3: Option A — add `I18n.Compose_Identity`. — human design gate, 2026-10-11
A4: Option A — `Terminal_Width` stays process-wide (ADR-0016). — human design gate, 2026-10-11
A5: Option A — remove `Max_Completion_Items`. — human design gate, 2026-10-11
A6 (scope extension): ADR-0037 is APPROVED for implementation, AND `Help_Styles` (the other
process-wide mutable record in `Aclida.Defaults`) is IN SCOPE of this same feature, treated
consistently with A1 (per root, copied into the help document, or removed where the translation /
renderer-v2 path already covers it — decided per field in the field table). — human design gate,
2026-10-11

## Q8 [orchestrator] — LLR gate
The llr task (`55e011a`) amended llr_19_config (.1-.4, .8, .10, .11 rewritten / amended; .5 .6
.7 .9 retired in place with FUNC-CONF-011/012/020/030 retired in legacy_dispositions; new .13,
.14), hlr_6_cli_env_config.3, llr_9_val.5, llr_15_diagnostics.8, llr_16_i18n.4/.6 (+ new .7),
llr_12_help.15/.22, llr_13_help_topics.6. Approve?

A8: approved (human LLR gate, 2026-10-11), including the two proof obligations
(llr_19_config.8, llr_16_i18n.7) for the prove task.

## Q9 [orchestrator] — ads interface checkpoint
`00a9371`: per-root Help_Layout / Help_Styles / Suggestion_Policy, Error_Styles, Compose_Identity,
builtin-name functions; Config, Defaults_Configuration, the 29 text functions, the global
Help_Styles, Max_Completion_Items and the frozen Suggestions / Errors constants deleted; P3
capabilities snapshotted into the help IR (test seam forces them), P5 pre-Run builtin names from
one shared constant. Approve?

A9: approved (human ads checkpoint, 2026-10-11).

## Q10 [orchestrator] — example / API usability checkpoint
`36156c1`: defaults_demo (per-root Help_Layout / Suggestion_Policy, Terminal_Width, one-text
rename through the translation callback + Compose_Identity) and help_styles_demo (per-root
Help_Styles, plain palette, Error_Styles) migrated; example sources -gnatc OK (orchestrator re-run).

A10: approved (human API checkpoint, 2026-10-11): reads naturally, continue.
