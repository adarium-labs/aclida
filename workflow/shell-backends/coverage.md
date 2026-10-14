# Coverage — shell-backends (Track 2, A39)

**Branch:** `track2/a39-coverage`
**Base:** integration `3987572` (A39 + W4-RC2)
**Human decision:** A90 — after A39 merged, `gmake report` fails the A70 coverage
ratchet (`tools/coverage_baseline.json`). Restore a green ratchet **without**
resetting or raising the baseline: every listed file at or below its baseline
count, the new A39 files at 0 non-exempted violations.

## Result

`gmake report` is green again. Overall `stmt+mcdc` fully-covered lines moved
**81.54 % → 82.06 %** (the committed baseline is 81.45 %); no file grew.

| File | Before (A39 integration) | Baseline | After | Status |
|---|---:|---:|---:|---|
| `aclida-cli-completion-install.adb` | 18 | 5 | 0 | 0 ≤ 5 ✅ |
| `aclida-cli-completion-shells-backend.adb` | 17 | 0 | 0 | 0 ✅ (new file) |
| `aclida-cli-completion-shells-builtins.adb` | 6 | 0 | 0 | 0 ✅ (new file) |
| `aclida-cli-completion-shells-registry.adb` | 4 | 0 | 0 | 0 ✅ (new file; 1 raw violation exempted, see below) |
| `aclida-cli-types-constrained-enumerations.adb` | 153 | 136 | 104 | 104 ≤ 136 ✅ |

"Before" is the `reports/coverage/xml` produced at integration `3987572`
(the state that failed the ratchet). "After" is the report regenerated from the
new tests. Counts are **non-exempted** violations (raw XML counts include the
exempted registry violation).

## 1. Violations itemized (before)

### `aclida-cli-completion-shells-backend.adb` (17)

`Parse_Major_Minor` decoration/major/minor walks and the version decision —
`48` DECISION FALSE, `51` DECISION FALSE, `52` STMT, `55` DECISION TRUE,
`56` STMT, `60` DECISION FALSE, `67` DECISION TRUE, `71` DECISION FALSE,
`77` DECISION TRUE, `80` DECISION TRUE; `94` STMT (default `Aliases` never
called); `130` DECISION TRUE, `131` STMT, `136` DECISION TRUE, `137` STMT,
`140` MC/DC ×2 (never exercised outcomes of the `major > min or else
(major = min and then minor >= min)` expression).

### `aclida-cli-completion-shells-builtins.adb` (6)

Uncalled delegations: `31` `Display_Name`, `39` `Usage_Example`, `51`
`Minimum_Version`, `71` `Generate_Install_Instructions`, `99` the
`Powershell => 4` arm of `Detection_Priority`, `124` `Unsupported_Message`.

### `aclida-cli-completion-shells-registry.adb` (4)

`17` the private `Shell_Backend_Handle` `"="` never executed; `234` DECISION
FALSE and `239`/`240` the "no value has a description" fallback of
`Get_Allowed_Values_Detailed`.

### `aclida-cli-completion-install.adb` (18)

`142`–`170` the whole kind-based `Resolve_Install_Path_From_Environment`
overload was never called; `183` DECISION FALSE / `186` STMT and `189`
DECISION TRUE / `190` STMT in the backend overload's env reads; `230` STMT
(`Reload_Hint` for PowerShell).

### `aclida-cli-types-constrained-enumerations.adb` (153 → the 20 new lines)

Diffing the W4-RC2 report (136, pre-A39) against the A39-integration report
(153) shows **20 newly uncovered lines and 3 changed obligation kinds**:

```
185 not executed           196 not executed           207 not executed
518 outcome FALSE          925 not executed           935 outcome TRUE
936 not executed           946 not executed           947 not executed
953 not executed           955 not executed           956 not executed
958 not executed           965 not executed           972 not executed
986 not executed           992 not executed           995 not executed
1002 not executed          1704 not executed
```

(Old violations at `185`, `958`, `992` were "outcome TRUE never exercised"; in
the A39 report the whole statements became "not executed", so those three are
not additive.)

## 2. Why `constrained-enumerations.adb` grew (17)

The file is **byte-identical** between the pre-A39 report and the A39 report,
so this is **not** a line shift and **not** the new `Rejection_Message`
primitive:

* `Rejection_Message` is declared in `aclida-cli-arguments.ads` (an expression
  function `is (Empty_String)`); it has no body in
  `aclida-cli-types-constrained-enumerations.adb`. The A68 parser guard only
  short-circuits registry-aware selectors; for every other argument the
  default message is empty, so `Add_Value_From_String` is still called and its
  `Constraint_Error` channel is unchanged.
* The actual cause is a **changed call path**: before A39 the `completion`
  positional `shell` was a positional `Enum_Argument` (built from the shell
  catalog), so the shell/completion tests exercised the `Enum_Argument` half of
  `constrained-enumerations`. A39 replaced that argument with the
  registry-aware `Shell_Selector_Argument`, and the remaining enum tests use
  `Enum_Option` only. The positional `Enum_Argument` surface
  (`Is_Set`/`Add_Value_From_String`/`Reset`/`Validate`/
  `Get_Allowed_Values_Description`/`Get_Completion_Values`/
  `Get_Default_Value_As_String`/`Default_Count`/`Get_Type_Info`) and
  `Apply_Validators` (called only from `Enum_Argument.Validate`) lost their
  only caller.

That is a real coverage loss caused by A39, so it is **covered**, not exempted:
the new positional-argument tests restore it (and drop the file from 153 to 104
violations, well below the 136 baseline).

## 3. Tests added

All new routines assert the behaviour and carry a `--@covers` tag.

### `libs/cli/tests/src/aclida_shell_backend_tests.adb`

| Routine | Requirement / LLR | Covers |
|---|---|---|
| `Test_Version_Gate_Edges` | `llr_20_shell.32` (backend contract; FUNC-SHELL-001 version gate) | both outcomes of the decoration/major/minor walks, the saturation caps, empty/unparseable inputs, and the MC/DC pairs of the ordering expression (`48`–`80`, `130`–`140`) |
| `Test_Default_Aliases_Empty` | `llr_20_shell.32` | the non-abstract default `Aliases` (empty array) on a `Naked_Backend` that overrides only the abstract contract (`94`) |
| `Test_Builtin_Delegation_Primitives` | `llr_20_shell.41` (built-ins byte-identical) | `Display_Name`, `Usage_Example`, `Minimum_Version`, `Generate_Install_Instructions`, `Unsupported_Message`, `Detection_Priority` for all four built-ins (`31`, `39`, `51`, `71`, `99`, `124`) |
| `Test_Selector_Detailed_Values_Empty_Descriptions` | `llr_20_shell.47` (registry-derived IR descriptions) | `Get_Allowed_Values_Detailed` fallback when no registered backend has a description (`234` FALSE, `239`, `240`) |
| `Test_Install_Env_Resolution_And_Reload` | `llr_20_shell.48` (--install through the backend) | the kind-based env resolver with all/ none of `HOME`/`XDG_*` set (`142`–`170`), the backend overload's `HOME`-absent / `XDG_DATA_HOME`-present arms (`183`–`190`), and `Reload_Hint` for PowerShell (`230`) |

Two new test backends were added to the suite body: `Silent_Backend` (empty
description) and `Naked_Backend` (abstract contract only). They are test
doubles; no library behaviour changed.

### `libs/cli/tests/src/aclida_types_constrained_enumerations_tests.adb`

| Routine | Requirement / LLR | Covers |
|---|---|---|
| `Test_Argument_Value_Lifecycle` | `none`: generic positional `Enum_Argument` factory/default/reset/accessors have no test-verified LLR | fresh/unset state, conversion, `Reset`, default counting and representation, allowed/completion values, `Get_Type_Info` (`185`–`207` minus validators, `518`, `925`, `946`/`947`, `953`–`1002`, `1704`) |
| `Test_Argument_Invalid_Value_Raises` | `llr_11_constrained_enumerations.2` (canonical-image conversion) | `Add_Value_From_String` rejects an unknown value with `Constraint_Error` (`935` TRUE, `936`) |
| `Test_Argument_Validators` | `llr_9_val.7` (custom validators) | type-level and instance validators, success and failure (`185` both outcomes, `196`, `207`, `958` both outcomes) |

## 4. Exemptions

One exemption, in `libs/cli/src/aclida-cli-completion-shells-registry.adb`
(annotation only; the body logic is unchanged):

```ada
pragma Annotate
  (Xcov, Exempt_On,
   "private shell-backend handle equality: required by the SPARK formal "
   & "vector's element-equality contract, but no public operation compares "
   & "handles");
return Left.Ptr = Right.Ptr;
pragma Annotate (Xcov, Exempt_Off);
```

**Justification:** `Shell_Backend_Handle` is private to the registry body and
is used only as the element type of the SPARK formal vector. The explicit `"="`
exists so that the generic instantiation is legal; no public registry operation
(`Register`, `Find`, `Length`, `Element`, `Create_Selector`) invokes it, so no
test can reach it. gnatcov records the region (exempted metric = 1, notice
`Exempted region justification: "private shell-backend handle equality: …"`)
and `check_coverage.py` stops counting it; the raw XML still contains the one
masked `message kind="violation"`.

The pragmas had to sit inside the function's statement sequence: gnatcov only
processes `pragma Annotate (Xcov, …)` while traversing statements (the docs'
example is inside a subprogram body); a declarative-part annotation is silently
ignored. The expression function was therefore written as an equivalent
`return` body — same behaviour, no API change.

## 5. Gates

| Gate | Result |
|---|---|
| `gmake report` | PASS (exit 0); ratchet green, `178 expected sources all measured; overall 82.06 % fully covered (21628/26355) at or above the baseline 81.45 %; 89 files hold non-exempted violations, none grown` |
| `gmake test` | PASS — cli 2202/2202, docgen 311/311, style 182/182, reflow 87/87, common 90/90, terminal 28/28; 0 failed assertions, 0 unexpected errors |
| `run-all-backends.sh` (all five) | PASS — standard, wide_string, wide_wide_string, vss, uxstring; 0 failed assertions / 0 unexpected errors; probes pass |
| `gmake format && git diff --exit-code` | PASS (only the three intended files are modified; `gmake format` leaves them unchanged) |
| `gmake trace-check` | PASS — `52 file(s): 0 error(s), 0 warning(s)` |

Scoped task oracle note: `gmake check-coverage COVERAGE_FILES=…` still reports
the 104 long-standing violations in `constrained-enumerations.adb` because the
scoped mode fails on *any* non-exempted violation; A90's goal is the
unrestricted ratchet (`gmake report`), which this change satisfies (104 ≤ 136).

## 6. Commit

Committed on `track2/a39-coverage` as
`test(coverage): close the A39 shell-backend coverage regression`
(the hash is reported in the task hand-off).
