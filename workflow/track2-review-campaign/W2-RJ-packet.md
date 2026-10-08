# Remediation packet W2-RJ — validation: collect by default, short-circuit on a blocking failure (Q8 / A8) + RRG-F1

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rj`, branch
`track2/w2-rj-validation-fatal`, base `294d419` (validation line W2-RB + W2-RG
+ the Q7 amendment merged). ONE attempt: a gate still red after 3 local fix
tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirement editing: CONOPS / HLR / LLR may be modified (human A8, project
pre-release) through `engine/workflow/tasks/hlr.md` / `llr.md`, each change with
a `meta.decision` citing Track 2 A8.

## GOAL

Constraint validation collects every failure by default, but stops at the
first failure that makes going further meaningless, and the requirements say
exactly that. Human decision (A8, Q8): "Par défaut, il est en mode collect.
Mais, si l'erreur rencontrée empêche d'aller plus loin (ambiguïté, vrai
problème rencontré, etc.), alors il doit short-circuit."

## CONTEXT

- Decisions and rulings: `git show track2/w2-review:workflow/track2-review-campaign/questions.md`
  (Q7, A7, Q8, A8 and "Orchestrator rulings under A8").
- `libs/cli/src/aclida-cli-validation-typed_rules.ads` ~66
  `type Severity_Level is (Error, Warning);`, rule field `Severity` ~111.
- The typed-rule loop in `libs/cli/src/aclida-cli-commands-root_command.adb`
  (`for Reg of Root_Cmd.Typed_Rules loop`, ~6277-6292 on the W2 baseline; W2-RB
  added warning handling there): today it evaluates every rule and collects.
- `requirements/hlr/hlr_3_cli_validation.yaml` key 6 still says "executed in
  declaration order with short-circuiting on the first error" (RQ7-F1);
  `requirements/llr/llr_9_val.yaml` key 17 (amended by Q7) says collect every
  failure.
- RQ7-F2: `Test_Collects_Every_Failure` in
  `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb` asserts the two
  messages by substring; the sibling tests assert exact stderr (`Assert_Text`).
- RRG-F1: `Get_Primary_Option_Name` (`aclida-cli-validation-condition_interface.ads`
  ~120-130) is documented as "no consumer", but
  `Concrete_Conditions.Rule_Text` calls it for constraint diagnostics
  (root_command ~3557, ~3702); a non-overriding application condition gets
  the empty default there.

## SPEC — orchestrator ruling under A8 (the human may override)

1. Blocking failures:
   - add `Fatal` to `Typed_Rules.Severity_Level` (order Warning < Error <
     Fatal; keep `Error` the default) and a way for rule authors to set it
     (e.g. `As_Fatal (Rule)`, mirroring the existing warning builder);
   - the framework classifies a rule failure as blocking when the rule cannot
     be evaluated soundly — a referenced argument is present but its value is
     unusable or ambiguous (find what the evaluation already knows: a
     conversion failure, an ambiguous value; list in the report exactly which
     cases you classify and why).
2. Loop semantics: rules run in declaration order; warnings and errors are
   collected; at the first blocking failure (declared `Fatal` or
   framework-classified), evaluation stops; everything collected so far plus
   the blocking failure is reported together (ADR-0030 rendering); any error
   or fatal keeps the handler from running; warnings alone do not.
3. Requirements (hlr + llr task specs): amend `hlr_3_cli_validation.6` and
   `llr_9_val.17` to "collect by default; stop at the first blocking failure
   (declared fatal, or a rule that cannot be evaluated soundly)"; add a dated
   amendment paragraph to `docs/adr/0030-diagnostic-value-and-rendering.md`
   (validation collects every error UNLESS a blocking failure stops it).
4. RQ7-F2: make `Test_Collects_Every_Failure` assert the exact two-diagnostic
   stderr like its siblings.
5. RRG-F1: correct the obsolescence comment (state the remaining `Rule_Text`
   use) and make the default return something better than the empty string
   for a non-overriding application condition (e.g. derived from `Describe`
   / `To_String`); test it with an application condition that does not
   override it.
6. Tests FIRST (fail on `294d419`, then pass), tagged `--@covers llr_9_val.17`
   (and the ids you touch): two error rules → both reported (collect); an
   error rule, then a `Fatal` rule, then an error rule → the first two
   reported, the third NOT evaluated (prove with a condition that records its
   evaluation); a framework-classified blocking case → stops; warnings only →
   handler runs.

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RJ-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (validation_app and relationships examples green).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rj-validation-fatal` (Conventional Commits, no
Co-Authored-By). Report: the blocking cases you classified, requirement /
ADR text before → after, test evidence, gate tails.

## DO NOT

- Touch hooks, execution, help, `Run_Core`, prerequisites (other batches).
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or
  anything outside the repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
