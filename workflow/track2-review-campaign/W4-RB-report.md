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
(That lockfile was superseded by the A69 follow-up below, which removes it.)

---

# Follow-up (A69/A70)

Second attempt at W4-RB after `W4-RB-rereview.md` and human decisions A69/A70.
Commit **`40f31dc`**.

## A69 — no committed lock; exact manifest pins + a drift check

**Change.** Removed `engine/ada_tracer/alire/alire.lock` from git (`git rm`);
`alire/` was already ignored — the file had only been force-added, so no
`.gitignore` edit was needed (`git check-ignore -v` still reports
`.gitignore:2:alire/`). The manifest now pins every *fetchable* crate of the
solution exactly — direct and transitive — with `=version`, taken from
`alr with --solve` on the validated macOS/aarch64 solution:

```toml
[[depends-on]]
adasat = "=26.0.0"
gnat = "=15.1.2"
gnat_native = "=15.1.2"
gnatcoll = "=26.0.0"
gnatcoll_gmp = "=26.0.0"
gnatcoll_iconv = "=26.0.0"
gnatcoll_minimal = "=26.0.0"
gnatcoll_projects = "=26.0.0"
gprconfig_kb = "=26.0.0"
langkit_support = "=26.0.0"
libadalang = "=26.0.0"
libgpr = "=26.0.0"
libgpr2 = "=26.0.0"
prettier_ada = "=26.0.0"
vss_text = "=26.2.0"
xmlada = "=26.0.0"
# External system crates are host-detected, not fetched: their version is a
# property of the platform (Ubuntu's make is 4.3, macOS/Homebrew's is 4.4.1),
# so an exact pin would make the solution unsatisfiable on the other host.
# They stay `*` and the drift check exempts `system`-origin crates.
libgmp = "*"
make = "*"
```

`gnat_native` (and every binary/source/git crate) is pinned by version and
resolves to the host's own archive, so the pin is portable. The two
external/system crates (`make`, `libgmp`) are the documented exception: an
exact `make` pin would fail on Ubuntu (make 4.3) while macOS has 4.4.1.

`tools/check_tracer_solution.py` (new, stdlib only, ~2 s) copies the manifest to
a throwaway dir — so a local `alire/alire.lock` cannot mask a fresh solve — runs
`alr with --solve`, and fails when a fetchable solution crate is not pinned
exactly, a pin is not exact, a pin is absent from the solution, the solve cannot
be met, or a `system` crate is pinned to something other than `*`. It is wired
into the gate path: `build-tracer: check-tracer-solution`, so
`gmake trace-check` (→ `inventories` → `build-tracer`) runs it first, and
`gmake check-tracer-solution` is the standalone target CI can call.

**Positive run — clean state.**

```console
$ rm -rf engine/ada_tracer/{alire,obj,bin}          # no lock, no objects
$ gmake check-tracer-solution
python3 tools/check_tracer_solution.py --tracer-dir ".../engine/ada_tracer"
check_tracer_solution: 16 fetchable crates pinned exactly and 2 system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake build-tracer          # runs the check, then alr build from clean
Success: Build finished successfully in 14.40 seconds.   EXIT=0
$ cd engine/ada_tracer && alr -n clean && alr -n build --release
Success: Build finished successfully in 222.86 seconds.  EXIT=0
```

The local solve writes an ignored `engine/ada_tracer/alire/alire.lock`
(`git check-ignore` confirms it is untracked); `git status` shows no lockfile.

**Negative runs — manifest drift is detected** (target dir `/tmp/drift`,
manifest edited in place there):

```console
# under-pinned: the xmlada pin removed
check_tracer_solution: tracer solution has drifted from the manifest pins:
  - xmlada: solved 26.0.0 is not pinned in engine/ada_tracer/alire.toml (add xmlada = "=26.0.0")
EXIT=1

# loosened pin: libadalang = ">=26"
check_tracer_solution: tracer solution has drifted from the manifest pins:
  - libadalang: solved 26.0.0, but engine/ada_tracer/alire.toml pins '>=26' (want "=26.0.0")
EXIT=1

# pin naming a release the index cannot provide: libadalang = "=25.0.0"
check_tracer_solution: the manifest does not solve — a pin names a release the index cannot provide (see the missing dependency above)
EXIT=1
```

**Untested:** the Linux resolution is **not exercised here**. The pins are
platform-neutral for fetchable crates, and CI's tracer job is Ubuntu, but only
the macOS/aarch64 solve has been run; the Ubuntu solve and build remain to be
proven (the `make`/`libgmp` host detection in particular).

## F2 — the unrestricted gate now checks the complete source inventory

**Change.** `check_coverage.py` unrestricted mode derives the expected set
deterministically from the tree: **every `.adb` and `.ads` under every
`--library-root`**. Measured-but-extra files are reported, not failed. This is
strictly the on-disk inventory: the six roots hold 11 / 2 / 2 / 37 / 2 / 118
Ada files (172 total), and the report measures all 172 plus the generated
`libs/cli/config/aclida_cli_config.ads`. **Exempted:** generated
`config/*_config.ads` (outside the roots — machine-generated, not authored
source), and an explicit `--exclude NAME` for any genuinely uninstrumented pure
spec; today no root contains one, every spec is annotated and measured, so the
list is empty. (The prior gate only required one measured file per root, so a
report with six files passed — the rereview F2 defect.)

**Negative run — one real source missing:**

```console
$ python3 -c '... remove the <file name=...aclida-cli-help.adb> block ...'   # /tmp/cov-missing
$ uv run ... tools/check_coverage.py --xml-dir /tmp/cov-missing \
    --baseline tools/coverage_baseline.json --library-root libs/common/src ... --library-root libs/cli/src
check_coverage: the report is missing expected measured sources under the library roots: aclida-cli-help.adb
EXIT=2
```

**Positive run — the real report is complete:**

```console
coverage gate: 172 expected sources all measured; overall 81.45% fully covered (21160/25980) ...
```

The escape hatch is explicit and audited:

```console
$ ... --xml-dir /tmp/cov-missing --exclude aclida-cli-help.adb ...
coverage gate: 171 expected sources all measured; ...
EXIT=0
```

## A70 — coverage ratchet

**Change.** `tools/coverage_baseline.json` (committed) records the current
stmt+mcdc baseline: `overall_percent` 81.45 (fully 21160 / total 25980),
`partially_covered` 1513, `not_covered` 3307, and the per-file non-exempted
violation counts (90 files, 3728 total). `gmake report` runs the unrestricted
gate, which now also fails when the overall percentage drops below the baseline
or any file's violation count grows. `gmake coverage-baseline-update` rewrites
the baseline but refuses a regression with a clear message unless
`RESET=1` explicitly accepts it.

**Positive run — the current report holds the ratchet:**

```console
$ gmake coverage-baseline-update
coverage baseline written: tools/coverage_baseline.json — overall 81.45% fully covered, 90 files with non-exempted violations

$ gmake check-coverage       # and inside gmake report
gmake check-coverage COVERAGE_FILES=
... coverage gate: 172 expected sources all measured; overall 81.45% fully covered (21160/25980) at or above the baseline 81.45%; 90 files hold non-exempted violations, none grown
EXIT=0
```

**Negative runs:**

```console
# worse overall coverage (global fully_covered -100, not_covered +100)
$ uv run ... tools/check_coverage.py --xml-dir /tmp/cov-drop --baseline tools/coverage_baseline.json ...
coverage gate: ratchet regression against tools/coverage_baseline.json:
  - overall coverage dropped: 81.06% < baseline 81.45% (fully covered 21060/25980)
EXIT=1

# one file's violation count grew (aclida-cli-arguments.adb 22 -> 23)
$ uv run ... tools/check_coverage.py --xml-dir /tmp/cov-grow --baseline tools/coverage_baseline.json ...
coverage gate: ratchet regression against tools/coverage_baseline.json:
  - aclida-cli-arguments.adb: non-exempted violations grew 22 -> 23
EXIT=1

# end to end: gmake report aborts on the ratchet regression
$ gmake -o all-coverage -o validate-reqs-corpus -o trace-report -o requirements-doc -o prove-report \
    COVERAGE_XML=/tmp/cov-drop report
gmake check-coverage COVERAGE_FILES=
... coverage gate: ratchet regression ...
gmake[1]: *** [Makefile:385: check-coverage] Error 1
gmake: *** [Makefile:408: report-gate-coverage] Error 2
EXIT=2

# baseline update refuses to lower the floor
$ uv run ... --xml-dir /tmp/cov-drop --baseline /tmp/baseline-test.json --update-baseline ...
coverage baseline update refused: /tmp/baseline-test.json would get worse
  - overall coverage dropped: 81.06% < baseline 81.45% (fully covered 21060/25980)
re-run with RESET=1 (or --allow-regressions) to reset the baseline explicitly, accepting the regression as the new floor
EXIT=1
# ... and resets only when asked: --allow-regressions -> written, overall 81.06
```

**Docs.** `docs/architecture/02-constraints.md` (the claim the rereview cited)
now reads "Code-coverage target: 95% (a documented goal, ratchet-enforced
against `tools/coverage_baseline.json` ...)". The requirement sources
(`requirements/**`, `docs/requirements/03-non-functional.sdoc`) keep the 95%
goal; they are outside this batch's ownership and the requirement is a target,
not an enforcement claim.

## GATE (follow-up)

| # | Command | Raw result |
|---|---------|-----------|
| 1 | `gmake build-tracer` clean; `alr build --release` clean | both **exit 0**; no Ada compiler message |
| 1 | `gmake check-tracer-solution` | **exit 0** (positive); three drift cases **exit 1** (verbatim above) |
| 2 | `gmake test` | **exit 0** — cli 2163, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28; 0 failures/errors |
| 4 | `gmake format` + Ada diff | **exit 0**, diff clean |
| 4 | `gmake validate-reqs` | **exit 0** — 711 statements, 0 violations; trace 0 errors |
| 4 | `gmake trace-check` | **exit 2** — exactly the expected `llr_20_shell.32` |
| 4 | `gmake report` | **exit 0** (22m38s): `172 expected sources all measured; overall 81.45% ... at or above the baseline 81.45%`; `obligations: 9 of 19 need human review` |
| 2/3 | coverage negatives | missing source **exit 2**, overall drop **exit 1**, per-file growth **exit 1**, `report` over drop **exit 2** (verbatim above) |

`gmake signoff` / `requirements/signoffs.yaml` untouched; no merge, rebase or
push.

---

# Follow-up (A72)

Third attempt, addressing `W4-RB-rereview2.md` under human decision A72.
Commit **`bb05550`**.

## F1 — the drift check is now allowlisted and fails closed

**Change.** `tools/check_tracer_solution.py` no longer treats `origin: system`
as a blanket exemption. `tools/tracer_system_deps.txt` (new, committed next to
the checker) lists the **names only** of the system-origin crates the solution
is allowed to contain — `libgmp` and `make`, whose versions are host-detected
and legitimately differ between macOS and Linux. The comparison now:

* rejects any `origin: system` crate that is **not** in that list;
* rejects a listed system crate constrained to anything other than `*`;
* keeps rejecting a non-`system` crate that is not `=`-pinned at the solved
  version, and a pin absent from the solution.

The checker also gained `--solve-capture FILE` (read a captured
`alr with --solve` output instead of running it) and `--system-deps FILE`, so
the negative can be simulated without a real solver run.

**Negative run — an unlisted system dependency is drift** (real solve captured,
then a `frobnicator=1.2.3 (origin: system)` line doctored into the solution):

```console
$ (cd engine/ada_tracer && alr -n with --solve) > /tmp/solve-capture.txt
$ sed '/Dependencies (solution):/a\   frobnicator=1.2.3 (origin: system)' \
    /tmp/solve-capture.txt > /tmp/solve-doctored.txt
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-doctored.txt
check_tracer_solution: tracer solution has drifted from the manifest pins:
  - frobnicator: solved from the system but not in the allowlist (tools/tracer_system_deps.txt) — add it there (and pin it "*") if the host provides it
EXIT=1
```

**Positive run — the real solution (both system crates allowlisted):**

```console
$ python3 tools/check_tracer_solution.py
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0
$ gmake build-tracer        # runs the check first, then builds
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
Success: Build finished successfully in 2.47 seconds.   EXIT=0
```

## F2 — `coverage-baseline-update` only resets on `RESET=1` exactly

**Change.** `Makefile` `coverage-baseline-update` now guards the variable
before running the update, and passes `--allow-regressions` only when
`$(filter 1,$(RESET))` matches:

```make
coverage-baseline-update: ## Refresh tools/coverage_baseline.json (improvements only; RESET=1 to reset)
	if [ -n "$(RESET)" ] && [ "$(RESET)" != "1" ]; then
	  echo "coverage-baseline-update: RESET must be unset or exactly 1 (got '$(RESET)')" >&2
	  exit 2
	fi
	$(UVRP) python tools/check_coverage.py --xml-dir "$(COVERAGE_XML)" \
	    --baseline "$(COVERAGE_BASELINE)" --update-baseline \
	    $(if $(filter 1,$(RESET)),--allow-regressions) \
	    $(foreach root,$(COVERAGE_LIB_ROOTS),--library-root "$(root)")
```

**Negative runs — `RESET=0` and `RESET=yes` both refuse a regressed baseline**
(the report `/tmp/cov-drop` is 81.06% against the committed 81.45%; the real
baseline was not touched — `COVERAGE_BASELINE` points at a copy):

```console
$ gmake coverage-baseline-update RESET=0 COVERAGE_XML=/tmp/cov-drop COVERAGE_BASELINE=/tmp/baseline-a72.json
coverage-baseline-update: RESET must be unset or exactly 1 (got '0')
gmake: *** [Makefile:391: coverage-baseline-update] Error 2
EXIT=2

$ gmake coverage-baseline-update RESET=yes COVERAGE_XML=/tmp/cov-drop COVERAGE_BASELINE=/tmp/baseline-a72.json
coverage-baseline-update: RESET must be unset or exactly 1 (got 'yes')
gmake: *** [Makefile:391: coverage-baseline-update] Error 2
EXIT=2
```

Unset `RESET` still reaches the checker, which refuses the regression on its own:

```console
$ gmake coverage-baseline-update COVERAGE_XML=/tmp/cov-drop COVERAGE_BASELINE=/tmp/baseline-a72.json
coverage baseline update refused: /tmp/baseline-a72.json would get worse
  - overall coverage dropped: 81.06% < baseline 81.45% (fully covered 21060/25980)
re-run with RESET=1 (or --allow-regressions) to reset the baseline explicitly, accepting the regression as the new floor
EXIT=2
```

**Positive run — `RESET=1` explicitly resets:**

```console
$ gmake coverage-baseline-update RESET=1 COVERAGE_XML=/tmp/cov-drop COVERAGE_BASELINE=/tmp/baseline-a72.json
coverage baseline written: /tmp/baseline-a72.json — overall 81.06% fully covered, 90 files with non-exempted violations
EXIT=0
```

## GATE (A72)

| # | Command | Raw result |
|---|---------|-----------|
| 1 | `gmake check-tracer-solution` | **exit 0**; unlisted-system capture **exit 1** (verbatim above) |
| 1 | `gmake build-tracer` | **exit 0** (runs the check first) |
| 2 | `gmake check-coverage` | **exit 0** — `172 expected sources all measured; overall 81.45% ... at or above the baseline 81.45%` |
| 2 | `gmake test` | **exit 0** — 6 suites, 2163/311/182/87/90/28, 0 failures/errors |
| 2 | `gmake format` + Ada diff | **exit 0**, diff clean |
| 2 | `gmake validate-reqs` | **exit 0** — 0 violations, trace 0 errors |
| 2 | `coverage-baseline-update` | `RESET=0` and `RESET=yes` refuse (**exit 2**); unset refuses (**exit 2**); `RESET=1` resets (**exit 0**) |

`gmake signoff` / `requirements/signoffs.yaml` untouched; no merge, rebase or
push.

**Remains untested:** the Linux (Ubuntu) solver run under the pins, as before;
the A72 negatives use a captured solver output and a tampered report rather than
a real Ubuntu solve / real coverage regression.

---

# Follow-up (A73)

Fourth attempt, addressing `W4-RB-rereview3.md` under human decision A73.
Commit **`44f64a0`**.

## F1 — the solver-output parser fails closed

**Change.** `solve_versions()` in `tools/check_tracer_solution.py` no longer
skips lines it does not recognise inside `Dependencies (solution):`. The section
is located explicitly (exactly one header; `0` or `>1` is a hard failure), then
every non-blank line until the next section heading — or the end of the output
— must match the full dependency grammar
`name=version [(provider)] (origin: kind)`; the explicit `origin` is now part of
the match, so a line the tool changes shape can no longer be silently dropped.
A non-matching line, a duplicate dependency name, a repeated solution header, a
missing section and an empty section each fail with a message; the offending
line is quoted. The section terminator is the next heading (`_HEADING_RE`,
an unindented `...:` line) or the end of the captured output — never guessed.

**Negative run — an unexpected-format dependency line fails (quoting it):**

```console
$ (cd engine/ada_tracer && alr -n with --solve) > /tmp/solve-capture.txt
$ awk '{print} /^   adasat=26.0.0 /{print "weird-line-here"}' \
    /tmp/solve-capture.txt > /tmp/solve-weird.txt
$ sed -n '/Dependencies (solution)/,/Dependencies (graph)/p' /tmp/solve-weird.txt
Dependencies (solution):
   adasat=26.0.0 (origin: source_archive)
weird-line-here
   gnat=15.1.2 (gnat_native) (origin: binary_archive)
   ...
Dependencies (graph):
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-weird.txt
check_tracer_solution: unrecognised line in the 'Dependencies (solution):' section: 'weird-line-here' — the parser fails closed, so the solver-output format change is visible here
EXIT=1
```

**Negative run — an empty solution section fails:**

```console
$ sed -n '/Dependencies (solution)/,/Dependencies (graph)/p' /tmp/solve-empty.txt
Dependencies (solution):
Dependencies (graph):
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-empty.txt
check_tracer_solution: the 'Dependencies (solution):' section has no dependency lines — cannot verify the solution
EXIT=1
```

The missing-section case stays a hard failure too:

```console
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-nosec.txt
check_tracer_solution: the solver output has no 'Dependencies (solution):' section — cannot verify the solution
EXIT=1
```

**Positive runs — the real solve and the build:**

```console
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-capture.txt
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake check-tracer-solution
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake build-tracer
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
Success: Build finished successfully in 1.25 seconds.   EXIT=0
```

The A72 policy is unchanged by the stricter parser: a doctored unlisted system
dependency still fails (`frobnicator ... not in the allowlist`, exit 1).

## GATE (A73)

| # | Command | Raw result |
|---|---------|-----------|
| 1 | `gmake check-tracer-solution` | **exit 0**; `weird-line-here` capture **exit 1**, empty section **exit 1**, missing section **exit 1** (verbatim above) |
| 1 | `gmake build-tracer` | **exit 0** (runs the check first) |
| 2 | `gmake check-coverage` | **exit 0** — `172 expected sources all measured; overall 81.45% ... at or above the baseline 81.45%` |

`gmake signoff` / `requirements/signoffs.yaml` untouched; no merge, rebase or
push. **Remains untested:** the Linux (Ubuntu) solver run under the pins;
negative parser cases use captured solver output.

---

# Follow-up (A74)

Fifth attempt, addressing `W4-RB-rereview4.md` under human decision A74.
Commit **`b16b66c`**.

## Path taken: no structured Alire output exists; exact terminator

A74 asked first for a structured solve output. In `engine/ada_tracer`, the
installed **alr 2.1.0** offers none for the solved set:

```console
$ alr --format=JSON with --solve
ERROR: Command with does not support the --format switch
$ alr --format=JSON show --solve
ERROR: --format global switch is incompatible with --solve
$ alr --format=TOML show --solve          # and =YAML
ERROR: --format global switch is incompatible with --solve
$ alr --format=JSON show --tree           # and --graph
ERROR: --format global switch is incompatible with --tree
$ alr --format=BOGUS show ada_tracer
ERROR: Unknown argument in --format=BOGUS. Can be: JSON, TOML, YAML.
$ alr show --solve --jekyll
# emits the crate's YAML metadata; `dependencies:` are the manifest's direct
# constraints (e.g. `{crate: "adasat", version: "=26.0.0"}`), not the resolved
# solution, its versions or origins
```

So this follows A74's path 2. `tools/check_tracer_solution.py` now treats the
exact line `Dependencies (graph):` (or the end of the output) as the **only**
terminator of `Dependencies (solution):`; the header is matched with `==`
(not `startswith`). Every other non-blank line inside the section — including an
unindented heading-like one — must match the dependency grammar or the check
fails, quoting the line. The template of the real output was verified first:
its unindented headings are exactly `Dependencies (direct):`,
`Dependencies (solution):` and `Dependencies (graph):`, and the graph section
runs to the end.

**Negative run — Terra's invented heading must fail:**

```console
$ sed '/^Dependencies (graph):/i\Unexpected solver annotation:\n   frobnicator=1.2.3 (origin: source_archive)' \
    /tmp/solve-capture.txt > /tmp/solve-terra.txt
$ sed -n '/Dependencies (solution)/,/Dependencies (graph)/p' /tmp/solve-terra.txt | tail -6
   prettier_ada=26.0.0 (origin: source_archive)
   vss_text=26.2.0 (origin: git)
   xmlada=26.0.0 (origin: source_archive)
Unexpected solver annotation:
   frobnicator=1.2.3 (origin: source_archive)
Dependencies (graph):
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-terra.txt
check_tracer_solution: unrecognised line in the 'Dependencies (solution):' section: 'Unexpected solver annotation:' — the parser fails closed, so the solver-output format change is visible here
EXIT=1
```

**Negative runs — the other malformed captures still fail:**

```console
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-weird.txt
check_tracer_solution: unrecognised line in the 'Dependencies (solution):' section: 'weird-line-here' — the parser fails closed, so the solver-output format change is visible here
EXIT=1

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-dup.txt
check_tracer_solution: duplicate dependency 'adasat' in the 'Dependencies (solution):' section: '   adasat=26.0.0 (origin: source_archive)'
EXIT=1

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-empty.txt
check_tracer_solution: the 'Dependencies (solution):' section has no dependency lines — cannot verify the solution
EXIT=1

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-nosec.txt
check_tracer_solution: the solver output has no 'Dependencies (solution):' section — cannot verify the solution
EXIT=1

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-doctored.txt
check_tracer_solution: tracer solution has drifted from the manifest pins:
  - frobnicator: solved from the system but not in the allowlist (tools/tracer_system_deps.txt) — add it there (and pin it "*") if the host provides it
EXIT=1
```

**Positive runs:**

```console
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-capture.txt
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

# fresh solve (preamble, no lock) matches too
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-fresh.txt
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake check-tracer-solution
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake build-tracer
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
Success: Build finished successfully in 1.33 seconds.   EXIT=0
```

## GATE (A74)

| # | Command | Raw result |
|---|---------|-----------|
| 1 | `gmake check-tracer-solution` | **exit 0**; Terra heading+unpinned dep **exit 1**, weird **exit 1**, duplicate **exit 1**, empty **exit 1**, missing **exit 1**, unlisted system **exit 1** (verbatim above) |
| 1 | `gmake build-tracer` | **exit 0** (runs the check first) |

`gmake signoff` / `requirements/signoffs.yaml` untouched; no merge, rebase or
push. **Remains untested:** the Linux (Ubuntu) solver run under the pins;
negative parser cases use captured solver output.

---

# Follow-up (A76)

Sixth attempt, addressing `W4-RB-rereview5.md` under human decision A76.
Commit **`55cad0e`**.

## Change — origin allowlist + exact canonical row grammar

`tools/check_tracer_solution.py` now validates both the row shape and the origin:

* **Known origins.** The enum image in the alr 2.1.0 binary is
  `BINARY_ARCHIVEEXTERNALFILESYSTEMGITHGSVNSOURCE_ARCHIVESYSTEM`, so the allowed
  kinds are `binary_archive`, `external`, `filesystem`, `git`, `hg`, `svn`,
  `source_archive`, `system`. Any other value (e.g. `mystery_origin`) fails with
  the line quoted and the known set listed. The separate `system` allowlist
  (`tools/tracer_system_deps.txt`) is unchanged.
* **Exact canonical grammar.** The real alr output uses three leading spaces,
  `name=version`, an optional single `(provider)`, then `(origin: kind)`, with
  single spaces between (verified byte-for-byte: all 18 solution rows indent by
  exactly 3 spaces). The regex is now
  `^   ([A-Za-z0-9_]+)=(\S+) (?:\(([A-Za-z0-9_]+)\) )?\(origin: ([a-z_]+)\)$`,
  so tabs and extra spaces no longer match.

**Negative runs — `mystery_origin`, a tab-separated line and a double-space line:**

```console
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-mystery.txt
check_tracer_solution: unknown origin kind 'mystery_origin' in the 'Dependencies (solution):' section: '   adasat=26.0.0 (origin: mystery_origin)' — known origins: binary_archive, external, filesystem, git, hg, source_archive, svn, system
EXIT=1

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-tab.txt
check_tracer_solution: unrecognised line in the 'Dependencies (solution):' section: '\tadasat=26.0.0\t(origin:\tsource_archive)\t' — the parser fails closed, so the solver-output format change is visible here
EXIT=1

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-dblspace.txt
check_tracer_solution: unrecognised line in the 'Dependencies (solution):' section: '   adasat=26.0.0  (origin: source_archive)' — the parser fails closed, so the solver-output format change is visible here
EXIT=1
```

(The three capture variants replace the real `adasat` row in
`/tmp/solve-capture.txt`.)

**Earlier A72–A74 negatives still fail** (no regression): weird line, duplicate,
empty section, missing section, Terra's invented heading, and the unlisted
system dependency — each `EXIT=1` (A73/A74 verbatim, re-run).

**Positive runs:**

```console
$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-capture.txt
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ python3 tools/check_tracer_solution.py --solve-capture /tmp/solve-fresh.txt   # fresh solve, no lock
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake check-tracer-solution
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
EXIT=0

$ gmake build-tracer
check_tracer_solution: 16 fetchable crates pinned exactly and 2 allowlisted system crate(s) host-detected — solution matches the manifest
Success: Build finished successfully in 2.18 seconds.   EXIT=0
```

## GATE (A76)

| # | Command | Raw result |
|---|---------|-----------|
| 1 | `gmake check-tracer-solution` | **exit 0**; `mystery_origin` **exit 1**, tab **exit 1**, double-space **exit 1** (verbatim above) |
| 1 | `gmake build-tracer` | **exit 0** (runs the check first) |
| 1 | prior negatives re-run | weird/duplicate/empty/missing/Terra-heading/unlisted-system all **exit 1** |

`gmake signoff` / `requirements/signoffs.yaml` untouched; no merge, rebase or
push. **Remains untested:** the Linux (Ubuntu) solver run under the pins;
negative parser cases use captured solver output.

