# W4-RC2 report — `gmake report` regression after W4-RC `-gnatwe` (A61)

Branch `track2/w4-rc2`, base `9bb143a` (integration). Human decision A61 added
`-gnatwe` to every test and example project in W4-RC (`e777999`). Since that
merge, the `coverage-test` step of `gmake report` has been red on integration.
Work commit: `7c5dc1b` (this report is a follow-up commit on the same branch).

Owned file: `libs/cli/tests/src/aclida_help_examples_tests.adb` (one line),
plus this report. No project/switch file was touched.

## 1. Root cause

The coverage build compiles the test crates with a different **optimisation
level**, not a different warning set:

- `libs/*/tests/*.gpr` use the same switch tuple in both branches —
  W4-RC appended `-gnatwe`, `-gnaty-c` after the Alire-generated
  `Ada_Compiler_Switches` in the `disabled` and the `enabled` branch alike
  (verified in `libs/cli/tests/aclida_cli_tests.gpr:53-58`). The coverage
  branch adds only `Coverage_Switches` (`-fprofile-arcs -ftest-coverage
  -fprofile-update=atomic`), which is not a warning switch.
- The `coverage-test` recipe (`Makefile:333-356`) runs
  `alr build -- -g -O0 -m2 --src-subdirs=gnatcov-instr --implicit-with=…`.
  The appended `-O0` overrides the Alire development profile's `-Og`
  (`config/*_config.gpr` carries `-Og`).

At `-O0` GNAT reports `-gnatwj` ("array aggregate using `()` is an obsolescent
syntax, use `[]` instead") on `(1 .. 14 => ' ')`; at `-Og` it does not. With
`-gnatwe` (W4-RC) the warning becomes an error, so the gnatcov build stops at
the first unit. Measured directly on `libs/cli/tests` against the identical
switch list:

```
gprbuild -c              (Alire -Og)   -> exit 0, no message
gprbuild -c -O0          (-O0 override) -> exit 1, aclida_help_examples_tests.adb:102:11 warning [-gnatwj]
```

`-m2`/instrumentation only forced the first-party units to be recompiled, which
is why the latent warning surfaced for the first time in the coverage flow.

Only one first-party message exists across all six `COVERAGE_CRATES`
(`common, style, reflow, docgen, aclida_terminal, cli`), found with `gprbuild
-k -O0` (which lists every failure at once): the CLI one above. The library
units recompiled under `-O0` were clean.

## 2. Chosen fix — option (a)

**Fix the source warning**, not the switch set. Option (b) was rejected because
the coverage branch does not add warning switches by mistake — it is byte-for-
byte the debug tuple; the difference is the deliberate `-O0` (cleaner coverage
evidence). Aligning the builds by dropping `-O0` would change what gnatcov
measures. The project rule is zero compiler messages, and the flagged form is
obsolescent in Ada 2022, so the code should use the bracket aggregate on every
build, not just the coverage one.

```diff
-        & (1 .. 14 => ' ')
+        & [1 .. 14 => ' ']
```

Semantics note: `[1 .. 14 => ' ']` denotes the same `String` subaggregate; the surrounding concatenation and every assertion are unchanged.
No `pragma Warnings` control was used.

## 3. Files and warning categories

| File | Line | Category | Fix |
|---|---:|---|---|
| `libs/cli/tests/src/aclida_help_examples_tests.adb` | 102 | `-gnatwj` obsolescent array aggregate `()` | bracket aggregate `[]` |

Changed-line categories in test sources: exactly one **array-aggregate syntax**
line. No assertion, `Register_Tests` entry, `--@covers` tag, `with`/`use`, or
test-data change. `gmake format` is a no-op on the result.

## 4. Gate

| # | gate | result |
|---|------|--------|
| 1 | `gmake coverage-test` (instrument + `-O0` build + run of all 6 crates) | exit 0 |
| 2 | `gmake report` (full: evidence + proof + coverage gate + HTML) | **exit 0**; stmt+mcdc **81.45 %** (21160/25980), baseline 81.45 %, 90 files with non-exempted violations, **none grown** |
| 3 | `gmake test` | exit 0 — cli 2163, docgen 311, style 182, reflow 87, common 90, terminal 28 = **2861** tests, 0 failed assertions, 0 unexpected errors (all 7 suites) |
| 4 | `libs/cli/tests/scripts/run-all-backends.sh` | exit 0 — `standard`, `wide_string`, `wide_wide_string`, `vss`, `uxstring`, each **2163** tests passed, probes ok |
| 5 | `gmake format && git diff --exit-code` | exit 0 (formatter idempotent on the committed tree) |
| 6 | `gmake trace-check` | exit 2 with exactly the expected pre-existing `E-TRACE-UNCOVERED llr_20_shell.32` (1 error, 0 warnings) — no new gap |

Coverage moved by nothing: the edit is syntactic, so before = after = the
committed baseline 81.45 %. The baseline was not touched.

The only remaining build output is third-party / out of first-party scope and
unchanged by this work: `shared.gpr` "no sources of language Ada", the
`uxstrings` dependency's own `-gnatwj`/`-gnatwf` warnings (that project has no
`-gnatwe`), and the linker's "built for newer macOS version" notices from
pre-built sibling libraries.

## 5. Notes

- Two `Alire` races hit the first report attempts (`libSpark_Unbound.a` and
  `libvss-gnat.a` mid-rebuild by parallel worktrees); both cleared on re-run,
  as the toolchain note allows.
- `-gnatwj` is part of `-gnatwa`, already present in the Alire-generated set,
  but suppressed at `-Og`; this is why W4-RC's standard-build sweep (which
  checked `-Og`) reported zero while `-O0` still saw one. See `W4-RC-report.md`
  §3 ("`-gnatwj` obsolescent array aggregates (67)").

## 6. Commit

```
7c5dc1b fix(tests): use Ada 2022 bracket aggregate in help examples test
```
