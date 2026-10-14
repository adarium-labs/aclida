# Remediation packet W2-RB — validation (C2, C6, C7, C10)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rb`, branch `track2/w2-rb-validation`,
base `afccafe` (`track2/w1-integration` + W2 run state). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

Validation follows `requirements/llr/llr_9_val.yaml`: defaults never make an
argument present for typed rules, validators never change behind the
caller's back, error aggregates cannot overflow, and warning rules warn
instead of failing the run.

## CONTEXT — findings (full text: `workflow/track2-review-campaign/W2-review-*.json`; summary `W2-triage.md` C2, C6, C7, C10)

- C2 `libs/cli/src/aclida-cli-validation-typed_constraints.adb` ~28-42:
  `Try_Get_Value` has `pragma Unreferenced (Is_Present, Get_Value)` and tests
  only `Has_Typed_Value`, which is true for declared defaults
  (`aclida-cli-types-constrained-integers.adb` ~538-539) → a default activates
  comparison / range conditions (llr_9_val.4).
- C6 `libs/cli/src/aclida-cli-validation.adb` ~420-433 (max length), ~469
  (min length), ~507 (pattern): 4-slot package tables; the 5th call
  overwrites slot 1 and returns it → the first validator silently changes.
- C7 same file ~43-54 + `aclida-cli-validation.ads` ~200-204:
  `Create_Aggregate (Max_Errors : Positive)` vs fixed storage
  `1 .. Max_Collected_Errors` → index failure past it; below capacity
  `Add_Error` / `Add_String_Validator` drop entries silently.
- C10 `libs/cli/src/aclida-cli-commands-root_command.adb` ~6277-6292: the
  typed-rule loop never reads `Typed_Rule.Severity`; every
  `Constraint_Diagnostic` branch builds `Diag.Error` (~3548), so an
  `As_Warning` rule fails the run with the usage code (llr_9_val.16:
  warnings are reported but do not block).
- Do NOT change whether validation stops at the first error or collects all
  (C3 — open human question Q7); keep the current collect-all loop.

## SPEC

1. C2: `Try_Get_Value` requires `Is_Present (Option_Ref)` before reading a
   typed value; remove the `pragma Unreferenced` on `Is_Present`. (Keep
   `Get_Value` unreferenced only if truly unused — say why in the report.)
2. C6: no shared mutable parameter storage. Make the parameterized validators
   carry their parameter (e.g. return a validator object / tagged record or a
   discriminated handle the chain stores) so N validators are independent; if
   the API must keep returning access-to-function values, cap the factory with
   a precondition callers can prove (`Pre => Remaining_Validator_Slots > 0`)
   and NEVER reuse a live slot. State the chosen design in the report.
3. C7: tie the aggregate's capacity to its storage — either
   `Max_Errors : Positive range 1 .. Max_Collected_Errors` (subtype / Pre on
   `Create_Aggregate`) or size the storage by the discriminant; dropping an
   error past capacity must be visible (a `Truncated` flag or count the
   caller can read).
4. C10: when a failing rule's `Severity = Warning`, build a warning
   diagnostic (`Diag.Warning`, same message and spans) that is printed but
   does not make `Diag.Has_Errors` true; the run proceeds to the handler.
5. Tests FIRST (fail on `afccafe`, then pass), tagged with the llr_9_val ids:
   - a `Greater_Than` / `In_Range` condition on an option that only has a
     declared default → condition False / rule not triggered (C2);
   - create 5 max-length validators with different limits → each enforces its
     own limit (C6) (or the 5th is refused by contract — whichever design);
   - aggregate at capacity: no exception, truncation observable (C7);
   - a warning rule that fails → warning printed on stderr, handler runs,
     exit 0; an error rule that fails → usage code as today (C10).

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RB-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rb-validation` (Conventional Commits, no
Co-Authored-By). Report: per cluster reproduced → fixed; API changes; any
changed test assertion with the reason; gate tails.

## DO NOT

- Change the collect-all vs first-error behavior (Q7 pending).
- Touch hooks / execution / help / `Run_Core` (other batches); convert the
  validator exception channel (T10 / X3, Track 3).
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
