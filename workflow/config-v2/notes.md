# config-v2 — notes

Feature slug: `config-v2`. Branch `track2/config-v2`, created from `track2/w2-integration` at
`f0f3743`. Human-scheduled design episode (Track 2 decision A29, recorded in
`git show track2/w2-review:workflow/track2-review-campaign/questions.md`), inserted before Track 2
W3 closes. Output: a tech-spec amendment + an ADR (status Proposed) + the LLR amendments the
design implies (written later by the `llr` task). HUMAN GATE on the ADR before any
implementation.

## Problem (verified facts)

The W3 test audit (batch W3-RE, re-reviewed by Terra, `track2/w3-re` `5e629f4`,
`workflow/track2-review-campaign/W3-RE-report.md` on that branch) found that the runtime
configuration record `Aclida.Defaults.Config` (`Defaults_Configuration`) is largely NOT consumed,
although `requirements/llr/llr_19_config.yaml` .3/.5/.6/.7/.8/.9/.11 say the help / completion /
error subsystems take their values through it. 28 fields, verified one by one (file:line in the
Terra re-review, summarised here):

- llr_19_config.3 — `Indent`, `Option_Width`, `Definition_List_Gap`, `Width_Cap_Percent`: no
  reference in `libs/cli/src`; help layout / renderer hard-code indent and gap
  (`aclida-cli-help-list_layout.adb` ~408, ~417; `aclida-cli-help-renderer.adb` ~753-1088).
- llr_19_config.5 — `Prefix_Usage`, `Tag_Options`, `Tag_Command`: no reference; the help builder
  hard-codes `Usage:`, `[OPTIONS]`, `[COMMAND]` (`aclida-cli-help-builder.adb` ~962, ~975, ~986).
- llr_19_config.6 — `Annotation_Default_Prefix/Suffix`, `Annotation_Allowed_Prefix`,
  `Annotation_Env_Prefix/Suffix`: read only on the translation-installed branch
  (`aclida-cli-help-renderer.adb` ~262-345); the normal path uses literals (renderer ~277-353,
  list layout ~124-343); `Annotation_Env_Sensitive`, `Annotation_Env_Allow_Empty`: no reference.
- llr_19_config.7 — `Msg_Unknown_Command`, `Msg_Unknown_Option`, `Msg_Missing_Required`,
  `Msg_Invalid_Value`, `Msg_Relationship_Violation`: no reference; error factories build their
  text (`aclida-cli-errors.adb` ~302-431) through the i18n catalogue / literals.
- llr_19_config.8 — `Max_Levenshtein_Distance`, `Max_Error_Length`, `Max_Substitutions`,
  `Max_String_Length`: frozen into package constants at elaboration
  (`aclida-cli-suggestions.ads` ~34, ~40; `aclida-cli-errors.ads` ~54-60); `Max_Suggestions`
  frozen in Errors and ignored by Suggestions (which uses `Default_Max_Suggestions`).
- llr_19_config.9 — `Max_Completion_Items`: captured at elaboration
  (`aclida-cli-completion.ads` ~117) and never used.
- llr_19_config.11 — `Builtin_Help_Long`, `Builtin_Version_Long`: no reference; builder
  hard-codes `help` / `version` (`aclida-cli-help-builder.adb` ~615, ~618).

Fields that ARE consumed (keep, tested in W3-RE): `Terminal_Width` (help default width),
`Title_Options` and the other section titles, `Deprecated_Label`, `Builtin_Help_Description`.

Related decision A30: `With_Help_Hint` / `Show_Help_Hint` (Errors) is being deleted as a no-op —
do not reintroduce it.

## What the human asked

Decide FIELD BY FIELD: wire it (the consumer reads `Config` at run time — e.g. layout numbers,
thresholds read at report time instead of elaboration-frozen constants, the completion cap, the
built-in long names) or remove it (e.g. strings that duplicate the i18n message catalogue:
`Msg_*`, `Annotation_*`, `Prefix_*` / `Tag_*` — check how translation and the catalogue
(`libs/cli/po/aclida_cli.pot`, `Aclida.CLI.I18n`, ADR-0030 / i18n ADRs) already make these
texts replaceable). Pre-release: removing fields / breaking the API is free (migration note in
`docs/features.md`); the project is AoRTE and SPARK-oriented (a global mutable `Config` read at
run time — concurrency, elaboration order, provability: say what the design implies).

## Design questions the tech spec must settle

- One table: field → decision (wire / remove / keep-as-is) → consumer(s) → LLR change.
- For wired fields: when is `Config` read (each call vs once per `Run`), validation of values
  (e.g. `Indent` vs width, `Width_Cap_Percent` range — contracts), interaction with explicit
  parameters (`Generate_Help (Width => …)`), thread-safety statement.
- For removed fields: what replaces the customisation (i18n catalogue, section-renderer v2
  contract from ADR-0036, existing setters), and the migration note.
- Whether `Config` itself stays a public mutable record or becomes setters / a builder
  (pre-release API freedom; AoRTE: no out-of-range state reachable).
- The LLR amendments to llr_19_config (and any other LLR naming these fields), and the test
  strategy (mutation-and-observation consumer tests for every wired field; W3-RE's seven stopped
  probes in `W3-RE-report.md` are a starting point).

Read: `requirements/llr/llr_19_config.yaml`, `libs/cli/src/aclida-defaults.ads/.adb` (or wherever
`Defaults_Configuration` lives — find it), the consumers above, `docs/tech-specs/unified-defaults-config.md`,
`docs/tech-specs/project-config-constants.md`, `docs/tech-specs/help-styles-defaults.md`, ADR-0016,
ADR-0019, ADR-0030, ADR-0036, the i18n ADR(s) and `Aclida.CLI.I18n`.

tech_spec_path: docs/tech-specs/config-v2.md

## Architecture hand-over (2026-10-11)

- Tech spec `docs/tech-specs/config-v2.md` (new; `unified-defaults-config.md` carries a dated
  amendment banner pointing to it). ADR-0037 `docs/adr/0037-retire-global-defaults-config.md`
  (Proposed). arc42: `03-building-blocks.md` (Root_Command owns the per-root records),
  `06-shell-completion.md` (stale `Max_Completion_Items` sample).
- Field table (§3): 5 wire (Indent, Definition_List_Gap, Width_Cap_Percent → per-root
  `Help_Layout`; Max_Levenshtein_Distance, Max_Suggestions → per-root `Suggestion_Policy`),
  1 keep (Terminal_Width → `Aclida.Defaults.Terminal_Width`), 34 remove (29 strings → i18n
  seam + new `I18n.Compose_Identity`; Option_Width, Max_Error_Length, Max_Substitutions,
  Max_Completion_Items; Max_String_Length → Alire capacity `Max_Suggestion_Input_Length`).
- Count correction: the record has 40 fields, 13 consumed, so 27 not consumed (not 28).
- Open questions Q1–Q5 in `questions.md`. The spec is written under the recommended answers.
  The llr task must not start before the gate answers Q1 (it changes .2/.3/.8).

## Design gate (2026-10-11)

- A1–A5: option A on Q1–Q5. A6: ADR-0037 accepted; `Help_Styles` in scope (spec §3.7 / §4.7).
- Help_Styles (20 roles): 13 → per-root `Aclida.CLI.Help.Help_Styles` (snapshot in the help
  document, `Styles_Of`; `Usage_Prefix` newly wired, byte-identical default); 3 error roles →
  `Aclida.CLI.Errors.Error_Styles`, explicit parameter of `Format_Error_Color` (Command_Name
  duplicated there); 4 removed (Error_Hint, Suggestion_Invalid, Example_Code, Hyperlink).
- New LLR statements needed for the palettes (no LLR owns Help_Styles today): proposed
  llr_19_config.13/.14 (spec §6). Next task: llr.

## LLR hand-over (2026-10-11)

Oracle `gmake validate-reqs`: exit 0 (the one W-RS3 warning, `llr_1_cmd.17`, predates this
feature). `docs/requirements-migration-map.md` is regenerated by the oracle.

Retirement convention used: the engine requires contiguous statement keys (E-DESCKEY) and a legacy
UID cannot be both migrated and disposed. FUNC-CONF-011/012/020/030 are therefore `retired` in
`requirements/legacy_dispositions.yaml` (target ADR-0037), and their slots llr_19_config.5/.6/.7/.9
are kept as `origin: synthesized` statements of the replacement contract ("retired in place"), so
nothing is renumbered. **Every existing `--@covers llr_19_config.5|.6|.7|.9` tag
(`aclida_unified_defaults_tests.adb:40,65,84`) covers the OLD meaning and must be removed or
retargeted by the test-generation task**, or the trace gate will count a stale test.

Statements (all `status: approved` until the feature merges unless noted):

- llr_19_config.1 amended: constants + Terminal_Width + exit codes; no override record, no
  access-to-function, no text functions, no Defaults_Category, no global palette (review: absence).
- .2 rewritten: `Aclida.Defaults.Terminal_Width` variable, the only process global (A1, A4).
- .3 rewritten: `Help.Help_Layout` (Indent 0..16, Column_Gap 1..8, Left_Column_Cap_Percent
  10..90), `Default_Help_Layout`, `Root_Command.Set_/Get_Help_Layout`, snapshot at build, renderer
  reads indent/gap/cap from the document. Constants renamed `Default_Column_Gap`,
  `Default_Left_Column_Cap_Percent`; `Default_Option_Width` gone.
- .4 amended: reads `Terminal_Width`; verification review → test.
- .5 retired in place: titles, `Usage:`, `[OPTIONS]`/`[COMMAND]`, `DEPRECATED`, built-in
  descriptions are fixed msgids, override only via translation function.
- .6 retired in place: annotation templates `[default: {0}]`, `Allowed: {0}`, `[env: {0}{1}]`,
  fragments `, sensitive`, `, empty value accepted` are fixed literals.
- .7 retired in place: the five error texts are fixed msgids, override only via the seam.
- .8 rewritten: `Suggestions.Suggestion_Policy` (Max_Distance 0..8, Max_Count 0..16, defaults 3/3),
  `Policy` parameter on Suggest_Command/Suggest_Option with `Post` length ≤ Max_Count (test + proof),
  `Root_Command.Set_/Get_Suggestion_Policy`, policy passed at report time.
- .9 retired in place: every dynamic-provider candidate reaches the completion result (no cap).
- .10 amended: adds Alire `Max_Suggestion_Input_Length` (16..4096, default 256).
- .11 rewritten: built-in long names read from `Get_Help_Flag` / `Get_Version_Flag` (A2).
- .12 unchanged (implemented).
- .13 new: per-root `Help.Help_Styles` (13 roles), `Default_Help_Styles`, `Set_/Get_Help_Styles`,
  init in `New_Root_Command`, snapshot at build, `Usage:` styled by `Usage_Prefix`,
  `Get_Arity_Description` `Required_Marker` parameter (A6). Parent hlr_6_cli_env_config.3.
- .14 new: `Errors.Error_Styles` (Error_Message, Command_Name, Argument_Name, Suggestion),
  `Default_Error_Styles`, `Format_Error_Color (Error, Styles)` reads no global (A6).
- hlr_6_cli_env_config.3 amended (text and umbrella decision): per-root layout / palette /
  suggestion thresholds, process-wide width, wording only through the seam. **HLR edit, for the
  human gate.**
- llr_9_val.5 and llr_15_diagnostics.8 amended: bounds from the root's suggestion policy (defaults
  unchanged); verification review → test.
- llr_16_i18n.4 amended (names Compose_Identity as the only, opt-in, substitution); .6 amended
  (no msgid/template derived from run-time state; implemented_by + Help.Renderer); .7 new:
  `I18n.Compose_Identity` (test + proof), parent hlr_5_cli_diagnostics.5.
- llr_12_help.15 amended (width = llr_19_config.4, layout = .3); .22 amended (`Layout_Of`,
  `Styles_Of`).
- llr_13_help_topics.6: `Aclida.Defaults` dropped from implemented_by (literal title).

Not yet implemented by code: everything above with `status: approved`. Proof obligations added:
llr_19_config.8 (Suggest_* postcondition) and llr_16_i18n.7 (Compose_Identity AoRTE) — the prove
task carries them, or the plan task downgrades them to test only.
