# Library Visibility Policy: Ada Private Children, GPR `Library_Interface` and a Separate Ledger of the Promised API

* Status: proposed
* Deciders: the human maintainer (decisions A-PP-1, A-PP-2 and A-PP-3, 2027-01-01; see § 10 of
  `workflow/private-packages-study/SYNTHESIS.md`)
* Date: 2027-01-01
* Constrained by: ADR-0003 (verification ladder), ADR-0045 (one UTF-8 string type, private `Stored_String`)

## Context and Problem Statement

About 60 non-API library units can be `with`ed by any client today (SYNTHESIS § 1, § 3). The count is a set of
candidates: the semantic audit of PP-1 settles which of them need public exposure. From 1.0.0 on, each importable
unit is de facto API and constrains semver. The maintainer asked for the intent of Java's JPMS: visible to the
library, invisible to the user.

Ada offers two independent checks, and neither equals a JPMS qualified export (`exports p to m`):

* **Private children.** gnat1 lets only the parent's subtree name a private child (RM 10.1.2). 72 of 216 specs are
  effectively hidden this way already.
* **GPR stand-alone `Library_Interface`.** gprbuild refuses, at the client's compile phase, a direct `with` of an
  unlisted unit: `it is not part of the interfaces of its project`.

Opening the GPR list does not lift Ada privacy, and listing a private unit does not make it nameable outside its
subtree. The recipient of a shared unit is the `Aclida.*` name subtree, not a set of crates.

## Decision Drivers

* A smaller supported surface at 1.0.0, and freedom to change the rest afterwards.
* Enforcement by the tools where a tool exists.
* No renaming churn on the traceability and proof keys (`implemented_by`, `tools/proof_baseline/*.txt`).
* The framework's own crates must keep building: family-shared units are `with`ed across crates.
* Pre-release: no compatibility constraint before 1.0.0.

## Considered Options

The labels are those of Q1 in SYNTHESIS § 8.

* **Q1-A.** The combination: private children, `Library_Interface` on each library crate, and a ledger of the
  promised API that a human reviews.
* **Q1-B.** `private package` only.
* **Q1-C.** `Library_Interface` only.
* **Q1-D.** The `*.Internal` naming convention only.

## Decision Outcome

Chosen option: **Q1-A, the combination** (A-PP-1), with these rules.

1. **The ledger defines the promised API and the 1.0 client-proof surface, not the GPR list.** A producer's GPR
   list, once adopted (rule 2), is wider: it also holds the family-shared units that other Aclida crates `with`
   directly, and the closure needed by listed specs and by the bodies of listed generics. Those extra entries are
   unsupported. Clients can import them only where Ada visibility permits.
2. **Placement of shared internals.** A unit shared by several Aclida crates is a private child of the root
   `Aclida`, not an ordinary public child, when all its consumers can legally name it there: all are `Aclida.*`
   units and use it in a body, a private descendant, or a private part through `private with`.
   `Aclida.UTF_8_Storage` is the existing case (`libs/common/src/aclida-utf_8_storage.ads:30`). Ada enforces this
   placement now. The unit is listed in the producer's `Library_Interface` when, and only when, that producer adopts
   a closed interface list: `libs/cli` in the PP-2 pilot (list designed in PP-1, kept only on a go), the other
   crates in PP-4 after a go. Until then, no producer has a list. A consumer outside `Aclida.*` cannot name a
   private child of `Aclida`, and listing it does not change that; a new unit with such a consumer stays public and
   its header states the reason (rule 5). docgen's existing import, from `Aclida_Docgen.*` units, is governed by
   question Q6 (resolved: A, else B; see Resolved Questions).
3. **`*.Internal` only where a unit must be a public child for language reasons**, on the shape of
   `Aclida.CLI.Commands.Root_Command.Internal`. No mass rename.
4. **Reserved namespace** (A-PP-3). A client unit named `Aclida.*` is unsupported, as Java reserves `java.*`. A gate
   probe shows the residual bypass: the bypass is documented, not prevented.
5. **New-unit rule, effective now.** Every new internal library unit is born a private child (`private package` or
   `private generic`), under a parent whose subtree holds all its withers; for withers in several Aclida crates,
   that parent is `Aclida` (rule 2). The exception is a wither that cannot legally name a private child there (for
   example a unit outside `Aclida.*`); the unit is then public and its header states the reason.
6. **Compatibility rule.** Opening a unit later (making it public, listing it) breaks no client. After 1.0, a
   change that prevents an existing direct import breaks that importer at compile time, whether or not the ledger
   promised the unit. Examples: making a public unit private; removing a unit from a list, which also breaks the
   eligible `Aclida.*` importers, in other projects, of a listed private child; a producer's first adoption of a
   list that omits a unit clients import. The ledger only says whether that use was supported; it does not make
   it compile.

### Positive Consequences

* Both tool checks are used, and each covers a gap of the other.
* The promise to clients is explicit, and smaller than what compiles.
* The new-unit rule stops the importable set from growing while the code work waits.

### Negative Consequences

* **SPARK.** The visible contract of a public specification cannot name a private unit. The specification names it
  with `private with` in its context clause and uses it only in its private part. A visible query states the
  contract, and its completion is in the private part. This is legal and in production
  (`libs/cli/src/aclida-cli-validation.ads:51-52,426-427`). Adding `private` is not expected to change the VCs
  [SYNTHESIS § 4, assumption]. The pilot checks proof and flow in the closed configuration.
* **Traceability and proof keys are unchanged** where nothing is renamed. Moves change the keys of
  `tools/proof_baseline/*.txt`; old and new findings are compared before any baseline update.
* **Test seams** follow the P4 pattern: test-owned children of the public parent expose private entry points
  (`aclida-cli-parsing-lexer-test_seam.ads`). White-box test roots reach hidden units through the `open`
  scenario value (Q3-A, Resolved Questions).
* **The family boundary is a name subtree.** A user unit `Aclida.X` reaches the shared private children. Only rule 4
  closes this, and it is a policy.
* The mechanism needs a pilot before it is applied to every crate (PP-2, go/no-go).

## Pros and Cons of the Options

### Q1-A, chosen: the combination

* Good, because both tool checks apply, and the ledger separates "importable" from "supported".
* Bad, because it is the most work: planning estimate 11.5 to 17.5 days (firm after PP-1; Q4-B would add 1 to 2).
* Bad, because listed family-shared private children stay importable, though unsupported, by every eligible
  descendant, including a client unit that declares a reserved `Aclida.*` name (rule 4).

### Q1-B: `private package` only

* Good, because it is the cheapest (rough estimate 5 to 8 days, not recomputed per sub-lot).
* Bad, because units that a public spec outside their hierarchy names cannot become private (provisional 12 to 29,
  counted in PP-1), and a user unit named `Aclida.CLI.X` bypasses the check.

### Q1-C: `Library_Interface` only

* Good, because it is one project-level switch, and the 72 specs already private stay private.
* Bad, because family-shared units that stay public in Ada are listed, so any client can import them. Rough
  estimate 7.5 to 10.5 days, because it also needs the pilot.

### Q1-D: `*.Internal` naming only

* Good, because it is visible in the source.
* Bad, because no tool enforces it, and a rename changes the `implemented_by` and proof-baseline keys.

## Schedule (A-PP-2: four stages)

| Sub-lot | Content | When |
|--|--|--|
| PP-0 | this ADR, the style-guide rule, the reviewer checklist line; documents only | now |
| PP-1 | fresh inventory and per-unit audit; pilot interface list of `libs/cli` | after lot 2b phase 1 |
| PP-2 | pilot of the closed `libs/cli` library, one oracle per question, each in its own configuration: producer builds, closed consumers, proof, flow and the client-proof verdict in `closed`; white-box test and coverage roots with the test access Q3 decides; go/no-go | after PP-1 (Q3-A, Q4-A decided) |
| PP-3 | `private` on the audited candidates, `private with` conversions, leak redesign | after PP-2; may overlap the KI-045 study |
| PP-4 | `Library_Interface` on the other library crates, probes extended to them | after PP-2, with PP-3 |
| PP-5 | lexer and parser exposure once the KI-045 types are final | with KI-045, before T3-6a2 |
| PP-6 | ledger and lists reviewed against the API reference pages | lot 11 |

Rollout conditions:

* The code waits for lot 2b phase 1, because KI-051 K4 to K6 rework most of the affected units and lot 2b changes
  the crate boundaries.
* Proceed to PP-4 only on a PP-2 go. On a no-go, the fallback is Ada privacy plus the ledger, without
  `Library_Interface`.
* The lists are final after PP-5, and the ledger and lists are fixed before T3-4, so that the 1.0 client proof runs
  against the final closed surface. Lot 11 reviews them against the API reference.
* PP-0 closes with a reviewer checklist line: for each new internal unit, check its private-child declaration or
  the reason in its header.

Total planning estimate: 11.5 to 17.5 days.

## Resolved Questions

Answered by the human on 2027-01-02 (SYNTHESIS § 10, A-PP-5 to A-PP-7); they were open when this ADR was proposed.

* **Q3, test access: A.** One scenario variable per library crate, `closed` by default, `open` only in the manifests
  of the white-box test roots (for cli: `libs/cli/tests`, `env_read_failure`, `validation_truncation`), the
  equivalent of Java's `--add-exports`. `open` lifts the GPR rule only; the Ada rule and the test seams stay.
  Examples, `check-client`, docgen, the probes and the client-proof fixture build `closed`.
* **Q4, 1.0 distribution: A.** Alire only (build from sources). The producer warning "not in the interface set but
  it is needed by" is turned into a build error. A `gprinstall` distribution can be added after 1.0: adding units
  to a list breaks no client.
* **Q6, docgen's import of `Aclida.CLI.Diagnostics.Rendering`: A, else B.** A narrow public operation ("emit a
  diagnostic on standard error") added to the promised-API ledger, designed during lot 2b, which already reworks
  the presentation API; `Diagnostics.Rendering` can then close if PP-1 finds no other importer outside its
  hierarchy. If lot 2b shows A is not possible, fall back to B: list the unit in cli's interface as an unsupported
  family unit (`libs/docgen/src/aclida_docgen-options.adb:47,612,618`).

## Links

* Study: [SYNTHESIS.md](../../workflow/private-packages-study/SYNTHESIS.md) (r4; § 1 answer, § 2 Java to Ada
  mapping, § 5 schedule, § 8 questions, § 10 decisions)
* [ADR-0003](0003-spark-gold-target.md): verification ladder
* [ADR-0045](0045-utf8-string-type.md): private `Stored_String`, the existing private-child precedent
  (`Aclida.UTF_8_Storage`)
* Ada Reference Manual 10.1.2 (context clauses, private children)
