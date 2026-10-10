# help-extension-contract-v2 — validate task

Run: validate task (`engine/workflow/tasks/validate.md`), exactly the sequence of blueprint
`implementation.md` §8, in order, on branch `track2/help-contract-v2` at
`3affc2e` (working tree clean). Feature string handling changed (**help IR, layout,
renderer**), so the five-backend gate applies.

Tools: GNU Make 4.4.1 (`/opt/homebrew/bin/gmake`), `TERM=dumb` (explicitly overridden for
the second e2e run). Nothing was fixed: every failure below is reported, the tree was left
untouched.

Raw logs kept under `/tmp/validate-help/` on this machine (`01-format.log` … `13-leaks.log`).

---

## Summary

| # | Step | Exit | Verdict |
|---|------|-----:|---------|
| 1 | `gmake format && git diff --exit-code` | 0 | **PASS** |
| 2 | `gmake build` | 0 | **PASS** |
| 3 | `gmake test` | 0 | **PASS** (cli 2055, docgen 311, style 182, reflow 87, common 90, terminal 28) |
| 4 | `libs/cli/tests/scripts/run-all-backends.sh` | 0 | **PASS** (5/5 backends, 2055 each, 8 negative probes + size gate) |
| 5 | `tools/run_e2e.sh --all-backends` (`TERM=dumb`) | 0 | **PASS** |
| 5b | `tools/run_e2e.sh --all-backends` (`TERM=xterm-256color`) | 0 | **PASS** (help_demo golden unchanged) |
| 6 | `gmake e2e` | 0 | **PASS** |
| 7 | `gmake trace-check` | 0 | **PASS** (`52 file(s): 0 error(s), 0 warning(s)`) |
| 8 | `gmake report` | **2** | **FAIL** — pre-existing (not owned by this feature): gnatcov `coverage-test` cannot compile `aclida-cli-execution.adb` |
| 9 | `tools/i18n_extract/scripts/regen_pot.sh --check` | **1** | **FAIL** — `.pot` reference lines stale (no msgid/msgstr change) |
| 10 | §6.4 builder greps | 0/0/0 | **PASS** (no output, `3`, no output) |
| 11 | §4.2 last-paragraph grep | — | **PASS** (intent clean; see analysis) |
| 12 | `leaks --atExit -- …/help_demo` | **1** | **PASS on the blueprint criterion** — 35 leaks / 18,477,088 B, **no 754,624-byte block**; none rooted in the help builder |

Two gates are red at the feature tip: `gmake report` (pre-existing, unrelated unit) and
`.pot --check` (this feature's line refs moved after the catalogue was last generated).

---

## 1. `gmake format && git diff --exit-code` — exit 0 — PASS

```
tools/format_code.sh
=== Code Formatter ===
Formatting libs/aclida_terminal/src...
…
Formatting libs/style/examples...
=== Code formatting complete ===
```

`git diff --exit-code` printed nothing. The inherited formatter drift committed as
`e2ce275` is closed; the tree is formatter-clean.

## 2. `gmake build` — exit 0 — PASS

```
Build Libraries
   [gprlib]       aclida_style.lexch
   …
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 9.86 seconds.
```

## 3. `gmake test` — exit 0 — PASS

Six suites, 0 failed assertions / 0 unexpected errors in each:

| suite | Tests Run | Failed | Errors |
|-------|----------:|-------:|-------:|
| `libs/cli/tests` | 2055 | 0 | 0 |
| `libs/docgen/tests` | 311 | 0 | 0 |
| `libs/style/tests` | 182 | 0 | 0 |
| `libs/reflow/tests` | 87 | 0 | 0 |
| `libs/common/tests` | 90 | 0 | 0 |
| `libs/aclida_terminal/tests` | 28 | 0 | 0 |

`libs/layout` is not built by `gmake test` (blueprint §7 note); no step failed on a missing
`config/`, so no `alr build` pre-step was needed there.

## 4. `libs/cli/tests/scripts/run-all-backends.sh` — exit 0 — PASS

All five backends, each 2055 tests, 0 failures / 0 errors, each running
`check_help_surface.sh` (positive size probe + 8 negative probes). Manifest pins restored
(trap) and the tree is clean.

```
=== summary ===
ok  standard
ok  wide_string
ok  wide_wide_string
ok  vss
ok  uxstring
```

### 4a. Positive probe — per-backend sizes (bytes, `'Size / 8`, gate ≤ 8192)

`rendered_bytes=  91` on every backend.

| public type | standard | wide_string | wide_wide_string | vss | uxstring |
|-------------|---------:|------------:|-----------------:|----:|---------:|
| `Help_Document` | 8 | 8 | 8 | 8 | 8 |
| `Definition_Entry` | 368 | 368 | 368 | 944 | 464 |
| `Annotation` | 40 | 40 | 40 | 96 | 48 |
| `Annotation_List` | 328 | 328 | 328 | 776 | 392 |
| `Annotation_List_32` (max config) | 1288 | 1288 | 1288 | 3080 | 1544 |
| `Example_Entry` | 32 | 32 | 32 | 160 | 64 |
| `Terminal_Buffer` | 48 | 48 | 48 | 112 | 64 |
| `Definition_Entry_Worst` | 1328 | 1328 | 1328 | **3248** | 1616 |

Worst public object over all five backends: `vss` `Definition_Entry_Worst = 3248 B` —
comfortably under 8192. This closes the Q8/`Example_Vector_64` concern: after A8 removed
`Example_Vector` from the public surface, the probe no longer measures it, and the shipped
config passes. (`uxstring` worst 1616, `vss` 3248: KI-040 closure data.)

### 4b. Negative probes (8) — all rejected as expected

```
ok: Section_Vector is not visible to an application
ok: Help.Test_Seam is not shipped in the library
ok: Help_Section is not visible to an application
ok: Group_List is not visible to an application
ok: Definition_List is not visible to an application
ok: Example_Vector is not visible to an application
ok: Help.List_Layout is a private child
ok: a v1 renderer profile is rejected
```

(8 probes, not 7: probe 6 `Example_Vector` was added by the A8 follow-up.)

## 5. `tools/run_e2e.sh --all-backends` — exit 0 both TERMs — PASS

* `TERM=dumb`: exit 0; 5 backends; 0 `FAIL`, 0 `fail`; `help_demo` `ok` on all five.
* `TERM=xterm-256color`: exit 0; 0 `FAIL`; `help_demo` `ok` on all five.

`libs/cli/examples/help_demo/tests` is byte-identical to the committed golden on every
backend under both terminal profiles (P12 confirmed). `libs/reflow/examples/paragraph_demo`
is `skip` (pinned to `wide_string`) on the other backends, as before.

## 6. `gmake e2e` — exit 0 — PASS

standard backend, all bbt scenarios `ok`, including
`ok    standard          libs/cli/examples/help_demo/tests`.

## 7. `gmake trace-check` — exit 0 — PASS

```
obj/analysis/code_inventory.json: 107 packages, 0 checks from 6 inventories
obj/analysis/test_inventory.json: 126 packages, 2608 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

All §1 ids resolve. Note recorded (not a gate failure): the blueprint §4.6 plan
(`TRACE_ONLY_TEST_CRATES := libs/cli/tests/probe_help_surface` iterated by `test-inventory`)
was **not** implemented — `Makefile` is unchanged since `b1a3e88` and `test-inventory` still
iterates only `TEST_CRATES` (4 crates). The probes' `--@covers llr_12_help.27/.28` tags are
therefore invisible to the tracer; those two statements pass the gate through their
`implemented_by` code names instead (`Aclida.CLI.Help`, `.List_Layout`, `.Layout`,
`.Renderer`, `.Builder`), so the gate is green without P10. Flagged for the review/next task;
no action was taken (validate does not fix).

## 8. `gmake report` — exit 2 — **FAIL** (pre-existing, not owned by this feature)

The report's evidence targets ran (`validate-reqs-corpus`, `trace-report`,
`requirements-doc`, `prove-report`) until `all-coverage` → `coverage-test` failed:

```
== coverage: libs/cli/tests (scope aclida_cli)
aclida-cli-execution.ads:128:17: error: call must appear within early call region of subprogram body "Handler_Count" (SPARK RM 7.7(3))
aclida-cli-execution.ads:128:17: error: region starts at line 284
aclida-cli-execution.ads:128:17: error: region ends at line 135
aclida-cli-execution.ads:128:17: error:   body of unit "Execution" elaborated
aclida-cli-execution.ads:128:17: error:   function "Create_Engine" called at aclida-cli-execution.adb:247
aclida-cli-execution.ads:128:17: error:   function "Handler_Count" called at line 128
ERROR: Command ["gprbuild", "-s", "-j0", "-p", "-P", "…/libs/cli/tests/aclida_cli_tests.gpr",
  "-g", "-O0", "-m2", "--src-subdirs=gnatcov-instr", "--implicit-with=…/gnatcov_rts.gpr"] exited with code 4
ERROR: Compilation failed.
gmake: *** [Makefile:322: coverage-test] Error 1
```

The first five coverage crates (`common`, `style`, `reflow`, `docgen`,
`aclida_terminal`) instrumented, built and ran; the failure is `libs/cli` only.
Consequence: `reports/report/` was **not** regenerated (only `reports/requirements` and
`reports/trace` were written).

**Ownership analysis (why this is reported, not fixed).** The failing unit is
`aclida-cli-execution`, which this feature does not touch. `git diff b1a3e88 HEAD --
libs/cli/src/aclida-cli-execution.{ads,adb}` is **formatting-only** (`e2ce275`: whitespace
and clause layout, no identifier, clause or declaration-order change). The trigger
(`Chain_State : Middleware_Chain_State := (Engine => Create_Engine, …)` at
`aclida-cli-execution.adb:247`, with `Create_Engine`'s `Post => Handler_Count
(Create_Engine'Result) = 0` at `aclida-cli-execution.ads:128`) exists **verbatim at
`b1a3e88`/`2d0fe04`**: `git show b1a3e88:…execution.adb` line 240 and
`…execution.ads` line 126. `Chain_State` was introduced by the Track 2 W2 middleware
commits (`304aa01`/`527633f`), not by this feature. The error is a GNAT/gnatcov
instrumentation interaction (gnatcov rewrites the `Handler_Count` expression function and
the Ada 2022 early-call-region legality check then rejects the Post call), i.e. a
`track2/w2-integration` / toolchain issue. The feature's own instrumented units are not
reached.

**Escalation:** this has no owner task in `help-extension-contract-v2`; it blocks the
report artifact for the whole branch. The orchestrator should route it to a Track 2 W2 /
build-infrastructure fix (or confirm the CI toolchain differs). Recorded here because the
task forbids editing `questions.md`/other files (commit only `validate.md`).

## 9. `tools/i18n_extract/scripts/regen_pot.sh --check` — exit 1 — **FAIL**

The extractor relinked and ran (so `--check`, not `--no-build`):

```
regen_pot.sh: DRIFT — libs/cli/po/aclida_cli.pot differs from a fresh emission:
…
-#: src/aclida-cli-help.adb:485
+#: src/aclida-cli-help.adb:528
-#: src/aclida-cli-help.adb:488
+#: src/aclida-cli-help.adb:531
…
```

`grep -c '^[+-]msgid'` = **0** and `grep -c '^[+-]msgstr'` = **0**; the whole diff is
`#:` reference lines (322 +/- lines) shifted by the formatting and the prove-task contract
edits (`Side_Effects` clauses, the new `Render_Section`) that landed after the catalogue
was last regenerated at the implementation task. No translatable string changed.

Owner: this feature (implementation/prove formatting + contract changes). The committed
`libs/cli/po/aclida_cli.pot` needs one mechanical regeneration. Not fixed here.

## 10. §6.4 builder static checks — all three as specified — PASS

```
$ grep -n "\bnew \(Help_Section\|Group_List\|Definition_List\)" libs/cli/src/aclida-cli-help-builder.adb
(no output)                                                            # exit 1
$ grep -c "\bnew " libs/cli/src/aclida-cli-help-builder.adb
3                                                                      # exit 0 (IR, registry copy, command copy)
$ grep -n "Sort_Groups (\|: Group_List\b\|: Help_Section\b" libs/cli/src/aclida-cli-help-builder.adb
(no output)                                                            # exit 1
```

(Matches the literal output recorded in `notes.md`.)

## 11. §4.2 last-paragraph grep — intent clean — PASS

Literal blueprint command returns 43 matches. Every one is either

* a comment (`-- …`), or
* inside the two test-seam bodies (`aclida-cli-help-test_seam.adb`,
  `aclida-cli-help-builder-test_seam.adb`) — explicitly allowed, or
* a substring false positive of a **different** public identifier —
  `Content_Definition_List` / `Content_Group_List` (public enum literals),
  `Render_Definition_List` (the private-child subprogram), `Definition_List_Kinds` /
  `Group_List_Kinds` (test-local arrays), `Test_Definition_List_As_One_Group` /
  `Test_Group_List_Order_And_Metadata` / `Test_Render_Definition_List_Aligned` (test names),
  `Default_Definition_List_Gap` (a `Defaults` constant).

A refined grep over the exact private type tokens, restricted to non-comment lines outside
the two seam bodies and excluding those public substrings, returns **nothing** (exit 1):

```
$ grep -nE "(^|[^_[:alnum:]])(Group_List|Definition_List|Definition_Vectors|Group_Vectors|Help_Sections_Equal|Section_Reference)([^_[:alnum:]]|$)" \
    libs/cli/tests/src/*.adb \
  | grep -vE "^[^:]+:[0-9]+:\s*--|help-test_seam\.adb|help-builder-test_seam\.adb|Content_(Group|Definition)_List|Render_Definition_List|Test_.*List|List_Kinds"
(no output; refined-exit=1)
```

No test outside the seams names the private records or vectors. `Section_Reference` and
`Help_Sections_Equal` do not occur in `libs/cli/tests/src/*.adb` at all.

## 12. `leaks --atExit -- libs/cli/examples/help_demo/bin/help_demo` — exit 1

The shell allows `leaks` (it ran; `/usr/bin/leaks`).

```
Process 54730: 274 nodes malloced for 18062 KB
Process 54730: 35 leaks for 18477088 total leaked bytes.
```

All 35 leaks are rooted the same way — the demo's per-scenario root command, not the help
builder:

```
STACK OF 1 INSTANCE OF 'ROOT LEAK: <malloc in __gnat_malloc>':
  …
  6   help_demo_scenarios__scenario_1_default_rendering + 48
  5   help_demo_scenarios__build_demo_app + 304
  4   aclida__cli__commands__root_command__new_root_command + 104
  3   system__storage_pools__subpools__allocate_any_controlled + 164
  …
    5 (2.52M) ROOT LEAK: <malloc in __gnat_malloc …> [2637824]
```

(One identical stack per scenario 1–7; 2,637,824-byte blocks, plus a few 224–640-byte
children.) Blueprint §8 criterion: **"expect no 754,624-byte (standard) blocks"** — there
are **no 754,624-byte blocks**, and **no leak stack passes through the help builder**
(`Build_Help_Document`, `Begin_Section`, `Append_*`). The remaining leaks are the demo's
intentional `new_root_command` allocations (7 scenarios), pre-existing demo behaviour.
llr_12_help.29's builder-temporary acceptance is met; the command's non-zero exit is the
demo's root commands, not a builder regression.

---

## Test count per backend vs `2d0fe04`

`2d0fe04` (LLR-gate docs commit; `git diff --quiet b1a3e88 2d0fe04 -- libs tools` is empty,
so it is also the `track2/w2-integration` Ada state) recorded **2022 tests each** on all
five backends (`workflow/track2-review-campaign/W2-INT-report.md` §Gates item 2/4).

| backend | `2d0fe04` | HEAD (`3affc2e`) | delta |
|---------|----------:|-----------------:|------:|
| standard | 2022 | 2055 | +33 |
| wide_string | 2022 | 2055 | +33 |
| wide_wide_string | 2022 | 2055 | +33 |
| vss | 2022 | 2055 | +33 |
| uxstring | 2022 | 2055 | +33 |

Identical count on every backend (no backend-conditional test registration). The +33 is
the new facade suite (§4.1, 31 routines) plus `Test_Custom_Renderer_Fits_8MiB_Stack`
(§4.3) and the A7/A8 follow-up test changes; no test was skipped or dropped.

---

## Findings / gaps for the merge decision

1. **`gmake report` is red** — gnatcov instrumentation build of `libs/cli` fails on
   `aclida-cli-execution.ads:128` (early call region), so `reports/report/` cannot be
   regenerated. Pre-existing at `2d0fe04`/`b1a3e88` (same source, same construct, feature
   touches the unit formatting-only). No owner in this feature; needs a Track 2 W2 /
   build-infrastructure decision.
2. **`.pot --check` is red** — line-reference drift only (0 msgid/msgstr changes); needs one
   `regen_pot.sh` run by the implementation/prove owner.
3. **Blueprint §4.6 (P10) not implemented** — `TRACE_ONLY_TEST_CRATES` absent from
   `Makefile`; `gmake trace-check` is nevertheless green because `llr_12_help.27/.28` are
   covered via `implemented_by`. The probe `--@covers` tags are not traced.
4. **Remaining demo `leaks`** — 35 leaks / 18.5 MB, all `new_root_command` from
   `build_demo_app`; no 754,624-byte block, none through the builder.
5. Requirements `meta.status: implemented` (validate procedure step 1) was intentionally
   **not** applied: this task was scoped to commit only `validate.md`. The HLR/LLR
   statements therefore remain `approved` in the tree.
