# W3-RA report — the 16 vacuous typed-relationship routines become outcome tests (T3-C1 / opus:F1)

Branch `track2/w3-ra`, base `f0f3743` (`track2/w2-integration`).
Worker: codeur-pi, one attempt. Tests only; no library, requirement or doc change.

## What changed

`libs/cli/tests/src/aclida_typed_relationships_tests.adb`: the 16 routines that
built a rule, never read it and ended in `Assert (True, ...)` are rewritten as
end-to-end outcome tests. Each now registers its helper through
`Root.Add_Constraint` on a root command with a handler spy, runs the command
with `Aclida_Integration_Support.Run_Captured`, and asserts, for both the
satisfied and the violated case:

- the exit code (`Exit_Success` / `Exit_Usage_Error`),
- the exact diagnostic substring on stderr (the option names and the condition
  text the helper produces),
- whether the handler ran (`Assert_Satisfied` requires it; `Assert_Violated`
  forbids it), and `Assert_Satisfied` also requires no `error:` on stderr.

Each routine is now a real evidence for the LLR of its helper. The suite
banner in the `.ads` and the `.adb` is retagged from `FUNC-VAL-014`/`015` to
`FUNC-VAL-003`/`011`, matching the helpers exercised.

The 16 tests are still 16 routines (no test-count change). The eight
`Test_Create_*` routines are renamed to `Test_*` (e.g.
`Test_Create_Mutually_Exclusive` → `Test_Mutually_Exclusive`): after the
rewrite the old names claimed creation while the routine now evaluates, so the
rename is for honesty; the AUnit registration labels are updated to
"<Helper> evaluated".

## Per item

### Relationship helpers (llr_9_val.3)

| Routine | `--@covers` | Satisfied case | Violated case (diagnostic asserted) | Defect it detects |
|---|---|---|---|---|
| `Test_Mutually_Exclusive` | `llr_9_val.3` | `--verbose` | `--verbose --quiet` → `options '--verbose', '--quiet' cannot be used together` | `Typed_Relationships.Mutually_Exclusive` building no exclusion (rule at `aclida-cli-validation-typed_relationships.adb:22`) |
| `Test_At_Least_One` | `llr_9_val.3` | `--from-file` | none → `one of '--from-file', '--from-stdin' is required` | `At_Least_One` returning a rule that never requires (`:44`) |
| `Test_Exactly_One` | `llr_9_val.3` | `--mode-b` | none → `one of '--mode-a', '--mode-b', '--mode-c' is required`; two → `options '--mode-a', '--mode-c' cannot be used together` | `Exactly_One` losing either the none or the two-present branch (`:51`) |
| `Test_Co_Occurring` | `llr_9_val.3` | none, `--encrypt --sign` | `--encrypt` → `'--encrypt' requires '--sign'`; `--sign` → `'--sign' requires '--encrypt'` | `Co_Occurring` not treating partial presence as a failure (`:61`) |
| `Test_Requires_Single` | `llr_9_val.3` | none, `--compress --output` | `--compress` → `'--compress' requires '--output'` | `Requires/2` dropping the dependency (`:81`) |
| `Test_Requires_Multiple` | `llr_9_val.3` | none, `--ssl --cert --key` | `--ssl` → `'--ssl' requires '--cert', '--key'`; `--ssl --cert` → `'--ssl' requires '--key'` | `Requires/2` (array) only requiring some targets (`:92`) |
| `Test_Implies` | `llr_9_val.3` | none, `--debug --verbose` | `--debug` → `'--debug' requires '--verbose'` | `Implies` not enforcing the target (the llr_9_val.3 violated path the finding said had no test; `:115`) |
| `Test_Conflicts` | `llr_9_val.3` | none, `--json` | `--json --xml` → `options '--json', '--xml' cannot be used together` | `Conflicts` becoming a no-op (`:103`) |

### Integer value helpers (llr_9_val.13)

Each routine registers `Age_Options.When_*` on `--age` with threshold(s) and a
target flag; the satisfied cases cover both "condition false" and "condition
true and target present", the violated case the "condition true, effect
violated" path.

| Routine | `--@covers` | Violated case | Defect it detects |
|---|---|---|---|
| `Test_When_Less_Than_Requires` | `llr_9_val.13` | `--age 15` → `when '--age' < '18', '--parental-consent' is required` | `When_Less_Than_Requires` not requiring the target under the threshold (`aclida-cli-types-constrained-integers.adb:833`) |
| `Test_When_Less_Than_Forbids` | `llr_9_val.13` | `--age 15 --alcohol` → `when '--age' < '21', '--alcohol' cannot be used` | `When_Less_Than_Forbids` not forbidding under the threshold |
| `Test_When_Greater_Than_Requires` | `llr_9_val.13` | `--age 70` → `when '--age' > '65', '--senior-discount' is required` | `When_Greater_Than_Requires` inverted or no-op |
| `Test_When_Greater_Than_Forbids` | `llr_9_val.13` | `--age 30 --student-discount` → `when '--age' > '25', '--student-discount' cannot be used` | `When_Greater_Than_Forbids` no-op |
| `Test_When_In_Range_Requires` | `llr_9_val.13` | `--age 30` → `when '--age' in the range 18 .. 65, '--working-visa' is required` | `When_In_Range_Requires` bounds wrong or rule absent |
| `Test_When_In_Range_Forbids` | `llr_9_val.13` | `--age 10 --extreme-sports` → `when '--age' in the range 0 .. 16, '--extreme-sports' cannot be used` | `When_In_Range_Forbids` no-op |

### Enum value helpers (llr_9_val.13)

| Routine | `--@covers` | Violated case | Defect it detects |
|---|---|---|---|
| `Test_When_Value_Requires` | `llr_9_val.13` | `--auth-method basic` → `when '--auth-method' = 'basic', '--username', '--password' are required` | `Enumerations.When_Value_Requires` not matching the enum value or not requiring the targets (`aclida-cli-types-constrained-enumerations.adb:1168`) |
| `Test_When_Value_Forbids` | `llr_9_val.13` | `--auth-method apikey --admin` → `when '--auth-method' = 'apikey', '--admin' cannot be used` | `Enumerations.When_Value_Forbids` no-op (`:1183`) |

`grep Assert (True libs/cli/tests/src/aclida_typed_relationships_tests.adb` → no
hits. No `pragma Unreferenced` on a result that should be checked remains.

## CODE DEFECT

None. Every strengthened test passes against the current code; no item was
stopped under rule 2.

## Gate

| Step | Command | Result |
|---|---|---|
| 1 | `cd libs/cli/tests && alr build` | 0 errors; the only warnings in the touched file are the pre-existing pattern (`redundant with clause`: 1, `--@covers` style: 16 — same as before, `anonymous access type allocator`: 3, unchanged from the old `new …_Test` allocators) |
| 2 | `gmake test` | exit 0; 6 suites, `Failed Assertions: 0`, `Unexpected Errors: 0` (cli 2055, docgen 311, style 182, reflow 87, layout 90, terminal 28) |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | exit 0; both backends `Total Tests Run: 2055`, `Failed Assertions: 0`, `Unexpected Errors: 0`; summary `ok uxstring`, `ok wide_wide_string` |
| 4 | `gmake trace-check` | exit 0; `52 file(s): 0 error(s), 0 warning(s)` |

## Commit

`test(validation): evaluate the typed relationship helpers end-to-end (W3-RA)`
