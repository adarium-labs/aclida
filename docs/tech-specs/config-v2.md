# Technical Specification: Runtime Configuration v2 (`Aclida.Defaults.Config` retired)

**Roadmap ID:** none — Track 2 design episode (decision A29 of
`workflow/track2-review-campaign/questions.md` on `track2/w2-review`),
amendment of `unified-defaults-config.md` (UNIFIED-DEFAULTS-CONFIG)
**Requirements:** `llr_19_config.1`–`.11` (FUNC-CONF-001..051), `llr_9_val`
(suggestion distance rule, FUNC-VAL-004 / FUNC-DIAG-008), `llr_16_i18n`
(FUNC-I18N-001..004, the published message inventory)
**ADR:** ADR-0037 (accepted — human design gate 2026-10-11, A1–A6)
**Date:** 2026-10-11
**Status:** Implemented (2026-10-11; bodies at `b429f7a`, A11 test/docs follow-up) — design gate 2026-10-11: A1–A5 take the recommended
options of Q1–Q5; A6 extends the scope to `Aclida.Defaults.Help_Styles`, §3.7 / §4.7
**Feature run state:** `workflow/config-v2/`

> Why a new document rather than an in-place edit: `unified-defaults-config.md`
> is the approved and implemented record of the 2026-05 consolidation (eight
> packages → one). Its central premise ("all framework code reads from
> `Aclida.Defaults.Config`", function-pointer string overrides) is what this
> design withdraws. Rewriting it in place would erase why the record existed.
> The help-extension v2 precedent (`help-extension-contract-v2.md` beside
> `help-pipeline-redesign.md`) is followed: the old spec gets a dated amendment
> banner pointing here, and this document is authoritative for everything it
> covers.

## 0. Decisions at a glance

| # | Decision (task `architecture.md`) | Conclusion |
|---|---|---|
| 1 | Package placement | No new unit. `Aclida.Defaults` (`aclida-defaults.ads/.adb`) shrinks to **constants + the terminal-width variable** (and loses its `with Aclida.Style`). The help-layout record `Help_Layout` and the help style palette `Help_Styles` (moved from `Aclida.Defaults`, A6) go in `Aclida.CLI.Help`, and the Help IR carries both. The suggestion policy record `Suggestion_Policy` goes in `Aclida.CLI.Suggestions`. All three are stored per root in `Aclida.CLI.Commands.Root_Command` with `Set_…`/`Get_…` subprograms. The error palette `Error_Styles` goes in `Aclida.CLI.Errors`, as an explicit parameter. One new Alire capacity variable, `Max_Suggestion_Input_Length`. |
| 2 | Type hierarchy / API shape | The `Defaults_Configuration` record, the `Config` variable, `String_Default_Func` and the 29 `*_Default` string functions are **deleted**. Framework texts have one override path: the i18n seam (`Set_Translation_Function`, ADR-0027), plus one new helper `Aclida.CLI.I18n.Compose_Identity` so an override-only callback is a few lines. The tunable numbers are **per-root, range-constrained records** (`Help_Layout`, `Suggestion_Policy`). Range subtypes make every in-range value legal, so an out-of-range state cannot be built (AoRTE). There are no access-to-function fields, and nothing is looked up by name. |
| 3 | String handling | No new `String_Type` surface. Every removed default string becomes a literal msgid at its call site, as the i18n inventory (§4.6 of `i18n.md`) already lists it. `Compose_Identity` scans `{N}` tokens. That is `Character_Type` work via `To_Wide_Wide_String`, the same idiom as `Suggestions.Distance_Limit`, so it is backend-portable by construction. It must be validated on `uxstring` and one wide backend. |
| 4 | SPARK strategy | Removing the access-to-function fields lets `Aclida.Defaults` drop its `SPARK_Mode => Off` record and variable. What remains is constants, a discriminated record variable, and `Resolved_Terminal_Width` (Termicap, an Off island as today). The renderer reads layout from the Help IR it is given, not from a global, so the SPARK-On renderer and builder lose a hidden global read. `Suggestions` takes its policy as a parameter, which makes it a pure function of its inputs. The proof boundary does not move outward; no unit leaves the proof scope. |
| 5 | Dependencies | None. One new `[configuration.variables]` entry in `libs/cli/alire.toml` (a capacity, llr_19_config.10 class). |
| 6 | Open questions | Q1–Q5 answered at the design gate (A1–A5, the recommended options) and scope extended by A6 (`Help_Styles`); see §11. No question is open. |

## 1. Problem statement (verified)

The W3-RE audit, re-reviewed on `track2/w3-re` `5e629f4` (see
`workflow/track2-review-campaign/W3-RE-report.md` on that branch and
`workflow/config-v2/notes.md`), established that `Aclida.Defaults.Config`
promises a runtime-tunable surface the framework does not honour.

* **40 fields.** 13 are consumed at run time: `Terminal_Width` (through
  `Resolved_Terminal_Width`), the 9 section titles, `Deprecated_Label`,
  `Builtin_Help_Description` and `Builtin_Version_Description`. 27 are not.
  (`notes.md` says 28; enumerating the record gives 27.) The 27 fall into
  three groups:
  * never referenced: `Indent`, `Option_Width`, `Definition_List_Gap`,
    `Width_Cap_Percent`, `Prefix_Usage`, `Tag_Options`, `Tag_Command`,
    `Annotation_Env_Sensitive`, `Annotation_Env_Allow_Empty`, the five
    `Msg_*`, `Builtin_Help_Long`, `Builtin_Version_Long`;
  * read only on the translation-installed branch: the five
    `Annotation_Default/Allowed/Env` prefixes and suffixes (renderer ~262–345);
  * frozen into package constants at elaboration: `Max_Levenshtein_Distance`
    and `Max_String_Length` (`aclida-cli-suggestions.ads:34,40`);
    `Max_Suggestions`, `Max_Error_Length` and `Max_Substitutions`
    (`aclida-cli-errors.ads:54-60`); `Max_Completion_Items`
    (`aclida-cli-completion.ads:117`).
* **Dead constants.** `Errors.Max_Error_Length`, `Errors.Max_Substitutions`
  and `Completion.Max_Completion_Items` have no use at all. `Suggestions`
  ignores `Config.Max_Suggestions` and reads `Default_Max_Suggestions`.
* **Two override paths for the same text, which conflict.** The i18n design
  (`i18n.md` §4.4, decision D4) takes the **msgid from the active `Config`
  value**. If an application sets `Config.Title_Options` to `"Flags:"`, the
  msgid becomes `"Flags:"`, the host catalogue (extracted from the published
  `"Options:"`) no longer matches, and translation silently stops for that
  string. `i18n.md` §4.4 already admits the application "must
  publish/re-extract accordingly". Two mechanisms for one concern, where using
  one breaks the other, is the defect class this design removes.
* **Hidden global reads in SPARK units.** `Help.Builder` and `Help.Renderer`
  are `SPARK_Mode => On`, yet they read a global record of access-to-function
  values. That is a SPARK-excluded construct (`unified-defaults-config.md`
  §7.1), which they reach only through Off islands.

## 2. Framework survey

Reference clones: `existing/frameworks/` (read-only). Abbreviations:
`clap/` = `clap/clap_builder/src/`, `click/` = `click/src/click/`, `CL` =
`picocli/src/main/java/picocli/CommandLine.java`, `oa/` =
`optparse-applicative/src/Options/Applicative/`.

| Concern | clap | click | cobra | picocli | optparse-applicative |
|---|---|---|---|---|---|
| Layout numbers | Indent (TAB = 2) and next-line indent are **constants** (`clap/output/mod.rs:21-23`, `help_template.rs:1081`). Term column = longest term + TAB, per section (`help_template.rs:472-501`). `term_width` / `max_term_width` are **per-Command builder** settings read at render time (`builder/command.rs:1402,1440`). | `HelpFormatter(indent_increment=2, width, max_width)` is built **at render time** from the Context (`formatting.py:118-131`, `core.py:561-572`). `col_max=30` and `col_spacing=2` are per-call defaults (`formatting.py:210-229`). | None in cobra. Layout is pflag's `FlagUsages()`, called from the template (`command.go:1962`). | `usageHelpWidth` and `longOptionsMaxWidth` are **per-command** setters inherited by subcommands (`CL:7743-7745, 8520`). Table indent 2 is hard-coded (`CL:16453`). | `prefColumns`, `prefTabulateFill` (24) and `prefBriefHangPoint` are fields of **one immutable prefs record** passed to `execParser` (`oa/Types.hs:128-142`, `oa/Builder.hs:563-597`). |
| Help texts ("Usage:", tags, titles, annotations) | Hard-coded (`output/usage.rs:47`, `help_template.rs:407-433, 780-850`). Per-command setters: `help_template`, `override_usage`, `next_help_heading`. | All through gettext `_()` (`formatting.py:156`, `core.py:1170, 3015-3018`). `options_metavar` is a kwarg. | A Go template per command, inherited (`command.go:1942-1970`, `SetUsageTemplate` :318). | Defaults overridable by annotation, setter **or ResourceBundle key** (`CL:7754-7760, 8159-8163`). The bundle is propagated to subcommands (`CL:6593`). | Hard-coded (`oa/Help/Core.hs:309, 392, 415`). |
| Error texts | Hard-coded. The `ErrorFormatter` type is swappable (`clap/error/format.rs`). | All through gettext `_()` (`exceptions.py:50-223`). | Hard-coded. Per-command `SetFlagErrorFunc` and `SetErrPrefix` (`command.go:328, 376`). | Hard-coded. A handler can be replaced (`CL:14538-15048`). | Hard-coded. `ParserFailure` is data the caller may render itself (`oa/Extra.hs:198-264`). |
| Suggestion thresholds | Jaro > 0.7, fixed (`parser/features/suggestions.rs:19-21`). | difflib n=3, cutoff 0.6, fixed (`parser.py:363`). | `SuggestionsMinimumDistance` (default 2) and `DisableSuggestions` are **per-command public fields** (`command.go:253-259`). | Cosine on 2-grams, top 3, fixed (`CL:18540-18550`). | Edit distance < 3, fixed (`oa/Extra.hs:283-303`). |
| Built-in help/version names | No rename. `disable_help_flag` / `disable_version_flag` **per Command**, then a user `Arg` with `ArgAction::Help` (`builder/command.rs:1490, 1609`). | `help_option_names` context setting, inherited (`core.py:385-392`). | `InitDefaultHelpFlag` skips if the user pre-defined `help` (`command.go:1219`). | Opt-in `mixinStandardHelpOptions`, else user `@Option(usageHelp=true)` (`CL:4663, 7262`). | Nothing built in. The user adds `helper` / `helperWith` (`oa/Extra.hs:50-70`). |
| Completion item cap | none found | none | none | none | none |
| Global mutable config? | No. Per-Command fields; only global *args* propagate. | No. Context, inherited when unset. | Mixed. Three package-level booleans (`cobra.go:52-62`) plus per-Command fields. | No. Per-command spec, cascaded. | One **immutable** record passed explicitly. |

**What the survey says for Aclida:**

1. **Texts go through one replacement mechanism.** For click that is gettext
   (help and errors); for picocli it is the ResourceBundle (help). No surveyed
   framework has both a per-string override record and a translation
   catalogue. Aclida already has the catalogue seam (ADR-0027). The string
   fields are the duplicate.
2. **Layout numbers are few and read at render time.** Only indent, column
   gap, overall width and the left-column cap are tuned anywhere, and they live
   on the command/parser object or an explicitly passed record. None of the
   five frameworks uses a mutable process global.
3. **Suggestion thresholds are fixed constants everywhere except cobra**, which
   exposes them per command. A per-root policy follows cobra and costs one
   record.
4. **Nobody renames the built-in `--help`.** The idiom is to disable the
   built-in and declare your own flag. A global "long name" string is not
   prior art.
5. **No completion item cap exists anywhere.** The shells page their own
   candidate lists.

## 3. Field table (the decision, field by field)

Legend: **wire** = a consumer reads it at run time through the new per-root
surface (§4). **remove** = the field disappears; the column says what replaces
the customisation. **keep** = still a run-time value with the same semantics.
LLR ids refer to `requirements/llr/llr_19_config.yaml` unless prefixed.

### 3.1 Help layout (`llr_19_config.3`)

| Field | Decision | Consumer(s) / replacement | LLR change | Test |
|---|---|---|---|---|
| `Terminal_Width` | **keep**, as the variable `Aclida.Defaults.Terminal_Width : Terminal_Width_Config` (the record that held it is deleted) | `Resolved_Terminal_Width` → default `Width` of `Generate_Help` / `Build_Help_Document` / diagnostics rendering (unchanged, ADR-0016) | .2 / .4: rename `Config.Terminal_Width` → `Terminal_Width` | existing `Test_Config_Terminal_Width_Reaches_Help`, renamed |
| `Indent` | **wire** → `Help_Layout.Indent : Help_Indent` (0 .. 16) | `Help.Renderer` / `Help.List_Layout`: every two-column and annotation indent reads `Document.Layout.Indent`. The `Indent : Natural := 2` parameter defaults at `renderer.adb:782,905,949,1035,1081` and `list_layout.adb:408` are removed | .3 rewritten | `Test_Help_Layout_Indent_Reaches_Help`: set 7, observe 7 leading spaces on an option row; restore 2, observe 2 |
| `Option_Width` | **remove** | The left column is sized from content, capped by `Left_Column_Cap_Percent` (`renderer.adb:697-720`); a fixed "option width" has no meaning in that layout. clap / click / optparse-applicative's analogous knob is the cap, which is wired below | .3 drops it | none (removal; compile-time absence) |
| `Definition_List_Gap` | **wire** → `Help_Layout.Column_Gap : Help_Column_Gap` (1 .. 8) | Renderer / list layout: the `Gap : constant Natural := 2` locals at `renderer.adb:752,787,910,1040` read `Document.Layout.Column_Gap` | .3 rewritten | `Test_Help_Layout_Gap_Reaches_Help`: gap 5 moves the description column by +3 |
| `Width_Cap_Percent` | **wire** → `Help_Layout.Left_Column_Cap_Percent : Help_Cap_Percent` (10 .. 90) | `Measure_Definition_Width` (`renderer.adb:698`, `list_layout.adb:377`, today the literal `40`) | .3 rewritten | `Test_Help_Layout_Cap_Reaches_Help`: a 30-column option name at width 80 is truncated to the cap at 20 % and not at 60 % |

### 3.2 Help strings (`llr_19_config.5`, `.6`)

Every row below: **remove**. The msgid is the published literal at the call
site, and the replacement is the i18n seam (`Set_Translation_Function`, with
`Compose_Identity` for pass-through, §4.3). "Was consumed" marks the fields a
removal changes for an application that overrode them.

| Field | Was consumed? | Msgid / ctxt after removal (inventory `i18n.md` §4.6) | LLR change |
|---|---|---|---|
| `Title_Options` | yes (builder:697) | `Options:` / `section-title` | .5 deleted; inventory owned by `llr_16_i18n` |
| `Title_Arguments` | yes (:842) | `Arguments:` / `section-title` | idem |
| `Title_Commands` | yes (:1189) | `Commands:` / `section-title` | idem |
| `Title_Topics` | yes (:1420) | `Topics:` / `section-title` | idem; REQ-TOPIC-006 tag moves to the literal |
| `Title_Environment` | yes (:1328) | `Environment variables:` / `section-title` | idem |
| `Title_Exit_Status` | yes (:1383) | `Exit status:` / `section-title` | idem (REQ-EXIT-007) |
| `Title_Examples` | yes (:1132) | `Examples:` / `section-title` | idem |
| `Title_See_Also` | yes (builder) | `See Also:` / `section-title` | idem |
| `Title_Inherited_Options` | yes (:801) | `Inherited Options:` / `section-title` | idem |
| `Tag_Options` | no (literal `[OPTIONS]`, :975) | `[OPTIONS]` / `usage-tag` | idem |
| `Tag_Command` | no (:986) | `[COMMAND]` / `usage-tag` | idem |
| `Prefix_Usage` | no (literal `Usage:`, :962) | `Usage:` / `usage-prefix` | idem |
| `Annotation_Default_Prefix` | translator branch only | template `[default: {0}]` / `annotation`, now a literal in `Help.Renderer` | .6 deleted |
| `Annotation_Default_Suffix` | idem | part of `[default: {0}]` | idem |
| `Annotation_Allowed_Prefix` | idem | `Allowed: {0}` / `annotation` | idem |
| `Annotation_Env_Prefix` | idem | `[env: {0}{1}]` / `annotation` | idem |
| `Annotation_Env_Suffix` | idem | part of `[env: {0}{1}]` | idem |
| `Annotation_Env_Sensitive` | no | `, sensitive` / `annotation` (already a literal) | idem |
| `Annotation_Env_Allow_Empty` | no | `, empty value accepted` / `annotation` (already a literal) | idem |
| `Deprecated_Label` | yes (builder:1071, renderer, list_layout:353) | `DEPRECATED` / `annotation` | idem |

### 3.3 Error thresholds and strings (`llr_19_config.7`, `.8`)

| Field | Decision | Consumer(s) / replacement | LLR change | Test |
|---|---|---|---|---|
| `Max_Levenshtein_Distance` | **wire** → `Suggestion_Policy.Max_Distance : Suggestion_Distance` (0 .. 8; 0 disables suggestions) | `Suggestions.Suggest_Command` / `Suggest_Option` / `Distance_Limit` take a `Policy` parameter. `Root_Command` passes `Get_Suggestion_Policy (Root)` at report time (`Add_Suggestions`, `root_command.adb:506-515`, and the unknown-command path). The package constant `Suggestions.Max_Distance` is deleted | .8 rewritten; `llr_9_val` (FUNC-VAL-004) "at most 3" → "at most the root's maximum distance (default 3)" | `Test_Suggestion_Policy_Distance_Reaches_Report`: policy distance 0 → `statuz` gets no suggestion; default → `status` |
| `Max_Suggestions` | **wire** → `Suggestion_Policy.Max_Count : Suggestion_Count` (0 .. 16) | `Suggestions` sizes its result `Suggestion_Array (1 .. Policy.Max_Count)` on the stack; the bound is a range subtype, so no caller-fed buffer exists. `Errors.Max_Display_Suggestions` is deleted: Errors displays the suggestions it is given, and the producer caps them | .8 rewritten | `Test_Suggestion_Policy_Count_Reaches_Report`: 4 equidistant candidates, count 2 → 2 listed |
| `Max_Error_Length` | **remove** | No consumer; error text is an unbounded `String_Type` | .8 drops it | none |
| `Max_Substitutions` | **remove** | No consumer; templates are not substituted by the framework (D4) | .8 drops it | none |
| `Max_String_Length` | **remove from runtime**; it becomes the compile-time capacity `Aclida_Cli_Config.Max_Suggestion_Input_Length` (default 256, range 16 .. 4096) | It is the `Max_Length` generic formal of the `Distance.Textual.Damerau_Levenshtein` instantiation (`suggestions.adb:22-27`), fixed at instantiation. A run-time field could never have reached it | .8 drops it; .10 lists the new variable | existing threshold-constant test retargeted at the generated constant |
| `Msg_Unknown_Command` … `Msg_Relationship_Violation` (5) | **remove** | No consumer. Error factories already use the published msgids (`errors.adb:302-431`, `root_command.adb:2181,5367`, inventory §4.6.F–H). Replacement: the i18n seam | .7 deleted | none (the i18n suite already covers callback reach on error msgids) |

### 3.4 Completion and built-ins (`llr_19_config.9`, `.11`)

| Field | Decision | Consumer(s) / replacement | LLR change | Test |
|---|---|---|---|---|
| `Max_Completion_Items` | **remove** (Q5) | Never used. `Completion_Result.Items` is an unbounded formal vector (`06-shell-completion.md`). No surveyed framework caps candidates; shells page them. A dynamic provider that wants a cap truncates its own list | .9 deleted | none |
| `Builtin_Help_Long` | **remove** (Q2) | Hard-coded `help` in eight places (`root_command.adb:494,667,693,819,833`, `command-options.ads:226`, serialization roles, `help-builder.adb:615`); renaming is a parser + completion + IR change, not a string. Instead the builder reads the long name **from the root's built-in flag object** (`Args.Get_Long_Name (Root.Help_Flag)`), so help cannot diverge from what the parser accepts. A rename/disable feature, if wanted, is a separate per-root roadmap item (clap `disable_help_flag` idiom) | .11 rewritten: "the help builder shall display the long names of the built-in flags the parser accepts" | `Test_Builtin_Long_Names_Match_Parser`: rendered `--help` / `--version` equal the flag objects' long names |
| `Builtin_Version_Long` | **remove** (Q2) | idem (`version`) | idem | idem |
| `Builtin_Help_Description` | **remove** | Was consumed (builder:617) as msgid. Becomes the literal `Display this help message and exit` / `builtin-description`. Replacement: the i18n seam | .11 rewritten | covered by the i18n inventory test |
| `Builtin_Version_Description` | **remove** | idem (`Display version information and exit`) | idem | idem |

### 3.5 Counts

`Config` (40 fields):

| Decision | Count | Fields |
|---|---|---|
| **wire** | 5 | `Indent`, `Definition_List_Gap`, `Width_Cap_Percent`, `Max_Levenshtein_Distance`, `Max_Suggestions` |
| **keep** | 1 | `Terminal_Width` (its enclosing record is deleted) |
| **remove** | 34 | 29 string fields, plus `Option_Width`, `Max_Error_Length`, `Max_Substitutions`, `Max_Completion_Items`, `Max_String_Length` (the last becomes a compile-time capacity) |

`Help_Styles` (20 fields, §3.7):

| Decision | Count | Fields |
|---|---|---|
| **per root** (help palette, copied into the help document) | 13 | `Section_Header`, `Usage_Prefix`, `Literal`, `Placeholder`, `Placeholder_Delimiter`, `Command_Name`, `Required_Marker`, `Default_Annotation`, `Allowed_Annotation`, `Env_Annotation`, `Deprecated_Annotation`, `Number_Value`, `String_Value` |
| **explicit parameter** (error palette of `Errors.Format_Error_Color`) | 3 (+ `Command_Name` duplicated) | `Error_Message`, `Argument_Name`, `Suggestion_Valid` |
| **remove** | 4 | `Error_Hint`, `Suggestion_Invalid`, `Example_Code`, `Hyperlink` |

### 3.6 Non-field surface removed with the record

* `type String_Default_Func`, `type Defaults_Configuration`, `Config`.
* The 29 `*_Default` string functions (`Title_Options_Default` …
  `Builtin_Version_Description_Default`).
* `type Defaults_Category`: referenced only by `llr_19_config.1`, and used for
  "future introspection" that never came (`unified-defaults-config.md` §11 Q1).
* Constants with no remaining consumer: `Default_Option_Width`,
  `Default_Max_Error_Length`, `Default_Max_Substitutions`,
  `Default_Max_Completion_Items`, `Default_Max_String_Length` (now in Alire).
* Package constants that froze `Config`: `Suggestions.Max_Distance`,
  `Suggestions.Max_Suggestions`, `Suggestions.Max_String_Length` (now the Alire
  constant), `Errors.Max_Display_Suggestions`, `Errors.Max_Error_Length`,
  `Errors.Max_Substitutions`, `Completion.Max_Completion_Items`.

**Kept in `Aclida.Defaults`:** `Terminal_Width_Mode`, `Terminal_Width_Config`,
`Default_Terminal_Width`, `Default_Wide_Terminal_Width`,
`Resolved_Terminal_Width`, the new variable `Terminal_Width`, `Default_Indent`
(2), `Default_Column_Gap` (2, renamed from `Default_Definition_List_Gap`),
`Default_Left_Column_Cap_Percent` (40, renamed from
`Default_Width_Cap_Percent`), `Default_Max_Levenshtein_Distance` (3),
`Default_Max_Suggestions` (3), the exit codes and `Is_Reserved_Exit_Code`.
`Help_Styles_Configuration`, `Default_Help_Styles` and the `Help_Styles`
variable leave the package (A6, §3.7).

### 3.7 Help styles (`Aclida.Defaults.Help_Styles`, scope extension A6)

`Help_Styles : Help_Styles_Configuration` is the second process-wide mutable
record in `Aclida.Defaults` (`aclida-defaults.ads:269-300`). It was introduced
by `help-styles-defaults.md`, has no owning LLR, and is initialised at
elaboration to `Default_Help_Styles`. Consumers were verified with
`grep Help_Styles.<field>` over `libs/cli/src`:

* help: `help-builder.adb`, `help-renderer.adb`, `help-list_layout.adb`, and
  `help.adb` (inside `Get_Arity_Description`);
* errors: `errors.adb:74, 151-153`, i.e. `Build_Error_Buffer` /
  `Build_Suggestions_Buffer`, reached only from the standalone
  `Errors.Format_Error_Color` (`Format_Error` renders the same buffer without
  colour).

The `Run`-path diagnostics renderer (`aclida-cli-diagnostics-rendering.adb:36-45`)
does **not** read `Help_Styles`; it has its own fixed palette.

Decision rule (A6, consistent with A1): a style that colours **help** becomes
a field of a per-root palette, copied into the help document at build like
`Help_Layout`. A style that colours the **standalone error formatter** cannot
be per root, because `Errors.Format_Error_Color (Error)` has no root. It
becomes an explicit parameter with a default, so no global remains. A style
nothing reads is removed. Neither the translation seam nor the renderer v2
facade replaces a style, but v2 section renderers receive the palette through
the facade (`Styles_Of`).

| Field | Decision | Consumer(s) after the change | Default (unchanged bytes) | Test |
|---|---|---|---|---|
| `Section_Header` | **per root** → `Help_Styles.Section_Header` | builder (header labels, `builder.adb:911,933,961`), renderer section titles | bold | `Test_Help_Styles_Section_Header_Reaches_Help` |
| `Usage_Prefix` | **per root, newly wired**: the builder styles `Usage:` with it instead of `Section_Header` (`builder.adb:959-962`), matching clap's separate `usage` style | builder usage line | bold (same as `Section_Header`, so default output is byte-identical) | `Test_Help_Styles_Usage_Prefix_Reaches_Help` |
| `Literal` | **per root** | builder usage tags (`:974-979`), renderer and list layout env names | bright blue + bold | `…_Literal_…` |
| `Placeholder` | **per root** | builder (`:1022, 1026`), renderer (`:470`), list layout (`:235`) | bright magenta | `…_Placeholder_…` |
| `Placeholder_Delimiter` | **per root** | builder (`:967-969, 1021-1023`) | bright yellow | covered by the placeholder test |
| `Command_Name` | **per root** (help) **and** an `Error_Styles` field (errors) | builder (`:900, 965, 990`), renderer; `errors.adb:152` | bright blue + bold | help: `…_Command_Name_…`; errors: `Test_Error_Styles_Parameter` |
| `Required_Marker` | **per root**. `Get_Arity_Description` gains a `Required_Marker : Aclida.Style.Style_Type` parameter, defaulting to the default palette, which the builder passes from its snapshot | `help.adb:427, 480` | yellow + bold | `…_Required_Marker_…` |
| `Default_Annotation` | **per root** | renderer (`:262-278`) | dim | `…_Annotation_…` (one test, four fields) |
| `Allowed_Annotation` | **per root** | renderer, list layout (`:87, 211, 241`) | dim | idem |
| `Env_Annotation` | **per root** | renderer (`:340-357`) | dim | idem |
| `Deprecated_Annotation` | **per root** | renderer, list layout (`:361`) | yellow + bold | idem |
| `Number_Value` | **per root** | builder (`:915`), renderer, list layout | yellow | `…_Value_Styles_…` |
| `String_Value` | **per root** | renderer, list layout | green | idem |
| `Error_Message` | **explicit parameter** → `Errors.Error_Styles.Error_Message` | `Build_Error_Buffer` header | red + bold | `Test_Error_Styles_Parameter` |
| `Argument_Name` | **explicit parameter** → `Error_Styles.Argument_Name` | `Build_Error_Buffer` | bright magenta | idem |
| `Suggestion_Valid` | **explicit parameter** → `Error_Styles.Suggestion` | `Build_Suggestions_Buffer` | green | idem |
| `Error_Hint` | **remove** | Never read. The help-hint line it would colour is being deleted (A30) | — | none |
| `Suggestion_Invalid` | **remove** | Never read; no renderer shows the rejected token in a separate style | — | none |
| `Example_Code` | **remove** | Never read. Examples render unstyled. An application that wants styled examples installs a section renderer (`Set_Section_Renderer`, ADR-0036) and styles its `Terminal_Buffer` | — | none |
| `Hyperlink` | **remove** | Never read; no help element emits OSC 8 links. It returns with the feature that emits links | — | none |

No LLR names any `Help_Styles` field (searched `requirements/`). The palette
therefore gets **new** statements (§6).

## 4. The design

### 4.1 Shape of the tunables (recommended option of Q1: per-root records)

```ada
--  Aclida.CLI.Help (public part, beside Help_Document)
subtype Help_Indent      is Natural range 0 .. 16;
subtype Help_Column_Gap  is Positive range 1 .. 8;
subtype Help_Cap_Percent is Positive range 10 .. 90;

type Help_Layout is record
   Indent                  : Help_Indent      := Aclida.Defaults.Default_Indent;
   Column_Gap              : Help_Column_Gap  := Aclida.Defaults.Default_Column_Gap;
   Left_Column_Cap_Percent : Help_Cap_Percent := Aclida.Defaults.Default_Left_Column_Cap_Percent;
end record;

Default_Help_Layout : constant Help_Layout := (others => <>);

--  Read by section renderers (ADR-0036 facade) and the default renderer.
function Layout_Of (Document : Help_Document) return Help_Layout
with Pre => Is_Built (Document);

--  Aclida.CLI.Suggestions
subtype Suggestion_Distance is Natural range 0 .. 8;
subtype Suggestion_Count    is Natural range 0 .. 16;

type Suggestion_Policy is record
   Max_Distance : Suggestion_Distance := Aclida.Defaults.Default_Max_Levenshtein_Distance;
   Max_Count    : Suggestion_Count    := Aclida.Defaults.Default_Max_Suggestions;
end record;

Default_Suggestion_Policy : constant Suggestion_Policy := (others => <>);

function Suggest_Command
  (Input : String_Type; Valid_Commands : String_Array; Policy : Suggestion_Policy := Default_Suggestion_Policy)
   return Suggestion_Array
with Post => Suggest_Command'Result'Length <= Policy.Max_Count;
--  idem Suggest_Option

--  Aclida.CLI.Commands.Root_Command
procedure Set_Help_Layout (Root : Root_Command_Access; Layout : Aclida.CLI.Help.Help_Layout);
function  Get_Help_Layout (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Layout;
procedure Set_Suggestion_Policy (Root : Root_Command_Access; Policy : Aclida.CLI.Suggestions.Suggestion_Policy);
function  Get_Suggestion_Policy (Root : Root_Command_Access) return Aclida.CLI.Suggestions.Suggestion_Policy;
```

Why records with range subtypes and not setters per number: the subtypes are
the whole contract. Every value of the record type is a valid configuration,
so the setters need no `Pre`, the renderer needs no defensive clamp, and an
out-of-range value is rejected at the application's own assignment, where the
application's proof obligation sits (AoRTE: callers prove). This matches
`Options_Format_Config` / `Set_Options_Format_Config` and `Terminal_Width_Config`
(ADR-0016), the two existing tunable records.

The bounds are chosen so every combination is renderable. `Indent ≤ 16` plus
`Gap ≤ 8` is under the narrowest supported width once the left column is
capped. When `Indent + Left_Width + Gap ≥ Width`, the existing
`Max_Left > Width` clamp and the new-line placement rule
(`llr_12_help.15`, "Annotations") apply, and the row wraps under the
description column. Cross-field coupling with `Width` is therefore handled by
the layout algorithm, not by a precondition. `Width` is a per-call parameter
and cannot be known when the layout is set.

### 4.2 Read time and interaction with explicit parameters

| Value | Read when | Explicit parameter interaction |
|---|---|---|
| `Terminal_Width` (global) | On each evaluation of `Resolved_Terminal_Width`, i.e. once per `Generate_Help` / `Build_Help_Document` call and per diagnostic render (unchanged, ADR-0016) | `Generate_Help (Width => N)` wins. The global is only the default expression |
| `Help_Layout` (per root) | **Snapshotted once** into the Help IR by `Build_Help_Document` (`Help_Document_IR.Layout`, beside `Width`). The renderer and section renderers read `Layout_Of (Document)` | No per-call parameter. A layout set after the document is built does not affect that document (same rule as `Width`). Internal `Indent : Natural := 2` parameter defaults are removed, so no call site can bypass the snapshot |
| `Help_Styles` (per root) | **Snapshotted once** into the Help IR by `Build_Help_Document` (`Help_Document_IR.Styles`), together with `Layout`. The builder styles from the snapshot; the renderer and section renderers read `Styles_Of (Document)` | No per-call parameter. Capabilities (colour or not) are still detected at render time, as today; the palette only chooses *which* style |
| `Error_Styles` (parameter) | On each `Format_Error_Color (Error, Styles)` call | The parameter defaults to `Default_Error_Styles` |
| `Suggestion_Policy` (per root) | At report time: each time `Run` (or an unknown-command / unknown-option path) computes suggestions, it reads `Get_Suggestion_Policy (Root)` | A direct caller of `Suggestions.Suggest_*` passes a policy or gets `Default_Suggestion_Policy` |

### 4.3 Framework texts: one override path

The texts the deleted fields carried are customised through the existing seam:

```ada
function App_Texts (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
begin
   if Request.Kind = Aclida.CLI.I18n.Message_Contextual
     and then Request.Msgctxt = "section-title"
     and then Request.Msgid = "Options:"
   then
      return To_String_Type ("Flags:");
   end if;
   return Aclida.CLI.I18n.Compose_Identity (Request);   --  new helper
end App_Texts;
...
Root.Set_Translation_Function (App, App_Texts'Access);
```

**New helper `Aclida.CLI.I18n.Compose_Identity (Request) return String_Type`.**
It returns `Msgid` (or, for `Message_Plural`, `Msgid` when `N = 1`, else
`Msgid_Plural`), with every `{k}` token replaced by `Params (k + 1)` for
`k < Param_Count`. Unknown or out-of-range tokens are copied verbatim, so the
function is total.

It is needed because installing **any** callback switches templated messages
to the D4 template path, where the framework does not substitute `{N}`. Without
the helper, an application that only wanted to rename one title would have to
reimplement substitution for the whole inventory. With it, the override-only
callback is the few lines above. The helper is pure and `SPARK_Mode => On`
(bounded index loop over `To_Wide_Wide_String`).

The documented consequence (already true of D4, restated for the migration
note): with a callback installed, envelope annotations (`[default: …]`,
`[env: …]`) are styled as one span instead of per fragment.

`i18n.md` §4.4 is amended. Its "templates are derived from the active Config
fragments" paragraph is replaced by "templates are the published literals of
§4.6". `Help.Renderer`'s translator branch builds the template from literals,
so the msgid set becomes fixed and extractable, and
`libs/cli/po/aclida_cli.pot` stops depending on run-time state.

### 4.4 Thread safety and elaboration

* **Per-root records** inherit `Root_Command`'s existing posture: not
  synchronised, one root per task. Two roots in one process (the test suite,
  or a tool hosting two CLIs) no longer share layout or suggestion state. The
  `Saved := Config; …; Config := Saved` pattern in the tests disappears.
* **`Aclida.Defaults.Terminal_Width`** is the **only** process global left
  (A4). It stays unsynchronised: "assign during start-up, before the first
  `Run` or `Generate_Help`; concurrent mutation is unsupported". This is the
  existing statement in the package header, unchanged. `Help_Styles` stops
  being a global (A6).
* **Elaboration:** no package constant may capture a run-time value any more.
  The defect class "frozen at elaboration" disappears structurally because no
  `constant … := Aclida.Defaults.<variable>` remains. The record defaults use
  static constants only. `Terminal_Width` is initialised in its declaration
  (`:= Default_Terminal_Width`). The body keeps only `Resolved_Terminal_Width`,
  so `Elaborate_Body` is no longer required (the `ads` task may keep it
  harmlessly). A root's palette is initialised at `New_Root_Command` from
  `Default_Help_Styles`, which is a function call at run time, not at
  elaboration.

### 4.5 SPARK

| Unit | Before | After |
|---|---|---|
| `Aclida.Defaults` | Hybrid. `Config` and `String_Default_Func` are SPARK-excluded | Spec SPARK-compatible. `Terminal_Width` is an ordinary global, so readers declare `Global => (Input => Aclida.Defaults.Terminal_Width)`. `Resolved_Terminal_Width` body stays an Off island (Termicap) |
| `Help.Builder` / `Help.Renderer` (On) | Hidden reads of `Config.*.all` and of the `Help_Styles` global | Layout and palette are fields of the IR the unit already receives, and texts are literals, so the islands created only for `Config` reads are deleted and no global read remains |
| `Errors` | Reads the `Help_Styles` global | Pure in its `Styles` parameter |
| `Suggestions` | Package constants captured from a global | Pure functions of `(Input, Candidates, Policy)`. `Post` bounds the result length by `Policy.Max_Count` |
| `I18n.Compose_Identity` | n/a | On; total; no `Pre` needed |

No unit leaves the proof scope, and the `libs/cli` GNATprove status (KI-039)
is unaffected. The prove task, if run, re-proves `Suggestions` and the
renderer islands it touches.

### 4.6 Backend portability

* Literal msgids use `To_String_Type ("…")`, the existing idiom.
* `Compose_Identity` scans for `{`, digits and `}` on
  `To_Wide_Wide_String (Msgid)` and rebuilds through `To_String_Type`, the same
  idiom as `Suggestions.Distance_Limit`. It must not use `Character` indexing on
  `String_Type`.
* Layout numbers are display columns (`llr_12_help.15`), so no new width
  arithmetic is introduced.
* Validate once on `uxstring` and once on `wide_wide_string` (AGENTS.md
  § Backend portability).

### 4.7 Style palettes (A6)

```ada
--  Aclida.CLI.Help (moved from Aclida.Defaults; renamed, 13 fields)
type Help_Styles is record
   Section_Header, Usage_Prefix, Literal, Placeholder, Placeholder_Delimiter,
   Command_Name, Required_Marker, Default_Annotation, Allowed_Annotation,
   Env_Annotation, Deprecated_Annotation, Number_Value, String_Value : Aclida.Style.Style_Type;
end record;

--  The opinionated palette of help-styles-defaults.md, unchanged values.
function Default_Help_Styles return Help_Styles;

--  ADR-0036 facade: section renderers style their Terminal_Buffer from it.
function Styles_Of (Document : Help_Document) return Help_Styles
with Pre => Is_Built (Document);

function Get_Arity_Description
  (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type := Default_Help_Styles.Required_Marker)
   return String_Type
with Side_Effects;                       --  idem Get_Option_Arity_Description

--  Aclida.CLI.Commands.Root_Command
procedure Set_Help_Styles (Root : Root_Command_Access; Styles : Aclida.CLI.Help.Help_Styles);
function  Get_Help_Styles (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Styles;
--  New_Root_Command initialises the root's palette to Default_Help_Styles.

--  Aclida.CLI.Errors
type Error_Styles is record
   Error_Message, Command_Name, Argument_Name, Suggestion : Aclida.Style.Style_Type;
end record;
function Default_Error_Styles return Error_Styles;   --  today's values
function Format_Error_Color
  (Error : CLI_Error; Styles : Error_Styles := Default_Error_Styles) return String_Type;
```

* **Plain output for one application.** `Set_Help_Styles (App, (others =>
  Aclida.Style.Default_Style))` replaces the former "assign every global field
  to `Default_Style`" recipe. Capability-driven suppression (`NO_COLOR`, no
  TTY) is unchanged, because it lives in `Aclida.Style.Render`.
* **Contract.** Every `Style_Type` value is valid, so the setters need no
  `Pre`. That is AoRTE by construction.
* **Name.** The type is called `Help_Styles`: the `Configuration` suffix
  belonged to the global-variable design.
* **Out of scope, recorded as a follow-up, not a gate question.** The
  `Run`-path diagnostics renderer keeps its private fixed palette
  (`diagnostics-rendering.adb:36-45`), as it does today. Theming `Run`
  diagnostics is a new capability, not a migration of an existing knob.

## 5. Migration note (to be added to `docs/features.md`)

> **config-v2 (pre-release, breaking).** `Aclida.Defaults.Config`,
> `Defaults_Configuration`, `String_Default_Func`, `Defaults_Category` and the
> `*_Default` string functions are removed.
> * *Help titles, usage prefix/tags, annotation labels, built-in flag
>   descriptions, error texts* → install a translation function
>   (`Root.Set_Translation_Function`) that maps the published msgid (see the
>   i18n message inventory) to your text and delegates everything else to
>   `Aclida.CLI.I18n.Compose_Identity`.
> * *`Config.Indent` / `Definition_List_Gap` / `Width_Cap_Percent`* →
>   `Root.Set_Help_Layout (App, (Indent => …, Column_Gap => …, Left_Column_Cap_Percent => …))`.
> * *`Config.Max_Levenshtein_Distance` / `Max_Suggestions`* →
>   `Root.Set_Suggestion_Policy (App, (Max_Distance => …, Max_Count => …))`.
> * *`Config.Terminal_Width`* → `Aclida.Defaults.Terminal_Width`.
> * *`Config.Max_String_Length`* → Alire configuration variable
>   `aclida_cli.Max_Suggestion_Input_Length`.
> * *`Aclida.Defaults.Help_Styles` / `Help_Styles_Configuration` /
>   `Default_Help_Styles`* → `Aclida.CLI.Help.Help_Styles` /
>   `Aclida.CLI.Help.Default_Help_Styles`, set per application with
>   `Root.Set_Help_Styles (App, Styles)`. The error fields (`Error_Message`,
>   `Argument_Name`, `Suggestion_Valid`) → `Aclida.CLI.Errors.Error_Styles`,
>   passed to `Format_Error_Color (Error, Styles)`. `Error_Hint`,
>   `Suggestion_Invalid`, `Example_Code`, `Hyperlink` → no replacement; they
>   were never read (styled examples: a section renderer, ADR-0036).
> * *`Option_Width`, `Max_Error_Length`, `Max_Substitutions`,
>   `Max_Completion_Items`, `Builtin_Help_Long`, `Builtin_Version_Long`* → no
>   replacement; they never had an effect.

`docs/features.md` rows 240–241 ("Project-wide defaults", "Runtime default
override") are rewritten by the implementation task. Consumers to migrate:
`examples/defaults_demo` (rewritten to demonstrate the three new surfaces),
`tests/src/aclida_unified_defaults_tests.adb`,
`aclida_help_topic_tests.adb:917-993`, `aclida_help_facade_tests.adb:123,788`
(`Help_Styles.Section_Header` → `Styles_Of`), `examples/help_styles_demo` (rewritten
on `Set_Help_Styles`), and `showcase_app` where it touches `Config` or `Help_Styles`.
`docs/tech-specs/help-styles-defaults.md` gets a dated amendment banner pointing to §3.7 / §4.7.

## 6. LLR amendment outline (written by the `llr` task)

`requirements/llr/llr_19_config.yaml`. Every change carries
`meta.decision: "amended (Track 2 A29 / ADR-0037, config-v2)"`, per the
pre-release editability rule (A8).

| Id | Change |
|---|---|
| .1 | Amend. Drop "magic strings", "error-message template" and the `Defaults_Category` enumeration. `Aclida.Defaults` holds framework default *constants*, the terminal-width setting and the exit codes. Framework texts are i18n msgids (`llr_16_i18n`). |
| .2 | Rewrite. "`Aclida.Defaults` shall expose a mutable `Terminal_Width : Terminal_Width_Config` variable initialised to `Default_Terminal_Width`." No record, no access-to-function fields. |
| .3 | Rewrite. The default constants (`Default_Indent`, `Default_Column_Gap`, `Default_Left_Column_Cap_Percent`) and the per-root `Help_Layout`, with its three range subtypes, `Set_/Get_Help_Layout`, the snapshot into the help document at build time, and every two-column/annotation indent, gap and cap in the terminal renderer taken from it. `llr_12_help.15` keeps citing `.3` for the resolved width. |
| .4 | Amend the variable name only (`Terminal_Width`, not `Config.Terminal_Width`). Promote verification from review to test (the probe exists). |
| .5 | **Delete** (status `deleted`, reason ADR-0037). The titles, tags and prefix are inventory msgids in `llr_16_i18n`. |
| .6 | **Delete** (idem, annotation templates). |
| .7 | **Delete** (idem, error templates). |
| .8 | Rewrite. The per-root `Suggestion_Policy` (`Max_Distance` 0 .. 8, `Max_Count` 0 .. 16, defaults 3/3), read at report time, with result length ≤ `Max_Count` and 0 distance disabling suggestions. Drop error length, substitutions and string length. |
| .9 | **Delete** (no completion cap). |
| .10 | Amend the variable list: add the suggestion input length capacity (`Max_Suggestion_Input_Length`). |
| .11 | Rewrite. "The help builder shall display, for the built-in help and version flags, the long names of the flag objects the parser accepts." Descriptions become inventory msgids. |
| .12 | Unchanged. |

Other LLRs:

* `llr_9_val` (FUNC-VAL-004, ~line 126): "at most 3" → "at most the root's
  suggestion policy maximum distance (default 3), and at most its maximum
  count of candidates".
* `llr_16_i18n`: a new statement for `Compose_Identity`. Amend the inventory
  statement so envelope templates are fixed literals, not derived from `Config`
  fragments.
* `llr_12_help` (help-facade statements, ADR-0036): add `Layout_Of` and
  `Styles_Of` to the pull facade.

**Help styles (A6): new statements.** No LLR covers the palette today
(`help-styles-defaults.md`: "Requirements: none"). The `llr` task adds them.
Proposed home: `llr_19_config` (.13 / .14), which keeps all run-time
configuration in one file. Parent candidates: `hlr_6_cli_env_config.3`, or the
help-rendering HLR that `llr_12_help.15` refines (`hlr_4_cli_help.6`). The
`llr` task picks one and records the choice in `meta.decision`.

* **.13 (help palette):** each root command carries a help style palette of
  thirteen roles (§3.7), initialised to the default palette and set with
  `Set_Help_Styles`. Help generation copies it into the help document at build
  time, and every styled help span uses the role of the copied palette. A v2
  section renderer can read it through the facade.
* **.14 (error palette):** `Format_Error_Color` styles the error header,
  command name, argument name and suggestions from its `Styles` argument,
  defaulting to the default error palette, and reads no global.
* `llr_19_config.1` (already amended): add "no process-global style palette".

## 6bis. Requirements touched outside `requirements/llr/`

None. No CONOPS or HLR text names `Config` fields or `Help_Styles`.

## 7. Test strategy

**Mutation and observation, one test per wired field.** Each test mutates the
per-root value, observes the consumer's output, restores nothing (the state is
per root: a fresh root per test), and asserts a *difference that only the
field could cause*:

| Test | Mutation | Observation |
|---|---|---|
| `Test_Help_Layout_Indent_Reaches_Help` (W3-RE probe `Test_Config_Indent_Reaches_Help`, retargeted) | `Indent := 7` | the option row begins with exactly 7 spaces; default root: 2 |
| `Test_Help_Layout_Gap_Reaches_Help` | `Column_Gap := 5` | description column = indent + left width + 5 |
| `Test_Help_Layout_Cap_Reaches_Help` | cap 20 vs 60 at `Width => 80`, 30-col option | left column width 16 vs 30 |
| `Test_Help_Layout_Snapshot` | build document, then `Set_Help_Layout`, then render | the render uses the layout at build time |
| `Test_Help_Layout_Extremes_Render` | every corner of the ranges × widths {20, 40, 80} | no exception; every line ≤ width unless it holds one unbreakable word (`llr_12_help.15`) |
| `Test_Section_Renderer_Sees_Layout` | custom `Renderer_Func` reads `Layout_Of` | returns the root's layout |
| `Test_Suggestion_Policy_Distance_Reaches_Report` (probe `…Suggestion_Threshold…`, retargeted) | `Max_Distance := 0` | `Run` on `statuz` reports no suggestion; default reports `status` |
| `Test_Suggestion_Policy_Count_Reaches_Report` | `Max_Count := 2`, 4 equidistant candidates | exactly 2 suggestions in the diagnostic |
| `Test_Builtin_Long_Names_Match_Parser` (probe `…Builtin_Long_Name…`, reshaped) | none | rendered built-in long names = the flag objects' long names, and the parser accepts them |
| `Test_Override_Callback_Renames_Title` (replaces `Test_Config_Title_Reaches_Help`, probes `…Usage_Prefix…`, `…Annotation_Prefix…`, `…Error_Message…`) | callback renames `Options:`, `Usage:`, `[default: {0}]`, the unknown-command msgid, and delegates the rest to `Compose_Identity` | renamed texts appear; every other line is byte-identical to the no-callback output, except envelope styling, compared on plain capabilities |
| `Test_Compose_Identity_*` | table: no params, `{0}{1}`, out-of-range `{9}`, unmatched `{`, plural N = 1/2 | expected strings, on 3 backends |
| `Test_Terminal_Width_Reaches_Help` (existing, renamed) | `Terminal_Width := (Forced, 45)` | equals `Width => 45` |
| `Test_Help_Styles_<Role>_Reaches_Help` (one per wired role or role group, §3.7 "Test" column) | `Set_Help_Styles` with one role set to a sentinel style (e.g. underline + 256-colour 201) that the default palette never uses | under colour-capable capabilities, the sentinel SGR sequence wraps exactly the text of that role; default root: absent |
| `Test_Help_Styles_Snapshot` | build the document, then `Set_Help_Styles`, then render | the render uses the palette at build time |
| `Test_Help_Styles_Plain_Palette` | all roles = `Default_Style` | output under colour capabilities equals output under plain capabilities |
| `Test_Section_Renderer_Sees_Styles` | custom `Renderer_Func` reads `Styles_Of` | returns the root's palette |
| `Test_Help_Styles_Roots_Isolated` | two roots, different palettes | each help carries only its own sentinel |
| `Test_Error_Styles_Parameter` | `Format_Error_Color (E, (Error_Message => sentinel, others => default))` | the sentinel wraps the header; with the defaults, output is byte-identical to today |

**Observation channel for styles.** Help builds ANSI from
`Termicap.Capabilities.Get`, which is live capabilities. In the test runner
(no TTY) that yields plain output, so style tests need colour-capable
capabilities. The `plan` task chooses between two routes and records the
choice:

* (a) Pin the sentinel through the facade: `Styles_Of`, plus
  `Render_Section`'s `Terminal_Buffer` spans rendered with explicit
  colour capabilities.
* (b) A capabilities override in the existing **test-project-only**
  `Aclida.CLI.Help.Test_Seam`.

Shipped code gains no test hook in either route.

The probe `Test_Config_Completion_Cap_Reaches_Completion` is retired with the
field. The constant-value tests (`Test_Help_Layout_Constants` and the
threshold-constant tests) are kept for the surviving constants.

`--@covers` tags: the new statements of `.3`, `.8`, `.11`, `llr_16_i18n`
(new), and `llr_9_val`. The deleted statements lose their tests in the same
commit (trace gate).

## 8. Implementation outline (for the `plan` task)

1. `Aclida.Defaults`: delete the record, variable, access type, string
   functions, category enum and the dead constants; add the `Terminal_Width`
   variable; rename the two layout constants.
2. `alire.toml`: add `Max_Suggestion_Input_Length`. `Suggestions`: take
   `Policy`, size the result by it, and instantiate the distance generic with
   the Alire constant.
3. `Help`: `Help_Layout` and its subtypes, `Help_Document_IR.Layout`,
   `Layout_Of`. `Builder`: snapshot `Get_Help_Layout`, use literal msgids, take
   the built-in long names from the flag objects. `Renderer` / `List_Layout`:
   read the layout from the document, drop the `Indent := 2` defaults and
   `Gap` locals, and build the translator-branch templates from literals.
4. `Root_Command`: store, set and get both records; pass the policy at the
   suggestion sites.
5. `Errors`: drop the three constants and the display cap. `Completion`: drop
   the constant.
6. `I18n`: `Compose_Identity`. `i18n.md` §4.4 / §4.6 amendment, and `.pot`
   regeneration. **Correction (2026-10-11, P13):** the prediction "no msgid
   changes" was wrong. Making the framework titles, `DEPRECATED`, the built-in
   descriptions and the annotation envelopes literal call-site strings makes the
   extractor emit them as real catalogue entries; the `.pot` gains those msgids
   (and the comment list shrinks to the IR-carried pass-through sites). The
   regenerated `libs/cli/po/aclida_cli.pot` reflects this.
7. Help styles (A6): move the type and `Default_Help_Styles` to
   `Aclida.CLI.Help` (13 fields, renamed `Help_Styles`); add
   `Help_Document_IR.Styles`, `Styles_Of`, and `Set_/Get_Help_Styles`, with the
   root initialised in `New_Root_Command`. Replace every
   `Aclida.Defaults.Help_Styles.<role>` read in the builder, renderer, list
   layout and `help.adb` with the snapshot. The builder uses `Usage_Prefix` for
   `Usage:`. Add the `Required_Marker` parameter to the two arity functions.
   `Errors`: `Error_Styles`, `Default_Error_Styles`, and the `Styles` parameter
   threaded into `Build_Error_Buffer` / `Build_Suggestions_Buffer`. Delete the
   four unread roles.
8. Examples, tests, `docs/features.md`, the `help-styles-defaults.md` banner,
   and `06-shell-completion.md` (already amended by this task).

## 9. Risks

| Risk | Mitigation |
|---|---|
| Applications relying on `Config.Title_*` overrides lose them | Pre-release, with no external users. The migration note gives the callback recipe |
| Installing a rename callback changes envelope styling (D4) | Documented. `Test_Override_Callback_Renames_Title` pins the rest byte-identical |
| Range bounds too tight for some layout | The subtypes are a spec change away. Bounds are chosen against the narrowest width the help tests use |
| `.pot` drift | `.pot` regenerated in the implementation step. The msgid set becomes *more* stable (no run-time derivation) |

## 10. Relationship to other records

* ADR-0016: unchanged in substance (discriminated width, single resolver). The
  variable is renamed from `Config.Terminal_Width` to `Terminal_Width`.
  ADR-0037 notes it.
* ADR-0027 (i18n seam): strengthened. It becomes the only text-override path.
  `i18n.md` §4.4 D4's "derived from the active Config fragments" is withdrawn.
* ADR-0036 (pull facade): extended by two queries, `Layout_Of` and
  `Styles_Of`.
* `help-styles-defaults.md`: the palette values and roles stand; its §3.3
  "runtime-overridable variable (D2)" and §4.3 "reads
  `Aclida.Defaults.Help_Styles.<role>`" are superseded by §3.7 / §4.7 (dated
  banner added by this task).
* `unified-defaults-config.md`: superseded for §2 ("Runtime customization",
  "No magic values" rows), §4.2, §4.4 (Help/Error strings, thresholds,
  completion), §5.1–5.2 and §7. Its Alire-capacity design (§5.3) and the exit
  codes stay valid.

## 11. Questions and gate answers

Answered at the human design gate on 2026-10-11 (`workflow/config-v2/questions.md`
A1–A6). A1–A5 chose option (A), the recommendation, for each of Q1–Q5. A6
approved ADR-0037 and brought `Help_Styles` into scope (§3.7, §4.7). No
question is open. For the record, the questions were:

1. **Q1 — Where the tunables live.** (A) per-root records + Help IR snapshot
   (**recommended**, this spec); (B) a slim public global record of
   range-constrained scalars (`Aclida.Defaults.Config` kept, numbers only);
   (C) a private global with validated setters.
2. **Q2 — Built-in long names.** Remove, with help reading the flag objects
   (**recommended**); or per-root `Set_Builtin_Long_Names`; or a separate
   disable-builtin feature now.
3. **Q3 — `Compose_Identity` helper.** Add it (**recommended**); or document
   the substitution recipe only.
4. **Q4 — `Terminal_Width` scope.** Keep the process global (ADR-0016,
   **recommended**); or move it per root too.
5. **Q5 — `Max_Completion_Items`.** Remove (**recommended**); or wire it as a
   per-root cap applied to dynamic provider results.
