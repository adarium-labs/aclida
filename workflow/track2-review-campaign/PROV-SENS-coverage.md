# PROV-SENS coverage report (Track 2, batch PROV-SENS)

Worker: coverage task, worktree `track2-prov-sens` (branch `track2/prov-sens`),
base integration `4b9393b` (A39, W4). Scope: the two PROV-SENS source files the
ratchet flagged

- `libs/cli/src/aclida-cli-commands-root_command.adb`
- `libs/cli/src/aclida-cli-diagnostics-rendering.adb`

Standing policy A70/A90: the ratchet is closed with real tests through the
public API; `tools/coverage_baseline.json` is neither reset nor lowered.

## 0. Staleness check

The previous worker suspected the measurement was stale. It was not: the
instrumented objects and traces were deleted (`obj/gnatcov-traces`,
`libs/*/obj/**/gnatcov-instr`, `*.sid`) and `gmake report` was re-run from
scratch. The clean report reproduced the reported numbers exactly — the two
new tests (`Test_Selector_Sensitive_Rejection_Masked`,
`Test_Stage2_Window_No_Raise`) are compiled into the instrumented binary, but
they do not exercise the specific decisions that regressed.

## 1. True before numbers (clean full `gmake all-coverage`)

| metric | value |
|---|---|
| overall | **81.99 %** (21779 / 26564) |
| baseline overall | 82.06 % (21628 / 26355) |
| `aclida-cli-commands-root_command.adb` | **462** non-exempted violations (baseline 442, +20) |
| `aclida-cli-diagnostics-rendering.adb` | **36** non-exempted violations (baseline 31, +5) |

The delta was isolated by diffing the current per-source XML against the
integration-side report (`track2/a39-coverage` XML, whose two source files are
byte-identical to `4b9393b`), then intersecting the violations with the
PROV-SENS added lines. 25 root violations / 13 rendering violations sit on the
new lines (a few are refactored constructs that replaced old ones).

## 2. Violations and the tests that cover them

All new tests are tagged `--@covers llr_15_diagnostics.14` (the A86/A89/A91/A92
redaction, display-width and parser-attribution clause) or `llr_20_shell.14`
(the provider-reported-sensitivity clause).

### `aclida-cli-diagnostics-rendering.adb`

| line | obligation | covered by |
|---|---|---|
| 142 | DECISION `Quoted` — TRUE never | `Test_Quoted_Range_Span` (range span inside a token that needs quoting) |
| 150 | DECISION `Quoted and then (T(K)=''' or else Is_Control(T(K)))` — TRUE never | `Test_Quoted_Range_Span` (escaped quote and escaped control char variants) |
| 653 | DECISION `Needs_Quotes (Txt) and then not Is_Redacted (D, T)` — TRUE never | `Test_Quoted_Range_Span` |
| 743 | DECISION `Total > 0 and then Stop > Total` — TRUE never | `Test_Window_Clamp_At_End` (span centred at the end of a 300-column line; the window stop overshoots the line end) |
| 744 | STATEMENT `Stop := Total;` not executed | `Test_Window_Clamp_At_End` |
| 745 | STATEMENT `Start := (if Stop > Avail …)` not executed | `Test_Window_Clamp_At_End` |
| 754 | DECISION `Cut_Right` — FALSE never | `Test_Window_Clamp_At_End` (clamped stop makes `Total = Stop`) |
| 759 | CONDITION `Col_Prefix (Lo) < Start` — both outcomes | `Test_Window_Clamp_At_End` |
| 775 | DECISION `S.Kind = Primary and then S.C2 >= Inner_Lo and then S.C1 <= Inner_Hi` — TRUE never | `Test_Window_Partial_Primary` (primary span wider than the inner window → partial-primary `elsif`) |
| 776 | STATEMENT `S.C1 := Positive'Max (S.C1, Inner_Lo) - Start + 1;` | `Test_Window_Partial_Primary` |
| 777 | STATEMENT `S.C2 := Positive'Min (S.C2, Inner_Hi) - Start + 1;` | `Test_Window_Partial_Primary` |

New test routines live in `libs/cli/tests/src/aclida_diagnostics_rendering_tests.adb`.

### `aclida-cli-commands-root_command.adb`

| line | obligation | covered by |
|---|---|---|
| 3564 | CONDITION `Args.Is_Sensitive (…Tag…).Arg` — both outcomes (the reachable `Is_Sensitive` operand) | `Test_A91_Non_Sensitive_Option_Value_Shown` (non-sensitive option value stays verbatim) + existing sensitive-option redaction tests |
| 4633 / 4637 | positional conversion-error block — statement and sensitive decision TRUE | `Test_A84_Sensitive_Positional_Conversion_Masked` (sensitive integer positional, `not-a-number`) |
| 4637 FALSE / 4652 | same decision FALSE, rich-message statement | `Test_A84_Non_Sensitive_Positional_Conversion_Verbatim` |
| 4650 | generic masked line statement | `Test_A84_Sensitive_Positional_Conversion_Masked` |
| 5339 | CONDITION `Args.Is_Sensitive (Entity)` — both outcomes | `Test_Provider_Sensitive_Declared_Already` (provider marks a *declared-sensitive* argument, so the declaration is not cleared) + existing `Test_Provider_Sensitive_Conversion_Masked` |
| 3517 | the inherited-scope reachable path (`K ⇒ Path_Length` false, `Is_Inheritable` true) | `Test_A92_Inherited_Positional_Scopes` (sensitive positional at the root, error inside a subcommand) |

New routines live in `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb`
and `libs/cli/tests/src/aclida_value_providers_tests.adb`.

## 3. Exemptions (genuinely unreachable defensive branches)

`pragma Annotate (Xcov, Exempt_On/Exempt_Off, …)` regions, each with the
justification reproduced in the source comment. No statement, decision or
condition outside the cited construct is affected; no behaviour changes.

| site | violations removed | justification |
|---|---|---|
| `Mark_Redacted_Values` null guard | 2 | Only reached from `Completed`, which runs during `Run` after `Current_Root` is assigned, so the null guard is defensive. |
| option-node attribution bounds (`Node.Option_Data`) | 3 | Every parser-attributed option node has a positive value-token index and a `Tag` in `1 .. Custom_Args.Count`; the three bounds guards are defensive and their False outcomes are unreachable, denying MC/DC. |
| `Sensitive_Source_Label` length guards | 2 | An `Environment` source always records the non-empty variable it was read from, and a `Configuration_Provider` source always records the non-empty provider name, so `Length … > 0` cannot be False while its source test is True. |
| option `Rejection_Message` branch in `Bind_One_Value` | 4 | The only argument type overriding `Rejection_Message` is the completion shell selector; it is registered as a positional (its `Is_Argument` is True) and has no public long-name setter, so no option can reach the branch. |
| declared-default conversion failure handler | 4 | A default is stored as its own typed value and re-parsed from its `Image`, which every typed generic's own parser accepts; a default cannot fail conversion, so the handler is defensive. |

The remaining unreachable MC/DC violations in these two files
(`Scope_Declares_Sensitive_Positional`'s `or else` where
`Args.Is_Inheritable` is a documented no-op returning True for every
positional; the `Loc.Value.Arg > 0` / `Node.Arg_Data.Loc.Arg > 0` guards; the
stage-2 empty-`Shown` conditions `Lo <= Line_0'Length`, `Hi >= Lo`,
`Shown'Length > 0`; and `Length (Source_Label) > 0`) are left **counted** — the
counts are already at or below the baseline, so no further exemption was
needed.

## 4. After numbers

| metric | before | after | baseline |
|---|---|---|---|
| overall | 81.99 % (21779 / 26564) | **82.15 % (21821 / 26564)** | ≥ 82.06 % |
| `aclida-cli-commands-root_command.adb` | 462 | **430** | ≤ 442 |
| `aclida-cli-diagnostics-rendering.adb` | 36 | **29** | ≤ 31 |

## 5. Gate counts (all re-run from scratch on the committed tree)

| gate | result |
|---|---|
| `gmake report` | exit 0 — `coverage gate: 178 expected sources all measured; overall 82.15% fully covered (21821/26564) at or above the baseline 82.06%; 89 files hold non-exempted violations, none grown` |
| `gmake test` | exit 0 — all six AUnit suites, 0 failed assertions / 0 unexpected errors |
| `run-all-backends.sh` | exit 0 — `standard`, `wide_string`, `wide_wide_string`, `vss`, `uxstring`, all probes green |
| `gmake format && git diff --exit-code` | clean (formatting stable) |
| `gmake trace-check` | exit 0 — 52 file(s): 0 error(s), 0 warning(s) |

## 6. Commit

`1b1d5f0` — `test(coverage): close the PROV-SENS ratchet with real tests and justified exemptions`

---

# Follow-up (review)

Independent review `PROV-SENS-coverage-review.md` (committed with this work)
found that 4 of the 5 exemptions covered paths reachable through the public
API. **No CODE DEFECT.** Exemption 1 (the `Mark_Redacted_Values` null guard)
was kept. The other four were removed and replaced by real tests through the
public API; no library behaviour changed (the library diff of this follow-up is
a pure deletion of the four `pragma Annotate` regions).

## 1. Exemption 2 — option-node attribution bounds (`root_command.adb`)

Removed. `Test_A91_Bare_Optional_Value_Kept` (constraint diagnostics) registers
`String_Args.Create_Optional_Value_Option (--token, Implicit_Value => "on",
Sensitive => True)` next to a declared-sensitive `--secret` and runs
`--secret s3cr3t --token --zzz`. The bare occurrence is a `Parsed_Option` with
`Has_Value = False` and no value location, so the short-circuiting decision
returns False **before** any value-location read.

Behaviour asserted: the run is a usage error, `s3cr3t` is redacted (the sibling
sensitive value), `--token` is kept as the bare option, and no index-out-of-
range is raised (AoRTE — the guard is safe).

## 2. Exemption 3 — `Sensitive_Source_Label` provider-name case (`root_command.adb`)

Removed. The review confirmed the Environment half is unreachable (binding only
records an effective name when `Length (Effective) > 0`), so only the provider
half needed a test. `Test_Provider_Empty_Name_Validator_Masked`
(value providers) registers a `Stub_Provider` whose public `Name` returns
`Empty_String` (`Name_Empty => True`), returns a sensitive `Found`, and has the
value rejected by a validator.

Behaviour asserted: the generic rejection is
`value of --port rejected by validation` — it falls back to the **option
display name**, never an empty `''` label and never a double-space; the raw
value `12345` does not leak; the argument is marked sensitive. The environment
guard's unreachable False outcome remains counted (below baseline), not
exempted.

## 3. Exemption 4 — option `Rejection_Message` (`root_command.adb`)

Removed. A new application-style type `Rejecting_Option` derives from the
public `Args.Option`, overrides the public dispatching `Rejection_Message`
(rejecting `bad` with `rejected value`), is configured with `Set_Name` /
`Set_Description` / `Set_Arity`, and is registered with `Root.Add_Option`.

`Test_A84_Custom_Option_Rejection_Masked` asserts both branches: non-sensitive
shows the rejection text **verbatim**; declared-sensitive shows the value-free
generic `the value of '--mode' is not valid`, hides the rejection text, and
redacts the raw value (`bad` absent).

## 4. Exemption 5 — declared-default conversion handler (`root_command.adb`)

Removed. A new application-style type `Bad_Default_Option` derives from the
public `Args.Option` and overrides `Default_Count` (1), `Get_Default_Value`
(`bad`) and `Add_Value_From_String` (raises `Constraint_Error` with
`bad default value`), then is registered with `Root.Add_Option`.

`Test_A84_Custom_Invalid_Default` asserts both branches: non-sensitive shows the
verbatim conversion message plus the `the value is the default of '--mode'`
note; declared-sensitive shows the value-free generic and hides the conversion
message.

## 5. After numbers (follow-up)

| metric | previous | after review fixes | baseline |
|---|---|---|---|
| overall | 82.15 % (21821 / 26564) | **82.37 % (21882 / 26564)** | ≥ 82.06 % |
| `aclida-cli-commands-root_command.adb` | 430 | **430** | ≤ 442 |
| `aclida-cli-diagnostics-rendering.adb` | 29 | **29** | ≤ 31 |
| exemptions in these files | 5 | **1** (the justified null guard) | — |

The four removed exemptions had been hiding violations that the new tests now
cover; the counts are unchanged without the exemptions.

## 6. Gate counts (follow-up, re-run from scratch)

| gate | result |
|---|---|
| `gmake report` | exit 0 — `coverage gate: 178 expected sources all measured; overall 82.37% fully covered (21882/26564) at or above the baseline 82.06%; 89 files hold non-exempted violations, none grown` |
| `gmake test` | exit 0 — 2245 tests in `libs/cli`, 0 failed / 0 unexpected |
| `run-all-backends.sh` | exit 0 — `standard`, `wide_string`, `wide_wide_string`, `vss`, `uxstring` |
| `gmake format && git diff --exit-code` | clean |
| `gmake trace-check` | exit 0 — 52 file(s): 0 error(s), 0 warning(s) |

## 7. Commit

`b7b981d` — `test(coverage): replace reachable PROV-SENS exemptions with public-API tests`

---

# Follow-up (A95)

Human decision A95: a final targeted test-strength pass, tests only (coverage
must not drop). Re-review `PROV-SENS-coverage-rereview.md` (committed with this
work) raised three P1 test-strength findings; each is fixed below and proven
non-vacuous by a plausible library mutation.

## 1. Bare optional-value excerpt (`Test_A91_Bare_Optional_Value_Kept`)

Was two substrings; now one exact `Assert_Text` of the rendered diagnostic:

```
error: unknown option '--zzz'
  |
  | app --secret *** --token --zzz
  |                          ^^^^^
```

It requires the fixed marker `***` in place of the sibling sensitive value, the
bare `--token` kept as written, and the caret row **exactly** under `--zzz` (so
a shifted/dropped span fails).

**Mutation proof (A):** disabled the option-value redaction
(`Diag.Add_Redacted_Token` in the `AST.Node_Option` branch → `null`). Result:
the test failed, showing the raw `s3cr3t` and a 5-column-shifted caret row
(`^` under `s3cr3t` instead of `--zzz`). Reverted.

## 2. Custom option `Rejection_Message` excerpt (`Test_A84_Custom_Option_Rejection_Masked`)

Was message substrings; now both halves assert the exact rendered diagnostic,
value and span geometry included:

```
# non-sensitive                              # declared-sensitive
error: rejected value                        error: the value of '--mode' is not valid
  |                                            |
  | app --mode bad                              | app --mode ***
  |     ------ ^^^                              |     ------ ^^^
```

**Mutation proof (B):** dropped the two `Diag.Add_Span` calls in the option
rejection branch. Result: the non-sensitive half failed (expected the excerpt,
got the message alone). Reverted.

**Mutation proof (D):** disabled both redaction paths simultaneously (the
`AST.Node_Option` attribution and the post-bind `Run_Locations` loop). Result:
the sensitive half failed, showing `app --mode bad` where `app --mode ***` was
required. Reverted.

## 3. Invalid-default diagnostic (`Test_A84_Custom_Invalid_Default`)

Tag fixed: `--@covers llr_15_diagnostics.14` → `--@covers llr_20_shell.14`
(this run has no command-line excerpt; the sensitive suppression is
`llr_20_shell.14`'s declared-sensitive every-error clause). The span-less
default-source-note clause `llr_15_diagnostics.5` is review-verified, so it is
asserted as a regression guard and named in the comment. Both halves now assert
the exact **span-less** diagnostic and the default-source note:

```
# non-sensitive                              # declared-sensitive
error: bad default value                     error: the value of '--mode' is not valid
  = note: the value is the default of '--mode'   = note: the value is the default of '--mode'
```

**Mutation proof (E):** dropped the default-source note for both halves.
Result: the test failed (expected the note, got the message alone). Reverted.

**Mutation proof (F):** dropped the note only on the sensitive path
(`if not Args.Is_Sensitive (Entity)`). Result: the non-sensitive half passed and
the **sensitive** half failed on the missing note. Reverted.

All mutations were applied to the working tree only and reverted; the committed
library is byte-identical to the previous green state (the only library change
in the whole batch remains the single justified `Mark_Redacted_Values` null
guard).

## 4. Coverage and gates (A95)

Coverage did not drop — the tests only add assertions and change no executed
library code. Scoped instrumented re-run: `root_command.adb` **430**
non-exempted violations, `diagnostics-rendering.adb` **29** — unchanged.

| gate | result |
|---|---|
| `gmake test` | exit 0, all suites 0 failed / 0 unexpected |
| `run-all-backends.sh standard uxstring` | exit 0 — `standard`, `uxstring` |
| `gmake format && git diff --exit-code` | clean |
| `gmake trace-check` | exit 0 — 52 file(s): 0 error(s), 0 warning(s) |
| scoped coverage check | 430 / 29 non-exempted, unchanged (ratchet holds) |

## 5. Commit

`42b874a` — `test(coverage): strengthen PROV-SENS excerpt and note assertions`
