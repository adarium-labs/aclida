# Pre-Release Verification Plan

**Date:** 2026-10-05 · **Trigger:** end of Tier 3 roadmap band · **Goal:**
public release + source opening with a trustworthy evidence story.

## Order of tracks (why this order)

1. **Workflow merge (foundry)** — structural: changes the requirements
   format and the trace gate. Everything after depends on the format
   decision, so it goes first.
2. **Docs / ADR / requirements cleanup** — rewrites the same artifacts the
   migration touches; doing both separately would mean editing twice.
3. **Code review campaign** — multi-agent, parallel with (2); reviews
   CODE, which (2) does not touch. Needs the trace gate from (1) to
   validate remediations.
4. **SPARK prep (surgical)** — last: proofs are expensive and only
   meaningful once the reviewed code is stable.

---

## Track 0 — Workflow merge: gnat-foundry-intersection → aclida

Source material: `~/workspaces/time-tracking/references/gnat-foundry-intersection/`
(vendored and battle-tested in time-tracking, see its
`docs/plans/2026-09-21-phase1-harness-plan.md` §vendoring, NOTICE and
AGENTS.md for the working adaptation).

### What each side has

| Concern | aclida today | foundry (via time-tracking) |
|---|---|---|
| Requirements | StrictDoc `.sdoc`, UIDs `FUNC-*`, MoSCoW, RFC 2119, 35 files | EARS yaml HLR/LLR, `<stem>.<number>` IDs, RS.1–RS.5 rules |
| Trace | `tools/generate_trace_matrix.sh` — grep of `@relation()` → md/csv | `reqs` engine: schema+EARS lint, layered chain CONOPS→HLR→LLR→CODE/STATIC/TEST/PROOF, `trace_chain.yaml` anchors, waivers, `--@covers` resolved by `ada_tracer` |
| Human gate | informal (STATUS changes) | `signoffs.yaml` + `make signoff` (human-only) |
| Report | `output/traceability-matrix.md` | Sphinx/MyST HTML/PDF verification report assembling proofs + coverage + trace |
| Coverage | AUnit pass/fail counts | statement + MC/DC from requirements-based tests, violation report |
| Orchestration | `/dev` 7 phases + agents + packets (new) | foundry `demo-prompt.md` (change-request driven) + deterministic oracles |

### Decision

Adopt the foundry machinery as the **verification spine**; keep `/dev`
(phase flow, packets, Paseo dispatch) as the **production workflow**.
They compose: foundry's demo drives a change request through HLR→LLR→code
→tests→proofs with oracles; that is exactly `/dev` phases 1→7 plus what
the trace matrix script cannot do (proof/coverage layers, waivers,
signoffs, report).

Migration (one pass, during Track 1):

- Convert `docs/requirements/*.sdoc` → EARS yaml HLR set
  (`requirements/hlr/*.yaml`); introduce LLR only where a FUNC-* truly
  decomposes (most are small enough to stay HLR→CODE/TEST).
- Vendor `engine/requirements`, `engine/report`, `engine/ada_tracer` from
  time-tracking's `engine/` (already attribution-cleaned) → aclida
  `engine/`; add `NOTICE.md` entry (Apache-2.0 OR CC-BY-4.0).
- Replace `generate_trace_matrix.sh` output with `reqs trace` +
  `ada_tracer` (`make trace-check`), keep the md/csv as a rendered
  artifact.
- Add `requirements/trace_chain.yaml` layers for aclida: CONOPS (§arc42
  extraction) → HLR → CODE/STATIC → TEST → PROOF.
- Keep StrictDoc? **No** — pre-release, no external users, breaking
  changes are free (AGENTS.md policy). One format, one toolchain.
- Port the foundry CI wiring (`make validate-reqs`, `trace-check`,
  `all-coverage`, `prove`, `report`) into aclida's CI.

### What NOT to adopt

- The traffic-controller CONOPS machinery and bare-metal Arm simulation —
  not our domain.
- `make signoff` stays but scoped: sign-off items only for derived
  requirements and CONOPS-not-traced elements (same trust boundaries as
  foundry).

---

## Track 1 — Docs / ADR / requirements cleanup

**Profile:** Orchestrateur (Fable) plans; Quotidien (Opus 5.5) executes
file edits; human gates on each ADR merge.

Scope: 23 ADRs, 35 requirement files, arc42, guide. Pre-release is the
only free window to merge/amend without deprecation dances.

Passes (in order, each a scoped packet):

1. **Inventory & staleness map** (one agent, read-only): for each ADR —
   status, supersedes/amends links, contradictions with code as-built;
   for each requirement — coverage status, duplicates, contradictions.
   Output: a merge/retire/keep table.
2. **ADR consolidation**: apply the table — merge amendments into their
   target ADR (MADR supports amendment sections; prefer merging to keep
   23 ADRs readable), retire superseded ones, add `Supersedes:` links.
3. **Requirements consolidation** (runs inside the foundry migration):
   merge amended requirements, kill duplicates, renumber, EARS-ify.
4. **Consistency sweep**: ADR ↔ arc42 ↔ requirements cross-references;
   STATUS.md + AGENTS.md NOTES refreshed to match reality.

## Track 2 — Multi-agent code review campaign

**Profiles:** reviewer-pi (Terra) + codex (GPT-6.1 Sol) + quotidien
(Opus 5.5) in parallel; reviewer-omp for LSP-heavy sweeps; codeur-pi for
remediation.

Wave structure (per wave: 3 reviewers in parallel workspaces on the same
scope, merge with the `review-orchestrator` script + its v1 JSON schema):

| Wave | Scope | Reviewer emphasis |
|---|---|---|
| W1 | `libs/common/` + `libs/cli/src/` parsing core (lexer, parser, AST) | Terra: correctness/concurrency; Sol: logic; Opus: API design |
| W2 | `libs/cli/src/` validation, hooks, help/help-generation | Terra: correctness; Sol: edge cases |
| W3 | `libs/cli/tests/src/` — test quality audit | Opus: test integrity (weakened/gamed tests), coverage gaps |
| W4 | build system, scripts, examples, CI | Sol: mechanical |

Rules from the campaign:

- Reviewer packet = `packet-review.md` (verdict + P0–P3 + JSON v1).
- Merge → triage report → **human triage gate** (which P2s to take).
- Remediation packets (codeur-pi, scoped per finding batch) → re-run
  `make validate` + `trace-check` gate → re-review only the fix diffs.
- Cap: one remediation attempt per finding before escalation to a human
  discussion (research: repeated silent retries hide design problems).
- Budget note: Terra review is cheap fresh-context; do NOT give reviewers
  the whole repo — diff + touched files only.

## Track 3 — SPARK prep (surgical scoping)

Constraint: proofs can run very long → scope by unit, not by library.

1. **Proofability inventory** (codeur-pi or script): per unit in the
   core — I/O-free? exceptions used? access types? generic? Records
   eligibility for the proof scope (candidate / needs-ghost-work /
   out-of-scope). ADR-0003 defines the gold target — follow it.
2. **Ladder**: `--level=1` whole-candidate sweep (fast) → per-unit
   `--level=2 --timeout=<per-unit>` on the hot spots → escalate selected
   units to level 3 only with a stated reason.
3. **Run mechanics**: proofs run as background Paseo agents
   (`notifyOnFinish`), one unit per agent, `--report=statistics`; a
   timeout result is a scoping finding, not a failure to force.
4. **Hygiene rule (hard)**: never discharge with `pragma Annotate
   ... Assume` / `pragma Assume` / suppressed checks — proof debt is
   reported (cf. time-tracking AGENTS.md policy).
5. **Output feeds `trace_chain.yaml` PROOF layer**: each proven contract
   gets its `--@covers` anchor, so the verification report shows proof
   evidence per requirement.

---

## Execution notes (Paseo)

- Orchestrator for the whole campaign: **Orchestrateur** profile, launched
  in `prj_1328924f8e16…` (aclida-next), Paseo tools enabled.
- Reviewers get worktree-isolated workspaces (read-only intent) — they
  must not be able to "fix while reviewing".
- Remediation happens in the feature workspaces, not reviewer ones.
- Each track ends with: `paseo` orchestrator updates `STATUS.md` +
  roadmap (`roadmap.ts`) so state survives across sessions.
- Orchestration preferences (`~/.paseo/orchestration-preferences.json`)
  already encode the delegation floor, gate-first rule and ZDR
  preference — the campaign inherits them.
