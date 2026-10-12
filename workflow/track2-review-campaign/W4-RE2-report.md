# W4-RE2 report — C13 … C20 examples, honesty and cleanup (A62)

Branch `track2/w4-re2`, base `e777999` (W4-RC). Cluster set C13–C20
(human decision A62). Toolchain: Alire only. Commit for the work:
`2c744bf` (this report is a follow-up commit on the same branch).

Owned files: `libs/cli/examples/**` named in C13–C20, the four
`libs/style/examples/**` test dirs, `libs/reflow/examples/paragraph_demo`,
and the two example indexes. The README "Handler Pattern" section is left
to W4-RE1 (still shows `Is_Set` there); `telemetry_hooks.adb` is left to
W4-RE1 so its `Is_Set` → value change merges cleanly.

## C13 — help_demo golden asserts scenarios 2 / 3 / 5

**Change.** `help_demo_scenarios.adb`:

- Scenario 3 now hides two sections that actually render (`Section_Options`,
  `Section_Epilogue`), prints a `--- Hidden rendering … ---` block, shows
  `Section_Epilogue` again, re-renders and prints `--- After Show_Section
  (Epilogue) ---`. The "restored" line is now backed by a real render.
- Scenario 4 re-renders after `Clear_Section_Renderer`, so the "default
  rendering restored" marker is backed too.
- The banner/header now say `Hide Sections (Options, Epilogue)` (See_Also and
  Inherited_Options have no help filler in the builder, so hiding them was
  vacuous).

`tests/help_demo.md` asserts, in windowed blocks:

- Scenario 2: `Usage:` precedes the long description (ORDER_OK) — the default
  order puts Description first, so an ignored `Set_Section_Order` fails.
- Scenario 3: the hidden block has neither `Options:` nor the epilogue URL;
  the block after `Show_Section` has the epilogue again.
- Scenario 5: the `Output` category line precedes `Connection` (PRIORITY_OK) —
  the default order puts Connection first.
- Scenario 4: the block after the clear marker has no box line and does show
  the plain description.

**Proof (negative run).** With `Set_Section_Order` reverted to Description
before Usage and `Hide_Section` reverted to the invisible See_Also /
Inherited_Options:

```
FAIL  standard  libs/cli/examples/help_demo/tests
  NOK Then the output contains `ORDER_OK`  -> Output: ORDER_BAD
  NOK Then the output contains `OPTIONS_ABSENT` -> Output: OPTIONS_PRESENT
  NOK Then the output contains `EPILOGUE_ABSENT` -> Output: EPILOGUE_PRESENT
```

Restored: `ok standard libs/cli/examples/help_demo/tests`.

## C14 — help_styles_demo shows a per-root palette changing the rendered help

**Change.** `help_styles_demo_main.adb`:

- Section 2 wraps the rendered help in `--- begin/end styled help ---`.
- Section 3 adds a flag to the plain root and renders its help inside
  `--- begin/end plain help ---` (the old `Set_Help_Styles (Plain)` call was
  dead — no help was generated).

`tests/help_styles_demo.md`:

- Under `FORCE_COLOR=1`, the styled-help block contains
  ``^[[1;96mOptions:^[[0m`` (Bright_Cyan + Bold section header).
- Under `FORCE_COLOR=1`, the plain-help block holds no escape sequence
  (NO_ESCAPE via `grep -q -F '^[['`).

**Proof (negative run).** Reverting the custom `Section_Header` to the default
style and giving the plain palette a Bright_Cyan header:

```
FAIL  standard  libs/cli/examples/help_styles_demo/tests
  NOK Then the output contains `^[[1;96mOptions:^[[0m` -> block shows plain `Options:`
  NOK Then the output contains `NO_ESCAPE`              -> Output: HAS_ESCAPE
```

Restored: `ok standard`.

## C15 — the four unbuilt aclida_style examples are now gated

**Change.** Added minimal bbt goldens (no source change):

- `libs/style/examples/basic_fluent/tests/basic_fluent.md`
- `libs/style/examples/ansi_and_width/tests/ansi_and_width.md`
- `libs/style/examples/colors_and_downsampling/tests/colors_and_downsampling.md`
- `libs/style/examples/adaptive_and_profile/tests/adaptive_and_profile.md`

`tools/run_e2e.sh` already builds every `libs/*/examples/*/tests` directory, so
the four crates are now compiled and run on all five backends. The goldens
assert deterministic output only (self-contained capability snapshots); the
adaptive demo asserts the pinned Dark profile and the section headers, never
the host-dependent adaptive colour.

## C16 — examples README / AGENTS current

**Change.**

- `libs/cli/examples/README.md`: the stale 11-entry overview (with the 5 → 15
  numbering jump) is replaced by a 25-row table (directory, executable,
  demonstrates); the removed `Get_Option_Or` mention and the `### Subcommand
  Options (Old API)` (`Par.Def_Flag` / `Par.Def_Option`) section are deleted.
  The Handler Pattern section is untouched (W4-RE1).
- `libs/cli/examples/AGENTS.md`: count corrected to 25 and the table lists all
  25 examples; the HOW TO ADD step notes the aggregate list is a 25-entry gate.
- `libs/cli/examples/env_mapping/README.md`: the stale `Get_Option_Or` friction
  note is dropped and the remaining notes renumbered.

Verified: `grep -rn 'Get_Option_Or|Def_Flag|Def_Option|Old API'` over the
example indexes returns nothing (the only remaining hits are source comments
that explicitly say the old API was removed).

## C17 — telemetry_hook honest header, dead content removed

**Change.**

- `telemetry_hook_example.adb`: drops the false
  `* Options (level-aware) - Get_Option, Get_Local_Option, Get_Root_Option`
  header line and points option/flag reads at the captured handles
  (ADR-0015).
- `telemetry_config.ads`: removes the four unreferenced constants
  (`Default_Endpoint`, `Default_Timeout_Ms`, `Default_Sample_Rate_Percent`,
  `Default_Max_Batch_Size`); the event names and `Default_Console_Output`
  stay.
- `telemetry_handlers.adb`: `Handle_Deploy` comments now describe what the
  body does (store the computed result in metadata; the hooks read the
  captured handles), and the `FUNC-VCAR-XXX` placeholder is gone.

`telemetry_hooks.adb` is deliberately not touched (W4-RE1 owns its
`Is_Set` reads); the placeholder comment there is left to W4-RE1.

## C18 — unreachable "missing argument" branches removed

**Change.** `package_manager_handlers.adb`: the four
`if not Strings.Has_Value (...)` guards for the Required_Single_Arity
arguments (`Install_Package_Arg`, `Remove_Package_Arg`, `Search_Query_Arg`,
`Info_Package_Arg`) are deleted; the framework rejects a missing required
argument before the handler runs (the existing golden
`package_manager_app.md` already pins that framework diagnostic). The three
handlers that no longer reference `Context` carry `pragma Unreferenced`
(`Handle_Info` still uses it for the not-found path).

## C19 — command-shortcuts checks the Result of both `SC.Add`

**Change.** `command_shortcuts.adb`: after each `SC.Add` (for `radd` and
`st`) the code checks `SC.Is_Failure (Add_Result)`, prints on `Standard_Error`
and returns `Failure`, mirroring the provider-registration check just below.
Previously the second call overwrote the first result and neither was read.

## C20 — three items

1. **Aggregate project.** `aclida_cli_examples.gpr` now lists all 25 example
   projects (added `hook_points/hook_points_example.gpr`,
   `telemetry_hook/telemetry_hook_example.gpr`,
   `prerequisites/prerequisites_example.gpr`, `showcase_app/showcase_app.gpr`).
   Verified mechanically: the 25 `Project_Files` entries equal the 25
   `libs/cli/examples/*/*.gpr` example projects.
2. **paragraph_demo backend pin.** The `wide_string` pin is necessary (not
   removed): the only reflow golden asserts the default U+2026 ellipsis, and
   `Default_Ellipsis` falls back to `"..."` on a backend that cannot decode
   the UTF-8 bytes, so the golden would fail on `standard`. The manifest now
   carries a comment saying exactly that.
3. **defaults_demo rendered Help_Layout.** A new scenario asserts the rendered
   help line `    -v, --[no-]verbose   Enable verbose output` (4-column indent,
   3-column gap). The old golden only checked the `Get_Help_Layout` getter.

**Proof (negative run, C20-defaults).** With `Layout` reverted to the
framework default `Indent => 2, Column_Gap => 2`:

```
FAIL  standard  libs/cli/examples/defaults_demo/tests
  NOK Then the output contains `    -v, --[no-]verbose   Enable verbose output`
```

Restored: `ok standard`.

## Negative runs (rule 2)

| cluster | reverting | gate result |
|---|---|---|
| C13 | section order + hidden sections | FAIL: ORDER_BAD, OPTIONS_PRESENT, EPILOGUE_PRESENT |
| C14 | custom palette + plain palette | FAIL: missing `^[[1;96mOptions:`, HAS_ESCAPE |
| C20-defaults | `Help_Layout` → default | FAIL: missing 4-space indented help line |

All three restored immediately and re-run green. C15 adds goldens over
deterministic output; their failure mode is the golden itself (no separate
revert needed). C18/C19 are behaviour-preserving (the existing goldens
continue to pass, which is the proof the framework already handles the case).

## Gate (verbatim counts)

1. **Builds** — `rm -rf obj bin && alr build` (dev) and
   `ACLIDA_BUILD_MODE=release alr build` for every touched crate
   (help_demo, help_styles_demo, telemetry_hook, package_manager_app,
   command-shortcuts, defaults_demo; the four style examples; paragraph_demo +
   libs/cli): **zero compiler/style messages** from first-party sources
   (third-party `shared.gpr` project-load warning excluded, as in W4-RC).
2. **`gmake test`** — exit 0. cli 2163, docgen 311, style 182, reflow 87,
   common 90, aclida_terminal 28; **Failed Assertions 0, Unexpected Errors 0**.
3. **`libs/cli/tests/scripts/run-all-backends.sh`** — exit 0, all five:
   `ok standard`, `ok wide_string`, `ok wide_wide_string`, `ok vss`,
   `ok uxstring`, each `2163 tests passed`.
4. **`tools/run_e2e.sh --all-backends`**
   - `TERM=dumb` — exit 0; 156 `ok`, 0 `FAIL`, 4 expected skips
     (paragraph_demo pinned to wide_string).
   - `TERM=xterm-256color` — exit 0; 156 `ok`, 0 `FAIL`, 4 expected skips.
   (Per backend, one run: standard 31, wide_string 32, wide_wide_string 31,
   vss 31, uxstring 31; wide_string gains paragraph_demo.)
5. **`gmake format && git diff --exit-code`** — clean (exit 0).
6. **`gmake validate-reqs`** — exit 0; 57 files 0 errors, 1 pre-existing
   warning (`llr_1_cmd.17` W-RS3).
7. **`gmake trace-check`** — exit 2 with exactly the expected baseline
   `E-TRACE-UNCOVERED llr_20_shell.32` (52 files: 1 error, 0 warnings).

## Coordination note

During the first `TERM=xterm-256color` e2e attempt a concurrent worker
(W4-RE1) was building the shared sibling `/Users/heziode/workspaces/Ada/
functional`, which raced on `functional/obj/release` (`ar: p__functional_0.o:
No such file or directory`); the visible gprbuild `-P` path belonged to that
worker's worktree. Re-running the same gate once the sibling build was idle
passed (exit 0, 156 ok). No first-party file or pin references another
worktree.
