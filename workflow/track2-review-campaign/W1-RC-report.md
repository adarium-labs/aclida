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

## W1-RC2

Follow-up batch on top of `e4aa1ba` (W1-RC fix): T5, RC-T1, RC-N1. Branch
`track2/w1-rc-conversion`. Scope `libs/common` conversion only.

### T5 — non-generic integer conversions do not trim (opus F9, P2)

`libs/common/src/aclida-conversion.adb`:

- The shared trimming helper `Parse_Integer_Literal` (trim + `Radix_Literals.Parse`
  + `Number_To_Big_Integer`) was moved above the non-generic conversions and is
  now the single entry point for `To_Integer`, `To_Long_Integer` and
  `To_Long_Long_Integer` as well as the generic `Signed_Conversion` /
  `Modular_Conversion`. Same helper, same `Ada.Strings.Fixed.Trim (...,
  Ada.Strings.Both)` character set (space only), so all six paths trim
  identically. `Parse_String` is still used by the float and fixed entry points
  and is untouched.

Trimming behaviour, before → after:

| Call | Before (e4aa1ba) | After |
|---|---|---|
| `To_Integer (" 42 ")` | `Failure` (leading space is `Invalid_Character`) | `Success (42)` |
| `To_Long_Integer (" 42 ")` | `Failure` | `Success (42)` |
| `To_Long_Long_Integer (" 42 ")` | `Failure` | `Success (42)` |
| `To_Signed (" 42 ")` | `Success (42)` | `Success (42)` |
| `To_Modular (" 42 ")` | `Success (42)` | `Success (42)` |

Float / fixed check (requested, not changed): `To_Float`, `To_Long_Float`,
`To_Long_Long_Float` and `To_Fixed` call `Parse_String`, which does **not**
trim, and `Radix_Literals` rejects a leading/trailing space as
`Invalid_Character`. They still reject `" 3.14"` / `" 1.0"`. Reported only.

`libs/common/src/aclida-conversion.ads` stale comments were corrected. The three
non-generic functions now document the real grammar ("every Radix_Literals
integer form (decimal, 0x/0o/0b, Ada based literals with an optional exponent,
a leading sign, underscores) and ignores leading and trailing spaces, as
T'Value does", `@relation(FUNC-VAL-016)`), replacing "decimal digits, optional
leading minus sign, underscores".

### RC-T1 — boundary tests extended (terra re-review F1, P2)

`libs/common/tests/src/aclida_conversion_tests.adb`, all under
`Exact_Boundary_Test_Case` (`--@covers llr_9_val.20`); the test count went
83 → 88 (5 new routines, plus the 2 existing boundary routines extended):

- Lower bound − 1 → `Failure` added for `Long_Integer` and
  `Long_Long_Integer`; `Integer` already had both bounds ± 1.
- Table-driven `Test_{Long_Long_Integer,Long_Integer,Integer}_Radix_Boundaries`:
  `0x7FFF_FFFF_FFFF_FFFF`, `0x8000_0000_0000_0000`, `16#7FFF_FFFF_FFFF_FFFF#`,
  `16#8000_0000_0000_0000#` through each of the three entry points. At the bound
  (`'Last`) `Success` and equal to `'Last`; one past → `Failure`. On a 32-bit
  `Long_Integer` target the bound literal is out of range and asserted as a
  `Failure` (platform predicate `Long_Integer'Size = Long_Long_Integer'Size`);
  `Integer` rejects all four (never truncated).
- `Test_Decimal_Small_Fixed_Boundaries`: `type Deci is delta 0.1 range
  -1.0E15 .. 1.0E15` with `for Deci'Small use 0.1` (non-binary Small):
  `'First` and `'Last` convert exactly and equal the bounds; one Small past each
  (`-1000000000000000.1`, `1000000000000000.1`) → `Failure`.
- `Test_Non_Generic_Surrounding_Spaces`: regression guard for T5.

No new test exposed a defect: the fixed-point exact path and the exact integer
reader already behave correctly at these bounds; all five runs pass.

### RC-N1 — `To_Fixed` comment (terra re-review F2, P3)

`libs/common/src/aclida-conversion.ads`: the stale "parsed as Long_Float" comment
was replaced with the exact behaviour — the numeral is converted exactly (no
Long_Float intermediate) and range-checked against `Fixed_Type'First ..
Fixed_Type'Last`, so a literal beyond `Long_Float'Range` yields the fixed-point
range failure (or succeeds for an in-range wide fixed type). The package-header
`@note` saying fixed point goes "via Float conversion" was corrected to match.

### Files changed

```
libs/common/src/aclida-conversion.adb             |  55 +++----
libs/common/src/aclida-conversion.ads             |  22 ++-
libs/common/tests/src/aclida_conversion_tests.adb | 178 ++++++++++++++++++++++
```

### Gate outputs

#### 1. `cd libs/common && alr build` and `alr build --release`

```
===== DEBUG BUILD =====
Compile
   [Ada]          aclida-conversion.adb
Success: Build finished successfully in 4.03 seconds.
===== RELEASE BUILD =====
Compile
   [Ada]          aclida-conversion.adb
Success: Build finished successfully in 1.94 seconds.
```

Zero compiler messages (no warnings, no errors) in either mode.

#### 2. libs/common tests

```
===== COMMON TESTS RUN =====
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Fixed Small 0.1: 'First/'Last in, one Small out
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Non-generic integer conversions trim surrounding spaces

Total Tests Run:   88
Successful Tests:  88
Failed Assertions: 0
Unexpected Errors: 0
```

#### 3. libs/cli build and standard tests

```
===== CLI BUILD =====
Success: Build finished successfully in 18.30 seconds.
===== CLI TESTS BUILD =====
Success: Build finished successfully in 32.35 seconds.
===== CLI TESTS RUN (standard) =====
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
```

#### 4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1938 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

Both manifests were restored on exit (`git status` shows no manifest change).

#### 5. `gmake trace-check`

```
52 file(s): 0 error(s), 0 warning(s)
```

## W1-RC3

Follow-up batch on top of `3161d1f` (W1-RC2): RRC2-F1 and RRC2-F2. Scope: the
conversion tests and the conversion spec comment only; no library behavior
change, no `alire.toml`/`config`/lockfile/`requirements` touch.

### RRC2-F1 — boundary images derived from the target type (P2)

`libs/common/tests/src/aclida_conversion_tests.adb`:

- Removed the hard-coded 64-bit boundary literals (`HEX_LL_LAST_IMAGE`,
  `HEX_LL_ABOVE_IMAGE`, `ADA_LL_LAST_IMAGE`, `ADA_LL_ABOVE_IMAGE`) and the
  `Radix_Case` / `RADIX_BOUND_AND_ABOVE` / `RADIX_ALL_REJECTED` tables.
- Removed `Long_Integer_Above_Last` / `Long_Integer_Below_First`, whose
  `Long_Integer'Size < Long_Long_Integer'Size` branches (and 64-bit fallback
  literals) decided the expectation, plus the `Long_Is_64` local in the
  `Long_Integer` radix test.
- Added a test-local base-16 renderer (`Base_16_Digits`, built on
  `Big_Integers.To_String (Base => 16)`, exposed as `0x…` / `16#…#` through
  `Hex_Image` / `Ada_Based_Image`) and a generic `Integer_Boundary_Images`
  package instantiated for `Integer`, `Long_Integer` and `Long_Long_Integer`.
  Every integer image (decimal, hex, Ada-based; bound and one past, lower
  bound − 1) is now computed from the type's own `'First`/`'Last` with
  `Ada.Numerics.Big_Numbers.Big_Integers`, so the tests follow any target
  width; no `'Size` branching remains.

Cases, before → after (none lost):

| Entry point | Before (W1-RC2) | After |
|---|---|---|
| `To_Long_Long_Integer` decimal | `'Last`/`'First`/`'Last+1`/`'First−1` from 64-bit literals | same cases from `Long_Long_Images` |
| `To_Long_Integer` decimal | `'Last`/`'First` from `'Image`; `±1` via `'Size` branching | same cases from `Long_Images` |
| `To_Integer` decimal | `'Last`/`'First`/`±1` (`Long_Long_Integer` arithmetic) | same cases from `Integer_Images` |
| hex / Ada-based through `Long_Long_Integer` | bound in, one past out (64-bit literals) | same cases from `Long_Long_Images` |
| hex / Ada-based through `Long_Integer` | bound/one-past via `'Size` predicate | same cases from `Long_Images` |
| hex / Ada-based through `Integer` | 64-bit literals all rejected | bound in, one past out from `Integer_Images` |
| `To_Fixed` delta 2**-32 | `'Last` in, `2**31` out | unchanged |
| `To_Fixed` Small 1.0 | `2**60−1` in, `2**60` out | unchanged |
| `To_Fixed` Deci (Small 0.1) | `'First`/`'Last` in, one Small out | unchanged |
| non-generic trim | regression guard | unchanged |

Fixed-point inputs keep their exact decimal bounds: fixed point is exact and
implementation-independent, unlike integer widths, and the expectations are
still compared against `'First`/`'Last`.

### RRC2-F2 — stale fixed-point comment (P3)

`libs/common/src/aclida-conversion.ads`: the package-level fixed-point comment
`--  Converts via Long_Float and checks range constraints` now states the exact
behavior, consistent with the `To_Fixed` comment: "Converts the numeral
exactly (no Long_Float intermediate) and range-checks it against
`Fixed_Type'First .. Fixed_Type'Last`".

### Gate outputs

#### 1. `cd libs/common && alr build` and `alr build --release`

```
===== DEBUG BUILD =====
Note: Building aclida_common=0.1.0-dev/aclida_common.gpr...
Success: Build finished successfully in 0.60 seconds.
===== RELEASE BUILD =====
Note: Building aclida_common=0.1.0-dev/aclida_common.gpr...
Success: Build finished successfully in 0.59 seconds.
```

Zero compiler messages (no warnings, no errors) in either mode.

#### 2. libs/common tests

```
===== COMMON TESTS RUN =====
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Long_Long_Integer 'Last/'First and 'Last + 1
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Long_Integer 'Last/'First and 'Last + 1
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Integer 'Last/'First and 'Last +/- 1
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Fixed delta 2**-32: 'Last in, 2**31 out
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Fixed Small 1.0: 2**60-1 in, 2**60 out
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Long_Long_Integer: big hex/Ada-based bound and one past
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Long_Integer: big hex/Ada-based bound and one past
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Integer: hex/Ada-based bound and one past
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Fixed Small 0.1: 'First/'Last in, one Small out
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Non-generic integer conversions trim surrounding spaces

Total Tests Run:   88
Successful Tests:  88
Failed Assertions: 0
Unexpected Errors: 0
```

88 tests, unchanged from W1-RC2 (the refactor derives images in place, it does
not add routines).

#### 3. `gmake trace-check`

```
52 file(s): 0 error(s), 0 warning(s)
```

## W1-RC4

Follow-up batch on top of `e62d8e6` (W1-RC3): RC2-N1 (A3 "treat it"). Scope:
the conversion source/spec comments and the conversion tests only; no
`alire.toml`/`config`/lockfile/`requirements` touch.

### RC2-N1 / A3 — float and fixed entry points do not trim

`libs/common/src/aclida-conversion.adb`:

- `Parse_String` is now the one trimming point: it applies
  `Ada.Strings.Fixed.Trim (As_UTF_8 (Source), Ada.Strings.Both)` (space only)
  before `Radix_Literals.Parse`, exactly as the integer path did after T5.
- `Parse_Integer_Literal` no longer trims on its own; it calls the shared
  `Parse_String` and maps the result through `Number_To_Big_Integer` (a parse
  failure is `Vaton.NaN`, which that helper already maps to `Invalid_Format`).
  Integer behaviour is unchanged.
- `To_Float`, `To_Long_Float`, `To_Long_Long_Float` and the generic `To_Fixed`
  call `Parse_String`, so they now trim identically. A string of only spaces,
  or empty after trimming, still reaches `Radix_Literals.Parse` as the empty
  string and stays a `Failure`; an inner space is still rejected.

`libs/common/src/aclida-conversion.ads`: the `To_Float`, `To_Long_Float`,
`To_Long_Long_Float` and `To_Fixed` comments now state that leading and
trailing spaces are ignored, as `T'Value` does.

Trimming behaviour, before → after:

| Call | Before (`e62d8e6`) | After |
|---|---|---|
| `To_Float (" 1.5 ")` | `Failure` (leading space is `Invalid_Character`) | `Success (1.5)` |
| `To_Long_Float (" 1.5 ")` | `Failure` | `Success (1.5)` |
| `To_Long_Long_Float (" 1.5 ")` | `Failure` | `Success (1.5)` |
| `To_Fixed (" 1.5 ")` (Deci) | `Failure` | `Success (1.5)` |
| all four, `"   "` / `""` / `"1 .5"` | `Failure` | `Failure` (unchanged) |

No new `with`; `SPARK_Mode` annotations unchanged; no `pragma Assume`, no
suppressed checks, no exception handler.

`libs/common/tests/src/aclida_conversion_tests.adb`:

- New `Test_Float_Fixed_Surrounding_Spaces` under `Exact_Boundary_Test_Case`
  (`--@covers llr_9_val.20`): `" 1.5 "` through `To_Float`, `To_Long_Float`,
  `To_Long_Long_Float` and `To_Fixed` (the `Deci` type) succeeds and equals
  the `"1.5"` value; `"   "`, `""` and `"1 .5"` are `Failure` on every one of
  the four. The routine was added first and run against the unmodified
  `aclida-conversion.adb` — one failed assertion at
  `aclida_conversion_tests.adb:1196` (`To_Float trims surrounding spaces`),
  89 tests, 88 successful.

### Files changed

```
libs/common/src/aclida-conversion.adb             | 29 +++----
libs/common/src/aclida-conversion.ads             |  7 +-
libs/common/tests/src/aclida_conversion_tests.adb | 90 +++++++++++++++++++++++
```

### Baseline reproduction (before the source change)

```
FAIL Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Float and fixed conversions trim surrounding spaces
    To_Float trims surrounding spaces
    at aclida_conversion_tests.adb:1196

Total Tests Run:   89
Successful Tests:  88
Failed Assertions: 1
Unexpected Errors: 0
```

### Gate outputs

#### 1. `cd libs/common && alr build` and `alr build --release`

```
===== DEBUG BUILD =====
Note: Building aclida_common=0.1.0-dev/aclida_common.gpr...
Compile
   [Ada]          aclida-conversion.adb
Success: Build finished successfully in 1.33 seconds.
===== RELEASE BUILD =====
Note: Building aclida_common=0.1.0-dev/aclida_common.gpr...
Success: Build finished successfully in 0.62 seconds.
```

Zero compiler messages (no warnings, no errors) in either mode.

#### 2. libs/common tests

```
===== COMMON TESTS RUN =====
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Non-generic integer conversions trim surrounding spaces
OK Exact Integer and Fixed-Point Boundaries (llr_9_val.20) : Float and fixed conversions trim surrounding spaces

Total Tests Run:   89
Successful Tests:  89
Failed Assertions: 0
Unexpected Errors: 0
```

#### 3. libs/cli build and standard tests

```
===== CLI BUILD =====
Success: Build finished successfully in 9.63 seconds.
===== CLI TESTS BUILD =====
Success: Build finished successfully in 31.48 seconds.
===== CLI TESTS RUN (standard) =====
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
```

#### 4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Total Tests Run:   1938
Successful Tests:  1938
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1938 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

Both manifests were restored on exit (`git status` shows no manifest change).

#### 5. `gmake trace-check`

```
52 file(s): 0 error(s), 0 warning(s)
```
