# ENV-FIX packet — typed env-var code defects found by R2-T2 (A46, A48, A49)

Worker: codeur-pi (A42), fresh context, ONE attempt per finding. Worktree
`~/.paseo/worktrees/17iq30tk/track2-env-fix`, branch `track2/env-fix` created from
`track2/w2-integration` once config-v2 AND R2 are merged (the orchestrator names the base
commit in the prompt). Library changes ARE authorised by the human decisions below.

## DEFECTS (all Terra-confirmed; statement texts in `requirements/llr/llr_17_env.yaml`)

1. **A46 / llr_17_env.24 — secret leak in help.** A sensitive environment-variable entity's help
   entry shows its clear-text typed default (`[default: …]`): `Build_Annotations` in
   `libs/cli/src/aclida-cli-help-builder.adb` appends `Annot_Default_Value` without consulting
   `Is_Sensitive`. Fix: for a sensitive entity emit only name, description, type placeholder,
   required/optional status (and the optional `[sensitive]` marker) — never the current value, a
   clear-text default or any annotation revealing the secret. Scope it to env entities as the
   statement does; say whether sensitive OPTIONS have the same path and what their statement says
   (report only — no change outside the statement's scope without asking).
2. **A46 / llr_17_env.21 — env help left column.** The `Section_Environment_Variables`
   `Definition_Entry` left column shows only the name; the statement requires the name followed
   by its placeholder, `<NAME>` for a required entity and `[TYPE]` for an optional one, the
   description on the right and the `Annot_Default_Value` / `Annot_Arity` /
   `Annot_Allowed_Values` annotations, per llr_12_help.1 and `Aclida.CLI.Help.Renderer`
   conventions (look at how options render their value placeholder and reuse it).
3. **A46 / llr_17_env.22 — reserved category order.** The opt-in reserved category for
   option-bound env variables must render FIRST by default and be repositionable or hidable.
   Today the builder hardcodes the title "Options" / priority 0 and `Sort_Groups_In_Place` puts it
   last. PART A (do it): render it first by default. PART B (STOP POINT): there is no public
   surface to reposition / hide it — write the proposed public API (the `.ads` diff, following
   the existing section-order / visibility API of Root_Command and ADR-0036/0037 conventions) in
   the report and STOP that part; the human approves a public API change at the ads checkpoint
   before it is implemented.
4. **A48 / llr_17_env.23 — validator text leak.** A sensitive option-bound env value leaks
   through the application validator's own failure text: the validation diagnostic
   (`aclida-cli-commands-root_command.adb` ~6546-6558) publishes `Get_Message` verbatim. Decided
   fix: when the value's source is a sensitive variable, the diagnostic is GENERIC —
   "value of <VAR> rejected by validation" (exact wording: make it a translatable message like
   the neighbouring diagnostics; regenerate the .pot) — and NEVER the validator's text nor the
   raw value. Non-sensitive sources keep today's behavior.
5. **A49 / llr_17_env.26 — standalone env validators never run.** Validators attached to a
   standalone `Environment_Variable` are never invoked: `Bind_Env_Entities` converts but never
   calls `Validate`, and the Validate loop walks `Custom_Args` only (~6340). Fix: run them in the
   binding phase, after conversion, with the same validation diagnostics as options (usage
   error naming the variable) and the A48 masking for sensitive ones.

## TESTS (already written and Terra-reviewed — use them verbatim, adapt only to compile)

In `workflow/track2-review-campaign/R2-T2-report.md` (in the R2 history on your branch): CODE
DEFECT 1-3 of the first report (llr_17_env.21 / .22 / .24), Follow-up 2 (A48:
`Test_Sensitive_Option_Env_Validator_Masks_Value` + `Reject_Embedding_Value`) and Follow-up 3
(A49: `Test_Standalone_Env_Validator_Runs_In_Binding`, the A51 version). Each must FAIL on the
base commit (show it) and pass after your fix. If a reviewed test turns out wrong against the
statement, report it — do not weaken it silently.

## RULES

1. Change only what the five defects need; existing behavior elsewhere stays byte-identical
   (rendered help of options / commands, e2e goldens) unless the statement requires the change
   — list every golden / e2e expectation you update and why.
2. AoRTE: no run-time error by construction; no exception as control flow; SPARK units stay
   provable (the `tools/prove.sh cli -- -k --mode=flow` unique error set must not grow).
3. SERENA FIRST: `activate_project` with your worktree path, then `initial_instructions`;
   `get_symbols_overview`, `find_symbol`, `find_referencing_symbols`, symbol edits,
   `get_diagnostics_for_file`. Plain tools only for builds, git, scripts.
4. Ada conventions (read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
   and `ada-lessons-learned.md`. `String_Type` only.

## GATE (results into `workflow/track2-review-campaign/ENV-FIX-report.md`)

Debug + release builds with zero compiler messages; `gmake test`; `run-all-backends.sh` ALL FIVE +
probes; `tools/run_e2e.sh --all-backends` under TERM=dumb and TERM=xterm-256color; `gmake format &&
git diff --exit-code`; `gmake validate-reqs`, `gmake trace-check` (expected: only llr_20_shell.32,
plus .22 if PART B is pending — say so), `gmake check-workflow`;
`tools/i18n_extract/scripts/regen_pot.sh --check --no-build`; `gmake report`; the flow error set.

Commit on `track2/env-fix` (Conventional Commits, no Co-Authored-By trailer), one commit per
defect where practical; never merge, rebase or push; never write `requirements/`.
