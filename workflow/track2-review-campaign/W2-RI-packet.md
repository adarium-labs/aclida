# Remediation packet W2-RI — discriminated outcome records, payload-aware container equality (A7: N1, N6)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-ri`,
branch `track2/w2-ri-outcomes`, created from `track2/w2-integration` AFTER merge 5 (every W2
line merged, full gate green). ONE attempt: a gate still red after 3 local fix tries = STOP
and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR may be edited (A8), each change with a `meta.decision` citing Track 2 A7
(and the finding id). Breaking public API changes are free pre-release; record each in
`docs/features.md` (migration note) like W2-RG did for the validator API.

## CONTEXT

`workflow/track2-review-campaign/W2-triage.md` (N1, N6; A7: "take") and
`W2-review-opus.json` F19 (N1), F24 (N6). Pattern to follow (W1-RD, ADR-0030 amendment):
`Parse_Result (Status : Parse_Status := Parse_Success)` with a variant part, `Is_Success` /
`Is_Error`, and `Error_Of (Result) return Parse_Diagnostic with Pre => Is_Error (Result)`
(`libs/cli/src/aclida-cli-parsing-parser.ads`, `aclida-cli-parsing-lexer.ads`).

## SPEC

1. N1 — prerequisites: `Evaluation_Result` (`aclida-cli-prerequisites.ads` ~97-101, today
   `Satisfied`, `Failed_Index`, `Error_Message` all present on success) becomes a
   discriminated record on `Satisfied`: the failure fields exist only when not satisfied;
   accessors guarded by preconditions (`Failed_Index_Of`, `Error_Message_Of`, or the
   repo's naming). No caller may read a failure field on success.
2. N1 — execution: `Execution_Result` (`aclida-cli-execution.ads` ~284-288, `Status`,
   `Exit_Code`, `Error_Msg`) becomes discriminated on `Status`; `Error_Msg` only on the
   failure statuses; `Exit_Code` only where it is meaningful (the handler's code). The
   hard-coded `Exit_Code => 1` of `Exec_No_Handler` / `Exec_Pre_Hook_Rejected` /
   `Exec_Post_Hook_Rejected` (`aclida-cli-execution.adb` ~372, ~426, ~463) disappears: the
   process exit code for those outcomes is decided where it already is (Root_Command's
   mapping) — check that mapping and keep every observable exit code identical (e2e
   goldens and exit-code tests must not change).
3. N6 — container equality: the element equality used by the public vectors of
   prerequisites (`aclida-cli-prerequisites.adb` ~25: `Kind` and `Failure_Message` only) and
   of hook entries (`Hooks_Equal`, `aclida-cli-hooks.ads` ~270, after W2-RA: check what it
   compares now) compares the FULL payload — every variant field of a prerequisite; for a hook
   entry its priority, command, point AND the hook access (as
   `Is_Global_Hook_Registered_In_Vector` already does) plus any field W2-RA added (outcome
   kind / category). Check SPARK formal-vector requirements on `"="` (equivalence relation)
   and keep the proofs that exist.
4. Tests FIRST (fail on the base, then pass): reading a failure accessor on success fails its
   precondition (Assertion_Error) — one per record; prerequisite / execution results carry
   the right fields per status; two prerequisites of the same kind and message but different
   payload (e.g. two file paths) are not equal / `Contains` distinguishes them; two hook
   entries with the same priority / command / point but different procedures are not equal.
   Migrate existing tests mechanically (field access → accessor), listing each file.
5. Requirements: amend the LLRs that describe these result shapes / equality (find them:
   `requirements/llr/` for prerequisites, execution, hooks) with `meta.decision`; regenerate
   the migration map with `gmake validate-reqs`.

## GATE (results into `workflow/track2-review-campaign/W2-RI-report.md`)

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` — no golden change.
5. Every example under `libs/cli/examples/` that uses these types still builds (grep).
6. `gmake validate-reqs`, `gmake trace-check` — 0 errors; `tools/prove.sh cli` if the touched
   units are in a proof target (report before/after, no new unproved check).

Commit on `track2/w2-ri-outcomes` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change any observable exit code, message text, hook ordering / outcome semantics, the
  finalization or nested-Run guarantees, validation, help.
- Merge, rebase, push, touch `main`, `track2/w2-integration` or other branches,
  `config/*_config.*`, lockfiles, or anything outside the repository.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`.
  Weaken a test without explaining it.
