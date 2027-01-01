# KI-051 development plan: sub-lots K2–K8

Status: frozen by K0 (2026-11-29). Design:
[ADR-0044](../../docs/adr/0044-root-ownership-argument-arena-opaque-handles.md) and the amendments of ADR-0011,
ADR-0015, ADR-0042, ADR-0043 (2026-11-29). Source: `SYNTHESIS.md` § 1–§ 5 and § 13 (human decisions 2026-11-28). K1a and
K1b are done (`docs/known-issues.md` § KI-051). This file is written to be copied into task packets (GOAL / CONTEXT /
SPEC / GATE): each sub-lot below states its scope, files, gate, agent, dependencies and exit criterion. A change of the
design is an amendment of ADR-0044, never a lot-local decision.

## Order

```mermaid
flowchart LR
   K0["K0 design freeze<br/>(docs, done)"] --> K2["K2 identities +<br/>arena"]
   K1["K1a/K1b size<br/>(done)"] --> K3
   K2 --> K3["K3 limited root,<br/>separate legacy store"]
   K3 --> K4["K4 handles, typed generics,<br/>Bind, Run"]
   K4 --> K4c["K4c pull entry<br/>point"]
   K4 --> K5["K5 owned rule trees,<br/>validators"]
   K4 --> K6["K6-01…16 tests"]
   K5 --> K6
   K6 --> K7["K7-1…3 examples,<br/>docs, README"]
   K4c --> K7
   K7 --> K8["K8 remove legacy,<br/>SPARK On, close KI-051"]
```

K6 batches run in order (one test binary must keep compiling); K6-01 needs K5 only for the units that declare rules
(K6-02, K6-13, K6-14). Within the 1.0.0 plan, K2–K8 run after lots 3 and 3b and before T3-13 and 2b
(`docs/plans/2026-11-22-road-to-1.0.0.md` § KI-051 lots).

## Rules for every sub-lot

- **Worktree.** One worktree per sub-lot, branched from `main` at its last merge. Seed the VC cache right after
  creation: `cp -a /home/heziode/workspaces/aclida-next/.proof-cache <worktree>/`; reprove `common` and `style`
  first in a fresh worktree (obj/ is not copied). After the fast-forward merge, sync the cache back
  (`cp -a <worktree>/.proof-cache/. /home/heziode/workspaces/aclida-next/.proof-cache/`).
- **Tools.** Serena MCP (`activate_project` on the worktree, `initial_instructions`; symbols overview, `find_symbol`,
  references, symbol edits, diagnostics). Read `.opencode/ada-style-guide.md` and `.opencode/ada-lessons-learned.md`
  (skill `ada-conventions`) before writing Ada; add a lesson for every mistake the compiler, the prover or the
  review catches.
- **SPARK way.** No defensive code in SPARK units (precondition, subtype, not-null type or proved invariant instead),
  no clamp, never `pragma Assume` nor `Annotate (GNATprove, Assume)`; a coverage exemption only at an `Off` boundary,
  decided by the human per block. Zero compiler messages (`-gnatwe`) in both Alire profiles.
- **Strings.** `String_Type` only for stored data (`with String_Types; use String_Types;`); on the private-wrapper
  backends every `String_Type` component reached by a `Default_Initial_Condition` gets `:= Null_String_Value`.
- **Requirements.** A statement of `requirements/backlog/llr/llr_*_backlog.yaml` moves to its traced container when the
  lot implements it as a whole: new id in the traced container, `meta.status: implemented`, `meta.decision` "human
  decision 2026-11-28, KI-051 study § 13; moved from <backlog id> in K<n>"; the backlog statement becomes `meta.status:
  retired` with `meta.decision: "moved to <new id> in K<n> (<date>)"`, so no key is renumbered (`requirements/README.md`
  § Retired statements). Tests cite the new id with `--@covers`, never a backlog id. The implemented statement it
  replaces is retired (`meta.status: retired` with a `meta.decision`) in the lot that removes the legacy behaviour (K8),
  or reworded when the behaviour changes in place.
- **Commits.** Conventional Commits, `git commit -s` (DCO), no AI trailer, no `!` / BREAKING marker (pre-release).
  One concern per commit. CHANGELOG `[Unreleased]` for every public change.
- **Review.** Codex Terra, read-only, fresh context, verdict SHIPS / DO NOT SHIP with P0–P3 findings; a DO NOT SHIP
  goes back to the developer with the findings, then a new review round.
- **Agents.** Developer per the table below (study § 5); two refusals of a Haiku developer go to Sonnet, two more to
  Opus, then to the human. Gates and long runs go to a Haiku runner agent, never a background shell of the
  orchestrator.

### Gate commands

| Key | Command (from the worktree root unless stated) |
|---|---|
| std | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`; `tools/run_e2e.sh` |
| flow | `tools/prove.sh cli -- -k --mode=flow`, then `tools/ci/check_prove_flow.sh` |
| diff | `gmake prove-unit UNIT=<file>` for every changed SPARK unit, then `gmake prove-diff CRATE=cli`: NEW = 0 |
| cov | `gmake coverage-test coverage-report-xml check-coverage` |
| bk | `libs/cli/tests/scripts/run-all-backends.sh` |
| e2e-all | `tools/run_e2e.sh --all-backends` |
| reqs | `gmake validate-reqs && gmake trace-check` (RC 0) |
| pot | `tools/i18n_extract/scripts/regen_pot.sh --check` (RC 0, or the regenerated `.pot` committed) |
| dco | `bash tools/ci/check_dco.sh main HEAD` (RC 0); `git status` clean |

flow compares with `tools/proof_baseline/cli.txt`; cov is the ratchet `tools/coverage_baseline.json`, never moved to
hide a gap. Every sub-lot runs **reqs**, **pot** and **dco** in addition to its row below. A baseline change (proof or
coverage) is a human decision, never part of a lot.

### Summary

| Lot | Cost | Developer | std | flow | diff | cov | bk | e2e-all | Extra gate |
|---|---|---|---|---|---|---|---|---|---|
| K2 | M, 3 d | Opus | yes | yes | 0 unproved in new units | yes | yes | yes | stale / foreign / re-init (`-gnata`) |
| K3 | M, 2 d | Sonnet | yes | yes | yes | yes | yes | yes | leak protocol; callbacks on both kinds of root |
| K4 | L, 6-7 d | Opus | yes | yes | yes | yes | yes | yes | new-API test per typed generic; B-CB tests |
| K4c | M, 2-3 d | Opus | yes | yes | yes | yes | yes | yes | pull run per action kind; proved direct call |
| K5 | M, 2 d | Sonnet | yes | yes | yes, trees' leak checks proved | yes | yes | yes | rule tests |
| K6-01…16 | 24.5 d | Haiku | yes | n/a (1) | n/a (1) | yes | last batch (2) | n/a (3) | grep ratchet; VmHWM logged |
| K7-1…3 | 3 d | Haiku | yes | n/a (1) | n/a (1) | yes | yes | yes | docs build; goldens; README guard |
| K8 | M, 2 d | Sonnet | yes | yes | yes, net decrease | yes | yes | yes | legacy grep = 0; Terra SHIPS |

(1) K6 and K7 change test and example code only, outside the proof scope (`tools/prove.sh` proves the crates under
`libs/`); flow and diff would replay the previous lot. (2) A batch that touches string handling runs bk too.
(3) e2e runs the examples, which K6 does not touch.

## K2 — identities and arena

- **Scope.** New SPARK units `Aclida.CLI.Identities` and `Aclida.CLI.Argument_Arena` from spike 2
  (`spikes/ki-051-ownership-2/src`, `K2.Identities`, `K2.Arena`), not wired into the root yet: `Root_Identity`,
  `Issue` with its `Pre` / `Post`, `Initial_Condition`; the growing owning table (4, then doubling, capped by
  `MAX_ARGUMENTS`), the definite descriptors, the family value state (integer, string, enumeration position, the
  multi-occurrence vector of ADR-0043), `Decl_View`, `View`, `Extends`, `Is_Valid`, a public non-ghost `Owns` on a
  view. Spike the string and list families first (risk R3). Single-task constraint in both package headers.
- **Files.** New `libs/cli/src/aclida-cli-identities.ad[sb]`, `libs/cli/src/aclida-cli-argument_arena.ad[sb]`;
  `libs/cli/alire.toml` (`Max_Arguments` crate configuration, if the capacity is configurable like the other
  `Max_*`); new test unit `libs/cli/tests/src/aclida_argument_arena_tests.ad[sb]` registered in the suite.
- **Requirements.** None moves: the identity statements trace to the lifecycle umbrella, which moves in K3, and the
  others name the root or a declaration (K3, K4). The unit tests of the arena cite no backlog id.
- **Gate.** Row K2; `gmake prove-unit` on both new units reports 0 unproved on `standard`, and the same run on
  `wide_wide_string` and `vss` is recorded (published-proof rule of the 1.0.0 criterion). AUnit under `-gnata`: a
  stale handle after re-initialization, a foreign handle and an exhausted issuer give `Assertion_Error`.
- **Depends on.** K0.
- **Done when.** Gate green; Terra SHIPS; the spike's negative cases (`k2-neg_identity.adb`) reproduced as proof
  failures in a scratch unit and recorded in the lot report, not committed.

## K3 — limited root, separate legacy store

- **Scope.** `Root_Command` becomes `limited private` with `Initialize` / `Destroy` (ADR-0044 § 1), `Is_Live`,
  `Is_Reclaimed`, `Identity`; the root owns the arena (K2) and the bindings store (closed class `Abstract_Binding`,
  private part; `Invoke` body `Off`). The legacy access store is kept separate: a root uses either the legacy store or
  the arena, never both (invariant `Legacy_Count = 0 or else Arena_Count = 0`); `New_Root_Command` and the access
  factories keep working on legacy roots, which leak as today. `Destroy` exists only for new roots. The grep ratchet
  on the legacy names starts: record the counts of § 5.1 of the study in the lot report.
- **Files.** `libs/cli/src/aclida-cli-commands-root_command.ad[sb]`, `…-root_command-internal.ad[sb]`;
  `libs/cli/tests/src/aclida_root_command_tests.adb` (new tests); `spikes/ki-051-ownership/measure` extended for
  the leak protocol.
- **Requirements.** Move the lifecycle umbrella `hlr_1_cli_commands_backlog.1` to `hlr_1_cli_commands.10` and
  remove the waiver of CONOPS leaf 1.4 (§ Lifecycle requirement); move `llr_1_cmd_backlog.1` (initialization), `.3`
  (single task), `llr_4_handler_captured_arg_access_backlog.1` (identity never reused), `.2` (exhaustion) and `.9`
  (handles of an earlier life fail `Owns`).
- **Gate.** Row K3; leak protocol (study § 5.3 item 3): 500 cycles of `Initialize`, the same declarations,
  `Destroy`, in one process; glibc `mallinfo2 ().uordblks` after cycle 500 equals the value after cycle 10 on
  `standard` and `vss` (RSS alone is not evidence). Hooks, middleware and handlers run on a legacy root and on a new
  root in one suite.
- **Depends on.** K2 (and K1, done).
- **Done when.** Gate green; Terra SHIPS; the leak figures in `docs/known-issues.md` § KI-051.

## K4 — handles, typed generics, bindings, run

- **Step 0, prototype (human decision Q5).** In `spikes/ki-051-ownership-2/` (or a new spike): one typed family with
  the specification value and the in-place shortcut; measure the size of a specification holding `String_Type`
  components and the copies made by `Add_*` on `standard`, `uxstring` and `vss`; check that the cell is initialized
  before the handle is delivered. Report the figures; a name or shape change is an ADR-0044 amendment proposed to the
  human before step 1.
- **Scope.** `Command_Handle` (replaces the public `Command_Id`), `Flag_Handle`, the typed `Option_Handle` /
  `Argument_Handle` of each typed generic with its `SLOT_DESCRIPTOR`; `Make_Flag` / `Make_Option` /
  `Make_Argument` and their `*_Spec` types; both `Add_*` forms with `out` handles (ADR-0044 § 5); reads through
  `Values` (§ 4); the child generic `Aclida.CLI.Commands.Root_Command.Bindings` and `Bind` (§ 6); hooks and
  middleware through the same generic shape; built-ins dispatched inside `Run` with the whole root and
  `Current_Root` deleted; the dispatch B-CB-1 `Handler_Handle.Callbacks.Invoke` changes from `Item.all (Context)` to
  a dispatch on the closed binding class with `(Values, Env, Context)`; the core (`Execution_Machine`) and the driver
  B-CB-2 (`Execution.Execute_Command`) unchanged in role. `docs/proof/boundaries.md`: B-CB-1 amended (the `Invoke`
  bodies of the `Bindings` instances; the handler's `Pre` at the call is trusted, checked under `-gnata`).
- **Files.** `libs/cli/src/aclida-cli-commands-root_command.ad[sb]` and a new child
  `aclida-cli-commands-root_command-bindings.ad[sb]`; `aclida-cli-arguments.ad[sb]`, `aclida-cli-arguments-handle.ads`;
  `aclida-cli-types-constrained-{integers,modular,floats,fixed_point,enumerations,strings,booleans}.ad[sb]`;
  `aclida-cli-handler_handle-callbacks.ad[sb]`, `aclida-cli-execution.ad[sb]`, `aclida-cli-execution_machine.ad[sb]`,
  `aclida-cli-hooks.ad[sb]`, `aclida-cli-middleware_chain{,-callbacks}.ad[sb]`, `aclida-cli-context.ad[sb]`;
  `docs/proof/boundaries.md`; one new test unit per typed generic and `aclida_bindings_tests.ad[sb]`.
- **Requirements.** Move `llr_1_cmd_backlog.2` (argument capacity) and `.4` (bound handler call),
  `llr_4_handler_captured_arg_access_backlog.3`–`.8`, `llr_6_execution_context_narrow_backlog.1`; reword
  `llr_4_handler_captured_arg_access.5`–`.7` for the new reads (their `status_note` names the successor).
- **Gate.** Row K4; one new-API test per typed generic; B-CB tests: a foreign environment rejected at `Bind` under
  `-gnata`, a bound handler that raises gives callback-error (exit 3) through the binding, a bound handler reads its
  captured handles through `Values`, one test per action kind (`Stop` with no handler, `Stop` on a rejected token,
  `Call_Handler` that returns, `Call_Handler` that raises).
- **Depends on.** K3.
- **Store separation (K3 decision A-K3-6).** K4 handles the legacy side of the store separation (ADR-0044 § 8): a Pre
  `Identity (Root.all) = NO_IDENTITY` on the legacy insertions, or a constraint documented until K8; the gap is shown
  by `libs/cli/tests/src/aclida_root_lifecycle_tests.adb:531` (a root from `Initialize` passed to the legacy API).
  K3 states no contract for it: the `Type_Invariant` of the root was removed (GNATprove rejects it together with the
  `Default_Initial_Condition`).
- **Done when.** Gate green; Terra SHIPS; step-0 figures recorded in the lot report; `boundaries.md` updated.

## K4c — pull entry point (human decision Q-A, 2026-11-29)

- **Step 0.** Fix the names of the resolution result (`Is_Resolved`, `Resolved_Command`) and of the root-level reads
  (`Get_Flag (Root, H)`, `Get_Value (Root, H)`, …) against ADR-0044 § 7; a change is an ADR-0044 amendment.
- **Scope.** An overload of `Run` with an `out` resolution result (ADR-0044 § 7, `llr_1_cmd_backlog.6`): the same
  lifecycle as `Run`; at the handler step no handler is called and the resolved command is recorded; the stages
  after the handler step run before the overload returns, as after a handler that returns without changing the
  context; built-ins give `not Is_Resolved`. Root-level reads with the contracts of the reads through `Values`. No
  parsing, validation or dispatch rule is duplicated: the overload reuses the core (`Execution_Machine`) and the
  driver (`Execution.Execute_Command`), with a no-call handler step. `Bind` and the other overloads stay the default.
- **Files.** `libs/cli/src/aclida-cli-commands-root_command.ad[sb]` (overload, result type, root-level reads),
  `aclida-cli-execution.ad[sb]` and `aclida-cli-execution_machine.ad[sb]` only if the no-call handler step needs a
  new action kind; `aclida-cli-types-constrained-*.ads` (root-level typed reads); new test unit
  `libs/cli/tests/src/aclida_pull_run_tests.ad[sb]`; a SPARK example main under `libs/cli/examples/` that proves its
  direct call (`gmake prove-unit` on it, or `alr exec -- gnatprove` in the example crate).
- **Requirements.** Move `llr_1_cmd_backlog.6` to `llr_1_cmd`; reword the execution umbrella `hlr_1_cli_commands.3`
  ("shall invoke a command's handler … through a single `Run` entry point") to cover both dispatch modes, with a
  `meta.decision` naming Q-A.
- **Gate.** Row K4c; tests per action kind in pull mode: a resolved application command (`Is_Resolved`, the handle
  owned, values read through the root), help and version (`not Is_Resolved`, same output as `Run`), a rejected
  token (usage status, `not Is_Resolved`), post-handler hooks and finalizers run once, in the same order as `Run`;
  the example's direct call proved with 0 unproved check.
- **Depends on.** K4.
- **Done when.** Gate green; Terra SHIPS; ADR-0044 § 7 names confirmed or amended.

## K5 — owned rule trees and validators

- **Scope.** Rule trees with index leaves (handles), moved into the root by `Add_Constraint`, owned and freed by
  `Destroy` (spike 1: recursive `Destroy`, `Decreases => Size`); environment entities and value-provider bindings by
  handle; validator callbacks that read arguments receive `Values` and their captured handles.
  `Validation.Concrete_Conditions` / `_Effects` SPARK On.
- **Files.** `libs/cli/src/aclida-cli-validation-concrete_conditions.ad[sb]`, `…-concrete_effects.ad[sb]`,
  `…-typed_relationships.ad[sb]`, the rule builders (`Present`, `Absent`, `And_Of`, …) and
  `aclida-cli-commands-root_command.ad[sb]` (`Add_Constraint`); rule tests.
- **Requirements.** Move `llr_5_validation_callback_arg_ref_backlog.1` and `llr_1_cmd_backlog.5` (`Destroy`: every
  owned object, rule trees included, exists from this lot on); reword `llr_5_validation_callback_arg_ref.1`
  –`.4` or retire them in K8 (their `status_note`).
- **Gate.** Row K5; the leak checks of the trees proved (`gmake prove-unit` on the two units); the rule tests.
- **Depends on.** K4.
- **Done when.** Gate green; Terra SHIPS.

## K6 — tests, 16 batches (Haiku, with the K4 pattern file)

Each batch: `New_App` plus `Destroy` in teardown, `out` handles, `Bind`, reads through `Values`, `Command_Handle`;
gate std + cov (bk on the last batch, or when string handling is touched); **grep ratchet**: the occurrences of the
nine patterns of study § 5.1 (`Root_Command_Access`, `New_Root_Command (`, `New_App`, `Argument_Access`,
`Flag_Access`, the handler profiles, the value reads, `Command_Id`, the factories) in `libs/cli/tests/src` fall by
the batch's count and never rise; `VmHWM` of the suite logged. The pattern file (one migrated unit of each kind,
written by the K4 developer) is the only design reference a Haiku batch reads. Done when: gate green, ratchet met,
Terra SHIPS. Units are named without the `aclida_` prefix and `_tests` suffix.

| Batch | Units (occurrences) | Total | Cost |
|---|---|---|---|
| K6-01 | `captured_run` 455 (`Nested_App` becomes a second library-level fixture root) | 455 | 2 d |
| K6-02 | `constraint_diagnostics` 360 | 360 | 2 d |
| K6-03 | `typed_env_vars` 225, `env_prefix_runtime` 88, `env` 40, `env_mapping` 20, `scoped_env` 15 | 388 | 1.5 d |
| K6-04 | `root_command` 197, `run_reset` 100, `root_command_branch` 39, `run_core` 33 | 369 | 1.5 d |
| K6-05 | `optional_value` 182, `option_arity` 180, `arity` 10 | 372 | 1.5 d |
| K6-06 | `command_serialization_aclida2` 167, `command_serialization` 139, `occurrence_help_ir` 21, | 352 | 1.5 d |
| | `command_serialization_authors` 15, `dump_feed_support` 10 | | |
| K6-07 | `delimiter_dispatch` 165, `option_delimiter` 99, `option_level_binding` 83 | 347 | 1.5 d |
| K6-08 | `occurrence_policy` 150, `value_state` 119, `occurrence_test_support` 36, | 336 | 1.5 d |
| | `static_default_value` 25, `unified_defaults` 6 | | |
| K6-09 | `types_constrained_strings` 144, `_enumerations` 45, `_fixed_point` 33, `_floats` 31, | 376 | 1.5 d |
| | `_integers` 30, `_modular` 24, `radix_literal` 31, `constrained_enum_alias` 28, | | |
| | `constrained_enum_description` 10 | | |
| K6-10 | `value_providers` 135, `completion` 77, `shortcuts` 37, `shell_backend` 31, | 311 | 1.5 d |
| | `completion_runtime` 17, `suggestion_policy` 13, `suggestions` 1 | | |
| K6-11 | `help_pipeline` 131, `help_layout` 78, `help_facade` 66, `help_topic` 64, | 420 | 2 d |
| | `help_configuration` 48, `help` 33 | | |
| K6-12 | `cli_hooks` 113, `middleware_outcome` 43, `execution` 43, `execution_context_narrow` 42, | 339 | 1.5 d |
| | `exit_code` 40, `handler_captured_arg_access` 27, `cli_prerequisites` 16, | | |
| | `emergency_exit` 11, `execution_mirror` 4 | | |
| K6-13 | `typed_relationships` 94, `conflict_resolution` 87, `condition_explain` 81, | 411 | 2 d |
| | `constraint_introspection` 76, `concrete_conditions_effects` 73 | | |
| K6-14 | `validation_callback_arg_ref` 72, `level_classification` 69, `constraint_shapes` 41, | 283 | 1 d |
| | `scoped_constraints` 39, `declaration_checks` 34, `typed_constraints` 26, `validation` 2 | | |
| K6-15 | `arguments` 59, `command` 43, `i18n` 39, `parse_diagnostics` 31, `doc_facts` 27, | 286 | 1 d |
| | `test_category_descriptions` 23, `integration` 21, `type_info` 20, `utf8_argv` 19, | | |
| | `integration_support` 4 | | |
| K6-16 | the 19 remaining units, 2-20 occurrences each (`help_stack_probe` 20 … `posix_compliance` 2) | 172 | 1 d |

Counts: 5 577 occurrences in 97 units at study time (`libs/cli/src` last changed in `97b71ee6`); each batch
recounts before it starts and records both figures. Depends on: K4 (all batches), K5 (K6-02, K6-13, K6-14, and any
unit that declares a rule). The batches run in the table's order; two batches never run in parallel (one binary).

## K7 — examples, docs, README (Haiku)

- **K7-1.** The 14 smallest example crates under `libs/cli/examples/` (by occurrence count; the batch lists them).
- **K7-2.** The 13 other example crates; `readme_quickstart` becomes a one-file program on the pull overload of
  K4c (ADR-0044 § 7).
- **K7-3.** `docs/guide/` pages and recordings that show code, `README.md` (quick start; `tools/check_readme_example.sh`
  must stay green), CHANGELOG `[Unreleased]` (no `!`).
- **Gate.** Row K7; each example built and run (`alr build && alr run` in the crate, then `tools/run_e2e.sh`);
  goldens refreshed only where the output changes by design (the lot report justifies each one); the docs build.
- **Depends on.** K6, K4c.
- **Done when.** Gate green; Terra SHIPS per batch.

## K8 — remove the legacy path and close KI-051 (Sonnet)

- **Scope.** Delete `Root_Command_Access`, `New_Root_Command`, the access factories, the legacy store and
  `Arguments.Handle`; SPARK On per study § 3.3; retire or reword the implemented statements that carry a KI-051
  `status_note`; `docs/proof/boundaries.md` final list; proof and coverage baselines ratcheted (human decision);
  KI-051 closed in `docs/known-issues.md`; `STATUS.md`.
- **Files.** `libs/cli/src/aclida-cli-commands-root_command.ad[sb]`, `aclida-cli-arguments*.ad[sb]`,
  `tools/proof_baseline/cli.txt`, `tools/coverage_baseline.json`, `requirements/llr/llr_{4,5,6}_*.yaml`,
  `docs/known-issues.md`, `STATUS.md`.
- **Gate.** Row K8; legacy grep = 0 for the five legacy names in `libs/` (review F-002); flow and diff show a net
  decrease.
- **Depends on.** K7.
- **Done when.** Gate green; Terra SHIPS; KI-051 closed.

## Lifecycle requirement (resolved 2026-11-29)

Human decision 2026-11-29 (KI-051 K0 Q-B, after review K0 r1 F1): CONOPS leaf **1.4** is in
`requirements/conops.md`; its umbrella is `requirements/backlog/hlr/hlr_1_cli_commands_backlog.1`, waived in
`requirements/trace_waivers.yaml` while all its children are backlog. Children: `llr_1_cmd_backlog.1` (initialize),
`.5` (`Destroy`), `llr_4_handler_captured_arg_access_backlog.1` (identity never reused), `.2` (exhaustion), `.9`
(handles of an earlier life fail `Owns`). K3 moves the umbrella to `hlr_1_cli_commands.10` with its first child and
removes the waiver; the human re-signs the CONOPS digest and signs the waiver (`gmake signoff`, human only).
