# Callback Carriers: Registrant Obligation and Opaque Handles, E-pull as the Terminal Layer

* Status: accepted (human decision 2026-11-04)
* Deciders: Project maintainers (human decision 2026-11-04); evidence from the two carrier studies and their cross-validation, listed in § Links
* Date: 2026-11-04
* Supersedes: ADR-0040 (its decision 2, sections "Index guarantees" and "Trust boundary"; its decisions 1 and 3 are carried forward)
* Amends: ADR-0041 (decision 2: exception policy for user validators and callbacks)
* Constrained by: ADR-0003 (verification ladder; hygiene rule; one recorded exception, ASM-CB-1, pending human decision), ADR-0010 (result types), ADR-0015 (captured handles; no name or index lookup), ADR-0041 (conversion failure as a result)
* Requirements: KI-039 (SPARK legality), KI-045 (fixed capacities, lifted with T3-3)

## Context and Problem Statement

`libs/cli` does not pass SPARK legality: `tools/proof_baseline/cli.txt` holds 3 150 legality and flow findings (KI-039). ADR-0040 attributed the cause to records that store access-to-subprogram values, and decided an index table in a protected object to hold the callbacks. Two independent studies and a cross-validation (§ Links) show that both the causal premise and the need for the table are wrong:

* The root cause is the profile of `Predicate_Function` (`libs/cli/src/aclida-cli-prerequisites.ads:57` on this branch), which names `Aclida.CLI.Context.Execution_Context` through a `limited with` view. Narrowing that profile alone removes 3 062 of the 3 150 findings (§ Causal account).
* The contract ADR-0040 admits for invocation, `Global => (Input => Table)`, is false: a callback may call `Register`, which writes `Table`. A protected object serializes access to the table but does not make the frame true.
* A second package-level variable sits on the carrier path and ADR-0040 does not mention it: `Chain_State` (`libs/cli/src/aclida-cli-execution.adb:244-253` on this branch; the studies cite `:245` at base `9317ea9`). It is the cause of "access to subprogram with global effects is not allowed in SPARK" for middleware, and a task-safety hole.

The question for this ADR: which carrier design makes the carrier records legal, keeps `Handler => Foo'Access` for users, holds no package-level state on the callback path, and states the invocation obligation truthfully?

## Decision Drivers

* **Measured legality per layer**: each layer is re-measured with the same flow-mode multiset gate, so a regression is attributed to one change.
* **No run-time error by design (AoRTE)**: no capacity limit, no index validity argument that the prover cannot see, no null handler.
* **No package-level state on the callback path**: no table, no registry, no protected object, no `Chain_State`.
* **Public API stability**: user code keeps writing `Handler => Foo'Access`.
* **Truthful contracts**: a contract may say what a callback does to its parameters. It may not say anything about state the library owns.
* **Small trusted surface**: whatever is not proved is one narrow, reviewed, tested interface.

## Causal account

Three mechanisms are involved. Earlier documents used "carrier types" for all of them, which hid the difference between them.

| # | Mechanism | Where (this branch) | Fix |
|---|---|---|---|
| M1 | A profile names a type seen only through `limited with`; the cycle is `Context -> Command -> Prerequisites -> Context`, so `Prerequisite_Definition`, `Prerequisite_Vector` and `Command` are illegal | `aclida-cli-prerequisites.ads:57` (`limited with` view of `Execution_Context`) | Hide the profile behind an opaque handle (E), or narrow it (B) |
| M2 | `=` on access values inside SPARK expressions | `aclida-cli-hooks.ads:273-275`, 12 findings | Opaque handle equality, or an Off equality helper |
| M3 | `'Access` of a subprogram with global effects, caused by `Chain_State` | `aclida-cli-execution.adb:244-253`; `Execute_Next_In_Chain'Access` | An explicit `Chain` value per run |

The 1 047 messages "record component type whose primitive equality is not in SPARK" are a downstream symptom of M1: `Command` stores a `Prerequisite_Vector`, the vector instance fails because its element is illegal, and its equality is then reported as not in SPARK. Access-to-subprogram components are legal in SPARK once their profile is complete (`carrier-options-2026-11.md` §2.1, prototypes `b1`, `b2`, `e1`). Only `=` on an access value is not.

### Measurements

Flow-mode runs (`tools/prove.sh cli -- -k --mode=flow` equivalent), compared as multisets of `error:` lines against the baseline.

| Run | Change | Errors | FIXED | NEW (errors) | Source |
|---|---|---:|---:|---:|---|
| E0 | Baseline `9317ea9` | 3 150 | - | - | `carrier-options-2026-11.md` §3, table E0 |
| E6 | `Predicate_Function` profile narrowed (stand-in parameter), no table | 102 | 3 062 | 14 | same, E6 |
| E3 | Opaque `Predicate_Handle` (private part Off) plus Off `Callbacks` child, 3 files, 50 lines | 102 | 3 062 | 14 | same, E3 |
| E5 | Layer-1 branch 3c9362c (protected table) | 102 | 3 062 | 14 | same, E5 |
| E4 | E3 plus an Off `Callbacks_Equal` helper behind `Hooks_Equal` | 78 | 3 074 | 2 | same, E4 |

The second measurement is independent: the Boolean stand-in profile removes the same 3 062 findings (`carrier-study-astra-2026-11.md` § Root cause, causal scratch intervention table). `cmp` of E3 against E5 gives zero differences in both directions (`carrier-options-2026-11.md` §3). The protected table, its `Initializes`/`Part_Of`, `Is_Registered` and the forged-index story therefore buy the prover nothing.

**Counting convention.** The NEW counts differ between documents only because of what is counted; the FIXED count (3 062) is the same everywhere:

* 14 NEW = error lines only (`carrier-options-2026-11.md` §3).
* 17 NEW = all findings, including 3 termination checks (`Always_Terminates`) in `aclida-cli-command.adb` that become reachable (`carrier-study-astra-2026-11.md` § Root cause; `carrier-crossval-glm-2026-11.md` § Root cause, reconciliation table).
* 19 NEW = the T3-3a count, 14 errors plus 3 termination checks plus 2 `limited with` artefacts that the spike itself introduced (`carrier-crossval-glm-2026-11.md` § Root cause; `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3a).

From this ADR on, each layer's gate records both errors and all findings, so figures stay comparable across runs.

## Considered Options

* **Option 0040: table with indices** in a protected object (ADR-0040). Refuted by E3 ≡ E5 and by the false contract.
* **Option A: per-application registry** with integer handles.
* **Option B: contracted access-to-subprogram types** stored directly in records.
* **Option C: tagged handler objects** with class-wide contracts.
* **Option D: compile-time binding through generics.**
* **Option E: opaque private handles** with an Off dispatch layer. Chosen, applied layer by layer.
* **Option E-pull: sans-IO core**, where the proved core never calls user code and an Off driver is the only caller. Chosen as the terminal layer, after the spike in § Decision Outcome.

## Decision Outcome

Chosen: **E now, layer by layer in the order predicate, hooks, middleware, handler; then E-pull as a committed terminal layer for the prerequisite, hook and handler sequence**, once spike S1 (§ 4) has produced a prototype.

### 1. Shape of Option E

For each callback family the design uses one package pair:

* `<Family>_Handle`: SPARK spec. `type Handle is private`, `No_Handle`, `Is_Null`. The private part is `SPARK_Mode => Off`; its full view is a nullable access-to-subprogram type, with the cyclic profile hidden there. `No_Handle` is the sentinel `null` of that full view, and it is the default value of a handle field.
* `<Family>_Handle.Callbacks`: `SPARK_Mode => Off`. Declares the public `not null` access type that users write `Foo'Access` against, plus `To_Handle`, `Evaluate` and `Invoke`.

Rules:

* SPARK records store `Handle` values. There is no table, no registry, no index, no protected object and no package variable.
* A `Handle` is a plain value. A non-default handle comes only from `To_Handle`, whose input is the user's `not null` access value, so a registered handle is never null. `No_Handle` is the only null value; it marks an absent callback (for example, a command without a custom predicate). `Is_Null` tests for that absent case, and the dispatch precondition `Pre => not Is_Null (H)` excludes it.
* The explicit `Chain` replaces `Chain_State`. A `Chain` is created on the stack for each run by `Run_Middleware_Stage`. `Proceed (Next, Context)` replaces `Next (Context)` for middleware authors, with the rely/guarantee postcondition `Next.Activation = Next.Activation'Old` (prototype `m1`, `carrier-options-2026-11.md` appendix A).
* Handle equality is `=` on the handle. For hooks, the full-payload comparison is kept: priority, command identifier, hook point and handle (prototype `e1`). If the layer gate shows that handle equality is not legal on the real code, the fallback is the measured Off helper (E4).
* Where a predicate is stored in a formal vector, the handle type is declared in its own package. A test instance in the same package as the record fails with `premature use of type with private component` (the T3-3a failure; reproduced in `carrier-options-2026-11.md` §3, prototype `a1`).

```mermaid
flowchart TD
  U["User code: Handler => Foo'Access (not null)"] --> CB["Callbacks child (SPARK_Mode Off)<br/>To_Handle, Evaluate, Invoke"]
  CB --> H["Handle (SPARK spec, Off private part)<br/>full view: the access value"]
  H --> REC["SPARK records store Handle values<br/>Prerequisite_Definition, Hook_Entry, Chain"]
  REC --> CORE["Proved core: ordering, Chain bookkeeping, AoRTE"]
  CORE -->|"Invoke (Handle, Context), Pre: not Is_Null"| DISP["Dispatch body (Off), one line"]
  DISP -.->|"only call of user code"| U
```

**Public API.** `Handler => Foo'Access` compiles unchanged. Passing `null` no longer compiles, because the type is `not null`. Tests and examples that compared `Get_Handler (...) = Foo'Access` compare through `Callbacks.Is_Same` or `Evaluate` instead. Users cannot register a callback from SPARK code; the registration surface is already `SPARK_Mode => Off`, so nothing that is proved today is lost.

### 2. Invocation contract: a registrant obligation

**Frame model.** SPARK gives a call through an access-to-subprogram type a frame: the designated subprogram has no global inputs and no global outputs, only its parameters. The AdaCore SPARK User's Guide says that a subprogram used with the `Access` attribute must have no global inputs and no global outputs (paraphrased from the section, not quoted), so the rule covers reads as well as writes ([SPARK User's Guide, Pointer Support, Ownership, and Dynamic Memory Management, access-to-subprogram section](https://docs.adacore.com/spark2014-docs/html/ug/en/source/access.html); the page is from release 27.0w, and the toolchain here is GNATprove 15.1, so the rule is to be re-checked against that version when the layers are measured). The check is made only at an analysed SPARK `'Access` expression: GNATprove rejects the `'Access` of a `SPARK_Mode => On` target that has global effects (`b4`), and it checks the target's `Pre` and `Post` against the access type's contract at that point. The registration path of this design is `SPARK_Mode => Off`, so there is no analysed `'Access` expression on it. The access type's contract is **admitted** on that path, not checked, unless a demo shows otherwise. `Global` cannot be placed on an access-to-subprogram type (`b1`; `carrier-study-astra-2026-11.md` § Direct callbacks). This ADR adopts the same frame as the obligation for the library's Off dispatch.

**Invoke contract.** `Invoke (H : Handle; Context : in out Execution_Context) with Global => null, Pre => not Is_Null (H)`:

* `Global => null` is an **obligation on the registrant**: the callback reads and writes no global state other than its parameters. It is not a fact about arbitrary Ada code. The Off body cannot verify it; GNATprove does not look inside it.
* The contract speaks only of parameters. No clause refers to state the library owns (the engine, `Root_Command`, `Chain`, or any table).
* The entry points that call `Invoke` (`Execute_Command` and above) inherit the same admission. This is stated in their documentation.

**Alias leaks are a verification obligation.** The obligation that no callback can reach library-owned state through a captured pointer is to be checked, not only documented, by the following (none of them is in force yet):

* Review checklist item: no registered callback captures an access value or pointer into the executing engine, `Root_Command` or `Chain`. The checklist is part of the review of any change to an Off dispatch body or a registration site.
* An audit of examples and tests for handlers that mutate the executing `Root_Command` (`carrier-options-2026-11.md` §8, "Re-entrancy rule R1"). This audit has not been run.
* The exposed-check audit (`gnatprove -k`, full mode) is re-run at each layer, not only flow mode.

### 3. Exception policy (amends ADR-0041, decision 2)

ADR-0041 decision 2 said that an exception escaping a user validator propagates, with no catch-all at the boundary. This ADR changes that rule for the Off dispatch only:

* The Off dispatch body of each family catches any exception raised by a callback or a validator (`when E : others`) and returns a `Callback_Raised` outcome. The outcome carries the exception name and message.
* `Callback_Raised` is a distinct outcome. It is never a validation failure (`Validation_Result` failure), and it is never reported as "invalid value".
* The proved core receives total results for exceptions caught at the callback boundary: `Callback_Raised` is a value of the outcome type, so no such exception has to cross a SPARK frame. Totality is not claimed beyond that boundary (next bullet).
* Exceptions that are not caught at the callback boundary are not converted, and they propagate unchanged. This covers exceptions raised while building the outcome, the diagnostics, the driver loop of § 4, and finalization. It also covers `Storage_Error` raised in those places. The fallback is the existing `Run_Core` path (LLR `llr_7_exit_codes`), which prints the exception identity and re-raises.
* Task abort is not exception propagation and is not handled here. The run is terminated without an outcome.
* Reporting of `Callback_Raised` is best effort. If building the diagnostic for a `Callback_Raised` itself fails, that failure propagates as stated above.
* The core maps `Callback_Raised` to an internal-error diagnostic and exit code 3. The diagnostic prints the exception name and message.
* What an embedding caller sees changes. Before this ADR, an exception from a callback or validator propagated out of the run entry point. After it, a callback or validator failure returns the internal-error result with exit code 3 and the diagnostic as a value; no exception leaves the run entry point for that failure. This differs from propagation: the caller is not interrupted by an exception and must read the result. Exceptions outside the callback boundary still propagate as stated above.
* The user contract for validators is unchanged: a validator returns a result to reject a value; raising is a defect.

ADR-0041 is amended in place with an "Amended by ADR-0042" line and a note under decision 2. Its history is not rewritten.

### 4. E-pull: the terminal layer

The proved core never calls user code. `Next_Action (Machine, Action)` returns one of: evaluate predicate `k`, run the handler, or stop. An Off driver loop executes the action (calling `Callbacks.Evaluate` or `Invoke`) and reports the outcome back with `Report`. The driver is 20 to 40 lines of Off code, and it is the only caller of user code for this sequence (`carrier-options-2026-11.md` §4, Option E, "Variant E-pull"; prototype `p1`, proved at level 2).

Proved property (prototype `p1`): the handler is requested only after every predicate has reported success (`Post => (if Act.Kind = Run_Handler then M.State = Handler and then not M.Rejected and then M.Pos = M.Pred_Count)`). This is conditional on faithful reports.

**Trusted, not proved.** The Off driver and its protocol compliance are trusted. The driver must execute the action the core requested, and it must report the actual outcome of that execution (the real Boolean, or `Callback_Raised`), not a value it chose. The core cannot check this: it sees only the reports. A driver that reports a success it did not observe falsifies the sequencing property. The driver is therefore a reviewed, tested Off body, covered by the review checklist of § 2 and by a test per action kind that checks the reported outcome against the callback's real result.

```mermaid
sequenceDiagram
  participant Core as Proved core (SPARK)
  participant Driver as Driver (SPARK_Mode Off)
  participant User as User callback (registrant)
  Driver->>Core: Start with Machine
  loop until Stop
    Core-->>Driver: Next_Action returns Evaluate_Predicate, Run_Handler or Stop
    alt Evaluate_Predicate
      Driver->>User: Callbacks.Evaluate
      User-->>Driver: Boolean, or Callback_Raised
    else Run_Handler
      Driver->>User: Invoke
      User-->>Driver: returns, or Callback_Raised
    end
    Driver->>Core: Report outcome
  end
```

**Spike S1 is required before E-pull, and is not part of E.** Middleware `Next` has not been prototyped in the E-pull form. Two shapes are possible:

* (a) A continuation that re-enters the driver loop: the middleware calls `Proceed`, which pushes a nested run on the Off driver. This keeps nested around-advice.
* (b) A Before/After split: the middleware is split into a pre-handler and a post-handler. This breaks the API for around-advice, and it is not acceptable.

Spike acceptance: shape (a) is proved at level 2 for the one-shot behaviour (a second `Next` is an error, an escaped continuation is invalid), a nested run gets its own `Chain`, and the existing middleware tests pass against the prototype. Until S1 is accepted, middleware stays on E (`Proceed` as an Off driver entry point), and E-pull covers the prerequisite, hook and handler sequence only.

### 5. Layer plan

Each layer is applied in order and gated. The gate is the flow-mode multiset comparison with the previous run, recording errors and all findings (§ Measurements).

**Gate rule (binding project rule: zero NEW findings per proof gate).** A NEW finding is a regression by default and stops the layer. A NEW finding may be accepted only when all three hold:

1. It is listed in the layer's exposed-check audit with a reachability classification.
2. The human explicitly accepts it.
3. The acceptance is recorded by a baseline update in the same branch.

Until those three hold, the layer does not merge.

1. **Predicate (E3, the root).** Delete `Predicate_Index` and `Predicate_Index.Table`: 5 files, 241 lines, of which about 180 are the table, the protected object, `Initializes`, `Is_Registered`, deduplication and the forged-index prose. Replace them with `Predicate_Handle` and `Predicate_Handle.Callbacks`: 3 files, about 50 lines (`carrier-options-2026-11.md` §7.1). In `Prerequisites`, `Predicate` becomes a `Predicate_Handle.Handle` in the `Custom_Predicate` variant; `Require_Predicate` is `SPARK_Mode => Off`; its body is `Item.Predicate /= No_Predicate and then Callbacks.Evaluate (Item.Predicate, Context)`. Expected result: 102 errors, 3 062 FIXED, 14 NEW in error counting (`carrier-options-2026-11.md` §3, E3). The finding counts from the other runs are 105 findings and 17 NEW with the Boolean stand-in (`carrier-study-astra-2026-11.md` § Root cause) and 107 findings and 19 NEW for the T3-3a layer-1 run (`carrier-crossval-glm-2026-11.md` § Root cause). These 14 errors (17 or 19 findings) are **expected exposures**, not accepted ones: they are subject to the gate rule above. Each is to be listed in the exposed-check audit with a reachability classification (`workflow/t3-3/layer1-new-audit.md`), and only the human's acceptance plus a baseline update in the same branch lets layer 1 merge. Record both counts for E3, then run the `-k` full-mode audit.
2. **Hooks (M2).** `Hook_Handle` as in layer 1. Compare handles in `Hooks_Equal`. Fallback: the Off helper of E4 (78 errors, 3 074 FIXED, 2 NEW, `carrier-options-2026-11.md` §3). Expected: the 12 hook findings clear.
3. **Middleware (M3).** The explicit `Chain` replaces `Chain_State`; `Middleware_Procedure` takes `Next : in out Chain`. Measure on the real code (prototype `m1` is proved, not measured). The M3 finding in `execution.adb` (`Execute_Next_In_Chain'Access`) clears. The other `execution.adb` finding, `Evaluate_All` (a `limited with` profile at `aclida-cli-prerequisites.ads:153`), is a T3-5 item and is not cleared by this ADR (`carrier-options-2026-11.md` §3, T3-5).
4. **Handler.** Legal already (`carrier-options-2026-11.md` §4, Option E). Convert for uniformity only if it simplifies the code; no finding requires it.
5. **E-pull**, after spike S1 is accepted: the prerequisite, hook and handler sequence becomes `Next_Action` plus the Off driver.

**Layer-1 rework on `track3/t3-3-l1-predicate`** (commits 3c9362c and 2fdd242, `carrier-options-2026-11.md` §7.1):

* Redo: `Predicate_Index` and its table, as described in layer 1; delete `aclida_predicate_index_table_tests` (190 lines) and replace it with a short handle test (round trip through `To_Handle` and `Evaluate`, `Is_Null`, equality of two handles from the same `'Access`).
* Keep: the behavioural predicate tests in `aclida_cli_prerequisites_tests` (registration order, short-circuit, name, `Spark_Compatible`), minus the lines that go through `Register` or `Is_Registered`; the `Require_Predicate` Off overload and the `not null` public type (they move to `Callbacks`); the exposed-check audit (`workflow/t3-3/layer1-new-audit.md`: 17 next-layer and 42 exposed classifications carry over unchanged once the layer is re-measured); the measuring infrastructure.
* Reword: the LLR, tech-spec and migration-map text that describes an index and `Register` must describe a handle and `To_Handle`. Regenerate `po/aclida_cli.pot`; do not carry it over.
* The 2fdd242 baseline update is valid only after the re-measurement.

### 6. Residual trust

| # | Residual | Level | Mitigation |
|---|---|---|---|
| R1 | A non-SPARK callback modifies SPARK-visible state other than its parameters (for example, through a captured pointer to the executing `Root_Command`) | T2, admitted | The library owns no such state after `Chain_State` is removed. Planned mitigation: the review checklist item and the audit of examples and tests (§ 2; neither is in force yet). Documented: a handler must not mutate the `Root_Command` that is running it. A SPARK-On callback is checked only at an analysed SPARK `'Access` expression; on the Off registration path its contract is admitted (§ 2). |
| R2 | A callback raises an exception | T2, handled | The Off dispatch catches it and returns `Callback_Raised` (§ 3). Tested per family: the outcome is produced, the diagnostic carries the name and message, the exit code is 3, and no validation error is reported. |
| R3 | A callback does not terminate | T2, admitted | `Always_Terminates` on the dispatch is assumed, not proved. Documented in the Off body. |
| R4 | The Off dispatch bodies and the `To_Handle` conversions are wrong | Reviewed | One line per dispatch body and one conversion per family, each reviewed and covered by a test per family. |

The residual trust is a registrant obligation (R1, R3) and a reviewed Off body (R2, R4).

**Assumption record ASM-CB-1 (Off dispatch).** Two parts, kept apart:

* **(a) Precondition `Pre => not Is_Null (H)` of `Invoke`: a proof obligation on the caller.** Each SPARK caller must establish it at its call site. GNATprove generates that check at each analysed call, so it is proved, not assumed. A caller that is itself `SPARK_Mode => Off` cannot be checked; there the guard is a reviewed statement, not a proof.
* **(b) The admitted frame `Global => null` and the admitted contract of the Off `Invoke` body: the assumption.** GNATprove uses them to discharge the caller's obligations and never verifies that the Off body or the registered callback honours them. Their logical effect is the same as `pragma Assume` at that boundary, which ADR-0003 forbids as a discharge.

**Exception to ADR-0003 hygiene rule: PENDING human decision.** The record is kept here so that the assumption cannot be used without an entry. It is not accepted until the human decides.

* Evidence, to be supported by: the review checklist of § 2 (planned, not yet in force) and the examples and tests audit of § 2 (planned, not run). They are evidence for part (b), not a proof of it.
* Scope of part (b): the Off dispatch bodies of each family and their `Invoke` declarations. It does not cover the bodies of user callbacks, which are outside SPARK.
* Register: ADR-0003 defines no assumption register; its hygiene rule only requires that unproved checks be reported as proof debt (`docs/plans/2026-10-05-pre-release-verification.md`, Track 3 point 4). This record therefore lives in this ADR until the maintainers define a register. Where that register is to be is an open decision for the human.
* Re-check: each layer's gate re-lists ASM-CB-1 with the Off bodies it covers.

### 7. Study disagreements and how this ADR words them

| Point | Studies | Wording in this ADR |
|---|---|---|
| Whether a "true contract" exists for callbacks | Sonnet: a true contract exists (`carrier-options-2026-11.md` §1.3); Astra: an Off callback cannot truthfully promise purity (`carrier-study-astra-2026-11.md` § Invocation soundness) | The frame is an obligation on the registrant, in SPARK's own indirect-call tradition (§ 2). The cross-validation's adjudication (`carrier-crossval-glm-2026-11.md` § Invocation soundness) is adopted. |
| `Global => null` on the Off dispatch | Sonnet's annotation (`carrier-options-2026-11.md` §4, E, appendix `e1`); the cross-validation says it is false for I/O handlers | Kept as the obligation in § 2, not as a fact. The alias-leak check is a verification obligation. |
| Whether the callback can reach library state | Sonnet §5 says "no"; its own R1 says "yes, through captured pointers" | R1 is the residual. The "no" is established only after the audit in § 2. |
| Exceptions out of callbacks | Sonnet R2 traps to a status; Astra and ADR-0041 forbid converting a defect into a validation failure | Human ruling 2026-11-04: trap into a distinct `Callback_Raised` outcome, never a validation result (§ 3). |
| Equality on hooks | Sonnet E4 measured an Off helper; `e1` is a handle-equality prototype only | Handle equality first, with E4 as the measured fallback (§ 1, § 5). |
| The premature-use failure | Sonnet `a1` reproduces it in the same package; Astra's separate-package probe is legal | Placement rule: the handle type is declared in its own package (§ 1). |
| NEW counts 14, 17, 19 | Three counting conventions (§ Measurements) | Same FIXED count; both errors and findings recorded from now on. |

## Pros and Cons of the Options

### Option 0040: table with indices (ADR-0040)

* Good, because it keeps `Foo'Access` and `not null`.
* Bad, because the table buys nothing for the prover (E3 ≡ E5, 0 differences).
* Bad, because the admitted frame is false: `Register` writes the table that `Evaluate` is declared to read.
* Bad, because it adds a capacity, `Storage_Error` on growth, and a `Constraint_Error` path that the prover cannot see as safe.

### Option A: per-application registry

* Good, because nothing is shared between application instances.
* Good, because the proof shape is the same as the table (`carrier-options-2026-11.md` §4, A: `a1`, `a2`).
* Bad, because it keeps an index that nothing needs, and it adds a wrong-registry hazard that a handle does not have.

### Option B: contracted access types stored directly

* Good, because a SPARK caller gets checked registration (T1).
* Good, because the non-cyclic families need no change once the predicate is fixed (E12 in ADR-0040 § Context; handlers are legal already).
* Bad, because the predicate cannot be fixed without a public profile change (E6 uses a stand-in), and the cycle-free view is undesigned.
* Bad, because a `not null` element type in a formal vector draws a compile-time warning in the instantiated body and would raise `Constraint_Error` at run time (`b3`; the run-time raise was not executed), so the component must be nullable.

### Option C: tagged handler objects

* Good, because the contracts are the most expressive, and `Global` applies to the dispatch of SPARK overriders.
* Bad, because it cannot keep `Foo'Access` (every handler becomes a type and an override), and it reintroduces the predicate cycle (inferred; `c1`).
* Bad, because copies of `Command` and `Context` deep-copy class-wide elements.

### Option D: compile-time generics

* Good, because the end-to-end call tree is proved when the user's dispatcher is SPARK.
* Bad, because it changes the architecture of a 118-unit library and repeats the proof per instance (`d1`). Kept as a future profile for applications that want end-to-end SPARK.

### Option E: opaque handles with an Off dispatch (chosen)

* Good, because the predicate root is measured (3 062 FIXED), and there is no package state and no index.
* Good, because `Foo'Access` and `not null` are kept; migration is small (predicate 3 files and 19 changed lines in `Prerequisites`; hooks about 11 lines; middleware `execution.ads/.adb` and 5 test files, `carrier-options-2026-11.md` §4).
* Bad, because the invocation frame is a registrant obligation (T2), and the library relies on it for the Off dispatch.

### Option E-pull: sans-IO core (chosen as terminal layer)

* Good, because the proved core never calls user code, so the sequencing property does not depend on any callback frame for the prerequisite, hook and handler sequence (`p1`). The driver and its protocol compliance remain trusted (§ 4).
* Bad, because middleware nesting is not yet designed (spike S1), and orchestration is a larger change than E.

## Links

* Supersedes: [ADR-0040](0040-carrier-boundary-for-spark-legality.md)
* Amends: [ADR-0041](0041-value-conversion-failure-as-result.md) (decision 2)
* Constrained by: ADR-0003, ADR-0010, ADR-0015, ADR-0041
* Known issues: KI-039 (SPARK legality; its wording "record component type whose primitive equality is not in SPARK" is a downstream symptom, see § Follow-ups), KI-045 (capacities, lifted with T3-3)
* Studies, all under `docs/plans/studies/`:
  * `carrier-options-2026-11.md`: Sonnet study; measurements in §3, options in §4, comparison in §5, recommendation in §6, consequences in §7, open items in §8.
  * `carrier-study-astra-2026-11.md`: Astra study; causal intervention in § Root cause, invocation soundness in § Invocation soundness, options in § Options and comparison, package state in § Other package-level state on execution paths.
  * `carrier-crossval-glm-2026-11.md`: cross-validation; root cause in § Root cause, invocation doctrine in § Invocation soundness, comparison in § Comparison table, the adopted hybrid in § Recommendation and first step.
* Plan: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3a (measurements), § T3-3 (to be updated for the layer order)

## Follow-ups

* **F1, package-level state inventory (tracked, outside the carrier scope).** The carrier fix removes `Chain_State`. The same class of issue remains elsewhere; the inventory is listed in `carrier-study-astra-2026-11.md` § Other package-level state on execution paths and in `carrier-crossval-glm-2026-11.md` § Errors (scope gap). Items: `i18n.adb:33-55` (active translator, locale cache); `diagnostics.adb:256` (`Reported_List`); `help.ads:1017,1025` and `help-builder.ads:182` (live allocation counters); `command-serialization.adb:107-120` (dump buffer and flags); `types-constrained-enumerations.adb:28-38` (alias map, representation settings); `aclida-defaults.ads:87` (`Terminal_Width`); `completion-shells-builtins.adb:146-149` (aliased backend instances); `commands-root_command.adb:144-194, 748-771` (current run, active sinks, parse tree). This ADR does not change them.
* **S1, middleware continuation spike** (§ 4). Blocks E-pull, not layers 1 to 3.
* **T3-5, `Evaluate_All` limited view** (`aclida-cli-prerequisites.ads:153`; the help renderer's limited view). Survives the predicate fix (`carrier-options-2026-11.md` §3; `carrier-study-astra-2026-11.md` § Root cause). Separate work item, not part of this ADR.
* **Requirements.** LLR updates, for the human to approve (requirements are editable pre-release, traced with `meta.decision`): `llr_7_exit_codes` (the internal-error path for `Callback_Raised`, exit code 3, replacing the re-raise clause); `llr_9_val` and `llr_10_constrained_strings` (validator and string conversion wording); a new LLR for the `Callback_Raised` outcome, traced to ADR-0042 § 3.
* **Measurements to run at each layer:** the flow-mode multiset gate with errors and findings recorded, and the `-k` full-mode exposed-check audit.
* **Audit** of examples and tests for handlers that mutate the executing `Root_Command` (R1).
* **Plan update:** `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3 to describe the layer order and the handle design.

## Consequences by area

**What becomes provable.** The predicate root (3 062 FIXED, measured). Hooks and middleware after their layers. The execution core after E-pull (the prerequisite, hook and handler sequence). Each claim is stated per layer, after its gate.

**What stays outside proof.** The Off dispatch bodies, the registrant obligation `Global => null`, the `Always_Terminates` of callbacks (R3), and the user code of callbacks. The residual table (§ 6) states them.

**AoRTE.** `not null` on the public type and `Pre => not Is_Null` on dispatch. No index, no capacity, no `Constraint_Error` from a table. `Storage_Error` from the existing `Max_*` vectors is unchanged.

**API stability.** `Handler => Foo'Access` is unchanged. The public type name moves to the `Callbacks` child; code that names `Prerequisites.Predicate_Function` changes to `Predicate_Handle.Callbacks.Predicate_Function` (or the family equivalent).

**Tests, examples and docgen.** Predicate tests, middleware tests (5 test files) and the `Get_Handler` comparisons change. Docgen call sites change only if a handler is converted (layer 4). Inventory of carrier names: 22 CLI source files, 8 CLI test files, 1 example, 4 docgen source files, 1 docgen test file and 1 docgen script. This is a lexical lower bound, not a change count (`carrier-study-astra-2026-11.md` § Migration and verification plan).

## Verification status

Evidence is flow-mode legality for the real code (E3, E4, E5), and level-2 proofs for the prototypes (`e1`, `m1`, `p1`, `a1`). No deductive proof of the migrated code exists. The layer gate, and the full-mode audit, are the first real evidence for each layer. Not measured: the performance of the handle path; `r1` (run-time check of access-type `Post` under `-gnata`; not run); the generic formal aspect (`d1`); the wide and `uxstring` back ends, which the handle does not exercise but which have not been run either.
