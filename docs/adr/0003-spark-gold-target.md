# Target SPARK Gold Level for Core

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-03

## Context and Problem Statement

Ada/SPARK supports different levels of formal verification. Should we target formal verification for Aclida, and if so, what level?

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

Chosen option: "SPARK Gold Level", because:
- Provides meaningful correctness guarantees
- Proves absence of runtime errors (important for CLI tools)
- Can prove key functional properties (parser correctness)
- Achievable without excessive verification effort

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

The following properties will be formally proven:

1. **Parser termination**: The parser always terminates
2. **No runtime errors**: No overflow, no constraint violations
3. **Validation correctness**: Validated inputs meet specified constraints
4. **Help generation correctness**: Generated help matches defined structure

## Links

* [SPARK User Guide](https://docs.adacore.com/spark2014-docs/html/ug/)
* Related to: NFR-SPARK-001, NFR-SPARK-002
