# W4-RC report — C4 `-gnatwe` everywhere (A61)

Branch `track2/w4-rc`, base `0a66e1f`. Cluster C4 (Terra F4 + Opus F8),
human decision A61: "`-gnatwe` everywhere; the test crates disable only
`-gnatyc` (keeps the `--@covers` form and the tracer)."

Owned files: `libs/*/tests/*.gpr`, `libs/*/examples/**/*.gpr`, and the minimal
source edits in tests/examples needed to clear the warnings.

## 1. Switch changes

38 project files gained `-gnatwe`:

- **Config-based test crates** (`libs/{aclida_terminal,cli,layout,reflow,style}/tests/*.gpr`):
  the appended switch tuple became `("-gnatyM120", "-gnat2022", [\"-gnata\",] "-gnatwe", "-gnaty-c")`
  (both the debug and the coverage branch). The Alire-generated
  `Ada_Compiler_Switches` set still supplies every other style check; `-gnaty-c`
  is appended *after* the generated `-gnatyc` so it disables only the
  comment-form check and nothing else.
- **Explicit-switch test crates** (`libs/common/tests`, `libs/docgen/tests`):
  `-gnatwe` added to their hand-written switch list (they never enabled
  `-gnatyc`, so no `-gnaty-c` was needed).
- **All 31 example crates** (`libs/cli/examples/**`, `libs/reflow/examples/**`,
  `libs/style/examples/**`): `-gnatwe` added to `package Compiler`.

No other compiler warning/style switch was disabled anywhere.

## 2. Warning counts (compiler + style messages, third-party `shared.gpr`
excluded)

| crate | before | after |
|---|---:|---:|
| libs/aclida_terminal/tests | 2 | 0 |
| libs/cli/tests | 2832 | 0 |
| libs/common/tests | 29 | 0 |
| libs/docgen/tests | 220 | 0 |
| libs/layout/tests | 0 | 0 |
| libs/reflow/tests | 87 | 0 |
| libs/style/tests | 194 | 0 |
| **test crates total** | **3364** | **0** |

Examples (before → after):

| crate | before | | crate | before |
|---|---:|---|---|---:|
| package_manager_app | 23 | | prerequisites | 1 |
| telemetry_hook | 12 | | showcase_app | 4 |
| subcommands_app | 10 | | ansi_and_width | 2 |
| constrained_strings_demo | 4 | | basic_fluent | 2 |
| git_like_app | 3 | | colors_and_downsampling | 1 |
| hook_points | 3 | | advanced_parsing | 1 |
| help_demo | 1 | | env_vars | 1 |
| (all other 17 examples) | 0 | | **total** | **68** |

After the fix every example builds with zero messages as well.

The CLI total breaks down as 606 compiler warnings + 2 227 style lines before;
after the switch change and the source fixes: 0 in the standard build, and 0 in
each of the five anystrings backends.

## 3. Source change catalogue (125 `.adb`/`.ads` files)

Grouped by defect; each fix keeps every other gate green.

- **`-gnatyc` `--@covers` comments** — handled entirely by `-gnaty-c`; no source
  edit. (2 154 + 87 + 182 lines in cli/reflow/style.)
- **`-gnatwy` long comment lines exposed once `-gnatyc` stopped masking them**
  — 221 `--@covers`/comment lines wrapped, id lists split across several
  `--@covers` lines (the tracer merges tags in one comment block) and prose
  continuations re-emitted as `--  …`.
- **`-gnatw_a` anonymous access allocators (281)** — `Result.Add_Test (new X)`
  qualified as `AUnit.Test_Cases.Test_Case_Access'(new X)` (272 calls); record
  components in `package_manager_handlers` and `subcommands_app_handlers` given
  named access types; the three executable-probe arrays in
  `aclida_completion_tests` given a named `access constant String` component
  type.
- **`-gnatwj` obsolescent array aggregates (67)** — every flagged
  `( … )` aggregate rewritten to `[ … ]` (balanced-paren scan).
- **`-gnatyO` missing `overriding` (66)** — `overriding` inserted on the
  flagged `Name` / `Register_Tests` bodies.
- **`-gnatwk` "could be declared constant" (217)** — `constant` inserted; two
  intentional cases (`Astral_Cp` in `aclida_command_serialization*_tests`) are
  *kept non-static* for backend portability and covered by a commented, scoped
  `pragma Warnings (Off/On, "-gnatwk")`.
- **`-gnatwc` static conditions (177)** — compile-time constant pins rewritten
  as `pragma Compile_Time_Error (not (cond), "msg")` (same guard, no runtime
  tautology). Range-tautologies on genuinely non-static values were dropped
  (`Root.Get_Command_Id`, `Resolved_Terminal_Width`, `Remaining_Args`), and the
  three wide-character branches
  (`Character_Type'Pos (Character_Type'Last) >= 16#1F600#`) are backend-specific
  static conditions, so they carry a commented, scoped
  `pragma Warnings (Off/On, "-gnatwc")`.
- **`-gnatwu` / `-gnatwr` (100)** — dead `with`/`use` clauses, renamed packages
  and unused helpers removed (`Create_Test_Registry`, `Find_Section`, `Contains`,
  `Free_List`, `Free_Groups`, `Exit_Handler`, `Port_Mod`, `Long_Option_Name`,
  `Section`, `Output`, `Find_Section`, `Sec_At`, …); all suppressed-blanket
  `pragma Warnings (Off/On)` in `aclida_unified_defaults_tests` and
  `aclida_occurrence_policy_tests` replaced by `pragma Compile_Time_Error`.
- **`-gnatwb` fixed-point not a multiple of Small (10)** — `for Type'Small use
  …;` added to `Demo_Fixed`, `Currency`, `Duration_Seconds`, `Test_Fixed`,
  `Coarse`.
- **`-gnatwm`, `-gnatwf`, `-gnatwv`, `-gnatyM`** — single cases: an unused
  `Scratch` buffer marked `pragma Unreferenced`, `Middleware_Order` now read by
  a real assertion, an over-eager `pragma Unreferenced` removed, a
  non-static loop guard removed.
- **`-gnatys` "no previous spec" (4)** — spec declarations added for
  `Put_Json_Element`, `Close_Json_Array`, `Expand_First_Slot`, `Wrapped`.
- **Backend-only fixes** (found by the five-backend run) — `ENV_SENS_DEP &
  "_PAIR"` resolved the `&` ambiguity on `vss`/`uxstring` by concatenating as a
  standard `String` and converting; `Set_Authors (…, [1 => Astral])` bracketed
  for the wide backends.

Only the commented, scoped, backend-specific `pragma Warnings` controls remain
(astral indirection ×2, wide-character guards ×3); no blanket suppression is
left in any first-party test or example.

## 4. Gate

| # | gate | result |
|---|------|--------|
| 1 | debug + release `alr build` of every test crate and every example crate | exit 0, **0 compiler/style messages** (see note) |
| 2 | `gmake test` | exit 0, 0 failed assertions, 0 unexpected errors (all 7 suites) |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh` | exit 0 — `ok standard, wide_string, wide_wide_string, vss, uxstring`, 0 messages |
| 4 | `tools/run_e2e.sh --all-backends` | exit 0 — every scenario `ok`/`skip` (paragraph_demo pinned to wide_string) |
| 5 | `gmake format && git diff --exit-code` | clean (formatter idempotent) |
| 6 | `gmake validate-reqs` | exit 0 (only the pre-existing `W-RS3` warning on `llr_1_cmd.17`) |
| 7 | `gmake trace-check` | exit 2 with exactly the expected baseline error `E-TRACE-UNCOVERED llr_20_shell.32` (1 error, 0 warnings) — no new trace gap |

Note: the only remaining build output is third-party and out of first-party
scope — the `termicap` project-load warning `shared.gpr: … no sources of
language "Ada"`, the `uxstrings` dependency warnings when it is first compiled
(never under a first-party project file; do not recur on an incremental build),
and linker `ld: warning: … built for newer 'macOS' version` from the
pre-built sibling libraries. None is a message from a first-party Ada source.

## 5. Commits

```
d4d209b build(test,examples): compile first-party tests and examples with -gnatwe
423cbac fix(tests,examples): clear every warning surfaced by -gnatwe
f947471 fix(cli-tests): keep the test suite warning-free on every anystrings backend
bf6fbb8 fix(cli-tests): replace blanket warning suppressions with compile-time checks
```

`git diff --stat 0a66e1f..HEAD`: 163 files, 1 437 insertions, 1 175 deletions.
