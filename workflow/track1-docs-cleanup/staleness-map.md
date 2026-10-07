# Track 1 — staleness map (pass-1 deliverable, HUMAN GATE)

Date 2026-10-06 · branch `track1-docs-cleanup` · base cf79393.
Detail and evidence: [`pass1-adr.md`](pass1-adr.md) (ADRs, 35 rows, findings
with `path:line`) and [`pass1-reqs.md`](pass1-reqs.md) (requirements: backlog
table, duplicates, contradictions K1–K16, stale refs, FUNC-MKDN-020,
NFR-COMPAT-002). This file is the decision surface; nothing is edited until
the human approves it.

**Orchestrator verification.** Row counts re-checked (35/35 ADRs; 33/33
backlog ids, diffed against the corpus). Evidence re-opened by hand:
parser.ads:17-23 (sequential parser), context.ads (no `Get_Argument`/`Get_Flag`;
`Get_Option` by-name at :355), five satellite `alire.toml` declaring
vaton/radix_literals with only `libs/common` `with`ing them, `Value_Provider`
/`Shortcut_Provider` abstract tagged (not interfaces), `Style.Render` at
style.ads:543,609, known-issues KI-039 (~600 legality errors), reflow
Indent non-empty-only (reflow.adb:970-982), `Emit_Examples`
(markdown_renderer.adb:1203) with a `TAG-GAP` test, llr_1_cmd.16 vs
llr_15_diagnostics.10, `-gnat2022` in all 7 library `.gpr`. All confirmed.
`gmake validate-reqs` still green; only the two pass-1 files are new.

## 1. ADR dispositions (pass-2 applies this table)

| Disposition | ADRs | What pass-2 does |
|---|---|---|
| **retire** | 0002 | Tombstone "never implemented → ADR-0007 (parsing), ADR-0013 (command definition)"; index → `superseded`; drop 0007's "Depends on: 0002" (Q-A1) |
| **supersede-partial** | 0023 (→0033), 0024 (→0025, 0028, 0033), 0025 (→0028), 0029 (→0030, 0031) | Header `Partially superseded by:` listing the exact points; annotate the superseded rules in place |
| **fold-in** | 0028 (←0029, 0030, 0031), 0033 (←0034, +Supersedes 0023, Extended by 0035) | Normalize the in-place amendment notes to `Amended by:` header lines; attribute the unattributed 2026-10-01 amendment of 0028 to 0030 |
| **keep+fix** | 0003–0015, 0017–0022, 0026, 0027, 0030–0032, 0034, 0035 (26) | Status/link/text corrections from `pass1-adr.md` § Findings: 0014 + 0015 `proposed`→`accepted`; 0019 `implemented`→`accepted`; 0006 outcome rewritten around anystrings + `STRING_TYPE` (Q-A3); 0003 "current state" section (Q-A4); stale API sketches (0004, 0008, 0009, 0010, 0011, 0013, 0014, 0018, 0020, 0029); missing back-links; lineage `.sdoc` refs labelled as lineage |
| **keep** | 0001, 0016 | — |
| **merge-into** | none | Every amending ADR also records its own decision. Possible merges are Q-A5/Q-A6 (default: keep both) |

Plus `docs/adr/README.md` index realigned, and one link vocabulary
(`Supersedes / Superseded by / Amends / Amended by / Extends / Extended by`,
status "accepted, partially superseded") (Q-A9).

## 2. Requirements dispositions (pass-3 applies this table)

| Item | Disposition | Ids |
|---|---|---|
| **FUNC-MKDN-020** | **promote** (implemented: `Emit_Examples`, test exists but tagged `TAG-GAP`) | `llr_23_markdown_docs_backlog.1` → new `llr_23_markdown_docs.N` (drop AC-3, dup of .37); umbrella `hlr_10_docgen_markdown_backlog.1` → `hlr_10_docgen_markdown` (fix its `§2.4`→`§5.3`); retag the test `--@covers` |
| **NFR-COMPAT-002** | **amend** (Draft A in `pass1-reqs.md`: Ada 2022 minimum, GNAT 15 line implied by `gnatprove ^15.1.0`; moves to `llr_39_nfr`, implemented, `verification: review`) — alternative Draft B retire | `llr_39_nfr_backlog.4` (Q-R0) |
| Backlog **promote** | NFR-DEP-002 (`pragma Pure` present) | `llr_39_nfr_backlog.7` |
| Backlog **merge** | FUNC-ENV-003/006 → `llr_17_env.30`; FUNC-ENV-012 (typed rules) → `llr_9_val.22` | `llr_17_env_backlog.1–.3`, `.5` |
| Backlog **retire** (→ `legacy_dispositions.yaml`) | FUNC-ENV-012 group part (Group_ID has no semantics, ADR-0033); FUNC-REFLOW-026 (Q-R1); NFR-QUAL-003 zero CVEs (Q-R8); + Q-R6/Q-R7/Q-R10 if approved | `llr_17_env_backlog.4`, `llr_34_reflow_indent_dedent_backlog.1`, `llr_39_nfr_backlog.11` |
| Backlog **keep** | the rest (perf, OS matrix, coverage threshold, SemVer, SPARK, man-page caller hooks, mdoc, hook SPARK redesign) — 21 rows, some with rewording | see backlog table |
| **Contradictions** | reword 14 statements to match code/ADRs (K1–K11, K13, K14); K12/K16 need Q-R3/Q-R4 | K1 indent policy · K2 env section order · K3/K4/K5 hook timing and Short_Circuit · K6 Boolean presence · K7/K8 Group_ID and constraint scope (ADR-0034) · K9 diagnostics text pre-ADR-0030 · K10 doc surfaces · K11 `Aclida.Defaults` · K13 immutability · K14 `--format` |
| **Duplicates** | merge 20 duplicate pairs/clauses, fold 11 refinements, tighten 9 overlaps | `pass1-reqs.md` § Duplicates & refinements |
| **Stale cross-refs** | one bulk sweep: ~200 legacy UIDs in `text:` → the statement id carrying them in `meta.legacy`; `libs/man` path; the one live `.sdoc` path; `llr_9_val` context; `requirements/README.md` escalation path | `pass1-reqs.md` § Stale cross-references |

No proposed disposition needs a CONOPS change (re-signoff not required).

## 3. Findings outside Track 1's scope (code — for Track 2 or a code task)

| # | Finding | Evidence |
|---|---|---|
| X1 | **CI's first step fails on main today**: `scripts/check-no-ada-text-io.sh` exits 1 (Float_IO in constrained floats/fixed_point, docgen writer + main). Wired in `.github/workflows/ci.yml:16` | orchestrator ran it, exit 1 |
| X2 | Five crates declare vaton/radix_literals they never `with`; reflow depends on 7 crates while `with`ing 2; no ADR names `sparklib` | `libs/*/alire.toml`; K16 |
| X3 | Standalone-env binding uses `exception when others` as its error channel (CONOPS §7.1 "never an exception used for control flow") | root_command.adb:4299-4341; C1 |
| X4 | Reflow mis-measures OSC 8 hyperlinks emitted by style (K12); reflow `@relation(FUNC-REFLOW-029)` tags on Indent should be 026/028 | reflow_ansi.yaml:25-30; reflow.ads:241,249 |

## 4. Scope question for pass-3 (needs an answer before it starts)

**Q-G1.** Merging or promoting statements changes ids that tests cite in
`--@covers` comments (`libs/*/tests/src`). Pass-3 can either (a) retag those
comments — comment-only edits in test files, checked by `gmake trace-check`
— or (b) restrict itself to rewording and leave every id in place (no
merges, duplicates stay). **Recommended: (a).**

## 5. Questions for the human (with the orchestrator's recommendation)

ADR side (`pass1-adr.md`):

| Q | Question | Recommendation |
|---|---|---|
| Q-A1 | Retire ADR-0002 as a tombstone (vs. keep as `deprecated`)? | **retire** |
| Q-A2 | ADR-0015 → `accepted`, with the level-aware `Get_Option` family as the one sanctioned by-name exception until LEVEL-AWARE-CAPTURED-OPTIONS? | **yes** |
| Q-A3 | ADR-0006: (a) rewrite the outcome in place, or (b) new ADR superseding it? | **(a)** — pre-release, one place to read |
| Q-A4 | SPARK target for `libs/cli`: Gold (status note only) or Silver/AoRTE (amend the decision, Gold for selected units such as the lexer)? | **your call** — CONOPS §7.1 states AoRTE; Gold is not achieved anywhere in cli today. If AoRTE, ADR-0003 is amended and `hlr_13_nfr_backlog.4`/NFR-SPARK-001 follow |
| Q-A5 | Merge ADR-0025 into ADR-0024? | **keep both** |
| Q-A6 | Merge ADR-0021 into ADR-0008? | **keep both** (one ADR per dependency) |
| Q-A7 | ADR-0019's Text_IO ban vs X1: record the exceptions (Float_IO image; docgen tool file I/O) and allowlist them in the script, or keep the strict ban and fix the code? | **record exceptions** in ADR-0019 now; script allowlist = code task |
| Q-A8 | ADR-0021 "vaton pruned from satellites" is false: fix the text only, or also prune the manifests (X2)? | **both** — text now, pruning = code task |
| Q-A9 | Adopt the uniform link vocabulary + "partially superseded" index status? | **yes** |

Requirements side (`pass1-reqs.md`):

| Q | Question | Recommendation |
|---|---|---|
| Q-R0 | NFR-COMPAT-002: Draft A (amend to Ada 2022 + GNAT 15 line) or Draft B (retire)? Variant: Draft A without the GNAT clause | **Draft A** |
| Q-R1 | Keep the shipped non-empty-line Indent policy (reword llr_34.1, retire FUNC-REFLOW-026)? | **yes** |
| Q-R2 | Merge env backlog .1–.3 into `llr_17_env.30`, accepting "reported as a diagnostic" for "Results chain"? | **yes** |
| Q-R3 | Reflow and OSC/DCS strings: (a) out of scope, (b) backlog statement, (c) code defect? | **(b)** + X4 for Track 2 |
| Q-R4 | Dependency rule `llr_39_nfr.2` vs manifests: (a) prune (code), (b) reword, (c) both? | **(a)** — the rule is right, the manifests are wrong |
| Q-R5 | Reparent `llr_20_shell.1–.9` under `hlr_6_cli_env_config.2`, narrow `hlr_7_cli_shell.1` to completion/providers? | **yes** |
| Q-R6 | NFR-COMPAT-004 "optimized for embedded": keep / reword to a measurable target / retire? | **retire** (no target, no oracle; §7.3 guidance covers intent) |
| Q-R7 | NFR-DEP-003 readline/ncurses: promote (vacuous) / retire as moot? | **retire** |
| Q-R8 | Retire NFR-QUAL-003 "zero CVEs in first year"? | **yes** |
| Q-R9 | `hlr_13_nfr_backlog.3`: drop `CONOPS §6.1`, keep `§7.4`? | **yes** |
| Q-R10 | NFR-ARCH-003 "functional/simple interface": keep-backlog / retire? | **retire** — it is the ADR-0002 applicative idea, retired with it if Q-A1 = yes |

Answering "approve the table with the recommendations" settles every row
except Q-A4, which has no default.
