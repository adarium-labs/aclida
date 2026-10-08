# W2-RJ report — collect by default, short-circuit on a blocking failure (Q8 / A8) + RRG-F1

Branch: `track2/w2-rj-validation-fatal` (base `294d419`, validation line W2-RB + W2-RG + Q7).
Scope: Q8 / A8 (blocking failures in typed-rule validation) + RRG-F1
(`Get_Primary_Option_Name` obsolescence comment and default).
Status: all gates green.

## Tests first (baseline on the unmodified code, before any fix)

Three routines were added to
`libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb` and the existing
`Test_Collects_Every_Failure` was strengthened from substring to exact
`Assert_Text` (RQ7-F2). The suite built on the baseline (the `Fatal` rule was
temporarily expressed as a plain error so the new routines could run) and
failed exactly at the three new assertions:

```
FAIL Diagnostics: constraint errors (FUNC-DIAG-007) : Every failing rule is reported together (VAL-015, ADR-0030)
    two failing rules are reported together: expected ... got
  |                   ^^^^^^^^  - add it here
    at aclida_constraint_diagnostics_tests.adb:116
FAIL Diagnostics: constraint errors (FUNC-DIAG-007) : A Fatal rule short-circuits (VAL-015 amended)
    the rule after the Fatal is not reported: error: first error ... error: blocking error ... error: third error
    at aclida_constraint_diagnostics_tests.adb:627
FAIL Diagnostics: constraint errors (FUNC-DIAG-007) : A blocking conversion failure short-circuits (VAL-015 amended)
    the rule after the blocking conversion failure is not reported: error: value 'not-a-number' is not an integer ... error: third error
    at aclida_constraint_diagnostics_tests.adb:656

Total Tests Run:   1993
Successful Tests:  1990
Failed Assertions: 3
Unexpected Errors: 0
```

The first failure was the expected-rendering calibration of the exact test (the
two diagnostics were already collected on the baseline, which is the point);
the Fatal and conversion-failure routines failed behaviorally: both rules after
the blocking point were still evaluated and reported.

## Blocking cases classified by the framework, and why

`Severity_Level` gains `Fatal` (`Warning < Error < Fatal`, `Error` remains the
default) with the `As_Fatal` builder. On top of a declared `Fatal`, the
framework classifies a **failed** rule as blocking when it references an
argument whose value failed conversion this run — the one "cannot be evaluated
soundly" signal the evaluation already carries:

- **Conversion failure** (`Run_Conversion_Failed (J)`): the user put the
  argument on the command line but its value could not be converted to the
  declared type, so any rule reading that argument (through the condition
  tree, the effect tree, or the helper's `Members` list) is evaluated on an
  unusable value. `Rule_References_Unusable_Argument` (root_command) walks
  `Describe_Condition` / `Describe_Effect` node handles and `Rule.Members`,
  maps each captured handle through `Index_Of`, and returns True on the first
  failed conversion. The check runs only on a rule that actually failed, and
  not for a `Warning` rule (a warning never blocks).
- **Ambiguous value**: **not classified — no signal reaches rule evaluation.**
  An ambiguous value can only arise from a repeated `Single` option/flag, and
  that path returns at Step 7.5.2 (`Emit_Repeated_Option`) long before the
  typed-rule loop, with its own diagnostic and usage exit. `Last_Wins`
  replaces the values and `Repeatable` collects them by contract, so neither
  leaves an ambiguous value for a rule to read. There is no ambiguity flag in
  `Validation_Result`, the condition interface, or the run state.

Loop semantics (root_command, Step 7.7):

```ada
if Val.Single_Results.Is_Failure (Typed_Result) then
   Diag.Append (Diags, Constraint_Diagnostic (Root_Cmd, Reg.Rule, Typed_Result));
   if Reg.Rule.Severity = Fatal
     or else (Reg.Rule.Severity /= Warning
              and then Rule_References_Unusable_Argument (Root_Cmd, Reg.Rule))
   then
      exit;
   end if;
end if;
```

Rules run in declaration order; warnings and errors are appended to `Diags`; the
first `Fatal` (declared or framework-classified) exits the loop. Everything
collected so far plus the blocking failure then reaches the existing
`Emit_Diagnostics` (ADR-0030 sorting and rendering), and `Diag.Has_Errors`
keeps the handler from running. A `Fatal` diagnostic is still rendered with
`Error` severity (ADR-0030 severity is only Error/Warning); the fatalism is a
rule attribute, not a rendering word.

## Requirement / ADR text before → after

### `requirements/hlr/hlr_3_cli_validation.yaml` key 6

- before: "…severity and identifiers, executed in declaration order with
  short-circuiting on the first error."
- after: "…severity and identifiers, evaluated in declaration order. Every
  failure is collected and reported together, except that evaluation stops at
  the first blocking failure — a rule declared fatal, or one that cannot be
  evaluated soundly because a referenced value is unusable (ADR-0030)."
- `meta.decision` keeps the umbrella list and adds the Track 2 A8 (Q8)
  amendment.

### `requirements/llr/llr_9_val.yaml` key 17 (llr_9_val.17)

- before: "…collecting every failure … the collected failures are reported
  together (ADR-0030) and any error-severity failure prevents the handler from
  running."
- after: adds "Evaluation stops at the first blocking failure — a rule marked
  fatal, or one that cannot be evaluated soundly because a referenced argument
  present on the command line has no usable value (a conversion failure) — and
  the failures collected so far plus the blocking failure are reported
  together; warnings alone neither stop evaluation at a blocking point nor
  prevent the handler."
- `meta.decision` records both amendments (A7 collection, A8 blocking) and
  names the `As_Fatal` builder.

### `docs/adr/0030-diagnostic-value-and-rendering.md`

- Date line: adds "; amended 2026-10-08 (validation blocking failure, Track 2
  A8)".
- The "Validation collects every error." sentence becomes "Validation collects
  every error unless a blocking failure stops it: … the first blocking failure
  — a rule whose severity is `Fatal`, or a rule the framework cannot evaluate
  soundly because a referenced argument present on the command line has no
  usable value (a conversion failure) — ends evaluation. The failures collected
  before it plus the blocking failure are rendered together. A warning never
  blocks…".
- A dated "*Amendment 2026-10-08 (Track 2 A8).*" paragraph states the ruling,
  the `Warning < Error < Fatal` order, the `As_Fatal` builder, the
  framework classification, and that it supersedes the earlier "collect every
  error" reading.

`docs/requirements-migration-map.md` was regenerated by `gmake validate-reqs`
(its decision column mirrors the new text) and is committed with the
requirements change.

## RRG-F1

- `Condition_Interface.Get_Primary_Option_Name`'s obsolescence comment now
  states its one remaining consumer: `Concrete_Conditions.Rule_Text` (eliding
  the redundant presence half of a value condition in root_command's
  constraint diagnostics, ADR-0030/ADR-0033).
- The default body no longer returns `Empty_String`; it returns the condition's
  own description through a class-wide dispatching call
  (`To_String (Condition_Interface'Class (Self))` — a direct call on the
  abstract type is static and illegal, RM 3.9.3). A non-overriding application
  condition therefore names itself in that elision check.
- Test: `aclida_validation_tests.adb`,
  `Test_Application_Condition_Compiles_And_Evaluates` now asserts
  `To_Latin_1 (Condition.Get_Primary_Option_Name) = "application condition"`
  (was `Length (…) = 0`). The application condition in that suite overrides
  neither primitive, which is exactly RRG-F1's case.

## Other code touched

- `Aclida.CLI.Validation.Constraints` re-exports `As_Fatal` next to
  `As_Warning` (the public fluent API surface).
- `Aclida.CLI.Command.Serialization` emits `"fatal"` for the IR `severity`
  field (was `"error"` for anything non-warning), so the ADR-0033 dump keeps
  the three-level fact. Existing `Error` / `Warning` rules are unchanged.

## Gate tails

### Gate 1 — `cd libs/cli && alr build` — PASS

```
Build Libraries
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 13.14 seconds.
```

No Ada compiler message on the changed units. gprbuild additionally prints the
pre-existing environment warning
`shared.gpr:3:09: warning: there are no sources of language "Ada" in this
project`, present on the untouched baseline.

### Gate 2 — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — PASS

```
Link
   [link]         aclida_cli_tests.adb
Success: Build finished successfully in 37.97 seconds.
```

```
Total Tests Run:   1993
Successful Tests:  1993
Failed Assertions: 0
Unexpected Errors: 0
```

### Gate 3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` — PASS

```
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1993 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

Both backends: 1993 tests passed, 0 failed assertions, 0 unexpected errors.

### Gate 4 — `TERM=dumb tools/run_e2e.sh` — PASS

```
ok    standard          libs/cli/examples/showcase_app/tests
ok    standard          libs/cli/examples/subcommands_app/tests
ok    standard          libs/cli/examples/telemetry_hook/tests
ok    standard          libs/cli/examples/validation_app/tests
ok    standard          libs/cli/examples/value-provider-dotenv/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

`validation_app` and `relationships_demo` (earlier in the same run) are green;
no scenario failed.

### Gate 5 — `gmake validate-reqs` and `gmake trace-check` — PASS (0 errors)

```
violations: 0
map written: .../docs/requirements-migration-map.md
uv run ... reqs trace --complete --layers CONOPS,HLR,LLR ...
52 file(s): 0 error(s), 0 warning(s)
```

```
/.../obj/analysis/test_inventory.json: 122 packages, 2545 checks from 4 inventories
uv run ... reqs trace --complete ...
52 file(s): 0 error(s), 0 warning(s)
```

The new tests cite `--@covers llr_9_val.17`; the trace gate resolves the amended
statement and the new `Fatal` / blocking text with 0 errors.

## Files changed

- `libs/cli/src/aclida-cli-validation-typed_rules.ads` / `.adb`
- `libs/cli/src/aclida-cli-validation-constraints.ads`
- `libs/cli/src/aclida-cli-validation-condition_interface.ads` / `.adb`
- `libs/cli/src/aclida-cli-commands-root_command.adb`
- `libs/cli/src/aclida-cli-command-serialization.adb`
- `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb`
- `libs/cli/tests/src/aclida_validation_tests.adb`
- `requirements/hlr/hlr_3_cli_validation.yaml`
- `requirements/llr/llr_9_val.yaml`
- `docs/adr/0030-diagnostic-value-and-rendering.md`
- `docs/requirements-migration-map.md` (regenerated)
- `workflow/track2-review-campaign/W2-RJ-report.md`
