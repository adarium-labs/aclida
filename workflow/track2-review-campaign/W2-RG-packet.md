# Remediation packet W2-RG — validation interface hygiene (T6, T8, T9, N3, RRB-F1; human A7)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rg`, branch
`track2/w2-rg-validation-api`, base `cb0501d` (W2-RB, re-review SHIPS). ONE
attempt: a gate still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

The validation interfaces stop forcing dead work on applications, refuse
null children at the faulty call, use one callback type per concept, and the
validator API documents how to use it (including the W2-RB migration).

## CONTEXT (full findings: `workflow/track2-review-campaign/W2-review-opus.json`
F12, F14, F15, F21; W2-RB re-review RRB-F1; summary `W2-triage.md`)

- T8 (opus F14): `Get_Primary_Option_Name` (conditions,
  `aclida-cli-validation-condition_interface.ads` ~126) and
  `Get_Referenced_Arguments` (effects) are ABSTRACT, name-based primitives
  with no consumer outside their own overrides (superseded by `Describe` /
  `Collect_Involved`), yet every application-defined condition / effect must
  implement them.
- T9 (opus F15): the combinators (`"and"`, `"or"`, `"not"`, `Make_*_Condition`
  in `aclida-cli-validation-concrete_conditions.ads` ~93-103, and the effect
  combinators) accept null children; evaluation dereferences them later →
  access-check failure inside the user's validation, not at the faulty call.
- N3 (opus F21): `Effect_Interface` (`aclida-cli-validation-effect_interface.ads`
  ~65, ~75) redeclares `Argument_Present_Function` /
  `Argument_Value_Function` with the same profiles as
  `Condition_Interface` (~58, ~68) → a forced conversion in
  `Typed_Rules.Evaluate`, two incompatible types for one concept.
- T6 (opus F12, ruling "ENCAPSULATE", A7): `Validator_Chain` (`aclida-cli-validation.ads`
  ~144, already `private`) is advertised user API (`docs/features.md:89`) but
  the framework's own validators use the per-type `Add_Validator`. Keep it;
  document in the spec how a chain relates to `Add_Validator` (when to use
  which, how to attach a chain to an argument if supported — if not
  supported, say so).
- RRB-F1 (P2): W2-RB changed `Make_Max_Length_Validator` /
  `Make_Min_Length_Validator` / `Make_Pattern_Validator` to return
  `Parameterized_Validator` (use `Apply`, or the new `Add_String_Validator`
  overload) instead of `String_Validator_Function`; no migration note.

## SPEC

1. T8: make both primitives NON-abstract with neutral defaults (empty
   `String_Type`, empty array) in the interfaces, mark them obsolescent in
   the comments ("not used by the framework; kept for source compatibility"),
   keep the existing concrete overrides compiling. Applications no longer have
   to implement them. Do not delete them (source compatibility).
2. T9: combinator constructors take `not null` access parameters (or carry a
   `Pre` that every child is non-null) so a null child is rejected at the
   call by contract; no run-time branch that hides it.
3. N3: one declaration per callback type — `Effect_Interface`'s two types
   become subtypes / renames of `Condition_Interface`'s (or both move to a
   shared parent unit); remove the conversion in `Typed_Rules.Evaluate`.
4. T6 + RRB-F1: spec comments on `Validator_Chain` and the `Make_*`
   factories (relation to `Add_Validator`, `Apply`, `Add_String_Validator`),
   and a short migration note in `docs/features.md` next to line 89 (old
   `String_Validator_Function := Make_...; V.all (S)` → new
   `Parameterized_Validator`; `Apply (V, S)`).
5. Tests FIRST where behavior changes (T9: a combinator called with null
   fails its contract — assert `Assertion_Error` is raised AT the call; T8: an
   application condition type that overrides neither obsolescent primitive
   compiles and evaluates — put it in the validation tests). Tag with the
   validation LLR ids.

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RG-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. Build every `libs/cli/examples/*` that `with`s a validation unit
   (`grep -rl "Validation" libs/cli/examples/*/src`), and `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rg-validation-api` (Conventional Commits, no
Co-Authored-By). Report: per item what changed, compatibility impact on
application code, gate tails.

## DO NOT

- Delete the chain API or the obsolescent primitives; change validation
  semantics (presence, collect-all, warnings — settled).
- Touch hooks, execution, help, `Run_Core`, prerequisites.
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles, or anything outside the repository
  (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
