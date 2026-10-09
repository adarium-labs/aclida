# W2-RI report — discriminated outcome records, payload-aware container equality (A7: N1, N6)

Branch `track2/w2-ri-outcomes`, base `482a8bd` (`track2/w2-integration`, every W2
line merged). Worker codeur-pi, ONE attempt, 0 local fix loops needed after the
first green build (see *Fix loops*). Commit `5038ce5`.

Packet: `workflow/track2-review-campaign/W2-RI-packet.md` (commit `afeb225`).
Findings: `W2-triage.md` N1 (opus:F19), N6 (opus:F24); human answer **A7**
("N1 error-shape story for prerequisite / execution outcomes, like W1-RD",
"N6 container equality").

## 1. N1 — `Evaluation_Result` discriminated (prerequisites)

`Aclida.CLI.Prerequisites.Evaluation_Result` is now discriminated on
`Satisfied`; a satisfied result has no failure fields:

```ada
type Evaluation_Result (Satisfied : Boolean := True) is record
   case Satisfied is
      when False =>
         Failed_Index  : Natural;
         Error_Message : String_Type;
      when True =>
         null;
   end case;
end record;

function Is_Satisfied (Result : Evaluation_Result) return Boolean
is (Result.Satisfied);

function Failed_Index_Of (Result : Evaluation_Result) return Natural
with Pre => not Is_Satisfied (Result);

function Error_Message_Of (Result : Evaluation_Result) return String_Type
with Pre => not Is_Satisfied (Result);
```

`Evaluate_All` returns `(Satisfied => True)` on the satisfied paths and the
failure variant otherwise; `Execution` reads the guarded accessors only on the
failure path.  No observable message or outcome changed.

Files: `libs/cli/src/aclida-cli-prerequisites.ads`,
`libs/cli/src/aclida-cli-prerequisites.adb`,
`libs/cli/src/aclida-cli-execution.adb`.

## 2. N1 — `Execution_Result` discriminated (execution)

`Aclida.CLI.Execution.Execution_Result` is discriminated on `Status`; the
failure message exists only on the failure statuses.  The requested exit code
lives in a nested discriminated holder because Ada forbids reusing a component
name across variants of one variant part:

```ada
type Requested_Exit_Code (Present : Boolean := False) is record
   case Present is
      when True  => Value : Integer;
      when False => null;
   end case;
end record;

type Execution_Result (Status : Execution_Status := Exec_Success) is record
   Requested_Code : Requested_Exit_Code := (Present => False);
   case Status is
      when Exec_Success => null;
      when others       => Error_Msg : String_Type;
   end case;
end record;

function Has_Exit_Code (Result : Execution_Result) return Boolean
is (Result.Requested_Code.Present);

function Exit_Code_Of (Result : Execution_Result) return Integer
with Pre => Has_Exit_Code (Result);

function Error_Message_Of (Result : Execution_Result) return String_Type
with Pre => not Is_Success (Result);
```

`Exit_Code` is present on success and on the five code-bearing error statuses
(middleware / prerequisite / handler / pre-hook / post-hook error).  It is
**absent** on `Exec_No_Handler`, `Exec_Pre_Hook_Rejected` and
`Exec_Post_Hook_Rejected` — the hard-coded `Exit_Code => 1` is gone.

Files: `libs/cli/src/aclida-cli-execution.ads`,
`libs/cli/src/aclida-cli-execution.adb`,
`libs/cli/src/aclida-cli-commands-root_command.adb`.

### Exit-code mapping evidence (every observable exit code unchanged)

Process exit codes are decided in `Root_Command.Run_Core`, which did **not**
read the `Exec_*_Rejected` / `Exec_No_Handler` code before or after:

| Status | Base mapping | After mapping |
|---|---|---|
| `Exec_Success` | `Exit_Code (Ctx.Get_Exit_Code (Context))` (never `Exec_Result.Exit_Code`) | unchanged |
| `Exec_No_Handler` | topic description / bare-group help / `Usage_Code` — the `1` was never read | unchanged |
| `Exec_Pre_Hook_Rejected`, `Exec_Post_Hook_Rejected` | `Hook_Rejection_Code` — the `1` was never read | unchanged |
| the five error statuses | `Exit_Code (Exec_Result.Exit_Code)` | `Exit_Code (Exec.Exit_Code_Of (Exec_Result))` — same value, now guarded |

The only source change in `root_command.adb` is the two accessor calls
(`Error_Msg` → `Error_Message_Of`, `Exit_Code` → `Exit_Code_Of`).  Evidence:
the `aclida_exit_code_tests` suite passes (2052/2052) and the e2e goldens are
byte-identical (Gate 4).

## 3. N6 — prerequisite container equality (full payload)

`Prerequisites_Equal` compares kind, failure message and every field of the
active variant (`Metadata_Presence_Key`; `Metadata_Equals_Key/Value`; `Path`
for file/directory; `Environment_Presence_Name`; `Environment_Equals_Name/Value`;
`Predicate`, `Predicate_Name`, `Spark_Compatible`).  `Contains` / `Find` on the
public `Prerequisite_Vector` now distinguish two file prerequisites with
different paths.

File: `libs/cli/src/aclida-cli-prerequisites.adb`.

## 4. N6 — hook container equality (full payload)

`Hooks_Equal` now compares `Priority`, `Command_Id`, `Hook_Point` **and** the
hook access fields (`Hook`, `Legacy_Pre`, `Legacy_Post`) — the access
comparison `Is_Global_Hook_Registered_In_Vector` already performs.  W2-RA added
no outcome-kind/category field to `Hook_Entry`, so the six components above are
the full payload.  The previous test that pinned the old ignore-the-access
behaviour is rewritten (see §5).

File: `libs/cli/src/aclida-cli-hooks.ads`.

## 5. Tests (first, with red-on-base evidence)

New / rewritten routines:

| Test | File | Red on base |
|---|---|---|
| `Test_Prerequisite_Equality_Compares_Payload` | `aclida_cli_prerequisites_tests.adb` | **behavioural red**: `2050 tests, Failed Assertions: 2` on `482a8bd`, line `"two file prerequisites with different paths must not be equal"` (aclida_cli_prerequisites_tests.adb:339) |
| `Test_Hooks_Equal_Compares_Access_Field` (rewrite of `..._Ignores_Access_Field`) | `aclida_cli_hooks_tests.ads/.adb` | **behavioural red**: `"Hooks_Equal must distinguish two entries with different hook procedures"` (aclida_cli_hooks_tests.adb:1028) |
| `Test_Satisfied_Evaluation_Rejects_Failure_Accessors` | `aclida_cli_prerequisites_tests.adb` | **API red**: base build fails `"Failed_Index_Of" not declared in "Prerequisites"`, `"Error_Message_Of" not declared`, `"Is_Satisfied" not declared` |
| `Test_Result_Accessors_Guard_By_Status` | `aclida_execution_tests.ads/.adb` | **API red**: base build fails `"Exit_Code_Of" not declared in "Execution"`, `"Error_Message_Of" not declared`, `"Has_Exit_Code" not declared` |

The two behavioural tests were run against the base library before the source
change (stash → build → run → pop); the two accessor tests reference the new
API, so their red-on-base signal is the compile failure above.  Both accessor
tests assert the `Assertion_Error` precondition on the wrong read (one read per
record: `Failed_Index_Of`/`Error_Message_Of` on a satisfied evaluation;
`Exit_Code_Of` on `Exec_No_Handler` and `Error_Message_Of` on `Exec_Success`).

### Migrated tests (field access → accessor), listed mechanically

| File | Sites |
|---|---|
| `aclida_cli_prerequisites_tests.adb` | `.Satisfied`→`Is_Satisfied` (3), `.Failed_Index`→`Failed_Index_Of` (1), `.Error_Message`→`Error_Message_Of` (2), `.Exit_Code`→`Exit_Code_Of` (1), `.Error_Msg`→`Error_Message_Of` (1) |
| `aclida_i18n_tests.adb` | `.Satisfied`→`Is_Satisfied` (4), `.Error_Message`→`Error_Message_Of` (6) |
| `aclida_execution_tests.adb` | `.Exit_Code`→`Exit_Code_Of` (1) |
| `aclida_exit_code_tests.adb` | `.Exit_Code`→`Exit_Code_Of` (1) |
| `aclida_cli_hooks_tests.ads/.adb` | rewritten equality test, renamed and registered |

No test was deleted or skipped.  Test count: base 2049 → **2052** (+3 net:
prerequisite equality, prerequisite accessors, execution accessors; the hooks
equality test is a rewrite of an existing one).

One assertion was retired with an in-code explanation: the old
`Result.Failed_Index = 0` on a satisfied evaluation (`Test_Evaluate_All_Uses_
Registration_Order`) is now unrepresentable and is replaced by `Is_Satisfied`
plus the guarded-accessor test.

## 6. Requirements

Synthesized LLR statements added (each `origin: synthesized`, `meta.decision`
citing Track 2 A7 and the finding id), and the migration map regenerated:

- `llr_2_cmd_prerequisites.7` (result shape) and `.8` (full-payload equality);
- `llr_3_hooks.15` (Hook_Entry full-payload equality);
- `llr_1_cmd.19` (Execution_Result shape and exit-code presence).

Files: `requirements/llr/llr_1_cmd.yaml`,
`requirements/llr/llr_2_cmd_prerequisites.yaml`,
`requirements/llr/llr_3_hooks.yaml`, `docs/requirements-migration-map.md`.

## 7. Migration note

`docs/features.md` gains the "Discriminated outcome migration (W2-RI, Track 2
A7 N1/N6)" note: the accessor names, the `Has_Exit_Code` guard, the absence of
a code on the no-handler / rejection statuses, and the full-payload equality
change for `Contains` / `Find`.  Pre-release: no deprecation shims.

## 8. GATE

| # | Command | Result |
|---|---|---|
| 1a | `cd libs/cli && alr build` | `Success` 9.11 s, zero Aclida compiler messages (only the baseline `shared.gpr` "no sources of language Ada" note) |
| 1b | `cd libs/cli && alr build --release` | `Success` 18.35 s, zero Aclida compiler messages |
| 2 | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | 2052 run, 2052 success, **0 failed assertions**, 0 unexpected errors |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | `ok uxstring` (2052), `ok wide_wide_string` (2052), exit 0 |
| 4 | `TERM=dumb tools/run_e2e.sh` | 28 `ok`, 0 `FAIL`, exit 0 — no golden change |
| 5 | grep examples for the changed types/API | no `libs/cli/examples/*` file references `Evaluation_Result`, `Execution_Result`, `Prerequisites_Equal`, `Hooks_Equal`, `Failed_Index`, `Has_Exit_Code`, `Exit_Code_Of`, `Error_Message_Of` or `Is_Satisfied` (nothing to rebuild; the `prerequisites` example runs in Gate 4) |
| 6a | `gmake validate-reqs` | 57 files, 0 errors, 1 warning (pre-existing `llr_1_cmd.17` W-RS3); `violations: 0`; migration map regenerated with no diff after commit |
| 6b | `gmake trace-check` | code inventory 108 packages, test inventory 122 packages / 2605 checks, **52 files 0 errors**, 0 warnings |
| 6c | `tools/prove.sh cli` (before/after) | both runs fail at flow analysis as on the base (KI-039): **64 error lines**, **33 unique normalized error lines, identical sets** (`diff` empty) — no new unproved check, no change to the prerequisites/hooks/execution error set |

`gmake signoff` / `requirements/signoffs.yaml` were not touched (human only).

## Fix loops

None.  The first `gmake build` after the spec edit surfaced the Ada
"component name reused across variants" rule; the nested
`Requested_Exit_Code` holder was the single design correction.  No test or
gate failed on its merits.

## Open points

- `Requested_Exit_Code` is public in the `Execution` spec (it must be visible
  to declare the record component).  If a future change makes `Execution_Result`
  private, the holder can move to the private part with it.
- The base proof of `libs/cli` remains red (KI-039, untouched); this batch keeps
  the error set byte-identical, it does not fix the crate.
- `trace-check` now covers four new LLR statements; no trace waiver was added.

---

## W2-RI2

Remediation of **W2-RI-R1 (P1)**, human answer **A21 option A**: the exit code
lives in the variant part of `Aclida.CLI.Execution.Execution_Result` for the
code-bearing statuses only; `Requested_Exit_Code` is gone; `Has_Exit_Code` is a
function of `Status`.  Base `fb99b4d` (W2-RI report), branch
`track2/w2-ri-outcomes`.

### 1. Chosen variant structure and why

```ada
type Execution_Result (Status : Execution_Status := Exec_Success) is record
   case Status is
      when Exec_Success =>
         Success_Exit_Code : Integer;
      when others =>
         Error_Msg : String_Type;              --  all eight failure statuses
         case Status is
            when Exec_No_Handler | Exec_Pre_Hook_Rejected | Exec_Post_Hook_Rejected =>
               null;                           --  no exit code
            when others =>
               Error_Exit_Code : Integer;      --  the five code-bearing errors
         end case;
   end case;
end record;

function Has_Exit_Code (Result : Execution_Result) return Boolean
is (Result.Status in Exec_Success | Exec_Prerequisite_Error | Exec_Pre_Hook_Error
      | Exec_Handler_Error | Exec_Middleware_Error | Exec_Post_Hook_Error);

function Exit_Code_Of (Result : Execution_Result) return Integer
with Pre => Has_Exit_Code (Result);
```

Why this shape:

- **One `Error_Msg` on every failure status.**  The finding says "Error_Msg
  stays on every failure status", so all eight failure statuses share one outer
  alternative; the message component is a single name and `Error_Message_Of` is
  `Result.Error_Msg` unchanged.
- **The code is in the variant.**  `Success_Exit_Code` (success) and
  `Error_Exit_Code` (the five errors) are distinct component names because Ada
  forbids reusing one component name across variants of the same record — so
  `Exit_Code_Of` reads the right one per status.  A code-bearing status cannot
  be aggregated without a code; a non-code status cannot be given one; there is
  no always-present holder to fill.  This is what makes the invalid states
  unrepresentable rather than merely unconstructed.
- **Defaulted, mutable discriminant** kept (`Status := Exec_Success`) for the
  engine's variant switches.
- `Exit_Code_Of` is a body with a `case` statement over all nine statuses and a
  `raise Program_Error` on the three non-code statuses; the branch is
  unreachable under `Pre => Has_Exit_Code`.  A `case` expression cannot cover a
  strict subset, hence the statement form (`-gnatwe` clean).

### 2. Construction sites changed

`libs/cli/src/aclida-cli-execution.adb` — the 12 aggregates in
`Execute_Command`, all mechanical:
`Requested_Code => (Present => True, Value => Ctx.Get_Exit_Code (Context))` →
`Success_Exit_Code` (3 success sites) or `Error_Exit_Code` (5 error sites:
prerequisite, pre-hook, handler, middleware 2×, post-hook); the 3
`Requested_Code => (Present => False)` members are removed (no-handler,
pre-hook rejected, post-hook rejected).  Accessor `Exit_Code_Of` moved from the
one-liner on `Requested_Code.Value` to the guarded `case`; `Error_Message_Of`
is unchanged.  `Has_Exit_Code` is now the `Status` membership above.

`libs/cli/src/aclida-cli-commands-root_command.adb` is **unchanged** (its only
read is `Exec.Exit_Code_Of`).  No other file constructs `Execution_Result`.

### 3. Run_Core mapping shown unchanged

`Root_Command.Run_Core` did not read the old `Exec_*_Rejected` /
`Exec_No_Handler` code and still does not:

| Status | Run_Core mapping (base == head) |
|---|---|
| `Exec_Success` | `Exit_Code (Ctx.Get_Exit_Code (Context))` — never the result |
| `Exec_No_Handler` | topic → `Exit_Success`; bare group → `Exit_Success`; else `Usage_Code`; the result's code is never read |
| `Exec_Pre_Hook_Rejected`, `Exec_Post_Hook_Rejected` | `Hook_Rejection_Code` |
| the five error statuses | `Exit_Code (Exec.Exit_Code_Of (Exec_Result))` — same value, now guarded |

`Exit_Code_Of` is only reached after the `if Status in Exec_Pre_Hook_Rejected
| Exec_Post_Hook_Rejected` guard, and `Exec_No_Handler` is handled first, so
`Has_Exit_Code` holds at every call.  The suite (`aclida_exit_code_tests`,
2053/2053) and the 28 byte-identical e2e goldens (Gate 4) are the evidence.

### 4. Tests

New `Test_Has_Exit_Code_Follows_Status`
(`aclida_execution_tests.ads/.adb`), `--@covers llr_1_cmd.19`: one valid
aggregate per status (the only way to build each status — a code-bearing
status cannot be built without `Success_Exit_Code`/`Error_Exit_Code`, a
non-code status cannot carry one) is checked against
`Is_Code_Bearing` for all nine statuses.  It cannot be built otherwise, which
is the invariant.

Red on base: building the test crate against `fb99b4d` fails to compile —
`no value supplied for component "Requested_Code"` and `"Success_Exit_Code" is
not a component of the aggregate subtype` / `"Error_Exit_Code" is not a
component` (`aclida_execution_tests.adb:672-688`).

The W2-RI accessor tests stay green and unchanged in intent:
`Test_Result_Accessors_Guard_By_Status` (no-handler no code + guarded read;
success code + guarded message) is unchanged.  Test count: 2052 → **2053**
(+1); trace test-inventory checks 2605 → **2606**.

### 5. GATE

| # | Command | Result |
|---|---|---|
| 1a | `cd libs/cli && alr build` | exit 0, `Success` 9.19 s, zero Aclida compiler messages (only the baseline `shared.gpr` "no sources of language Ada" note) |
| 1b | `cd libs/cli && alr build --release` | exit 0, `Success` 18.49 s, zero Aclida compiler messages |
| 2 | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | **2053 run, 2053 success, 0 failed assertions**, 0 unexpected errors |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | `ok uxstring` (2053, 0 failures), `ok wide_wide_string` (2053, 0 failures), exit 0; manifests restored |
| 4 | `TERM=dumb tools/run_e2e.sh` | 28 `ok`, 0 `FAIL`, exit 0 — no golden change |
| 5a | `gmake validate-reqs` | 57 files, **0 errors**, 1 warning (pre-existing `llr_1_cmd.17` W-RS3); `violations: 0`; migration map regenerated (only the `llr_1_cmd.19` decision cell changes) |
| 5b | `gmake trace-check` | code inventory 108 packages; test inventory 122 packages / **2606 checks**; 52 files **0 errors**, 0 warnings |
| 5c | `tools/prove.sh cli` | exit 1 on both base and head (KI-039). **71 error lines, identical normalized error set** (`diff` of the sorted-normalized sets is empty); `aclida-cli-execution` is not among the analysed units, so the change adds no unproved check |

`gmake signoff` / `requirements/signoffs.yaml` untouched (human only).

### 6. Requirements and docs

- `llr_1_cmd.19` text rewritten: the exit code is a component of the variant
  part, structurally absent for the three non-code statuses, and presence is a
  function of `Status` alone; `meta.decision` extended with A21 / W2-RI-R1.  The
  regenerated `docs/requirements-migration-map.md` carries the decision cell.
- `docs/features.md` migration note updated (variant-part code + function-of-
  `Status`) and re-headed `W2-RI/W2-RI2 ... A7 N1/N6 + A21`.

### Open points

- The proof of `libs/cli` remains red at the pre-existing set (KI-039); this
  batch keeps the error set byte-identical.
- `Success_Exit_Code` / `Error_Exit_Code` are the two names Ada's
  no-reuse-across-variants rule forces for one conceptual code; `Exit_Code_Of`
  hides the split behind the precondition.
