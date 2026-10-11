# W3 remediation packet — test-integrity batches W3-RA … W3-RG (A26, A27)

Common body for seven codeur-pi workers; each takes ONE batch (named in its prompt). Each batch
has its own worktree and branch `track2/w3-r<x>` created from `track2/w2-integration` at
`f0f3743`. ONE attempt per batch.

Inputs: `workflow/track2-review-campaign/W3-triage.md` (your batch's rows), the reviewer reports
`W3-review-{terra,sol,opus}.json` (evidence, file:line, suggested fix), `W3-census.md`
(mechanical hit lists) — all readable with `git show track2/w3-review:<path>`; the LLRs
(`requirements/llr/*.yaml`); the code under test (`libs/cli/src/`).

## GOAL

Every test touched by your batch becomes trustworthy evidence for the requirement it cites: it
exercises the behavior through the public API, asserts the requirement's expected outcome (not
the current output copied back), and FAILS if the behavior is removed.

## RULES (all batches)

1. Tests first and only: edit `libs/cli/tests/src/**` (and, for W3-RB only, the compile-probe
   assets below). No library code, no requirement, no doc change — EXCEPT a `--@covers` tag
   correction (retag to the requirement the test really exercises; never drop the only test of a
   requirement without adding the real one).
2. For each strengthened or new test, show it would fail on a plausible defect (say which code
   line / behavior removal it detects). If a strengthened test FAILS against the current code,
   the CODE is defective: do NOT weaken the test and do NOT change the library — STOP that item,
   keep the failing test out of the commit (put it in your report verbatim), and report it at the
   head of your final message under `CODE DEFECT:` with the evidence; finish the other items.
3. No `Assert (True…)`, no assertion that cannot fail, no `pragma Unreferenced` on a result you
   should check, no expected-exception test that passes without the exception (an
   `Assert (False, "expected …")` after the call), no swallowed exception.
4. Keep test ids / routine names unless a rename is needed for honesty (say so); register every
   new routine in its suite; keep the `--@covers` tags precise (routine-level).
5. SERENA FIRST: `activate_project` with YOUR worktree path, then `initial_instructions`; use
   `get_symbols_overview`, `find_symbol`, `find_referencing_symbols`, symbol / content edits and
   `get_diagnostics_for_file`; plain tools only for builds, git, scripts.
6. Ada conventions (gitignored, read-only):
   `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md` and
   `ada-lessons-learned.md` in the same directory. `String_Type` only. Format only the lines you
   change.

## BATCHES

- **W3-RA** — T3-C1 (opus:F1): `aclida_typed_relationships_tests.adb`. Rewrite the 16
  `Assert (True)` routines as OUTCOME tests through `Root.Add_Constraint` (or the scoped
  constraint API) + a parse / `Run`: each relationship and value helper with its satisfied AND
  violated case, asserting the exit code and the diagnostic. Must include `Implies`
  (llr_9_val.3, violated path), every integer helper (`When_Less_Than_Requires`,
  `When_Greater_Than_Requires/Forbids`, `When_In_Range_Requires/Forbids`), `Co_Occurring` with
  partial presence, `Conflicts`, enum `When_Value_Forbids`. Retag each routine to the LLR of
  its helper (not a blanket llr_9_val.16/.17).
- **W3-RB** — T3-C2 (opus:F2) + A27: `aclida_types_constrained_strings_tests.adb`. Replace the
  17 compile-only routines with evaluation tests (true AND false case) for every string
  `Constraint_Builder` operation (`Equals`, `Not_Equals`, `One_Of`, `Not_One_Of`, the five
  `Length_*`, `Starts_With`, `Ends_With`, `Contains`, `Only_Characters`, `Without_Characters`)
  and every string relationship helper (`When_Value_*`, `When_Not_Value_*`, `When_One_Of_*`,
  `When_Length_*`, `When_Starts_With_*`, `When_Ends_With_*`, `When_Contains_*`), mirroring
  `aclida_typed_constraints_tests.adb`. A27: the "no regex operation" rule
  (llr_10_constrained_strings.6) becomes a NEGATIVE COMPILE PROBE in the style of
  `libs/cli/tests/probe_help_surface/` + `libs/cli/tests/scripts/check_help_surface.sh`: a
  program calling `Matches` / `Matches_Regex` on the string builder must be rejected with a
  precise marker; wire it into `run-all-backends.sh` (after the AUnit run, like the help probe);
  delete the two `Assert (True)` stand-ins. String handling changes: run
  `run-all-backends.sh` ALL FIVE backends.
- **W3-RC** — T3-C3 (sol:F1) + N1 (sol:F3) + N2 (sol:F4) + N3 (sol:F6) + N4 (terra:F3):
  two-origin `Strict_Error` conflict test returning no value (llr_8_parse.6); exact lengths and
  every value in root-to-leaf order for the context chain / merge tests (incl. a fixture inserted
  in reverse level order); a `Last_Wins` case whose replaced value converts but fails a
  registered validator (usage error, handler not run); UTF-8 `Run` tests assert
  `Exit_Success` and exactly one handler invocation (spy) on every backend;
  `Test_Parser_Error_Recovery` asserts the specified malformed-input result and is retagged to
  its parsing requirement. Files: `aclida_conflict_resolution_tests.adb`,
  `aclida_execution_context_narrow_tests.adb`, `aclida_option_arity_tests.adb`,
  `aclida_utf8_argv_tests.adb`, `aclida_integration_tests.adb`. UTF-8 touched: run
  `run-all-backends.sh` ALL FIVE.
- **W3-RD** — T3-C4 (sol:F2) + N5 (sol:F5): `aclida_cli_hooks_tests.adb`. Equal-priority
  global and command hooks executed in BOTH registration orders, the global always first
  (llr_3_hooks.11); fix or retag `Test_Global_Before_Per_Command_Same_Priority`. `Hook_Context`
  is discarded after its point: a reader at a later point and a repeated invocation without a
  writer see no payload, while explicitly stored execution metadata remains (llr_3_hooks.5).
- **W3-RE** — T3-C5 (terra:F1): `aclida_unified_defaults_tests.adb` (+ new routines / file if
  clearer). For llr_19_config.3/.5/.6/.7/.8/.9/.11: assert every required `Config` field is
  initialised to its default AND that the help / completion / error paths take their value
  through `Config` (set a non-default value in `Config`, observe it in the rendered output).
  This batch is the most likely to hit rule 2 (a consumer that ignores `Config`): report it.
- **W3-RF** — N6 (opus:F3), N7 (opus:F4), N8 (terra:F5), N11 (opus:F5):
  `Test_Description_Preserves_Non_Latin1` — remove the early return, the `Data_Error` handler and
  the stale XXX, assert U+2026 survival and no `?` on the description path (like
  `Test_Default_Value_Preserves_Non_Latin1`); width tests assert `Len <= Width` (only the
  specified single-word overrun allowed); `Test_Generate_Help_Custom_Order_Reflected` asserts the
  requested order (or is deleted as a duplicate of `Test_Set_Section_Order_Honored` — say
  which); the handler tests of `aclida_root_command_tests.adb` drop the llr_12_help.9/.10 tags
  (keep them only on rendered-help tests that assert epilogue / long description); drop the 10
  tautological asserts; `Test_Help_Hint_Toggle`: report that `With_Help_Hint` is a no-op (an API
  decision, not yours) and make the test honest (assert what the code does, tag accordingly).
  Files: `aclida_help_tests.adb`, `aclida_help_pipeline_tests.adb`,
  `aclida_root_command_tests.adb`, `aclida_validation_callback_arg_ref_tests.adb`,
  `aclida_help_topic_tests.adb`, `aclida_error_tests.adb`. Unicode touched: run
  `run-all-backends.sh` ALL FIVE.
- **W3-RG** — N9 (terra:F2), N10 (terra:F4): `aclida_value_providers_tests.adb` — binding tests
  with controlled providers asserting the llr_20_shell.3 precedence (CLI > environment > provider
  > default) and the llr_20_shell.15 provider-value pipeline (coercion, validation, delimiter
  decoding, arity, diagnostics); the registration-only test retagged or asserting an observable
  registration effect. `aclida_env_tests.adb` alias tests: observable duplicate / conflict
  assertions, resolution, conversion-pipeline integration, every entity category — retag the
  registration-only checks narrowly.

## GATE (each batch; results in `workflow/track2-review-campaign/W3-R<x>-report.md` on your
## branch)

1. `cd libs/cli/tests && alr build` — zero errors; no new warning in the files you touched.
2. `gmake test` — 0 failures / 0 errors (items stopped under rule 2 are excluded from the
   commit, so the suite stays green).
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` (ALL FIVE for RB,
   RC, RF).
4. `gmake trace-check` — 0 errors (tags valid).
5. Report: per item — tests added / rewritten / retagged with their `--@covers`, the defect each
   would catch, any `CODE DEFECT:` with the failing test verbatim, gate output (raw counts).

Commit on your branch (Conventional Commits, no Co-Authored-By trailer); never merge, rebase or
push; never write `requirements/signoffs.yaml` or run `gmake signoff`.
