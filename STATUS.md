# Project Status

> Last updated: 2026-11-29 (KI-051 K0: design frozen in ADR-0044; K1a/K1b merged 2026-11-28)
>
> Release target: **1.0.0**. There is no 0.1.0. 1.0.0 ships when `libs/cli` is
> formally proved on the `standard` string backend, every backend builds and passes the
> CLI suite and e2e, and a `wide_wide_string` and `vss` proof run is published with it
> (human decisions `workflow/track2-remnants/study.md` § H, 2026-11-20, and KI-051 study
> § 13 Q2, 2026-11-28; criterion text in `docs/plans/2026-11-22-road-to-1.0.0.md`).

## KI-051 — root ownership: K1 merged, K0 design frozen (2026-11-28/29)

K1a and K1b: the command registry and the inner vectors of `Command` grow on demand; a root retains 24 250 bytes
(`standard`) to 37 772 bytes (`vss`) instead of 2.8 to 9.1 MB, and the `vss` suite passes under 6 GiB
(`docs/known-issues.md` § KI-051). K0 (documents only):
[ADR-0044](docs/adr/0044-root-ownership-argument-arena-opaque-handles.md) (limited owning root, `Initialize` /
`Destroy`, argument arena, identities never reused, opaque handles with a public `Owns`, `Bind` and the E-pull call of
ADR-0042), amendments of ADR-0011, ADR-0015, ADR-0042 and ADR-0043, approved backlog LLRs, and the sub-lot plan
`workflow/ki-051-root-ownership/PLAN.md` (K2–K8 with the pull entry point K4c, about 45 developer days). KI-051 runs
after lots 3 and 3b and before T3-13 and the library split 2b (human decision Q4).

## Lot 1b merged — polarity-driven involvement (2026-11-27)

D-i + D-m (`workflow/lot1b-polarity/study.md`, sub-lots E1-E3, each reviewed to SHIPS): a constraint diagnostic names
the argument whose absence or value fires a rule (`when '--age' is absent, '--nightclub' cannot be used`); conditions
are explained in one pass through the public `Explain` (no user predicate is evaluated twice); the involvement list is
private and unbounded (`Length` / `Element`, `Role_Absent`); `Rule_Text` keeps a presence test before a negated value.
Gate: 2,944 AUnit tests on each tested backend, e2e, `.pot` (+1 note msgid), validate-reqs / trace-check, coverage
88.69 % with no file above the baseline. Carried over: D-n.

## KI-048 closed — the coverage ratchet is green again (2026-11-27)

P7e (design-out of unreachable code and defect lot, `workflow/track2-p7e/study.md`,
sub-lots P7e-0 to P7e-15b, each reviewed to SHIPS) is merged fast-forward on
`6d2ea86b`; KI-048 is closed (`docs/known-issues.md`).

- **Gate of 2026-11-27** (`dd9e3827`, then post-rebase `6d2ea86b`): 2,892 AUnit
  tests on each of the five string backends, e2e `--all-backends` 166 ok (4 skip,
  0 FAIL), `.pot` / validate-reqs (0 error) / trace-check clean;
  `check-coverage` unrestricted over all crates RC 0 at **87.34 %** stmt+mcdc
  (231 sources); baseline ratcheted in its own commit (non-exempted violations
  3619 → 2925, `root_command.adb` 430 → 207).
- **Proof**: `prove-diff` NEW 0; `libs/cli` 130 → **112** unproved (baseline
  ratcheted 127 → 112 in 87bca86f, KI-051 K1a/K1b), `common` and `style` 26 / 26.
- **Behaviour fixed** (CHANGELOG `[Unreleased]`): finalizer error keeps the
  handler's exit code (D-a); recorded diagnostics written in recording order
  around a post-parse hook failure (D-b, D-f); constraint spans in command-line
  order and condition-first wording (D-c, D-d, D-e); deprecated positional named
  as an argument (D-g); `--version` / `-V` answered at the root only (D-h); empty
  first word is an unknown command (D-k); built-in shortcut tree installed once
  per root; `internal-error` keeps the original exception and the emergency
  finalization keeps the primary exception first.
- **Fixed**: D-n (an invalid UTF-8 exception message in `internal-error` is one U+FFFD per ill-formed
  sequence on all five backends, not double-encoded).
- **Carried over**: D-i + D-m (polarity-driven involvement, plan lot 1b), KI-045 capacities, the
  reachable test debt of `root_command.adb`.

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
  `Section_Group` swap (lot L7) is done; KI-037 is closed (2026-11-17).
- **Help rendering**: environment-variable type markers use the placeholder
  roles, like option placeholders.
- **Final gate of 2026-10-27** (historic; not re-run for this page): 2,961 tests
  (0 failures), 2,263 AUnit tests on each of the five string backends, 161 e2e
  (4 skip, 0 FAIL), coverage 82.37 % stmt+mcdc, validate-reqs / trace-check /
  check-workflow / .pot / format clean.

Next: the ordered lots of `docs/plans/2026-11-22-road-to-1.0.0.md` (KI-048, lot 1b and
KI-051 K1 done, K0 written; then the case follow-up and the shortcut lot 3b, KI-051
K2–K8, T3-13, the library split 2b, KI-045, the Track 3 proof lots and the release
steps). Track 3 item definitions stay in
`docs/plans/2026-10-31-track3-spark-prep.md`. KI-039 today: `libs/cli` has 0 legality
errors and 112 unproved checks (`tools/proof_baseline/cli.txt`, ratcheted 127 → 112
in 87bca86f, KI-051 K1a/K1b). The 3,150-error
figure of 2026-10-31 is history. Publishing is blocked by the local sibling path
pins (Q11, human decision pending). The proof-caching strategy is in place:
`tools/prove.sh` keeps VCs across runs, and `tools/prove_diff.sh` turns a re-run
into a delta against the committed baseline.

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
| 2 | Multi-agent code review campaign | Merged (1e99eef/f6783c9; release-prep batch merged); remnants study 53e313e6–95bfba56 (2026-11-20) |
| 3 | SPARK prep (surgical scoping) | In progress: S2 lots on main (T3-6c, T3-8, T3-10 decided, T3-11, KI-037, KI-046); proof lots open (Q9: 1.0.0 work) |

Remaining work before 1.0.0: ordered in `docs/plans/2026-11-22-road-to-1.0.0.md`
(accepted 2026-11-22). Done since the remnants study: P1 (document truth), P3
(`Exit_Code_Store` and `Command_Registry` private), P4 (string pipeline private),
P5 (dead code), KI-048 lots P7a, P7b-1, P7b-2; anystrings `a481663` pinned (full
Unicode case mapping, `Simple_To_Lower` for every case-insensitive comparison).

1. **KI-048**: P7c (`command-serialization.adb`, in progress), P7d (`root_command.adb`
   and the remaining files), then ratchet the coverage baseline and close the KI.
2. **T3-13**: translate at render; validators become provable (Q12).
3. **Case follow-up**: environment-variable name policy, non-ASCII tests, completion
   `Lowered`.
4. **KI-045** study, then 5. its implementation (capacities derived from the input
   size, Q8).
6. **T3-6a2** parser and lexer proofs; 7. **T3-1** remaining `cli` checks;
   8. **T3-12** numeric generics; 9. **T3-9** `common` / `style`; 10. **T3-4** final
   scope: 0 unproved check, minimal justified `Off` boundaries (Q9).
11. **FG-4** targeted (Q6), **P8 / P9** limits reference and "Known limitations" (Q10).
12. **Human only**: FG-8 first CI run; FG-9 links; publication (Q11, sibling crates
    first). Nested `Run` stays rejected permanently (Q1); no re-entrancy work.

Historical (the Track 1 queue, not re-verified in this pass): a distinct exit status
for hook rejections (`requirements/backlog/llr/llr_3_hooks_backlog.yaml` statement 2);
the X3 exception channel (`workflow/ci-green-code-findings/x3-exception-error-channel.md`,
now Track 3, study row 23); `aclida_style` as the only provider of the root `Aclida`
package; broad `--@covers` re-tagging. The reflow ANSI string-sequence statement was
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

AUnit tests on the `standard` back end. `cli` is measured on `main` `95bfba56`
(2026-11-20); the other rows are the 2026-10-27 counts, not re-run for this page:

| Crate | Tests |
|-------|-------|
| cli | 2689 on the standard back end (2026-11-20; the other back ends not re-run) |
| docgen | 310 |
| style | 172 |
| reflow | 87 |
| common | 78 |
| aclida_terminal | 28 |

- **Proof** (`tools/prove.sh`, crate by crate). `reflow` and `layout` prove (as of
  2026-10-27). `libs/cli` is not GNATprove-green: 0 legality errors and 112
  unproved checks in `tools/proof_baseline/cli.txt` (ratcheted 127 → 112 in 87bca86f,
  KI-051 K1a/K1b; KI-039, `docs/known-issues.md`).
  The script header states that the other crates pass; this was not re-run for
  this page.
- **Target**: the verification ladder of ADR-0003.

## Requirements and ADRs

- **Corpus**: 688 statements (HLR 117, LLR 571) — 668 implemented,
  16 approved, 4 draft.
- **Lineage**: 478 legacy UIDs, 0 lost.
- **Checks**: `gmake validate-reqs`; rules in `requirements/README.md`.
- **ADRs**: 35, indexed in `docs/adr/README.md`.

## Known blockers

- **KI-039**: `libs/cli` does not pass GNATprove: 112 unproved checks remain (`docs/known-issues.md`; ratcheted 127 → 112 in 87bca86f, KI-051 K1a/K1b).
- **KI-048**: `gmake check-coverage` is red on main (stale baseline); debt before 1.0.0.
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
