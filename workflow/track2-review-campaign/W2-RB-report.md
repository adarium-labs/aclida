# W2-RB report — validation (C2, C6, C7, C10)

Branch `track2/w2-rb-validation`, base `afccafe` (W2 run state). Worker
codeur-pi, one attempt. Tests were written first and run against the
unmodified bodies; the fix followed. `Q7`/C3 (collect-all vs first-error) was
not touched.

## Baseline (unmodified bodies)

`cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`:

```
FAIL Validator Factory Tests : Five Max_Length validators stay independent (C6)
    V1 keeps its bound 1
FAIL Diagnostics: constraint errors (FUNC-DIAG-007) : A default does not fire a value condition (VAL-004)
    default is not present: the run proceeds: error: the age must be an adult
FAIL Diagnostics: constraint errors (FUNC-DIAG-007) : As_Warning does not block (VAL-016)
    warning does not block: exit 0, got 2
ERROR Validation Result Tests : Aggregate beyond capacity (C7)
    CONSTRAINT_ERROR
    Exception Message: aclida-cli-validation.adb:54 index check failed

Total Tests Run:   1984
Failed Assertions: 3
Unexpected Errors: 1
```

The C6 and C7 repros were first written against the **existing** API
(`String_Validator_Function` + `.all`, `Create_Aggregate (Max_Errors =>
Max_Collected_Errors + 1)`), so the baseline run failed at run time exactly as
above. After the fix changed the API (below), those two routines were adapted
to the new types; C2 and C10 were left untouched.

## Clusters

| Item | Finding | Repro (llr) | Baseline result | Fixed? |
|---|---|---|---|---|
| C2 | terra:F2 / sol:F5 | `Test_Default_Value_Condition_Not_Present` (llr_9_val.4) | a declared default 15 activates `Less_Than (18)`; the run returns the usage error | yes |
| C6 | opus:F5 / sol:F2 | `Test_Five_Max_Length_Validators_Independent`, `Test_Parameterized_Validators_In_Chain` (llr_9_val.7) | the 5th factory call overwrites slot 1, so the first validator silently changes bound | yes |
| C7 | opus:F11 / sol:F3 | `Test_Aggregate_Capacity_Overflow`, `Test_Chain_Capacity_Truncation` (llr_9_val.7) | `Create_Aggregate (33)` over 32-slot storage raises `Constraint_Error` at `validation.adb:54` | yes |
| C10 | opus:F1 | `Test_Warning_Rule_Does_Not_Block` (llr_9_val.16) | `As_Warning` still returns exit 2 and never runs the handler | yes |

## Fixes

### C2 — presence before a typed value (llr_9_val.4)

`libs/cli/src/aclida-cli-validation-typed_constraints.adb`, `Try_Get_Value`:
the `pragma Unreferenced (Is_Present, ...)` is gone; the function returns
False unless `Is_Present (Option_Ref)`, then keeps the `Has_Typed_Value` check
and reads `Get_Typed_Value`. A declared default still makes `Has_Typed_Value`
true but is no longer treated as presence. `Get_Value` stays unreferenced: the
typed value is read through the generic formal `Get_Typed_Value`, so the
string callback is genuinely unused in this generic.

### C6 — parameterized validators carry their parameter (llr_9_val.2)

`libs/cli/src/aclida-cli-validation.ads` / `.adb`: the 4-slot package tables
(`Max_Length_Storage`/`Min_Length_Storage`/`Pattern_Storage` and their four
static closures per kind) are deleted. The factories now return a value of the
new private `Parameterized_Validator` (a record with a `Kind` discriminant-free
tag plus the `Max`/`Min`/`Pattern` field), so each call allocates its own
parameter and no call can rewrite a previously returned validator.

`Validator_Chain` stores `Parameterized_Validator` entries in one ordered
array (`Count` + `Validators`), and `Apply` dispatches on the entry's kind. The
existing `String_Validator_Function` entry point is kept for stateless
validators (`Add_String_Validator (Chain, Not_Empty'Access)`), wrapped into a
`Function_Kind` entry; a new overload accepts a factory result directly.

### C7 — capacity tied to storage, truncation observable (llr_9_val.7)

`Aggregate_Result`'s discriminant is now `Error_Capacity`
(`Positive range 1 .. Max_Collected_Errors`), so a capacity above the storage
is refused by the subtype rather than indexing past the array. Both
`Aggregate_Result` and `Validator_Chain` gained a `Truncated` flag, set when an
`Add_Error` / `Add_String_Validator` call is refused at capacity, exposed by
the overloaded `Is_Truncated`. Nothing is dropped silently anymore.

### C10 — warning rules warn, they do not block (llr_9_val.16)

`libs/cli/src/aclida-cli-diagnostics.ads` / `.adb`: new
`Set_Severity (D, Severity)`. `Constraint_Diagnostic` keeps building the same
message and spans, then flips the severity to `Diag.Warning` when
`Rule.Severity = Warning` (the `use type Severity_Level` clause was added to
that function). The run loop in `Root_Command`: after the error branch, a new
`elsif Diag.Length (Diags) > 0 then Emit_Diagnostics (Diags)` reports the
warning-only list on stderr and falls through to the handler; `Has_Errors`
still counts only `Error`, so the handler runs and the exit code is 0. Other
warning producers (deprecation, collected-argument) write to other sinks/lists
and are unchanged.

## API changes (pre-release, no compat shims)

- `Aclida.CLI.Validation`: new public `Parameterized_Validator`,
  `Apply`, and the `Add_String_Validator (Chain, Parameterized_Validator)`
  overload; `Make_Max_Length_Validator` / `Make_Min_Length_Validator` /
  `Make_Pattern_Validator` now return `Parameterized_Validator` instead of
  `String_Validator_Function`; new `Is_Truncated` for `Aggregate_Result` and
  `Validator_Chain`.
- `Create_Aggregate` now takes `Error_Capacity` (was `Positive`); the private
  `Aggregate_Result` discriminant is `Error_Capacity`.
- `Aclida.CLI.Diagnostics`: new `Set_Severity`.
- `String_Validator_Function` and its `Add_String_Validator` overload are
  unchanged, so stateless validators keep their call sites.

## Changed test assertions / test edits (with reason)

- `aclida_validation_tests.adb`, factory routines (`Test_Make_*`,
  `Test_Multiple_*`, C6): retyped from `String_Validator_Function` to
  `Parameterized_Validator`, and `V.all (X)` to `Apply (V, X)`. This is the
  mechanical adaptation to the new API; **no assertion's meaning was
  weakened** — the same values and pass/fail expectations are checked.
- `Test_Multiple_*` labels lost "slots 2-4 + fallback" because the fallback no
  longer exists; the routines still exercise four independent validators.
- C6: `Test_Five_Max_Length_Validators_Independent` was newly added; it
  replaces the old implicit fallback checks with the required independence
  assertions (the first validator is re-checked after the fifth is created).
- C7: the baseline repro (`Create_Aggregate (Max_Collected_Errors + 1)` +
  overflow) was replaced by `Test_Aggregate_Capacity_Overflow` on the new
  subtype: `Max_Errors => 2`, three errors, `Error_Count = 2`,
  `not Is_Truncated` below capacity and `Is_Truncated` after the refusal. The
  old form cannot compile against the new subtype. Two chain tests
  (`Test_Parameterized_Validators_In_Chain`, `Test_Chain_Capacity_Truncation`)
  cover the new chain storage and its truncation flag.
- No test was deleted, skipped or weakened.

## Files changed

- `libs/cli/src/aclida-cli-validation-typed_constraints.adb` — C2.
- `libs/cli/src/aclida-cli-validation.ads`, `.adb` — C6, C7.
- `libs/cli/src/aclida-cli-commands-root_command.adb` — C10 (severity flip and
  warning emission).
- `libs/cli/src/aclida-cli-diagnostics.ads`, `.adb` — `Set_Severity`.
- `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb` — C2, C10 tests.
- `libs/cli/tests/src/aclida_validation_tests.adb` — C6, C7 tests and the API
  adaptation.

No `alire.toml` pin was changed; `run-all-backends.sh` restored both manifests
after the backend gate.

## Gates

### 1. `cd libs/cli && alr build`

```
   [Ada]          aclida-cli-completion-shells-arguments.adb
Build Libraries
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 10.25 seconds.
```

No Aclida-source compiler message; only the dependency `shared.gpr`
"no Ada sources" note and pre-existing dependency warnings.

### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Success: Build finished successfully in 4.13 seconds.
...
Total Tests Run:   1986
Successful Tests:  1986
Failed Assertions: 0
Unexpected Errors: 0
```

### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Unexpected Errors: 0
ok: backend wide_wide_string — 1986 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

### 4. `TERM=dumb tools/run_e2e.sh`

```
ok    standard          libs/cli/examples/validation_app/tests
ok    standard          libs/cli/examples/value-provider-dotenv/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

(0 `FAIL` lines, exit 0.)

### 5. `gmake validate-reqs` and `gmake trace-check`

```
violations: 0
map written: .../docs/requirements-migration-map.md
52 file(s): 0 error(s), 0 warning(s)
```

`gmake trace-check`:

```
obj/analysis/test_inventory.json: 122 packages, 2538 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

Note: the first `gmake trace-check` attempt failed `E-TRACE-METHOD` because the
C6 test initially cited `llr_9_val.2`, whose verification method is `review`;
the test was re-tagged to `llr_9_val.7` (`test`). One further attempt was
blocked by a transient shared-Alire-index corruption in the tracer's
`alr update` (`Crate_Release_Maps.Element: key not in map`); restoring the
known-good tracer `alire` solution and re-running the gate was clean. The
failure was environmental (identical state in the main checkout), not from
this change.
