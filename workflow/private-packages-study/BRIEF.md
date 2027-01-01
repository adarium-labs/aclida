# Private packages study — common brief

Same brief for both independent studies (`claude.md`, `codex.md`). Written by the orchestrator; it carries the
question, not a conclusion.

## Question (human, 2027-01-01)

"Is it possible and relevant to turn the packages used only internally (not meant for users) into
`private package` units? Study WHEN to do it, probably after the re-architecture into several crates (lot 2b,
library split), before v1."

Clarification of intent (human, 2027-01-01): "do as in Java: packages usable/visible only by my library, that are
not part of the user API". The target model is visibility at the LIBRARY/MODULE level (Java JPMS: packages not
listed in `module-info` `exports`, qualified exports `exports p to m`; also package-private), not only the Ada
hierarchical visibility.

## Context

- Aclida: Ada 2022/SPARK CLI framework, pre-1.0 (no release, breaking changes free; release target 1.0.0 once
  `libs/cli` is proved). Crates under `libs/`: cli, common, docgen, style, reflow, layout, aclida_terminal.
  Test suites are separate GPR projects/crates (`libs/*/tests`); examples under `libs/cli/examples/`.
- Inventory of units and their withers: `workflow/private-packages-study/inventory.md` (facts, counts).
- Spike results (compiler/gprbuild behaviour): `workflow/private-packages-study/spike-report.md` and
  `spikes/private-packages/` (when present).
- Plans: `docs/plans/2026-11-22-road-to-1.0.0.md` (line 66: lot 2b library split), `workflow/lib-split-study/`
  (SYNTHESIS.md), `STATUS.md`, `docs/plans/2026-10-31-track3-spark-prep.md`, KI list `docs/known-issues*`.
- Proof: ADR-0003 (verification ladder), `docs/proof/boundaries.md`, `tools/proof_baseline/`, `tools/prove.sh`.
- Traceability: `--@covers` tags in tests, `code_inventory.json`, `requirements/`, `gmake trace-check`.
- References: `/home/heziode/workspaces/aclida-next/existing/frameworks/` (clap, click, cobra, cliffy,
  commander.js, oclif, optparse-applicative, picocli); cite file:line.
- Project rules: AGENTS.md, CLAUDE.md, `.opencode/ada-lessons-learned.md`. Diagrams in Mermaid only.

## What the study must establish

1. Inventory reading: per crate, how many units are user API / internal used outside their hierarchy / internal
   confined to their hierarchy / test seams; who withs them. Numbers from `inventory.md`, checked where you rely on
   them.
2. Ada feasibility (RM 10.1.2, 8.1; `private with`): a private child is visible only to the bodies of its parent
   hierarchy and to private parts / private descendants; constraints on public children that depend on it in
   their spec; effect on the AUnit test crates (they `with` internal units today, e.g. the private string
   pipeline test seam "P4"), on docgen (separate crate), on the examples. Alternatives: conventional public
   `*.Internal` units, GPR stand-alone library `Library_Interface` / `Interfaces`, others; comparison.
3. Java → Ada mapping (explicit):
   - `private package` (scope = parent hierarchy, not the crate; e.g. a private `Aclida.CLI.X` is invisible to
     docgen and to the test crate) vs GPR stand-alone library `Library_Interface` / `Interfaces` (scope = library,
     the closest equivalent of JPMS `exports`) vs a `*.Internal` naming convention; which one, or which
     combination, gives "visible to my library, not to the user";
   - the equivalent of qualified exports: internals shared between crates of the Aclida family (common → cli,
     cli → docgen, test crates) but hidden from users; effect of the future crate split (lot 2b) on this choice;
   - what the compiler enforces vs mere convention, and how Alire/gprbuild enforce it on the client side (a user
     who `with`s a unit not listed in `Library_Interface`: error? warning? nothing?) — rely on the spike results.
4. SPARK/GNATprove: effect on proof, flow, contracts (Pre/Post citing internals), `SPARK_Mode => Off` boundaries,
   proof baselines; known GNAT 16.1 / gnatprove 16.1 limits. gnatcov coverage and traceability: does anything
   break?
5. Relevance: benefit (smaller 1.0 API surface, fewer public contracts to stabilise and prove, post-1.0 refactor
   freedom without semver breaks), cost (dev-days, test churn), risks. Practice of the reference frameworks
   (clap `pub(crate)` / `#[doc(hidden)]`, cobra `internal/`, picocli, click `_internal`, …) with file:line.
6. Schedule: before / during / after KI-051 K4-K8, T3-13, lot 2b (library split), KI-045, the T3-* proof lots.
   Argued recommendation + estimate in days + split into sub-lots.
7. Questions for the human: self-contained, options + recommendation (written in French in the synthesis).

## Constraints

- Read-only on the repository except your own output file. No build of `libs/cli` with `gmake`; no heavy
  gnatprove. Cite file:line for every claim about the code. English. Mermaid only for diagrams.
- Mark each claim as VERIFIED (you read the code / the spike output) or ASSUMED.
