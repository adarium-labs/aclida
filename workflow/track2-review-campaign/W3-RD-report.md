# W3-RD report — hook scope tie-break + Hook_Context disposal (T3-C4, N5)

Branch `track2/w3-rd`, base `f0f3743` (`track2/w2-integration`). Worker
`codeur-pi`, one attempt. Tests only: `libs/cli/tests/src/aclida_cli_hooks_tests.adb`.
No library code, requirement or doc was changed.

Both strengthened items were checked against a locally broken library and came
back red, then the library was restored (`git diff libs/cli/src` clean) and the
suite went green:

- **T3-C4** — with the global-before-per-command tie-break removed from
  `Aclida.CLI.Hooks.Insert_Hook_Entry` (`libs/cli/src/aclida-cli-hooks.adb`,
  the `elsif Entry_Obj.Priority = Existing.Priority …` block), the rewritten
  test fails: `FAIL Test_Global_Before_Per_Command_Same_Priority`.
- **N5** — with the per-call `Hook_Ctx` local hoisted to a package-level
  persistent context in `Execute_Hooks_At_Point`, the new test fails:
  `FAIL Test_Hook_Context_Discarded_Between_Points`.

No `CODE DEFECT` (both behaviors under test are correct today); no test needed
weakening, no local fix retry.

## Items

### T3-C4 (sol:F2) — equal-priority scope precedence (llr_3_hooks.11)

Rewrote `Test_Global_Before_Per_Command_Same_Priority` (name kept; it used to
assert only `Hook_Point_Descriptors (On_Pre_Handler).Category = Lifecycle`).
It now registers a per-command hook (`Priority_Ten_Hook`, command id 1) and a
global hook (`Priority_One_Hook`) at the **same** priority and executes the
point in **both registration orders**, asserting the global always runs first:

- order A: per-command first, then global → `Get_Order_Log = "p1,p10"`;
- order B: global first, then per-command → `Get_Order_Log = "p1,p10"`.

`--@covers llr_3_hooks.11` (narrowed from `.11 .12 .13`: the routine now
exercises ordering, not short-circuit or introspection).

*Defect it detects:* deletion of the scope tie-break in
`Insert_Hook_Entry` (`aclida-cli-hooks.adb`, the same-priority
`Entry_Obj.Command_Id = Cmd.No_Command and then Existing.Command_Id /=
Cmd.No_Command` branch). Order A then yields `p10,p1` and the first assertion
fails. Verified red as above.

### N5 (sol:F5) — Hook_Context disposal (llr_3_hooks.5)

New test `Test_Hook_Context_Discarded_Between_Points`, with fixtures
`Context_Scope_Writer_Hook` (stores `shared=payload` in `Hook_Ctx` **and**
`persisted=meta` in the execution context) and `Context_Scope_Reader_Hook`
(records both), plus a `Hook_Metadata_Seen` spy; registered in the suite.

The test runs:
1. writer at `On_Pre_Handler` then reader at `On_Post_Handler` (a later point)
   — reader must see **no** `shared` payload (`Hook_Context_Seen` empty) while
   `persisted=meta` is still readable from the execution context;
2. a second `On_Pre_Handler` invocation whose vector holds only the reader
   (writer not reached) — fresh `Hook_Context` again yields no payload, metadata
   still present.

The sentinel seeded before each reader invocation makes non-invocation fail
too.

`--@covers llr_3_hooks.5`.

*Defect it detects:* any persistence of the point's `Hook_Context` across
points or across repeated executions of a point — i.e. hoisting the
`Hook_Ctx : Hook_Context := Hook_Context_Vectors.Empty_Vector (…)` local out of
`Execute_Hooks_At_Point`. The later-point reader would then find `payload` and
the first assertion fails. Verified red as above.

The existing `Test_Hook_Context_Shared_Per_Point` (`--@covers llr_3_hooks.5`,
shared-within-point) is kept and still green.

## Tests first — red evidence (library locally broken, not committed)

```
FAIL Test_Global_Before_Per_Command_Same_Priority
FAIL Test_Hook_Context_Discarded_Between_Points
```

After restore:

```
OK Test_Global_Before_Per_Command_Same_Priority
OK Test_Hook_Context_Shared_Per_Point
OK Test_Hook_Context_Discarded_Between_Points
```

## Files changed

- `libs/cli/tests/src/aclida_cli_hooks_tests.adb` — rewritten
  `Test_Global_Before_Per_Command_Same_Priority`; new
  `Test_Hook_Context_Discarded_Between_Points` and its two hook fixtures plus
  `Hook_Metadata_Seen`; suite registration for the new routine. No other line
  reformatted.

## Gate results

### 1. `cd libs/cli/tests && alr build` — PASS

`Success: Build finished successfully`. No compiler message (error or warning)
for `aclida_cli_hooks_tests.adb`; the style/warning lines in the log belong to
pre-existing files (`aclida_value_providers_tests.adb`,
`aclida_type_info_tests.adb`).

### 2. `gmake test` — PASS, exit 0

Six suites, 0 failed assertions / 0 unexpected errors in each:

```
libs/cli/tests          2056 / 2056
libs/docgen/tests        311 /  311
libs/style/tests         182 /  182
libs/reflow/tests         87 /   87
libs/common/tests         90 /   90
libs/aclida_terminal/tests 28 /  28
```

`Failed Assertions: 0`, `Unexpected Errors: 0` for all six.

### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` — PASS, exit 0

```
ok: backend uxstring — 2056 tests passed        (Failed 0, Unexpected 0)
ok: backend wide_wide_string — 2056 tests passed (Failed 0, Unexpected 0)

=== summary ===
ok  uxstring
ok  wide_wide_string
```

The script's trap restored both `alire.toml` manifests (`git status` shows only
the test source).

### 4. `gmake trace-check` — PASS, exit 0

```
obj/analysis/code_inventory.json: 107 packages, 0 checks from 6 inventories
obj/analysis/test_inventory.json: 126 packages, 2609 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

## DO NOT scan

`git diff` touches one file, `libs/cli/tests/src/aclida_cli_hooks_tests.adb`
(+159/-3). No library source, requirement, ADR, manifest or lockfile change. No
test deleted, skipped or weakened; `Assert` statements are all falsifiable; no
`pragma Unreferenced` on a checked result; no swallowed exception.
