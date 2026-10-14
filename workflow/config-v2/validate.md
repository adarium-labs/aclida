# config-v2 — validation report

Validator: validate-task worker (RUN / REPORT only — no code, test, doc or requirement
was edited). Feature branch `track2/config-v2`, HEAD `db16d7e`. Date 2026-10-12.

**Result: NOT fully green.** 8 of 10 requested gates pass; step 5 (`gmake format`
drift) and step 7 (`.pot` drift) fail. The SPARK flow error set is identical to the
`track2/w2-integration` baseline, so there is no proof regression. All raw command
logs are in `/tmp/validate-config-v2/`.

## Summary table

| # | Command | Exit | Counts / key output | Verdict |
|---|---------|------|---------------------|---------|
| 1a | `cd libs/cli && alr build` | 0 | Success 10.58 s; zero diagnostics from `src/` (only pre-existing `shared.gpr:3:09` project-load warning) | PASS |
| 1b | `cd libs/cli && alr build --release` | 0 | Success 21.77 s; same | PASS |
| 2 | `gmake test` | 0 | cli 2113/2113, docgen 311/311, style 182/182, reflow 87/87, common 90/90, aclida_terminal 28/28; all Failed Assertions 0 / Unexpected Errors 0 (total 2811) | PASS |
| 3 | `libs/cli/tests/scripts/run-all-backends.sh` | 0 | 5/5 backends (standard, wide_string, wide_wide_string, vss, uxstring) each 2113/2113, 0 failed, 0 unexpected; help-surface probe `rendered_bytes=91 help_layout=12 help_styles=1976` + negative probes ok on each; string-regex absence probe ok on each | PASS |
| 4a | `TERM=dumb tools/run_e2e.sh --all-backends` | 0 | 136 ok / 4 skip (paragraph_demo pinned to wide_string) / 0 FAIL; `help_demo` golden byte-identical | PASS |
| 4b | `TERM=xterm-256color tools/run_e2e.sh --all-backends` | 0 | 136 ok / 4 skip / 0 FAIL; pass set byte-identical to 4a | PASS |
| 5 | `gmake format && git diff --exit-code` | 1 | gnatformat rewrites 19 files (diff exit 1). Tree restored with `git checkout -- .` | **FAIL** |
| 6a | `gmake validate-reqs` | 0 | corpus 57 files 0 errors, 1 warning (`W-RS3` pre-existing, llr_1_cmd.yaml:319); migration 0 violations; trace 52 files 0 errors | PASS |
| 6b | `gmake trace-check` | 0 | 52 file(s): 0 error(s), 0 warning(s) | PASS |
| 6c | `gmake check-workflow` | 0 | 12 tasks, thin agents for 3 harnesses, /dev twins in step | PASS |
| 7 | `tools/i18n_extract/scripts/regen_pot.sh --check --no-build` | 1 | DRIFT — only `src/aclida-cli-help.adb` source references shift (+8 lines); no msgid change | **FAIL** |
| 8 | `gmake report` | 0 (retry 1) | coverage `stmt+mcdc` GNATcoverage FSF 26.2: **21005 / 25892 fully covered = 81.13 %** (86.97 % incl. 1512 partial); 6 traces; report generated; `obligations: 7 of 19 need human review`. First attempt failed (exit 2) on a shared termicap archive race, retry green | PASS |
| 9 | `tools/prove.sh cli -- -k --mode=flow` vs baseline `448ca2f` | 1 / 1 | Both exit 1 (expected, KI-039). Identical unique `(file, message)` error set: 0 feature-only, 0 baseline-only (301 unique / 1304 diagnostic lines by this parser on each side; worker had reported 943/300). Only 8 line-number shifts, same messages | PASS (no growth) |
| 10 | `.ai/.impl-lock` | — | Absent | PASS |

## Failure detail

### Step 5 — formatting drift (owner: implementation)

`gmake format` rewrote 19 tracked files; `git diff --exit-code` returned 1. The tree
was restored immediately with `git checkout -- .` and is clean at HEAD. `git diff
--numstat` before restore:

```
3	9	libs/cli/src/aclida-cli-commands-root_command.adb
1	2	libs/cli/src/aclida-cli-errors.adb
5	13	libs/cli/src/aclida-cli-help-builder.adb
4	6	libs/cli/src/aclida-cli-help-list_layout.adb
22	38	libs/cli/src/aclida-cli-help-renderer.adb
4	9	libs/cli/src/aclida-cli-help.adb
8	8	libs/cli/src/aclida-cli-help.ads
2	2	libs/cli/src/aclida-cli-i18n.adb
10	7	libs/cli/src/aclida-cli-i18n.ads
3	7	libs/cli/src/aclida-cli-suggestions.adb
3	2	libs/cli/src/aclida-cli-suggestions.ads
1	1	libs/cli/src/aclida-defaults.adb
1	1	libs/cli/src/aclida-defaults.ads
2	4	libs/cli/tests/src/aclida-cli-help-test_seam.adb
1	2	libs/cli/tests/src/aclida-cli-help-test_seam.ads
1	2	libs/cli/tests/src/aclida_error_styles_tests.adb
1	3	libs/cli/tests/src/aclida_help_configuration_tests.adb
1	2	libs/cli/tests/src/aclida_scoped_constraints_tests.adb
2	3	libs/cli/tests/src/aclida_suggestion_policy_tests.adb
```

Notable classes: missing final newline in `aclida-defaults.adb` and
`aclida-cli-suggestions.adb` (`\ No newline at end of file`); parameter-list and
`with`-aspect reflow (`aclida-cli-i18n.ads`, `aclida-cli-help.ads`); aggregate
reflow. The drift is in feature-touched files, i.e. feature-attributable. Full diff:
`/tmp/validate-config-v2/05-format.txt`.

### Step 7 — `.pot` drift (owner: implementation)

The committed `libs/cli/po/aclida_cli.pot` is stale relative to a fresh emission. The
24 changed lines are all `#:` source references in `src/aclida-cli-help.adb`
(e.g. committed `:491/:528` vs fresh `:499/:536`, a uniform +8 shift); **no msgid or
msgstr changes** (`228 framework entries, 30 application-catalogue sites`). This looks
like the `.pot` was regenerated before a later ~8-line change to
`aclida-cli-help.adb` (the translator-activation move) and not regenerated after. Full
diff: `/tmp/validate-config-v2/07-pot-check.txt`.

Path note: the task prompt cites `libs/cli/scripts/regen_pot.sh`; that path does not
exist — the script lives at `tools/i18n_extract/scripts/regen_pot.sh` (which supports
`--check` and `--no-build`). The check above used the real path.

## Step 8 detail (retry)

First `gmake report` exited 2 in `coverage-test` for `libs/style/tests`: undefined
`termicap__*` symbols and `ranlib: archive member 'termicap-clipboard-io.o' not a
mach-o file`. The shared sibling archive
`/Users/heziode/workspaces/Ada/termicap/lib/libTermicap.a` was being rewritten at the
same minute (23:59) by another worktree, so the link raced a partial archive. Re-ran
(the task allows up to 3 tries): retry 1 exited 0. Coverage counts (from
`reports/report/evidence.json`): total lines of relevance 25892, fully covered 21005,
partially 1512, not covered 3375 → 81.13 % full / 86.97 % incl. partial.

## Step 9 detail

Command on both trees: `tools/prove.sh cli -- -k --mode=flow` (gnatprove
`-P aclida_cli.gpr --no-subprojects -k --mode=flow`). Both fail on the known
KI-039 SPARK-legality errors (cli does not pass proof yet), which is the expected
baseline. Parser: `^<file>.ad[bs]:<line>:<col>: <kind>: <message>$`, keyed on
`(file, message)`.

- feature `db16d7e`: 1304 diagnostic lines, 301 unique `(file, message)`.
- baseline `448ca2f` (scratch worktree, removed afterwards): 1304, 301.
- feature-only pairs: **0**; baseline-only pairs: **0**.
- the 8 `(file, line, col)` differences are all pure line-number moves carrying the
  same messages (`aclida-cli-commands-root_command.{adb,ads}`,
  `aclida-cli-help-builder.adb`, `aclida-cli-help-renderer.ads`).

So the flow error set does not grow. (The prove worker's 943/300 figures differ in
absolute counts, but the unique set is unchanged in both readings.)

## Supplementary checks (feature validate spec §8)

- `grep -rn "Aclida.Defaults.Config\|Help_Styles_Configuration\|String_Default_Func\|Defaults_Category\|_Default'Access\|Max_Completion_Items\|Max_Display_Suggestions" libs/ docs/guide`:
  no match for any removed **Aclida.Defaults** name. The broad `_Default'Access`
  alternative matches ~40 AUnit registration sites such as
  `Test_Terminal_Width_Variable_Default'Access` — test-routine names, not accesses to a
  removed `Aclida.Defaults` function. False positives of the pattern only.
- `grep -rn "llr_19_config\.[5679]" libs/cli/tests/src`: only the new §4 suites
  (`aclida_help_configuration_tests`, `aclida_error_styles_tests`,
  `aclida_unified_defaults_tests`) and their `.ads` header comments.
- `Aclida.Defaults` spec declares only the surviving surface (Terminal_Width +
  resolver, layout/threshold constants, exit codes); no record, access-to-function,
  default-text function or style palette. llr_19_config.1 review evidence holds.

## Requirements status (validate.md output step)

Not executed. The task prompt forbids editing requirements ("you never fix code, tests
or requirements"), and `plan.md` §2.2 reserves status moves to the orchestrator at
merge. Current statuses:

- still `approved` (would move to `implemented`): `llr_19_config` .1–.11, .13, .14;
  `llr_16_i18n` .4, .6, .7; `llr_12_help` .15, .22; `llr_9_val` .5;
  `llr_15_diagnostics` .8.
- already `implemented`: `hlr_6_cli_env_config` .3; `llr_13_help_topics` .6;
  `llr_19_config` .12.

## Open item for the human gate

`gmake report` prints `obligations: 7 of 19 need human review`. These are the global
review obligations (REVIEW rows in `reports/report/src/traceability.md`), not
config-v2 code failures; they are the human acceptance the merge decision rests on.

## Re-run after implementation follow-up

Implementation follow-up worker, date 2026-10-12, branch `track2/config-v2`. The two
implementation-owned failures (step 5 format drift, step 7 `.pot` drift) are fixed;
the previously green gates were re-run to confirm no regression. Fix commits:

- `61e2c18` — `style(cli): apply gnatformat to config-v2 touched sources`
- `50c7704` — `chore(i18n): regenerate po/aclida_cli.pot source references`

| # | Command | Exit | Counts / key output | Verdict |
|---|---------|------|---------------------|---------|
| 5 | `gmake format && git diff --exit-code` | 0 | no rewrite on re-run; working tree clean | PASS |
| 7 | `tools/i18n_extract/scripts/regen_pot.sh --check --no-build` | 0 | `libs/cli/po/aclida_cli.pot is up to date` (228 framework entries, 30 application-catalogue sites) | PASS |
| 1 | `cd libs/cli && alr build` | 0 | Success 10.46 s; zero compiler messages from `src/` (only pre-existing `shared.gpr:3:09` project-load warning) | PASS |
| 2 | `gmake test` | 0 | cli 2113/2113, docgen 311/311, style 182/182, reflow 87/87, common 90/90, aclida_terminal 28/28; all Failed Assertions 0 / Unexpected Errors 0 | PASS |
| 6b | `gmake trace-check` | 0 | 52 file(s): 0 error(s), 0 warning(s) | PASS |

### Step 5 — format drift resolved

`gmake format` rewrote 19 tracked files (the same set the first validate run listed:
17 shown by `git diff -w`, plus the two missing-final-newline files
`aclida-defaults.adb` and `aclida-cli-suggestions.adb`). The change was verified
whitespace/newline-only with a token check: after removing all whitespace, every file
is byte-identical to its `HEAD` version, and the ordered sequence of Ada string
literals is unchanged (guards against whitespace edits inside string contents). No
semantic change, so the whole formatted set was committed in `61e2c18`. A second
`gmake format` is a no-op and `git diff --exit-code` is 0.

### Step 7 — `.pot` drift resolved

Regenerated with `tools/i18n_extract/scripts/regen_pot.sh --no-build`, committed in
`50c7704`. The diff is 141 added / 141 removed lines and every changed line is a `#:`
source-reference line (including the `#  #:` commented reference blocks); no `msgid`,
`msgstr` or `msgctxt` line changes. After the format commit the line shifts span
`aclida-cli-help.adb`, `aclida-cli-help-builder.adb`, `aclida-cli-help-renderer.adb`,
`aclida-cli-help-list_layout.adb`, `aclida-cli-errors.adb` and
`aclida-cli-commands-root_command.adb` (the first validate run saw only the
`aclida-cli-help.adb` shift because that run predated the format commit).
`--check --no-build` now exits 0.

### Verdict

Both implementation-owned failures are fixed and all five recorded gates are green.
Steps 1b, 3, 4a/4b, 6a, 6c, 8, 9 and 10 were not re-run here (they were green on the
first pass and the only source change since was whitespace reflow plus `.pot` comment
lines); the implementation follow-up is complete.
