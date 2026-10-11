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

The per-statement list that followed (declarations, tests, proof obligations) is now captured
by `implementation.md` §1 (requirement → declaration → test → body map); the `--@covers`
retargeting above is §4.1 there.

## Plan hand-over (2026-10-11)

Blueprint: `workflow/config-v2/implementation.md` (base `973c943`). Chain: ads →
test-generation → example → implementation → prove → validate → review (prove carries
llr_19_config.8 and llr_16_i18n.7).

For the orchestrator:

- **Before `ads`:** merge `track2/w2-integration` (W3-RF2, RC3, RG3, RE2) into this branch
  (blueprint §2.1, Rule 1). Rebase-risk files are tabled there; `root_command.adb`
  `Add_Value_Suggestion` call sites sit inside the RC3 rewrite.
- **Show the human at the `ads` checkpoint:** P3 (capabilities snapshotted into the help IR;
  private `Build_Help_Document_With_Capabilities` reached by the test-project seam, so style
  tests run with colour capabilities without a shipped hook) and P5 (built-in long names
  before `Run` come from `Builtin_Help_Long_Name` / `Builtin_Version_Long_Name`, sharing one
  constant with the flag factories).
- **Tech-spec corrections recorded by the plan:**
  - The function `Suggestions.Suggestion_Count` is deleted because it clashes with the LLR
    subtype of the same name (P6).
  - The `.pot` gains the formerly dynamic msgids; TS §8.6 said "no change" (P13).
- **Follow-up after RC3 (not this feature):** the stale `Max_Distance` comment in
  `aclida-cli-types-constrained-enumerations.adb:873`.

## ADS hand-over (2026-10-11)

Oracle re-run by the ads task: `alr build --stop-after=generation` regenerated
`config/aclida_cli_config.ads` with `Max_Suggestion_Input_Length` (16 .. 4096, default 256); every
spec below passes `alr exec -- gprbuild … -c -u -gnatc`; `gmake trace-check-code` reports
`52 file(s): 0 error(s), 0 warning(s)` (every `implemented_by` of §1 resolved).

Files changed and their interface:

- `libs/cli/alire.toml` — adds `Max_Suggestion_Input_Length` to `[configuration.variables]`.
- `libs/cli/src/aclida-defaults.ads` — keeps `Terminal_Width_Mode`, `Terminal_Width_Config`,
  `Default_Terminal_Width`, the new `Terminal_Width` variable, `Default_Indent` (2),
  `Default_Column_Gap` (2), `Default_Left_Column_Cap_Percent` (40), `Default_Wide_Terminal_Width`,
  `Resolved_Terminal_Width`, `Default_Max_Levenshtein_Distance` (3), `Default_Max_Suggestions` (3)
  and the exit codes. Deletes `Defaults_Category`, `Default_Option_Width`, the 20 help-text
  functions, `Default_Max_Error_Length` / `Default_Max_Substitutions` / `Default_Max_String_Length`,
  the 5 `Msg_*_Default`, `Default_Max_Completion_Items`, the 4 `Builtin_*_Default`,
  `String_Default_Func`, `Defaults_Configuration`, `Config`, `Help_Styles_Configuration`,
  `Default_Help_Styles`, `Help_Styles`. Renames `Default_Definition_List_Gap` →
  `Default_Column_Gap`, `Default_Width_Cap_Percent` → `Default_Left_Column_Cap_Percent`.
- `libs/cli/src/aclida-cli-suggestions.ads` — `SPARK_Mode`; declares `Suggestion_Distance`
  (0 .. 8), `Suggestion_Count` (0 .. 16), `Suggestion_Policy`, `Default_Suggestion_Policy`; the
  expression functions `Has_Suggestions` / `Best_Suggestion`; `Suggest_Command` / `Suggest_Option`
  gain a `Policy` parameter and a `Post` (result First = 1, Length ≤ `Policy.Max_Count`) tagged
  `--@covers llr_19_config.8`. Deletes `Max_Distance`, `Max_Suggestions`, `Max_String_Length` and
  the function `Suggestion_Count`.
- `libs/cli/src/aclida-cli-help.ads` — declares `Help_Indent` (0 .. 16), `Help_Column_Gap`
  (1 .. 8), `Help_Cap_Percent` (10 .. 90), `Help_Layout`, `Default_Help_Layout`, `Help_Styles`
  (13 roles), `Default_Help_Styles`, `Layout_Of` / `Styles_Of`; `Get_Arity_Description` gains a
  `Required_Marker` parameter defaulting to `Default_Help_Styles.Required_Marker`; private
  `Help_Document_IR` gains `Layout` / `Styles` / `Caps`, plus `Rendering_Context`, `Context_Of`
  and the caps-explicit `Arity_Description`.
- `libs/cli/src/aclida-cli-help-list_layout.ads` — `Measure_Definition_Width` gains
  `Cap_Percent` (no default); `Render_Definition_List` takes `Context : Rendering_Context` and a
  mandatory `Indent`.
- `libs/cli/src/aclida-cli-help-renderer.ads` — header doc only (layout / palette / capabilities
  come from the document).
- `libs/cli/src/aclida-cli-help-builder.ads` — doc + private
  `Build_Help_Document_With_Capabilities (…; Caps; Document)`.
- `libs/cli/src/aclida-cli-i18n.ads` — visible `Compose_Identity` with the `Post` tagged
  `--@covers llr_16_i18n.7`; private `Token_Scan` and `Scan_Token` with its `Post`, same tag.
- `libs/cli/src/aclida-cli-errors.ads` — declares `Error_Styles` (4 roles) and
  `Default_Error_Styles`; `Format_Error_Color` / `Format_Suggestions` gain a `Styles` parameter
  defaulting to `Default_Error_Styles`; `Max_Error_Suggestions` now reads
  `Aclida.Defaults.Default_Max_Suggestions`. Deletes `Max_Display_Suggestions`,
  `Max_Error_Length`, `Max_Substitutions`.
- `libs/cli/src/aclida-cli-completion.ads` — drops the `Aclida.Defaults` with and
  `Max_Completion_Items`; header records the absence of a candidate cap.
- `libs/cli/src/aclida-cli-commands-root_command.ads` — adds `with Aclida.CLI.Suggestions`;
  `Set_/Get_Help_Layout`, `Set_/Get_Help_Styles`, `Set_/Get_Suggestion_Policy`; the P5
  `Builtin_Help_Long_Name` / `Builtin_Version_Long_Name`; private fields `Help_Layout_Setting`,
  `Help_Style_Palette`, `Suggestion_Settings`; `New_Root_Command` doc and the
  `Aclida.Defaults.Config.Terminal_Width` comment fixed.
- `libs/cli/tests/src/aclida-cli-help-test_seam.ads` — `Measure_Layout_Fixture` gains
  `Cap_Percent`; `Render_Layout_Fixture` takes `Layout : Help_Layout := Default_Help_Layout`.
- `libs/cli/tests/src/aclida-cli-help-builder-test_seam.ads` — adds
  `Generate_Help_With_Capabilities` and `Build_With_Capabilities` (explicit `Caps`).

Notes for the downstream tasks: P11's "`Aclida.CLI.I18n.Compose_Identity` On" is expressed as the
contract only; the package carries no package-level `SPARK_Mode` aspect today, as §3.8 specifies.
Bodies are stale and expected to fail to build until `implementation`.

## EXAMPLE hand-over (2026-10-12)

Oracle re-run by the example task: every changed example source passes
`alr exec -- gprbuild -P <example>.gpr -c -u -gnatc <file>` with no warning.
`showcase_app` changed comments only. `help_demo` untouched.

Files changed:

- `libs/cli/examples/defaults_demo/src/defaults_demo.adb` — rewritten on the
  config-v2 surface: framework constants, `Aclida.Defaults.Terminal_Width :=
  (Forced, 60)`, `Root.Set_Help_Layout` / `Set_Suggestion_Policy` plus their
  getters, `Root.Set_Translation_Function`, `Aclida_Cli_Config.
  Max_Suggestion_Input_Length`, exit codes.
- `libs/cli/examples/defaults_demo/src/defaults_demo_i18n.{ads,adb}` — **new**:
  the library-level `Rename_Options` callback (`Options:` → `Flags:`, otherwise
  `Compose_Identity`).
- `libs/cli/examples/defaults_demo/tests/defaults_demo.md` — rewritten.
- `libs/cli/examples/help_styles_demo/src/help_styles_demo_main.adb` —
  rewritten: 13 help roles from `Help.Default_Help_Styles`, 4 error roles from
  `Errors.Default_Error_Styles`, a three-role per-root override applied with
  `Set_Help_Styles`, the `(others => Aclida.Style.Default_Style)` recipe, and
  `Errors.Format_Error_Color (Err, Custom)`.
- `libs/cli/examples/help_styles_demo/tests/help_styles_demo.md` — rewritten.
- `libs/cli/examples/help_styles_demo/README.md`, `alire.toml`, `.gpr`;
  `libs/cli/examples/defaults_demo/alire.toml`, `.gpr`; `libs/cli/examples/
  README.md` §10 — comments / descriptions.
- `libs/cli/examples/showcase_app/src/showcase_app.adb`, `alire.toml` —
  comments only.

API usability findings:

- **Callback accessibility (expected, not a defect).** `Set_Translation_Function`
  stores an access value, so the callback must be library-level (ADR-0015).
  `defaults_demo` therefore needed a second compilation unit
  (`defaults_demo_i18n`); a "single-file" example cannot declare the callback in
  the main procedure. `showcase_app` already had the same shape, so this is
  consistent.
- `Default_Help_Styles` / `Default_Error_Styles` are functions, not constants
  (plan P12), so a library-level constant cannot capture them. Examples call
  them at run time; natural, but the type cannot be "renames"-ed.
- Setting one palette role is clean: `Custom : Help.Help_Styles :=
  Help.Default_Help_Styles; Custom.Literal := …;` — no need to fill 13 fields.
  The plain recipe `(others => Aclida.Style.Default_Style)` is a one-liner.
- `Get_Help_Layout (App).Indent` returns the `Help_Indent` subtype directly; no
  conversion is needed at a `Natural` parameter. Natural to read.
- The generated help text is not byte-observable from the example task (the
  library bodies are stale until `implementation`). The e2e goldens therefore
  assert markers (`Flags:`, `Help rendered with the per-root palette:`) rather
  than full help bodies; `validate` re-runs `gmake e2e` after implementation.
- `Aclida.Defaults.Terminal_Width` remains a mutable global; the demo assigns it
  before any help generation, as the spec requires.

No blocking question. No API workaround was needed.

## IMPLEMENTATION hand-over (2026-10-12) — BLOCKED on nine test-fixture defects

State: all §6 library bodies are written (`b429f7a`); the `.pot` is regenerated with the
new fixed msgids and the extractor/call-sites comments de-Config-ised (`68d5de5`).
`libs/cli` builds clean (`alr build`, `alr build --release`); `gmake trace-check-code`
is clean (52 files, 0 errors); the standard AUnit run is 2113 tests / 2104 pass / 9 fail,
0 unexpected errors; the same 9 fail on `uxstring` and `wide_wide_string` (no new
backend-specific failure, so `Compose_Identity` and the literals are portable). The
standard help-surface probe reports `help_layout=12 B`, `help_styles=1976 B` (both
`< 8192`). String handling changed (Compose_Identity, fixed literals, extractor), so the
backend run applies.

The nine failures are frozen-test defects, not library gaps — full evidence in
`questions.md` Q11: cap test uses a value option where the 30-column expectation needs a
flag; section-renderer probes target a section the root never emits; the env-title test
never enables `Show_Option_Env`/registers a standalone env entity; the rename test needs
build-time seam activation, which breaks the pre-existing occurrence rendered-help tests
that require build-time identity for arity; the three suggestion-policy tests build
names with `Natural'Image` (leading space) and expect quote-wrapped `stat1` while the
unknown-command fallback always emits a `help:` line; and the error-styles
`Argument_Name` sentinel is unobservable on an `Unknown_Command` error. Implementation
stopped there per the task escalation rule; docs and e2e were therefore not run.

## PROVE report (2026-10-12)

Scope: help, i18n, suggestions, errors and the root-command layout/styles/policy accessors.

### Flow-error gate (KI-039 comparison, the mandated oracle)

`tools/prove.sh cli -- -k --mode=flow` (gnatprove 15.1.0, default `standard` backend):

| tree | exit | unique `file:line:col: error:` | unique `(file, message)` |
|---|---|---|---|
| `track2/w2-integration` @ `448ca2f` | 1 | 943 | 300 |
| `track2/config-v2` tip (after these edits) | 1 | 943 | 300 |

`comm` on the `(file, message)` sets is empty on both sides: **no new flow error and none
removed**. The only raw `file:line` movement is in `aclida-cli-commands-root_command.ads/.adb`
and `aclida-cli-help-renderer.ads` (same messages, shifted line numbers). The flow error set did
NOT grow.

### Proof mode per unit

`gnatprove -P aclida_cli.gpr --no-subprojects -k --level=2 -u <units>`:

| unit | `446ec20` (pre-prove) | feature tip |
|---|---|---|
| `aclida-cli-suggestions.adb` | SPARK_Mode Off, not analysed | On; `Suggest_Command` 3/3 proved, `Suggest_Option` 3/3 proved |
| `aclida-cli-i18n.adb` | SPARK_Mode Off, not analysed | `Scan_Token` 23/23 proved; `Compose_Identity` 11/14 (Post proved) |
| `aclida-cli-help.adb` | 1 flow error (`E0004` volatile actual) | error discharged; no new unproved check |
| `aclida-cli-errors.adb` | SPARK_Mode Off | SPARK_Mode Off (no obligations) |
| `root_command` accessors | SPARK_Mode Off | SPARK_Mode Off (whole package; skipped) |

`llr_19_config.8`: both `Suggest_*` Posts proved. `llr_16_i18n.7`: `Scan_Token` Post proved; the
`Compose_Identity` Post proved (the anchor is on the `Post` in the spec).

### Unproved checks, justified

- `aclida-cli-i18n.adb:125/128/132: medium: precondition might fail` — the
  `Ada.Strings.Unbounded."&"` precondition `Length (Right) <= Natural'Last - Length (Left)`
  (standard backend: `String_Type = Unbounded_String`). The operands (`Template`, `Params (k)`,
  the accumulator) are unbounded `String_Type`, so the sum-fits-in-`Natural` precondition cannot
  be proved without adding a public `Pre` that would reject large inputs — a behaviour change.
  The LLR Post is proved; `Scan_Token`'s Post is the `--@covers llr_16_i18n.7` anchor.
- `distance-textual-damerau_levenshtein.adb:78/87/88/126` (overflow / loop invariant), in
  instantiation at `aclida-cli-suggestions.adb:23` — third-party `distance` crate generic,
  reachable only through the `SPARK_Mode => Off` `Edit_Distance*` islands. Out of feature scope.

No `pragma Assume`, no `pragma Annotate (GNATprove, …, Assume …)`, no suppressed check, no
`SPARK_Mode => Off` added to dodge a proof.

### Changes made (proof-enabling only; behaviour identical)

- `aclida-cli-help.adb` `Get_Arity_Description`: the volatile `Termicap.Capabilities.Get` call
  and the `Side_Effects` `Arity_Description` call are moved to assignment right-hand sides,
  against locals (`Caps`, `Result`), as SPARK RM 6.1.11 requires. Discharges the only flow
  error config-v2 introduced; `Result` is returned unchanged.
- `aclida-cli-help.ads`: `Arity_Description` declaration `with SPARK_Mode => Off` →
  `with Side_Effects` (body still Off). Declared Off it was not callable from SPARK; declared On
  it exposed the styling body's `Aclida.Style` global. `Side_Effects` is the idiom already used
  by `Get_Arity_Description` / `Get_Option_Arity_Description` (KI-039).
- `aclida-cli-suggestions.adb`: package body `SPARK_Mode` On with Off islands; the collection
  helpers are declared SPARK-On (`Always_Terminates`, `Post => Count <= Suggestion_Count'Last`)
  with Off bodies, so `Suggest_*` proves its Post from the count bound. The unnecessary
  `pragma Loop_Invariant (Insert_Pos = 0)` of the stopped worker was removed (proof of
  `Suggest_*` is unaffected).
- `aclida-cli-i18n.adb/.ads`: `Compose_Identity` and `Scan_Token` `SPARK_Mode => On`. `Scan_Token`
  became a bounded `while` loop with four loop invariants and a loop variant (no `First + 1`
  overflow); `Compose_Identity` became a `for` loop with a `Skip` counter and a no-params early
  return. Both rewrite the same algorithm; the 8 `aclida_compose_identity_tests` routines pass
  unchanged.

### Gates

- `gmake test`: exit 0 — `libs/cli` 2113 run / 0 failed / 0 unexpected; every other crate 0
  failed.
- `gmake trace-check-proof`: exit 0 — 52 files, 0 errors, 0 warnings (both proof anchors
  resolved).
