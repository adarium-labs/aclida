# W1-RC remediation report — exact integer and fixed-point conversions

Batch: W1-RC (clusters B4, B5). Branch `track2/w1-rc-conversion`, base
`a32e61a` (packet commit `6e7c587`). Scope: `libs/common` conversion only.

## Verdict

All findings reproduced on the baseline and fixed. Every gate is green.

| Finding | Cluster | Defect | Reproduced on baseline | Fixed |
|---|---|---|---|---|
| sol F1 | B4 | `To_Integer` / `To_Long_Integer` / `To_Long_Long_Integer` reject in-range values Vaton returns as `Big_Integer` (19+ digits, incl. `Long_Long_Integer'Last`) | yes — 3 failing assertions | yes |
| sol F2 | B5 | `To_Fixed` range-checks through a rounding `Long_Float` and then converts; a value at/above `'Last` raises `Constraint_Error` | yes — 2 AUnit unexpected `CONSTRAINT_ERROR` | yes |
| opus F8 | B5 | same defect as sol F2 (corroborating finding) | yes — same 2 errors | yes |

Out of scope and untouched: sol F3/F4/F5 (lexer), opus F9 (the `To_Integer`
trimming difference), all other W1 clusters (B1–B3, B6–B8).

## Baseline reproduction (before any source change)

New tests were added first and run against the unmodified `aclida-conversion.adb`:

```
FAIL ... : Long_Long_Integer 'Last/'First and 'Last + 1
    Long_Long_Integer'Last must convert (sol F1)
    at aclida_conversion_tests.adb:850
FAIL ... : Long_Integer 'Last/'First and 'Last + 1
    Long_Integer'Last must convert (sol F1)
    at aclida_conversion_tests.adb:878
FAIL ... : Integer 'Last/'First and 'Last +/- 1
    Integer'Last must convert
    at aclida_conversion_tests.adb:909
ERROR ... : Fixed delta 2**-32: 'Last in, 2**31 out
    CONSTRAINT_ERROR
    Exception Message: aclida-conversion.adb:423 overflow check failed
ERROR ... : Fixed Small 1.0: 2**60-1 in, 2**60 out
    CONSTRAINT_ERROR
    Exception Message: aclida-conversion.adb:423 range check failed

Total Tests Run:   83
Successful Tests:  78
Failed Assertions: 3
Unexpected Errors: 2
```

The three `FAIL`s are sol F1 (`Vaton.Big_Integer` sent to the "out of range"
branch). The two `ERROR`s are sol F2 / opus F8 at the old
`Fixed_Type (Float_Value)` conversion (line 423).

## Implementation

`libs/common/src/aclida-conversion.adb`:

- Added `Number_To_Big_Integer`, an exact reader for every integer kind Vaton
  returns (`Integer`/`Long_Integer`/`Long_Long_Integer`/`Big_Integer`), with an
  `Integer_Parse_Status` of `Parsed | Invalid_Format | Not_An_Integer`.
- `To_Integer`, `To_Long_Integer`, `To_Long_Long_Integer` now read the numeral
  exactly and range-check it with `Big_Integers.In_Range` against the target
  bounds, then convert with `Signed_Conversions.From_Big_Integer`. Error
  messages are unchanged.
- `Parse_Integer_Literal` (the generic path) now reuses `Number_To_Big_Integer`
  instead of its own kind dispatch; its whitespace trimming is unchanged.
- `Fixed_Point_Conversion.To_Fixed` now converts the parsed numeral to an exact
  `Big_Real` (`Convert_Exact`, all Vaton kinds) and range-checks it against
  `Big_Reals.Fixed_Conversions (Fixed_Type)` `'First`/`'Last`, then converts with
  `From_Big_Real`. No `Long_Float` rounding anywhere on the fixed path, so the
  exact `'Last` literal succeeds and anything above it is a `Failure`.

No new `with` beyond the standard library already in use. `SPARK_Mode`
annotations unchanged. Public spec unchanged (no `Pre`/`Post` change needed).
No `pragma Assume`, no suppressed checks, no exception handler.

`libs/common/tests/src/aclida_conversion_tests.adb`:

- New `Exact_Boundary_Test_Case` (5 routines) citing
  `--@covers llr_9_val.20` (FUNC-VAL-016 conversion/rejection):
  - `To_Long_Long_Integer`: `"9223372036854775807"` = `'Last`,
    `"-9223372036854775808"` = `'First`, `"9223372036854775808"` → Failure.
  - `To_Long_Integer`: `'Last`/`'First` images succeed and equal, image above
    `'Last` → Failure (portable across 32-/64-bit `Long_Integer`).
  - `To_Integer`: `'Last`/`'First` ± 1.
  - `To_Fixed` `delta 2.0**(-32) range -2.0**31 .. 2.0**31 - 2.0**(-32)`:
    exact `'Last` image succeeds and equals `'Last`; `"2147483648"` → Failure.
  - `To_Fixed` `delta 1.0 range -2**60 .. 2**60 - 1` (Small = 1.0):
    `"1152921504606846975"` succeeds = `'Last`; `"1152921504606846976"` → Failure.

Traceability note: the `TEST` layer's `TEST_CRATES` does not include
`libs/common/tests`, so these `--@covers` tags are inert for the inventory (the
gate output below is unchanged from baseline); `llr_9_val.20` stays covered by
the CLI constrained-type tests. No `requirements/**` file was edited.

## Files changed

```
libs/common/src/aclida-conversion.adb             | 216 +++++++++++++++-------
libs/common/tests/src/aclida_conversion_tests.adb | 180 ++++++++++++++++
```

## Gate outputs

### 1. `cd libs/common && alr build` (debug and release)

```
===== DEBUG BUILD =====
Compile
   [Ada]          aclida-conversion.adb
Success: Build finished successfully in 1.65 seconds.
===== RELEASE BUILD =====
Success: Build finished successfully in 0.66 seconds.
```

Zero compiler messages (no warnings, no errors) in either mode.

### 2. libs/common tests

```
===== COMMON TESTS BUILD =====
Success: Build finished successfully in 2.33 seconds.
===== COMMON TESTS RUN =====
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Fixed Small 1.0: 2**60-1 in, 2**60 out

Total Tests Run:   83
Successful Tests:  83
Failed Assertions: 0
Unexpected Errors: 0
```

### 3. libs/cli build and standard tests

```
===== CLI BUILD =====
Success: Build finished successfully in 14.63 seconds.
===== CLI TESTS BUILD =====
Success: Build finished successfully in 44.56 seconds.
===== CLI TESTS RUN (standard) =====
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
```

### 4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
ok: backend wide_wide_string — 1938 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

(The script restored both `alire.toml` manifests on exit; `git status` shows no
manifest change.)

### 5. `gmake trace-check`

```
uv run ... reqs trace --complete --chain ".../requirements/trace_chain.yaml"
52 file(s): 0 error(s), 0 warning(s)
```

## Notes / follow-ups

- The fixed-point conversion is now exact; the constrained fixed-point generic
  (`Aclida.CLI.Types.Constrained.Fixed_Point`) inherits the fix, including its
  `Invalid_Fixed_Message` path.
- Pre-existing (not caused by this change) warnings remain in `libs/cli` tests:
  GNU style "two spaces required" and the `static fixed-point value is not a
  multiple of Small` instantiation warning in `aclida_type_info_tests.adb`.
