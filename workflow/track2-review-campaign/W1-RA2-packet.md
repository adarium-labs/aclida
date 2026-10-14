# Remediation packet W1-RA2 — capacity follow-up (human GO, A1 (1))

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-ra`, branch `track2/w1-ra-capacity`,
on top of `9c27c62` (W1-RA fix `8ee452b` + its report). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

## GOAL

Close the two blocking re-review findings of W1-RA so `llr_8_parse.50` is true
in code: no unknown parameter is ever silently dropped past the collector
capacity, and a command line that exactly fills the parse tree is accepted.

## CONTEXT

- Read `workflow/track2-review-campaign/W1-RA-packet.md` (original scope),
  `W1-RA-report.md` (what was done), and `llr_8_parse.50` in
  `requirements/llr/llr_8_parse.yaml`.
- RRA-F1 (P1): `libs/cli/src/aclida-cli-commands-root_command.adb` ~5645-5665
  (Collector mode) still has two silent exits:
  `exit when Ctx.Unknown_Parameter_Count (Context) >= AST.MAX_UNKNOWN_PARAMETERS;`
  — one in the surplus-positional loop (`First_Surplus_Index ..
  Argument_Count`), one in the out-of-scope loop (`First_Out_Of_Scope ..
  Last_Index (Nodes)`). After them the run continues normally, dropping the
  surplus.
- RRA-F2 (P1): `libs/cli/src/aclida-cli-parsing-parser.adb` ~256 —
  `Process_Token` checks `Length (Tree.Nodes) >= AST.Max_Nodes` BEFORE the
  `case` on the token kind, so after exactly `Max_Nodes` node-producing tokens
  the `End_Of_Input` sentinel (no node) returns `Error_Too_Many_Arguments`.
  `Parse_With_Options` has no such check at its sentinel; the two entry points
  disagree.

## SPEC (human decision A1 (1), verbatim intent)

1. RRA-F1: in BOTH root_command loops, compute BEFORE adding anything whether
   the total (parser-collected + surplus positionals + out-of-scope
   occurrences) exceeds `AST.MAX_UNKNOWN_PARAMETERS`; if it does, end the run
   with the same `Error_Too_Many_Arguments` usage failure and the
   limit-naming collector diagnostic W1-RA already uses (reuse its message
   builder and its stderr/diagnostic path, `Usage_Code (Root_Cmd)`), without
   adding any of them. Remove the silent `exit when`s.
2. RRA-F2: move the capacity guard in `Process_Token` into the
   node-producing branches only (every `Add_*` / `Mark_*` that appends a
   node); `End_Of_Input` and any token kind that appends nothing never fail
   the capacity check. Make `Parse_With_Options` consistent (same rule).
3. Regression tests FIRST (must fail on `9c27c62`, then pass), tagged
   `--@covers llr_8_parse.50`:
   - Collector mode through `Root_Command.Run`: 65 surplus positional operands
     after `--` → usage exit code + collector diagnostic; nothing executes.
   - Collector mode: 65 out-of-scope occurrences → same.
   - exactly `AST.Max_Nodes` node-producing tokens + `End_Of_Input` → success
     through `Parse` AND through `Parse_With_Options`; `Max_Nodes + 1` →
     `Error_Too_Many_Arguments` through both.
   Also keep a 64-unknown case succeeding (the boundary itself is valid).

## GATE (paste the tail of each into the report)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (the `TERM`-dependent hyperlink scenario is a
   known separate defect, batch W1-RE).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w1-ra-capacity` (`fix(parsing): ...`, no Co-Authored-By).
Append a "## W1-RA2" section to `workflow/track2-review-campaign/W1-RA-report.md`:
per finding reproduced (baseline failure) → fixed; files; gate tails.

## DO NOT

- Merge, rebase, push, or touch `main`; edit `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- Change `llr_8_parse.50`'s meaning (only fix the code to match it); touch B6/B7/B8
  semantics (`=` short option, empty quoted words, flag with attached value).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers that mask a failure, `Ada.Text_IO`.
- Delete, skip or weaken a test.
