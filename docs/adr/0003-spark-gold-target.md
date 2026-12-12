# Target SPARK Gold Level for Core

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-03; amended 2026-10-06 (verification ladder), 2026-12-12 (run-time assertions)
* Amended by: ADR-0046 (run-time assertions of the common sources: no `-gnata` on a project whose binary
  ships the `common/src` objects, such as `style`)

## Context and Problem Statement

Ada/SPARK supports different levels of formal verification. Should we target formal verification for Aclida,
and if so, what level?

SPARK levels:
- Stone: Valid SPARK syntax
- Bronze: Data and information flow
- Silver: Absence of run-time errors (AoRTE)
- Gold: Functional correctness proofs
- Platinum: Full functional verification

## Decision Drivers

* Target audience includes safety-critical domains (aerospace, defense, medical)
* CLI parsing has clear correctness properties that can be proven
* Need to balance verification effort with development velocity
* Competitive advantage over other CLI frameworks

## Considered Options

* No SPARK (standard Ada only)
* SPARK Bronze (data flow)
* SPARK Silver (no runtime errors)
* SPARK Gold (functional correctness)
* SPARK Platinum (full verification)

## Decision Outcome

Chosen option: a verification ladder, not one level for the whole code base:

1. **AoRTE (SPARK Silver) is the blanket target on `libs/cli`.** Every unit
   of the CLI library aims at proven absence of run-time errors.
2. **Gold (functional correctness) applies to designated core units, the
   lexer first.** The list of Gold units is owned by Track 3 of
   `docs/plans/2026-10-05-pre-release-verification.md` (§ Track 3 — SPARK
   prep), which scopes proof by unit, not by library.

Reasons:
- AoRTE is the guarantee every CLI user benefits from (no overflow, no
  constraint error on hostile input)
- Gold properties (parser termination, validation correctness) are worth
  their cost on the small parsing core, not on the whole library
- Scoping Gold per unit keeps proof run time bounded

The original 2025-12-03 outcome read "SPARK Gold Level" for the core as a
whole. The 2026-10-06 amendment replaces that blanket wording with the ladder
above; the title is kept.

**Hygiene rule.** No proof obligation is discharged with `pragma Assume` or
`pragma Annotate (..., Assume, ...)`, nor by suppressing checks. Unproved
checks are reported as proof debt (Track 3, point 4, of the plan above).

**Run-time assertions (amended 2026-12-12, ADR-0046).** The `common` objects that `style` embeds are not built with
`-gnata`: the run-time cost of their text contracts is quadratic, so these contracts are discharged by proof at the
SPARK On callers and by tests, not by run-time checks. `libs/common/aclida_common.gpr` keeps its own `-gnata`, which
does not reach those embedded objects. This leaves a visible, unassumed debt, recorded in
ADR-0046. Nothing in this section relaxes the hygiene rule above.

### Positive Consequences

* Strong safety guarantees for core parsing logic
* Differentiator in the CLI framework market
* Builds trust in safety-critical communities
* Proves no runtime errors (overflow, constraint errors)

### Negative Consequences

* Limits some Ada features in SPARK subset
* Requires SPARK toolchain knowledge
* May slow initial development
* Some dynamic features harder to implement

## Verification Targets

The following properties are the proof targets. Absence of run-time errors
(2) is the Silver target of every `libs/cli` unit; the others are Gold
targets of the designated core units:

1. **Parser termination**: The parser always terminates
2. **No runtime errors**: No overflow, no constraint violations
3. **Validation correctness**: Validated inputs meet specified constraints
4. **Help generation correctness**: Generated help matches defined structure

## Current State

* Proof is scoped per crate, on each crate's own sources: `tools/prove.sh`
  runs GNATprove one crate at a time with `--no-subprojects`; dependencies
  are read for their contracts, not proved (KI-039 in `docs/known-issues.md`).
* `common`, `style`, `reflow`, `layout`, `aclida_terminal` and `docgen` pass.
* `libs/cli` fails SPARK legality: about 600 legality errors in `SPARK_Mode`
  On units (KI-039, "Still open", point 2). Its proof is deferred until each
  unit gets either a real SPARK port or an explicit, documented
  `SPARK_Mode => Off` boundary.
* No CI proof step exists yet (KI-039).

## Links

* [SPARK User Guide](https://docs.adacore.com/spark2014-docs/html/ug/)
* Related to: NFR-SPARK-001, NFR-SPARK-002 (lineage UIDs; live:
  `requirements/backlog/hlr/hlr_13_nfr_backlog.yaml` item 4,
  `requirements/backlog/llr/llr_39_nfr_backlog.yaml` items 13 and 14)
* Proof scope and unit list: `docs/plans/2026-10-05-pre-release-verification.md` § Track 3
