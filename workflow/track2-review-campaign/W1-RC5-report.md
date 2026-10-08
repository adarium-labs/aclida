# W1-RC5 — RRC3-F1/F2 closed inline by the orchestrator (human A4)

Human answer A4 (Q4 "do A"): the orchestrator closes the two W1-RC3
re-review findings inline (one test file, below the delegation floor).
Commit `794c2da` on `track2/w1-rc-conversion` (on top of W1-RC4 `50f447b`).

## radix_literals

No change needed: the library already strips a leading `+` / `-` before format
detection for every form (`Strip_Sign`,
`../radix_literals/src/radix_literals.adb` ~63-85; spec: "each with underscore
separators and an optional leading sign"), so `-0x…` and `-16#…#` are accepted.

## Test change (`libs/common/tests/src/aclida_conversion_tests.adb`)

- `Signed_Hex_Image` / `Signed_Ada_Based_Image` — the sign precedes the prefix.
- Generic `Check_Converts (Int, Convert)` + three wrappers (`To_Integer`,
  `To_Long_Integer`, `To_Long_Long_Integer`): the expectation is derived with
  `Big_Integers.In_Range` against the destination's own `'First` / `'Last` —
  in range: converts to exactly that value; out of range: Failure. No literal
  width, no `'Size`.
- New routine `Test_Cross_Width_Signed_Radix_Boundaries`
  (`--@covers llr_9_val.20`): the 12 values `'First − 1`, `'First`, `'Last`,
  `'Last + 1` of `Integer`, `Long_Integer` and `Long_Long_Integer`, each as
  decimal, signed hex and signed Ada-based, through all three entry points
  (108 checks).
  - RRC3-F2: the wider bounds reach the narrower entry points again (the
    cases W1-RC3 dropped), with derived expectations.
  - RRC3-F1: every `'First` and `'First − 1` is checked in both radix forms.
- No library code change; the existing routines are untouched.

## Gates

```
libs/common/tests: Total Tests Run: 90, Successful Tests: 90,
Failed Assertions: 0, Unexpected Errors: 0
build: Success — 13 warnings, the same count on the base tree (pre-existing
use-clause / allocator warnings of the test file)
gmake trace-check: 52 file(s): 0 error(s), 0 warning(s)
```
