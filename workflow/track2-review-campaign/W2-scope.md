# W2 — frozen scope (validation, hooks, help / help generation)

- Baseline: the W1 integration branch `track2/w1-integration` (main 193bce1 +
  every W1 remediation line + run state; NOT main). The exact commit is
  recorded in `W2-packet-review.md` when the review workspace is created.
- Review workspace: `~/.paseo/worktrees/17iq30tk/track2-w2-review`
  (branch `track2/w2-review`, read-only intent).
- Mode: whole-file review of the scope at that baseline (pre-release audit).

## Files (`libs/cli/src/`, ~11.4k lines)

Validation (~4.3k):
- `aclida-cli-validation.ads/.adb`, `aclida-cli-validation-constraints.ads`,
  `aclida-cli-validation-condition_interface.ads/.adb`,
  `aclida-cli-validation-effect_interface.ads/.adb`,
  `aclida-cli-validation-concrete_conditions.ads/.adb`,
  `aclida-cli-validation-concrete_effects.ads/.adb`,
  `aclida-cli-validation-typed_constraints.ads/.adb`,
  `aclida-cli-validation-typed_relationships.ads/.adb`,
  `aclida-cli-validation-typed_rules.ads/.adb`
- `aclida-cli-prerequisites.ads/.adb`

Hooks and the execution pipeline (~1.5k):
- `aclida-cli-hooks.ads/.adb`, `aclida-cli-execution.ads/.adb`

Help and help generation (~5.2k):
- `aclida-cli-help.ads/.adb`, `aclida-cli-help-builder.ads/.adb`,
  `aclida-cli-help-formatters.ads/.adb`, `aclida-cli-help-layout.ads/.adb`,
  `aclida-cli-help-renderer.ads/.adb`

Regions of `aclida-cli-commands-root_command.adb` (7.6k lines; review only
these regions — locate them with grep, not by line number):
- every `Hks.Execute_Hooks_At_Point` call and `Fire_Error_Hooks`, and the
  `Usage_Code` / `Hook_Rejection_Code` helpers;
- the validation step (`Validate`, `On_Validation_Success`,
  `On_Validation_Failure`) and the prerequisites evaluation;
- the help / version early exits and help rendering calls;
- `Run_Core` and its exception handlers.

## Context the reviewers may read (no findings filed against it)

- `aclida-cli-diagnostics*.ad?`, `aclida-cli-errors.ad?`,
  `aclida-cli-suggestions.ad?` (diagnostic rendering used by validation),
  `aclida-cli-command.ad?`, `aclida-cli-context.ad?`.
- `requirements/llr/*.yaml` statements cited by `--@covers` / `implemented_by`
  (notably `llr_3_hooks`, `llr_7_exit_codes`, validation and help files).
- `AGENTS.md`, `libs/cli/src/AGENTS.md`; Ada conventions (gitignored, main
  checkout only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`.
- Tests under `libs/cli/tests/src/` that exercise the scope (test-quality
  findings are W3's; file a test finding only when a scope behavior has no
  test at all).

## Already known — do NOT re-file (decided, queued, or deferred)

- `Run_Core`'s `when others` handler (turns any exception into the
  internal-error exit): TAKEN for W2 remediation by the human (A1 (3)) —
  narrow to expected exceptions, print and fail loudly otherwise. Reviewers
  may add facts to it but not file it as new.
- Under `Style_Sysexits` an internal error exits 3, a code the sysexits table
  does not declare (orchestrator observation, A1 (2) rulings) — known.
- Exit-code reservation, hook-rejection codes 78/4, per-command style
  selection, `Rejected_Capacity` (R0 / R1 / R0-2 / R0-3, closed in W1).
- The public mutable `Command` record (direct `Exit_Codes` mutation bypasses
  the reservation) and the public `Parse_Tree` record: one post-release
  encapsulation item (A3).
- Hyperlink emission / XTVERSION confirmation (W1-RE line, closed; W4-T1
  test harness pending).
- The value-conversion exception channel (`Add_Value_From_String`,
  constrained families raising `Constraint_Error`): X3, Track 3.
- Track 3 items: proof scope widening, the 44 unproved checks.

## Out of scope (do not file)

- W1 territory (parsing, lexer, AST, libs/common) unless a W2 file misuses it.
- Style nits the formatter catches.
