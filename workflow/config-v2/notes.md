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

tech_spec_path: docs/tech-specs/unified-defaults-config.md (amendment; or a new
docs/tech-specs/config-v2.md that the amendment points to — architect's choice)
