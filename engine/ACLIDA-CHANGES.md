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

Task specs adapted to Aclida in sub-step D of the Track 0 plan
(`docs/plans/2026-10-05-pre-release-verification.md`); the adapted files are
listed here when that step lands.
