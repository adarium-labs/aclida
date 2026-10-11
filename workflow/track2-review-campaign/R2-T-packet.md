# R2-T packet — real tests for the statements R2 left without honest evidence (A37, A38, A40)

Worker: fresh context, ONE attempt. Workspace `~/.paseo/worktrees/17iq30tk/track2-r2-t`, branch
`track2/r2-t` created from `track2/r2-retag` at `bf625a8` (R2b/R2c groups A-D merged; `gmake
trace-check` lists exactly the 11 statements below as E-TRACE-UNCOVERED).

## GOAL

Every statement below gets at least one test that exercises the stated behavior through the
public API, asserts the outcome the requirement TEXT specifies (not the current output copied
back), carries a routine-level `--@covers <id>` tag, and would FAIL if the behavior were removed.
At the end `gmake trace-check` reports 0 errors except `llr_20_shell.32` (A39: the API does not
exist yet — leave it uncovered and say so; do not waive it).

## ITEMS

1. `llr_3_hooks.7` — `On_Initialize` runs once per invocation, before `On_Pre_Parse` and any
   parsing / validation / command-specific hook, and even when the command line is empty or
   invalid. Spy hooks recording order; three `Run`s: valid argv, empty argv, invalid argv (unknown
   option / unknown subcommand). (B and D both dropped their over-broad tags: no test runs it.)
2. `llr_8_parse.7` — sub-command vs positional priority: build a command that has BOTH a
   subcommand `x` and a positional argument, pass `x`, assert the subcommand is selected (and the
   documented behavior for a non-matching token). Then retag the 25 routines of
   `aclida_delimiter_dispatch_tests.adb` that cite `llr_8_parse.7` without creating that conflict
   (narrowest honest id or `none: <reason>`).
3. `llr_8_parse.15` — FIRST amend the statement (A38): `--help` is global (accepted before / after
   nested subcommands), `--version` is ROOT-ONLY (matches the code and
   llr_21_command_ir_json_dump.18 / .20); user-declared root global flags are accepted after
   nested subcommands. Add a `meta.decision` citing A38. Then tests: a user global flag and `--help`
   before and after a nested subcommand; `--version` on the root succeeds and after a subcommand is
   rejected (or whatever the amended text states).
4. `llr_21_command_ir_json_dump.10` — read the statement, assert it on a dumped IR.
5. `llr_17_env.12`, `.13`, `.16`, `.25` — standalone typed env-var binding behaviors: read each
   statement and test it through the public env API (`aclida_typed_env_vars_tests.adb` is the
   natural home).
6. `llr_6_execution_context_narrow.11` — read the statement, test it.
7. `llr_6_execution_context_narrow.4` (A40) — NEGATIVE COMPILE PROBE: a program calling the
   removed `Get_Option (Ctx, Name)` (name-based lookup) must be rejected by the compiler, with a
   precise marker, in the style of `libs/cli/tests/probe_help_surface/` +
   `libs/cli/tests/scripts/check_help_surface.sh` (and the W3-RB string-regex probe); wire it into
   `run-all-backends.sh` after the AUnit run. The trace tag goes on a companion AUnit routine that
   states the probe exists and exercises the captured-handle path positively (A6 precedent).
8. `llr_7_exit_codes.12` — a pinned narrow-width rendered section whose assertion is identical on
   every backend (exact expected text in the test, run by `run-all-backends.sh` — ALL FIVE).
9. `Split_By_Delimiter ("")` vs `llr_8_parse.49` — write the test the statement implies. If it
   FAILS against the current code: CODE DEFECT (rule 3).
10. `llr_20_shell.34` text amendment: the statement is `implemented_by` the environment-based
    detection (`Shells.Detect`) but no clause describes it. Read the code and add the clause that
    states what detection does and when it applies (consistent with the single-positional
    selection rule already in the text), `meta.decision` "R2c ruling: statement did not describe
    its implemented detection". Then retag `Test_Detect_Via_Zsh_Version` /
    `Test_Detect_Via_Bash_Version` (`aclida_completion_tests.adb`) to `llr_20_shell.34` if they
    now verify the new clause.

## RULES

1. Tests and requirement text only (items 3 and 10): no library change. Do NOT touch the nine
   config-v2 files (`aclida_unified_defaults_tests.adb`, `aclida_suggestions_tests.adb`,
   `aclida_help_facade_tests.adb`, `aclida_help_tests.adb`, `aclida_help_topic_tests.adb`,
   `aclida_parse_diagnostics_tests.adb`, `aclida_error_tests.adb`,
   `aclida_completion_runtime_tests.adb`, `aclida_cli_tests.adb`) — use another file or a new
   one (registered in the suite tree).
2. Each new test: say in the report which code line / behavior removal it detects.
3. If a new test FAILS against the current code, the CODE is defective: do NOT weaken the test and
   do NOT change the library — keep the failing test out of the commit (verbatim in the report),
   report it at the head of your final message under `CODE DEFECT:`, finish the other items.
4. No `Assert (True…)`, no assertion that cannot fail, no swallowed exception, no
   `Assert (False, …)`-after-call expected-exception pattern without the exception being raised.
5. Requirements: edit only the statements named in items 3 and 10; never write
   `requirements/signoffs.yaml` or run `gmake signoff`.
6. SERENA FIRST: `activate_project` with `/Users/heziode/.paseo/worktrees/17iq30tk/track2-r2-t`,
   then `initial_instructions`; use `get_symbols_overview`, `find_symbol`,
   `find_referencing_symbols`, symbol / content edits and `get_diagnostics_for_file` for all code
   work; plain tools only for builds, git, scripts.
7. Ada conventions (gitignored, read-only):
   `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md` and
   `ada-lessons-learned.md` next to it. `String_Type` only. Declare expression functions before
   the contracts that call them. Format only the lines you change.

## GATE (results into `workflow/track2-review-campaign/R2-T-report.md`)

1. `cd libs/cli/tests && alr build` — zero errors, no new warning in touched files.
2. `gmake test` — 0 failures / 0 errors.
3. `libs/cli/tests/scripts/run-all-backends.sh` — ALL FIVE backends, plus the help-surface,
   string-regex and the new narrow.4 probes.
4. `gmake trace-check` — only `llr_20_shell.32` remains (state it); `gmake validate-reqs` green.
5. Report: per item — routines added / retagged with tags, the defect each would catch, any
   `CODE DEFECT:` verbatim, raw gate counts.

Commit on `track2/r2-t` (Conventional Commits, no Co-Authored-By trailer); never merge, rebase or
push.
