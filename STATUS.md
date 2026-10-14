# Project Status

> Last updated: 2026-10-14

## Track 2 Complete — multi-agent review campaign merged (1e99eef/f6783c9)

Tracks 0-2 are merged to main and pushed. Run state (decisions A1-A95, wave
reports, reviewer JSONs, HANDOFF) ships in `workflow/track2-review-campaign/`.

- **Campaign**: 5 waves + 4 design episodes (ADR-0036 help contract v2,
  ADR-0037 config-v2, ADR-0038 shell backends, PROV-SENS), 95 traced human
  decisions, every fix diff re-reviewed by fresh-context Terra
- **Final gate (all green)**: 2,245 CLI tests × 5 string backends, 161 e2e × 2
  TERMs, coverage 82.37 % stmt+mcdc ratcheted, validate-reqs / trace-check /
  check-workflow / .pot / format clean, 4 sign-offs current, flow SPARK
  unchanged (KI-039 → Track 3)
- **Post-campaign queue (release-prep batch)**: FG-5 (`--help`-vs-validation
  LLR gap), FG-6 (RRA3-F1), FG-7 (W-RS3 warning `llr_1_cmd.17`), W5 Q1-Q4
  (positional `version` shadowing, sensitive-value message style, hook
  wording, ADR-0038 text), FG-9 (checkout-siblings.sh /tmp links)
- **Release checklist items**: `-gnat2022` required by client crates;
  publishing blocked by the six local sibling pins (Alire index or vendoring)

Next: Track 3 (SPARK prep — KI-039 flow, 44 unproved checks, proof-scope
widening, X3 check-then-add), release checklist.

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
| 2 | Multi-agent code review campaign | Not started |
| 3 | SPARK prep (surgical scoping) | Not started |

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

## Authoritative sources

| Topic | File |
|-------|------|
| Plan and tracks | `docs/plans/2026-10-05-pre-release-verification.md` |
| Track 1 run state | `workflow/track1-docs-cleanup/plan.md` |
| Requirements | `requirements/`, `requirements/README.md` |
| Decisions | `docs/adr/README.md` |
| Known issues | `docs/known-issues.md` |
| Roadmap | `tools/roadmap.ts` |
