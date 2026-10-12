# W4-RB report — C2 + C3 reproducible evidence gates

Branch `track2/w4-rb`, base `0a66e1f` (`track2/w2-integration`). Worker codeur-pi,
ONE attempt. Commit **`4b77c0e`** — `fix(tools): reproducible tracer solution and
coverage evidence gates`.

Owned files touched: `Makefile`, `engine/ada_tracer/alire.toml`,
`engine/ada_tracer/alire/alire.lock` (new), `tools/check_coverage.py`.

## C2 — the tracer re-solved its toolchain on every gate

**Change.**

* Committed the tracer's Alire lockfile: `engine/ada_tracer/alire/alire.lock`
  (the validated solution: `libadalang 26.0.0`, `gnat_native 15.1.2`; the rest of
  the solution is byte-identical to the one `track2/w2-int` resolved). `.gitignore`
  ignores `alire/`, so the lock is tracked with `git add -f` (no `.gitignore` edit,
  which is outside this batch).
* Pinned the manifest to that exact solution (was `libadalang = ">=26"`,
  `gnat_native = "*"`):

  ```toml
  libadalang = "=26.0.0"
  gnat_native = "=15.1.2"
  ```

* `build-tracer` no longer runs `alr update`: it is `cd "$(TRACER_DIR)" && $(ALR) build`,
  which reuses the committed lock. The deliberate re-solve moved off every gate
  path into a new target:

  ```make
  tracer-update: ## Re-solve the tracer lockfile (deliberate; not on any gate path)
  	cd "$(TRACER_DIR)" && $(ALR) update
  ```

**Negative run (rule 2) — trace-check no longer runs `alr update`.**

`gmake -n trace-check` (dry run):

```console
$ gmake -n trace-check 2>&1 | grep -n "alr"
1:cd ".../engine/ada_tracer" && alr -n build
3:(cd "$crate" && alr -n build --stop-after=generation >/dev/null)
9:(cd "$crate" && alr -n exec -P -- ".../engine/ada_tracer/bin/ada_tracer" -P "$gpr" --subproject "$name" \
17:(cd "$crate" && alr -n exec -P -- ".../engine/ada_tracer/bin/ada_tracer" --base-dir ".../track2-w4-rb" \

$ gmake -n trace-check 2>&1 | grep -n "update"
(no output)
```

The only `alr update` left in the Makefile is the deliberate target:

```console
$ grep -n "update" Makefile
86:        generate-config build-tracer tracer-update test-tracer ...
220:# never re-solves; `make tracer-update` is the deliberate re-solve. The first
225:tracer-update: ## Re-solve the tracer lockfile (deliberate; not on any gate path)
226:	cd "$(TRACER_DIR)" && $(ALR) update
```

**Positive run — the lockfile records the pins and the tracer builds.**

```console
$ cd engine/ada_tracer && alr -n update
Dependencies automatically updated as follows:
   +  adasat 26.0.0 ... +b gnat_native 15.1.2 ... +  libadalang 26.0.0 ...
$ grep -A2 'crate = "gnat_native"' alire/alire.lock | ...
crate = "gnat_native"  ...  versions = "=15.1.2"
$ grep ... 'crate = "libadalang"' ...  versions = "=26.0.0"

$ alr -n build            # dev
Success: Build finished successfully in 13.75 seconds.   EXIT=0
$ alr -n clean && alr -n build --release
Success: Build finished successfully in 237.57 seconds.  EXIT=0
```

Zero Ada compiler messages (`-gnatw`/`-gnatwe`); the only lines the link step
emits are `ld: warning:` for the third-party prebuilt static archives
(`libgpr.a`, `libgnatcoll_*.a`, termicap), present at the base too.

## C3 — `gmake report` never ran the coverage gate; the gate accepted 0 files

**Change.**

* `tools/check_coverage.py`
  * rejects a report that measured **zero** source files (exit 2);
  * for an **unrestricted** run, requires every `--library-root` (the covered
    crates' own `src` trees, supplied by the Makefile) to be represented in the
    measured set — the expected source inventory. The repository-wide violation
    count is *not* failed here: per `ffc3576` "the repository-wide violation
    count is not one feature's to close", it is rendered by the report for human
    review. The **scoped** `--files` mode is unchanged and still fails (exit 1)
    on non-exempted violations.
* `Makefile`
  * `COVERAGE_LIB_ROOTS` derives the six `libs/<lib>/src` roots from
    `COVERAGE_CRATES`; `check-coverage` passes them as `--library-root`.
  * new `report-gate-coverage: all-coverage` runs `$(MAKE) check-coverage COVERAGE_FILES=`
    (full scope forced, so a narrowed feature scope cannot leak into the report);
  * `report` and `report-pdf` depend on `report-gate-coverage`, so a failing
    coverage gate aborts before `vreport generate`.

**Negative run (rule 2) — `check_coverage.py` fails on a zero-file report.**

Synthesized report in `/tmp/zero-coverage/index.xml` (a `coverage_summary` with no
`<file>`):

```console
$ uv run --project engine/report --locked python tools/check_coverage.py --xml-dir /tmp/zero-coverage
check_coverage: the report under /tmp/zero-coverage measured 0 source files — an empty report is not a pass
EXIT=2
```

A second synthesized report (`/tmp/truncated-coverage`, one `libs/cli/src` file)
shows the inventory check catches a silently dropped library:

```console
$ uv run ... tools/check_coverage.py --xml-dir /tmp/truncated-coverage \
    --library-root libs/common/src --library-root libs/style/src --library-root libs/reflow/src \
    --library-root libs/docgen/src --library-root libs/aclida_terminal/src --library-root libs/cli/src
check_coverage: the report measured no source under: libs/common/src, libs/style/src, libs/reflow/src, libs/docgen/src, libs/aclida_terminal/src
EXIT=2
```

**Negative run (rule 2) — `gmake report` fails when the coverage gate fails.**

Forced the failure by pointing `COVERAGE_XML` at the synthesized zero-file report
and using GNU make's `-o`/`--old-file` to keep the expensive evidence steps
(`all-coverage`, `prove-report`, …) from overwriting it, so `report` reaches
`report-gate-coverage` against the poisoned XML:

```console
$ gmake -o all-coverage -o validate-reqs-corpus -o trace-report -o requirements-doc -o prove-report \
    COVERAGE_XML=/tmp/zero-coverage report
gmake check-coverage COVERAGE_FILES=
uv run ... python tools/check_coverage.py --xml-dir "/tmp/zero-coverage" \
    --library-root "libs/common/src" ... --library-root "libs/cli/src"
check_coverage: the report under /tmp/zero-coverage measured 0 source files — an empty report is not a pass
gmake[1]: *** [Makefile:377: check-coverage] Error 2
gmake: *** [Makefile:393: report-gate-coverage] Error 2
EXIT=2
```

**Positive run — the real report is complete and the gate passes.**

```console
$ uv run ... tools/check_coverage.py --xml-dir reports/coverage/xml --library-root ...
coverage gate: evidence complete — 173 source files measured, all 6 library roots present (stmt+mcdc)
coverage gate: 3728 non-exempted violations in 90 files are rendered by the report for human review (repository-wide count)
EXIT=0
```

Scoped mode still gates violations:

```console
$ uv run ... tools/check_coverage.py --xml-dir reports/coverage/xml --files aclida_docgen-json_reader.adb
aclida_docgen-json_reader.adb: 318 non-exempted violations
coverage gate: 318 non-exempted violations in 1 of 1 files in scope (stmt+mcdc); ...
EXIT=1
$ uv run ... --files not-a-file.adb
check_coverage: not measured by the coverage run: not-a-file.adb
EXIT=2
```

## GATE

| # | Command | Raw result |
|---|---------|-----------|
| 1 | tracer `alr build` (dev) / `alr build --release` | both **exit 0**; no Ada compiler message |
| 2 | `gmake test` | **exit 0** — cli 2163, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28; every suite `Failed Assertions: 0`, `Unexpected Errors: 0` |
| 4 | `gmake format && git diff --exit-code` | **exit 0** (clean after the commit) |
| 4 | `gmake validate-reqs` | **exit 0** — 711 statements, 0 violations; trace `52 file(s): 0 error(s), 0 warning(s)` |
| 4 | `gmake trace-check` | **exit 2** — exactly the expected `llr_20_shell.32` (`52 file(s): 1 error(s), 0 warning(s)`) |
| 4 | `gmake report` | **exit 0** (26m10s): `coverage gate: evidence complete — 173 source files measured, all 6 library roots present`; `obligations: 9 of 19 need human review`; `evidence.json` + HTML written |
| 2 | `tools/check_coverage.py` negatives | zero-file **exit 2**, truncated **exit 2**, `report` over zero-file **exit 2** (verbatim above) |

`gmake signoff` / `requirements/signoffs.yaml` were not touched. No merge, rebase
or push. Lockfile committed with `git add -f` because the repo ignores `alire/`.
