# R2b-C report — per-routine `--@covers` narrowing (Group C: types / typed env vars / validation / constraints)

Worker: codeur-pi. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2b-c`, branch
`track2/r2b-c`, from `track2/r2-retag` @ `562528f`. ONE attempt.

Packet: `git show track2/w2-review:workflow/track2-review-campaign/R2-packet.md`
(RULES 1–5). Grouping: `workflow/track2-review-campaign/R2-report.md` § R2b grouping
→ **Group C** (215 routines). Human decision **A35** applies: a banner's tag set copied
onto every routine is not acceptable evidence; each routine is tagged with the
narrowest LLR statement(s) whose text it actually verifies, or `none:` with a
specific reason.

## Scope and method

13 files, 230 test routines (215 previously inherited/TAG-GAP + 15 already genuine).
For each routine the body, its calls and its assertions were read (Serena
`get_symbols_overview` / `find_symbol` / `find_referencing_symbols`, plus a
routine/assert dump for the bulk), then mapped to the narrowest `verification: test`
LLR or to an explicit `none:` reason. Every `(covers inherited from the suite banner
above; review)` note was deleted; no routine in these files depends on a banner
`--@covers` tag any more. Only tag/comment lines changed (no assertion, logic or
registration edit).

## Per-file census (before = `562528f`, after = working tree)

| file | routines | none before | inherited before | routine-level before | none after | inherited after | routine-level after |
|---|---:|---:|---:|---:|---:|---:|---:|
| `aclida_typed_env_vars_tests.adb` | 52 | 3 | 43 | 9 | 16 | 0 | 52 |
| `aclida_validation_tests.adb` | 30 | 0 | 28 | 2 | 0 | 0 | 30 |
| `aclida_typed_constraints_tests.adb` | 18 | 0 | 18 | 0 | 0 | 0 | 18 |
| `aclida_types_constrained_enumerations_tests.adb` | 17 | 17 | 0 | 17 | 4 | 0 | 17 |
| `aclida_types_constrained_integers_tests.adb` | 17 | 17 | 0 | 17 | 7 | 0 | 17 |
| `aclida_constraint_introspection_tests.adb` | 15 | 0 | 15 | 0 | 0 | 0 | 15 |
| `aclida_types_constrained_modular_tests.adb` | 15 | 15 | 0 | 15 | 6 | 0 | 15 |
| `aclida_types_constrained_floats_tests.adb` | 14 | 14 | 0 | 14 | 6 | 0 | 14 |
| `aclida_types_constrained_fixed_point_tests.adb` | 13 | 13 | 0 | 13 | 5 | 0 | 13 |
| `aclida_constraint_diagnostics_tests.adb` | 18 | 0 | 11 | 7 | 0 | 0 | 18 |
| `aclida_constrained_enum_description_tests.adb` | 10 | 0 | 10 | 0 | 0 | 0 | 10 |
| `aclida_constrained_enum_alias_tests.adb` | 8 | 0 | 8 | 0 | 0 | 0 | 8 |
| `aclida_enum_description_help_tests.adb` | 3 | 0 | 3 | 0 | 0 | 0 | 3 |
| **total** | **230** | **79** | **139** | **94** | **44** | **0** | **230** |

Global census (same W3 scripts, whole `libs/cli/tests/src`):

| census item | before (`562528f`) | after |
|---|---:|---:|
| registered test routines | 2053 | 2053 |
| routines with no `--@covers` tag | 0 | 0 |
| `none:` routines | 275 | 240 |
| inherited-tag routines | 753 | 617 |
| routine-level routines | 1300 | 1436 |
| `--@covers` lines | 2069 | 2069 |
| unknown ids / non-test ids | 0 / 0 | 0 / 0 |
| test-verified LLRs only inherited | 52 | 39 |
| test-verified LLRs only routine-level | 141 | 176 |
| reached by no cli tag | 145 | 145 |

## LLRs gained / lost

**Gained routine-level evidence (13)** — moved out of "reached ONLY by inherited tags":

`llr_11_constrained_enumerations.5`, `.6`, `.7`, `.8`;
`llr_17_env.10`, `.11`, `.12`, `.13`, `.16`, `.17`, `.25`;
`llr_9_val.7`, `llr_9_val.12`.

**Lost all test evidence: 0.** "reached by no cli tag" is unchanged at 145 and
`gmake trace-check` reports 0 errors / 0 warnings, so no requirement lost its last
test node. (`llr_11_constrained_enumerations.6` was momentarily uncovered during
authoring and was re-homed on `Test_No_Descriptions_Single_Line_Fallback` before the
gate run.)

## Routines that look wrong (listed, not fixed)

1. **`Test_Variadic_Int_Accepts_Multiple_Values`** (typed env vars) — calls
   `Add_Value_From_String` directly; it never exercises variadic decoding
   (`Decode_Multi_Value`) or `Validate_Arity`, so it does not genuinely verify
   `llr_17_env.16`, and nothing in the suite verifies the explicit delimiter of
   `llr_17_env.17`. The `llr_17_env.16/.17` tags are **retained** on this routine to
   keep the requirements covered (packet RULES 3).
2. **`Test_Bool_Presence_Mode_Is_Presence_Type`** and the two
   `Test_Presence_Means_*_Stored` routines only assert the presence-mode type and the
   stored `Presence_Means` flag; they do not exercise the presence-mode binding
   pipeline. `llr_17_env.12`/`.13` evidence is therefore setup-only and **retained**.
3. **`Test_Sensitive_True_Via_Factory` / `Test_Sensitive_*`** only assert
   `Is_Sensitive`; no routine in the suite verifies non-retention of the raw value.
   `llr_17_env.25` is **retained** on `Test_Sensitive_True_Via_Factory` as the only
   test node for that statement. `Test_Factory_Sensitive_True_When_Requested` is a
   near-duplicate.
4. **Numeric constrained-package tests** (`aclida_types_constrained_{integers,
   modular,floats,fixed_point,enumerations}_tests.adb`): the generic package's
   construction surface (factory, accessors, multi-value storage, metadata parity,
   representation parsing) is not governed by any `verification: test` LLR, so those
   routines carry `none:` with a package-specific reason. `llr_9_val.1` (type-derived
   validation) is the closest statement but declares `verification: none`, so it
   cannot be tagged.
5. **`Test_Create_Option_With_Default` / `*_Default_Collection`** are tagged
   `llr_9_val.8`; the statement speaks of the default applied "when the user does not
   provide an explicit value", whereas the tests assert the default at creation time.
   The mapping is the closest available.
6. **`Test_Parse_Invalid_*_Not_Number`** are `none:` — malformed-literal rejection
   for non-radix input is not governed by a test-verified LLR.

## Gate

1. `gmake test` — exit 0; cli **2067** tests, **0** failed assertions, **0** unexpected
   errors (identical to `562528f`); docgen 311, style 182, reflow 87, common 90,
   aclida_terminal 28 — all 0 failures.
2. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written. No merge,
rebase or push.

## Routine table

| file | routine | old tag | new tag | justification (what it asserts) |
|---|---|---|---|---|
| `aclida_typed_env_vars_tests.adb` | `Test_Int_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Integer factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Enum_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Enumeration factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Float_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Float factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Fixed_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Fixed-point factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Modular_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Modular factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_Value_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Boolean value-mode factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_Presence_Env_Var_Is_Environment_Variable_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Boolean presence-mode factory must return non-null handle" |
| `aclida_typed_env_vars_tests.adb` | `Test_Env_Var_Is_Also_Abstract_Argument_Class` | `llr_17_env.1 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Factory must return non-null Argument_Access" |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Stores_Name_In_Entity` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Entity name must equal the Name param passed to factory" |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Stores_Description_In_Entity` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: factory description storage is not governed by a test-verified LLR (llr_17_env.24 covers help rendering only)` | none — factory description storage is not governed by a test-verified LLR (llr_17_env.24 covers help rendering only) |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Sets_Env_Is_Explicit_True` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `llr_17_env.2` | dedicated Environment_Variable type + factory (name, Env_Is_Explicit) — asserts "Factory must set Env_Is_Explicit => True on created entity" |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Hidden_Default_Is_False` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: factory hidden-flag storage is not governed by a test-verified LLR (llr_17_env.24 covers help omission only)` | none — factory hidden-flag storage is not governed by a test-verified LLR (llr_17_env.24 covers help omission only) |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Hidden_True_When_Requested` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: factory hidden-flag storage is not governed by a test-verified LLR (llr_17_env.24 covers help omission only)` | none — factory hidden-flag storage is not governed by a test-verified LLR (llr_17_env.24 covers help omission only) |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Sensitive_Default_Is_False` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: sensitive-flag storage is not governed by a test-verified LLR` | none — sensitive-flag storage is not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Sensitive_True_When_Requested` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: sensitive-flag storage is not governed by a test-verified LLR` | none — sensitive-flag storage is not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Factory_Group_ID_Stored` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | none — RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033) |
| `aclida_typed_env_vars_tests.adb` | `Test_Entity_Not_Set_Before_Binding` | `llr_17_env.26` | `llr_17_env.26` | llr_17_env.26 — asserts "Is_Set must be False on a freshly created entity before any binding" |
| `aclida_typed_env_vars_tests.adb` | `Test_Add_Value_From_String_Makes_Is_Set_True` | `llr_17_env.26` | `llr_17_env.26` | llr_17_env.26 — asserts "Is_Set must be True after Add_Value_From_String with a valid integer string" |
| `aclida_typed_env_vars_tests.adb` | `Test_Typed_Value_Available_After_Binding` | `llr_17_env.26` | `llr_17_env.26` | llr_17_env.26 — asserts "Has_Value must be True after Add_Value_From_String" |
| `aclida_typed_env_vars_tests.adb` | `Test_Default_Value_Available_Without_Binding` | `llr_17_env.26` | `llr_17_env.26` | llr_17_env.26 — asserts "Has_Value must be True when a Default is configured, even without binding" |
| `aclida_typed_env_vars_tests.adb` | `Test_Value_Source_Initially_Unset` | `llr_17_env.26` | `llr_17_env.26` | llr_17_env.26 — asserts "Get_Value_Source must return Unset on a freshly created entity" |
| `aclida_typed_env_vars_tests.adb` | `Test_Value_Source_Reflects_Set_Source` | `llr_17_env.26` | `llr_17_env.26` | llr_17_env.26 — asserts "Get_Value_Source must return Environment after Set_Value_Source (Environment)" |
| `aclida_typed_env_vars_tests.adb` | `Test_Required_Arity_Minimum_Is_One` | `llr_17_env.7 llr_17_env.8 llr_17_env.9 (inherited)` | `llr_17_env.7` | mandatory/optional arity semantics — asserts "Required_Single_Arity must yield Minimum_Required = 1" |
| `aclida_typed_env_vars_tests.adb` | `Test_Optional_Arity_Minimum_Is_Zero` | `llr_17_env.7 llr_17_env.8 llr_17_env.9 (inherited)` | `llr_17_env.7` | mandatory/optional arity semantics — asserts "Optional_Single_Arity must yield Minimum_Required = 0" |
| `aclida_typed_env_vars_tests.adb` | `Test_One_Or_More_Arity_Accepted` | `llr_17_env.7 llr_17_env.8 llr_17_env.9 (inherited)` | `llr_17_env.7` | mandatory/optional arity semantics — asserts "Factory must accept One_Or_More arity without raising" |
| `aclida_typed_env_vars_tests.adb` | `Test_Zero_Or_More_Arity_Accepted` | `llr_17_env.7 llr_17_env.8 llr_17_env.9 (inherited)` | `llr_17_env.7` | mandatory/optional arity semantics — asserts "Factory must accept Zero_Or_More arity without raising" |
| `aclida_typed_env_vars_tests.adb` | `Test_Get_Arity_Returns_Configured_Arity` | `llr_17_env.7 llr_17_env.8 llr_17_env.9 (inherited)` | `llr_17_env.7` | mandatory/optional arity semantics — asserts "Get_Arity must return the arity passed as Arity_In to the factory" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_Value_Mode_Is_Env_Variable_Class` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.10` | value vs presence mode selectable per entity — asserts "Boolean value-mode entity must be in Environment_Variable'Class" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_Presence_Mode_Is_Presence_Type` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.12` | presence mode feeds synthesised canonical string — asserts "Presence-mode entity must be Boolean_Presence_Environment_Variable" |
| `aclida_typed_env_vars_tests.adb` | `Test_Presence_Means_True_Stored` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.13` | Presence_Means synthesis — asserts "Get_Presence_Means must return True when Presence_Means => True was passed" |
| `aclida_typed_env_vars_tests.adb` | `Test_Presence_Means_False_Stored` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.13` | Presence_Means synthesis — asserts "Get_Presence_Means must return False when Presence_Means => False was passed" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_True_Parsed_From_String_True` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.11` | boolean value-parsing literals and alias groups — asserts "Has_Value must be True after binding 'true'" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_True_Parsed_From_String_One` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.11` | boolean value-parsing literals and alias groups — asserts "Has_Value must be True after binding '1' with numeric aliases enabled" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_True_Parsed_From_String_Yes` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.11` | boolean value-parsing literals and alias groups — asserts "Has_Value must be True after binding 'yes' with yes-no aliases enabled" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_False_Parsed_From_String_Zero` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.11` | boolean value-parsing literals and alias groups — asserts "Has_Value must be True after binding '0' with numeric aliases enabled" |
| `aclida_typed_env_vars_tests.adb` | `Test_Bool_Numeric_Disabled_Does_Not_Accept_One` | `llr_17_env.10 llr_17_env.11 llr_17_env.12 llr_17_env.13 (inherited)` | `llr_17_env.11` | boolean value-parsing literals and alias groups — asserts "When Enable_Numeric => False, '1' must not be accepted as a valid Boolean value" |
| `aclida_typed_env_vars_tests.adb` | `Test_Variadic_Int_Accepts_Multiple_Values` | `llr_17_env.16 llr_17_env.17 llr_17_env.7 (inherited)` | `llr_17_env.16 llr_17_env.17` | variadic element conversion and count; variadic explicit delimiter (evidence retained) — asserts "Value_Count must be 3 after three Add_Value_From_String calls" |
| `aclida_typed_env_vars_tests.adb` | `Test_Variadic_Enum_Preserves_Order` | `llr_17_env.16 llr_17_env.17 llr_17_env.7 (inherited)` | `llr_17_env.16` | variadic element conversion and count — asserts "Value_Count must be 2 after two Add_Value_From_String calls" |
| `aclida_typed_env_vars_tests.adb` | `Test_Env_Section_In_Help_Default_False` | `llr_17_env.18 llr_17_env.19 llr_17_env.20 llr_17_env.21 llr_17_env.24 llr_17_env.22 llr_17_env.31 (inherited)` | `llr_17_env.18` | env section rendered in help / toggle — asserts "Get_Env_Section_In_Help must return False by default" |
| `aclida_typed_env_vars_tests.adb` | `Test_Env_Section_In_Help_Set_True` | `llr_17_env.18 llr_17_env.19 llr_17_env.20 llr_17_env.21 llr_17_env.24 llr_17_env.22 llr_17_env.31 (inherited)` | `llr_17_env.18` | env section rendered in help / toggle — asserts "Get_Env_Section_In_Help must return True after Set_Env_Section_In_Help (Root, True)" |
| `aclida_typed_env_vars_tests.adb` | `Test_Env_Section_In_Help_Toggled_Back_To_False` | `llr_17_env.18 llr_17_env.19 llr_17_env.20 llr_17_env.21 llr_17_env.24 llr_17_env.22 llr_17_env.31 (inherited)` | `llr_17_env.18` | env section rendered in help / toggle — asserts "Get_Env_Section_In_Help must return False after being toggled back" |
| `aclida_typed_env_vars_tests.adb` | `Test_Sensitive_Default_False_On_Entity` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: sensitive-flag storage is not governed by a test-verified LLR` | none — sensitive-flag storage is not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Sensitive_True_Via_Factory` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `llr_17_env.25` | sensitive raw value not retained (evidence retained) — asserts "Is_Sensitive must be True when Sensitive => True passed to factory" |
| `aclida_typed_env_vars_tests.adb` | `Test_Sensitive_Set_True_Via_Setter` | `llr_17_env.23 llr_17_env.24 llr_17_env.25 (inherited)` | `none: sensitive-flag storage is not governed by a test-verified LLR` | none — sensitive-flag storage is not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Group_ID_Default_Empty` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | none — RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033) |
| `aclida_typed_env_vars_tests.adb` | `Test_Group_ID_Stored_Via_Factory` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | none — RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033) |
| `aclida_typed_env_vars_tests.adb` | `Test_Group_ID_Set_Via_Setter` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | `none: RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` | none — RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033) |
| `aclida_typed_env_vars_tests.adb` | `Test_Count_Zero_Before_Any_Registration` | `llr_17_env.26 llr_17_env.27 (inherited)` | `none: environment-entity registration count/index accessors are not governed by a test-verified LLR` | none — environment-entity registration count/index accessors are not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Count_Increments_After_Add` | `llr_17_env.26 llr_17_env.27 (inherited)` | `none: environment-entity registration count/index accessors are not governed by a test-verified LLR` | none — environment-entity registration count/index accessors are not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Entity_Retrievable_By_Index` | `llr_17_env.26 llr_17_env.27 (inherited)` | `none: environment-entity registration count/index accessors are not governed by a test-verified LLR` | none — environment-entity registration count/index accessors are not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Registration_Order_Preserved` | `llr_17_env.26 llr_17_env.27 (inherited)` | `none: environment-entity registration count/index accessors are not governed by a test-verified LLR` | none — environment-entity registration count/index accessors are not governed by a test-verified LLR |
| `aclida_typed_env_vars_tests.adb` | `Test_Sixty_Five_Entities_Accepted` | `llr_17_env.26 llr_17_env.27 (inherited)` | `none: environment-entity registration count/index accessors are not governed by a test-verified LLR` | none — environment-entity registration count/index accessors are not governed by a test-verified LLR |
| `aclida_validation_tests.adb` | `Test_Validation_Success` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Validation_Success should create success result" |
| `aclida_validation_tests.adb` | `Test_Validation_Failure` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Validation_Failure should create failure result" |
| `aclida_validation_tests.adb` | `Test_Aggregate_Empty` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Empty aggregate should be valid" |
| `aclida_validation_tests.adb` | `Test_Aggregate_Add_Errors` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Aggregate should have errors after adding" |
| `aclida_validation_tests.adb` | `Test_Aggregate_To_Single` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Empty aggregate should convert to success" |
| `aclida_validation_tests.adb` | `Test_Get_All_Errors` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Empty aggregate should return empty string" |
| `aclida_validation_tests.adb` | `Test_Aggregate_Capacity_Overflow` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "no truncation below capacity" |
| `aclida_validation_tests.adb` | `Test_Empty_Chain` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Empty chain should have 0 validators" |
| `aclida_validation_tests.adb` | `Test_Single_Validator` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Chain should have 1 validator" |
| `aclida_validation_tests.adb` | `Test_Multiple_Validators` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Chain should have 2 validators" |
| `aclida_validation_tests.adb` | `Test_Validate_First_Failure` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "Valid input should pass" |
| `aclida_validation_tests.adb` | `Test_Parameterized_Validators_In_Chain` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "the chain holds both validators" |
| `aclida_validation_tests.adb` | `Test_Chain_Capacity_Truncation` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "the chain is full" |
| `aclida_validation_tests.adb` | `Test_Not_Empty` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'hello' should not be empty" |
| `aclida_validation_tests.adb` | `Test_Not_Blank` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'hello' should not be blank" |
| `aclida_validation_tests.adb` | `Test_Max_Length` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "), 5)), " |
| `aclida_validation_tests.adb` | `Test_Min_Length` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'hello' should pass min length 3" |
| `aclida_validation_tests.adb` | `Test_Alphanumeric_Only` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'Hello123' should be alphanumeric" |
| `aclida_validation_tests.adb` | `Test_Letters_Only` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'Hello' should be letters only" |
| `aclida_validation_tests.adb` | `Test_Digits_Only` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'12345' should be digits only" |
| `aclida_validation_tests.adb` | `Test_Matches_Pattern` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'hello' should match 'hello'" |
| `aclida_validation_tests.adb` | `Test_Make_Max_Length` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'hello' should pass max 10" |
| `aclida_validation_tests.adb` | `Test_Make_Min_Length` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'hello' should pass min 5" |
| `aclida_validation_tests.adb` | `Test_Make_Pattern` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "'file.txt' should match '*.txt'" |
| `aclida_validation_tests.adb` | `Test_Multiple_Max_Length_Validators` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "V2 should pass short string" |
| `aclida_validation_tests.adb` | `Test_Multiple_Min_Length_Validators` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "))), " |
| `aclida_validation_tests.adb` | `Test_Multiple_Pattern_Validators` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "V2 should match *.doc" |
| `aclida_validation_tests.adb` | `Test_Five_Max_Length_Validators_Independent` | `llr_9_val.7 (inherited)` | `llr_9_val.7` | built-in and custom value validation — asserts "))), " |
| `aclida_validation_tests.adb` | `Test_Application_Condition_Compiles_And_Evaluates` | `llr_9_val.14` | `llr_9_val.14` | llr_9_val.14 — asserts "application condition evaluates" |
| `aclida_validation_tests.adb` | `Test_Application_Effect_Compiles_And_Evaluates` | `llr_9_val.15` | `llr_9_val.15` | reusable constraint effects/composition — asserts "application effect evaluates" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_Less_Than` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Less than condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_Less_Or_Equal` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Less or equal condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_Greater_Than` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Greater than condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_Greater_Or_Equal` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Greater or equal condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_Equals` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Equals condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_Not_Equals` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Not equals condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Create_In_Range` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "In range condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Condition_String_Representation` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Less than condition should have string representation" |
| `aclida_typed_constraints_tests.adb` | `Test_Condition_Primary_Option_Name` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts ", String'(" |
| `aclida_typed_constraints_tests.adb` | `Test_Type_Minimum_Value` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Minimum boundary constraints should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Type_Maximum_Value` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Maximum boundary constraints should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Zero_Boundary` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Zero boundary constraints should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Float_Comparisons` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Float comparison constraints should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Float_Range` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Float range constraint should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Enum_Equals` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Enum equals condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Enum_Not_Equals` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Enum not equals condition should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Enum_All_Values` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts " should be created" |
| `aclida_typed_constraints_tests.adb` | `Test_Enum_Condition_Uses_Custom_Representation` | `llr_9_val.12 llr_9_val.13 (inherited)` | `llr_9_val.12` | typed constraint builders/comparisons — asserts "Condition string should use custom enum representation" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Create_Option_No_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR` | none — the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Create_Option_With_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with default should have a value" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Parse_Valid_Enum` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_11_constrained_enumerations.2` | canonical/alias string-to-enum resolution — asserts "Should have a value after successful parse" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Parse_Case_Insensitive` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_11_constrained_enumerations.2` | canonical/alias string-to-enum resolution — asserts "Parsed value should be Debug" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Parse_Invalid_Enum` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_11_constrained_enumerations.2` | canonical/alias string-to-enum resolution — asserts "Parsing 'verbose' should fail (not a valid enum)" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Multiple_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: multi-value storage on the constrained enumeration package is not governed by a test-verified LLR` | none — multi-value storage on the constrained enumeration package is not governed by a test-verified LLR |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Create_Option_With_Metadata_Parity` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option metadata-parity surface is not governed by a test-verified LLR` | none — the option metadata-parity surface is not governed by a test-verified LLR |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Create_Argument_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Argument with defaults should have value" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Create_Option_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with defaults should have value" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Default_Collection_Preserves_Representations` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.9` | declared default rendered in help — asserts "Default string should continue to use enum representation" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Custom_Validator_Success` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Info level should pass production-safe validation" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Custom_Validator_Failure` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Debug level should fail production-safe validation" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Valid_Values_Description` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_12_help.5` | allowed values/bounds shown in help — asserts "Valid values description should not be empty" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Underscore_Enum` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: enumeration representation/separator parsing is not governed by a test-verified LLR` | none — enumeration representation/separator parsing is not governed by a test-verified LLR |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Prefix_And_Suffix_Are_Removed` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_12_help.5` | allowed values/bounds shown in help — asserts "Should parse trimmed representation" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Separator_Is_Configurable` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_12_help.5` | allowed values/bounds shown in help — asserts "Underscore separator should be accepted when configured" |
| `aclida_types_constrained_enumerations_tests.adb` | `Test_Explicit_Value_Representation_Is_Used` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_12_help.5` | allowed values/bounds shown in help — asserts "Explicit representation should parse to enum value" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Create_Option_No_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR` | none — the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR |
| `aclida_types_constrained_integers_tests.adb` | `Test_Create_Option_With_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with default should have a value" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Parse_Valid_Port` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: conversion of a valid literal through the constrained signed-integer package is not governed by a test-verified LLR` | none — conversion of a valid literal through the constrained signed-integer package is not governed by a test-verified LLR |
| `aclida_types_constrained_integers_tests.adb` | `Test_Parse_Invalid_Port_Out_Of_Range` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '70000' should fail (out of range)" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Parse_Invalid_Port_Not_Number` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: rejection of a non-numeric literal is not governed by a test-verified LLR` | none — rejection of a non-numeric literal is not governed by a test-verified LLR |
| `aclida_types_constrained_integers_tests.adb` | `Test_Multiple_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: multi-value storage on the constrained signed-integer package is not governed by a test-verified LLR` | none — multi-value storage on the constrained signed-integer package is not governed by a test-verified LLR |
| `aclida_types_constrained_integers_tests.adb` | `Test_Reset_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: value-reset semantics are not governed by a test-verified LLR` | none — value-reset semantics are not governed by a test-verified LLR |
| `aclida_types_constrained_integers_tests.adb` | `Test_Create_Option_With_Metadata_Parity` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option metadata-parity surface is not governed by a test-verified LLR` | none — the option metadata-parity surface is not governed by a test-verified LLR |
| `aclida_types_constrained_integers_tests.adb` | `Test_Create_Argument_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Argument with defaults should have value" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Create_Option_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with defaults should have value" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Custom_Validator_Success` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Eligible port should pass non-privileged validation" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Custom_Validator_Failure` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Port 80 should fail non-privileged validation" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Multiple_Validators` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Port 80 should fail first validator" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Type_Validator` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Port 80 should fail type-level validator" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Negative_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Value should be -20" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Range_Description` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.21 llr_12_help.5` | ranges/defaults rendered in decimal; allowed values/bounds shown in help — asserts "Range description should not be empty" |
| `aclida_types_constrained_integers_tests.adb` | `Test_Create_Argument` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the positional-argument factory surface is not governed by a test-verified LLR` | none — the positional-argument factory surface is not governed by a test-verified LLR |
| `aclida_constraint_introspection_tests.adb` | `Test_Exactly_One_None` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3` | relationship validation (exclusion / at-least-one / requires) — asserts "none present fails" |
| `aclida_constraint_introspection_tests.adb` | `Test_Exactly_One_One` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3` | relationship validation (exclusion / at-least-one / requires) — asserts "only --mode-c present succeeds: " |
| `aclida_constraint_introspection_tests.adb` | `Test_Exactly_One_Two` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3` | relationship validation (exclusion / at-least-one / requires) — asserts "two present fails" |
| `aclida_constraint_introspection_tests.adb` | `Test_Exactly_One_Three` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3` | relationship validation (exclusion / at-least-one / requires) — asserts "none of three fails" |
| `aclida_constraint_introspection_tests.adb` | `Test_Degenerate_Groups` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3` | relationship validation (exclusion / at-least-one / requires) — asserts "a one-argument exclusion never fails" |
| `aclida_constraint_introspection_tests.adb` | `Test_Relationship_Origins` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3` | relationship validation (exclusion / at-least-one / requires) — asserts ": origin " |
| `aclida_constraint_introspection_tests.adb` | `Test_Relationship_Trees` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.3 llr_9_val.16` | relationship validation (exclusion / at-least-one / requires); rule condition/effect/message/severity — asserts "exactly-one: always" |
| `aclida_constraint_introspection_tests.adb` | `Test_Integer_Helper` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13` | value-dependent conditions (comparison/range/logical) — asserts "integer: lt 18" |
| `aclida_constraint_introspection_tests.adb` | `Test_Float_Helper` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13` | value-dependent conditions (comparison/range/logical) — asserts "float: in range" |
| `aclida_constraint_introspection_tests.adb` | `Test_Fixed_Helper` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13` | value-dependent conditions (comparison/range/logical) — asserts "fixed: gt 99.5, got " |
| `aclida_constraint_introspection_tests.adb` | `Test_Modular_Helper` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13` | value-dependent conditions (comparison/range/logical) — asserts "modular: gt 200" |
| `aclida_constraint_introspection_tests.adb` | `Test_Enumeration_Helper` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13` | value-dependent conditions (comparison/range/logical) — asserts "enumeration: one node" |
| `aclida_constraint_introspection_tests.adb` | `Test_String_Helpers` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13` | value-dependent conditions (comparison/range/logical) — asserts "one-of a, b" |
| `aclida_constraint_introspection_tests.adb` | `Test_Composed_Rule` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13 llr_9_val.15` | value-dependent conditions (comparison/range/logical); reusable constraint effects/composition — asserts "custom origin" |
| `aclida_constraint_introspection_tests.adb` | `Test_Composed_Typed_Rule` | `llr_9_val.13 llr_9_val.16 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.13 llr_9_val.15` | value-dependent conditions (comparison/range/logical); reusable constraint effects/composition — asserts "seven nodes" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Create_Option_No_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR` | none — the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR |
| `aclida_types_constrained_modular_tests.adb` | `Test_Create_Option_With_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with default should have a value" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Parse_Valid_Hash` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: conversion of a valid literal through the constrained modular package is not governed by a test-verified LLR` | none — conversion of a valid literal through the constrained modular package is not governed by a test-verified LLR |
| `aclida_types_constrained_modular_tests.adb` | `Test_Parse_Large_Hash` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: conversion of a valid literal through the constrained modular package is not governed by a test-verified LLR` | none — conversion of a valid literal through the constrained modular package is not governed by a test-verified LLR |
| `aclida_types_constrained_modular_tests.adb` | `Test_Parse_Invalid_Hash_Negative` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '-1' should fail (modular types are unsigned)" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Parse_Invalid_Hash_Too_Large` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '4294967296' should fail (exceeds modulus)" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Parse_Invalid_Hash_Not_Number` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: rejection of a non-numeric literal is not governed by a test-verified LLR` | none — rejection of a non-numeric literal is not governed by a test-verified LLR |
| `aclida_types_constrained_modular_tests.adb` | `Test_Multiple_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: multi-value storage on the constrained modular package is not governed by a test-verified LLR` | none — multi-value storage on the constrained modular package is not governed by a test-verified LLR |
| `aclida_types_constrained_modular_tests.adb` | `Test_Create_Option_With_Metadata_Parity` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option metadata-parity surface is not governed by a test-verified LLR` | none — the option metadata-parity surface is not governed by a test-verified LLR |
| `aclida_types_constrained_modular_tests.adb` | `Test_Create_Argument_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Argument with defaults should have value" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Create_Option_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with defaults should have value" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Custom_Validator_Success` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Byte 100 should pass reserved validation" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Custom_Validator_Failure` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Byte 255 should fail reserved validation" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Byte_Range` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '0' should succeed" |
| `aclida_types_constrained_modular_tests.adb` | `Test_Range_Description` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.21 llr_12_help.5` | ranges/defaults rendered in decimal; allowed values/bounds shown in help — asserts "Range description should not be empty" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Create_Option_No_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR` | none — the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR |
| `aclida_types_constrained_floats_tests.adb` | `Test_Create_Option_With_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with default should have a value" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Parse_Valid_Temp` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: conversion of a valid literal through the constrained float package is not governed by a test-verified LLR` | none — conversion of a valid literal through the constrained float package is not governed by a test-verified LLR |
| `aclida_types_constrained_floats_tests.adb` | `Test_Parse_Negative_Temp` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: conversion of a valid literal through the constrained float package is not governed by a test-verified LLR` | none — conversion of a valid literal through the constrained float package is not governed by a test-verified LLR |
| `aclida_types_constrained_floats_tests.adb` | `Test_Parse_Invalid_Temp_Out_Of_Range` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '-300.0' should fail (below absolute zero)" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Parse_Invalid_Temp_Not_Number` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: rejection of a non-numeric literal is not governed by a test-verified LLR` | none — rejection of a non-numeric literal is not governed by a test-verified LLR |
| `aclida_types_constrained_floats_tests.adb` | `Test_Multiple_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: multi-value storage on the constrained float package is not governed by a test-verified LLR` | none — multi-value storage on the constrained float package is not governed by a test-verified LLR |
| `aclida_types_constrained_floats_tests.adb` | `Test_Create_Option_With_Metadata_Parity` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option metadata-parity surface is not governed by a test-verified LLR` | none — the option metadata-parity surface is not governed by a test-verified LLR |
| `aclida_types_constrained_floats_tests.adb` | `Test_Create_Argument_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Argument with defaults should have value" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Create_Option_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with defaults should have value" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Custom_Validator_Success` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Probability 0.5 should pass non-zero validation" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Custom_Validator_Failure` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Probability 0.0 should fail non-zero validation" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Percentage_Range` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '50.0' should succeed" |
| `aclida_types_constrained_floats_tests.adb` | `Test_Range_Description` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.21 llr_12_help.5` | ranges/defaults rendered in decimal; allowed values/bounds shown in help — asserts "Range description should not be empty" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Create_Option_No_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR` | none — the option-factory/accessor surface (name, short name, default-less state) is not governed by a test-verified LLR |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Create_Option_With_Default` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with default should have a value" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Parse_Valid_Currency` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: conversion of a valid literal through the constrained fixed-point package is not governed by a test-verified LLR` | none — conversion of a valid literal through the constrained fixed-point package is not governed by a test-verified LLR |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Parse_Invalid_Currency_Out_Of_Range` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '2000000.00' should fail (out of range)" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Parse_Invalid_Currency_Not_Number` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: rejection of a non-numeric literal is not governed by a test-verified LLR` | none — rejection of a non-numeric literal is not governed by a test-verified LLR |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Multiple_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: multi-value storage on the constrained fixed-point package is not governed by a test-verified LLR` | none — multi-value storage on the constrained fixed-point package is not governed by a test-verified LLR |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Create_Option_With_Metadata_Parity` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the option metadata-parity surface is not governed by a test-verified LLR` | none — the option metadata-parity surface is not governed by a test-verified LLR |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Create_Argument_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Argument with defaults should have value" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Create_Option_Default_Collection` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.8` | static default values — asserts "Option with defaults should have value" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Custom_Validator_Success` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Amount 5.00 should pass min transaction validation" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Custom_Validator_Failure` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Amount 0.50 should fail min transaction validation" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Duration_Range` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.7` | built-in and custom value validation — asserts "Parsing '3600.5' should succeed (1 hour in seconds)" |
| `aclida_types_constrained_fixed_point_tests.adb` | `Test_Range_Description` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_9_val.21 llr_12_help.5` | ranges/defaults rendered in decimal; allowed values/bounds shown in help — asserts "Range description should not be empty" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Mutually_Exclusive` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.3` | relationship/rule diagnostic spans and messages; relationship validation (exclusion / at-least-one / requires) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Requires` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.3` | relationship/rule diagnostic spans and messages; relationship validation (exclusion / at-least-one / requires) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Value_Condition` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.13` | relationship/rule diagnostic spans and messages; value-dependent conditions (comparison/range/logical) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Default_Not_Present` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_9_val.4 llr_15_diagnostics.7` | present only when given; defaults do not count; relationship/rule diagnostic spans and messages — asserts "--tmp with a default --output runs: " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Default_Value_Condition_Not_Present` | `llr_15_diagnostics.7 llr_9_val.4 (inherited)` | `llr_9_val.4 llr_9_val.13 llr_15_diagnostics.7` | present only when given; defaults do not count; value-dependent conditions (comparison/range/logical); relationship/rule diagnostic spans and messages — asserts "default is not present: the run proceeds: " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Warning_Rule_Does_Not_Block` | `llr_15_diagnostics.7 llr_9_val.16 (inherited)` | `llr_9_val.16` | rule condition/effect/message/severity — asserts "warning does not block: exit 0, got" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Requires_One_Of` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.3` | relationship/rule diagnostic spans and messages; relationship validation (exclusion / at-least-one / requires) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Forbids_Value_Condition` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.13` | relationship/rule diagnostic spans and messages; value-dependent conditions (comparison/range/logical) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Requires_Value_Condition` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.13` | relationship/rule diagnostic spans and messages; value-dependent conditions (comparison/range/logical) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_String_Value_Condition` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.13` | relationship/rule diagnostic spans and messages; value-dependent conditions (comparison/range/logical) — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Exactly_One` | `llr_15_diagnostics.7 llr_9_val.3 llr_9_val.4 (inherited)` | `llr_15_diagnostics.7 llr_9_val.3` | relationship/rule diagnostic spans and messages; relationship validation (exclusion / at-least-one / requires) — asserts "--yaml alone runs: " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Collects_Every_Failure` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts " & LF, " |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Fatal_Short_Circuits` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts "fatal: exit code 2, got" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Short_Circuit_Conversion_No_Stop` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts "short-circuit: exit code 2, got" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Presence_Only_Conversion_No_Stop` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts "presence-only: exit code 2, got" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Value_Comparison_Conversion_Blocks` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts "value comparison: exit code 2, got" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Kleene_Mixed_Or_No_Stop` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts "unknown or true: exit code 2, got" |
| `aclida_constraint_diagnostics_tests.adb` | `Test_Kleene_Mixed_And_Blocks` | `llr_9_val.17` | `llr_9_val.17` | llr_9_val.17 — asserts "unknown and true: exit code 2, got" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Description_Of_Empty_Baseline` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.5` | value description set/clear/query — asserts "Description_Of must return Empty_String for a value with no description" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Set_Then_Description_Of_Returns_Exact` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.5` | value description set/clear/query — asserts "Description_Of must return the exact string passed to Set_Value_Description" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Reset_Same_Value_Replaces` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.5` | value description set/clear/query — asserts "A later Set_Value_Description call must replace the previous description" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Clear_Value_Description_Removes` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.5` | value description set/clear/query — asserts "Precondition: description must be set before clearing" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Reset_Descriptions_Clears_All` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.5` | value description set/clear/query — asserts "Reset must clear Debug description" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Description_Is_Display_Only` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.8` | descriptions are display-only / independent — asserts "Has_Value must be True after parsing a value that carries a description" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Facets_Are_Independent` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.8` | descriptions are display-only / independent — asserts "Set_Value_Description must not alter Representation_Of" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Detailed_Empty_When_No_Descriptions` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.7` | descriptions surfaced in --help — asserts "(so help falls back to the single-line form)" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Detailed_Non_Empty_Labels_And_Descriptions` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.7` | descriptions surfaced in --help — asserts "Detailed vector must carry exactly one entry per enum value (all values listed)" |
| `aclida_constrained_enum_description_tests.adb` | `Test_Descriptions_Shared_Across_Entity_Types` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.5` | value description set/clear/query — asserts "Enum_Option must observe the shared description (non-empty detailed list)" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Add_Alias_For_Does_Not_Raise` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.1` | alias registration (multiple, case-insensitive, per-instantiation) — asserts "Add_Alias_For must not raise any exception" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Single_Alias_Resolved_In_Parse` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.2` | canonical/alias string-to-enum resolution — asserts "Has_Value must be True after binding a registered alias" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Multiple_Aliases_For_Same_Value` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.1` | alias registration (multiple, case-insensitive, per-instantiation) — asserts "Alias 'warning' must resolve to Warn" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Alias_Lookup_Is_Case_Insensitive` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.1` | alias registration (multiple, case-insensitive, per-instantiation) — asserts "Has_Value must be True when alias is bound in different case" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Canonical_Image_Still_Resolves_With_Alias_Present` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.2` | canonical/alias string-to-enum resolution — asserts "Has_Value must be True when binding canonical image 'fatal' alongside an alias" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Alias_Does_Not_Leak_Into_Other_Instantiation` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.1` | alias registration (multiple, case-insensitive, per-instantiation) — asserts "Alias 'trc' registered in Enum_A must not be resolved by Enum_B" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.4` | alias mechanism for env-var/boolean consumers — asserts "Has_Value must be True after binding custom alias 'enabled' on Bool_Enums" |
| `aclida_constrained_enum_alias_tests.adb` | `Test_Env_Var_Entity_Participates_In_Alias_Resolution` | `llr_11_constrained_enumerations.1 llr_11_constrained_enumerations.2 llr_11_constrained_enumerations.3 llr_11_constrained_enumerations.4 (inherited)` | `llr_11_constrained_enumerations.4` | alias mechanism for env-var/boolean consumers — asserts "Env var entity must participate in alias resolution like other argument types" |
| `aclida_enum_description_help_tests.adb` | `Test_Descriptions_Appear_In_Pipeline_Help` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.7` | descriptions surfaced in --help — asserts "Pipeline --help must contain the 'debug' value description" |
| `aclida_enum_description_help_tests.adb` | `Test_All_Labels_Appear_In_Pipeline_Help` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.7` | descriptions surfaced in --help — asserts "Detailed block must list the 'debug' label" |
| `aclida_enum_description_help_tests.adb` | `Test_No_Descriptions_Single_Line_Fallback` | `llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8 (inherited)` | `llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7` | value without description behaves unchanged; descriptions surfaced in --help — asserts "Enum option without descriptions must render the single-line 'Allowed: a, b, c' form" |

## R2c

Re-audit by a stronger model (human decision **A36**), under **A35** (no copied
banner set) and **A37** (honesty over coverage: a tag stays only when the routine
verifies what the statement says; the "keep the last evidence" exception of packet
RULE 3 no longer applies). Every one of the 230 routines of the 13 files was re-read
(calls and assertions) against the full text of each cited statement
(`requirements/llr/*.yaml`). Only `--@covers` lines changed: no assertion, logic or
registration edit.

### Rule applied

- **Behaviour, not plumbing.** A statement about the parser binding phase
  (`llr_17_env.12/.13/.16/.17/.26`), help output (`llr_9_val.9`, `llr_12_help.5`,
  `llr_11_constrained_enumerations.7`, `llr_17_env.18`) or default application
  (`llr_9_val.8`) is not verified by a routine that calls the underlying
  accessor/helper directly and never runs the binding phase, renders help or omits a
  user value. Such routines are now `none:`, and the reason names the statement left
  unexercised.
- **Narrowest true statement.** Where a precise statement exists, it replaces the
  approximate one: `llr_15_diagnostics.7` (the null-default clause for
  application conditions/effects), `llr_5_validation_callback_arg_ref.3` (captured
  handles stored as rule `Members`), `llr_10_constrained_strings.8/.9` (string
  builders/helpers), `llr_9_val.14/.15` (composition/effects), and
  `llr_11_constrained_enumerations.2` (canonical-image / per-instantiation lookup).

### Review findings (R2b-C-review.json)

| finding | applied |
|---|---|
| R2BC-001 | `Test_Variadic_Int_Accepts_Multiple_Values` (and the identical `Test_Variadic_Enum_Preserves_Order`) → `none:`; `llr_17_env.16/.17` uncovered |
| R2BC-002 | `Test_Bool_Presence_Mode_Is_Presence_Type` → `llr_17_env.10`; both `Test_Presence_Means_*_Stored` → `none:`; `llr_17_env.12/.13` uncovered |
| R2BC-003 | `Test_Sensitive_True_Via_Factory` → `none:`; `llr_17_env.25` uncovered |
| R2BC-004..008 | every `*_Default_Collection` routine of the five constrained suites → `none:`, and also the same-shaped `Test_Create_Option_With_Default` in each suite; `llr_9_val.8` stays covered outside Group C (trace-check confirms) |
| R2BC-009 | `Test_Prefix_And_Suffix_Are_Removed`, `Test_Separator_Is_Configurable`, `Test_Explicit_Value_Representation_Is_Used` → `none:`; `Test_Valid_Values_Description` (the "too broad" sample row) → `none:` |

### Per-routine changes (67 routines: 50 tag → `none:`, 16 tag → other tag, 1 `none:` → tag)

| file | routine | old | new | reason |
|---|---|---|---|---|
| `typed_env_vars` | `Test_Entity_Not_Set_Before_Binding` | `llr_17_env.26` | `none` | initial state of a fresh entity; the parser binding phase (llr_17_env.26) is not run |
| `typed_env_vars` | `Test_Add_Value_From_String_Makes_Is_Set_True` | `llr_17_env.26` | `none` | direct Add_Value_From_String on the entity; the parser binding phase (llr_17_env.26) is not run |
| `typed_env_vars` | `Test_Typed_Value_Available_After_Binding` | `llr_17_env.26` | `none` | direct Add_Value_From_String on the entity; the parser binding phase (llr_17_env.26) is not run |
| `typed_env_vars` | `Test_Default_Value_Available_Without_Binding` | `llr_17_env.26` | `llr_17_env.8` | Optional_Single_Arity entity with a declared default exposes it via Has_Value/Get_Value; no binding phase runs (not .26) |
| `typed_env_vars` | `Test_Value_Source_Initially_Unset` | `llr_17_env.26` | `none` | initial value source of a fresh entity; the parser binding phase (llr_17_env.26) is not run |
| `typed_env_vars` | `Test_Value_Source_Reflects_Set_Source` | `llr_17_env.26` | `none` | Set_Value_Source / Get_Value_Source round-trip; the parser binding phase (llr_17_env.26) is not run |
| `typed_env_vars` | `Test_Bool_Value_Mode_Is_Env_Variable_Class` | `llr_17_env.10` | `llr_17_env.2` | asserts only that the value-mode factory yields an Environment_Variable; selects no mode |
| `typed_env_vars` | `Test_Bool_Presence_Mode_Is_Presence_Type` | `llr_17_env.12` | `llr_17_env.10` | the presence-mode factory yields the distinct presence type: mode chosen per entity at declaration (R2BC-002) |
| `typed_env_vars` | `Test_Presence_Means_True_Stored` | `llr_17_env.13` | `none` | Presence_Means constructor round-trip; no presence-based synthesis or binding (llr_17_env.12/.13) |
| `typed_env_vars` | `Test_Presence_Means_False_Stored` | `llr_17_env.13` | `none` | Presence_Means constructor round-trip; no presence-based synthesis or binding (llr_17_env.12/.13) |
| `typed_env_vars` | `Test_Variadic_Int_Accepts_Multiple_Values` | `llr_17_env.16 llr_17_env.17` | `none` | direct Add_Value_From_String accumulation; no Decode_Multi_Value, delimiter or Validate_Arity (llr_17_env.16/.17) |
| `typed_env_vars` | `Test_Variadic_Enum_Preserves_Order` | `llr_17_env.16` | `none` | direct Add_Value_From_String accumulation; no Decode_Multi_Value, delimiter or Validate_Arity (llr_17_env.16/.17) |
| `typed_env_vars` | `Test_Env_Section_In_Help_Default_False` | `llr_17_env.18` | `none` | Get_Env_Section_In_Help default only; no help is rendered (llr_17_env.18) |
| `typed_env_vars` | `Test_Env_Section_In_Help_Set_True` | `llr_17_env.18` | `none` | Set/Get_Env_Section_In_Help round-trip only; no help is rendered (llr_17_env.18) |
| `typed_env_vars` | `Test_Env_Section_In_Help_Toggled_Back_To_False` | `llr_17_env.18` | `none` | Set/Get_Env_Section_In_Help round-trip only; no help is rendered (llr_17_env.18) |
| `typed_env_vars` | `Test_Sensitive_True_Via_Factory` | `llr_17_env.25` | `none` | sensitive-flag storage only; raw-value retention and logging (llr_17_env.25) are not exercised |
| `validation` | `Test_Validation_Success` | `llr_9_val.7` | `none` | the Validation_Result constructors are not governed by a test-verified LLR |
| `validation` | `Test_Validation_Failure` | `llr_9_val.7` | `none` | the Validation_Result constructors are not governed by a test-verified LLR |
| `validation` | `Test_Aggregate_Empty` | `llr_9_val.7` | `none` | Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR |
| `validation` | `Test_Aggregate_Add_Errors` | `llr_9_val.7` | `none` | Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR |
| `validation` | `Test_Aggregate_To_Single` | `llr_9_val.7` | `none` | Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR |
| `validation` | `Test_Get_All_Errors` | `llr_9_val.7` | `none` | Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR |
| `validation` | `Test_Aggregate_Capacity_Overflow` | `llr_9_val.7` | `none` | Aggregate_Result bookkeeping (count, merge, capacity) is not governed by a test-verified LLR |
| `validation` | `Test_Empty_Chain` | `llr_9_val.7` | `none` | an empty Validator_Chain runs no validator; no value validation is exercised |
| `validation` | `Test_Chain_Capacity_Truncation` | `llr_9_val.7` | `none` | Validator_Chain capacity bookkeeping is not governed by a test-verified LLR |
| `validation` | `Test_Application_Condition_Compiles_And_Evaluates` | `llr_9_val.14` | `llr_15_diagnostics.7` | application condition overriding no obsolescent primitive compiles and evaluates: the null-default clause of diagnostics.7, not an AND/OR/NOT composition |
| `validation` | `Test_Application_Effect_Compiles_And_Evaluates` | `llr_9_val.15` | `llr_15_diagnostics.7` | application effect with neutral Get_Referenced_Arguments default: the null-default clause of diagnostics.7, not one of the val.15 reusable effects |
| `types_constrained_enumerations` | `Test_Create_Option_With_Default` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_enumerations` | `Test_Create_Argument_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_enumerations` | `Test_Create_Option_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_enumerations` | `Test_Default_Collection_Preserves_Representations` | `llr_9_val.9` | `none` | Get_Default_Value_As_String spelling only; no help output (llr_9_val.9) is rendered |
| `types_constrained_enumerations` | `Test_Valid_Values_Description` | `llr_12_help.5` | `none` | Valid_Values_Description is non-empty; no help output (llr_12_help.5) is rendered |
| `types_constrained_enumerations` | `Test_Underscore_Enum` | `none: enumeration representation/separator parsing is not governed by a test-verified LLR` | `llr_11_constrained_enumerations.2` | 'plain_text' / 'PLAIN_TEXT' resolve through the canonical Ada image, case-insensitively |
| `types_constrained_enumerations` | `Test_Prefix_And_Suffix_Are_Removed` | `llr_12_help.5` | `none` | representation prefix/suffix configuration is not governed by a test-verified LLR |
| `types_constrained_enumerations` | `Test_Separator_Is_Configurable` | `llr_12_help.5` | `none` | representation separator configuration is not governed by a test-verified LLR |
| `types_constrained_enumerations` | `Test_Explicit_Value_Representation_Is_Used` | `llr_12_help.5` | `none` | explicit value representations (Set_Value_Representation) are not governed by a test-verified LLR |
| `types_constrained_integers` | `Test_Create_Option_With_Default` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_integers` | `Test_Create_Argument_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_integers` | `Test_Create_Option_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_integers` | `Test_Range_Description` | `llr_9_val.21 llr_12_help.5` | `none` | Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered |
| `types_constrained_modular` | `Test_Create_Option_With_Default` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_modular` | `Test_Create_Argument_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_modular` | `Test_Create_Option_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_modular` | `Test_Range_Description` | `llr_9_val.21 llr_12_help.5` | `none` | Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered |
| `types_constrained_floats` | `Test_Create_Option_With_Default` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_floats` | `Test_Create_Argument_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_floats` | `Test_Create_Option_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_floats` | `Test_Range_Description` | `llr_9_val.21 llr_12_help.5` | `none` | Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered |
| `types_constrained_fixed_point` | `Test_Create_Option_With_Default` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_fixed_point` | `Test_Create_Argument_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_fixed_point` | `Test_Create_Option_Default_Collection` | `llr_9_val.8` | `none` | constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is not exercised |
| `types_constrained_fixed_point` | `Test_Range_Description` | `llr_9_val.21 llr_12_help.5` | `none` | Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered |
| `constraint_introspection` | `Test_Relationship_Origins` | `llr_9_val.3` | `llr_5_validation_callback_arg_ref.3` | asserts each rule's Members are the captured handles it was built from; no validation runs (not val.3) |
| `constraint_introspection` | `Test_Relationship_Trees` | `llr_9_val.3 llr_9_val.16` | `none` | the Describe_Condition / Describe_Effect introspection trees are not governed by a test-verified LLR |
| `constraint_introspection` | `Test_String_Helpers` | `llr_9_val.13` | `llr_10_constrained_strings.9` | constrained-string When_* Requires/Forbids helpers build the right value leaf |
| `constraint_introspection` | `Test_Composed_Rule` | `llr_9_val.13 llr_9_val.15` | `llr_9_val.14 llr_9_val.15` | presence-only rule: no value condition (not val.13); asserts and/or/not condition and effect composition |
| `constraint_introspection` | `Test_Composed_Typed_Rule` | `llr_9_val.13 llr_9_val.15` | `llr_9_val.13 llr_9_val.14 llr_9_val.15 llr_10_constrained_strings.8` | adds the typed/non-typed condition mix (val.14) and the Only/Without_Characters builders (strings.8) |
| `constraint_diagnostics` | `Test_Value_Condition` | `llr_15_diagnostics.7 llr_9_val.13` | `llr_15_diagnostics.7 llr_9_val.13 llr_9_val.14` | the rule is `Present (vip) and Less_Than (age, 18)`, the val.14 mixed-composition example, evaluated both ways |
| `constraint_diagnostics` | `Test_Default_Value_Condition_Not_Present` | `llr_9_val.4 llr_9_val.13 llr_15_diagnostics.7` | `llr_9_val.4 llr_9_val.13` | asserts only that the message appears, not spans or labels (drop diagnostics.7) |
| `constraint_diagnostics` | `Test_Warning_Rule_Does_Not_Block` | `llr_9_val.16` | `llr_9_val.16 llr_9_val.17` | also asserts warning does not prevent the handler and error-severity does (val.17) |
| `constraint_diagnostics` | `Test_Requires_One_Of` | `llr_15_diagnostics.7 llr_9_val.3` | `llr_15_diagnostics.7 llr_9_val.15` | a generic Rule with the Must_Have_One effect, not a declared relationship helper |
| `constraint_diagnostics` | `Test_String_Value_Condition` | `llr_15_diagnostics.7 llr_9_val.13` | `llr_15_diagnostics.7 llr_9_val.13 llr_10_constrained_strings.9` | built through the constrained-string When_Value_Requires helper |
| `constrained_enum_description` | `Test_Reset_Descriptions_Clears_All` | `llr_11_constrained_enumerations.5` | `none` | the Reset_Descriptions test-isolation helper is not governed by a test-verified LLR |
| `constrained_enum_description` | `Test_Detailed_Empty_When_No_Descriptions` | `llr_11_constrained_enumerations.7` | `none` | Get_Allowed_Values_Detailed data only; no help output (llr_11_constrained_enumerations.7) is rendered |
| `constrained_enum_description` | `Test_Detailed_Non_Empty_Labels_And_Descriptions` | `llr_11_constrained_enumerations.7` | `none` | Get_Allowed_Values_Detailed data only; no help output (llr_11_constrained_enumerations.7) is rendered |
| `constrained_enum_alias` | `Test_Alias_Does_Not_Leak_Into_Other_Instantiation` | `llr_11_constrained_enumerations.1` | `llr_11_constrained_enumerations.2` | alias search limited to the current instantiation is llr_11_constrained_enumerations.2, not the registration rule of .1 |
| `constrained_enum_alias` | `Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums` | `llr_11_constrained_enumerations.4` | `llr_11_constrained_enumerations.4 llr_17_env.11` | an extra Boolean alias via Add_Alias_For is also llr_17_env.11 |

The other 163 routines were re-audited and keep their tag. Notable confirmations:
the `llr_9_val.12` builder tests (typed builders return a polymorphic
`Condition_Interface_Ref`, and condition text is generated automatically), the `llr_9_val.7` built-in /
custom / range validator tests, the `llr_17_env.2` type and factory tests, the
`llr_17_env.7` arity tests, the `llr_17_env.11` Boolean literal tests, the
`llr_11_constrained_enumerations.1/.2/.4/.5/.8` alias and description tests, and the
`llr_9_val.3/.4/.13/.16/.17` + `llr_15_diagnostics.7` end-to-end diagnostic tests.

### Uncovered after R2c

These test-verified statements now have no routine in `libs/cli/tests` (exactly the
`E-TRACE-UNCOVERED` errors of the gate). Batch **R2-T** must write each test:

| statement | behaviour a real test must check |
|---|---|
| `llr_17_env.12` | Run a root with a presence-mode Boolean entity and the variable set. The binding phase feeds the synthesised `true`/`false` through `Add_Value_From_String`, so `Is_Set`, `Has_Value`, `Get_Value`, `Get_Value_Source = Environment`, `Validate` and arity behave as in value-parsing mode. |
| `llr_17_env.13` | With `Presence_Means => True` and `=> False`, run with the variable present and non-empty (synthesises the `Presence_Means` value), empty with and without `Allow_Empty_Env` (present only with it), and unset (synthesises nothing: `Value_Source.Unset`, or `Default` when a default is declared). |
| `llr_17_env.16` | Run a variadic entity (`One_Or_More`, `At_Least (N)`, `In_Range`, `Zero_Or_More`) with a delimited value. The binding phase decodes through `Decode_Multi_Value`, converts each element in order and checks the count with `Validate_Arity`. On a bad element or a bad count it returns an error that names the first failing element and the variable, with no truncated vector. |
| `llr_17_env.17` | With each `Delimiter_Spec` (`Comma`, `Colon`, `Semi`, `Pipe`, `Custom`), the raw value splits on that delimiter only. Whitespace is not split (`"a b"` stays one element) and `++` is not interpreted. |
| `llr_17_env.25` | A sensitive entity bound from the environment does not keep the raw string after conversion. Nothing that can be read back (accessors, the Command IR dump, the diagnostics/log sink) contains the raw value, success or conversion failure alike. |

### Gate

1. Tests build; `gmake test` exit 0: cli **2067** tests, 0 failed assertions,
   0 unexpected errors (identical to `f022ac2`). docgen 311, style 182, reflow 87,
   common 90, aclida_terminal 28: all 0 failures.
2. `gmake trace-check` — `52 file(s): 5 error(s), 0 warning(s)`, all
   `E-TRACE-UNCOVERED` on exactly `llr_17_env.12`, `.13`, `.16`, `.17`, `.25` (the
   list above). No other error. (A first run failed while building `ada_tracer`
   alongside a parallel `gmake test` (`gnatcoll-string_builders.ali` not found). Run on its own, the build is clean.)

### Census after R2c (W3 scripts, whole `libs/cli/tests/src`)

| census item | after R2b (`f022ac2`) | after R2c |
|---|---:|---:|
| registered test routines | 2053 | 2053 |
| routines with no `--@covers` tag | 0 | 0 |
| `none:` routines | 240 | 289 |
| inherited-tag routines | 617 | 617 |
| routine-level routines | 1436 | 1436 |
| `--@covers` lines | 2069 | 2069 |
| unknown ids / non-test ids | 0 / 0 | 0 / 0 |
| test-verified LLRs only inherited | 39 | 39 |
| test-verified LLRs only routine-level | 176 | 172 |
| reached by both | — | 50 |
| reached by no cli tag | 145 | 150 |

"Reached by no cli tag" rose by exactly the five uncovered statements above. Group C
now has 93 `none:` routines out of 230 (it had 44): typed_env_vars 29, validation 9,
enumerations 11, integers 11, modular 10, floats 10, fixed_point 9, introspection 1,
enum_description 3, the other four suites 0.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written. No merge,
rebase or push.
