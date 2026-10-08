# Remediation packet R0-2 — exit-code reservation policy (human GO, A1 (2))

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-r0-r1-hooks`, branch `track2/r0-r1-hooks`,
on top of `1818258` (R0 `86c867e` + R1 `744de8a` + report). ONE attempt: a
gate still red after 3 local fix tries = STOP and report.

## GOAL

The framework's own exit codes are guaranteed: a hook rejection always exits
with the hook code of the installed style, a usage error always with the
usage code of the installed style, whatever the application declares —
because framework-class codes are RESERVED and cannot be redeclared.

## CONTEXT

- Read `workflow/track2-review-campaign/R0-R1-packet.md` and `R0-R1-report.md`
  (what R0/R1 did), `requirements/llr/llr_7_exit_codes.yaml`,
  `requirements/llr/llr_3_hooks.yaml` key 14.
- RR0-F1 (P1): `Hook_Rejection_Code` (`libs/cli/src/aclida-cli-commands-root_command.adb`
  ~228-240) returns 78 only when entry 78 is `From_Style`; an explicit
  `Add_Exit_Code (78, ...)` clears `From_Style` (`aclida-cli-command.adb` ~220)
  and `Set_Exit_Code_Style` keeps explicit entries (~276-277) → the hook
  rejection exits 4 under `Style_Sysexits`.
- UC-F1 (P1, pre-existing): `Usage_Code` (~216-226) has the same defect for 64
  (customized EX_USAGE under `Style_Sysexits` → usage errors exit 2).
- Internal errors always return `Exit_Internal` (3) (`root_command.adb` ~5363,
  ~6364), under every style.

## SPEC — human decision A1 (2) + orchestrator rulings (`questions.md` on
branch `track2/w1-review`, § "Orchestrator rulings under A1 (2)")

1. Reserved set (one place, `Aclida.Defaults` or `Aclida.CLI.Command`):
   `Exit_Usage_Error` (2), `Exit_Internal` (3), `Exit_Hook_Rejected` (4),
   64 (EX_USAGE), 78 (EX_CONFIG). Expose
   `function Is_Reserved_Exit_Code (Code : Exit_Code) return Boolean`.
   Reserved under every style. 0, 1 and 70 stay declarable (70 is not
   emitted by the framework; do NOT change the internal-error mapping — report
   it as an observation).
2. Record the installed style on the command: `Set_Exit_Code_Style` stores it
   (new component, default `Style_None`); add `Get_Exit_Code_Style`.
3. `Usage_Code` returns 64 iff the root's installed style is `Style_Sysexits`,
   else `Exit_Usage_Error`; `Hook_Rejection_Code` returns 78 iff
   `Style_Sysexits`, else `Exit_Hook_Rejected`. No dependence on entry
   provenance any more.
4. API (both `Aclida.CLI.Command.Add_Exit_Code` and the two
   `Root_Command.Add_Exit_Code` overloads):
   - the existing procedures gain `Pre => not Is_Reserved_Exit_Code (Code)`
     (a contract callers prove);
   - a new overload with a trailing `Status : out Exit_Code_Declaration_Status`
     (enumeration `Declared`, `Rejected_Reserved`) never fails a contract: on a
     reserved code it changes nothing and sets `Rejected_Reserved`.
   `Set_Exit_Code_Style` is the only writer of reserved entries (bundles keep
   installing 2/3/4 and 64/78 with their conventional descriptions).
   Document all of this in the spec comments (reserved set listed).
5. Requirement (follow `engine/workflow/tasks/llr.md`): amend
   `llr_7_exit_codes` — the statement on redeclaration (last-write-wins) gets
   the reserved-code exception, and ONE new statement (next key) states the
   reservation: the reserved set, the clean rejection, and that the framework
   then guarantees its usage and hook-rejection codes per installed style.
   Any statement whose text contradicts the change is reworded, not left
   stale. `verification: test`, status implemented, `meta.decision` citing
   Track 2 A1 (2).
6. Docs: state the reserved set in `docs/tech-specs/exit-code-declaration.md`
   and in the guide page that documents exit codes (find it under
   `docs/guide/`); the help exit-status section needs no change (bundles
   already list reserved codes; `Style_None` table unchanged).
7. Tests FIRST (fail on `1818258`, then pass), tagged with the new/amended
   ids:
   - `Style_Sysexits` + explicit declaration attempt on 78 (status overload)
     → `Rejected_Reserved`; a hook rejection then exits 78 (RR0-F1);
   - same for 64 → usage error exits 64 (UC-F1);
   - plain: declaring 2/3/4 → `Rejected_Reserved`; declaring 0/1/70/5 →
     `Declared`;
   - style switches (`Plain` → `Sysexits` → `None`) select the right
     usage/hook codes each time.
   Existing tests that customize a reserved code (e.g. the override of 2 in
   `aclida_exit_code_tests.adb`) are rewritten to assert the rejection;
   explain each in the report. Callers in `libs/cli/examples/**` and
   `libs/docgen/**` that declare a reserved code must be fixed (none expected
   — grep and report).

## GATE (paste the tail of each into the report)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (the `TERM`-dependent hyperlink scenario is a
   known separate defect, batch W1-RE).
5. Build every example that declares exit codes (`grep -rl Add_Exit_Code
   libs/cli/examples`) and `libs/docgen` if it calls the API.
6. `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow` — 0 errors.

Commit on `track2/r0-r1-hooks` (`fix(exit-codes): reserve framework-class codes ...`,
no Co-Authored-By). Append "## R0-2" to
`workflow/track2-review-campaign/R0-R1-report.md`: per finding reproduced →
fixed; the final mapping (state explicitly whether 78/4 stands or why it
changed); requirement ids; rewritten assertions; gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- Change the internal-error code mapping or any hook point semantics beyond
  the code selection; touch hyperlink/style code.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test (a rewrite to assert the new rejection is
  allowed and must be explained).
