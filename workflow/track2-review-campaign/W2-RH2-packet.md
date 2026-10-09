# Remediation packet W2-RH2 — complete T1 / T2, A16 capacities 1 and 2, N2 contract (Q19 / A19)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rc`,
branch `track2/w2-rc-help`, on top of `a7fd355` (W2-RH). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements may be edited (A8), each change with a `meta.decision` citing the Track 2
decision (A7 / A16 / A19).

## CONTEXT

Read section "## W2-RH" of `workflow/track2-review-campaign/W2-RC-report.md`, this branch's
`W2-RH-packet.md`, and `git show track2/w2-review:workflow/track2-review-campaign/questions.md`
(Q19 and A19). All five re-review findings were verified in the code by the orchestrator.

## SPEC

1. R1 (T1 incomplete): the live legacy renderer `Render_Allowed_Block`
   (`libs/cli/src/aclida-cli-help.adb` ~100-130, reachable from public `Generate_Help` /
   `Format_Argument` / `Format_Option_Or_Flag`) measures and pads labels with
   `Aclida.Style.Visible_Width`, not `Length`. Grep every remaining help path for label
   measurement by `Length` and fix them all. Test FIRST (red on `a7fd355`): legacy entry point
   with ASCII, CJK and combining labels, display-column alignment asserted.
2. R2 (T2 incomplete): the short-only OPTIONAL-value branch (`help-builder.adb` ~387-389,
   hard-coded `-x[=<VALUE>]`) carries the same repeatable / variadic suffix as the long form
   (`Opt_Tail` / `Suffix_ST`); keep the `VALUE` fallback name (tech spec Q5). Tests FIRST:
   short-only optional single and short-only optional repeatable / variadic.
3. R3 (A16 not met; A19 option A — test seam): the overflow routing (`Append_Group_Entry`,
   ~202-266) takes its group limit as a parameter defaulting to `Max_Groups_Per_Section`
   (with a contract `Limit in 1 .. Max_Groups_Per_Section`; the `Group_List` capacity stays
   the config constant). Every production caller keeps the default. Make the routine
   reachable from the test suite with the smallest surface (e.g. a child package marked as an
   internal test seam, not advertised user API; justify the choice in the report). Tests in
   the normal suite, for limit = 1 and limit = 2:
   - limit 2: one normal category, then a second category → overflow group created
     (`Is_Overflow`, overflow title), the first group untouched; a third category and a late
     literal / translated "Other options" category → routed into that overflow group;
   - limit 1: one normal category, then a second → the single group is retitled to the
     overflow title and flagged `Is_Overflow` (document this accepted behavior in the test);
     a late literal / translated "Other options" → into it;
   - before overflow (limit 2, first category literally "Other options" / translated to the
     overflow title) → a normal group, `Is_Overflow = False`, distinct from the overflow group
     created later.
   Behavior unchanged — these tests pin it (green on `a7fd355` once the seam exists; say so).
4. R4 (N2, A19 option a): `Build_Help_Document`'s `Root_Cmd` becomes `not null` (expressible
   through the limited view); update callers if needed (they all pass a non-null root); the
   comment states that `Command_Id` must be a registered command and that otherwise
   `Get_Command`'s precondition fails (Assertion_Error) — no false `Pre` claim.
5. R5: `llr_17_env.20` `meta.decision` keeps its rationale and cites Track 2 A7 (N4 text).

## GATE (tails into `workflow/track2-review-campaign/W2-RC-report.md`, section "## W2-RH2")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (no golden change expected; list any).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rc-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the overflow policy, the `Is_Overflow` identity, the group order, hooks,
  validation, execution / Run; delete the legacy help surface.
- Touch `config/*_config.*`, lockfiles; add test crates; merge, rebase, push, touch `main`
  or anything outside the repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`.
  Weaken a test without explaining it.
