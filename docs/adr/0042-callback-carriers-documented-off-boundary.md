# Callback Carriers: Opaque Handles, a Documented SPARK_Mode Off Dispatch Boundary, E-pull as the Terminal Layer

* Status: accepted (human decision 2026-11-04)
* Deciders: Project maintainers (human decision 2026-11-04: the Off dispatch boundary model, the refusal of an exception to the ADR-0003 hygiene rule, and the dedicated boundary register); evidence from the two carrier studies and their cross-validation, listed in § Links
* Date: 2026-11-04; amended 2026-11-29 (ADR-0044)
* Amended by: ADR-0044 (§ 1 and the layer-4 amendment: the handler carrier binds an environment by value; § 4: the
  handler call in E-pull form)
* Supersedes: ADR-0040 (its decision 2, sections "Index guarantees" and "Trust boundary"; its decisions 1 and 3 are carried forward)
* Amends: ADR-0041 (decision 2: exception policy for user validators and callbacks)
* Constrained by: ADR-0003 (verification ladder; hygiene rule; an explicit, documented `SPARK_Mode => Off` boundary is the sanctioned exit from proof), ADR-0010 (result types), ADR-0015 (captured handles; no name or index lookup), ADR-0041 (conversion failure as a result)
* Boundary register: [`docs/proof/boundaries.md`](../proof/boundaries.md) (entries B-CB-1 and B-CB-2)
* Requirements: KI-039 (SPARK legality), KI-045 (fixed capacities, lifted with T3-3)

## Context and Problem Statement

`libs/cli` does not pass SPARK legality: `tools/proof_baseline/cli.txt` holds 3 150 legality and flow findings (KI-039). ADR-0040 attributed the cause to records that store access-to-subprogram values, and decided an index table in a protected object to hold the callbacks. Two independent studies and a cross-validation (§ Links) show that both the causal premise and the need for the table are wrong:

* The root cause is the profile of `Predicate_Function` (`libs/cli/src/aclida-cli-prerequisites.ads:57` on this branch), which names `Aclida.CLI.Context.Execution_Context` through a `limited with` view. Narrowing that profile alone removes 3 062 of the 3 150 findings (§ Causal account).
* The contract ADR-0040 declared for invocation, `Global => (Input => Table)`, is false: a callback may call `Register`, which writes `Table`. A protected object serializes access to the table but does not make the contract true.
* A second package-level variable sits on the carrier path, and ADR-0040 does not mention it: `Chain_State` (`libs/cli/src/aclida-cli-execution.adb:244-253` on this branch; the studies cite `:245` at base `9317ea9`). It is the cause of "access to subprogram with global effects is not allowed in SPARK" for middleware, and a task-safety hole.

The question for this ADR: which carrier design makes the carrier records legal, keeps `Handler => Foo'Access` for users, holds no package-level state on the callback path, and declares the effect of user code in a contract whose trust premise is stated, not hidden?

## Decision Drivers

* **Measured legality per layer**: each layer is re-measured with the same flow-mode multiset gate, so a regression is attributed to one change.
* **No run-time error by design (AoRTE)**: no capacity limit, no index validity argument that the prover cannot see, no null handler.
* **No package-level state on the callback path**: no table, no registry, no protected object, no `Chain_State`.
* **Public API stability**: user code keeps writing `Handler => Foo'Access`.
* **Honest contracts**: a contract may state only what the proof can use. Effects of user code are declared in `World`, and the premise about them is stated as trusted. Anything the proof cannot see is written down as a boundary, not as a fact.
* **No exception to the proof hygiene rule**: no `pragma Assume`, no `Annotate Assume`, no suppressed check (ADR-0003).

## Causal account

Three mechanisms are involved. Earlier documents used "carrier types" for all of them, which hid the difference between them.

| # | Mechanism | Where (this branch) | Fix |
|---|---|---|---|
| M1 | A profile names a type seen only through `limited with`; the cycle is `Context -> Command -> Prerequisites -> Context`, so `Prerequisite_Definition`, `Prerequisite_Vector` and `Command` are illegal | `aclida-cli-prerequisites.ads:57` (`limited with` view of `Execution_Context`) | Hide the profile behind an opaque handle (E), or narrow it (B) |
| M2 | `=` on access values inside SPARK expressions | `aclida-cli-hooks.ads:273-275`, 12 findings | Opaque handle equality, or an Off equality helper |
| M3 | `'Access` of a subprogram with global effects, caused by `Chain_State` | `aclida-cli-execution.adb:244-253`; `Execute_Next_In_Chain'Access` | An explicit `Chain` value per run |

The 1 047 messages "record component type whose primitive equality is not in SPARK" are a downstream symptom of M1: `Command` stores a `Prerequisite_Vector`, the vector instance fails because its element is illegal, and its equality is then reported as not in SPARK. Access-to-subprogram components are legal in SPARK once their profile is complete (`carrier-options-2026-11.md` §2.1, prototypes `b1`, `b2`, `e1`). Only `=` on an access value is not.

### Historical measurements

The runs below were taken on shapes of the earlier designs (E3 and E5 used the handle or the table with a `Predicate_Function` profile and no `User_Code.World` contract). **They are not measurements of the design in this ADR.** They are the baseline and the evidence of the cause. The design in this ADR has no measured result yet (§ Layer plan).

Flow-mode runs (`tools/prove.sh cli -- -k --mode=flow` equivalent), compared as multisets of `error:` lines against the baseline.

| Run | Change | Errors | FIXED | NEW (errors) | Source |
|---|---|---:|---:|---:|---|
| E0 | Baseline `9317ea9` | 3 150 | - | - | `carrier-options-2026-11.md` §3, table E0 |
| E6 | `Predicate_Function` profile narrowed (stand-in parameter), no table | 102 | 3 062 | 14 | same, E6 |
| E3 | Opaque `Predicate_Handle` (private part Off) plus Off `Callbacks` child, 3 files, 50 lines | 102 | 3 062 | 14 | same, E3 |
| E5 | Layer-1 branch 3c9362c (protected table) | 102 | 3 062 | 14 | same, E5 |
| E4 | E3 plus an Off `Callbacks_Equal` helper behind `Hooks_Equal` | 78 | 3 074 | 2 | same, E4 |

The second measurement of the cause is independent: the Boolean stand-in profile removes the same 3 062 findings (`carrier-study-astra-2026-11.md` § Root cause, causal scratch intervention table). `cmp` of E3 against E5 gives zero differences in both directions (`carrier-options-2026-11.md` §3). The protected table, its `Initializes`/`Part_Of`, `Is_Registered` and the forged-index story therefore buy the prover nothing.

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
* **Option E: opaque private handles** with an Off dispatch boundary. Chosen, applied layer by layer.
* **Option E-pull: sans-IO core**, where the proved core never calls user code and an Off driver is the only caller. Chosen as the terminal layer, after the spike in § Decision Outcome.

## Decision Outcome

Chosen: **E now, layer by layer in the order predicate, hooks, middleware, handler; then E-pull as a committed terminal layer for the prerequisite, hook and handler sequence**, once spike S1 (§ 4) has produced a prototype. The user-code boundary of the dispatch is recorded as B-CB-1 in the boundary register.

### 1. Shape of Option E

For each callback family the design uses one package pair:

* `<Family>_Handle`: SPARK spec. `type Handle is private`, `No_Handle`, `Is_Null`. The private part is `SPARK_Mode => Off`; its full view is a nullable access-to-subprogram type, with the cyclic profile hidden there. `No_Handle` is the sentinel `null` of that full view, and it is the default value of a handle field.
* `<Family>_Handle.Callbacks`: the public `not null` access type that users write `Foo'Access` against; `To_Handle`; and the dispatch procedure `Evaluate`. The body of `Evaluate` is the boundary B-CB-1 (`SPARK_Mode => Off`).

The dispatch is a procedure, because a SPARK function cannot have global outputs or in-out effects:

```ada
procedure Evaluate
  (H       : Handle;
   Context : Execution_Context;
   Result  : out Boolean;
   Outcome : out Callback_Outcome)
  with Global => (In_Out => User_Code.World),
       Pre    => not Is_Null (H);
```

* `User_Code` is a SPARK package that declares `Abstract_State => (World with External)`. The choice between `External` and a non-volatile abstract state is made in the prototype (§ 5). `World` is the abstract model of all state **outside the proved library units**: user program state, I/O, and the process environment. `World` does not absorb arbitrary Ada globals. A library package variable is not part of `World`; § 2 says how the library keeps such variables off the callback path. The effect is `In_Out`, because a callback may read and write `World`.
* `Callback_Outcome` is a discriminated result: `Ok` (with `Result` valid), or `Callback_Raised` carrying the exception name and message as `String_Type` (ADR-0006).
* The dispatch is the only place user code is called on the carrier path. Its body is B-CB-1.

Rules:

* SPARK records store `Handle` values. There is no table, no registry, no index, no protected object and no package variable on the callback path.
* A non-default `Handle` comes only from `To_Handle`, whose input is the user's `not null` access value, so a registered handle is never null. `No_Handle` is the only null value; it marks an absent callback (for example, a command without a custom predicate). `Is_Null` tests for that case, and the precondition `Pre => not Is_Null (H)` excludes it.
* The explicit `Chain` replaces `Chain_State`. A `Chain` is created on the stack for each run by `Run_Middleware_Stage`. `Proceed (Next, Context)` replaces `Next (Context)` for middleware authors, with the rely/guarantee postcondition `Next.Activation = Next.Activation'Old` (prototype `m1`, `carrier-options-2026-11.md` appendix A).
* Handle equality is `=` on the handle. For hooks, the full-payload comparison is kept: priority, command identifier, hook point and handle (prototype `e1`). If the layer gate shows that handle equality is not legal on the real code, the fallback is the measured Off helper (E4).
* Where a predicate is stored in a formal vector, the handle type is declared in its own package. A test instance in the same package as the record fails with `premature use of type with private component` (the T3-3a failure; reproduced in `carrier-options-2026-11.md` §3, prototype `a1`).

```mermaid
flowchart TD
  U["User code: Handler => Foo'Access (not null)"] --> CB["Callbacks child<br/>To_Handle, Evaluate"]
  CB --> H["Handle (SPARK spec, Off private part)<br/>full view: nullable access"]
  H --> REC["SPARK records store Handle values<br/>Prerequisite_Definition, Hook_Entry, Chain"]
  REC --> CORE["Proved core: ordering, Chain bookkeeping, AoRTE"]
  CORE -->|"Evaluate (Handle, Context), Pre: not Is_Null<br/>Global: In_Out User_Code.World"| DISP["Evaluate body: B-CB-1 (SPARK_Mode Off)"]
  DISP -.->|"only call of user code"| U
```

**Public API.** `Handler => Foo'Access` compiles unchanged. Passing `null` no longer compiles, because the type is `not null`. Tests and examples that compared `Get_Handler (...) = Foo'Access` compare through `Callbacks.Is_Same` or `Evaluate` instead. Users cannot register a callback from SPARK code; the registration surface is already `SPARK_Mode => Off`, so nothing that is proved today is lost.

### 2. The dispatch contract

**The declared contract and its trust premise.** `Global => (In_Out => User_Code.World)` is the declared effect of the boundary body B-CB-1 on `World`. Every `SPARK_Mode => Off` boundary has a trusted declared contract. ADR-0003 (Current State) sanctions an explicit, documented Off boundary, and that is what B-CB-1 is. Trusting a declared contract is distinct from the ADR-0003 hygiene rule (no `pragma Assume`, no `Annotate Assume`, no suppressed check), which this design does not violate.

The trust premise of B-CB-1 is:

> callbacks affect only their parameters and `World`.

The parameters are the only data passed to and returned from the dispatch; Ada typing enforces that the dispatch carries no other data. The precondition `not Is_Null (H)` is a **proof obligation on SPARK callers**: each SPARK caller establishes it at its call site, and GNATprove checks it at each analysed call. It is not part of the trust premise.

**What the contract does not say.**

* No termination contract. A SPARK unit that calls `Evaluate` cannot claim `Always_Terminates` on that call. Units that the Gold targets of ADR-0003 cover (parser termination, validation correctness) therefore keep the dispatch out of their call graph. This is one reason for E-pull (§ 4).
* No "cannot raise" contract. Exceptions raised by user code are caught by B-CB-1 and returned as `Callback_Raised` (§ 3). The exceptions that still cross the boundary are those listed in § 3, and they are outside the claim.
* Nothing checks the premise. The body of `Evaluate` is not analysed, so the premise is trusted, not proved.

**How the premise is minimised.**

1. The library has no package-level state on the callback path (P-CB, below). Then the only library objects a callback can reach are its parameters, which the premise already covers.
2. A callback written in SPARK can be checked at an analysed SPARK `'Access` expression (usage note below), so its frame is checked by GNATprove and not trusted.
3. E-pull (§ 4) removes the call from the proved core. The driver B-CB-2 stays trusted.

**P-CB, per layer.** P-CB(n) is the claim that every library package-level object reachable from the callbacks on layer n's path is either absent or removed by layer n. P-CB is checked, not proved by GNATprove. Its parts are planned, and none is in force yet:

* the inventory of package-level state reachable from the dispatch and from `Chain`, re-run at each layer;
* the audit of examples and tests for handlers that mutate the executing `Root_Command` (`carrier-options-2026-11.md` §8, "Re-entrancy rule R1");
* a review checklist item for any change to a dispatch body or a registration site: no registered callback captures an access value or pointer into the executing engine, `Root_Command` or `Chain`.

A failed P-CB check blocks the layer, except for the known residual of layer 1 described next. The `-k` full-mode exposed-check audit is re-run at each layer, not only flow mode.

**Known residual of layer 1.** `Chain_State` (`libs/cli/src/aclida-cli-execution.adb:244-253`) is reachable from a predicate if the predicate re-enters an execution API. The residual is recorded here. It does not block layer 1. It is removed in layer 3, and it blocks layer 3 until that removal lands.

**Re-entry rule.** A callback must not call library APIs that mutate a run in progress, except through its parameters. Enforcement is the review checklist above and a test showing that re-entry through the public API cannot reach package state after layer 3. Arbitrary future user code cannot be checked against this rule. That is part of the trust premise.

**Usage note for registrants.** A callback should read and write only its own parameters, and it should not depend on library state. A callback written in SPARK, with its `'Access` taken on an analysed SPARK target, has its frame checked by GNATprove. A callback in an Off unit is covered only by the trust premise.

**Propagation.** `User_Code.World` appears in the `Global` contract of every subprogram that calls the dispatch, and so it propagates up the execution chain (prerequisites, then execution). This is a consequence the layer measurements must show (§ 5).

### 3. Exception policy (amends ADR-0041, decision 2)

ADR-0041 decision 2 said that an exception escaping a user validator propagates, with no catch-all at the boundary. This ADR changes that rule for the dispatch boundary only:

* The body of `Evaluate` (B-CB-1) catches any exception raised by a callback or a validator (`when E : others`) and returns a `Callback_Raised` outcome. The outcome carries the exception name and message.
* `Callback_Raised` is a distinct outcome. It is never reported as "invalid value", and the run never prints the validation diagnostic for it.
* A validator that raises has no `Validation_Result` to return. The `Validate` function returns a failure carrying the exception name and message, so a direct caller that reads only the result never takes the value as valid (fail closed). The run reads the outcome, not the result, and reports `callback-error` only (T3-6c, 2026-11-13, layer 8). Decision: "T3-6c 2026-11-13: a raising validator fails closed and is reported as callback-error, exit 3, human decision". The diagnostic names the exception even when its message is empty, and masks the message of a sensitive argument (llr_17_env.23). Clients cannot set the recorded outcome: `Validate` is the only writer (review finding D3).
* The proved core receives total results for exceptions caught at the callback boundary: `Callback_Raised` is a value of the outcome type, so no such exception has to cross a SPARK frame. Totality is not claimed beyond that boundary (next bullets).
* Exceptions that are not caught at the callback boundary are not converted, and they propagate unchanged. This covers exceptions raised while building the outcome, the diagnostics, the driver loop of § 4, and finalization. It also covers `Storage_Error` raised in those places. The fallback is the existing `Run_Core` path (LLR `llr_7_exit_codes`), which prints the exception identity and re-raises.
* Task abort is not exception propagation and is not handled here. The run is terminated without an outcome.
* Reporting of `Callback_Raised` is best effort. If building the diagnostic for a `Callback_Raised` itself fails, that failure propagates as stated above.
* The core maps `Callback_Raised` to the `callback-error` diagnostic (internal error, code `callback-error`) and exit code 3. The diagnostic prints the exception name and message. Earlier drafts of this section said "internal-error diagnostic"; the code has always emitted `callback-error`, and this text now matches it.
* What an embedding caller sees changes. Before this ADR, an exception from a callback or validator propagated out of the run entry point. After it, a callback or validator failure returns the internal-error result with exit code 3 and the diagnostic as a value; no exception leaves the run entry point for that failure. This differs from propagation: the caller is not interrupted by an exception and must read the result. Exceptions outside the callback boundary still propagate as stated above.
* The user contract for validators is unchanged: a validator returns a result to reject a value; raising is a defect.

ADR-0041 is amended in place with an "Amended by ADR-0042" line and a note under decision 2. Its history is not rewritten.

### 4. E-pull: the terminal layer

The justification for E-pull is Gold-level sequencing: the proved core never calls user code, so the sequencing units carry no dispatch in their `Global` or termination contracts (§ 2). It does not rest on lifting any assumption out of the dispatch.

The core is a state machine. `Next_Action (Machine, Action)` returns one of: evaluate predicate `k`, run the handler, or stop. An Off driver loop executes the action (calling `Callbacks.Evaluate` or `Invoke`) and reports the outcome back with `Report`. The driver is 20 to 40 lines of Off code, and it is the only caller of user code for this sequence (`carrier-options-2026-11.md` §4, Option E, "Variant E-pull"; prototype `p1`, proved at level 2).

Proved property (prototype `p1`): the handler is requested only after every predicate has reported success (`Post => (if Act.Kind = Run_Handler then M.State = Handler and then not M.Rejected and then M.Pos = M.Pred_Count)`). This is conditional on faithful reports.

**The driver is trusted, not proved.** It is recorded as boundary B-CB-2 in the register. The driver must execute the action the core requested, and it must report the actual outcome of that execution (the real Boolean, or `Callback_Raised`), not a value it chose. The core cannot check this: it sees only the reports. A driver that reports a success it did not observe falsifies the sequencing property. B-CB-2 is therefore covered by a test per action kind that checks the reported outcome against the callback's real result.

```mermaid
sequenceDiagram
  participant Core as Proved core (SPARK)
  participant Driver as Driver (SPARK_Mode Off, B-CB-2)
  participant User as User callback (via B-CB-1)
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

* (a) A continuation that re-enters the driver loop: the middleware calls `Proceed`, which pushes a nested chain on the Off driver (inside one run; a nested public `Run` is rejected, ADR-0013). This keeps nested around-advice.
* (b) A Before/After split: the middleware is split into a pre-handler and a post-handler. This breaks the API for around-advice, and it is not acceptable.

Spike acceptance: shape (a) is proved at level 2 for the one-shot behaviour (a second `Next` is a no-op, as `llr_1_cmd.20` requires; an escaped continuation is invalid), a nested chain inside one run gets its own `Chain`, and the existing middleware tests pass against the prototype. Until S1 is accepted, middleware stays on E (`Proceed` as an Off driver entry point), and E-pull covers the prerequisite, hook and handler sequence only.

**S1 accepted (2026-11-07)** for shape (a): [s1-middleware-next-2026-11.md](../plans/studies/s1-middleware-next-2026-11.md), Codex Terra review ACCEPT. The proved core never calls user code (level 2, no unproved check); the Off driver (B-CB-2) stays trusted and is checked at run time. Gates for the `libs/cli` migration (study § 11): driver precondition failures checked outside the chain (§ 8.2), the status corners of § 8.6, predicates and the string-backend matrix, recording failures, continuation lifetime for the chosen representation, and no package-level slot table (the spike's fixed-size table is not carried over; run records are owned per call, with cleanup on exception).

### 5. Layer plan

Each layer is applied in order and gated. The gate is the flow-mode multiset comparison with the previous run, recording errors and all findings (§ Measurements).

**Gate rule (binding project rule: zero NEW findings per proof gate).** A NEW finding is a regression by default and stops the layer. A NEW finding may be accepted only when all three hold:

1. It is listed in the layer's exposed-check audit with a reachability classification.
2. The human explicitly accepts it.
3. The acceptance is recorded by a baseline update in the same branch.

Until those three hold, the layer does not merge.

**No result is claimed for the design of this ADR.** The historical 102-error figure (E3) was measured without the `User_Code.World` contract. Because that contract propagates to every caller of the dispatch, layer 1 must be re-measured with it, and the result is not known until then. Before measuring, the `World` prototype compares two options on the same unit set and records which one is used:

1. `World with External` on `User_Code`.
2. A non-volatile abstract state `World` (the fallback, if External is unsuitable).

For each option the prototype records:

* **Callers that cannot propagate an In_Out global.** Every function that would have to call the dispatch is listed, or the prototype shows there are none. A function cannot carry the In_Out effect (`Evaluate` is therefore a procedure, § 1).
* **Effects on flow and Depends.** The new flow messages, and the units where they appear. In particular, whether `Depends` must mention `World`.
* **Volatility and aliasing of parameters.** Whether `Context` or `Result` can alias `World` under each option, and whether the parameters need an aliasing or volatility annotation.
* **Initialization.** Whether flow reports that no subprogram can initialize `World` (ADR-0040 § Trust boundary noted that warning for its own table).
* **Declarability.** Whether GNATprove 15.1 accepts the abstract state on a package without a body, as `User_Code` has none.

Both options are open until the prototype is run.

1. **Predicate (the root).** Delete `Predicate_Index` and `Predicate_Index.Table`: 5 files, 241 lines, of which about 180 are the table, the protected object, `Initializes`, `Is_Registered`, deduplication and the forged-index prose. Replace them with `Predicate_Handle` and `Predicate_Handle.Callbacks`: 3 files, about 50 lines (`carrier-options-2026-11.md` §7.1), plus `User_Code` (the abstract state). In `Prerequisites`, `Predicate` becomes a `Predicate_Handle.Handle` in the `Custom_Predicate` variant, and `Require_Predicate` calls the dispatch. Create the boundary entry B-CB-1 in the same commit. Result: to be measured. Record errors and all findings, then run the `-k` full-mode audit. Any NEW finding is handled under the gate rule.
2. **Hooks (M2).** `Hook_Handle` as in layer 1. Compare handles in `Hooks_Equal`. Fallback: the Off helper of E4 (78 errors, 3 074 FIXED, 2 NEW on the historical shape, `carrier-options-2026-11.md` §3). The hook dispatch carries the same `User_Code.World` contract. The 12 hook findings are expected to clear; to be measured.
3. **Middleware (M3).** The explicit `Chain` replaces `Chain_State`; `Middleware_Procedure` takes `Next : in out Chain`. Measure on the real code (prototype `m1` is proved, not measured). The M3 finding in `execution.adb` (`Execute_Next_In_Chain'Access`) is expected to clear. The other `execution.adb` finding, `Evaluate_All` (a `limited with` profile at `aclida-cli-prerequisites.ads:153`), is a T3-5 item and is not cleared by this ADR (`carrier-options-2026-11.md` §3, T3-5).
4. **Handler.** Legal already (`carrier-options-2026-11.md` §4, Option E). Convert for uniformity only if it simplifies the code; no finding requires it.
5. **E-pull**, after spike S1 is accepted: the prerequisite, hook and handler sequence becomes `Next_Action` plus the Off driver (B-CB-2).

**Layer-1 rework on `track3/t3-3-l1-predicate`** (commits 3c9362c and 2fdd242, `carrier-options-2026-11.md` §7.1):

* Redo: `Predicate_Index` and its table, as described in layer 1; delete `aclida_predicate_index_table_tests` (190 lines) and replace it with a short handle test (round trip through `To_Handle` and `Evaluate`, `Is_Null`, equality of two handles from the same `'Access`).
* Keep: the behavioural predicate tests in `aclida_cli_prerequisites_tests` (registration order, short-circuit, name, `Spark_Compatible`), minus the lines that go through `Register` or `Is_Registered`; the `Require_Predicate` overload and the `not null` public type (they move to `Callbacks`); the exposed-check audit (`workflow/t3-3/layer1-new-audit.md`: 17 next-layer and 42 exposed classifications, to be re-checked after the re-measurement); the measuring infrastructure.
* Reword: the LLR, tech-spec and migration-map text that describes an index and `Register` must describe a handle and `To_Handle`. Regenerate `po/aclida_cli.pot`; do not carry it over.
* The 2fdd242 baseline update is valid only after the re-measurement.

### 6. Residual trust

| # | Residual | How it is handled | Status |
|---|---|---|---|
| R1 | User code reaches library package state other than through its parameters | Not in any contract and not proved. P-CB is a checked property (§ 2): inventory, examples and tests audit, review checklist. A failed check blocks the layer, except for the layer-1 residual `Chain_State` (removed in layer 3). Future user code cannot be checked against this and is part of the trust premise. | Checks planned, none run |
| R2 | A callback raises an exception | B-CB-1 catches it and returns `Callback_Raised` (§ 3). Exceptions that are not caught propagate as § 3 says. | Tests per family planned |
| R3 | A callback does not terminate | Not claimed. The dispatch has no termination contract, so SPARK units that call it cannot claim `Always_Terminates`. E-pull keeps the Gold sequencing units off the dispatch. | Documented |
| R4 | The boundary bodies (B-CB-1 per family, B-CB-2) are wrong | Each body is a few lines, is listed in the boundary register, and is covered by tests per family (planned). | Tests planned |

The trust premise of § 2 is the only trusted claim about user code. R1 to R4 are the ways it can fail, and each row names the check or the stated limit that covers it.

**Trust and the hygiene rule.** Every `SPARK_Mode => Off` boundary has a trusted declared contract. ADR-0003 (Current State) sanctions an explicit, documented Off boundary, and B-CB-1 and B-CB-2 are such boundaries. That trust is distinct from the ADR-0003 hygiene rule, which this design does not violate: it uses no `pragma Assume`, no `pragma Annotate (..., Assume, ...)`, and no suppressed check. The boundary register (`docs/proof/boundaries.md`) records each trusted contract.

### 7. Study disagreements and how this ADR words them

| Point | Studies | Wording in this ADR |
|---|---|---|
| Whether a "true contract" exists for callbacks | Sonnet: a true contract exists (`carrier-options-2026-11.md` §1.3); Astra: an Off callback cannot truthfully promise purity (`carrier-study-astra-2026-11.md` § Invocation soundness) | The dispatch declares `In_Out` over `User_Code.World`. The trust premise of § 2 (effects only on parameters and `World`) is trusted, not proved. The dispatch does not claim that user code is pure. The cross-validation's adjudication (`carrier-crossval-glm-2026-11.md` § Invocation soundness) is adopted. |
| `Global => null` on the Off dispatch | Sonnet's annotation (`carrier-options-2026-11.md` §4, E, appendix `e1`); the cross-validation says it is false for I/O handlers | Replaced by `Global => (In_Out => User_Code.World)`. No claim that user code has no effects is made. |
| Whether the callback can reach library state | Sonnet §5 says "no"; its own R1 says "yes, through captured pointers" | Checked property P-CB (§ 2), not a contract. R1 is the residual. |
| Exceptions out of callbacks | Sonnet R2 traps to a status; Astra and ADR-0041 forbid converting a defect into a validation failure | Human ruling 2026-11-04: catch into a distinct `Callback_Raised` outcome, never a validation result (§ 3). |
| Equality on hooks | Sonnet E4 measured an Off helper; `e1` is a handle-equality prototype only | Handle equality first, with E4 as the measured fallback (§ 1, § 5). |
| The premature-use failure | Sonnet `a1` reproduces it in the same package; Astra's separate-package probe is legal | Placement rule: the handle type is declared in its own package (§ 1). |
| NEW counts 14, 17, 19 | Three counting conventions (§ Historical measurements) | Same FIXED count; both errors and findings recorded from now on. |

## Pros and Cons of the Options

### Option 0040: table with indices (ADR-0040)

* Good, because it keeps `Foo'Access` and `not null`.
* Bad, because the table buys nothing for the prover (E3 ≡ E5, 0 differences).
* Bad, because its declared invocation contract is false: `Register` writes the table that `Evaluate` is declared to read.
* Bad, because it adds a capacity, `Storage_Error` on growth, and a `Constraint_Error` path that the prover cannot see as safe (`ADR-0040` § Context, the 1 024-entry spike failure).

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

### Option E: opaque handles with an Off dispatch boundary (chosen)

* Good, because the predicate root is measured on the historical shape (3 062 FIXED), and there is no package state and no index.
* Good, because `Foo'Access` and `not null` are kept; migration is small (predicate 3 files and 19 changed lines in `Prerequisites`; hooks about 11 lines; middleware `execution.ads/.adb` and 5 test files, `carrier-options-2026-11.md` §4).
* Good, because the boundary is explicit and listed, which is the form ADR-0003 sanctions.
* Bad, because the dispatch is an unanalysed boundary, and `User_Code.World` propagates into the `Global` contracts of its callers. The effect on the flow results is not yet measured.
* Bad, because SPARK units that call the dispatch lose their termination claim (R3) until E-pull removes the dispatch from the core.

### Option E-pull: sans-IO core (chosen as terminal layer)

* Good, because the proved core never calls user code, so its contracts carry no `User_Code.World` and no termination loss for the prerequisite, hook and handler sequence (`p1`).
* Good, because the trusted part is one small driver (B-CB-2) with a stated protocol.
* Bad, because middleware nesting is not yet designed (spike S1), and orchestration is a larger change than E.

## Amendment (2026-11-05): layer 1 placement

No change of decision. Recorded when the layer 1 SPARK spec was fixed (commit `f9c8967`;
audit in `workflow/t3-3/layer1-new-audit.md`, section "Layer 1 fix — SPARK spec").

* `Aclida.CLI.Predicate_Handle.Callbacks` is `SPARK_Mode` On: `Evaluate`, its `Pre` and its
  `Global` are analysed. Its body is `SPARK_Mode` Off (boundary B-CB-1), as § 1 designs.
  `Predicate_Status` is declared in the SPARK-On parent `Aclida.CLI.Predicate_Handle`.
* A SPARK-On Callbacks spec needs the full `Execution_Context` view. With that view the spec
  closed the cycle `Context -> Command -> Prerequisites -> Callbacks -> Context`, which GNAT
  rejects. The cycle is resolved by moving `Require_Predicate` and `Evaluate_All` to the child
  package `Aclida.CLI.Prerequisites.Predicates`. The parent `Aclida.CLI.Prerequisites` no longer
  depends on `Callbacks`, `Context` or `Command`.
* `Evaluate_All` is a procedure, `(Command_Definition, Context, Evaluation : out
  Evaluation_Result)`, with `Global => (In_Out => User_Code.World)`. Its effect is the effect of
  the callback dispatch (B-CB-1).
* The model of user-code state is model A, `Abstract_State => (World with External)`, the shape
  already in `user_code.ads`. The prototype study chose it:
  [world-prototype-2026-11.md](../plans/studies/world-prototype-2026-11.md). Its spike shows that the On-spec / Off-body shape is legal and proves.

## Amendment (2026-11-05): layer 3, middleware and the chain value

The middleware carrier follows the layers 1 and 2 shape. Its decisions:

* **The chain is a value.** `Chain_State` is removed: the position of one run is an explicit
  `Aclida.CLI.Middleware_Chain.Chain`, a limited record local to `Run_Middleware_Stage`. It holds a
  copy of the applicable middleware handles, the cursor, the activation frame, one consumed flag per
  frame, the handler handle, the raise state and one checkpoint. A middleware is
  `procedure (Context : in out Execution_Context; Next : in out Chain)` and continues the chain with
  `Proceed (Next, Context)`. Prototype `m1` (`carrier-options-2026-11.md`, appendix A) is the shape;
  it is now implemented and measured in `workflow/t3-3/layer3-new-audit.md`.
* **The continuation cannot outlive its call.** The chain is limited and no access value to it is
  exposed, so a middleware cannot copy it or keep a reference. A stale `Next` is therefore not
  expressible, and no runtime check is needed for it.
* **Nesting rule (chosen with the proposal of the packet).** A middleware's own raise is caught in its
  own frame. If it had called `Next`, the outcome is restored to a checkpoint written when that
  `Next` returned, so the outcome of the chain below is kept and only the middleware's later effects
  are discarded. If it had not, the outcome is restored to the snapshot taken before it ran. The
  checkpoint is one slot in the chain: a frame's `Proceed` returns after every deeper frame, so the
  slot holds the outcome of the latest completed `Proceed` of that frame when the frame raises.
* **An exception from the handler is not a middleware failure.** It is recorded (`Handler_Raised`),
  re-raised unchanged, and no middleware frame takes it as its own.
* **Exception policy.** The policy of § 3 and of the hook amendment applies: a raising middleware is
  `callback-error`, exit 3, first failure wins, the message on standard error, no further middleware
  and no handler run (`llr_1_cmd.22`). The result fields `Hook_Raised` / `Hook_Message` are renamed
  `Callback_Raised` / `Callback_Message`, because they now carry a middleware failure as well.
* **Residuals.** The `Chain_State` residual of layer 1 (P-CB, predicates re-entering the engine) is
  removed by this layer, so it no longer blocks layer 3. The other package state on the execution path is
  listed in `workflow/t3-3/layer3-new-audit.md`; it is not on the callback path of the chain itself.

## Amendment (2026-11-05): layer 4, the command handler

The command handler follows the shape of the layers before it. Its decisions:

* **The handler is an opaque handle everywhere it is stored.** The registry entry `Handler_Entry`
  holds an `Aclida.CLI.Handler_Handle.Handle`, `Get_Handler` returns it, and the stage runner receives
  it. `Handler_Procedure` is now a subtype of `Handler_Handle.Callbacks.Handler_Callback`, so
  `Foo'Access` is unchanged. There is no package-level state on the path.
* **A raising handler is caught at the dispatch boundary** (`Run_Handler`, the Off body of
  `Middleware_Chain.Callbacks`). The handler's effects on the context state and the reported diagnostics
  are discarded by the same snapshot and restore as for hooks. The failure is recorded as the outcome of
  the handler's frame: `Next` returns normally, a middleware around the handler continues, and the post-handler
  hooks and the finalizers run as after a raising middleware. The status is the one of the raise: first
  failure wins, so a run that already failed (or that carries a non-zero exit code set before the handler ran)
  keeps it, and a clean run exits 3 with `callback-error`.
* **What the post-handler hooks and the finalizers observe** (human decision 2026-11-05). The
  outcome of a raised handler or middleware is recorded in the run's context before the post-handler hooks
  and the `On_Finalize` hooks run: the error state, the message (the command, the exception name and the
  message), and exit code 3 when the run had not already failed and its exit code was 0 (first failure wins).
  A status that keeps an earlier failure or a non-zero exit code records nothing new. The record is made after
  the snapshot restore, so it reflects the outcome the restore leaves, not the discarded effects. A raising
  hook, predicate, or validator keeps its current semantics (see the report of layer 4 for the gap that remains
  for later hooks and for finalizers after a raising predicate).
* **Consequence for an embedding caller.** No exception leaves `Run` for a handler failure. This is the
  same change as for predicates and hooks (§ 3); the root command reports the message on standard error.
  Examples and tests that relied on a handler exception reaching the caller are rewritten
  (`llr_1_cmd.24`; `llr_1_cmd.22`; `llr_7_exit_codes.17`).
* **Residuals.** Exceptions raised while building the outcome, `Storage_Error` from the runtime outside
  the boundary, and task abort follow § 3 and are not converted. A handler that does not terminate ends
  the run. A middleware that wraps the handler and sets its own error after `Next` returned keeps that error
  as the run's status, as for a middleware that raises after a middleware error (the nesting rule of layer 3
  applies to middleware raises, not to a handler failure that the middleware has already seen).
* **Requirements.** `llr_1_cmd.24` (new), and amended `llr_1_cmd.22` (the propagation clause),
  `llr_7_exit_codes.17` (the re-raise now covers defects and user code outside the boundary).

## Amendment (2026-11-06): layer 5, hooks and predicates

Human decision 2026-11-06: the observation rule of layer 4 applies to every hook kind (named, legacy pre and
post, `On_Initialize`, `On_Finalize`) and to custom prerequisite predicates. A raised callback is recorded in the
run's context as the callback-error outcome before any later hook and the finalizers run: error state and message,
and exit code 3 only when the run had no failure and exit code 0. First failure wins everywhere.

* **Implementation.** The raise of a pre hook, of a post hook, and of a predicate builds its result with the same
  helper as a raising middleware or handler (`Raised_Callback_Result`, renamed from `Middleware_Raised_Result`), and
  records it with `Record_Raised_Outcome`. No package-level state.
* **Post hooks.** A raising post hook ends its point: a later post hook of the same point does not run (checked by
  `Test_Raising_Post_Hook_Ends_Its_Point`, behaviour kept). The finalizers do run, and observe the raise.
* **`On_Initialize`.** A raise returns `Exit_Internal` before any later point runs, and no finalizer runs (the run
  is not initialized). No later observer exists; the rule has no effect beyond the exit code.
* **`On_Finalize`.** A raise is the last hook of the run; no later observer exists. Its effect is the report on
  standard error and the exit code of the run (unchanged).
* **Root-level points** (`On_Pre_Parse`, `On_Validation_Success`, and the others) return `Exit_Internal` at the raise,
  and the finalizers observe it through their own context, built from the reported error and the run's exit code (unchanged).
* **Judgement.** A run that already exited non-zero (for example a handler that chose exit code 4) and then has a
  raising hook or predicate keeps its code and records no error (first failure wins), as layer 4 decided for
  handlers and middleware.
* **Requirements.** `llr_3_hooks.18` (text and decision), `llr_3_hooks.8` (text), `llr_2_cmd_prerequisites.10`
  (decision).

## Amendment (2026-11-06): layer 6, provider carriers (T3-5)

Human decision 2026-11-06 (T3-5, legality D): the three formal vectors of `Root_Command` whose elements held a
nullable access value (`Env_Entity`, `Value_Provider`, `Shortcut_Provider`) carry an opaque handle, as layers 1 to 5
did for predicates, hooks, middleware and handlers. Audit: `workflow/t3-5/audit.md`.

* **Pure data (env entity).** `Aclida.CLI.Arguments.Handle` is a private handle with no Callbacks child and no
  boundary entry: an argument is not user code.
* **User code (value and shortcut providers).** `Aclida.CLI.Value_Providers.Handle` and
  `Aclida.CLI.Shortcuts.Handle`, each with a `.Callbacks` child. Its procedures (`Dispatch_Lookup`, `Dispatch_Name`,
  and `Dispatch_List` for shortcuts) declare `Global => (In_Out => User_Code.World)`; their bodies are boundary B-CB-1
  (`docs/proof/boundaries.md`).
* **Exception policy not extended.** A raising provider propagates its exception, as before. § 3 covers predicates,
  hooks, middleware and handlers; extending it to providers changes behaviour and is a separate decision.
* **Procedures, not functions.** A SPARK function cannot have an `In_Out` global, so the dispatches are procedures
  with `out` results.
* **Public type change.** The discriminant of `Value_Providers.Lookup_Result` and `Shortcuts.Lookup_Result` takes the
  default `Absent`. An `out` parameter cannot change the discriminant of a constrained object, so the callers declare
  their result without an initial value. CHANGELOG `Changed`.
* **Wrapper records.** `Env_Entity_Handle`, `Value_Provider_Handle` and `Shortcut_Provider_Handle` keep their names and
  stay private; only their `Ptr` component changed type.

## Amendment (2026-11-06): layer 7, provider exceptions

Human decision 2026-11-06: providers get the same exception policy as every other callback (§ 3). The layer 6
amendment left providers out of § 3; this amendment extends it. Requirements: `llr_20_shell.54` to `llr_20_shell.60`,
`llr_21_command_ir_json_dump.26`, and `llr_20_shell.10` (decision). Audit: `workflow/provider-exceptions/audit.md`.

* **Run path.** A provider that raises during `Run` is caught at the dispatch boundary and reported as the
  `callback-error` internal error with exit code 3, naming the exception and its message. The boundary is
  `Try_Lookup`, `Try_Name` (and `Try_List` for shortcuts) in `Aclida.CLI.Value_Providers.Handle.Callbacks` and in
  `Aclida.CLI.Shortcuts.Handle.Callbacks`. Each is B-CB-1 (`docs/proof/boundaries.md`). The callers in
  `Aclida.CLI.Commands.Root_Command` (`Bind_Config_Providers`, and `Bind_Shortcuts`, which `Run_Core` calls) stop at
  the raise and return: `Exit_Internal` for a first failure, or the usage exit code when an earlier failure of the run
  already set it.
* **First failure wins.** An earlier error of the run keeps its diagnostic and its exit code, and the raise is still
  reported on standard error (`llr_20_shell.56`).
* **Finalizers observe the raise.** The message goes through `Report_Raised_Hook`, so the run's last error is the raise,
  and the `On_Finalize` hooks observe that error and exit code 3 (`llr_20_shell.57`). No later hook of the point runs.
* **Effects discarded.** A provider receives neither the execution context nor the diagnostics, so it cannot change the
  run's state; the binding applies nothing from a call that raised (no snapshot and restore are needed, unlike hooks).
* **Errors as values (human decision 2026-11-06).** The three public APIs outside `Run` no longer propagate a provider
  exception; they report it as a value, the `Aclida.CLI.Callback_Outcome.Outcome` (`Ok`, or `Callback_Raised` with the
  exception name and message):
  1. `Aclida.CLI.Command.Serialization.Serialize_To_JSON` (both overloads) is a procedure with `Document` and `Outcome`
     out parameters. On `Callback_Raised` the document is empty (`llr_21_command_ir_json_dump.26`).
  2. `Aclida.CLI.Commands.Root_Command.Bind_Shortcuts` returns the rewritten argv and sets `Outcome`; on a raise the argv
     is unexpanded (`llr_20_shell.58`).
  3. `Aclida.CLI.Commands.Root_Command.Register_Shortcut_Provider` (both overloads) sets `Outcome`; on a raise the
     provider is not registered and `Result` is a failure naming the raise (`llr_20_shell.59`).
  Every provider call of these APIs goes through the `Try_*` dispatch (B-CB-1). The propagating `Dispatch_*`
  procedures were removed: no provider call in the library propagates an exception.
* **Dump path inside Run (`__dump-registry`, handler-only root).** The serializer outcome is reported as the
  `callback-error` internal error with exit code 3, first failure wins, and the `On_Finalize` hooks observe it
  (`llr_20_shell.60`). On a root with application subcommands the dump runs in the handler frame: a raise is reported as
  the handler error with exit code 3 (`Ctx.Set_Error`).
* **Shortcut list handler.** `shortcut list` reads the providers through `Try_List` and `Try_Name`; a raise is a handler
  error with exit code 3.
* **Public signatures.** `Serialize_To_JSON` becomes a procedure; `Bind_Shortcuts` and both `Register_Shortcut_Provider`
  overloads gain an `Outcome` out parameter. `Aclida.CLI.Callback_Outcome` is new. No compatibility shim (pre-release).
  The `Lookup_Result` type is unchanged.

## Amendment (2026-11-07): first failure wins for every failure; raising predicates

Human decisions 2026-11-07. Requirements: `llr_1_cmd.22` (generalised), `llr_2_cmd_prerequisites.10`, and `llr_3_hooks.14`
(each with `meta.decision`). Changes: `Aclida.CLI.Context.Set_Error`, `Aclida.CLI.Hooks` (the outcome
`Outcome_Rejected_After_Failure`), `Aclida.CLI.Execution.Execute_Command`, `Aclida.CLI.Middleware_Chain` (the state of the
first raise).

* **First failure wins for every failure, not only a raise.** A failure already recorded in the run keeps its status,
  message and exit code. Later failures do not replace it:
  1. a later `Set_Error` (by a middleware after its `Next`, a handler, or a hook) keeps the recorded message and exit code;
     the latest text stays available as the rejection text (`Get_Last_Error_Message`);
  2. a post-handler hook that sets an error after a handler or middleware error does not replace it;
  3. a rejection (`Hook_Error`) at a Lifecycle point after a failure already recorded is reported as
     `Outcome_Rejected_After_Failure`: the recorded failure keeps its status (`Exec_Middleware_Error`,
     `Exec_Handler_Error`, `Exec_Post_Hook_Error`, `Exec_Pre_Hook_Error`), and the rejection's text follows after `"; "`;
     the rejection is `Exec_Post_Hook_Rejected` or `Exec_Pre_Hook_Rejected` only when nothing failed before it;
  4. a raise is decided on the state the raising frame restored: an error or exit code that an outer frame sets after
     the raise does not replace the raise (`Exec_Callback_Error`, exit 3). A raise that followed an earlier non-zero
     exit code keeps that code, as before.
  The message of a rejection or raise that repeats the recorded message is not added again.
* **Raising predicate is a raise.** A raising custom predicate no longer returns at once. The handler-stage middleware
  and the handler do not run; the pre hooks do not run; the post-handler hooks and the finalizers run, observing the
  callback error and exit code 3 (`Record_Raised_Outcome`). This is the same shape as a raising middleware before the
  handler (llr_1_cmd.22).
* **Places checked.** Root command lifecycle rejections (On_Pre_Parse, On_Post_Parse, On_Validation_Success,
  On_Initialize) fire before any failure is recorded in the run, and the Root reports failures from diagnostics, so no
  recorded failure is overwritten there; event and finalizer points are warnings and never reject. The behaviour changed
  only in the execution chain, in `Set_Error` and in the Lifecycle dispatch.
* **Visible consequence (for the record).** An exit code an outer middleware sets after an inner raise no longer
  makes the run exit with that code: the raise (exit 3) is the first failure. The previous pin (exit 5) is replaced.
* **Review of d175042 (Terra, DO NOT SHIP; points confirmed by the human).** Three changes on the same branch:
  1. *Exit code frozen.* Once a failure is recorded, a later exit code does not change the run's exit code when it is set
     by a hook (`In_Hook`, set around each hook invocation) or by a middleware after its `Next` returned, below which a
     failure was recorded (`Middleware_Chain.Callbacks`). The frame that records a failure keeps its own choice: a handler
     or middleware that calls `Set_Error` and then `Set_Exit_Code` chooses the exit code of its own failure (the
     existing handler contract). A raise or a provider or dump failure is recorded with its exact code
     (`Record_Failure`).
  2. *Later texts reported.* A later plain error, and a rejection, adds its text after `"; "`, once per text; the first
     failure's message and status stay (`Append_Failure_Text`, `Get_Error_Message`).
  3. *Raise observable with a kept exit code.* A raise whose status keeps a non-zero exit code is recorded as an error
     (`Record_Raised_Outcome`), so the post-handler hooks and the finalizers see that a callback raised and its message.
     The exit-code rule of layer 2 is unchanged: the code is kept.
  Tests: `Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen`, `Test_Later_Plain_Error_Text_Is_Reported_After_First`,
  `Test_Later_Rejection_Text_Joins_Later_Plain_Errors` (red on d175042), `Test_Predicate_Raise_Keeps_Exit_And_Is_Observed`,
  `Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen`; `Test_Exit_Four_Then_Middleware_Raise_Observes_4` changed to
  observe the raise with exit code 4.
* **Review of c51982c (Terra, DO NOT SHIP; three points, fixed on the same branch).** (1) `Clear_Error` is frozen
  like the exit code: from a hook (`In_Hook`) or from a middleware after its `Next` (`Frozen_Below`), it does not
  erase a recorded failure (`Failure_Frozen`). (2) A rejection that sets no text of its own reports the default
  rejection text of its point after the recorded failure, once; the hook's own text is reported once when it sets
  one (`Rejection_Text`, `Error_Writes`). (3) A later text is skipped only when it equals the first failure's message
  or the text appended last (`Appended_Last`); the reported message is never searched for parts of a text.
  Tests: `Test_Post_Hook_Clear_Error_Keeps_First_Failure`, `Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure`,
  `Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once`, `Test_Rejection_With_Own_Text_After_Failure_Appends_Once`
  (regression guard, green before the fix), `Test_Later_Text_Equal_To_A_Part_Is_Appended` (red before the fix).
* **Review of acebdf9 (Terra; point 1 fixed, point 2 is the audit).** `Frozen_Below` is set after a `Next` only when a
  failure was written while that `Next` ran (`Error_Write_Count` changed), not whenever `Next` returns. A middleware
  whose `Next` succeeds with no failure below it keeps its own exit code
  (`Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit`, red on acebdf9: exit 1 instead of 4).
* **Known limitation, accepted (human decision 2026-11-07; Terra's last finding).** An outer middleware's error recorded
  before its `Next`, followed by the handler's `Set_Exit_Code(4)`, ends with exit 4: the handler's code overwrites the
  recorded failure's code. The message stays the outer one. Pinned by `Test_Outer_Error_Then_Handler_Exit_Four_Overwrites_Code`
  and to be fixed by the E-pull migration. Also a known limitation: a text repeated after a different text is appended
  again (`b`, `c`, `b` reports `b; c; b`; no test pins it).
* **Pinned tests.** `Aclida_Middleware_Outcome_Tests`: the status pins changed by this decision are updated and marked;
  new tests cover each place above.

## Amendment (2026-11-08): a phase transition keeps a recorded failure

Human decision 2026-11-08 (fix now, from the pre-release review of 2026-11-07). Requirement: `llr_1_cmd.22` (`meta.decision`;
EARS text unchanged). Change: `Aclida.CLI.Context.Set_Phase`, whose only effect on a recorded failure was to clear the
error phase.

* **Defect.** A handler-stage middleware records an error and then calls `Next`; the handler raises. The handler frame's
  entry set the phase to `Phase_Handler`, so the state at the raise had no error phase. `Raised_Callback_Result` tests the
  phase, so the raise was classified as a success with the recorded exit code 1: the run ended with exit 1 and no error
  message.
* **Rule.** A phase transition never erases a recorded failure: while `Has_Failure` holds, the phase is `Phase_Error`
  whatever phase is asked for. Only `Clear_Error` ends a failure, as before.
* **Call sites checked.** `Set_Phase` is called from `Middleware_Chain.Callbacks.Proceed` (`Phase_Handler`,
  `Phase_Middleware`: the two that erased the failure) and from `Execution.Execute_Command` (`Phase_Post_Hooks`, which
  now keeps the error phase, and whose restore to `Phase_Error` is removed as redundant). The other calls in
  `Execute_Command` (`Phase_Completed`, `Phase_Prerequisites`, `Phase_Pre_Hooks`) follow a `Has_Failure` check that
  returns first, so they never erase a failure. The test fixture in `aclida_execution_tests` sets the phase on a
  failure-free context.
* **Consequence.** A handler now observes `Get_Phase = Phase_Error` after a middleware's error. A raise after a recorded
  failure keeps that failure's status, exit code and message; the raise text is reported in the callback message,
  as for a raise after `Next` (`Test_Middleware_Raise_After_Next_Handler_Error` pins that convention).
* **Tests.** `Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure` and
  `Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure` (red on ebee6f4: status success, exit 1),
  `Test_Set_Phase_Keeps_Recorded_Failure` (unit, red on ebee6f4). The pinned limitation
  `Test_Outer_Error_Then_Handler_Exit_Four_Overwrites_Code` is unchanged.

## Amendment (2026-11-08): the E-pull driver, and driver faults at the frame boundaries

Context. Section 4 described the E-pull core as sans-IO. The wiring (E-pull steps 3 and 4, merged; `workflow/epull/plan.md`,
section "Step 3+4 decision") makes the core the run: `Execute_Command` is the Off driver (boundary B-CB-2,
`docs/proof/boundaries.md`). It asks `Execution_Machine.Next` for the next action, performs it, and reports back. The
frames of the chain are driven by `Proceed`, through `Chain_Next`, `Frame_Returned` and `Stage_Done`.

Decisions:

1. **The continuation holds the machine.** `Middleware_Chain.Chain` has a component `Run : Execution_Machine.Machine`. The
   chain stays limited, and no access value to it is exposed. One chain value is created per run and spans its stages.
2. **Replaced (historical from this date).** `Middleware_Chain.Init` is replaced by `Begin_Stage`, which sets the middleware
   and the handler of one stage; the machine spans the run. `Run_Middleware_Stage` is removed: the run loop is
   `Execute_Command`. The chain fields `Count`, `Index`, `Activation`, `Consumed`, `Finished` and `Raised` are the machine's
   (`Chain_Count`, `Entered`, `Activation`, `Consumed`, `Raised`). The references to `Init` and `Run_Middleware_Stage` in
   the 2026-11-04 decision and in the 2026-11-05 layer 3 amendment describe the earlier shape. The current description is
   `docs/tech-specs/middleware-chain.md` (rewritten on this date).
3. **Only a driver fault passes a frame boundary (orchestrator decision 2026-11-08, under the human's step-5 decision,
   E-pull plan step 5).** `Middleware_Chain.Callbacks.Driver_Fault` is the only exception a middleware or handler frame
   re-raises unchanged. It is raised for the driver's own checks: a continuation of a frame that is not running, a chain
   action where the run expects a decision, and a mismatch between the context and the machine. A failed assertion of the
   framework that the driver's own calls to the machine trigger (`Ada.Assertions.Assertion_Error`) is converted to
   `Driver_Fault` by the one-call wrappers `Drive_*` (`Middleware_Chain.Callbacks`) around each of the driver's own machine, observation and chain calls. No wrapper covers user code, so a user exception keeps its identity (the Recording rule). A
   failed assertion or precondition raised by user code (a `pragma Assert` of a middleware or a handler, or a library
   precondition violated by the user's call) is a callback exception and stays a `callback-error` (exit 3), as in section 3.
   This amends section 3 for the frame boundaries only. The Recording rule is unchanged: a failure while a raise message is
   built propagates through the frames. Hooks and predicates keep the conversion of section 3 in their own dispatch.
4. **Driver checks.** The continuation check of `Proceed` (llr_1_cmd.26) raises `Driver_Fault`. The mirror check (`Settle`)
   is an explicit check in every build: a mismatch raises `Driver_Fault`.

Consequences. The pinned test `Precondition_Failure_In_Middleware_Is_Callback_Error` is restored to its earlier expectation
(a callback error, exit 3): a library precondition violated by user code is a callback exception. Its comment names this
amendment. Pins added on this date: `Test_Raise_Message_Failure_Propagates_Unchanged` (through an enclosing frame),
`Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between`, `Test_Diagnostic_Before_Next_Survives_Raise_Below`,
`Test_User_Assertion_In_Middleware_Is_Callback_Error`, `Test_User_Assertion_In_Handler_Is_Callback_Error`, and
`Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame` (the driver fault is injected through the translation seam).

Evidence: `libs/cli/src/aclida-cli-middleware_chain-callbacks.adb` (`Proceed`, `Run_Middleware`, `Run_Handler`, `Settle`),
`libs/cli/src/aclida-cli-execution.adb` (`Execute_Command`), `docs/proof/boundaries.md` (B-CB-2).

## Amendment (2026-11-08): plan step 8, the two known limitations

Human decisions 2026-11-08 (`workflow/epull/plan.md`, "Decisions needed from a human", step 8). Requirements:
`llr_1_cmd.34` (EARS text changed), `llr_1_cmd.22` (text and `meta.decision`). Each limitation is a separate behaviour-change
commit with its pin flipped.

* **Exit code of a recorded failure (strict first failure wins).** A middleware that has a failure recorded and calls its
  `Next` freezes the exit code for the frame that `Next` enters and for everything after it. The frozen flag is set at the
  call of `Next` (`Machine.Chain_Next`, `Freeze_Due`: a failure is recorded), not only when a write happens during it, and
  `Middleware_Chain.Callbacks.Proceed` settles the context after the phase of the entered frame is set, so the handler runs
  with the freeze in place. The machine's `Writes_At_Next` is removed as dead state. Pins: `Test_Outer_Error_Then_Handler_Exit_Is_Frozen`
  (exit 4 → 1) and the machine trace `Test_Outer_Error_Before_Next_Freezes_Exit`. Commit `c3e985ec`.
* **Failure texts, each reported once.** A later failure text is reported once, wherever it stands in the message. Each
  reported later text is kept as an entry between two NUL characters in `Execution_State.Reported_Texts`, and a text is
  matched as a whole entry; a text that contains a NUL is never looked up in the delimited key (it is matched only by exact equality with the first failure message). `Texts b, c, b`
  after `a` report `a; b; c`. Pins: `Test_Repeated_Failure_Text_Is_Reported_Once`, which also pins the NUL case.
  Proof: `Append_Failure_Text` adds three `precondition might fail` findings on `&` of `String_Type` (the audit of
  `workflow/t3-3/first-failure-general-audit.md`, section "E-pull step 8"); the same class and the same reachability as the
  audited findings, with a memory cost (the key copies the later texts). The root fix is the anystrings length postconditions
  and a bound on the text: both are done (amendment of 2026-11-09 below).

## Amendment (2026-11-09): bounded failure text

Human decision 2026-11-09 (FIXED-9). It closes the nine findings audited as NEW in `tools/proof_baseline/cli.txt`:
the concatenations on `String_Type` in `Append_Failure_Text` (5), `Get_Error_Message` (2) and `Join_Failure_Message` (2).
Requirement: `llr_1_cmd.51` (new, under `hlr_1_cli_commands.4`). Audits: `workflow/t3-3/first-failure-general-audit.md` and
`workflow/epull/join-failure-audit.md`, both RESOLVED. The anystrings length contracts it relies on are the commit
`6e1b617` of `feat/length-contracts`, pinned in `tools/ci/siblings.txt`.

* **Decision.** The failure text is bounded by contract, with no fixed buffer, no `SPARK_Mode => Off` island, no
  `pragma Assume` and no suppressed check. The bound is `MAX_FAILURE_TEXT_LENGTH = 65 536` characters of `String_Type`
  (`Aclida.CLI.Context`). `Failure_Text` is a subtype with `Dynamic_Predicate => Length (Failure_Text) <=
  MAX_FAILURE_TEXT_LENGTH`; `Error_Msg`, `Last_Error_Msg` and `Later_Error_Msg` have that subtype. The dedupe key
  `Reported_Texts` has the subtype `Reported_Key`, bounded by `MAX_REPORTED_TEXTS_LENGTH = 262 144`.
* **Why a predicate, not Pre/Post on each writer.** GNATprove checks the predicate at every assignment, conversion and
  aggregate of the type, so a writer that does not bound its text does not prove. A Pre/Post pair with a ghost
  `Is_Bounded (State)` would have to be restated on every writer and on every whole-record copy (checkpoints, restores).
* **Truncation (total, never raises).** `Bounded_Failure_Text (Text)` keeps a text of at most the bound whole. A longer one
  is cut to its prefix and ends with `TRUNCATION_MARKER` (` [truncated]`, 12 characters), the marker inside the bound: the
  result is exactly the bound long. `Set_Error`, `Record_Failure` and `Append_Failure_Text` apply it on entry, so the
  first failure and `Last_Error_Msg` are bounded too.
* **Later texts (exact rule).** Let `Full` be the untruncated message: the later texts joined by `"; "`, after the
  dedupe. The stored `Later_Error_Msg` is `Full` while `Length (Full) <= MAX_FAILURE_TEXT_LENGTH`, an exact fit included,
  with no marker. Otherwise it is the first `MAX - 12` characters of `Full` followed by `TRUNCATION_MARKER`: exactly the bound
  long. The longest prefix of `Full` that fits with the marker is stored, so when fewer than 12 characters are left the
  marker overwrites the tail of the stored text. The state is explicit, in `Execution_State.Later_Truncated`: once the marker
  is written, the message is full and a later text is ignored, so no text is ever appended after the marker. A message of
  exactly the bound that is not cut is not full: the next text replaces its last 12 characters. The same rule applies to a
  single incoming text longer than the bound (`Bounded_Failure_Text`: its prefix of `MAX - 12` characters and the marker).
  The raw text reaches `Append_Failure_Text` (`Set_Error` and `Record_Failure` pass it unbounded when a failure is already
  recorded), so a cut is known whatever the text before it: a later text longer than the bound makes the message full, and
  a distinct text after it is ignored (review P1, `Test_Oversized_Later_Text_Is_Full_*`). A first failure that is cut
  (`Error_Msg`) ends with the marker but does not make the later texts full; they are still appended after it.
* **Dedupe key.** A key entry is added only while it fits `MAX_REPORTED_TEXTS_LENGTH`. Through the public API the key is in
  fact never full: its entries are the first failure (at most the bound plus 2), the later texts that were appended whole
  (at most the bound plus 2 in total), and at most one cut text (at most the bound plus 2), so at most
  `3 * (MAX_FAILURE_TEXT_LENGTH + 2)` = 196 614 characters. The full-key branch is therefore a defensive path: a text
  that does not fit is reported without a key, and a repeated one may be reported again. `Test_Full_Dedupe_Key_Does_Not_Raise`
  fills the key by construction to reach it.
* **Limits.** The tail of the stored message is replaced by the marker when a later text does not fit, by design: the
  stored text is the longest prefix of the joined message that fits with the marker. A non-keyed text (one that holds a NUL) is matched
  only against the first failure, so a repeated one may be reported again (as before this amendment). The joined message
  of `Get_Error_Message` and of `Join_Failure_Message` is at most `2 * MAX_FAILURE_TEXT_LENGTH + 2` characters and is not
  stored.
* **Proof.** `aclida-cli-context.adb` and `aclida-cli-execution.adb` prove with 0 unproved checks (`gmake prove-unit`).
  The crate result, against the baseline, is recorded in the RESOLVED sections of the two audits.
* **Pins.** `Aclida_Failure_Text_Bound_Tests` (`--@covers llr_1_cmd.51`): a long first failure is cut to the bound with the
  marker; a text of exactly the bound is kept whole; a first later text of exactly the bound is kept whole; a later text of
  exactly the remaining room is kept whole; one character over the room is cut with the marker; fewer characters left than
  the marker are overwritten by it; a message of exactly the bound is replaced by the marker at its tail; after the marker,
  later texts are ignored; the joined message is at most `2 * MAX + 2`; dedupe holds below the bound; a full key does not
  raise; `Record_Failure` keeps the bound.

## Amendment (2026-11-17): the translator is a carrier (T3-11)

Human decisions 2026-11-17, H.Q1 to H.Q10, recorded in `workflow/t3-11/study.md` § H. The study is the evidence: its § 0 to § 3 give the reading of the code and the options, its § 3.3 the lifecycle and § 3.6 the entry points.

* **Decision 1: the translator is a carrier (H.Q7).** The host translator installed through `Aclida.CLI.I18n.Activate` is user code, reached from the call-site helpers of `Aclida.CLI.I18n.Call_Sites` on every phase of a run (parse, validation, help, completion, shortcut administration, the diagnostic renderer). It is a B-CB carrier: a new B-CB entry in `docs/proof/boundaries.md` owns the containment, and B-I18N-1 is rewritten to point to it. Before this amendment the translator was described as "not a carrier" and its exceptions escaped the run.
* **Decision 2: record and contain (H.Q1, H.Q2).** A translator that raises is contained where the default text is known, at the call site. The helper returns its own `Default` (the msgid for a plain message, the expanded default for a template, the count-driven default for a plural message) and does not re-raise. Containment is the rule of `llr_16_i18n.8` to `llr_16_i18n.10`. Once lot 4 installs the run's observer, the failure is recorded as a numbered `callback-error` diagnostic with exit code 3 (`llr_7_exit_codes.20`). The exit code of the run is that of the lowest-numbered error. This applies on the help, version and completion paths too (H.Q2). Until lot 4, no run installs `Fallback`, and the recording is not yet in force.
* **Decision 3: the translator is disabled for the rest of the run.** After its first failure, the translator is not called again in the run; every later consultation returns its default (`llr_16_i18n.9`). The guard is run-scoped. `Activate` does not reset it, so an in-run `--help` cannot re-enable a broken translator. The guard, the policy and the observer are framework-only: they live in the private child `Aclida.CLI.Translator_Failure` (the `Recording` pattern). The rollback sites save and restore the guard together with the reported list (H.Q6, study § 3.4).
* **Decision 4: the policy.** `Failure_Policy` is `Propagate` (the default, and the policy outside a run) or `Fallback` (set by the run). Under `Propagate` a translator exception reaches the caller exactly as before. Standalone `Generate_Help`, outside any run, propagates (H.Q4).
* **Decision 5: reporting in emission order (H.Q10).** The `callback-error` report is written where its record is drained: at the next drain of the reported list, or else at the final reporting point of the run. It is not placed at its number on stderr, and it is not buffered. The number decides the exit code only. This amends the writing order of `llr_7_exit_codes.19` for `callback-error` reports alone. Parse and validation failures take their number before their text is built (H.Q3), so a translator failure raised while building that text is ordered after them.
* **Decision 7: containment is total (review round 1, P1).** The containment step raises nothing. It sets the guard first, bounds the raw exception message to 200 characters before any conversion, makes the conversions only when an observer is installed, and drops any exception that the observer or the conversions raise. An observer that raises is therefore ignored: the guard stays set and the helper returns its default. A `Storage_Error` while fetching the exception name or message is contained the same way.
* **Decision 6: redaction (H.Q5).** A translator sees sensitive argument values redacted only, and every call site that passes an argument is audited. The `callback-error` report masks the exception message for a sensitive argument, as `llr_17_env.23`. The redaction is done at two places fed by one run-scoped registry in `Aclida.CLI.Translator_Failure`, not at each of the call sites. The run registers the values of its effectively sensitive arguments where it first reads them (the value tokens of a sensitive scope, each positional, option, environment, provider and default value, before the call that can build text from it). `Call_Sites.Consult` hands the translator a request in which every parameter that equals a registered value, or holds it as a whole delimited occurrence (case ignored), is replaced, whole, by `<redacted>`; a parameter that merely has the value inside a word is passed as it is. A text the framework does not format (a callback's message, a join of tokens) goes through `Call_Sites.Opaque` where it is taken: every occurrence is replaced, before the text is cut or joined (human decision 2026-11-20: never leaking has priority, no length threshold). The transformations between a value and a parameter are listed in § 3.9 of the study; the audit of the 322 sites is its Appendix C (`llr_16_i18n.11`).
* **Decision 8: numbered before the text (H.Q3, lot 2).** The number of a failure is taken before its text is built: the parse and binding failures, and the failure a handler ends with (before the inline `On_Finalize`). A binding failure keeps the number in its diagnostic (`Recording.Set_Sequence`, installed by the body of `Diagnostics`; the numbers still cannot be chosen by a client, `llr_7_exit_codes.19`). The translator seam is armed after `Recording.Start_Run`, because the shortcut providers run before it.

### Entry points (study § 3.6; the run rows are pending lot 4)

| Entry | Policy and observer | Failure behaviour |
|---|---|---|
| `Run` / `Run_With_Argv`, the run part | `Fallback`, observer installed at the start of the run; both cleared at every exit of `Run_With_Argv` | contained and recorded (decision 2) |
| `Run_With_Argv` tail: `Finalize_Run (Code)`, sink reports | the run's | contained and recorded; no `internal-error` line, no escape |
| in-run `--help`, `--version`, built-in help command | the run's | contained and recorded; exit 3 (H.Q2) |
| `Generate_Help` called inside a run | the run's | as in-run help |
| `Generate_Help` outside any run | `Propagate`, no observer | propagates (H.Q4) |

### Lifecycle (study § 3.3; pending lot 4, no run installs the policy yet)

The guard and the observer are reset at the start of each run, when the numbers restart (`Recording.Start_Run`). They are cleared at every exit of `Run_With_Argv`, so a standalone `Generate_Help` after a run starts with the guard clear and the policy `Propagate`. Activate never touches them. The final sequence of the run is: the defect-exit report (when a non-translator defect is raised with a translator record pending), `Finalize_Run`, the exit decision by the lowest number, the sink checks, the final reporting point, and a non-recursive post-report sink check that writes nothing and calls no translator (`llr_39_nfr.11`).

### Proof consequence (T3-11 SPARK blocker, Q-S1 = D)

`Contain` writes the translator guard, so a function declared in a SPARK On specification whose body reaches `Consult` is rejected by GNATprove (`E0005`: an output global is not allowed in a function). The eleven built-in validator declarations of `Aclida.CLI.Validation` are therefore declared `SPARK_Mode => Off` (boundary B-VAL-2). The option set and the rejected alternatives are in `workflow/t3-11/spark-blocker.md`. The rule for later lots is B-VAL-2's: such a function is declared Off and registered. The containment itself is unchanged.

### Status of the amendment

Lots 1 to 3 of the study are in place: the seam types, the private state, the containment in the call-site helpers, and the tests of the helpers (`Aclida_I18n_Failure_Tests`). The run lifecycle, the numbering of parse and validation failures, the rollback sites and the run-level tests are lots 4 to 7. `llr_7_exit_codes.20`, `llr_16_i18n.11` and `llr_39_nfr.11` are approved and not yet traced.

## Amendment (2026-11-21): KI-048 P7b-2, driver checks (human decision 2026-11-21)

This amendment changes §§ 3.3 and 3.4 of the 2026-11-08 amendment and records the coverage decisions of KI-048 P7b-2.

Decisions:

1. **Observe and Start need no conversion.** `Context.Observation.Observe` (`aclida-cli-context-observation.ads`, its postcondition) and `Execution_Machine.Start` (`aclida-cli-execution_machine.ads`, its postcondition) are proved at unit level (`tools/prove.sh --subp`). Their `Driver_Fault` wrappers (`Drive_Observe`, `Drive_Start`) are removed: the conversion is needed only where a precondition can fail, and `Execute_Command` calls both directly.
2. **The continuation check of `Proceed` is removed (§ 3.4, decision 4, for llr_1_cmd.26).** `Proceed` builds the token of the running frame, so `Is_Live` of that token is always true; the check was a tautology. The liveness check is the precondition of `Chain_Next` (`Is_Live`), and the driver reports its failure as `Driver_Fault` through `Drive_Chain_Next`. The `meta.decision` of llr_1_cmd.26 records the amendment.
3. **Chain actions are exhaustive by type.** `Chain_Next` returns `Chain_Action`, whose kind is the subtype `Noop .. Run_Handler` of `Action_Kind`. `Proceed` has no `others` arm: the four kinds it can receive are the only ones the type admits. The subtype is exact (`Noop`, `Chain_End`, `Enter_Middleware`, `Run_Handler` are the first four values of `Action_Kind`).
4. **The driver checks are pinned, not exempted.** The wrappers that remain (`Drive_Next`, `Drive_Chain_Next`, `Drive_Frame_Returned`, `Drive_Stage_Done`, `Drive_Report_Predicate`, `Drive_Report_Hooks`, `Drive_Add`) and the mirror check `Settle` keep their `Driver_Fault` conversion. Ten pins in `Aclida_Middleware_Outcome_Tests` (`Test_Driver_*_Is_Driver_Fault`) call each wrapper, and `Settle`, with a state that breaks its precondition or the mirror check, and assert `Driver_Fault`. A further pin (`Test_Driver_Fault_In_Handler_Propagates_Unchanged`) raises a driver fault inside a user handler and checks that it leaves the run unchanged (the handler frame's `Driver_Fault` arm). The wrappers are public declarations, so a test can reach them; the run reports a driver fault as before (§ 3.3: it propagates out of `Execute_Command` unchanged, pinned by `Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame`).
5. **Re-raise of a message failure is exempted.** In `Run_Middleware`, the `raise` taken while a raise message is built is an Xcov exemption (`pragma Annotate (Xcov, Exempt_On/Exempt_Off)`, the precedent of `root_command`). A translator failure is contained under the run's Fallback policy, so only a heap `Storage_Error` reaches this arm; no test can provoke it, and the body is `SPARK_Mode => Off`.
6. **`Begin_Stage` is called directly (human decision 2026-11-21).** `Begin_Stage` has no precondition, and its postcondition (`Item.Count = 0`) is established by its body, which is `SPARK_Mode => Off` (not provable by GNATprove). No input can break it, so no pin is possible and the `Driver_Fault` conversion is unreachable. Its wrapper `Drive_Begin_Stage` is removed; `Execute_Command` (`aclida-cli-execution.adb`, `Run_Stage`) calls `Begin_Stage` directly, as it does `Observe` and `Start`.

Consequences: `Chain_Next` changes its out-parameter type (the machine tests widen it with a local helper); `Drive_Observe`, `Drive_Start` and `Drive_Begin_Stage` are removed from the spec of `Aclida.CLI.Middleware_Chain.Callbacks`. None of these is part of the middleware or handler contract a user calls (ADR-0042 § 4), so the CHANGELOG records no user-facing change.

## Amendment (2026-11-25): the hook registry is closed (layer 2, KI-048 P7e-4a, human decision Q8 (a) 2026-11-24)

This amendment retires the layer-2 hook plan of § 2 (bullet "Hooks (M2)"): `Hooks_Equal` is not kept, and the Off equality helper of option E4 is not needed.

Decisions:

1. **The hook vector is a private type.** `Aclida.CLI.Hooks.Hook_Vector` is private, with capacity `Max_Total_Hooks`. Its full view, the formal-vector instance and `Hook_Entry` are in the private part. The public surface is `Empty_Hook_Vector`, `Hook_Total_Count`, and `Hook_Summary_At` (scalar summary of one registration, for the registry dump), plus the unchanged `Register_*_In_Vector`, `Execute_Hooks_At_Point`, `Hook_Count_In_Vector` and `Is_Global_Hook_Registered_In_Vector`.
2. **`Hook_Entry` is a discriminated private record** with a default (`Kind : Hook_Kind := Named_Hook`; `Legacy_Pre_Hook`, `Legacy_Post_Hook`), one handle per kind. An empty entry is not constructible by any caller: the three `Register_*` bodies are the only code that builds one, each from a non-null hook. The skip of an all-null entry in `Execute_Hooks_At_Point` is removed, and `Invoke_Hook_Entry` dispatches on `Kind`.
3. **`Hooks_Equal` is deleted.** Nothing called it: the `=` of a vector is reached only through `Contains` / `Find` / vector equality, and none is used on a `Hook_Vector` in `libs/`. The vector instance uses the predefined `=` of the record; SPARK accepts it (step-0 spike of P7e-4a: `gmake prove-unit` on `aclida-cli-hooks.ads`, 0 unproved).
4. **Trust boundary B-CB-1.** The three `To_Handle` functions carry `Post => not Is_Null (To_Handle'Result)`, a trusted contract of the Off body (`docs/proof/boundaries.md`). It is checked at run time under `-gnata`; no `pragma Assume`.
5. **Rejected alternatives.** A `Type_Invariant` over every stored entry (option E+) was not chosen: proof risk through `Insert`, +1 to 1.5 day. Keeping the public vector and testing the all-null skip (option C) was rejected as defensive code for a state the framework can avoid.

Consequences: `Hooks_Equal`, `Hook_Entry` (public), `Hook_Vectors` (public) and the `Hook_Vector (Max_Total_Hooks)` subtype are removed from the public spec of `Aclida.CLI.Hooks`. The registry dump reads `Hook_Summary_At`. The public change is recorded under `CHANGELOG.md` `[Unreleased]` (`### Changed` and `### Removed`), without a breaking marker (pre-release rule).

## Amended 2026-11-29 (ADR-0044): the handler binds its captured handles (KI-051, human decision Q3 (a))

The dispatch boundary model of this ADR is unchanged: user code is called only from B-CB-1, the E-pull core never
calls it, and `User_Code.World` is declared and propagates. Decisions:

1. **Binding carrier.** A command handler is bound with its captured handles by
   `Aclida.CLI.Commands.Root_Command.Bindings.Bind (Root, Cmd, Env, Handler)`
   ([ADR-0044](0044-root-ownership-argument-arena-opaque-handles.md) § 6). The environment is stored **by value**
   with a `not null` access-to-subprogram whose `Pre` is `Is_Valid (Values) and then Valid (View (Values), Env)`;
   the handler profile is `(Values : Arena; Env : Env_Type; Context : in out Execution_Context)`. The stored binding
   extends a closed class (`Abstract_Binding`, private part of the root package, extended only by `Bindings`).
2. **E-pull path in libs/cli.** The core (`Execution_Machine`) asks for the handler; the driver B-CB-2
   (`Execution.Execute_Command`) runs it; the dispatch B-CB-1 (`Handler_Handle.Callbacks.Invoke`) changes from
   `Item.all (Context)` to a dispatch on the closed binding class with `(Values, Env, Context)`. No new boundary;
   the `Invoke` bodies of the `Bindings` instances join B-CB-1. B-CB-2 is unchanged.
3. **Trusted contract.** At the call, the handler's precondition is trusted (checked under `-gnata`); `Bind` proves it
   for SPARK clients. Without assertions, a misused handle reads a wrong value of the current root, never a dangling
   access (ADR-0044 § 4).
4. **Termination.** `Run` and `Invoke` are not `Always_Terminates`. A dispatching ghost validity of the bindings was
   tried and rejected: GNATprove 15.1.0 leaves 4 termination checks unproved, closed class or not (study § 3.4,
   review T1); no `False_Positive` justification is used.
5. **Exceptions.** § 3 applies to a bound handler as to today's handler: an exception is caught into the outcome,
   callback-error, exit 3.

Consequences: `docs/proof/boundaries.md` B-CB-1 is amended in K4 (the `Invoke` bodies of the `Bindings` instances,
the trusted `Pre`); the B-CB tests gain a foreign environment rejected at `Bind` under `-gnata`, a raising bound
handler (exit 3) and a bound handler that reads its captured handles through `Values`. `Handler => Foo'Access` of the
layer-4 amendment is replaced by `Bind` on new roots; legacy roots keep it until K8.

## Links

* Supersedes: [ADR-0040](0040-carrier-boundary-for-spark-legality.md)
* Amends: [ADR-0041](0041-value-conversion-failure-as-result.md) (decision 2)
* Constrained by: ADR-0003, ADR-0010, ADR-0015, ADR-0041
* Boundary register: [`docs/proof/boundaries.md`](../proof/boundaries.md) (B-CB-1: the dispatch body; B-CB-2: the E-pull driver)
* Known issues: KI-039 (SPARK legality; its wording "record component type whose primitive equality is not in SPARK" is a downstream symptom, see § Follow-ups), KI-045 (capacities, lifted with T3-3)
* Studies, all under `docs/plans/studies/`:
  * `carrier-options-2026-11.md`: Sonnet study; measurements in §3, options in §4, comparison in §5, recommendation in §6, consequences in §7, open items in §8.
  * `carrier-study-astra-2026-11.md`: Astra study; causal intervention in § Root cause, invocation soundness in § Invocation soundness, options in § Options and comparison, package state in § Other package-level state on execution paths.
  * `carrier-crossval-glm-2026-11.md`: cross-validation; root cause in § Root cause, invocation doctrine in § Invocation soundness, comparison in § Comparison table, the adopted hybrid in § Recommendation and first step.
* Plan: `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3a (measurements), § T3-3 (to be updated for the layer order)
* World model study: [world-prototype-2026-11.md](../plans/studies/world-prototype-2026-11.md); model A chosen (see the amendment of 2026-11-05)

## Follow-ups

* **F1, package-level state inventory (tracked, outside the carrier scope).** The carrier fix removes `Chain_State`. The same class of issue remains elsewhere; the inventory is listed in `carrier-study-astra-2026-11.md` § Other package-level state on execution paths and in `carrier-crossval-glm-2026-11.md` § Errors (scope gap). Items: `i18n.adb:33-55` (active translator, locale cache); `diagnostics.adb:256` (`Reported_List`); `help.ads:1017,1025` and `help-builder.ads:182` (live allocation counters); `command-serialization.adb:107-120` (dump buffer and flags); `types-constrained-enumerations.adb:28-38` (alias map, representation settings); `aclida-defaults.ads:87` (`Terminal_Width`); `completion-shells-builtins.adb:146-149` (aliased backend instances); `commands-root_command.adb:144-194, 748-771` (current run, active sinks, parse tree). Items on the callback path must be empty for P-CB; this ADR does not change the others.
* **S1, middleware continuation spike** (§ 4). Blocks E-pull, not layers 1 to 3.
* **T3-5, `Evaluate_All` limited view** (`aclida-cli-prerequisites.ads:153`; the help renderer's limited view). Survives the predicate fix (`carrier-options-2026-11.md` §3; `carrier-study-astra-2026-11.md` § Root cause). Separate work item, not part of this ADR.
* **Prototype `User_Code.World`** (`Abstract_State => (World with External)`) before layer 1 is measured: GNATprove 15.1 acceptance and the flow initialization warning (§ 5).
* **Re-measure layer 1** with the `User_Code.World` contract. No result is claimed until then.
* **Requirements.** LLR updates, for the human to approve (requirements are editable pre-release, traced with `meta.decision`): `llr_7_exit_codes` (the internal-error path for `Callback_Raised`, exit code 3, replacing the re-raise clause); `llr_9_val` and `llr_10_constrained_strings` (validator and string conversion wording); a new LLR for the `Callback_Raised` outcome, traced to ADR-0042 § 3.
* **Measurements to run at each layer:** the flow-mode multiset gate with errors and findings recorded, and the `-k` full-mode exposed-check audit.
* **Checks for P-CB** (§ 2): the inventory re-run per layer, the examples and tests audit (R1), and the review checklist item.
* **Plan update:** `docs/plans/2026-10-31-track3-spark-prep.md` § T3-3 to describe the layer order, the handle design and the boundary entries.

## Consequences by area

**What becomes provable.** The predicate root, once re-measured. The proved core's sequencing after E-pull, which is the Gold-level property. Hooks and middleware after their layers, once measured. Each claim is stated per layer, after its gate.

**What stays outside proof.** The dispatch body (B-CB-1) and the driver (B-CB-2), both listed in the boundary register with trusted declared contracts. User code and its effects: the trust premise of § 2 says they touch only parameters and `World`, and nothing checks that. Termination of user code (R3). Library state reachable from user code, which P-CB checks but GNATprove does not prove.

**AoRTE.** `not null` on the public type and `Pre => not Is_Null` on the dispatch. No index, no capacity, no `Constraint_Error` from a table. `Storage_Error` from the existing `Max_*` vectors is unchanged. `Storage_Error` raised while building the outcome of B-CB-1 propagates (§ 3); it is outside the AoRTE claim of the SPARK units.

**Termination.** SPARK units that call the dispatch cannot claim `Always_Terminates` (§ 2). The Gold termination target of ADR-0003 is therefore kept off the dispatch path, which is the reason for E-pull.

**Propagation of `World`.** `User_Code.World` enters the `Global` contract of each caller of the dispatch, and so of the execution chain above it. This changes the contracts of prerequisites and execution and must be measured (§ 5).

**API stability.** `Handler => Foo'Access` is unchanged. The public type name moves to the `Callbacks` child; code that names `Prerequisites.Predicate_Function` changes to `Predicate_Handle.Callbacks.Predicate_Function` (or the family equivalent). `Require_Predicate` and `Evaluate_All` are in the child `Prerequisites.Predicates` (amendment of 2026-11-05).

**Tests, examples and docgen.** Predicate tests, middleware tests (5 test files) and the `Get_Handler` comparisons change. Docgen call sites change only if a handler is converted (layer 4). Inventory of carrier names: 22 CLI source files, 8 CLI test files, 1 example, 4 docgen source files, 1 docgen test file and 1 docgen script. This is a lexical lower bound, not a change count (`carrier-study-astra-2026-11.md` § Migration and verification plan).

## Verification status

No measurement exists for the design of this ADR. The evidence available is: flow-mode legality of the earlier shapes on the real code (E3, E4, E5), and level-2 proofs of the prototypes (`e1`, `m1`, `p1`, `a1`). No deductive proof of the migrated code exists. The layer gate, the `User_Code.World` prototype, and the P-CB checks are the first real evidence for each layer. Not measured: the performance of the handle path; `r1` (run-time check of access-type `Post` under `-gnata`; not run); the generic formal aspect (`d1`); the wide and `uxstring` back ends, which the handle does not exercise but which have not been run either.
