# Remediation packet R0-3 — exit-code follow-up (human GO, A3)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-r0-r1-hooks`, branch `track2/r0-r1-hooks`,
on top of `0a2b2c7` (R0-2). ONE attempt: a gate still red after 3 local fix
tries = STOP and report.

Ada conventions (gitignored, NOT in this worktree — read them from the main
checkout, read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
and `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

Close three re-review findings of R0-2 so the exit-code guarantees hold for
subcommands, for a full declaration table, and in the requirement text.

## CONTEXT

Read `workflow/track2-review-campaign/R0-2-packet.md` and
`R0-R1-report.md` § R0-2. Human answer A3 and the findings:
`git show track2/w1-review:workflow/track2-review-campaign/questions.md` (Q3, A3).

- RR02-F1: `Usage_Code` / `Hook_Rejection_Code`
  (`libs/cli/src/aclida-cli-commands-root_command.adb` ~216-245) read
  `Get_Exit_Code_Style (Root)` only, while `Set_Exit_Code_Style (Root, Id,
  Style)` records a style per command.
- RR02-F3: the status overload of `Add_Exit_Code`
  (`libs/cli/src/aclida-cli-command.adb` ~232-243) calls the procedure whose
  Pre (`aclida-cli-command.ads` ~421-426) also requires
  `Length < Max_Exit_Codes or else Has_Exit_Code` → contract violation on a
  full table.
- RR02-F4: `requirements/llr/llr_7_exit_codes.yaml` key 7 says a bundle
  installed after an explicit declaration overwrites it ("last-write-wins");
  `Install_Style_Entry` (~288-291) keeps explicit entries and
  `Test_Explicit_Survives_Style_Change` asserts that.

## SPEC

1. RR02-F1: both helpers take the command whose style applies. Before the
   command path is resolved (On_Initialize, On_Pre_Parse, errors raised
   before the path is known) → the root's style; once resolved (parse /
   validation errors of a subcommand, On_Post_Parse, On_Validation_Success,
   handler hook points) → the resolved command's recorded style. A
   subcommand with `Style_None` uses its own `Style_None` (no inheritance —
   codes are per command, llr_7_exit_codes / REQ-EXIT-005), i.e. plain codes.
   State the rule in the helpers' comments and in `llr_7_exit_codes.16`
   (amend through `engine/workflow/tasks/llr.md`).
2. RR02-F3: add `Rejected_Capacity` to `Exit_Code_Declaration_Status`; the
   status overload checks reservation first, then capacity (a new code on a
   full table → `Rejected_Capacity`, nothing changed; redeclaring an existing
   non-reserved code on a full table still succeeds). Mirror in the Root_Command
   status overloads. Document it in the spec comments and in
   `llr_7_exit_codes.16`.
3. RR02-F4: reword `llr_7_exit_codes.7` to the implemented rule: an
   explicitly declared (non-reserved) code survives a later bundle
   installation; codes declared after a bundle override the bundle
   descriptions; reserved codes are written only by bundles.
4. Tests FIRST (fail on `0a2b2c7`, then pass), tagged with the ids:
   - root `Style_None` + subcommand `Style_Sysexits`: a usage error of the
     subcommand exits 64, a hook rejection after resolution exits 78; a hook
     rejection at On_Pre_Parse exits the root's code (4);
   - root `Style_Sysexits` + subcommand `Style_None` / `Style_Plain`: the
     subcommand's usage error exits 2;
   - a table filled to `Max_Exit_Codes` with distinct codes: the status
     overload on a new code → `Rejected_Capacity`, count unchanged;
     redeclaring an existing code → `Declared`.

## GATE (paste the tail of each into the report)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. Build `libs/cli/examples/doc_producer_demo` and `libs/cli/examples/showcase_app`.
6. `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow` — 0 errors.

Commit on `track2/r0-r1-hooks` (`fix(exit-codes): ...`, no Co-Authored-By).
Append "## R0-3" to `R0-R1-report.md`: per finding reproduced → fixed, the
style-selection rule as implemented (which hook points / errors use root vs
resolved command), requirement ids, gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- Make `Command` / `Exit_Codes` private (RR02-F2 is deferred to a
  post-release design item); change the reserved set, the 78/4 and 64/2
  mapping, or the internal-error code.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
