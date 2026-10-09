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

---

## W2-RC2

Follow-up to W2-RC for the two P1 findings on its new overflow fallback
(Q10 / A8, packet `W2-RC2-packet.md`). Branch `track2/w2-rc-help`, base
`f3b9633` (W2-RC). Worker: codeur-pi. One attempt; tests written first and
shown red on the unmodified code, then fixed.

- RRC-F1 `aclida-cli-help-builder.adb` — **fixed**
- RRC-F2 `aclida-cli-help-builder.adb` — **fixed**
- Goal: when the group list is full, no option is displayed under another
  category's title, and the overflow marker is translatable.

### Files changed

| File | Change |
|---|---|
| `libs/cli/src/aclida-cli-help-builder.adb` | `Max_Real_Groups` reservation, `Overflow_Group_Title` (ctxt `help`), translated `Overflow_Marker`, overflow-group routing in `Append_Group_Entry` |
| `libs/cli/tests/src/aclida_help_layout_tests.adb` | three RRC-F1/F2 regression tests + helpers |
| `libs/cli/po/aclida_cli.pot` | regenerated (`regen_pot.sh --no-build`, prebuilt extractor) |

### RRC-F1 — explicit overflow group

`Append_Group_Entry` no longer folds a new category into the uncategorised
group or group 1. The last group slot is reserved: category groups get
`Max_Real_Groups = Max_Groups_Per_Section - 1` slots and every further
new-category entry is routed to an explicit overflow group whose title comes
from `I18n_Calls.Tr (To_String_Type ("Other options"), "help")`, created
once. An entry is never appended to a group of another category. With
`Max_Groups_Per_Section = 1` there is no spare slot: the single group is the
only category while exactly one exists, and is retitled to the overflow group
when a second category arrives (rule stated in the code comment). The
no-overflow path is unchanged (identical goldens).

### RRC-F2 — translated marker

`Overflow_Marker` now composes `Variadic_Ellipsis & " " & Tr_Template
(Msgid => "{0} more", Ctxt => "help", Params => [count], Default => count &
" more")`. The ellipsis keeps its existing capability-aware handling
(U+2026, three dots otherwise); the count travels as the template parameter.
The no-callback `Default` is byte-identical to the previous marker.

### POT / lint

`tools/i18n_extract/scripts/regen_pot.sh --no-build` (extractor binary
copied from the main checkout into the gitignored `tools/i18n_extract/bin/`)
emitted **211 framework entries, 44 application-catalogue sites** and wrote
`libs/cli/po/aclida_cli.pot`. The two new rows are present:

```
#: src/aclida-cli-help-builder.adb:116
msgctxt "help"
msgid "Other options"

#: src/aclida-cli-help-builder.adb:129
msgctxt "help"
msgid "{0} more"
```

The regenerated file also absorbs pre-existing line-reference drift across
`aclida-cli-help.adb`, `aclida-cli-commands-root_command.adb` and the
`aclida-cli-help-builder.adb` call sites (the committed base was stale; same
situation recorded by W2-RE). `tools/lint_messages.sh` exits 0 with the one
pre-existing SimpleEnglish warning (`'only one of the options {0} may be
given': banned_modal: may`).

### Tests first (red on `f3b9633`, unmodified body)

Three routines added to `libs/cli/tests/src/aclida_help_layout_tests.adb`,
tagged `--@covers llr_12_help.8 llr_12_help.15`:

- `Test_Overflow_Group_Holds_New_Categories` — 18 option categories
  (`Max_Groups_Per_Section` is 16): the first 15 keep their own group title,
  the 16th–18th are under `"Other options"`, and no overflow option sits under
  another category's title.
- `Test_Overflow_Group_Title_Translated` — a recording test translation
  function; the overflow group title is the returned `T(Other options)` and
  the `"Other options"` msgid is requested in context `"help"`.
- `Test_Overflow_Marker_Translated` — 129 environment variables in one group
  (capacity 128, two dropped): the marker entry is the translated
  `T(2 more)`, the `"{0} more"` msgid is requested in context `"help"`, and
  the dropped count travels as its parameter.

Baseline run of the rebuilt suite on the unmodified builder
(`/tmp/w2rc2_baseline.log`):

```
FAIL Help layout: ... : RRC-F1: a new category beyond the group capacity goes to the overflow group
    new category 16 goes to the explicit overflow group: expected
[Other options]
got
FAIL Help layout: ... : RRC-F2: the overflow group title is translated
    the overflow group title is the host translation: expected
[T(Other options)]
got
FAIL Help layout: ... : RRC-F2: the overflow marker is translated
    the rendered overflow marker must be the host translation of the count
    at aclida_help_layout_tests.adb:817

Total Tests Run:   1986
Successful Tests:  1983
Failed Assertions: 3
Unexpected Errors: 0
```

The three routines pass after the fix; no test was deleted, skipped or
weakened.

### GATE 1 — `cd libs/cli && alr build`

`Success: Build finished successfully in 6.26 seconds.` Zero compiler
messages; only the pre-existing `shared.gpr: ... no sources of language
"Ada"` project warning.

### GATE 2 — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Total Tests Run:   1986
Successful Tests:  1986
Failed Assertions: 0
Unexpected Errors: 0
```

### GATE 3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Total Tests Run:   1986
Successful Tests:  1986
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1986 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

### GATE 4 — `TERM=dumb tools/run_e2e.sh` / `TERM=xterm-256color tools/run_e2e.sh`

Both exit 0; full suite, e.g.:

```
ok    standard          libs/cli/examples/showcase_app/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

(One first `TERM=dumb` invocation aborted on a transient `alr` failure
building `libs/cli/examples/env_vars` — `ERROR: file "alire" not found`;
a direct `alr build` and the immediate re-run both succeeded, so it is an
environment flake, not a code regression.)

### GATE 5 — `tools/lint_messages.sh`; `gmake validate-reqs`; `gmake trace-check`

```
warning: [error] 'only one of the options {0} may be given': banned_modal: may
1 SimpleEnglish warning(s) in .../libs/cli/po/aclida_cli.pot

violations: 0
52 file(s): 0 error(s), 0 warning(s)   (validate-reqs)

obj/analysis/test_inventory.json: 122 packages, 2538 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)   (trace-check)
```

### DO NOT compliance

- Normal help output is untouched on the no-overflow path (all existing
  tests and both e2e runs unchanged).
- The C5 `Percent_Of` fix and T1 / T2 / N4 / T7 are untouched.
- No merge/rebase/push; `main`, `config/*_config.*`, lockfiles and every
  pin are untouched; nothing outside the repository was modified.
- No `pragma Assume`, suppressed checks, `Warnings (Off)`, masking handlers
  or `Ada.Text_IO`.
- No test deleted, skipped or weakened; the three new routines were shown
  red on the unmodified body first.

---

## W2-RC3

Remediation packet W2-RC3 for Q13 / A13 (RRC2-F1). Branch `track2/w2-rc-help`,
base `557807e` (W2-RC2). Worker: codeur-pi. One attempt; tests written first
and shown red on the unmodified builder, then fixed.

- RRC2-F1 `aclida-cli-help.ads` / `aclida-cli-help-builder.adb` — **fixed**
- Goal: the help overflow group carries a non-display identity and is looked
  up by it, never by its (translated) title, so an application category whose
  title equals the overflow title stays a normal category.

### Files changed

| File | Change |
|---|---|
| `libs/cli/src/aclida-cli-help.ads` | `Section_Group.Is_Overflow : Boolean := False` |
| `libs/cli/src/aclida-cli-help-builder.adb` | `Find_Group_Index` skips overflow groups; new `Find_Overflow_Group` by flag; overflow routing and the two overflow-group creations set `Is_Overflow` |
| `libs/cli/tests/src/aclida_help_layout_tests.adb` | two Q13 regression tests + `Group_Containing` / `Group_Contains_Token` helpers + `Collision_Spy` |

### RRC2-F1 — flag identity, not title

`Append_Group_Entry`'s new-category lookup (`Find_Group_Index`) now ignores
groups whose `Is_Overflow` is set, and the overflow slot is found with
`Find_Overflow_Group` (first group whose flag is set), never via
`Find_Group_Index (Groups, Overflow_Title)`. `Is_Overflow` is set only when
the overflow group is created (both the ordinary branch and the
`Max_Groups_Per_Section = 1` retitle branch); every application category is
created with the default `False`. An incoming category titled "Other options"
therefore either joins the real category of that title or opens a new normal
group, while the overflow group and the application category can share a
title without being confused. Normal (non-overflow) output is unchanged.

### Tests first (red on `557807e`, unmodified body)

Two routines added to `libs/cli/tests/src/aclida_help_layout_tests.adb`,
tagged `--@covers llr_12_help.8 llr_12_help.15`. Both use eighteen categories
(overflow at the default `Max_Groups_Per_Section = 16`, fifteen real slots),
identify groups by content (never by title), and assert:

- `Test_Overflow_App_Category_Named_Overflow_Title` — the first application
  category is literally titled `"Other options"`. The category containing
  `--cat1` must hold exactly its own entry, must not contain `--cat16`, and
  the overflowing entries (`--cat16`..`--cat18`) must sit in another group
  under the overflow title that does not contain `--cat1`.
- `Test_Overflow_Category_Translated_To_Overflow_Title` — `"Weird"` is
  translated (ctxt `app-text`) to `"Other options"` by a recording-hook-free
  translation seam; the same assertions hold for the translated category.

Baseline run of the rebuilt suite on the unmodified library
(`/tmp/w2rc3_baseline.log`):

```
FAIL Help layout: ... : Q13: an application category titled 'Other options' keeps its own entries
    the application category titled 'Other options' must hold only its own entry, got 6
    at aclida_help_layout_tests.adb:925
FAIL Help layout: ... : Q13: an application category translated to the overflow title keeps its own entries
    the translated application category must hold only its own entry, got 6
    at aclida_help_layout_tests.adb:982

Total Tests Run:   1988
Successful Tests:  1986
Failed Assertions: 2
Unexpected Errors: 0
```

(The `6` is the application category collecting the three overflowing
categories plus the built-in help/version rows, exactly the RRC2-F1 defect.)

Both routines pass after the fix; no test was deleted, skipped or weakened.

### GATE 1 — `cd libs/cli && alr build`

```
shared.gpr:3:09: warning: there are no sources of language "Ada" in this project
Success: Build finished successfully in 0.75 seconds.
```

Zero compiler messages from the changed units (only the pre-existing
`shared.gpr` project warning).

### GATE 2 — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Total Tests Run:   1988
Successful Tests:  1988
Failed Assertions: 0
Unexpected Errors: 0
```

### GATE 3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
ok: backend wide_wide_string — 1988 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

The runner restored `libs/cli/alire.toml` and `libs/cli/tests/alire.toml`
(`git status` shows only the three source/test files).

### GATE 4 — `TERM=dumb tools/run_e2e.sh`

Exit 0, all scenarios green, e.g.:

```
ok    standard          libs/cli/examples/showcase_app/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

### GATE 5 — `gmake validate-reqs`; `gmake trace-check`

```
violations: 0
52 file(s): 0 error(s), 0 warning(s)   (validate-reqs trace)
52 file(s): 0 error(s), 0 warning(s)   (trace-check)
```

`trace-check` rebuilt the inventories: `test_inventory.json: 122 packages,
2540 checks` (2538 + the two new routines), `code_inventory.json: 107
packages, 0 checks`.

### DO NOT compliance

- Normal help output is untouched on the no-overflow path; every existing
  help test and both e2e suites are unchanged.
- The C5 `Percent_Of` fix, the W2-RC2 translated overflow group/marker, and
  T1 / T2 / N4 / T7 are untouched.
- No merge/rebase/push; `main`, `config/*_config.*`, lockfiles and every pin
  are untouched; nothing outside the repository was modified.
- No `pragma Assume`, suppressed checks, `Warnings (Off)`, masking handlers
  or `Ada.Text_IO`.
- No test deleted, skipped or weakened; the two new routines were shown red
  on the unmodified body first.

---

## W2-RH

Remediation packet W2-RH (A7 / Q16 / A16), branch `track2/w2-rc-help`, base
`74bda9f` (W2-RC3) + the packet commit `0f6c499`. Worker: codeur-pi, fresh
context, ONE attempt. Tests first for T1/T2 (red on the unmodified body),
then fixed; the A16 tests pin the W2-RC3 behavior (green on `74bda9f`).

- T1 (sol:F8) `aclida-cli-help-renderer.adb`, `aclida-cli-help-layout.adb` — **fixed**
- T2 (sol:F9) `aclida-cli-help-builder.adb` — **fixed**
- N4 (opus:F22) source comments / tech specs / requirement — **text corrected**
- T7 (opus:F13) `aclida-cli-help.ads` header — **made truthful**
- N2 (opus:F20) `aclida-cli-help-builder.ads` comment — **corrected**
- A16 (Q16 / A16) `aclida_help_layout_tests.adb` — **boundary tests added**

### Commits

| Commit | Item |
|---|---|
| `948dfca` | `fix(help): display-width detailed labels and short-only value placeholders (T1/T2)` |
| `596aa3e` | `docs(help): align group order, legacy surface and builder contract text (N4/T7/N2)` |
| `de34314` | `test(help): pin the overflow-group boundary policy (A16)` |

### T1 — detailed allowed-value labels measured by display width

`Render_Detailed_Block` (`help-renderer.adb`) and `Render_Allowed_Detailed`
(`help-layout.adb`) measured the label gutter and the per-label padding with
`Length` (bytes on `standard`/`uxstring`, code units on `wide_*`).  Both now
use `Aclida.Style.Visible_Width` for the gutter (`Lbl_Len` in the measuring
loop) and for the per-label pad.  No other change.

Tests (`aclida_help_layout_tests.adb`, tag `llr_12_help.15`):

- `Test_Detailed_Allowed_Layout_Wide_Labels` — builds a `Definition_Entry`
  with an `Annot_Allowed_Values_Detailed` annotation whose labels are `a`,
  U+754C (CJK, width 2) and `e`+U+0301 (combining, width 1), renders it with
  `Help.Layout.Render_Definition_List` and asserts the three descriptions
  start at the same display column.
- `Test_Detailed_Allowed_Renderer_Wide_Labels` — the same three labels through
  the high-level help path (constrained-enum descriptions +
  `Generate_Help`), asserting the same alignment.

Red on `74bda9f` (`/tmp/w2rh_base` run before the fix):

```
FAIL Help layout: ... : T1: layout detailed allowed labels align with wide/combining Unicode
    layout detailed block: wide/combining labels must align with ASCII, got 22/ 21/ 20
FAIL Help layout: ... : T1: renderer detailed allowed labels align with wide/combining Unicode
    renderer detailed block: wide/combining labels must align with ASCII, got 25/ 24/ 23
```

### T2 — short-only value-taking option keeps its placeholder

`Build_Left_Column` (`help-builder.adb`) returned only `-x` for an option with
a short name and no long name.  It now distinguishes a flag (still `-x`) from
a value-taking option, which gets `-x <VALUE>` plus the variadic/repeatable
suffix (`-x <VALUE…>`), matching the optional-value form, the long-name form
and the legacy formatter (`help-formatters.adb`).  Flags are unchanged.

Test (`aclida_help_layout_tests.adb`, tag `llr_12_help.15`):

- `Test_Short_Only_Option_Keeps_Placeholder` — a short-only single-value
  option renders `-x <VALUE>`; a short-only repeatable option renders
  `-y <VALUE…>`.

Red on `74bda9f`:

```
FAIL Help layout: ... : T2: short-only value option keeps its <VALUE> placeholder
    a short-only value option must keep its <VALUE> placeholder: app: Demo
    Usage: app [OPTIONS]
    Options:
    ... (no "-x <VALUE>")
```

### N4 — uncategorised group first (code kept, text corrected)

`Sort_Groups` prepends the uncategorised group (clap-like), so the code is
right and every text that called it "last" was corrected:

| File | Change |
|---|---|
| `libs/cli/src/aclida-cli-help.ads` | `Section_Group` ordering comment: "placed first (clap-like order)" |
| `libs/cli/src/aclida-cli-help-builder.ads` | package Responsibilities: "place the uncategorised group first" |
| `libs/cli/src/aclida-cli-commands-root_command.ads` | category-priority API comment: "always first" |
| `requirements/llr/llr_17_env.yaml` | `llr_17_env.20`: "uncategorised group first" |
| `docs/tech-specs/help-pipeline-redesign.md` | §3.4, §4.2 (Options), §4.3.1, §8.4, §15 row: first |
| `docs/tech-specs/typed-env-vars.md` | group-ordering note: first |
| `docs/requirements/02-functional/cli/env.sdoc` | legacy lineage text: renders first |

Justification: no requirement, golden or test pins "last" — `Sort_Groups`
prepends and the docgen contract (`docs/tech-specs/markdown-doc-generation.md`
§449) already says "uncategorised group first".  The packet default (keep the
code order) is applied.  No behavior change, no golden change.

### T7 — legacy help surface documented truthfully

`aclida-cli-help.ads` no longer claims the legacy types have stub bodies that
`raise Program_Error`.  The package header and the registry `Generate_Help`
block now say it is a live plain-text/terminal/markdown compatibility
renderer retained for `Help.Formatters` and the legacy test suites, with no
production caller (the active path is `Help.Builder` + `Help.Renderer`;
aclida-doc owns man/markdown per ADR-0024/0025), and that deletion is a
post-release decision.  `Get_Arity_Description` / `Format_*` are documented
as live helpers.  No behavior change.

### N2 — `Build_Help_Document` contract comment corrected

The comment promised a `Pre` on `Command_Id` that is not declared.  It now
states the real contract: `Root_Cmd` must be a valid root and `Command_Id` a
registered command (guaranteed by the production caller
`Root_Command.Generate_Help`), and explains why no `Pre` aspect is declared —
the spec sees only `Root_Command`'s limited view, which cannot name
`Is_Registered_Command`.  Correcting the comment was chosen over declaring
the precondition because the promised predicate is not expressible in the
current (limited-view, SPARK `On`) spec without widening the dependency.

### A16 — overflow-group boundary tests

Two routines added (`aclida_help_layout_tests.adb`, tags
`llr_12_help.8 llr_12_help.15`), plus explicit `Is_Overflow` assertions in the
two Q13 routines:

- `Test_Overflow_Late_Literal_Collision` — fill every real category slot and
  force the overflow group to exist, then add a late category literally
  titled `Other options`; assert its entry sits in the overflow group
  (`Is_Overflow`) alongside the earlier overflow entry, never in a fresh
  normal category.
- `Test_Overflow_Late_Translated_Collision` — the same, with `Weird`
  translated to `Other options` through a test translation function.

These pin the policy accepted in A16: once no slot is left, every new
category overflows, whatever its name.  They are green on `74bda9f` (they
exercise only the W2-RC3 `Is_Overflow` routing; T1/T2 do not touch that path).

**Deviation from the packet wording — capacities 1 and 2.**
`Max_Groups_Per_Section` is a compile-time Alire config constant
(`libs/cli/alire.toml` -> generated `config/aclida_cli_config.ads`, default
16), and `config/*_config.*` is on the DO NOT list, so the standard suite
cannot be built at capacities 1 or 2 in the same binary.  The routines are
written over `Help.Max_Groups_Per_Section` (`Real_Group_Slots` mirrors the
builder's `Max_Real_Groups`), so the same code covers capacity 1 (single-group
retitle), capacity 2 (overflow group created at the second category) and the
default 16; the reviewer's late-arrival branch (`Find_Overflow_Group /= 0`) is
the one exercised at 16.  Building at 1/2 would require a config-only variant
build, which the packet forbids.  Flagged as an open point for re-review.

### GATE 1 — `cd libs/cli && alr build` — PASS

`Success: Build finished successfully in 9.49 seconds.`  No compiler warning
or error from the changed units (only the pre-existing
`shared.gpr: ... no sources of language "Ada"` project warning).

### GATE 2 — `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — PASS

```
Total Tests Run:   1993
Successful Tests:  1993
Failed Assertions: 0
Unexpected Errors: 0
```

(1988 on the base + 3 T1/T2 routines + 2 A16 routines.)

### GATE 3 — `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` — PASS

```
Total Tests Run:   1993   (uxstring)
Successful Tests:  1993
Failed Assertions: 0
Unexpected Errors: 0

Total Tests Run:   1993   (wide_wide_string)
Successful Tests:  1993
Failed Assertions: 0
Unexpected Errors: 0

=== summary ===
ok  uxstring
ok  wide_wide_string
```

The runner restored both manifests (`git status` clean afterwards).  T1 is the
string-handling change this step covers.

### GATE 4 — `TERM=dumb tools/run_e2e.sh` — PASS

28/28 scenarios `ok` (also re-run with `TERM=xterm-256color`: 28/28).

```
ok    standard          libs/cli/examples/showcase_app/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

No golden updated: T2 changes the left column only for a short-only
value-taking option, and no e2e scenario/golden declares one; N4 changed no
rendered byte.

### GATE 5 — docgen suite; `gmake validate-reqs`; `gmake trace-check` — PASS

N4 does not touch docgen (`markdown-doc-generation.md` already documents the
uncategorised group first), so no docgen unit suite was run; the docgen e2e
rides in GATE 4.

```
violations: 0                                             (validate-reqs migration)
57 file(s): 0 error(s), 0 warning(s)                      (validate-reqs schema/ears)
52 file(s): 0 error(s), 0 warning(s)                      (validate-reqs CONOPS/HLR/LLR trace)
obj/analysis/test_inventory.json: 122 packages, 2545 checks from 4 inventories   (trace-check)
obj/analysis/code_inventory.json: 107 packages, 0 checks from 6 inventories
52 file(s): 0 error(s), 0 warning(s)                      (trace-check)
```

### DO NOT compliance

- Overflow policy, `Is_Overflow` identity, hooks, validation, execution/Run
  untouched.
- Legacy help surface kept (T7 only corrected its documentation).
- No merge/rebase/push; `main`, `config/*_config.*`, lockfiles and every pin
  untouched; nothing outside the repository was modified.
- No `pragma Assume`, `Annotate ... Assume`, suppressed checks,
  `Warnings (Off)`, masking handlers or `Ada.Text_IO`.
- No test deleted, skipped or weakened; the T1/T2 routines were shown red on
  `74bda9f` before the fix.

## W2-RH2

Remediation packet W2-RH2 (A19), branch `track2/w2-rc-help`, base `a7fd355`
(W2-RH) + the packet commit `b686475`. Worker: codeur-pi, fresh context, ONE
attempt. Tests first for R1/R2 (red on `a7fd355`, then fixed); the R3 tests pin
current behavior through the new seam; R4/R5 text and contract only.

- R1 (sol:F8 incomplete / W2RH-R1) legacy display-width labels — **fixed**
- R2 (sol:F9 incomplete / W2RH-R2) short-only optional suffix — **fixed**
- R3 (A16 / W2RH-R3) overflow-routing seam, limits 1 and 2 — **tested**
- R4 (N2 / W2RH-R4) `not null` root + truthful contract — **fixed**
- R5 (W2RH-R5) `llr_17_env.20` decision citation — **fixed**

### Commits

| Commit | Item |
|---|---|
| `8ca7eeb` | `fix(help): display-width legacy labels and short-only optional suffix (R1/R2)` |
| `9ab2c7c` | `test(help): overflow-routing seam with group limits 1 and 2 (R3)` |
| `1f873ab` | `docs(help): non-null Build_Help_Document root and truthful contract (R4)` |
| `acad5c0` | `docs(req): cite Track 2 A7 in llr_17_env.20 meta.decision (R5)` |

### R1 — every legacy help label gutter uses display width

`Render_Allowed_Block` still measured its allowed-value label gutter and pad
with `Length`; the same byte/code-unit measurement remained in the public
legacy formatters.  All label measurements now use
`Aclida.Style.Visible_Width`:

| File | Measurement fixed |
|---|---|
| `libs/cli/src/aclida-cli-help.adb` | `Render_Allowed_Block` gutter + pad (2x); `Format_Argument` left column; `Format_Option_Or_Flag` and `Format_Flag` `Unstyled_Len`; registry `Generate_Help` option `Col` and subcommand gutter |
| `libs/cli/src/aclida-cli-help-formatters.adb` | `Build_Option_Column` `Plain_Len`; `Build_Subcommands_Section_Buffer` subcommand gutter |

A fresh grep of the help paths leaves `Length` only in emptiness checks
(`Length (X) > 0`) and structural parsing/word-wrap (`Wrap_Text`,
`Parse_Left_Column`, `Style_Placeholder_Token`), not in any label gutter.

Test (`aclida_help_layout_tests.adb`, tag `llr_12_help.15`):

- `Test_Legacy_Allowed_Block_Wide_Labels` — a constrained-enumeration
  argument with labels `a`, U+754C (CJK, width 2) and `e`+U+0301 (combining,
  width 1) is rendered through the public legacy `Help.Format_Argument`; the
  three descriptions must start at the same display column.

Red on `a7fd355` (the current base for these paths, before the fix):

```
FAIL Help layout: ... : R1: legacy Render_Allowed_Block aligns wide/combining labels
    legacy Render_Allowed_Block: wide/combining labels must align with ASCII, got 88/ 87/ 86
    at aclida_help_layout_tests.adb:675
```

### R2 — short-only optional-value option keeps its suffix

`Build_Left_Column`'s optional-value, short-only branch returned the
hard-coded `-x[=<VALUE>]`, dropping the `Suffix_ST` that the long form and
the non-optional short-only form carry.  It now returns
`-x[=<VALUE` & `Suffix_ST` & `>]`, keeping the `VALUE` fallback name
(tech spec Q5).

Test (`aclida_help_layout_tests.adb`, tag `llr_12_help.15`):

- `Test_Short_Only_Optional_Value_Keeps_Placeholder` — a short-only
  optional-value option renders `-x[=<VALUE>]`; a short-only repeatable one
  renders `-y[=<VALUE…>]`.

Red on `a7fd355`:

```
FAIL Help layout: ... : R2: short-only optional-value option keeps its <VALUE> placeholder
    a short-only repeatable optional-value option must keep its placeholder and suffix: ...
  -y[=<VALUE>]   Yank  (repeatable)
    at aclida_help_layout_tests.adb:739
```

### R3 — overflow routing at group limits 1 and 2

`Append_Group_Entry` now takes `Limit : Positive` defaulting to
`Max_Groups_Per_Section` (`with Pre => Limit <= Max_Groups_Per_Section`); the
`Group_List` capacity stays the compile-time configuration constant.  All
routing comparisons derive from `Limit`; every production caller keeps the
default, so production behavior is unchanged.

**Seam design choice.**  The packet offered a child package, a body-visible
test hook, or two config-only test crates.  The seam is a **private**
declaration in `aclida-cli-help-builder.ads` re-exported by the internal child
package `Aclida.CLI.Help.Builder.Test_Seam` (spec + body, `SPARK_Mode => Off`)
with the same profile and precondition.  This keeps the parent's advertised
public surface free of the seam (option A) and avoids a second build
configuration (option B) or an untested P2 note (option C).  The extra unit is
two tiny files; `Test_Seam` always passes `Limit` explicitly.

Tests (`aclida_help_layout_tests.adb`, tags `llr_12_help.8 llr_12_help.15`),
green once the seam exists (they exercise the existing routing):

- `Test_Overflow_Seam_Limit_Two` — one normal category, then a second →
  overflow group created (`Is_Overflow`, overflow title), the first group
  untouched; a third category and a late literal / I18n-translated
  `Other options` category are routed into that overflow group.
- `Test_Overflow_Seam_Limit_One` — the single group is retitled to the
  overflow title and flagged `Is_Overflow`, documented in the test as the
  accepted behavior; a late overflow-titled category lands in it.
- `Test_Overflow_Seam_Collision_Before_Overflow` — at limit 2 an early
  `Other options` category is a normal group (`Is_Overflow = False`), distinct
  from the overflow group created later.
- `Test_Overflow_Seam_Collision_Before_Overflow_Translated` — the same, with
  `Weird` resolved to `Other options` through the test translation seam.

### R4 — non-null build root, truthful contract

`Build_Help_Document`'s `Root_Cmd` is now `not null Root_Command_Access`, so a
public call can no longer dereference a null root.  The comment states the
real flow: `Command_Id` must be a registered command, otherwise the body's
`Cmd.Get_Command` precondition (`Natural (Id) <= Command_Count (Registry)`)
fails with `Assertion_Error`; the production caller always passes a registered
Id.  No `Pre` aspect is claimed.

Deviation: the packet said `not null` is expressible through the existing
`limited with`, but GNAT rejects `not null` on a type seen only through a
limited view (`"not null" allowed only for an access type`).  The spec now
`with`s `Aclida.CLI.Commands.Root_Command` directly — no cycle, since
Root_Command only `with`s `Aclida.CLI.Help`, never Builder — and the body's
now-redundant with clause was removed.  No behavior change; the whole library
and suite still build and pass.

### R5 — `llr_17_env.20` decision citation

The `meta.decision` keeps its `split:` rationale and appends
`Track 2 W2-RH N4 (A7): the uncategorised group renders first (clap-like
order), the text corrected to match Sort_Groups`.  The regenerated
`docs/requirements-migration-map.md` is committed with it.

### GATE

1. `cd libs/cli && alr build` — **PASS** (`Success: Build finished in 9.81
   seconds`).  Only the pre-existing `shared.gpr: ... no sources of language
   "Ada"` project warning; no compiler message from the changed units
   (forced recompile of the six touched sources + dependents).
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` —
   **PASS** (`Total Tests Run: 1999`, `Successful Tests: 1999`,
   `Failed Assertions: 0`, `Unexpected Errors: 0`; 1995 on the pre-R1/R2 base
   + 4 new routines).
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` —
   **PASS** (`ok: backend uxstring — 1999 tests passed`; `ok: backend
   wide_wide_string — 1999 tests passed`).
4. `TERM=dumb tools/run_e2e.sh` — **PASS** 28/28 scenarios `ok`; no golden
   updated (R1/R2 produce identical ASCII output; the seam is test-only).
5. `gmake validate-reqs` — **PASS** (`57 file(s): 0 error(s), 0 warning(s)`;
   migration `violations: 0`; trace chain `52 file(s): 0 error(s), 0
   warning(s)`).  `gmake trace-check` — **PASS** (`52 file(s): 0 error(s), 0
   warning(s)`; test inventory 122 packages / 2551 checks).

### DO NOT compliance

- Overflow policy, `Is_Overflow` identity, group order, hooks, validation,
  execution/Run untouched; every production `Append_Group_Entry` caller keeps
  the default limit.
- Legacy help surface kept; no config/`alire`/lockfile changed; the
  run-all-backends script restored both manifests (`git status` clean).
- No merge/rebase/push; nothing outside the repository modified.
- No `pragma Assume`, `Annotate ... Assume`, suppressed checks,
  `Warnings (Off)`, masking handlers or `Ada.Text_IO`.
- No test deleted, skipped or weakened; R1/R2 were shown red before the fix.
