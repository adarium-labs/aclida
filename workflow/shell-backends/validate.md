# shell-backends — validate report (validate task)

Feature slug `shell-backends`, branch `track2/shell-backends`, base `bbd77b6`
(merge `e777999` present; integration baseline branch `track2/w2-integration` HEAD
`9bb143a`). Validated at HEAD `9d1de8a` + the one requirements edit of this task
(`meta.status: implemented` on `llr_20_shell.32` and `.39`–`.49`).

This task RAN and REPORTED; it fixed nothing. No source, test, doc or formatting
file was edited. The only committed changes are the twelve `meta.status`
transitions and the regenerated `docs/requirements-migration-map.md`.

## 1. Results table

| # | Command | Exit | Key counts |
|---|---|---|---|
| 1a | `cd libs/cli && alr build` | 0 | 0 compiler messages (`-gnatwe`); only the pre-existing `shared.gpr:3:09: warning: there are no sources of language "Ada" in this project` |
| 1b | `cd libs/cli && alr build --release` | 0 | 0 compiler messages; same `shared.gpr` note |
| 2 | `gmake test` | 0 | 2892 ASSERTIONS / 0 failed / 0 unexpected — cli 2194, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh` | 0 | standard, wide_string, wide_wide_string, vss, uxstring — 2194/2194 each, 0 failed / 0 unexpected; help-surface, string-regex and execution-context probes pass on each |
| 4a | `TERM=dumb tools/run_e2e.sh --all-backends` | 0 | 141/141 scenarios `ok`, 0 `not ok`; `custom_shell` golden `ok` on all five backends |
| 4b | `TERM=xterm-256color tools/run_e2e.sh --all-backends` | 0 | 141/141 scenarios `ok`, 0 `not ok`; `custom_shell` golden `ok` on all five backends |
| 5 | `gmake format && git diff --exit-code` | 0 / 1 | no formatting drift; the only diff is the deliberate `llr_20_shell.yaml` edit (see §3) |
| 6a | `gmake validate-reqs` | 0 | 722 statements (hlr 117, llr 605); approved=43, draft=4, implemented=675; 0 violations |
| 6b | `gmake trace-check` | 0 | 52 file(s): 0 error(s), 0 warning(s) |
| 6c | `gmake trace-check-code` | 0 | 52 file(s): 0 error(s), 0 warning(s) |
| 6d | `gmake trace-check-proof` | 0 | 52 file(s): 0 error(s), 0 warning(s) |
| 6e | `gmake check-workflow` | 0 | 12 tasks, thin agents for 3 harnesses, `/dev` twins in step |
| 7 | `tools/i18n_extract/scripts/regen_pot.sh --check --no-build` | **1** | **DRIFT** — `libs/cli/po/aclida_cli.pot` (see §2) |
| 8 | `gmake report` | **2** | **FAILED** at `coverage-test` (see §2); overall coverage obtained separately, see §4 |
| 9 | `tools/prove.sh cli -- -k --mode=flow` | 1 | unique (file, message) errors = **300** (also 300 on the prove baseline); at the guard, 0 new |
| 10 | `.ai/.impl-lock` | — | **absent** |

Steps 6b and 6c first failed with an Alire race in `engine/ada_tracer`
(`ERROR: file ".../alire/tmp/alr-zwum.tmp" could not be deleted` /
`ERROR: file "alire" not found`) when launched in parallel; re-run sequentially per
the race rule (1 re-run each) they exit 0 as tabled.

## 2. Failures (verbatim)

### 2.1 Step 7 — i18n `.pot` drift (`regen_pot.sh --check --no-build`, exit 1)

```
shared.gpr: warning: there are no sources of language "Ada" in this project
i18n_extract:  229 framework entries,  30 application-catalogue sites
regen_pot.sh: DRIFT — libs/cli/po/aclida_cli.pot differs from a fresh emission:
--- /Users/heziode/.paseo/worktrees/17iq30tk/track2-shell-backends/libs/cli/po/aclida_cli.pot	2026-10-13 00:10:37
+++ /Users/heziode/.paseo/worktrees/17iq30tk/track2-shell-backends/libs/cli/po/aclida_cli.pot.1FvPIK	2026-10-13 12:14:23
@@ -708,7 +708,7 @@
 msgid "value '{0}' is not of the type '{1}'"
 msgstr ""
 
-#: src/aclida-cli-completion-shells-registry.adb:192 src/aclida-cli-types-constrained-booleans.adb:17 src/aclida-cli-types-constrained-enumerations.adb:894 src/aclida-cli-types-constrained-strings.adb:354
+#: src/aclida-cli-completion-shells-registry.adb:201 src/aclida-cli-types-constrained-booleans.adb:17 src/aclida-cli-types-constrained-enumerations.adb:894 src/aclida-cli-types-constrained-strings.adb:354
 msgctxt "error"
 msgid "value '{0}' is not one of the allowed values: {1}"
 msgstr ""
```

Deterministic (re-run: same exit 1, same single hunk). **Owner: `prove`** — the
prove commit `9d1de8a` added nine source lines above the message
(`I18n_Calls.Tr_Template` moved `192` → `201` in
`libs/cli/src/aclida-cli-completion-shells-registry.adb`) without refreshing the
catalogue. Message identity did not change (line-reference comment only); the fix
is a `regen_pot.sh` refresh. Note `workflow/shell-backends/questions.md` A81 claims
`regen_pot.sh --check --no-build` was "up to date" at implementation (`1a612ea`);
it became stale at `9d1de8a`.

### 2.2 Step 8 — `gmake report` (exit 2), coverage-test build of `libs/cli`

```
   [Ada]          aclida_help_examples_tests.adb
aclida_help_examples_tests.adb:102:11: warning: array aggregate using () is an obsolescent syntax, use [] instead [-gnatwj]

   compilation of aclida_help_examples_tests.adb failed

gprbuild: *** compilation phase failed
ERROR: Command ["gprbuild", "-s", "-j0", "-p", "-P", "/Users/heziode/.paseo/worktrees/17iq30tk/track2-shell-backends/libs/cli/tests/aclida_cli_tests.gpr", "-g", "-O0", "-m2", "--src-subdirs=gnatcov-instr", "--implicit-with=/Users/heziode/.paseo/worktrees/17iq30tk/track2-shell-backends/obj/gnatcov-rts/share/gpr/gnatcov_rts.gpr"] exited with code 4
ERROR: Compilation failed.
gmake: *** [Makefile:322: coverage-test] Error 1
```

The file is unrelated to the feature and unmodified by it
(`git diff bbd77b6..HEAD -- libs/cli/tests/src/aclida_help_examples_tests.adb` is
empty): under the instrumented `-gnatwe` build, `-gnatwa`'s obsolescent-aggregate
warning is promoted to an error. It blocks the whole `all-coverage` prerequisite,
so `reports/report/` was **not** produced by `gmake report` (`gmake report` never
reached `vreport generate`). This is the integration-ordering issue the task
flagged: the branch contains `e777999` (which added `-gnatwe` to the test crates)
and predates the W4-RB coverage ratchet, which is not in this branch
(`tools/coverage_baseline.json` is absent here and exists only from `d98e132` on
`track2/w2-integration`).

As a diagnostic only (no source edit), the cli suite was instrumented and built
with Ada warnings-as-errors cleared for that one build
(`gprbuild ... -cargs:ada -gnatwn`), the 2194-test binary ran with
`GNATCOV_TRACE_FILE`, its 67 SIDs were collected, and the consolidated
`gnatcov coverage --level=stmt+mcdc` XML was produced. `vreport generate` was then
run by hand and wrote `reports/report/` (exit 0; "obligations: 11 of 19 need human
review"). The coverage number in §4 comes from that diagnostic build; the oracle
build itself is red.

## 3. Formatting

`gmake format` exited 0 and touched no tracked content. `git diff --exit-code`
returns 1 solely because of this task's required `requirements/llr/llr_20_shell.yaml`
edit (twelve `status: approved` → `status: implemented`, lines for `.32` and
`.39`–`.49`) plus the regenerated `docs/requirements-migration-map.md`. There is no
formatting drift, so no `git checkout -- .` was run.

## 4. Coverage (`stmt+mcdc`) vs the integration baseline

Diagnostic consolidated run (all six `COVERAGE_CRATES`):

| Fact | This branch `9d1de8a` | `track2/w2-integration` HEAD `9bb143a` (baseline) |
|---|---|---|
| level | stmt+mcdc | stmt+mcdc |
| overall_percent | **81.54 %** | **81.45 %** |
| total_lines_of_relevance | 26355 | 25980 |
| fully_covered | 21490 | 21160 |
| partially_covered | 1531 | 1513 |
| not_covered | 3334 | 3307 |
| files with non-exempted violations | 93 | 92 (from the baseline JSON) |

**Overall coverage does not drop: 81.54 % vs 81.45 %, +0.09 pp.** The feature's new
units are present only here (no `…shells-backend.adb`, `…builtins.adb`,
`…registry.adb` in the baseline and no feature registry in its violation map), so
the per-file ratchet cannot be compared for them. Their non-exempted violations in
this run are:

```
aclida-cli-completion-shells-backend.adb: 17
aclida-cli-completion-shells-builtins.adb: 6
aclida-cli-completion-shells-registry.adb: 4
aclida-cli-completion-shells-detect.adb: 14   (baseline had 28 for the pre-feature file)
aclida-cli-completion-install.adb: 18         (baseline had 5 for the pre-feature file)
```

Modules the feature edited but did not create (`…shells.adb` 7 vs baseline 9,
`…engine.adb` 49 vs 49) do not regress. Caveat: the diagnostic build, not the
oracle, produced these numbers; the report gate (`gmake report` → `report-gate-coverage`
does not exist on this branch) remains red for the compile reason in §2.2.

## 5. Prove flow-set guard

`tools/prove.sh cli -- -k --mode=flow` exits 1 (KI-039 is pre-existing). Extracting
every console `error:` line and taking the set of `(file, first message line)`
yields **300** unique errors (1303 raw error lines), identical to the prove task's
count and at the "must not grow beyond 300" boundary — 0 new. The prove task
reports NEW = 0 / GONE = 0 against its `0a66e1f` baseline scratch worktree (that
worktree no longer exists, so this run independently confirms the count only).

## 6. Unproved checks of the feature's units (verbatim from `workflow/shell-backends/prove.md`, §3)

### `Aclida.CLI.Completion.Shells.Backend` (`SPARK_Mode => On` bodies)

Proved: `Matches_Name` (1 check), `Is_Version_Supported`, `Version_Meets_Minimum`,
`Parse_Major_Minor` (28 checks), `Digit_Value` (2), `Aliases`, `Reload_Hint`,
`Unsupported_Message`, `Shell_Backend`, plus the abstract declarations.

Unproved (medium):

- `Generate_Install_Instructions` — 0/7 checks. The seven `precondition might
  fail` at `aclida-cli-completion-shells-backend.adb:162-168` are the anystrings
  `&` preconditions inside the default install-instructions convenience. This
  body is generation/formatting text and outside the `proof`-verified LLR
  surface; the named totals are proved above.
- Termination hints (`implicit aspect Always_Terminates ... might be
  nonterminating`) on `Matches_Name`, `Is_Version_Supported`,
  `Generate_Install_Instructions` for the dispatching calls to the abstract
  primitives `Name`, `Aliases`, `Minimum_Version`, `Display_Name`,
  `Usage_Example`. The concrete built-ins are total; the abstract interface has
  no body to inspect, so the obligation is an interface property, not a code
  defect.

### `Aclida.CLI.Completion.Shells.Registry` (`SPARK_Mode => On` declarations)

Proved: `Find` (1 check), `Length`, `Shell_Backend_Handle`,
`Shell_Backend_Registry`, `Registry_Results`, and the formal-vector
instantiation itself.

Unproved (medium):

- `Element` — 0/2. The two checks are the container `Element` precondition
  (`aclida-cli-completion-shells-registry.adb:171:35: medium: precondition might
  fail`) and the handle null-exclusion
  (`:171:70: medium: null exclusion check might fail`) — the formal-vector
  invariant that every stored handle is non-null. Discharging the null
  exclusion needs either a type invariant/predicate that survives
  `Append` (attempted; it only moves the obligation into `Register` and adds a
  runtime predicate, so it was rejected) or a SPARK-legal non-null store, which
  the container's default-initialised element type cannot provide. The `Pre`
  contract itself is declared and callers must satisfy it.
- `Register` — 4/12. The eight unproved are `discriminant check might fail`
  (the variant `Result_Type` `out` parameter), the anystrings `To_Lower`/`&`
  preconditions in the collision message, and the container `Append`
  precondition (`:138:28`).
- `Registry_Results.Get_Error` / `Get_Value` — 0/1 each, from the
  `Aclida.Results` generic instantiation (`aclida-results.adb:18/23`).
- Container equivalence lemmas — `spark-containers-parameter_checks.ads:32/37/42`
  (`postcondition might fail`) because the handle `"="` body is
  `SPARK_Mode => Off`: access equality is not in SPARK, so the
  reflexive/symmetric/transitive lemmas cannot be discharged from the body.
- `Find` termination hint for the dispatching `Matches_Name` call.

### `Aclida.CLI.Completion.Shells.Detect`

Declared `SPARK_Mode => Off` (documented Non-SPARK unit: it reads the process
environment and builds the probe list). Nothing analysed; no obligation.

## 7. Findings (from trace and report)

- Trace gates are green; `gmake validate-reqs` reports 0 violations and 0
  `status_note` gaps. The twelve feature statements are now `implemented` and the
  migration map reflects it (`FUNC-SHELL-009` → `implemented`).
- Open item for the reviewer: the 11 "obligations need human review" of the
  rendered report, the `.pot` drift (§2.1) and the coverage harness failure (§2.2).
- No untagged routine or unresolved `implemented_by` surfaced in the trace output.

## 8. Verdict

**Not worker-passed.** Eight of ten steps are green; two are red:

1. Step 7 `.pot` stale line reference — owner `prove`/`i18n`, mechanical refresh.
2. Step 8 `gmake report` blocked by an unrelated `-gnatwe` × obsolescent-aggregate
   error in `libs/cli/tests/src/aclida_help_examples_tests.adb` (integration-ordering,
   not a feature regression). Overall coverage, measured diagnostically, is
   **81.54 %** and does **not** drop below the 81.45 % integration baseline.

No open `questions.md` entry; the human merge gate rests with the reviewer.
