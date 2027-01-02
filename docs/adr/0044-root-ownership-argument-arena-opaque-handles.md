# Root Ownership, Argument Arena and Opaque Handles

* Status: accepted (human decisions 2026-11-28, KI-051 study § 13)
* Deciders: Project maintainers (human decision D of 2026-11-28 in `workflow/ki-051-root-ownership/BRIEF.md`; answers
  Q1–Q6 of 2026-11-28 in `workflow/ki-051-root-ownership/SYNTHESIS.md` § 13; Q-A and Q-B of 2026-11-29 on the K0
  review); study reviewed to SOUND by Codex Terra (r5, `review-r5-of-synthesis-by-terra.md`)
* Date: 2026-11-29 (Q-A pull mode and Q-B CONOPS 1.4, human decisions 2026-11-29)
* Amends: ADR-0011 (§ Argument_Access Usage: storage of the argument objects and of their values), ADR-0015
  (§ Decision Outcome: representation of a captured handle), ADR-0042 (§ 1, § 4 and the layer-4 amendment: the
  handler carrier and its call), ADR-0043 (§ Decisions: where the occurrence state is stored)
* Constrained by: ADR-0003 (verification ladder, explicit `Off` boundaries), ADR-0006 (`String_Type` only), ADR-0037
  and ADR-0038 (translators, providers and shell backends stay caller-owned references)
* Boundary register: [`docs/proof/boundaries.md`](../proof/boundaries.md) (B-CB-1 amended in K4, B-CB-2 unchanged)
* Requirements: KI-051 (`docs/known-issues.md`); LLRs in `requirements/backlog/llr/` (§ Requirements below)
* Plan: [`workflow/ki-051-root-ownership/PLAN.md`](../../workflow/ki-051-root-ownership/PLAN.md) (sub-lots K2–K8)

## Context and Problem Statement

`New_Root_Command` allocates a root on the heap and returns `Root_Command_Access`; nothing frees it, and the
argument objects a handler captures (`Argument_Access`, `Flag_Access`) are access values into that root. Measured
on 2026-11-28 (`workflow/ki-051-root-ownership/BRIEF.md`, `measurements/`): a root retained 2.7 MiB under the
`standard` backend and 8.8 MiB under `vss`; the test suite builds about 1 400 roots, and under `vss` it exceeded
16 GiB. Lots K1a and K1b (done, `docs/known-issues.md` § KI-051) fixed the size: the registry and the inner vectors
of `Command` grow on demand, and a root now retains 24 250 bytes (`standard`) to 37 772 bytes (`vss`). The leak
remains: no root is ever reclaimed, and the captured handles are raw access values that would dangle if one were.

How does a root own its declaration tree so that it can be reclaimed deterministically, and how does a handler keep
captured handles (ADR-0015) that can neither dangle nor refer to another root, with both properties proved by
GNATprove in SPARK clients?

## Decision Drivers

* AoRTE and the SPARK way (ADR-0003, human rule 2026-11-21): ownership and handle membership must be proved, not
  guarded; no defensive code, no `pragma Assume`.
* Deterministic reclamation: a root and every object it owns are freed by one call, and a SPARK client gets the
  leak check at the end of the root's scope.
* ADR-0015 intent: a handler reads its values through handles captured at declaration, never by name or index.
* ADR-0042: user code is called only behind the documented `Off` dispatch boundary, in the E-pull form.
* Pre-release: breaking the public API is allowed when justified (human decision 2026-11-28).

## Considered Options

* **D, limited owning root with opaque handles (chosen, human decision D 2026-11-28).**
* **A, a public `Free` on `Root_Command_Access`.**
* **B, a controlled root (`Ada.Finalization.Limited_Controlled`).**
* **C, free the roots only in the test harness.**

## Decision Outcome

Chosen option: **D**, because it is the only option whose reclamation and handle safety GNATprove proves: spike 1
(`spikes/ki-051-ownership/`) and spike 2 (`spikes/ki-051-ownership-2/`, r5 `94ec5401`) prove 368 checks with no
unproved check on `standard`, `wide_wide_string` and `vss`, leak checks included.

```mermaid
flowchart TB
   Issuer["Identities<br/>Last_Issued strictly increasing"] -. "Issue" .-> Root
   Root["Root_Command (limited private)<br/>identity, commands, arena, bindings"] --> Cmds
   Cmds["command registry<br/>heap-backed, bounded (K1)"]
   Root --> Arena["Argument_Arena<br/>growing table of owning slots"]
   Arena --> Slot["slot: class-wide object, descriptor, value state"]
   Root --> Rules["owned rule trees (index leaves)"]
   Root --> Bind["owned bindings<br/>Env by value + handler access"]
   Root -. "references, not owned" .-> Ext["providers, translators, shell backends<br/>(caller-owned)"]
   H["Command_Handle, Flag_Handle,<br/>typed Option_Handle / Argument_Handle"] -. "Owns" .-> Slot
```

### 1. The root

1. `Aclida.CLI.Commands.Root_Command.Root_Command` is `limited private`, with
   `Default_Initial_Condition => not Is_Live (Root) and then Is_Reclaimed (Root)`. `Root_Command_Access`,
   `New_Root_Command` and the access factories are removed in K8; until then they form the legacy store (§ 8).

   **1.1 bis** (amendment, human decision A-K3-4, 2027-01-01). `Root_Command` is an untagged limited private type. It
   has no class-wide view and does not support record extension or object-prefixed calls. Call root operations through
   the package, for example `Root.Run (App, …)`. Deriving from `Root_Command` is outside the supported API. Applications
   extend behavior through hooks, bindings and providers.

   GNATprove 16.1 rejected the root's `Default_Initial_Condition` on the tagged type because it calls the primitive
   queries `Is_Live` and `Is_Reclaimed`. On the untagged type, GNATprove accepted the same condition alone and rejected
   it in combination with the store-separation `Type_Invariant`. K3 retains the `Default_Initial_Condition` unchanged.

   In the public 1.0 API, every operation on a root takes `Root` as its first parameter, of type `Root_Command` and mode
   `in` or `in out`. The root parameter is neither `aliased` nor access-valued. Every root query used in a precondition
   has an object form. Section 8 specifies store separation during migration.
2. `Initialize (Root : in out Root_Command; Name : String_Type; Main : out Command_Handle; …)` with
   `Pre => Is_Reclaimed (Root) and then Last_Issued < MAX_IDENTITY` and
   `Post => Is_Live (Root) and then Identity (Root) = Last_Issued and then Owns (Root, Main)`. The other parameters
   are those of today's `New_Root_Command`, except the handler (bound with `Bind`, § 5).
3. `Destroy (Root : in out Root_Command)` is total (no precondition) and frees everything the root owns: the
   command registry, the arena and its argument objects, the rule trees and the bindings.
   `Post => not Is_Live (Root) and then Is_Reclaimed (Root)`. A reclaimed root can be initialized again.
4. The root owns its tree. It references, and never frees, the objects the caller registers and owns:
   providers, translators, shell backends (ADR-0037, ADR-0038).
5. A root is declared and run in one task. The framework already keeps process-wide run state
   (`llr_1_cmd.18`); this is a documented constraint, not a run-time check.

### 2. Root identity

1. A new SPARK package `Aclida.CLI.Identities` (`Abstract_State => Issuer_State`, `Initializes => Issuer_State`,
   `Initial_Condition => Last_Issued = NO_IDENTITY`) issues identities:
   `type Root_Identity is range 0 .. 2 ** 63 - 1`, `NO_IDENTITY = 0`, `MAX_IDENTITY = Root_Identity'Last`.
2. `Issue (Id : out Root_Identity)` has `Pre => Last_Issued < MAX_IDENTITY` and
   `Post => Last_Issued = Last_Issued'Old + 1 and then Id = Last_Issued`. Identities are strictly increasing and
   never reused, so a re-initialized root never accepts the handles of its previous life.
3. Exhaustion is a precondition, never a wrap: a SPARK main discharges it from `Initial_Condition` (spike 2:
   "precondition of main program proved"). `Last_Issued` is ghost.

### 3. The argument arena

1. A new SPARK package `Aclida.CLI.Argument_Arena` holds the argument objects of a root in a heap table of owning
   slots: a pool-specific access to a slot array whose slots hold a pool-specific
   `access Abstract_Argument'Class`. The table grows on demand (4 slots, then doubling) up to the published
   capacity `MAX_ARGUMENTS`; every declaration has the named precondition `Can_Add_Argument (Root)`. The command
   line never sizes the table (KI-045 is about the command-line capacities).
2. Each slot carries a definite **descriptor** (family and bounds, for example `(Integer_Family, First, Last)`) and
   the parsed **value state** in the family's representation: integer families as `Long_Long_Long_Integer` within
   the descriptor's bounds, the string family as `String_Type`, enumerations by position, and the multi-occurrence
   lists of ADR-0043 as one vector per slot. The typed extensions of `Abstract_Argument` keep the declaration data
   and the dispatching behaviour (constraints, defaults, help text); they no longer hold parsed values.
3. `Arena` is the read-only view a handler receives (parameter `Values`). `Decl_View` is its declaration view
   (identity, count, descriptors). `Extends (New, Old)` (same identity, prefix of the descriptors unchanged) is the
   frame of every declaration; `View = View'Old` is the frame of every run.

### 4. Handles

1. Every handle is private: `(Identity : Root_Identity; Index : Positive)`. The projections (`Refers`,
   `Identity_Of`, `Index_Of`) are private; no client branches on them.
2. Handle types: `Command_Handle` (replaces the public `Command_Id` subtype, whose precondition accepts an
   in-range id of another root), `Flag_Handle`, and in each typed generic instance (`Aclida.CLI.Types.Constrained.*`)
   its own `Option_Handle` and `Argument_Handle`. A handle of one instance used with another does not compile.
3. **Membership is data.** `Owns (View, H)`, on a declaration view (`View (Root)` or `View (Values)`), holds when
   the handle has the view's identity, its index is within the count, and the slot's descriptor is the handle
   type's own (`SLOT_DESCRIPTOR` of the instance); `Owns (Root, H)` abbreviates `Owns (View (Root), H)`.
   A membership by tag cannot be written in SPARK (spike 2 README, "Open hierarchy").
4. **`Owns` is public and not ghost (human decision Q6 (b)).** Every operation that takes a handle states `Owns` in
   its precondition, so SPARK clients prove it and `-gnata` checks it; non-SPARK callers can call `Owns` to test a
   handle. One executable function serves both purposes: a ghost twin with the same name and profile is not legal
   Ada, and the descriptor it reads is real data. Without assertions a stale or foreign handle is still an index
   checked against the current table: the read never dangles, but it returns the value at that index of the
   current root (documented semantics; the guide requires `-gnata` in debug builds).
5. Reads go through the view: `Get_Flag (Values, H)`, `Is_Set`, `State`, `Source`, and per typed instance
   `Has_Value (Values, H)` and `Get_Value (Values, H)`, each with
   `Pre => Is_Valid (Values) and then Owns (View (Values), H)` (and `Has_Value` for `Get_Value`).
   The typed conversion is proved from the descriptor's bounds.

### 5. Declaration (human decision Q5: both forms)

1. **Specification value plus `Add_*`.** Each family has a public private-type specification built by a function
   that takes today's factory parameters and defaults (the 61 typed factory profiles keep them): `Make_Flag` returns
   `Flag_Spec`; in each typed instance `Make_Option` returns `Option_Spec` and `Make_Argument` returns
   `Argument_Spec`. `Add_Flag (Root, Owner, Spec, Flag)`, `Add_Option (Root, Owner, Spec, Option)` and
   `Add_Argument (Root, Owner, Spec, Argument)` insert the specification and deliver the handle as `out`. A named
   specification can be reused across sub-commands (commander.js `Option` objects, clap `Arg` values).
2. **In-place shortcuts.** `Add_Flag (Root, Owner, Flag, Long_Name => …, …)` and the typed
   `Add_Option` / `Add_Argument` with the same parameters as `Make_*` build the specification and call the first
   form (cobra `BoolVarP`, click, commander.js `.option`).
3. Contracts of every `Add_*`: `Pre => Is_Live (Root) and then Owns (Root, Owner) and then Can_Add_Argument (Root)`;
   `Post => Extends (View (Root), View (Root)'Old) and then Owns (Root, <handle>)`: every older handle stays owned.
   The cell is initialized before the handle is delivered. `Add_Subcommand (Root, Parent, Name, Child, …)` follows
   the same shape with `Can_Add_Command`.
4. The names above are frozen for K4. K4 starts with the prototype the human asked for (size and copies of
   `String_Type` in a specification per backend); a name change after it is an amendment of this ADR.

### 6. Handlers, bindings and the run

1. A child generic `Aclida.CLI.Commands.Root_Command.Bindings` is instantiated once per handler environment type:
   `type Env_Type is private` (a record of the handles the handler captured) and
   `with function Valid (View : Decl_View; Env : Env_Type) return Boolean` (an expression function over `Owns`;
   not ghost, like `Owns`).
2. `type Handler_Access is not null access procedure (Values : Arena; Env : Env_Type;
   Context : in out Execution_Context) with Pre => Is_Valid (Values) and then Valid (View (Values), Env)`.
3. `Bind (Root, Cmd, Env, Handler)` stores the environment **by value** with the handler access, as an extension of
   the closed class `Abstract_Binding` (private part of the root package, extended only by `Bindings`).
   `Pre => Owns (Root, Cmd) and then Valid (View (Root), Env)`: ownership of the captured handles is proved at
   binding time. `Post => View (Root) = View (Root)'Old`.
4. `Execution_Context` carries no view of the values; `Values` is a separate `in` parameter (review C1).
5. The run follows ADR-0042's E-pull model (human decision Q3 (a)) on the existing libs/cli path: the proved core
   (`Execution_Machine`, `Global => null`, `Always_Terminates`) returns the action and never calls user code; the
   dispatch B-CB-1 (`Handler_Handle.Callbacks.Invoke`, body `Off`) dispatches on the closed binding class with
   `(Values, Env, Context)` and catches any exception into the outcome (callback-error, exit 3); the driver B-CB-2
   (`Execution.Execute_Command`, body `Off`) executes the action and reports the outcome. `User_Code.World` is
   declared and propagates. The public `Run` keeps its overloads, with `Root : in out Root_Command`.
6. Trusted at B-CB-1: that the handler's precondition holds at the call. It is evaluated only with assertions
   enabled; `Bind` proves it for SPARK clients. Built-in handlers (help, version, completion, `__complete`, shortcut,
   `__dump-registry`) are dispatched inside `Run` with the whole root; `Current_Root` is deleted (K4).
7. Hooks, middleware and validators that read arguments receive `Values` and their captured handles through the same
   generic shape (hooks and middleware in K4, validators in K5).

### 7. Handler level and the two dispatch modes (human decision Q-A, 2026-11-29)

Today `Handler_Callback` (`aclida-cli-handler_handle-callbacks.ads:35`) is a library-level access type, so a handler
nested in the main procedure is rejected ("subprogram must not be deeper than access type"), and the README quick
start needs three files (a handle and handler package, its body, the main).

1. **Stored mode (default): the handler stays at library level.** The `Bindings` instance that declares
   `Handler_Access` must be at library level too. A nested instance would declare the `Binding` extension inside a
   subprogram body, which SPARK forbids (SPARK RM 3.9.1: a type extension is declared where its ancestor is), and in
   Ada the allocator that stores it in the root's library-level binding store fails its accessibility check
   (RM 4.8(10.1/3), `Program_Error`). This is the majority practice (cobra `Run`, `command.go:136`; click
   `ctx.invoke`, `core.py:1269`; commander.js `action`, `command.js:557`; oclif, cliffy, picocli `execute`).
2. **Pull mode (added, sub-lot K4c).** An overload of `Run` takes a resolution result as an `out` parameter. It runs
   the same lifecycle as `Run`; where `Run` would call a bound handler it calls none, and the result carries the
   resolved command: `Is_Resolved (R)` holds only when the run reached the handler step of an application command,
   and then `Resolved_Command (R)` is a `Command_Handle` owned by the root. The program compares it with its own
   command handles and calls its own procedure, nested or not, reading the values through the root with the
   contracts of § 4 (`Get_Value (Root, H)`, `Pre => Is_Live (Root) and then Owns (Root, H)`). That call is an
   ordinary proved call: no access type, no `Off` boundary, no trusted `Pre`. A quick start fits in one file
   (practice: clap `match matches.subcommand()`, `clap/examples/git.rs:63`; optparse-applicative `execParser`,
   `Options/Applicative/Extra.hs:114`; picocli `parseArgs` next to `execute`, `CommandLine.java:1551, 2169`).
3. **One semantics.** Pull mode duplicates no parsing, validation or dispatch rule. The stages after the handler
   step (post-handler hooks, the middleware continuation, the finalizers) run before the overload returns, as
   after a handler that returns without changing the context; the program's own call is outside hooks and
   middleware, and the exit status it reports is its own. Built-ins (help, version, completion) are handled by the
   run as in stored mode and give `not Is_Resolved`.
4. `Bind` and the other `Run` overloads stay the default path; the guide presents stored mode first and pull mode
   for small programs and for SPARK mains that want the handler call proved. K4c step 0 settles the exact names of
   the result type and of the root-level reads; a change is an amendment of this ADR.

### 8. Migration

* A root uses at most one argument store at a time (`Legacy_Count = 0 or else Arena_Count = 0`). K3 has no contract for
  this property. It holds in K3 because no public operation inserts into the arena. When K4 introduces arena insertions,
  `Owns` excludes legacy roots on the arena side because they have `NO_IDENTITY`. K4 addresses the converse case of
  legacy insertion on an initialized root through a precondition or a documented constraint until K8.
  Application-allocated objects stay in the legacy store (review F-002). K8 removes that store and its access-based API.
* The sub-lots K2–K8 and their gates are in `workflow/ki-051-root-ownership/PLAN.md`.

### Positive Consequences

* A root and its tree are reclaimed by `Destroy`; SPARK clients get the leak check at the end of the root's scope.
* A captured handle cannot dangle and cannot be used with another root or after re-initialization: statically in
  SPARK clients, `Assertion_Error` under `-gnata` otherwise.
* Handler reads are proved from the handler's precondition; `Bind` proves the captured handles are owned.
* Pull mode (§ 7) gives a one-file quick start and a handler call proved end to end.
* A stray by-value copy of a root is impossible (limited type), which removes the KI-037 stack risk of a copy.

### Negative Consequences

* **Ergonomics.** A handler declares an environment record, a `Valid` function and a `Bindings` instance, and reads
  `Get_Flag (Values, Env.Verbose)` instead of `Verbose.Get_Flag`. In stored mode the handler stays at library
  level (§ 7).
* **Two dispatch modes** to document and test; the program's call in pull mode is outside hooks and middleware.
* **Obligation.** A non-SPARK application must call `Destroy`; a forgotten one leaks one root (harmful in loops).
* **Trust.** Without assertions a misused handle reads a wrong value of the current root (never a dangling access).
* **Migration.** About 5 577 occurrences in 97 test units, 27 examples, the guide and the recordings change
  (study § 5.1); the order of the 1.0.0 plan moves KI-051 before T3-13 and 2b (human decision Q4).
* **Proof scope.** The `Invoke` bodies of the `Bindings` instances join the boundary B-CB-1; `Run` and `Invoke` are
  not `Always_Terminates`.
* **Heap exhaustion** during a declaration raises `Storage_Error`, outside the AoRTE claim (SPARK assumes that an
  allocation succeeds); declarations are bounded by the published capacities.

## Pros and Cons of the Options

### D, limited owning root with opaque handles (chosen)

* Good, because reclamation, membership and freshness are proved (spikes 1 and 2, three backends).
* Good, because no public access value into the tree exists, so nothing can dangle.
* Bad, because every test, example and guide page that declares arguments migrates (K6, K7).

### A, a public `Free` on `Root_Command_Access`

* Good, because the change is small.
* Bad, because every captured `Argument_Access` dangles after `Free`, and two frees of one root are possible:
  neither is provable (Codex Terra opinion, BRIEF.md).

### B, a controlled root

* Good, because reclamation is automatic in Ada.
* Bad, because a controlled type forces the root's private part `SPARK_Mode => Off` (precedent `help-builder.adb`),
  which removes the root from proof, and the handles still dangle after finalization.

### C, free the roots only in the test harness

* Good, because the suite stops leaking.
* Bad, because applications keep leaking and the handles stay raw access values: it hides the defect.

## Requirements

New statements, approved and not implemented, in `requirements/backlog/llr/` (traced when their lot lands, per
`requirements/README.md` § Backlog):

* `requirements/backlog/hlr/hlr_1_cli_commands_backlog.1`: the root lifecycle umbrella under CONOPS 1.4 (leaf
  added by human decision 2026-11-29, Q-B; waived in `requirements/trace_waivers.yaml` until K3, then
  `hlr_1_cli_commands.10`).
* `llr_1_cmd_backlog.1`–`.6`: initialization, argument capacity, single task, call of a bound handler, `Destroy`,
  pull overload of `Run`.
* `llr_4_handler_captured_arg_access_backlog.1`–`.9`: identity never reused, exhaustion, ownership kept across
  declarations and runs, rejection of a handle the root does not own, public `Owns`, reads through `Values`,
  declaration with an `out` handle (both forms), `Bind`, handles of an earlier life failing `Owns`.
* `llr_5_validation_callback_arg_ref_backlog.1`: rules and validators read through `Values` and stored handles.
* `llr_6_execution_context_narrow_backlog.1`: the execution context carries no view of the values.
* The lifecycle statements (`llr_1_cmd_backlog.1`, `.5`, `llr_4_handler_captured_arg_access_backlog.1`, `.2`,
  `.9`) trace to the lifecycle umbrella; the pull overload (`llr_1_cmd_backlog.6`) traces to the execution
  umbrella `hlr_1_cli_commands.3`, which K4c rewords to cover both dispatch modes.
* The implemented statements that these replace carry a `status_note` naming their successor and lot.
* K3 (2027-01-01) moved six of these statements to the traced corpus; each old key stays in its backlog file as
  `retired`, no key is renumbered: `hlr_1_cli_commands_backlog.1` is now `hlr_1_cli_commands.10`,
  `llr_1_cmd_backlog.1` is `llr_1_cmd.80`, `llr_1_cmd_backlog.3` is `llr_1_cmd.81`, and
  `llr_4_handler_captured_arg_access_backlog.1`, `.2`, `.9` are `llr_4_handler_captured_arg_access.8`, `.9`, `.10`.
  `llr_1_cmd_backlog.5` (`Destroy`) stays in the backlog (K5 releases the rule trees) under `hlr_1_cli_commands.10`.

## Links

* Amends: [ADR-0011](0011-polymorphic-argument-hierarchy.md),
  [ADR-0015](0015-ban-name-and-index-lookups-in-handlers.md),
  [ADR-0042](0042-callback-carriers-documented-off-boundary.md),
  [ADR-0043](0043-option-occurrence-state-and-registry-queries.md)
* Study: `workflow/ki-051-root-ownership/SYNTHESIS.md` (§ 1 design, § 2 handles, § 3 SPARK model, § 4 size,
  § 5 plan, § 13 human decisions); inputs `BRIEF.md`, `claude.md`, `codex.md`; reviews `review-of-claude-by-terra.md`,
  `review-of-codex-by-opus.md`, `review-of-synthesis-by-terra.md`, `review-r4-of-synthesis-by-terra.md`,
  `review-r5-of-synthesis-by-terra.md` (SOUND)
* Spikes: `spikes/ki-051-ownership/` (owned trees, leak checks), `spikes/ki-051-ownership-2/` (identities, arena,
  typed generic, bindings, E-pull run; README), `spikes/ki-051-k1-measure/` (retained cost per root)
* Known issue: KI-051 (`docs/known-issues.md`)
* Plan: `docs/plans/2026-11-22-road-to-1.0.0.md` (KI-051 lots), `workflow/ki-051-root-ownership/PLAN.md`
