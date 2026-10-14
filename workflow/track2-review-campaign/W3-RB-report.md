# W3-RB report — T3-C2 (opus:F2) + A27

Branch `track2/w3-rb` (from `track2/w2-integration` @ `f0f3743`). Tests and probe assets only;
no library, requirement or doc change. Commit: `test(cli): evaluate constrained-string
constraints and helpers (W3-RB)`.

**CODE DEFECT:** none. Every strengthened test passes against the current code.

## Scope

`libs/cli/tests/src/aclida_types_constrained_strings_tests.adb` (+ A27 probe assets under
`libs/cli/tests/probe_string_regex/` and `libs/cli/tests/scripts/check_string_regex.sh`, wired
into `run-all-backends.sh`).

Renames (rule 4, "unless a rename is needed for honesty"): the `*_Compiles` / `*_Compile`
routine names became misleading once the bodies actually evaluated the conditions, so they were
dropped (`Test_Builder_Equals_Compiles` → `Test_Builder_Equals`, …; `Test_When_*_Compile` →
`Test_When_*`). `Test_Constraints_Returns_Builder` was merged into `Test_Builder_Equals`: the
builder is now proven by using it to build the `Equals` condition that is then evaluated.

## Per item

Each routine builds the condition / rule through the public API, drives a captured handle
through `Add_Value_From_String` / `Reset`, and evaluates through the public
`Condition_Interface.Evaluate` / `Typed_Rules.Evaluate`. Every condition has both its satisfied
and its violated/absent case, so a condition that became constant would fail one of the two
assertions (no vacuous Assert remains in the file).

### llr_10_constrained_strings.8 — string `Constraint_Builder`

| Routine | Operations covered | Plausible defect it detects |
|---|---|---|
| `Test_Builder_Equals` | `Constraints`, `Equals` | `String_Equals_Condition.Evaluate` (~adb 1508) always true, or equality inverted |
| `Test_Builder_Not_Equals` | `Not_Equals` | `Negated` branch inverted / ignored |
| `Test_Builder_One_Of` | `One_Of`, `Not_One_Of` | `String_One_Of_Condition.Evaluate` membership loop / negation |
| `Test_Builder_Length_Conditions` | `Length_Less_Than`, `Length_Less_Or_Equal`, `Length_Greater_Than`, `Length_Greater_Or_Equal`, `Length_In_Range` | `String_Length_Condition.Evaluate` case arms (~adb 1686-1705) |
| `Test_Builder_Prefix_Suffix_Contains` | `Starts_With`, `Ends_With`, `Contains` | `String_Pattern_Condition.Evaluate` prefix/suffix/substring predicate (~adb 1809) |
| `Test_Builder_Character_Conditions` | `Only_Characters`, `Without_Characters` | `String_Char_Set_Condition.Evaluate` (~adb 1943) |

### llr_10_constrained_strings.9 — relationship helpers

| Routine | Helpers covered |
|---|---|
| `Test_When_Value_Requires` | `When_Value_Requires` (applies / violated / does-not-apply) |
| `Test_When_Value_Forbids` | `When_Value_Forbids` |
| `Test_When_Not_Value_Helpers` | `When_Not_Value_Requires`, `When_Not_Value_Forbids` |
| `Test_When_One_Of_Helpers` | `When_One_Of_Requires`, `When_One_Of_Forbids` |
| `Test_When_Length_Helpers` | `When_Length_Less_Than_Requires`/`Forbids`, `When_Length_Greater_Than_Requires`/`Forbids`, `When_Length_In_Range_Requires`/`Forbids` |
| `Test_When_Starts_With_Helpers` | `When_Starts_With_Requires`, `When_Starts_With_Forbids` |
| `Test_When_Ends_With_Helpers` | `When_Ends_With_Requires`, `When_Ends_With_Forbids` |
| `Test_When_Contains_Helpers` | `When_Contains_Requires`, `When_Contains_Forbids` |

A plausible defect: a helper that wires the wrong condition kind (e.g. `Starts_With` where
`Ends_With` was asked), the wrong requirement polarity (`Requires`/`Forbids` swapped), or a
`Typed_Rules.Evaluate` that no longer honours the effect — each shows up as a
`Rule_Fails`/`Rule_Succeeds` mismatch against the explicit present/absent source setups.

### llr_10_constrained_strings.6 — no built-in regex operation (A27)

* Kept `Test_Regex_Via_Custom_Validator` (`--@covers llr_10_constrained_strings.6`): the approved
  custom-validator route still has a real accepts/rejects evaluation.
* Deleted the two `Assert (True)` stand-ins: `Test_No_Builtin_Regex_Function` (Regex suite) and
  `Test_Builder_Has_No_Regex_Operation` (Constraint Builder suite).
* New negative compile probe `libs/cli/tests/probe_string_regex/` (two must-not-compile mains)
  plus `libs/cli/tests/scripts/check_string_regex.sh`, wired into `run-all-backends.sh` right
  after `check_help_surface.sh`.
* Probe marker: **`no selector "Matches" for private type "Constraint_Builder"`** and
  **`no selector "Matches_Regex" for private type "Constraint_Builder"`** (verified empirically:
  GNAT reports exactly this). It detects the introduction of a `Matches` / `Matches_Regex`
  selector on the string `Constraint_Builder`, and the marker keeps an unrelated build failure
  from passing as this rule.

## Gate (raw output)

1. `cd libs/cli/tests && alr build` — `Success: Build finished successfully`, zero errors.
   Warning count in the touched file: 180 vs 216 on the baseline (net −36); no new warning kind
   (the two 121-column lines introduced while editing were wrapped).
2. `gmake test` — exit 0. `libs/cli`: `Total Tests Run: 2052 / Failed Assertions: 0 /
   Unexpected Errors: 0`. Other suites: 311, 182, 87, 90, 28 — all `Failed Assertions: 0 /
   Unexpected Errors: 0`.
3. `libs/cli/tests/scripts/run-all-backends.sh` (ALL FIVE) — exit 0. Per backend
   (`standard`, `wide_string`, `wide_wide_string`, `vss`, `uxstring`): `2052 tests passed`, and
   both probe markers rejected. Summary: `ok standard / ok wide_string / ok wide_wide_string /
   ok vss / ok uxstring`.
4. `gmake trace-check` — exit 0, `52 file(s): 0 error(s), 0 warning(s)`.
