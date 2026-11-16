# Project Status

> Last updated: 2026-10-27

## Release-prep batch merged — W5 and follow-up rounds closed

Tracks 0-2 are merged to main. The post-campaign queue is now merged too:
FG-5 (`--help`-vs-validation LLR gap), FG-6 (RRA3-F1), FG-7 (W-RS3
`llr_1_cmd.17`), W5 Q1-Q4 and FG-9 (`checkout-siblings.sh` links).

- **W5-Q1 and follow-ups**: the built-in `help`/`version` sub-commands exist
  only on a root that declares a sub-command (framework consensus: clap,
  cobra, commander.js); registration is re-evaluated on every Run. Follow-ups
  A-D add the per-command built-in `--help` definition, resolve its spelling
  per level with stable handles, refresh the docgen fixtures and align the
  mutual-exclusion msgid with the diagnostic style guide.
- **Toolchain policy**: `tools/toolchain.expected` now holds a per-crate policy
  (KI-042) instead of one machine-global pin; the whole library family is
  validated on GNAT 15.1.2 while keeping the GNAT 15 floor.
- **KI-037**: the help path no longer copies the whole command registry on the
  stack (internal `Copy_Registry` seam); the test registries are on the heap and
  the test scripts run on the default 8 MiB stack (ADR-0043 D20b). The
  `Section_Group` swap (lot L7) is still open.
- **Help rendering**: environment-variable type markers use the placeholder
  roles, like option placeholders.
- **Final gate**: 2,961 tests (0 failures), 2,263 AUnit tests on each of the
  five string backends, 161 e2e (4 skip, 0 FAIL), coverage 82.37 % stmt+mcdc,
  validate-reqs / trace-check / check-workflow / .pot / format clean.

Next: the release checklist — FG-8 local CI is in progress, W5-Q5 is closed
(a client crate no longer adds `-gnat2022`; `gmake check-client` guards it),
and publishing is blocked by the six local sibling pins (Alire index or
vendoring, human decision pending). Then Track 3 (SPARK prep), ordered and costed
in `docs/plans/2026-10-31-track3-spark-prep.md`: KI-039 gives `libs/cli`
3 150 SPARK errors and 164 unproved checks, `common` and `style` 69 unproved
check diagnostics each (per `tools/proof_baseline/`), plus proof-scope
widening, X3 and the API debt. The proof-caching strategy it was waiting for
is in place: `tools/prove.sh` keeps VCs across runs, and `tools/prove_diff.sh`
turns a re-run into a delta against the committed baseline.

## What Aclida is

Aclida is a CLI framework for Ada 2022 and SPARK, in the spirit of clap, cobra
and click. It is a mono-repo of Alire crates under `libs/`: the CLI library
(`cli`), shared utilities (`common`), terminal styling (`style`), text reflow
(`reflow`), layout (`layout`), the terminal abstraction (`aclida_terminal`) and
the external documentation tool (`docgen`). It is pre-release: no published
version and no external users yet, so breaking changes are free (`AGENTS.md`).

## Verification spine (Track 0, merged ec434a0)

Requirements are EARS YAML under `requirements/` (CONOPS → HLR → LLR, plus a
backlog), traced to tests by `--@covers` tags. The gates run through the root
`Makefile` (`gmake validate-reqs`, `trace-check`, `test`, `prove`,
`all-coverage`, `report`). The task chain of `engine/workflow/` drives
feature work. The legacy StrictDoc `.sdoc` files are kept for lineage only
(`docs/requirements-migration-map.md`).

## Pre-release campaign

Plan: `docs/plans/2026-10-05-pre-release-verification.md`.

| Track | Scope | State |
|-------|-------|-------|
| 0 | Workflow merge (foundry spine) | Merged (ec434a0) |
| 1 | Docs / ADR / requirements cleanup | Merged (passes 1–4; run state in `workflow/track1-docs-cleanup/`) |
| — | Code findings that make CI green (X1–X4) | Merged (`workflow/ci-green-code-findings/report.md`) |
| 2 | Multi-agent code review campaign | Merged (1e99eef/f6783c9; release-prep batch merged) |
| 3 | SPARK prep (surgical scoping) | Next — dedicated session with proof caching |

Queued for Track 2 (`workflow/track1-docs-cleanup/plan.md` § Queued for
Track 2):

- A distinct declared exit status for hook rejections. Today the usage-error
  code is returned. The target is `requirements/backlog/llr/llr_3_hooks_backlog.yaml`
  statement 2.
- The exception error channel (X3), proposal in `workflow/ci-green-code-findings/x3-exception-error-channel.md`.
- `aclida_style` as the only provider of the root `Aclida` package.
- Broad `--@covers` re-tagging (TAG-GAP lines).

Both branches merged; the reflow ANSI string-sequence statement is
promoted (`llr_36_reflow_ansi.8`) and its five tests cite it.

## Roadmap

The roadmap is `existing/frameworks-analysis/roadmap.json` (local, git-ignored),
read through `tools/roadmap.ts`.

- 81 features: 67 done, 11 pending, 3 skipped. No feature has status `next`.
- Pending, tier 3: DOC-PIVOT-OPENCLI.
- Pending, tier 4: INTERACTIVE-PROMPTS, PASSWORD-PROMPTS, CONFIRM-PROMPTS,
  CHOICE-PROMPTS, TERM-WIDTH-DETECT, UNICODE-SUPPORT, PROGRESS-BARS, SPINNERS,
  MULTI-PROGRESS, TERMINAL-LAYOUT.

## Tests and proof

AUnit tests on the `standard` back end, branch `track1-docs-cleanup`:

| Crate | Tests |
|-------|-------|
| cli | 1938 |
| docgen | 310 |
| style | 172 |
| reflow | 87 |
| common | 78 |
| aclida_terminal | 28 |

- **Proof** (`tools/prove.sh`, crate by crate). `reflow` and `layout` prove.
  `libs/cli` fails SPARK legality before any proof (KI-039,
  `docs/known-issues.md`). The script header states that the other crates
  pass; this was not re-run for this page.
- **Target**: the verification ladder of ADR-0003.

## Requirements and ADRs

- **Corpus**: 688 statements (HLR 117, LLR 571) — 668 implemented,
  16 approved, 4 draft.
- **Lineage**: 478 legacy UIDs, 0 lost.
- **Checks**: `gmake validate-reqs`; rules in `requirements/README.md`.
- **ADRs**: 35, indexed in `docs/adr/README.md`.

## Known blockers

- **KI-039**: `libs/cli` does not pass GNATprove (`docs/known-issues.md`).
- **KI-042**: closed — the toolchain policy is per crate and the family is
  validated on GNAT 15.1.2.

## Authoritative sources

| Topic | File |
|-------|------|
| Plan and tracks | `docs/plans/2026-10-05-pre-release-verification.md` |
| Track 1 run state | `workflow/track1-docs-cleanup/plan.md` |
| Requirements | `requirements/`, `requirements/README.md` |
| Decisions | `docs/adr/README.md` |
| Known issues | `docs/known-issues.md` |
| Roadmap | `tools/roadmap.ts` |
