# R2c-G report — conditions / i18n / env / run (Group G)

Worktree `~/.paseo/worktrees/17iq30tk/track2-r2c-g`, branch `track2/r2c-g`, from
`track2/r2-retag` at `bf625a8`. Group G: the eight files below, 199 tagged
routines. Every routine of every file was read (body and the helpers/library
calls it reaches) and compared against the full text of each cited statement in
`requirements/llr/*.yaml`; `verification: test` was checked. Only `--@covers`
lines changed (no assertion, logic, helper or registration edit).

## Rule applied

Same as R2c-C: **behaviour, not plumbing**. A statement is kept only when the
routine asserts the behaviour its text states.

- A blanket family list is replaced by the clauses the routine actually
  exercises. The clearest cases are the scoped-env and scoped-constraint
  suites, where nearly every routine cited `.28`–`.33` (or `.22`–`.26`): e.g.
  a passing inheritable binding does not verify the conflict precondition
  (`.32`), the help listing (`.31`) or the IR member (`.33`).
- Accessor/introspection round-trips and registrations that never run the
  parser binding phase, render help or evaluate a rule are `none:`, with the
  reason naming what is left unexercised.
- Present/Absent conditions store and hand the captured handle to the
  evaluation callbacks, which is `llr_5_validation_callback_arg_ref.3`, not the
  composition statement `llr_9_val.14`.
- Combinations that only start the run and assert an exit code do not verify
  the diagnostic's spans (`llr_15_diagnostics.7`) or its content.

## Per file

| file | audited | kept | retagged | `none:` |
|---|---:|---:|---:|---:|
| `aclida_declaration_checks_tests` | 5 | 0 | 5 | 0 |
| `aclida_run_reset_tests` | 8 | 0 | 4 | 4 |
| `aclida_scoped_env_tests` | 9 | 1 | 8 | 0 |
| `aclida_scoped_constraints_tests` | 8 | 0 | 8 | 0 |
| `aclida_env_tests` | 25 | 15 | 7 | 3 |
| `aclida_captured_run_tests` | 31 | 24 | 7 | 0 |
| `aclida_concrete_conditions_effects_tests` | 62 | 35 | 6 | 21 |
| `aclida_i18n_tests` | 51 | 51 | 0 | 0 |
| **total** | **199** | **126** | **45** | **28** |

### `aclida_declaration_checks_tests` (5 audited / 0 kept / 5 retagged / 0 none)

All five cited the `.39`–`.44` cluster; each verifies one clause of it.

| routine | old | new | reason |
|---|---|---|---|
| `Test_AC1_Conflicting_Declaration_Rejected` | `.39 .40 .41 .42 .43 .44` | `.42` | `Has_Conflicting_Declaration` + same-command precondition rejection, same spelling accepted across commands |
| `Test_AC2_Same_Shape_Accepted` | `.39`–`.44` | `.42` | the acceptance half of `.42` |
| `Test_AC3_Capacity` | `.42 .43 .44` | `.43` | `Has_Declaration_Capacity` and the one-more-declaration precondition |
| `Test_AC5_Duplicate_Positional_Rejected` | `.42 .43 .44` | `.44` | `Has_Duplicate_Argument`, duplicate positional on one command |
| `Test_AC4_Builtins_Fit_A_Full_Root` | `.42 .43 .44` | `.43` | reserved room for the framework built-ins after filling to `MAX_DECLARATIONS` |

### `aclida_run_reset_tests` (8 / 0 / 4 / 4)

The suite's subject, per-run reset/idempotence, is not stated by any
test-verified LLR.

| routine | old | new | reason |
|---|---|---|---|
| `Test_Required_Option_Missing_In_Second_Run` | `.1_cmd.11 .8_parse.36 .37 .38` | `.8_parse.37 .38` | required-option enforcement + its diagnostic; not reset, not the declaration precondition `.36` |
| `Test_Option_Value_And_Source_Cleared` | `.1_cmd.11 llr_20_shell.3` | `none` | reset of an option value/source; `.3` is the CLI/env/config/default precedence ladder, never exercised |
| `Test_Environment_Value_Cleared` | `.1_cmd.11 llr_20_shell.3` | `none` | reset of an environment-sourced value; no precedence comparison |
| `Test_Standalone_Environment_Entity_Cleared` | `.17_env.26 .27 .1_cmd.11` | `.17_env.26 .27` | genuinely runs the binding phase and reads the handle (drop the root-lifecycle `.1_cmd.11`) |
| `Test_Declared_Default_Kept` | `.17_env.3 .4 .5 .6 .1_cmd.11` | `.17_env.4` | Unset + declared default → `Value_Source.Default`, `Is_Set`; no Empty (`.5`) or Boolean (`.6`) case, no `Env_Source` discriminant (`.3`) |
| `Test_Flag_Count_And_Value_Cleared` | `.1_cmd.11 .8_parse.33 .34 .35` | `.8_parse.35` | Repeatable flag occurrence counting; no policy declaration `.33`/`.34` |
| `Test_Positional_Values_Cleared` | `.1_cmd.11` | `none` | positional values not accumulating across runs is reset behaviour, not the root entry point |
| `Test_Builtins_Installed_Once` | `.1_cmd.11` | `none` | repeat-run built-in-install idempotence (the A41 finding); `.11` covers the entry point and its lifecycle, not reset |

### `aclida_scoped_env_tests` (9 / 1 / 8 / 0)

| routine | old | new | reason |
|---|---|---|---|
| `Test_Inheritable_Bound_On_Owner_And_Descendant` | `.28`–`.33` | `.28 .29` | declaration on a non-root command and inheritable scope owner+descendant |
| `Test_Out_Of_Scope_Not_Read_Nor_Defaulted` | `.3 .28`–`.33 .4 .5 .6` | `.30 .4` | out-of-scope not bound/defaulted (`.30`) and Unset+default → `Default` (`.4`) |
| `Test_Out_Of_Scope_Not_Validated` | `.14 .23 .15 .28`–`.33` | `.30` | only in-scope conversion diagnostics happen; the diagnostic content (`.14`), the option-bound case (`.15`) and sensitive masking (`.23`) are not asserted |
| `Test_Non_Inheritable_Owner_Only` | `.28`–`.33` | `.29` | `Inheritable => False` restricts to the declaring command |
| `Test_Root_Scope_Global_Or_Root_Only` | `.2 .28`–`.33` | `.28 .29` | root-level form and its global/root-only scope; the factory type (`.2`) is not asserted here |
| `Test_Conflicting_Declarations` | `.28`–`.33` | `.32` | `Has_Conflicting_Environment_Variable` overlap/disjoint logic |
| `Test_Help_Lists_Entities_In_Scope` | `.18 .19 .20 .21 .24 .22 .31 .28`–`.33` | `.18 .31` | enabling the section and listing the in-scope entities root-first; no placeholder/annotation (`.21`), option-bound listing (`.22`), sensitive/hidden (`.24`), ordering metadata (`.19`/.20`) |
| `Test_Dump_Owner_Node_And_Inheritable` | `.28`–`.33 .21.16 .21.20` | `.33 .21.16 .21.20` | entity on its declaring IR node + `recursive` member |
| `Test_Dump_Keeps_Every_Entity` | `.21.16` | *(kept)* | completeness of the unbounded environment feed |

### `aclida_scoped_constraints_tests` (8 / 0 / 8 / 0)

| routine | old | new | reason |
|---|---|---|---|
| `Test_Inheritable_Rule_In_Scope_Only` | `.22`–`.26` | `.22 .23` | scope of the inheritable rule and evaluation only in scope |
| `Test_Non_Inheritable_Owner_Only` | `.22`–`.26` | `.22 .23` | `Inheritable => False` scope + out-of-scope not evaluated |
| `Test_Root_Level_Global` | `.22`–`.26 .3 .4` | `.24 .26` | root-level registration keeps its meaning (`.24`) and the owner/inheritable accessors (`.26`); no relationship-kind list (`.3`) or presence definition (`.4`) |
| `Test_Scope_Queries` | `.22`–`.26` | `.26` | the four read-only declaration accessors |
| `Test_Visibility` | `.22`–`.26` | `.25 .26` | `Has_Unreachable_Member` visibility definition and accessor |
| `Test_Precondition` | `.22`–`.26` | `.25` | the `Add_Constraint` precondition messages |
| `Test_Diagnostic_And_Help_Unchanged` | `.15_diagnostics.7 .22`–`.26` | `.23` | same diagnostic/help as a root rule; the test checks string equality only, not spans (drop `.15_diagnostics.7`) |
| `Test_Dump_Owner_Node_And_Recursive` | `.21.24 .22`–`.26` | `.21.24 .22` | constraint on its declaring IR node + `recursive` |

### `aclida_env_tests` (25 / 15 / 7 / 3)

| routine | old | new | reason |
|---|---|---|---|
| 8 × `*_Env_Factory_Returns_Handle` | `.1` | *(kept)* | declaration of a dedicated per-family `Environment_Variable` entity (llr_17_env.1); the `.2`-specific clauses (class sibling, `Set_Env_Name`/`Env_Is_Explicit`, distinct registration path) are asserted by the next three routines |
| `Test_Integer_Env_Var_Class_Membership`, `Test_String_Env_Var_Get_Env_Name`, `Test_Env_Var_Factory_Sets_Env_Explicit` | `.2` | *(kept)* | dedicated type, name storage, `Env_Is_Explicit` |
| 6 × arity registration tests (`Required_Single`, `Optional_Single`, `One_Or_More`, `Zero_Or_More`, `In_Range`, `Mandatory_With_Default_Violates_Precondition`) | `.7 .8 .9` | `.7` | the `Aclida.CLI.Arity` mechanism and required+default precondition; no declared-default exposure (`.8`) or compound mandatory-if rule (`.9`) |
| `Test_Add_Environment_Variable_Accepted` | `.26 .27` | `none` | `Get_Env_Entity_Count`/`Get_Env_Entity` bookkeeping; no binding phase runs |
| `Test_Over_64_Entities_Registered_Without_Raise` | `.26 .27` | `none` | unbounded registration vector; no binding phase runs |
| `Test_Entity_Registration_Order_Preserved` | `.26 .27` | `none` | registration-order storage; `.26`'s declaration-order resolution is not exercised |
| `Test_Alias_Registration_Accepted` | `.11.1 .11.2` | *(kept)* | registration + alias resolution |
| `Test_Case_Differing_Alias_Same_Value_Is_No_Op` | `.11.1 .11.2` | `.11.1` | case-insensitive duplicate handling |
| `Test_Alias_Conversion_Pipeline_Resolves_Typed_Value` | `.11.2 .11.3` | *(kept)* | validator receives the resolved typed value |
| `Test_Alias_Shared_Across_Entity_Categories` | `.11.2 .11.4` | *(kept)* | alias shared by every entity category |
| `Test_Alias_Conflict_Different_Value_Violates_Pre` | `.11.1` | *(kept)* | conflict precondition |

### `aclida_captured_run_tests` (31 / 24 / 7 / 0)

| routine | old | new | reason |
|---|---|---|---|
| 4 × required-option runs (`Exact_Text`, `Without_Default`, `Short_Only`, `On_Parent_Of_Sub`) | `.1_cmd.16 .8_parse.36 .37 .38` | `.1_cmd.16 .8_parse.37 .38` | sink split + required enforcement; not the declaration-time `Required`/default precondition `.36` |
| `Test_Unknown_Option_Goes_To_Stderr` | `.1_cmd.16 .8_parse.39 .40 .41` | `.1_cmd.16 .8_parse.40` | Strict unknown-option diagnostic (`.40`); no level binding `.39` or out-of-scope precedence `.41` |
| `Test_Install_Bash_Into_Scratch_Home` | `.1_cmd.16 .20_shell.34 .8_parse.39 .40 .41` | `.1_cmd.16 .20_shell.34` | `--install` writes the script/report; the `.39`–`.41` occurrence labels are unrelated |
| `Test_Install_Without_Shell` | `.1_cmd.16 .20_shell.34 .8_parse.39 .40 .41` | `.1_cmd.16 .20_shell.34` | same |
| all other 24 routines | — | *(kept)* | re-audited: `.16` sink channel tests, `.50` capacity tests, `.17` Run_Core exception paths, `.3_hooks.8` finalize paths, `.1_cmd.18` nested-run rejections, `.51` flag-attached-value |

### `aclida_concrete_conditions_effects_tests` (62 / 35 / 6 / 21)

Conditions:

| routine | old | new | reason |
|---|---|---|---|
| `Test_Present_Condition_True/False`, `Test_Absent_Condition_True/False`, `Test_Condition_Argument_Access` | `.14` | `llr_5_validation_callback_arg_ref.3` | the captured `Argument_Access` is stored and handed to the evaluation callbacks |
| `Test_And_Condition_Both_True/One_False`, `Test_Or_Condition_One_True/Both_False`, `Test_Not_Condition`, `Test_Always_Condition`, `Test_Never_Condition` | `.14` | *(kept)* | AND/OR/NOT composition semantics |
| `Test_Condition_To_String` | `.14` | `none` | condition `To_String` introspection; no statement governs it |
| `Test_Condition_Get_Primary_Option` | `.14` | `none` | primary-option introspection; no statement governs it |
| `Test_Condition_Combinators_Reject_Null` | `.14` | `none` | null-child precondition; no statement governs it |

Effects:

| routine | old | new | reason |
|---|---|---|---|
| `Test_Must_Have_*`, `Test_Must_Have_One_*`, `Test_Must_Not_Have_*`, `Test_Fail_Effect`, `Test_Fail_With_Message`, `Test_And_Effect_*` (success/failure), `Test_Effect_Typed_Argument_Access`, `Test_Or_Effect_*` (evaluation), `Test_And_Effect_Left_Only_Fails`, `Test_Must_Have_Multiple_Missing`, `Test_Must_Not_Have_Multiple_Present` | `.15` | *(kept)* | the reusable effects and their composition semantics |
| `Test_Format_Argument_List_Multi` | `.14` | `.15` | it is a `Must_Have` effect test, not a condition test |
| `Test_Effect_To_String`, `Test_Must_Have_To_String_Multi`, `Test_Must_Have_One_To_String`, `Test_Must_Not_Have_To_String`, `Test_And_Effect_To_String`, `Test_Fail_Effect_To_String_Custom`, `Test_Must_Have_To_String_Empty`, `Test_Must_Not_Have_To_String_Single`, `Test_Or_Effect_To_String` | `.15` | `none` | effect `To_String` introspection; the routines assert non-emptiness, never the message `.15`/`.16` state |
| `Test_Effect_Get_Referenced_Arguments`, `Test_And_Effect_Get_Refs`, `Test_Or_Effect_Get_Refs` | `.15` | `none` | effect argument-reference introspection; no statement governs it |
| `Test_Effect_Combinators_Reject_Null` | `.15` | `none` | null-child precondition; no statement governs it |
| `Test_Effects_Of_Any_Size` | `llr_5.3` | *(kept)* | captured handles sized by argument count (17/0/slice) |
| `Test_And_Effect_Both_Failure`, `Test_And_Effect_One_Failure` | `.15` | *(kept)* | AND composition outcomes |

Rules:

| routine | old | new | reason |
|---|---|---|---|
| `Test_Rule_Success`, `Test_Rule_Failure`, `Test_Rule_Condition_False`, `Test_Rule_With_Custom_Message`, `Test_Rule_With_Id`, `Test_Rule_As_Warning`, `Test_Rule_Always_Condition`, `Test_Rule_With_Message_Method` | `.16` | *(kept)* | rule condition/effect/message/severity, custom id, `As_Warning`, `With_Message` |
| `Test_Rule_Null_Condition`, `Test_Rule_Null_Effect` | `.16` | `none` | null members on a hand-built rule; no statement governs it |
| `Test_Rule_Auto_Message_Generation`, `Test_Rule_Effect_Error_Message` | `.16` | `none` | assert failure only; they never read the auto-generated message (`llr_9_val.17`) |
| `Test_Rule_Equality` | `.16` | `none` | rule equality; no statement governs it |

### `aclida_i18n_tests` (51 / 51 / 0 / 0)

Every tag was re-audited and kept. The four statements map cleanly:
`llr_16_i18n.3` (identity default / callback seam), `.2` (locale
detection/override/normalisation), `.4` (parameters and plural tuple forwarded
as-is, callback return rendered verbatim), `.1` (msgid/msgctxt inventory and
en-US identity goldens), plus `llr_12_help.20` for the delimiter annotation.
No routine asserts a behaviour outside its cited statement.

## Newly uncovered

`gmake trace-check` at `bf625a8` had **11** `E-TRACE-UNCOVERED`; after R2c-G it
has **20**. The nine new statements have no routine in `libs/cli/tests` that
asserts their behaviour. Each needs a real test (batch R2-T follow-up):

| statement | routine that lost it | what a real test must assert |
|---|---|---|
| `llr_17_env.5` | `Test_Declared_Default_Kept`, `Test_Out_Of_Scope_Not_Read_Nor_Defaulted` | Run with an `Empty` variable: default → Unset semantics; with `Set_Allow_Empty_Env` the empty raw value is passed through conversion as a present value. |
| `llr_17_env.6` | same | A Boolean environment entity that is unset, or empty without `Set_Allow_Empty_Env`, reports `Value_Source.Unset` (or `Default` with a default), never `Environment` with `False`. |
| `llr_17_env.9` | 6 × arity registration tests | Declare a compound mandatory-if rule (`Typed_Rules` + `Add_Constraint`) over environment entities and show it is enforced at validation time, not through an arity variant. |
| `llr_17_env.14` | `Test_Out_Of_Scope_Not_Validated` | A binding-phase conversion/validation error for a non-sensitive standalone entity names the exact variable, the raw failing value and the rejection reason. |
| `llr_17_env.15` | same | An invalid value read from an option-bound environment variable emits a span-less diagnostic with a `note` naming the variable, worded through the catalogue. |
| `llr_17_env.21` | `Test_Help_Lists_Entities_In_Scope` | The section `Definition_Entry` renders the variable name followed by `<NAME>` (required) / `[TYPE]` (optional) in the left column, the description on the right, and the default/arity/allowed-values annotations. |
| `llr_17_env.22` | same | By default only `Environment_Variable` entities are listed, while option-bound variables keep their inline `[env: NAME]`; the opt-in reserved category renders first and can be repositioned/hidden. |
| `llr_17_env.23` | `Test_Out_Of_Scope_Not_Validated` | A sensitive entity's raw value is absent from every error/diagnostic/log entry (including a binding-phase conversion failure) while the variable and reason are still stated. |
| `llr_17_env.24` | `Test_Help_Lists_Entities_In_Scope` | A sensitive entity's help entry shows only name/description/type/required status (never the environment value or a cleartext default); an `Is_Hidden` entity is omitted. |

These are genuine gaps, not regressions: the routines that used to carry the
tags never asserted those behaviours (the four help/diagnostic routines only
checked success/usage codes and the presence of variable names). The eleven
`bf625a8` ids stay uncovered: `llr_17_env.12/.13/.16/.25`, `llr_20_shell.32`,
`llr_21_command_ir_json_dump.10`, `llr_3_hooks.7`,
`llr_6_execution_context_narrow.4/.11`, `llr_7_exit_codes.12`,
`llr_8_parse.15`.

## Suspicious routines (no tag change; findings for a later batch)

- `aclida_env_tests`: the eight per-family `*_Env_Factory_Returns_Handle` tests
  assert only `Handle /= null`. They are the sole evidence for the umbrella
  `llr_17_env.1`; the assertion is weak (the non-null factory result is the only
  thing checked) even though the statement's type-separation / no-CLI-token /
  source-ladder clauses are untested.
- `aclida_env_tests`: `Test_Mandatory_With_Default_Violates_Precondition` relies
  on the compiler `Pre` firing; it is correct but couched in a comment that
  assumes the precondition only.
- `aclida_i18n_tests`: the "call-site sweep" identity goldens
  (`Test_*_Identity*`) pin the current en-US bytes and never install a callback
  that changes them; they prove the en-US source string, not that the call site
  routes through the seam. The `*_Callback_Params_*` routines are documented as
  "fail-by-design until routing"; both halves pass now, so the routing is in
  place, but the identity half would not catch a call site that stops
  consulting the seam.
- `aclida_i18n_tests`: `Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet`
  asserts installation timing (next pipeline entry), an implementation contract
  that is not spelled out in `llr_16_i18n.3`.
- `aclida_concrete_conditions_effects_tests`: `Test_Format_Argument_List_Multi`
  was mis-tagged `.14` (conditions) while it evaluates a `Must_Have` effect;
  now `.15`. Several `To_String`/`Get_Referenced_Arguments` routines only assert
  non-emptiness and cannot fail on a wrong message.

## Gate

1. `cd libs/cli/tests && alr build` — Success, zero errors.
2. `gmake test` — cli **2067** tests, 0 failed assertions, 0 unexpected errors
   (identical to `bf625a8`); docgen 311, style 182, reflow 87, common 90,
   aclida_terminal 28 — all 0 failures.
3. `gmake trace-check` — `52 file(s): 20 error(s), 0 warning(s)`, all
   `E-TRACE-UNCOVERED`. 11 are the `bf625a8` baseline; the 9 new ids are exactly
   the "Newly uncovered" list. No `E-TRACE-METHOD`.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written. Only the
seven group files above were touched. No merge, rebase or push.

---

## Follow-up (Terra review)

Terra re-sampled 34 routines (18 changed, 16 kept, incl. 10 i18n) and found 7
non-PRECISE tags (20.6 %), plus the unfixed A41 finding. All 7 are fixed; the
whole of `aclida_i18n_tests.adb` (51), every factory / registration /
class-membership / accessor routine of `aclida_env_tests.adb`, and every
`Present` / `Absent` / condition-construction routine of
`aclida_concrete_conditions_effects_tests.adb` were re-read against the
statement text. 24 tag lines changed (only `--@covers`).

### Changed tags (old → new)

`aclida_env_tests.adb` — 14:

| routine | old | new |
|---|---|---|
| 8 × `*_Env_Factory_Returns_Handle` (95–164) | `llr_17_env.1` | `none: factory handle creation only (Handle /= null); the hierarchy, binding-phase, help and value-source clauses of llr_17_env.1 are not exercised` |
| `Test_Integer_Env_Var_Class_Membership` (178) | `llr_17_env.2` | `none: class membership establishes only one part of the dedicated-type clause; the CLI-name absence, Set_Env_Name/Env_Is_Explicit and distinct registration path of llr_17_env.2 are not asserted` |
| `Test_Required_Single_Arity_Registration` (220) | `llr_17_env.7` | `none: factory arity storage only; Validate presence enforcement and the forbidden declared default of llr_17_env.7 are not exercised` |
| `Test_Optional_Single_Arity_Registration` (234) | `llr_17_env.7` | same `none:` |
| `Test_One_Or_More_Arity_Registration` (248) | `llr_17_env.7` | same `none:` |
| `Test_Zero_Or_More_Arity_Registration` (261) | `llr_17_env.7` | same `none:` |
| `Test_In_Range_Arity_Registration` (274) | `llr_17_env.7` | same `none:` |

Kept after the re-audit: `Test_String_Env_Var_Get_Env_Name` and
`Test_Env_Var_Factory_Sets_Env_Explicit` (`.2` — they verify the two
name/`Env_Is_Explicit` storage clauses the class test does not),
`Test_Mandatory_With_Default_Violates_Precondition` (`.7` — it does assert the
forbidden-default clause), the five alias tests, and the three registration
routines already `none:` from the first pass.

`aclida_concrete_conditions_effects_tests.adb` — 5:

| routine | old | new |
|---|---|---|
| `Test_Present_Condition_True` (182), `_False` (191), `Test_Absent_Condition_True` (201), `_False` (210), `Test_Condition_Argument_Access` (340) | `llr_5_validation_callback_arg_ref.3` | `none: condition evaluation through mock callbacks only; the captured-handle storage and absence of name-based runtime identity of llr_5_validation_callback_arg_ref.3 are not asserted` |

Kept: the AND/OR/NOT composition tests (`.14`), the effect tests (`.15`),
`Test_Effects_Of_Any_Size` (`llr_5.3`), the `none:` introspection/combinator
routines, and the rule tests from the first pass.

`aclida_i18n_tests.adb` — 5:

| routine | old | new |
|---|---|---|
| `Test_Translate_Invokes_Installed_Callback_Simple_Msgid` (500) | `llr_16_i18n.3 llr_16_i18n.4` | `llr_16_i18n.1` — it identifies one message by its msgid; it has no parameters (not `.4`) and does not run a framework-rendered message (not `.3`) |
| `Test_Root_Get_Translation_Function_Default_Null` (970) | `llr_16_i18n.3` | `none: a getter of the default callback pointer; no framework-rendered message is routed through the seam` |
| `Test_Root_Set_Get_Translation_Function_Roundtrip` (981) | `llr_16_i18n.3` | `none: setter/getter storage of a callback pointer only` |
| `Test_Root_Clear_Translation_Function_Restores_Null` (998) | `llr_16_i18n.3` | `none: clearing a callback pointer only` |
| `Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet` (1015) | `llr_16_i18n.3` | `none: an installation-timing detail absent from llr_16_i18n.3` (the A41 finding) |

The other 46 i18n routines were re-read and kept: the identity / deactivate /
null-translator default tests (`.3` default clause), the contextual and
verbatim-fallback seam tests (`.1`/`.3`), the plural and parameter routines
(`.4`), the locale detection/normalisation/override routines (`.2`), the
en-US identity goldens and callback parameter-order goldens (`.1`/`.4`), and
the delimiter annotation/jointing tests (`llr_12_help.20`, `.3`, `.4`). After
the change `.3` is still verified by the identity/default and delimiter
routines, and `.1`/`.2`/`.4` remain covered.

### Updated newly-uncovered list

`gmake trace-check` now reports **21** `E-TRACE-UNCOVERED` (the 11 of
`bf625a8` plus 10). Of the ten new ids, nine are genuinely unverified; the
tenth, `llr_17_env.15`, is really verified by a **config-v2 file that Group G
must not edit**:

| statement | status | routine that lost it / real evidence |
|---|---|---|
| `llr_17_env.1` | truly unverified | the eight factory handle tests now `none:`; a real test must show the entity is a dedicated `Environment_Variable` with no CLI token, resolved in the binding phase with only environment/default sources |
| `llr_17_env.5` | truly unverified | `Test_Declared_Default_Kept`, `Test_Out_Of_Scope_Not_Read_Nor_Defaulted`; Empty-vs-Unset and `Set_Allow_Empty_Env` |
| `llr_17_env.6` | truly unverified | same; unset/empty Boolean entity → `Unset`/`Default`, never `Environment`/`False` |
| `llr_17_env.9` | truly unverified | the six arity tests; a `Typed_Rule` + `Add_Constraint` mandatory-if rule over environment entities |
| `llr_17_env.14` | truly unverified | `Test_Out_Of_Scope_Not_Validated`; binding error names the variable, raw value and reason |
| `llr_17_env.15` | **verified, mis-tagged** | `aclida_parse_diagnostics_tests.adb:564` `Test_Env_Value_Error` asserts `APP_WORKERS=bogus` as a span-less diagnostic with the `= note:` naming the environment variable. That config-v2 file currently cites unrelated parse ids; the correct tag `llr_17_env.15` will be added when the config-v2 files are re-tagged. It is not untested. |
| `llr_17_env.21` | truly unverified | `Test_Help_Lists_Entities_In_Scope`; `Definition_Entry` placeholder and annotations |
| `llr_17_env.22` | truly unverified | same; standalone-only listing vs option-bound inline `[env:]` and the opt-in reserved category |
| `llr_17_env.23` | truly unverified | `Test_Out_Of_Scope_Not_Validated`; standalone sensitive entity raw value in a binding error |
| `llr_17_env.24` | truly unverified | `Test_Help_Lists_Entities_In_Scope`; sensitive/hidden help masking/omission |

The eleven `bf625a8` ids stay uncovered: `llr_17_env.12/.13/.16/.25`,
`llr_20_shell.32`, `llr_21_command_ir_json_dump.10`, `llr_3_hooks.7`,
`llr_6_execution_context_narrow.4/.11`, `llr_7_exit_codes.12`,
`llr_8_parse.15`.

### Gate (follow-up)

1. `cd libs/cli/tests && alr build` — Success, 0 errors.
2. `gmake test` — cli **2067 / 0 / 0**; docgen 311, style 182, reflow 87,
   common 90, aclida_terminal 28 — all 0 failures (unchanged).
3. `gmake trace-check` — `52 file(s): 21 error(s), 0 warning(s)`, all
   `E-TRACE-UNCOVERED`; no `E-TRACE-METHOD`.
