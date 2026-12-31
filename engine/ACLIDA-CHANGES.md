# Local changes to the vendored engines

Upstream: AdaCore/gnat-foundry-intersection, `main` @
`7fa76456bb1f67e1fa665f0a4a27cacc92c9ea52`, vendored 2026-10-05 (see
`NOTICE.md`). Everything under `engine/` is that snapshot except the items
listed here. Keep the list current: it is what makes a later re-vendoring a
matter of re-applying these deltas.

## engine/requirements

1. **`meta:` map on statements and containers** —
   `src/reqs/document.py` (`MetaValue`, `MetaMap`, the `meta` field on
   `_BaseStatement` and `_BaseDocument`), `docs/README.md` (field table),
   `tests/test_meta.py`. Optional, project-defined key/value annotations:
   non-empty keys, values are non-empty strings or string lists, nulls
   rejected like everywhere else in the format. No engine check reads it;
   `tools/migration_check.py` does. Aclida's vocabulary: `legacy` (StrictDoc
   UIDs a statement migrates), `priority` (MoSCoW: must/should/could/wont),
   `status` (implemented/approved/draft, audited against the code),
   `decision` (why a merge, split or synthesized statement exists),
   `origin` (`synthesized` for umbrella statements with no legacy UID),
   `status_note`. *Why:* the schema is `extra="forbid"`, and the migration
   must carry the legacy priority and the audited implementation status.

2. **`test_type_pattern` chain-layer key** for `ada-tests` layers —
   `src/reqs/ada_tests.py` (`TEST_MODE`, `TEST_TYPE_PATTERN`,
   `_is_test_routine(sub, type_pattern)`,
   `TestSet.from_inventory(..., test_type_pattern)`),
   `src/reqs/checks/trace.py` (`Layer.test_type_pattern`, `_LAYER_KEYS`,
   `load_chain`, `_load`, two E-TRACE-CONFIG checks),
   `tests/test_test_profile.py`. A regex the formal parameter type of a
   `Test_*` body must fullmatch; the mode stays `in out`; default `^Test$`
   (GNATtest). *Why:* Aclida's AUnit suites declare
   `(T : in out AUnit.Test_Cases.Test_Case'Class)` or a fixture type
   `<Name>_Test`; without the key the TEST layer saw none of the ~4,100
   routines.

## engine/report, engine/ada_tracer

Unmodified.

## engine/workflow

Adapted to Aclida in sub-step D of the Track 0 plan
(`docs/plans/2026-10-05-pre-release-verification.md`). The foundry task model
is kept: a spec and a mechanical oracle per task, run state under
`workflow/<feature>/`, `questions.md` as the only escalation channel,
`signoffs.yaml` and the sign-off target forbidden to agents. The chain replaces
the former seven-phase `/dev` and derives the tests from the LLRs before any
body exists (upstream: tests after implementation). Every spec gains a
`## Paseo dispatch` section (profile, workspace, title, DO NOT list,
orchestrator-verified oracle). Oracles cite the root `Makefile`'s `gmake`
targets; `@relation` gives way to `--@covers` and `implemented_by`.

1. **Adapted** — `README.md` (task table, order, Paseo orchestration loop, human
   gates, run state, forbidden actions; the GNATformat note is dropped:
   `gmake format` works on this toolchain); `tasks/hlr.md` (adds the
   CONOPS-coverage rule: no covering leaf → a question proposing the leaf, the
   task `blocked`, a human extends the CONOPS; never `derived: true`);
   `tasks/llr.md`; `tasks/architecture.md` (now the technical specification
   `docs/tech-specs/<slug>.md`); `tasks/plan.md`; `tasks/test-generation.md`
   (AUnit from the LLRs and the `.ads` only, run expected red, impl-lock
   absent); `tasks/implementation.md` (impl-lock, UTF-8 string representation step);
   `tasks/prove.md`.
2. **Added** — `tasks/ads.md`, `tasks/example.md`, `tasks/validate.md`,
   `tasks/review.md` (the former phases 3, 5 and 7, and the pre-merge review).
3. **Reinstated (2026-10-06)** — `tasks/coverage.md`, first deleted because the
   community toolchain had no GNATcoverage. gnatcov FSF 26.2 is now wired
   (`gmake all-coverage`, stmt+mcdc), so the task returns, adapted: tests live
   in each crate's `tests/src/` (no `tests/reqs/` harness), the oracle is
   `gmake all-coverage`, `gmake check-coverage COVERAGE_FILES=…` (the
   feature's files; `tools/check_coverage.py` reads the XML through
   `vreport.gnatcov`) and `gmake trace-check`, and it runs after `[prove]`.
   `libs/cli/scripts/run_coverage.sh` stays a manual gcov tool, outside the
   workflow.

Outside `engine/`, the thin wrappers follow the upstream shape:
`.claude/agents/<task>.md`, `.codex/agents/<task>.toml`,
`.opencode/agents/<task>.md` (with OpenCode permission fences), a `/<task>`
command in `.claude/commands/` and `.opencode/commands/`, and the run-state
formats in `workflow/README.md`. `tools/check_workflow.sh`
(`gmake check-workflow`) checks that surface.
