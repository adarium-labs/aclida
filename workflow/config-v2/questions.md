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

## Q11 [implementation] — Nine frozen tests contradict the specs / each other; implementation is blocked
The implementation bodies are in place and the library + test binaries build with zero
compiler messages: `gmake test` = 2113 run, 2104 pass, 9 failed assertions, 0 unexpected
errors; `gmake trace-check-code` clean (52 files, 0 errors); `alr build` and
`alr build --release` clean. The nine failures are not fixable in the bodies without
either editing the tests or changing behaviour the rest of the suite pins. Evidence per
test (observed vs. what the test asserts):

1. `aclida_help_configuration_tests.adb:Test_Help_Layout_Cap_Reaches_Help` (line 328).
   Fixture `Longopt` is `Create_Option (Long_Name => "the-thirty-column-option-name", …)`;
   `Create_Option` defaults to `Single_Value_Arity`, so the left column is
   `--the-thirty-column-option-name <THE_THIRTY_COLUMN_OPTION_NAME>` (65 columns). The
   test asserts that at `Left_Column_Cap_Percent => 60` (cap 48 at width 80) "the
   description stays on the option line (left width 30 ≤ 48)" — impossible: 65 > 48.
   The blueprint (§4.2) describes a 30-column *flag*, not a value option. Probes: both
   cap 60 and cap 20 render the option name on its own line, description on the next.

2. `…:Test_Section_Renderer_Sees_Layout` (439) and `…:Test_Section_Renderer_Sees_Styles`
   (692). Both install the override on `Help.Section_Description` and assert it is called.
   `New_Probe_Root` sets only the short description; for the root, `Fill_Section`
   (`Section_Description`) keeps `Desc` empty and sets `Visible := False`, so the builder
   drops the section and `Renderer.Render` never dispatches an override for it (the
   documented contract: "The renderer never calls an override for an invisible section",
   `aclida-cli-help.ads`). The fixture needs a long description (or a different section).

3. `…:Test_Fixed_Help_Msgids_Without_Translator` (730). Asserts the literal
   `Environment variables:`. The fixture calls `Set_Env_Section_In_Help (R, True)` but
   not `Set_Show_Option_Env_In_Env_Section`, whose default is `False` and which gates the
   only pass that would list the fixture's `--secret` env binding. No standalone
   `Environment_Variable` entity is registered, so the env section is legitimately empty
   and dropped (llr_17_env.18: standalone entities, enabled by
   `Set_Env_Section_In_Help`).

4. `…:Test_Override_Callback_Renames_Help_Texts` (778). Asserts a callback renames the
   built section title `Options:` → `Flags:` and the usage prefix `Usage:` → `Use:`.
   `Root_Command.Generate_Help_Core` activates `Root_Cmd.Translator` **after**
   `Build_Help_Document` (the existing, pre-config-v2 order; the builder bakes titles and
   the usage prefix into the IR). Activating *before* the build makes this test pass but
   then breaks the two pre-existing `aclida_occurrence_help_ir_tests` rendered-help tests
   (`Test_Help_Required_Follows_Declaration`, `Test_Help_Repeatable_Annotation_Order`),
   which expect the arity annotations to be composed with the identity/default (their
   `New_App` translator `Spy_Translate` returns `Request.Msgid` verbatim, so a build-time
   activation yields `(at least {0} values)` instead of `(at least 3 values)`). The two
   expectations cannot both hold with a single activation point.

5-7. `aclida_suggestion_policy_tests.adb` `Test_Suggestion_Policy_Distance_Reaches_Report`
   (166), `Test_Suggestion_Policy_Count_Reaches_Report` (180),
   `Test_Suggestion_Policy_Roots_Isolated` (216). Fixture `Root_With_Commands` builds the
   sub-commands as `+"stat" & Natural'Image (I)`, i.e. names `"stat 1" … "stat 4"`
   (leading space; a scratch probe prints `stat 1` — `Natural'Image` always has the sign
   slot). The tests then look for `'stat1'`/`'stat2'`, which can never appear. In addition
   the "distance 0 renders no help line" assertions also fail because the unknown-command
   branch's `else` fallback (`to list the commands, run '{0} --help'`) is itself rendered
   as a `help:` line whenever `Suggest_Command` returns an empty array — suppressing the
   suggestion via policy necessarily produces that fallback.

8. `aclida_error_styles_tests.adb:Test_Error_Styles_Parameter` (193). `Sample_Error` is
   `With_Argument_Name (With_Command_Path (Unknown_Command_Error (…), "app"), "file")`.
   `Errors.Build_Error_Buffer` renders `Error.Argument_Name` only for
   `Missing_Required | Arity_Mismatch | Invalid_Value | Validation_Error`; for
   `Unknown_Command` the argument name is not part of the output, so setting the
   sentinel on the `Argument_Name` role is unobservable. (The other three roles in the
   same test pass.)

Question for the test-generation task: rewrite the fixtures/assertions above (flag for
the cap test; long description or a rendered section for the renderer probes;
`Set_Show_Option_Env_In_Env_Section` or a standalone env entity; decide the activation
point and align the occurrence tests; trim `Natural'Image` and account for the
unknown-command fallback; use an argument-category error for the `Argument_Name` role).
The implementation bodies are committed at `b429f7a` and build clean on
`libs/cli`; docs / `.pot` / e2e were not run because the gate is blocked. No library body
was adjusted to accommodate a wrong test.

A11 (orchestrator ruling, 2026-10-11 — the human may override): items 1, 2, 3, 5-7, 8 are
test-generation defects — fix the fixtures (a 30-column FLAG for the cap test; a root WITH a long
description so `Section_Description` is rendered; `Set_Show_Option_Env_In_Env_Section` or a
standalone env entity; sub-command names without the `Natural'Image` sign space; the
unknown-command fallback `help:` line is expected when the policy suppresses suggestions — assert
its absence of suggestion instead; an argument-category error for the `Argument_Name` role).
Item 4 is settled by the approved contract: llr_19_config.5 requires the section titles / usage
prefix to be replaceable through the translation callback, so the translator is activated BEFORE
`Build_Help_Document`; llr_16_i18n.4 (A3) says placeholder substitution happens only when the
callback calls `Compose_Identity`, so the two `aclida_occurrence_help_ir_tests` rendered-help
tests' verbatim `Spy_Translate` must return `Compose_Identity (Request)` (a test change required
by the new contract, not a weakening). Follow-up packet `followup-A11-packet.md`.
