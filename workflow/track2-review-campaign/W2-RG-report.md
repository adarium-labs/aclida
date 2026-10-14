# W2-RG report — validation interface hygiene

Branch: `track2/w2-rg-validation-api` (base `cb0501d`, W2-RB).
Scope: T8 (opus F14), T9 (opus F15), N3 (opus F21), T6 (opus F12, A7),
RRB-F1 (W2-RB migration note).
Status: all gates green.

## Tests first (baseline on the unmodified code, before any fix)

1. **T9** — `Test_Condition_Combinators_Reject_Null` and
   `Test_Effect_Combinators_Reject_Null` were added to
   `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb`. With the
   baseline library the suite built (the T8 test was temporarily backed by
   explicit overrides so the T9 run could execute) and failed exactly at the
   two new routines:

   ```
   FAIL Concrete Condition Evaluation Tests : Condition combinators reject a null child (T9)
       Make_And_Condition must reject a null child at the call
   FAIL Concrete Effect Evaluation Tests : Effect combinators reject a null child (T9)
       Make_And_Effect must reject a null child at the call
   Total Tests Run:   1990
   Successful Tests:  1988
   Failed Assertions: 2
   Unexpected Errors: 0
   ```

   A null child was accepted at construction and only became a failure later
   inside evaluation (`access check failed`), which is the reported defect.

2. **T8** — `Test_Application_Condition_Compiles_And_Evaluates` /
   `Test_Application_Effect_Compiles_And_Evaluates` in
   `libs/cli/tests/src/aclida_validation_tests.adb` define an application
   condition and effect that override neither obsolescent primitive. On the
   baseline interface the test project **did not compile**:

   ```
   aclida_validation_tests.adb:665:09: error: type must be declared abstract or "Get_Primary_Option_Name" overridden
   aclida_validation_tests.adb:665:09: error: "Get_Primary_Option_Name" has been inherited from subprogram at aclida-cli-validation-condition_interface.ads:126
   aclida_validation_tests.adb:679:09: error: type must be declared abstract or "Get_Referenced_Arguments" overridden
   aclida_validation_tests.adb:679:09: error: "Get_Referenced_Arguments" has been inherited from subprogram at aclida-cli-validation-effect_interface.ads:133
   ```

## What changed, item by item

### T8 — obsolescent primitives get neutral defaults

`Condition_Interface.Get_Primary_Option_Name` and
`Effect_Interface.Get_Referenced_Arguments` are no longer abstract; each now
has a neutral default (empty `String_Type`, empty array) and an `OBSOLESCENT`
comment ("not used by the framework; kept for source compatibility"). The
existing concrete overrides remain `overriding` and keep dispatching, so no
call site changes.

Because Ada forbids a non-abstract **function** primitive of an interface
type ("interface function must be abstract"), the two units were converted
from `type X is interface` to `type X is abstract tagged null record`. That is
the standard-Ada way to give an interface function a default body; the
comments in both specs state the reason. This is the one type-kind change:
derivations (`type D is new Condition_Interface with record ...`) and
`'Class` / access-to-class usage are unchanged, and no unit used either type
as a secondary interface (single inheritance throughout).

### T9 — combinators reject a null child at the call

`Make_And_Condition`, `Make_Or_Condition`, `Make_Not_Condition` (and their
`"and"` / `"or"` / `"not"` renames) and `Make_And_Effect`, `Make_Or_Effect`
(and `"and"` / `"or"`) carry `Pre` contracts requiring every child non-null:

```ada
with Pre => Left /= null and then Right /= null;
with Pre => Inner /= null;
```

A null child now raises `Assertion_Error` at the faulty call (assertions are
on: the library and test projects compile with `-gnata`). No runtime branch
hides the null. `use type <Ref>` clauses were added in the two concrete
packages so access-type equality is visible in the contracts; the now
redundant local `use type` in `Concrete_Effects.Describe_Child` was removed.

### N3 — one callback type per concept

`Effect_Interface.Argument_Present_Function` /
`Argument_Value_Function` are now **subtypes** of
`Condition_Interface`'s identical profiles. The forced conversion in
`Typed_Rules.Evaluate` (a `use type` + an unchecked qualification) is deleted;
the callbacks forward directly:

```ada
Effect_Result : constant Validation_Result := R.Effect.Evaluate (Is_Present, Get_Value);
```

### T6 — `Validator_Chain` documented against `Add_Validator`

The spec comment on `Validator_Chain` now states when to use a chain versus
the per-argument `Add_Validator`, and says explicitly that a chain is **not**
attached to an argument directly: run it with `Validate_All` /
`Validate_First_Failure`, or add its validators individually. The chain API is
kept (no deletion).

### RRB-F1 — `Make_*` migration note

Spec comments on `Make_Max_Length_Validator`, `Make_Min_Length_Validator`,
`Make_Pattern_Validator` and a note next to the validator row in
`docs/features.md` record: the factories now return a self-contained
`Parameterized_Validator`, so
`V : String_Validator_Function := Make_...; V.all (S)` becomes
`V : constant Parameterized_Validator := Make_...; Apply (V, S)` (or
`Add_String_Validator (Chain, V)`).

### Requirements trace

The new tests cite `llr_9_val.14` (FUNC-VAL-012, condition composition) and
`llr_9_val.15` (FUNC-VAL-013, effect composition). Both statements previously
declared a `review` verification with a `TEST-GAP` justification; they are now
`verification: test`, which is what the trace gate requires for a citing test.

## Compatibility impact on application code

- Application conditions/effects that implemented `Get_Primary_Option_Name` or
  `Get_Referenced_Arguments` keep compiling (still `overriding`).
- Application conditions/effects that omitted them now compile — the reason
  for the change.
- Combinator calls that passed a null child now fail their contract at the
  call. Passing non-null children is unchanged.
- The callback access types are the same actual type in both interfaces; code
  that qualified them separately never needed to, and still compiles.
- `Condition_Interface` / `Effect_Interface` are abstract tagged types instead
  of Ada interfaces. Direct derivation and `'Class` use are unchanged; use as
  a secondary interface was not present in the codebase or its examples.
- The `Make_*` factories changed before this packet (W2-RB); the migration
  note is documentation only.

## Gate tails

### Gate 1 — `cd libs/cli && alr build` — PASS

```
Build Libraries
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 1.45 seconds.
```

No Ada compiler messages. (gprbuild additionally prints the pre-existing
`shared.gpr: warning: there are no sources of language "Ada" in this project`,
present on the untouched baseline.)

### Gate 2 — test build + run — PASS

```
Link
   [link]         aclida_cli_tests.adb
Success: Build finished successfully in 33.05 seconds.
```

```
Total Tests Run:   1990
Successful Tests:  1990
Failed Assertions: 0
Unexpected Errors: 0
```

### Gate 3 — `run-all-backends.sh uxstring wide_wide_string` — PASS

```
=== summary ===
ok  uxstring
ok  wide_wide_string
```

Both backends: 1990 tests passed, 0 failed assertions, 0 unexpected errors.

### Gate 4 — validation examples + `TERM=dumb tools/run_e2e.sh` — PASS

Examples that `with` a validation unit, all `alr build`:

```
command-shortcuts            Success: Build finished successfully
constrained_strings_demo     Success: Build finished successfully
doc_producer_demo            Success: Build finished successfully
hook_points                  Success: Build finished successfully
positional_args_demo         Success: Build finished successfully
relationships_demo           Success: Build finished successfully
showcase_app                 Success: Build finished successfully
telemetry_hook               Success: Build finished successfully
validation_app               Success: Build finished successfully
```

```
ok    standard          libs/cli/examples/telemetry_hook/tests
ok    standard          libs/cli/examples/validation_app/tests
ok    standard          libs/cli/examples/value-provider-dotenv/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### Gate 5 — `gmake validate-reqs` and `gmake trace-check` — PASS

```
violations: 0
uv run ... reqs trace --complete --layers CONOPS,HLR,LLR ...
52 file(s): 0 error(s), 0 warning(s)
```

```
/.../obj/analysis/test_inventory.json: 122 packages, 2542 checks from 4 inventories
uv run ... reqs trace --complete ...
52 file(s): 0 error(s), 0 warning(s)
```

## Files changed

- `libs/cli/src/aclida-cli-validation-condition_interface.ads` / `.adb`
- `libs/cli/src/aclida-cli-validation-effect_interface.ads` / `.adb`
- `libs/cli/src/aclida-cli-validation-concrete_conditions.ads`
- `libs/cli/src/aclida-cli-validation-concrete_effects.ads` / `.adb`
- `libs/cli/src/aclida-cli-validation-typed_rules.adb`
- `libs/cli/src/aclida-cli-validation.ads`
- `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb`
- `libs/cli/tests/src/aclida_validation_tests.adb`
- `docs/features.md`
- `requirements/llr/llr_9_val.yaml`
