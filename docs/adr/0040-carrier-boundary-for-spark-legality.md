# Carrier Boundary: SPARK Units Store Handler Indices, a SPARK_Mode Off Package Owns the Access Values

* Status: superseded by [ADR-0042](0042-callback-carriers-documented-off-boundary.md) (human decision 2026-11-04)
* Deciders: Project maintainers (human decision); the orchestrator's T3-3a measurements, recorded in `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3a
* Date: 2026-11-03
* Superseded by: ADR-0042 (decision 2; sections "Index guarantees" and "Trust boundary"; decisions 1 and 3 carried forward)
* Constrained by: ADR-0003 (verification ladder, no `pragma Assume`), ADR-0015 (captured handles), ADR-0038 (public handler API surface), ADR-0006 (`String_Type`)
* Requirements: KI-039 (SPARK legality), KI-045 (fixed capacities, lifted by T3-3)

## Context and Problem Statement

`libs/cli` does not pass SPARK legality: `tools/proof_baseline/cli.txt` holds 3 150 legality and flow errors (KI-039). The largest family is "not allowed in SPARK (due to record component type whose primitive equality is not in SPARK)": a record that stores an access-to-subprogram value has no primitive equality in SPARK, so every record containing one is illegal, and so is every unit that mentions it. The carriers are `Predicate_Function` (inside `Prerequisite_Definition`, inside `Command`, inside `Execution_Context`), `Handler_Procedure`, `Hook_Procedure` and the middleware procedures.

The T3-3 plan first estimated the work from the association counts (up to 2 856 of the 3 150 errors "associated" with carrier types). The T3-3a spike replaced that estimate with measured FIXED sets. Flow-only runs (`tools/prove.sh cli -- -k --mode=flow`, compared as multisets against the pristine baseline):

| Change (scratch branch) | Findings | FIXED | NEW |
|---|---:|---:|---:|
| Baseline `425cf64` | 3 150 | — | — |
| `Predicate_Function` as index (E2) | 107 | 3 062 | 19 |
| `Handler_Procedure` as index (E1) | 2 903 | 299 | 52 |
| Both (E12) | 107 | 3 062 | 19 |
| Both, `Handler_Id` private with a SPARK full view (E12a) | 107 | 3 062 | 19 |

The predicate is the root: removing it removes whole families (all 1 047 direct family-A errors, the `assoc_rejected_type` entries of B and C). The handler alone removes only 299 and nothing once the predicate is fixed. The 2 856 ceiling counted a cascade, not independent causes, and it is superseded by these measurements.

The 19 NEW findings of E2 were unreachable while the predicate blocked analysis; they expose the next layer: 12 access-equality findings on `Hook_Procedure` (`aclida-cli-hooks.ads`), 2 middleware findings in `aclida-cli-execution.adb` (`Execute_Next_In_Chain'Access` and `Evaluate_All`), 3 genuine `Always_Terminates` findings in `aclida-cli-command.adb` now reachable, and 2 `limited with` findings that the spike itself introduced.

Two shapes were on the table for the carriers: (a) an explicit `SPARK_Mode => Off` boundary with a narrow typed interface, and (b) a handler registry that stores an index instead of the access value (ADR-0015 precedent). The spike shows they converge: index handles stored in SPARK units, access values owned by an Off package. The shape that does not work is hiding the access type itself in a private part under a record that instantiates `SPARK.Containers.Formal.Vectors`, which fails with `premature use of type with private component`.

What remained open was whether the public API may keep taking `Foo'Access` and store indices behind it, or must expose indices to users. This ADR records the answer.

## Decision Drivers

* **Measured reduction**: the boundary must let the prover analyse the carrier-dependent units, with zero NEW findings per step.
* **Public API stability**: user code writes `Handler => Foo'Access`; the pre-release freedom (AGENTS.md) allows breaking changes, but the handler API is the main user-facing surface and should not change shape without need.
* **AoRTE**: no run-time error by design (`Constraint_Error` from a fixed table capacity is an AoRTE hole, not an acceptable limit).
* **Small trusted surface**: whatever is not proved must be one narrow, documented interface, reviewed and tested.
* **Layer-by-layer delivery**: each step is re-measured, so a regression is attributed to one change.

## Considered Options

* **Option A: explicit `SPARK_Mode => Off` boundary** with a narrow typed interface around the records that hold access values.
* **Option B: handler registry with index handles** instead of stored access values (ADR-0015 precedent).
* **Option C: expose indices in the public API** (users call `Register` and pass the returned id).

## Decision Outcome

Chosen option: **A and B together, as one design**, because the measurements show them to be the same design for the prover (E2 and E12a give identical finding sets), and the decision keeps the public surface unchanged. Option C is rejected: it moves the access-value handling onto every user and gives no proof benefit over an Off overload.

The decided shape:

1. **Public API keeps `Foo'Access`.** The access types become `not null` access-to-subprogram types, so a null handler is impossible by construction. An Off overload of the attach and register operations takes the access value, registers it, and stores the resulting index in the SPARK records. The index overloads are the ones the SPARK units use.
2. **The access table lives in a `SPARK_Mode => Off` package and is unbounded.** It is a standard Ada container with no capacity limit and no `Constraint_Error` from the table itself. Its narrow interface is `Register` (returns an index) and `Invoke` / `Evaluate` (take an index). The interface carries a `Global` contract that is **admitted, not proved**: reviewed and tested, and documented as the trust boundary of the proof. The table is held in a **protected object** (decided 2026-11-03), so `Register`, lookup and `Invoke` / `Evaluate` are safe to call from several tasks and users get no new ordering constraint.
3. **T3-3 proceeds layer by layer from the root, not from the association ceiling.** Order: `Predicate_Function` first, then `Hook_Procedure`, then the middleware procedures (`Middleware_Procedure`, `Next_Procedure`, `Evaluate_All`). After each layer, re-run `tools/prove.sh cli -- -k --mode=flow` and compare the findings as a multiset with the previous run: the FIXED and NEW counts are recorded per layer, and any NEW finding stops the layer.

```mermaid
flowchart TD
  U["User code<br/>Handler =&gt; Foo'Access"] --> API["Public API (SPARK_Mode On)<br/>Attach_Handler, not null access types"]
  API -->|"Off overload: Register"| REG["Access table (SPARK_Mode Off)<br/>unbounded container of access values in a protected object<br/>Global contract admitted, not proved"]
  REG -->|"index: private Handler_Id"| REC["SPARK records store indices only<br/>Command, Execution_Context, Hook_Entry, Middleware_Entry"]
  REC -->|"index overload"| DISP["Dispatch: Invoke(Id, Context) / Evaluate(Id)"]
  DISP -->|"look up index"| REG
  REG -.->|"access value called here"| U
```

### Index guarantees

An index is valid by construction, not by check:

* The index type is **private**, with a full view that is SPARK (a subtype of `Natural`, the shape E12a showed flow-analysable). Code outside the Off package cannot convert an integer to an index, so SPARK code can obtain an index only from `Register`.
* The table is **append-only**: no operation removes or reorders entries, so an index obtained from `Register` stays valid for the life of the program. The precondition of `Invoke` and `Evaluate` (`Is_Registered (Id)`) then holds at every call site, because the only source of indices is `Register`; the contract states it and the tests check it.
* `Register` returns the existing index when the same access value is registered twice (deduplication), so the table grows with distinct handlers only.
* The only run-time failure left in the table is `Storage_Error` on memory exhaustion while growing it. That is the same out-of-memory situation every unbounded container in the framework has, and it is outside the AoRTE claim for the SPARK units; the Off package states it in its header.

The index type's private full view and the append-only rule are what the prover needs; the Off package's body is what the reviewers and tests need to check.

### Trust boundary

The proof covers the SPARK units and the declared `Global` of `Invoke` / `Evaluate` (`Global => (Input => Table)`). It does **not** cover the bodies of the Off package, nor the behaviour of the registered handlers: a handler can mutate anything its closure reaches, and the contract says nothing about it. This is the same gap `Execute_Command` already has. Mitigation: the Off package is small (register, lookup, invoke), each entry point has a test, the package header states the admitted contract, and changes to it go through review.

The T3-3a spike noted that the `Table` abstract state has no `Initializes` contract (flow warns "no subprogram exists that can initialize abstract state"). The shipping version closes it with an `Initializes` / `Part_Of` story, as a T3-3 task, not as part of this decision.

### Positive Consequences

* The root of family A (1 047 direct errors) and the `assoc_rejected_type` tiers of B and C go away with the predicate layer (E2: 3 062 FIXED, 19 NEW, listed in the plan).
* The SPARK units can be analysed, so the flow evidence (`Always_Terminates`, `Data Dependencies`) covers the execution core for the first time.
* The public handler API keeps its shape: `Handler => Foo'Access` compiles unchanged. Users gain a compile-time guarantee against null handlers.
* The handler table adds no capacity: the spike's 1 024-entry limit (which failed with `Constraint_Error`) is not carried into the shipping design.
* The index design is the same as ADR-0015's captured handles: a handle obtained from registration, not from a name or position.

### Negative Consequences

* A part of the design is trusted, not proved: the Off package bodies and the admitted `Global` contract. The proof claim is therefore "the SPARK units are AoRTE and flow-clean given the admitted contract", not "the whole library is proved".
* Handler identity changes from the access value to an index inside the records. Code that compares stored handlers (`Get_Handler (...) = Simple_Handler'Access`) must compare the handler through the table, not the record field.
* The table is package state shared by the whole program instead of living in each command record. It is wrapped in a protected object (human decision, 2026-11-03), so it stays task-safe without asking users to register before starting tasks; the cost is one lock per registration and per dispatch lookup, and a handler must not re-enter the table's protected operations from inside its own call (the lookup returns the access value and the call happens outside the protected action).
* Spike consequences still open: `libs/cli/tests` and the examples do not compile against the spike branches and must be updated in T3-3; the `docgen` crate's `Command_Handlers` call sites change too.

## Pros and Cons of the Options

### Option A: explicit SPARK_Mode Off boundary

* Good, because it isolates the access values in one package, with a narrow typed interface.
* Good, because it needs no new user-visible concept.
* Bad, because a boundary that stores the access values inside the records themselves is illegal (the premature-use failure); the boundary must sit behind an index, which is option B.

### Option B: handler registry with index handles

* Good, because the SPARK records store an index that the prover can analyse; the measured FIXED set is the same as the opaque-handle variant (E12a).
* Good, because it follows ADR-0015 (handles, not names).
* Bad, because the access values move to an Off package whose contract is trusted.

### Option C: expose indices in the public API

* Good, because nothing is trusted inside the library: users own the table.
* Bad, because every user registers and carries indices, the handler API changes shape, and the proof gain is the same as option B.

## Consequences by area

**What becomes provable.** The SPARK legality of `Execution`, `Command`, `Execution_Context` and the hook and middleware carriers, once their layers land. The 3 062 predicate-layer FIXED findings are measured (E2). The hook and middleware layers must clear the 12 access-equality findings in `aclida-cli-hooks.ads` and the 2 middleware findings in `aclida-cli-execution.adb`; the 3 `Always_Terminates` and 2 `limited with` findings need their own fixes. Each layer is measured when it lands.

**What stays outside proof.** The Off package bodies and the admitted `Global` contract of `Invoke` / `Evaluate`, and the bodies and side effects of user handlers. Mitigation is in the Trust boundary section: a small package, tests on each entry point, review of changes to the package.

**AoRTE.** `not null` makes the null-handler case impossible. The table has no capacity limit, so no `Constraint_Error` from it. An index is invalid only if it did not come from `Register`, and the private index type makes that impossible in SPARK code. The remaining failure is `Storage_Error` on memory exhaustion, documented as outside the SPARK claim.

**API stability.** No source change for users who write `Handler => Foo'Access`. The one source change is that passing `null` no longer compiles, which is the intended effect. Users of the Off overload see no change either.

**Tests and examples.** `libs/cli/tests` (for example `Get_Handler (...) = Simple_Handler'Access` in `aclida_execution_tests.adb` and the `Predicate` field tests) and the examples are updated in T3-3. The table gets its own AUnit suite: register, deduplication, invoke by index, the precondition on an unregistered index (which must not be reachable from SPARK), and growth past the initial capacity.

**Follow-ups.**

* T3-3: layered implementation (predicate, then hooks, then middleware), each re-measured with `tools/prove.sh cli -- -k --mode=flow` and a multiset FIXED/NEW comparison; `Initializes` / `Part_Of` for the table state; test and example updates; the `docgen` call sites.
* KI-045: the capacities of the CLI context (`Max_Extended_Options`, `MAX_UNKNOWN_PARAMETERS`) are lifted with T3-3, as recorded in KI-045 ("to be lifted with T3-3"). This ADR does not change those capacities by itself.
* KI-039: shrinks with each layer; it closes when the `libs/cli` baseline is empty or every remaining entry is documented.
* T3-2 (X3 seam, 4 B entries) and T3-6 (constrained generics, `unresolved`) are unchanged by this decision.

## Links

* Refines: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3 (scope from the root, not from the association ceiling)
* Related to: ADR-0015 (captured handles; the index design follows it), ADR-0038 (handler API surface)
* Constrained by: ADR-0003 (verification ladder; the admitted contract is the recorded exception, not a `pragma Assume`)
* Known issues: KI-039 (SPARK legality, shrinks), KI-045 (capacities, lifted with T3-3)
