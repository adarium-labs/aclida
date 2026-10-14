# R2c-H report — full routine-level tag audit of the nine config-v2 test files

Worktree `~/.paseo/worktrees/17iq30tk/track2-r2c-h`, branch `track2/r2c-h`, base
`4b38727` (config-v2 merged). Group H: 9 files, **155 tagged routines** (159
`--@covers` lines — `aclida_help_topic_tests` has four routines with two banner
lines). Every tagged routine was read (body + the helpers/library calls it
reaches) and compared with the full text of the statements it cited in
`requirements/llr/*.yaml`; the acceptance bullets that follow a blank line in the
YAML were read too. Only `--@covers` and the stale
`--  (covers inherited from the suite banner above; review)` comment lines
changed. Rule applied: **behaviour, not plumbing**, **narrowest true
statement**, **`verification: test` only**, **honesty over coverage**.

## Per-file counts

| file | audited | kept | retagged | none: |
|---|---:|---:|---:|---:|
| `aclida_help_topic_tests.adb` | 31 | 26 | 5 | 0 |
| `aclida_help_facade_tests.adb` | 31 | 31 | 0 | 0 |
| `aclida_error_tests.adb` | 26 | 0 | 1 | 25 |
| `aclida_suggestions_tests.adb` | 21 | 0 | 21 | 0 |
| `aclida_parse_diagnostics_tests.adb` | 19 | 0 | 18 | 1 |
| `aclida_help_tests.adb` | 13 | 10 | 3 | 0 |
| `aclida_completion_runtime_tests.adb` | 8 | 4 | 4 | 0 |
| `aclida_unified_defaults_tests.adb` | 6 | 6 | 0 | 0 |
| `aclida_cli_tests.adb` | 0 | 0 | 0 | 0 |
| **total** | **155** | **77** | **52** | **26** |

`aclida_cli_tests.adb` is the suite harness only (`All_Tests`, `Run`,
`Test_Runner_Task`); it holds no `Test_*` routine and 0 tags — nothing to audit.

## llr_17_env.15 outcome

**ADDED.** `Test_Env_Value_Error` in `aclida_parse_diagnostics_tests.adb`
asserts a span-less diagnostic (`error: value 'bogus' is not an integer in the
range 1 .. 16` with no gutter/marker line) carrying
`= note: the value comes from the environment variable 'APP_WORKERS'`. That is
exactly the statement (option-bound env var, span-less, `note` naming the
variable). `llr_17_env.15` is `verification: test`. Its banner
(`llr_8_parse.17 .18 .33 .34 .35 .39 .40 .41`) was wrong and is replaced by
`--@covers llr_17_env.15`. Only `llr_15_diagnostics.5` states the same
attribution rule for the span/note machinery, but that statement is
`verification: review`, so it is not cited (see below).

## Retagged (old → new, one-line reason)

### `aclida_help_topic_tests.adb` (5)

| routine | old | new | reason |
|---|---|---|---|
| `Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks` | `llr_13_help_topics.9` | `llr_3_hooks.10` | the assertion is the documented topic-dispatch exception to hook invocation (`On_Finalize` runs after every path except topic dispatch); `.9` is the missing-handler diagnostic |
| `Test_Builder_Populates_Topics_Section` | `llr_13_help_topics.5` `llr_12_help.22` | `llr_13_help_topics.5` | `Find_Section` is only the query used to observe the section, not the behaviour under test |
| `Test_Builder_Topics_Entries_Carry_Name_And_Description` | `llr_13_help_topics.5` `llr_12_help.23` `llr_12_help.24` | `llr_13_help_topics.5` | entry content (one entry per topic, name/description fields) is stated by `.5` |
| `Test_Builder_Topics_Registration_Order` | `llr_13_help_topics.5` `llr_12_help.24` | `llr_13_help_topics.5` | registration order is stated by `.5` |
| `Test_Builder_Excludes_Hidden_Topics` | `llr_13_help_topics.5` `llr_12_help.24` | `llr_13_help_topics.6` | hidden-topic exclusion is stated by `.6` ("Hidden topics are excluded from the section, matching subcommand behaviour") |

### `aclida_parse_diagnostics_tests.adb` (18 retagged + 1 none)

The whole file carried the suite banner
`llr_8_parse.17 .18 .33 .34 .35 .39 .40 .41` (the surplus routines carried
`.17 .18 .26 .27 .28`). Each was replaced by the statement the routine really
asserts.

| routine | new | reason |
|---|---|---|
| `Test_Unknown_Option_Suggestion` | `llr_8_parse.40 llr_15_diagnostics.8` | Strict unknown-option diagnostic (`.40`) + did-you-mean help line (`.8`) |
| `Test_Option_Before_Its_Command` | `llr_8_parse.40` | no visible declaration at the root level → unknown option |
| `Test_Missing_Value` | `none:` | see below |
| `Test_Surplus_After_List_Option` | `llr_8_parse.26` | Strict surplus-positional usage error |
| `Test_Surplus_After_Option` | `llr_8_parse.26` | Strict surplus-positional usage error |
| `Test_Surplus_List_Uses_Canonical_Delimiter` | `llr_8_parse.17 llr_8_parse.26` | surplus error + first-declared delimiter is canonical |
| `Test_Surplus_Without_Delimiters_No_List_Form` | `llr_8_parse.26` | Strict surplus-positional usage error |
| `Test_Surplus_After_Variadic_Delimited_Option` | `llr_8_parse.17 llr_8_parse.26 llr_8_parse.29` | surplus + canonical delimiter + per-occurrence arity note |
| `Test_Surplus_After_Attached_No_Note` | `llr_8_parse.26 llr_8_parse.31` | surplus + attached value carries exactly one word |
| `Test_Repeated_Option` | `llr_8_parse.34` | second occurrence under `Single` rejected |
| `Test_Repeated_Negated_Flag` | `llr_8_parse.12 llr_8_parse.34` | negatable `--no-` counterpart is the same option + second occurrence rejected |
| `Test_Unknown_Command` | `llr_8_parse.27 llr_15_diagnostics.8` | unknown-command diagnostic with suggestions (`.27`) + rendered help line (`.8`) |
| `Test_BSD_Usage_Code` | `llr_7_exit_codes.16` | usage-error code is 64 under `Style_Sysexits`, 2 under `Style_Plain` |
| `Test_Suggestion_Limits` | `llr_9_val.5` | dedup and length-derived distance limit of the suggestion engine |
| `Test_Conversion_Error` | `llr_9_val.7` | range validation of a constrained integer |
| `Test_Env_Value_Error` | `llr_17_env.15` | add per packet; span-less env diagnostic with the variable-naming note |
| `Test_Value_Suggestion` | `llr_9_val.7 llr_15_diagnostics.8` | choice validation + did-you-mean help line |
| `Test_Collected_Argument_Warning` | `llr_8_parse.28` | Collector mode collects surplus without an error (the warning toggle itself is only in the review-verified `.13`) |
| `Test_Short_Form_Named_As_Typed` | `llr_8_parse.34` | second occurrence under `Single` rejected (the missing-value half has no test-verified statement) |

### `aclida_help_tests.adb` (3)

| routine | old | new | reason |
|---|---|---|---|
| `Test_Env_Section_Disabled_By_Default` | `llr_12_help.9 llr_20_shell.5` | `llr_17_env.22` | `.9` is the epilogue; the env section's default content selection is stated by `.22` |
| `Test_Env_Section_Enabled_Renders_Section` | `llr_12_help.9 llr_20_shell.5` | `llr_17_env.22` | opt-in to render option-bound vars in the env section (`.22`) |
| `Test_Default_Value_Preserves_Non_Latin1` | `llr_12_help.1 llr_9_val.8 llr_9_val.9` | `llr_9_val.9` | the routine asserts the declared default is displayed in help; `.8` (default application) and `.1` (description generation) are not asserted |

### `aclida_completion_runtime_tests.adb` (4)

`Test_Leaf_After_Parent_Option_Value`, `Test_Used_Single_Option_Not_Offered`,
`Test_Allowed_Values_Offered`, `Test_Positional_Values_Offered` dropped
`llr_20_shell.29`; each asserts only `.28` clauses (value-word after an option,
used-option exclusion, allowed-value/positional candidates). The four
`Test_*_Attached_Delimited_Value` / `Test_*_Bare_Optional_Value` routines keep
`.29` unchanged.

### `aclida_suggestions_tests.adb` (21)

All 21 `none: TAG-GAP` were replaced by `llr_9_val.5` (the public
`Aclida.CLI.Suggestions` engine is live: `Root_Command` calls
`Suggest_Command`/`Suggest_Option`). Each routine asserts a clause of `.5`:
the Levenshtein metric, case-insensitive matching, distance threshold,
dedup/max-count, ordering and option short/long handling.
`Test_Command_Max_Three_Suggestions` additionally cites `llr_19_config.8`
because it asserts against `Default_Suggestion_Policy.Max_Count`.

### `aclida_error_tests.adb` (1 retagged, 25 none)

| routine | old | new | reason |
|---|---|---|---|
| `Test_Colored_Output` | `none: TAG-GAP…` | `llr_19_config.14` | `Format_Error_Color` applied the default error palette (styled output carries `ESC`) |

The other 25 keep `none:` with a precise reason: the legacy
`Aclida.CLI.Errors` inline-formatter checks (`Format_Error`, category factories,
template substitution) are not governed by a test-verified LLR; the live
diagnostic path is `llr_15_diagnostics` and the error styles / i18n sourcing
(`llr_19_config.7`, `.14`) are verified by `aclida_error_styles_tests`.

## `none:` with reasons (this change)

- `aclida_parse_diagnostics_tests.adb`
  - `Test_Missing_Value` — `none: the missing-value diagnostic is stated only by
    llr_15_diagnostics.5 (verification: review)`.
- `aclida_error_tests.adb` — 25 × `none: legacy Aclida.CLI.Errors
  inline-formatting check; not governed by a test-verified LLR`.

## Newly uncovered statements

**None.** `gmake trace-check` against this branch is `0 error(s), 0
warning(s)` (base `4b38727`: 0 errors). Every statement whose tag was dropped
is still covered elsewhere (e.g. `llr_12_help.22/.23/.24` by the facade tests,
`llr_12_help.9` by the epilogue test, the `llr_8_parse` banner ids by the
option/occurrence-policy suites, `llr_9_val.5` / `llr_19_config.8` by
`aclida_suggestion_policy_tests`, `llr_19_config.7` / `.14` by
`aclida_error_styles_tests`). No statement lost its last test evidence, so there
is no follow-up test batch required from this audit.

## Suspicious routines / findings (tag-only change, not fixed)

1. `aclida_error_tests.adb` as a whole exercises the legacy
   `Aclida.CLI.Errors` inline formatter (e.g. `(a similar name exists: …)`),
   whose rendering is superseded by the `Aclida.CLI.Diagnostics` renderer
   (`help: a similar command exists: …`). Its message text is not the current
   framework surface, which is why it stays `none:`.
2. `Test_Env_Section_Disabled_By_Default` is weak: it only asserts the
   `Environment variables:` heading is absent, and its fixture registers no
   standalone `Environment_Variable`, so it cannot distinguish "section
   disabled" from "empty section". Tagged `llr_17_env.22` for the content
   policy it does observe.
3. `Test_Render_Topics_Heading` and `Test_Topics_Title_Default` are duplicates
   (both assert only that `Topics:` is present).
4. `Test_Run_Topic_Dispatch_Exits_Success` asserts only the exit code; its own
   comment admits the stdout contract cannot be captured in-process.
5. `Test_Short_Form_Named_As_Typed` bundles two unrelated behaviours; only the
   repeated-option half has a test-verified statement.
6. `Test_Best_Suggestion_Empty`, `Test_Has_Suggestions_True/False` are very weak
   (one boolean each) but do assert `llr_9_val.5` clauses.

## Gate

1. `cd libs/cli/tests && alr build` — **PASS** (only pre-existing style
   warnings; `Success`).
2. `gmake test` — **PASS**: cli **2113 run, 0 failed assertions, 0 unexpected
   errors** (baseline 2113); docgen 311, style 182, reflow 87, common 90,
   aclida_terminal 28 — all 0 failures.
3. `gmake trace-check` — **PASS**: `52 file(s): 0 error(s), 0 warning(s)`.
4. No E-TRACE-METHOD reported.

## Follow-up (Terra review)

`R2c-H-review.json` sampled 34 routines and returned one **BAD-NONE**:
`aclida_error_tests.adb:138` `Test_Unknown_Command_With_Suggestion`. Accepted.
The routine calls `Unknown_Command_Error` (which reaches
`Sug.Suggest_Command`, `aclida-cli-errors.adb:315`) and asserts the closest
command `commit` is suggested for `comit`, so it is valid evidence for
`llr_9_val.5` under A43 (one stated clause is enough); the file-level `none:`
reason was false for it. All 25 `none:` routines of `aclida_error_tests.adb`
were then re-audited one by one against `llr_9_val.5`, `llr_19_config.8`,
`llr_19_config.7`, `llr_19_config.14` and `llr_15_diagnostics`.

**Retagged (follow-up):**

| routine | old | new | reason |
|---|---|---|---|
| `Test_Unknown_Command_With_Suggestion` | `none: legacy …` | `llr_9_val.5` | unknown-command closest-name suggestion (Terra BAD-NONE) |
| `Test_Unknown_Command_No_Suggestion` | `none: legacy …` | `llr_9_val.5` | a far input produces no suggestion (distance limit clause) |
| `Test_Unknown_Option_With_Suggestion` | `none: legacy …` | `llr_9_val.5` | unknown-option closest-name suggestion |
| `Test_Unknown_Option_Multiple_Suggestions` | `none: legacy …` | `llr_9_val.5` | several candidates kept for one typo (candidate-count/order clause) |

Each of those four calls `Unknown_Command_Error` / `Unknown_Option_Error`,
verified above to call `Suggest_Command` / `Suggest_Option`. No routine really
verifies `llr_19_config.8` (the per-root `Suggestion_Policy` record/setter) or
`llr_19_config.7` (the i18n msgid seam: the canonical evidence stays
`aclida_error_styles_tests.Test_Error_Msgids_Are_Fixed`, which spies the
translation function; these legacy factories do not), so no further tags were
added.

**21 remaining `none:` routines — per-routine, true reasons** (all replace the
old file-level reason; the old text was false for the four suggestion routines
and imprecise for the rest):

| routine | new `none:` reason |
|---|---|
| `Test_Make_Basic_Error` | `Make_Error/Get_Category/Get_Message` round-trip; no test-verified LLR states this legacy API |
| `Test_Make_Error_With_Context` | `Make_Error/Format_Error` carry context; no test-verified LLR states this legacy formatting |
| `Test_All_Categories` | loops `Error_Category` constructing/formatting each; no test-verified LLR states that enumeration |
| `Test_Command_Path_In_Error` | `Format_Error` embeds the command path; no test-verified LLR states this legacy inline text |
| `Test_Argument_Name_In_Error` | `Missing_Required_Error`'s text names the argument; no test-verified LLR states this inline text |
| `Test_With_Command_Path_Modifier` | `With_Command_Path` sets `Get_Command_Path`; no test-verified LLR states this legacy modifier |
| `Test_Missing_Required_Error` | `Missing_Required_Error` category and wording; no test-verified LLR states this inline text |
| `Test_Arity_Error` | `Arity_Error` category and expected/actual text; no test-verified LLR states this inline text |
| `Test_Invalid_Value_Error` | `Invalid_Value_Error` names value and expected type; no test-verified LLR states this inline text |
| `Test_Relationship_Error` | `Relationship_Error` names both options; no test-verified LLR states this legacy inline text |
| `Test_Parsing_Error_With_Position` | `Parsing_Error_Create` embeds `'position 15'`; no test-verified LLR states this legacy inline text |
| `Test_From_Validation_Result_Failure` | `From_Validation_Result` maps a `Validation_Failure`; no test-verified LLR states this conversion |
| `Test_From_Validation_Result_Success` | `From_Validation_Result` maps success to `No_Error`; no test-verified LLR states this conversion |
| `Test_From_Aggregate_Result` | `From_Aggregate_Result` maps two aggregate errors; no test-verified LLR states this conversion |
| `Test_From_Aggregate_Empty` | `From_Aggregate_Result` of an empty aggregate is empty; no test-verified LLR states this conversion |
| `Test_Set_Custom_Message` | `Set_Custom_Message`/`Has_Custom_Message` round-trip; `llr_9_val.6` (custom messages) is `verification: review` |
| `Test_Template_Single_Placeholder` | `Format_With_Template` substitutes `{name}`; no test-verified LLR states this legacy template helper |
| `Test_Template_Multiple_Placeholders` | `Format_With_Template` substitutes several placeholders; no test-verified LLR states this helper |
| `Test_Template_Repeated_Placeholder` | `Format_With_Template` substitutes every occurrence; no test-verified LLR states this helper |
| `Test_Empty_Context` | `Make_Error` defaults path/argument name to empty; no test-verified LLR states these legacy defaults |
| `Test_No_Error_Constant` | `No_Error` sentinel's empty fields; no test-verified LLR states this legacy sentinel |

**Corrected `aclida_error_tests.adb` counts:** audited 26, kept 0, retagged 5
(`Test_Colored_Output` → `llr_19_config.14` from the first pass; the four
suggestion routines → `llr_9_val.5` here), `none:` 21.

**Follow-up gate:** `alr build` PASS; `gmake test` cli **2113 run, 0 failed, 0
errors** (docgen 311, style 182, reflow 87, common 90, terminal 28 — all 0);
`gmake trace-check` `52 file(s): 0 error(s), 0 warning(s)`. Newly uncovered:
none.

## Follow-up 2 (A52)

`R2c-H-rereview.json` returned `NON-PRECISE` for
`Test_Unknown_Option_Multiple_Suggestions` (`aclida_error_tests.adb:179`): it
asserted only `Get_Suggestion_Count (Err) >= 2` plus the plural formatter
prefix — not the policy maximum, not the candidate identities, not the
distance-then-name order. Human decision A52: **strengthen** the evidence as
several focused tests, one clause each, instead of keeping the non-precise
routine.

`Test_Unknown_Option_Multiple_Suggestions` is **removed** and replaced by five
routines in `aclida_error_tests.adb` (`Suggestion_Test_Case`), each tagged
`--@covers llr_9_val.5` and each registered in `Register_Tests`:

| new routine | clause of `llr_9_val.5` asserted | plausible mutation it catches |
|---|---|---|
| `Test_Suggest_Max_Count_Default_Policy` | "keeping at most the policy's maximum count (3 by default)" — 4 candidates at distance 1 with the default policy yield **exactly 3**; the retained legacy plural-prefix check lives here | **the count cap removed** (`Natural'Min (Count, Policy.Max_Count)` → `Count`): `Get_Suggestion_Count` becomes 4 and the engine's `Result'Length <= Max_Count` postcondition fires |
| `Test_Suggest_Order_Distance_Then_Name` | "ordered by distance and then by name" — `"abcdef"` vs `"abcd"`(2)/`"abcde"`(1)/`"abcdef"`(0), whose name order is the reverse of the distance order; asserts the exact returned names and distances | **the distance-then-name order reversed** (primary `Item.Distance <` → `>`) |
| `Test_Suggest_Distance_Limit_From_Input_Length` | "a limit derived from the input length (a third of its length, at least 1, at most the policy maximum)" — short `"ab"` (limit 1) keeps dist 1, drops dist 2; long `"abcdef"` (limit 2, below the policy max 3) keeps dist 2, drops dist 3 | **the length-derived limit replaced by the policy maximum** (`Distance_Limit` → `Max_Distance`), and separately **the at-least-1 floor removed** |
| `Test_Suggest_Case_Insensitive_Match` | "matching case-insensitively" — `"COMMIT"` suggests `"commit"` | **a case-sensitive comparison** (`Edit_Distance_Case_Insensitive` → `Edit_Distance`) |
| `Test_Suggest_Deduplicates_Candidates` | "candidates deduplicated" — a valid list with `"status"` twice yields it once | **deduplication removed** (skip-existing-tail loop disabled) |

The policy maximum distance of 0 and the per-root `Suggestion_Policy` are
already covered in `aclida_suggestion_policy_tests.adb`
(`Test_Suggest_Max_Distance_Zero_Yields_None`, `Test_Suggest_Respects_Max_Count`,
`Test_Suggest_Respects_Max_Distance`, `Test_Suggestion_Policy_*`), so they are
not duplicated here.

**Mutation harness (empirical).** Each mutation was applied to
`aclida-cli-suggestions.adb` in the worktree, the suite rebuilt and run, then
the library reverted (`git checkout`) — no library change is committed:

| mutation | new routine that fails |
|---|---|
| count cap removed | `Default count cap of 3` (ERROR, postcondition) |
| distance-then-name order reversed | `Distance then name order` (FAIL); the global sort change also fails the other four |
| length-derived limit → policy max | `Length-derived distance limit` (FAIL) |
| case-sensitive compare | `Case-insensitive match` (FAIL) |
| deduplication removed | `Duplicate candidate deduplicated` (FAIL) |

No `CODE DEFECT`: all five routines pass against the unmodified library.

**Note.** Serena `activate_project` succeeded but the Ada language server did
not initialise (`language server manager is not initialized`), so this
follow-up fell back to plain reads, exactly as the R2c-E/F/G rule allows. The
real accessors were checked in `aclida-cli-errors.ads`: `Get_Suggestion_Count`,
`Has_Suggestions`, `Format_Error`, plus the public `CLI_Error.Suggestions`
(`Sug.Suggestion_Array (1 .. Max_Error_Suggestions)`) fields `.Name` /
`.Distance` — there is no indexed `Get_Suggestion` accessor.

**Gate (A52):**
- `alr build` — PASS.
- `gmake test` — cli **2117 run, 0 failed, 0 unexpected errors** (2113 + 5
  added − 1 removed); docgen 311, style 182, reflow 87, common 90, terminal 28
  — all 0.
- `run-all-backends.sh uxstring wide_wide_string` — **ok** both backends,
  **2117 tests each**, 0 failures (names and case-folding exercised).
- `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.
- `gmake format` — idempotent on `aclida_error_tests.adb` (no residual diff).

## Follow-up 3 (A53)

`R2c-H-rereview2.json` returned `strict: false` for
`Test_Suggest_Order_Distance_Then_Name`: its candidates have distinct
distances (0, 1, 2), so it proves distance ordering but never exercises the
"then by name" tie-break `llr_9_val.5` requires for equal-distance candidates.
A53: add the tie-break case as its own routine (one clause per routine).

**Routine added** — `Test_Suggest_Equal_Distance_Ordered_By_Name`
(`aclida_error_tests.adb`, `Suggestion_Test_Case`, tagged
`--@covers llr_9_val.5`, registered as "Equal distance name order"):

- Input `"abcd"` (L = 4, length-derived limit 1).
- Valid names supplied in **reverse name order**: `bbcd`, `abcf`, `abce` —
  each is one substitution away (distance 1), so all are equal-distance and
  within the default count cap of 3.
- **Exact expected list** (distance-then-name): `abce` (1), `abcf` (1),
  `bbcd` (1). The routine asserts the exact names at positions 1/2/3 and that
  all three distances are 1.

**Name comparison.** `Insert_Sorted` orders equal distances with
`Item.Name < Buffer (I).Name` on the original `String_Type` spelling — a raw
name comparison, **not** case-folded (`Edit_Distance_Case_Insensitive` is used
only for the distances; the stored `Name` is the declared spelling, and the
dedup test uses exact `=`). The new routine therefore uses all-lowercase names,
so the case-sensitivity of the comparison cannot affect the expected order.

**Mutation harness (empirical, reverted).** Applied to
`aclida-cli-suggestions.adb`, rebuilt and run, then `git checkout`:

| mutation | result |
|---|---|
| name tie-break reversed (`Item.Name <` → `>` among equal distances) | `Equal distance name order` **FAILS** (3 name assertions); `Distance then name order` and the count routine still pass |
| name tie-break removed (`... and then Item.Name < ...` → `False`) | `Equal distance name order` **FAILS** on the first name assertion; `Distance then name order` and the count routine still pass |

Both mutations leave the distinct-distance routine passing, confirming the new
routine is the one that exercises the tie-break. No library change committed;
no `CODE DEFECT` (the routine passes on the unmodified library).

**Gate (A53):**
- `alr build` — PASS.
- `gmake test` — cli **2118 run, 0 failed, 0 unexpected errors** (2117 + 1);
  docgen 311, style 182, reflow 87, common 90, terminal 28 — all 0.
- `run-all-backends.sh uxstring wide_wide_string` — **ok** both, **2118 tests
  each**, 0 failures.
- `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.
- `gmake format` — idempotent on `aclida_error_tests.adb` (no residual diff).
