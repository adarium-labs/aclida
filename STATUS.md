# Project Status

> Last updated: 2026-12-01 (main ef352ec7: cli proof baseline 112; KI-048 closed; lot 3 and KI-051 K2 merged)
>
> Release target: **1.0.0**. There is no 0.1.0. 1.0.0 ships when `libs/cli` is
> formally proved (0 unproved check on all `SPARK_Mode => On` code), the CLI suite, the e2e
> and the Windows ingress tests pass, and text is one UTF-8 representation (`UTF_8_String`,
> ADR-0045; human decision 2026-12-01, utf8-string-type D1; criterion text in
> `docs/plans/2026-11-22-road-to-1.0.0.md`).

## KI-051 K3 ready to merge (2027-01-01)

- **KI-051 K3** (limited root, ADR-0044 § 1, § 2, § 4; branch `feat/ki-051-k3-limited-root`, base `9e089926`):
  `Root_Command` is an untagged `limited private` type (ADR-0044 § 1.1 bis, human decisions A-K3-3 and A-K3-4:
  GNATprove 16.1 rejects the DIC on a tagged type) with `Is_Live`, `Is_Reclaimed`, `Identity`, `Command_Handle`,
  `Owns`, `Initialize` and a total `Destroy`, and the object query `Has_Shortcut_Command_Capacity (Root)` (A-K3-5).
  Destroy frees what the root allocates, detaches the process-wide run state, the reported diagnostics and the
  translation seam it installed (private unit `Aclida.CLI.Seam_Installer`), and never frees the caller's objects.
  The store separation has no contract in K3 (no public arena insertion; K4 handles the legacy side, A-K3-6). Leak
  protocol (500 cycles, glibc `uordblks` cycle 10 = cycle 500) and the callbacks suite on legacy and new roots:
  `docs/known-issues.md` § KI-051.
- Deferred by consensus to K4: the bindings store (`Abstract_Binding`, `Invoke`) with `Bind`, and middleware on a
  root (no root API registers middleware). `Destroy` applies to legacy roots too.
- Requirements: `hlr_1_cli_commands.10`, `llr_1_cmd.80`, `.81`, `llr_4_handler_captured_arg_access.8`–`.10`
  promoted (backlog keys retired); waiver of CONOPS leaf 1.4 removed (human A-K3-1; `gmake signoff` pending,
  human); `llr_4_handler_captured_arg_access.9` verified by test until the `libs/cli` proof lot (human A-K3-2).
- Run state and closing evidence: `workflow/ki-051-k3/` (`notes.md`, `report.md`).

## Lot 3 and KI-051 K2 merged (2026-12-01)

- **Lot 3** (case follow-up + typed Booleans) merged `bf05aac6`. Case follow-up: the environment-variable name
  derivation keeps full Unicode uppercase (`straße` → `STRASSE`, `llr_18_env_prefix_binding.4`), with non-ASCII
  tests. Typed Booleans: `Booleans.Create_Argument` / `Create_Option` and the new public generic
  `Enumerations.Boolean_Forms` (spec `SPARK_Mode => On`; body `Off`, human decision A5, `docs/proof/boundaries.md`
  B-BOOL-1; `llr_40_typed_booleans.1`–`.9`). Closing gate #2 at `da6078f9`: 2,961 tests, 0 failures, on each of
  the five back ends; e2e 171 ok, 0 not ok; `prove.sh` 112 / 26 / 26 (`cli` / `common` / `style`), `prove-diff`
  NEW 0; trace-check and validate-reqs 0.
- **KI-051 K2** (identities and argument arena, ADR-0044 §§ 2–4; `Aclida.CLI.Identities`,
  `Aclida.CLI.Argument_Arena`, not yet used by the root) merged fast-forward at `ef352ec7`. K2 makes the
  `Makefile` coverage build an instrumented copy with gnatcov's `instrument-spark.adc` (`a78b0e73`; the proof
  still runs on the real sources). Final gate at `5b32c237`, before the rebase onto `bf05aac6`: 2,965 tests per
  back end; on `standard`, `common` 26, `style` 26 and `cli` 112 unproved (unchanged), K2 units 0 unproved.
- **Coverage row red on main.** `check-coverage` fails in the lot-3 files: `booleans.adb` 20 → 22 violation lines,
  `boolean_forms.adb` 0 → 10 (no baseline entry). A run on `bf05aac6` fails identically, so lot 3 caused it, not K2.
  It was merged by human decision (A-K2-9); lot 3b task T0 fixes it. No green coverage is recorded for `ef352ec7`.
- **Combined gate of K2 on `bf05aac6`:** build, five-back-end tests, `prove -k` and `prove-diff` passed; coverage
  failed as above. The test count of this combined run is not recorded.
- Pending baseline ratchet: `tools/coverage_baseline.json` and `tools/proof_baseline/*` move in one grouped lot,
  after lot 3 (A-K2-7). K2 does not touch them.

## KI-051 — root ownership: K1 merged, K0 design frozen (2026-11-28/29)

K1a and K1b: the command registry and the inner vectors of `Command` grow on demand; a root retains 24 250 bytes
(`standard`) to 37 772 bytes (`vss`) instead of 2.8 to 9.1 MB, and the `vss` suite passes under 6 GiB
(`docs/known-issues.md` § KI-051). K0 (documents only):
[ADR-0044](docs/adr/0044-root-ownership-argument-arena-opaque-handles.md) (limited owning root, `Initialize` /
`Destroy`, argument arena, identities never reused, opaque handles with a public `Owns`, `Bind` and the E-pull call of
ADR-0042), amendments of ADR-0011, ADR-0015, ADR-0042 and ADR-0043, approved backlog LLRs, and the sub-lot plan
`workflow/ki-051-root-ownership/PLAN.md` (K2–K8 with the pull entry point K4c, about 45 developer days; K2 done, K3–K8 to do). KI-051 runs
after lots 3 and 3b and before T3-13 and the library split 2b (human decision Q4).

## Lot 1b merged — polarity-driven involvement (2026-11-27)

D-i + D-m (`workflow/lot1b-polarity/study.md`, sub-lots E1-E3, each reviewed to SHIPS): a constraint diagnostic names
the argument whose absence or value fires a rule (`when '--age' is absent, '--nightclub' cannot be used`); conditions
are explained in one pass through the public `Explain` (no user predicate is evaluated twice); the involvement list is
private and unbounded (`Length` / `Element`, `Role_Absent`); `Rule_Text` keeps a presence test before a negated value.
Gate: 2,944 AUnit tests per tested backend (lot 1b gate, 2026-11-27), e2e, `.pot` (+1 note msgid), validate-reqs / trace-check, coverage
88.69 % with no file above the baseline. Carried over: D-n.

## KI-048 closed — the coverage ratchet is green again (2026-11-27; red on main since lot 3, see Known blockers)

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
  validated on GNAT 16.1.0 since 2026-12-01 (GNAT 16 floor; the full gate is
  pending the lot gnat16-toolchain closing run).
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

Next: the ordered lots of `docs/plans/2026-11-22-road-to-1.0.0.md` (lot 1b, lot 3 and
KI-051 K0–K2 done; then the shortcut lot 3b, KI-051 K3–K8, T3-13, the library split 2b,
KI-045, the Track 3 proof lots and the release steps). Track 3 item definitions stay in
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
P5 (dead code), KI-048 (closed 2026-11-27), lot 1b (2026-11-27), lot 3 (case follow-up and typed
Booleans, `bf05aac6`), KI-051 K2 (`ef352ec7`); anystrings `a481663` pinned (full
Unicode case mapping, `Simple_To_Lower` for every case-insensitive comparison).

Next, in the order of the plan:

1. **Lot 3b** (KI-049/KI-050) merged (`9e089926`).
2. **KI-051 K3** ready to merge (above); then **KI-051 K4–K8**, then 2. **T3-13**: translate at render; validators become provable (Q12).
3. **Library split 2b**, then **KI-045** study and implementation (capacities derived from the input size, Q8).
4. **T3-6a2** parser and lexer proofs; **T3-1** remaining `cli` checks; **T3-12** numeric generics;
   **T3-9** `common` / `style`; **T3-4** final scope: 0 unproved check, minimal justified `Off` boundaries (Q9).
5. **FG-4** targeted (Q6), **P8 / P9** limits reference and "Known limitations" (Q10).
6. **Human only**: FG-8 first CI run; FG-9 links; publication (Q11, sibling crates
   first). Nested `Run` stays rejected permanently (Q1); no re-entrancy work.

Also in flight at that date: the anystring pin bump to `d13a3ef` (Track A, measured, not in main; superseded by ADR-0045); and the grouped
coverage and proof ratchet lot (see Known blockers).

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

AUnit tests. Counts from the gates of each lot (per back end before ADR-0045 removed the matrix; one
UTF-8 representation since then); the rows below are the 2026-10-27 counts, not re-run for this page:

- `cli`: 2,961 per back end at the lot 3 closing gate #2 (`da6078f9`, five back ends, 0 failures; lot 3 is
  merged at `bf05aac6`); 2,965 per back end at the K2 final gate (`5b32c237`, measured before the rebase onto
  `bf05aac6`). The count of the combined run on `ef352ec7` is not recorded.

| Crate | Tests |
|-------|-------|
| cli | see the bullet above |
| docgen | 310 |
| style | 172 |
| reflow | 87 |
| common | 78 |
| aclida_terminal | 28 |

- **Proof** (`tools/prove.sh`, crate by crate). `reflow` and `layout` prove (as of
  2026-10-27). `libs/cli` is not GNATprove-green: on `standard`, 0 legality errors and 112
  unproved checks in `tools/proof_baseline/cli.txt` (ratcheted 127 → 112 in 87bca86f,
  KI-051 K1a/K1b; KI-039, `docs/known-issues.md`). `common` 26 and `style` 26 unproved on `standard`
  (lot 3 gate #2 and K2 gate, recorded on the `standard` backend before ADR-0045). There is no proof run per
  back end: ADR-0045 keeps one UTF-8 representation. anystrings, uxstrings and vss_text are out of the dependency
  closure since lot U7 (branch `feat/utf8-u7-closing`, pending merge; `AGENTS.md`, String representation). The same
  branch adds the UTF-8 interop how-to (`docs/guide/how-to/convert-text-at-the-boundary.md`, example crate
  `libs/common/examples/utf8_interop`) and the amendments of ADR-0045, ADR-0046 and ADR-0019 of 2026-12-31; none of
  them is merged.
  The script header states that the other crates pass; this was not re-run for
  this page.
- **Target**: the verification ladder of ADR-0003.

## Requirements and ADRs

- **Corpus**: 688 statements (HLR 117, LLR 571) — 668 implemented,
  16 approved, 4 draft (counted on 2026-11-30, before lot 3 added its LLR statements; not re-counted).
- **Lineage**: 478 legacy UIDs, 0 lost.
- **Checks**: `gmake validate-reqs`; rules in `requirements/README.md`.
- **ADRs**: 44, indexed in `docs/adr/README.md`.

## Known blockers

- **KI-039**: `libs/cli` does not pass GNATprove: 112 unproved checks recorded in `tools/proof_baseline/cli.txt` before ADR-0045 removed the backend matrix (`docs/known-issues.md`; ratcheted 127 → 112 in 87bca86f, KI-051 K1a/K1b).
- **Coverage row red on main** (`ef352ec7`): `booleans.adb` 20 → 22 and `boolean_forms.adb` 0 → 10 violation lines (lot 3; a run on `bf05aac6` fails identically). Lot 3b task T0 fixes it (A-K2-9). No green coverage figure is recorded for main.
- **Grouped ratchet lot** (coverage and proof baselines) after lot 3 (A-K2-7). Input: K2 measured 87.64 % vs 87.34 % baseline on its branch, six files with fewer violations.
- **anystring pin bump** to `d13a3ef` (Track A): superseded. anystrings left the closure in lot U7 (ADR-0045), so the pin is no longer needed. Historical handoff figures (Track A study, not kept in this tree; measured on `6e2bad4a`, before ADR-0045 removed the non-standard back ends, so the `wide_wide_string`, `wide_string` and `vss` rows no longer apply): `cli` 269 → 171 unproved on `wide_wide_string`, 223 → 140 on `wide_string`, 118 → 102 on `vss` with 985 → 885 legality errors; `common` 29 → 26 on the three non-standard back ends; `standard` unchanged. At that time four `vss` lexer lines needed weak contracts; the `vss` backend is gone, so no action follows.
- **Resolved (ADR-0045, human decision D1, 2026-12-01):** the non-standard back ends are removed, so the `vss` legality errors and any `vss` proof run are no longer targets. The string criterion of the 1.0.0 release is met by lot U7 (branch `feat/utf8-u7-closing`, pending merge): the three string crates are out of the closure of every distributed `libs/` crate and of the sibling list (`tools/ci/siblings.txt`); `engine/ada_tracer` still locks `vss_text`. The interop how-to and the 2026-12-31 ADR amendments are on the same branch, not merged. The 1.0.0 criterion is `libs/cli` formally proved (0 unproved check on all `SPARK_Mode => On` code, `Off` boundaries minimal) on the one UTF-8 representation (`docs/plans/2026-11-22-road-to-1.0.0.md`, § Release criterion).
- **KI-042**: closed — the toolchain policy is per crate and the family is
  validated on GNAT 16.1.0 (2026-12-01; GNAT 15.1.2 before).

## Authoritative sources

| Topic | File |
|-------|------|
| Plan and tracks | `docs/plans/2026-10-05-pre-release-verification.md` |
| Track 1 run state | `workflow/track1-docs-cleanup/plan.md` |
| Requirements | `requirements/`, `requirements/README.md` |
| Decisions | `docs/adr/README.md` |
| Known issues | `docs/known-issues.md` |
| Roadmap | `tools/roadmap.ts` |
