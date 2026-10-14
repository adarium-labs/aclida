# Remediation packet W2-RC3 — overflow group identity (Q13 / A13)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rc`,
branch `track2/w2-rc-help`, on top of `557807e` (W2-RC2). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

The help overflow group is identified by a non-display identity, never by its (translated)
title, so an application category named "Other options" (or translated to the same text)
can never be mistaken for it.

## CONTEXT

Finding RRC2-F1 and decision A13 in
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q13, A13):
`libs/cli/src/aclida-cli-help-builder.adb` ~213
`Overflow_Index : constant Natural := Find_Group_Index (Groups, Overflow_Title);` finds the
overflow group by its displayed title. Read `workflow/track2-review-campaign/W2-RC-report.md`
(W2-RC, W2-RC2) first.

## SPEC

1. Add an `Is_Overflow : Boolean := False` component to the section group record; set it
   only on the group created as the overflow group; look the overflow group up by that flag
   (a `Find_Overflow_Group` helper), never by title. A real category whose title equals the
   overflow title stays a normal category.
2. Tests FIRST (fail on `557807e`, then pass), in `aclida_help_layout_tests.adb`, tagged
   `llr_12_help.8 llr_12_help.15`: an application category titled "Other options" (and one
   whose translation is the overflow title) plus enough categories to overflow → the
   application category keeps only its own entries; the overflow entries go to a distinct
   overflow group.

## GATE (tails into `workflow/track2-review-campaign/W2-RC-report.md`, section "## W2-RC3")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rc-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change normal help output, the marker, the C5 fix; touch T1 / T2 / N4 / T7.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or anything outside the
  repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, masking
  exception handlers, `Ada.Text_IO`. Delete, skip or weaken a test.
