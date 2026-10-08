# W2-RC report — help capacity and arithmetic (C5, C12)

Branch `track2/w2-rc-help`, base `afccafe` (+ W2 run state). Worker: codeur-pi.
One attempt, tests written first (red on the unmodified code), then fixed.

- C5 `aclida-cli-help-layout.adb` / `aclida-cli-help-renderer.adb` — **fixed**
- C12 `aclida-cli-help-builder.adb` — **fixed**
- Goal: `--help` can never fail at run time (AoRTE) — no overflow at any legal
  width, no bounded-container failure at any legal number of options, groups
  or categories.

## Files changed

| File | Change |
|---|---|
| `libs/cli/src/aclida-cli-help-layout.ads` | new public `Percent_Of (Width, Percent)` (Pre `Percent <= 100`) |
| `libs/cli/src/aclida-cli-help-layout.adb` | `Percent_Of` body; `Measure_Definition_Width` uses it |
| `libs/cli/src/aclida-cli-help-renderer.adb` | `Measure_Configured_Left_Width` uses `Lay.Percent_Of` |
| `libs/cli/src/aclida-cli-help.ads` | `Section_Group.Overflow_Count` (dropped-entry count for the marker) |
| `libs/cli/src/aclida-cli-help-builder.adb` | capacity-checked `Append_Group_Entry` + `Add_Entry` + `Overflow_Marker` |
| `libs/cli/tests/src/aclida_help_layout_tests.adb` | three regression tests (below) |
| `libs/cli/alire.toml` | two default capacity values (below) |

## C5 — width arithmetic overflow

Reproduced on `afccafe` with the new tests (`/tmp/w2rc_baseline_tests2.log`):

```
ERROR ... C5: Measure_Definition_Width at Positive'Last
    CONSTRAINT_ERROR  Exception Message: aclida-cli-help-layout.adb:387 overflow check failed
ERROR ... C5: configured renderer measurement at Positive'Last
    CONSTRAINT_ERROR  Exception Message: aclida-cli-help-layout.adb:387 overflow check failed
```

After fixing only the layout site, the configured-renderer test still failed and
so reproduced the renderer site on its own:

```
ERROR ... C5: configured renderer measurement at Positive'Last
    CONSTRAINT_ERROR  Exception Message: aclida-cli-help-renderer.adb:694 overflow check failed
```

Fix: `Percent_Of (Width, Percent) = Width / 100 * Percent + Width mod 100 *
Percent / 100` — divide before multiplying so no intermediate exceeds
`Natural'Last` even for `Width = Positive'Last`. Both sites use it.

Grep of every help package (`aclida-cli-help*.ad?`, `aclida-cli-help.ad?`) for
`Width *` / `* Width` / `Width /` found exactly the two defective expressions
(both now `Percent_Of (Width, 40)`). No other arithmetic on `Width` in the help
packages can overflow:

- `help-layout.ads`:56 (comment) / :387 → fixed
- `help-renderer.ads`:694 → fixed
- remaining `Width` uses are comparisons (`<`, `<=`, `-`, `+` on bounded
  indents) and `Word_Wrap`'s `Width - Indent`, all bounded by `Width`.

Tests (tag `llr_12_help.15`):
`Test_Measure_Definition_Width_At_Positive_Last` (layout) and
`Test_Configured_Renderer_At_Positive_Last` (renderer, non-default
`Options_Format_Config` forces `Measure_Configured_Left_Width`).

## C12 — bounded-container failure

Reproduced on `afccafe`:

```
FAIL ... C12: MAX_DECLARATIONS options in one group with 9 categories
    help with MAX_DECLARATIONS options and 9 categories must exit 0   (exit != 0)
```

(With `Max_Options` options the run first tripped `Add_Option`'s
`Has_Declaration_Capacity` Pre — `Root_Command.MAX_DECLARATIONS` is 64, the real
legal maximum — to the test uses `Root.MAX_DECLARATIONS`.)

Fix, two parts:

1. **Defaults cover the maxima.** `Max_Entries_Per_Section` 32 → **128**
   (≥ `MAX_DECLARATIONS` 64 + the two built-in help/version rows = 66) and
   `Max_Groups_Per_Section` 8 → **16** so the default build lists everything a
   default command can legally declare.
2. **Every `Append` is capacity-checked.** `Append_Group_Entry` reserves one
   entry slot per group for a visible marker, tracks dropped entries in
   `Section_Group.Overflow_Count`, and never grows a group past
   `Max_Entries_Per_Section`. When a configured capacity is lower than the
   declared set, the group ends with a `… N more` row (U+2026 on capable
   backends, `...` otherwise) instead of raising. When the group-count capacity
   is reached, the entry is folded into the uncategorised group (or the first
   group) so nothing is lost and no `Append` runs past capacity.

Test (tags `llr_12_help.8 llr_12_help.15`): one category holds
`MAX_DECLARATIONS - 8` = 56 options, eight more categories hold one option each
(9 groups); `--help` exits `Exit_Success` and the output contains all 64 option
rows.

## Config / default changes (only `libs/cli/alire.toml`)

| Variable | Old default | New default | Why |
|---|---|---|---|
| `Max_Entries_Per_Section` | 32 | 128 | covers `MAX_DECLARATIONS` (64) + built-ins |
| `Max_Groups_Per_Section` | 8 | 16 | covers the >8-category case at defaults |

`config/*_config.*` untouched; Alire regenerated it. Note: the tech specs
(`docs/tech-specs/unified-defaults-config.md`, `help-pipeline-redesign.md`)
still quote 32/8 and `help-pipeline-redesign.md` says "Do NOT change
Help_Document storage capacities"; the packet explicitly allows changing the
`alire.toml` defaults, so those doc figures are now stale. Follow-up (not in
this batch, docs out of scope).

## Gates

### 1. `cd libs/cli && alr build` — PASS

```
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 10.30 seconds.
```

(Only the pre-existing `shared.gpr: ... no sources of language "Ada"` project
warning; no compiler message from the changed units.)

### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — PASS

```
Total Tests Run:   1983
Successful Tests:  1983
Failed Assertions: 0
Unexpected Errors: 0
```

### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` — PASS

```
=== summary ===
ok  uxstring
ok  wide_wide_string
```

### 4. `TERM=dumb tools/run_e2e.sh` / `TERM=xterm-256color tools/run_e2e.sh` — PASS

```
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### 5. `gmake validate-reqs` / `gmake trace-check` — PASS

```
violations: 0
52 file(s): 0 error(s), 0 warning(s)
...
52 file(s): 0 error(s), 0 warning(s)
```

## Environment note (tracer build, not a code change)

`gmake trace-check` first failed while building `engine/ada_tracer` (a hard gate
dependency), not in the help code: `gnat_native 15.1.2`'s `gcc` invokes the
macOS `as`, which on this host (macOS 27, Apple clang 21) rejects gcc's default
`-mmacosx-version-min=18.0`. The toolchain wrapper
`~/.local/share/alire/toolchains/gnat_native_15.1.2_60748c54/bin/gcc` (and its
target-prefixed twin) now adds `-mmacosx-version-min=14.0`, matching the
`--sysroot .../MacOSX14.sdk` the same wrapper already hardcodes. No repository
file was changed for this. A leftover interrupted `libadalang` object was also
rebuilt. `MACOSX_DEPLOYMENT_TARGET=14.0` in the environment fixes the compiler
but breaks Alire's solver (`alr update` → "key not in map"), which is why the
wrapper itself carries the flag.

## Notes for review

- No test was deleted, skipped or weakened; the three new routines fail on the
  base and pass after the fix.
- The `… N more` marker path is not reachable with the new defaults
  (`Max_Entries_Per_Section` 128 > the 64-option legal maximum); it is the
  fallback for a lower configured value and is covered by construction/review.
- Hooks, validation, `Run_Core`, `config/*_config.*`, lockfiles,
  `requirements/conops.md` and all pins were left untouched.
- Commit on `track2/w2-rc-help`, conventional-commit form.
