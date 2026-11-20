# Carrier architectures for SPARK legality, without package state

* Kind: study (input to a decision, not a decision). Sits with the other `étude` documents in `docs/plans/studies/` because it precedes an ADR; `docs/architecture/` is the arc42 description of the system as built.
* Date: 2026-11-04
* Branch: `track3/carrier-architecture-analysis` (off `main` 9317ea9), analysis only: no production code changed.
* Reviews: ADR-0040 (current decision), the layer-1 branch `track3/t3-3-l1-predicate` (commits 3c9362c, 2fdd242), the T3-3a measurement in `docs/plans/2026-10-31-track3-spark-prep.md`.
* Trigger: the review of layer 1 found ADR-0040's admitted `Global => (Input => Table)` contract false (a callback may re-enter `Register`), and the human asked to remove the package-level variable.
* Toolchain: GNATprove 15.1 (FSF 15.0 front end, SPARK 2022 mode), `standard` back end, through `alr exec` in `libs/cli`.

## 1. Summary

**Recommendation: option E, opaque callback handles plus a parameter-only `SPARK_Mode => Off` dispatch layer.** Each callback family (predicate, hook, middleware, handler) gets a *private* handle type declared in a small package whose private part is `SPARK_Mode => Off` and whose full view is the access value itself. SPARK records store the handle. The handle is a plain value: no table, no registry, no protected object, no index to validate, no package variable.

Evidence, all measured on the real `libs/cli` sources in a throwaway extending project (section 3):

| Change on `libs/cli` (scratch only) | errors | FIXED | NEW |
|---|---:|---:|---:|
| Baseline `9317ea9` | 3 150 | - | - |
| Layer-1 branch (protected table, 3c9362c) | 102 | 3 062 | 14 |
| **E3: opaque predicate handle, 3 files, 50 lines** | **102** | **3 062** | **14** |
| **E4: E3 + a one-function equality helper for hooks** | **78** | **3 074** | **2** |

E3 and the layer-1 branch produce the **identical** multiset of 102 errors (compared in both directions: 0 differences). The table, its protected object, `Initializes`/`Part_Of`, `Is_Registered` and the forged-index story buy nothing for the prover.

Four findings change the shape of the problem (section 2):

1. **The root of the cascade is not "access values have no equality".** It is that `Predicate_Function`'s *profile* names `Execution_Context` through a `limited with`, which SPARK cannot analyse. Narrowing the profile alone (no table, no `"="`) already removes 3 062 errors (E6). An access-to-subprogram component in a record is legal in SPARK; only `=` on one is not.
2. **There is another package variable on the carrier path that ADR-0040 does not mention**: `Chain_State` in `aclida-cli-execution.adb:245`, a mutable global in a SPARK-On body that the middleware continuation (`Next`) depends on. It is the cause of `access to subprogram with global effects is not allowed in SPARK` and it is also a thread-safety hole today. Every option must replace it with an explicit chain object (prototype `m1`, proved).
3. **A true contract exists**, and SPARK already enforces most of it for SPARK callers: a callback may change only its parameters. It is assumed, not proved, for non-SPARK callbacks, which is the honest limit of any callback design (section 2.2).
4. The honest contract is cheap **only if the library owns no state the callback can reach**. Option A/B/C/D/E all satisfy that; ADR-0040's table does not.

**ADR-0040: supersede** with a new ADR (decisions 2, "Index guarantees" and "Trust boundary" are replaced; decisions 1 and 3 survive). **Layer-1 branch: redo the 3 table files (about 50 lines replace 180), salvage everything else** (section 7).

## 2. Problem, restated with corrections

### 2.1 What actually blocks legality

Three distinct mechanisms hide behind "carrier types". They have different fixes, which is why one uniform "store an index" story over-solved the first and under-explained the others.

| # | Mechanism | Where | Evidence | Fix menu |
|---|---|---|---|---|
| M1 | A type used as a record component or generic actual is illegal because its profile names a type seen only through `limited with` | `Predicate_Function` (`aclida-cli-prerequisites.ads:57`), cycle `Context -> Command -> Prerequisites -> Context` | E6: narrowing the profile alone: 3 150 to 102 | hide the profile (opaque handle), narrow the profile, break the cycle |
| M2 | `=` on an access value inside a SPARK expression or an instantiated generic | `Hooks_Equal` (`aclida-cli-hooks.ads:273-275`, 12 errors) | E4: one Off helper clears all 12 | user-defined `"="` with an Off body, or compare ids, or opaque handle |
| M3 | `'Access` of a subprogram with global effects | `Execute_Next_In_Chain'Access`, because of `Chain_State` | `execution.adb:245,335`; proto `m1` | explicit chain object instead of a package variable |

The 1 047 messages "`record component type whose primitive equality is not in SPARK`" are a **downstream symptom** of M1: `Command` stores a `Prerequisite_Vector`; the vector instantiation fails because its element type is illegal; so the vector's equality is "not in SPARK". With the profile narrowed (E6) they disappear although `Prerequisite_Definition` still stores a raw access value.

This corrects the premise in KI-039, ADR-0040 and T3-3a ("a record that stores an access-to-subprogram value has no primitive equality in SPARK, so every record containing one is illegal"). Evidence from the prototypes:

* `b1`: a record with `not null access` components, contracted, is legal; flow clean.
* `b2`: the same record with a user-defined `"="` as element of `Formal.Vectors` (default `"="`) is legal.
* `b3` (control): the same record *without* user `"="` as a `Formal.Vectors` element: `"Eq_Reflexive" is not allowed in SPARK (due to equality on access types)` (the generic's own equality lemmas call `=` on the element). A record that contains the user-`"="` record uses the user equality and is legal. A raw `A = B` on access values: `equality on access types is not allowed in SPARK`.
* `e1`: a private type with `SPARK_Mode => Off` full view that is an access type is a legal component, element and equality operand (`L.H = R.H` and predefined `=` of enclosing records).

### 2.2 What a true contract looks like

A call to a user callback leaves the proved world. Four facts decide what can honestly be said about it.

1. **SPARK itself assumes a frame for every access-to-subprogram call**: no global effects, `in out` parameters only. It enforces it where it can see the target: taking `'Access` of a SPARK-On subprogram with a global write is rejected (`b4`: `access to subprogram with global effects is not allowed in SPARK`).
2. **Contracts on the access type are real**: `Pre`/`Post` may be written on `access procedure` types (`Global` may not: `b1`: `incorrect placement of aspect "Global"`). A SPARK caller must establish the `Pre` and may use the `Post` (`b4`: a second call in `Run_Twice` fails its precondition because the `Post` is `>=`, not `=`). `Foo'Access` is checked against them (`b4`: `postcondition of source might not be strong enough to imply postcondition of target`).
3. **None of this is enforced for callbacks in `SPARK_Mode Off` code**, which is where most CLI handlers live (they do I/O). For them the frame is an obligation on the registrant, not a proved fact. This is true of every design below, including tagged and generic ones (C1: the overriding check `"G" is an In_Out of overriding subprogram, but it is not an Input of overridden subprogram "Run" (SPARK RM 6.1.6)` only fires for SPARK overriders).
4. **The contract is only honest if the library owns no mutable state the callback could corrupt.** ADR-0040's contract failed exactly here: `Evaluate` reads the library's own `Table`, and a callback can call `Register`, which writes it.

Trust ladder used in this study:

| Level | Meaning | Applies to |
|---|---|---|
| T0 proved | GNATprove proves it | the SPARK core: ordering, `Chain` bookkeeping, AoRTE of the records |
| T1 checked at registration | the registrant is SPARK-On, GNATprove checks `Foo'Access` against the profile contract | SPARK callbacks, options B and C |
| T2 admitted, parameter-only | the Off dispatch body states "modifies only its parameters, returns normally"; reviewed and tested; the registrant is responsible | non-SPARK callbacks, every option |

T2 is unavoidable. What is avoidable, and what ADR-0040 lacks, is T2 about *library-owned state*. The rule used to judge the options: **a T2 contract may say what a callback does to its parameters; it may never say anything about state the library owns.**

### 2.3 Package state audit on the carrier path

`grep` over `libs/cli/src` (approximate: package-level object declarations, not an exhaustive flow report):

* `aclida-cli-execution.adb:245` `Chain_State` (SPARK-On body; save/restore on exit; not task-safe). **On the carrier path.**
* `aclida-cli-commands-root_command.adb:144-194, 748-771`: `Current_Run`, `Run_In_Progress`, `Current_Root`, `Current_Parse_Tree`, `Active_Stdout`, ... (Off body, outside the proof; not carrier).
* `aclida-cli-help.ads:1025` `Live_Merged_Lists` (SPARK-visible spec state, the E0005 in the T3-3a floor; not carrier).
* `aclida-cli-command-serialization.adb:107-116`, `aclida-cli-completion-shells-builtins.adb:146-149`: Off or backend singletons.

Only `Chain_State` has to disappear for the carrier mechanism to be state-free. The rest is out of scope here but is the same class of issue and worth one tracking item.

## 3. Method and evidence

All GNATprove runs go through `cd /home/heziode/workspaces/aclida-next/libs/cli && alr exec -- gnatprove ...` (main checkout read-only, at the same commit 9317ea9). Two kinds of experiment:

**Real-code experiments** (numbers below). An extending project replaces only the units under test; nothing in any checkout is modified:

```
project Ext extends "/home/heziode/workspaces/aclida-next/libs/cli/aclida_cli.gpr" is
   for Source_Dirs use ("ovr");              --  overriding units only
   for Object_Dir use "obj"; for Library_Dir use "lib"; for Library_Name use "aclida_cli_ext";
end Ext;
```
```
alr exec -- gnatprove -P /tmp/carrier-proto/real/ext.gpr --no-subprojects -k --mode=flow -j0 \
     --output=oneline --report=fail          # 12-29 s warm, same switches as tools/prove.sh cli -- -k --mode=flow
python3 -I cmp.py before.txt after.txt       # multiset of `error:` lines, positions erased
```
`cmp.py` counts `error:` lines only (the T3-3a tables also count medium checks; T3-3a's 107 for layer 1 = 102 errors + 3 `Always_Terminates` + 2 `limited with` spike artefacts, which this method does not see). The baseline reproduces 3 150.

| Run | Change | errors | FIXED | NEW | flow data deps / total checks |
|---|---|---:|---:|---:|---|
| E0 | baseline | 3 150 | - | - | 310 / 3 529 |
| E1 | user `"="` on `Prerequisite_Definition` (body Off) only | 3 150 | 0 | 0 | - |
| E6 | `Predicate_Function` profile narrowed (stand-in parameter), original equality | 102 | 3 062 | 14 | - |
| E2 | E6 + user `"="` | 102 | 3 062 | 14 | - |
| E3 | opaque `Predicate_Handle` (private part Off) + Off `Callbacks` child | 102 | 3 062 | 14 | 436 / 4 009 |
| E5 | layer-1 branch 3c9362c (protected table) | 102 | 3 062 | 14 | 436 / 4 009 |
| E4 | E3 + `Callbacks_Equal` Off helper behind `Hooks_Equal` | 78 | 3 074 | 2 | 464 / 4 086 |

`cmp.py E5 E3` and `cmp.py E3 E5`: 0 FIXED, 0 NEW both ways. The 14 NEW of E3 are: 12 `equality on access types` in `aclida-cli-hooks.ads` (M2), `"Evaluate_All" is not allowed in SPARK` and `access to subprogram with global effects` in `aclida-cli-execution.adb` (M3 and T3-5). E4 clears the 12; the 2 left are M3 and T3-5.

The 78 left after E4, by file: `root_command.ads` 30 and `.adb` 7 (`Unbounded_Vectors` over object-access elements), `parsing-parser.adb` 9, `prerequisites.ads` 8 (the `limited with` views of `Evaluate_All`, T3-5), `help-renderer.ads` 8, `execution.adb` 7 (including the 2 NEW: M3 and `Evaluate_All`), `completion-shells-arguments.ads` 7, `parsing-lexer.adb` 2. None but the `execution.adb` pair is a callback carrier.

**Prototypes** (`/tmp/carrier-proto/<name>`, minimal `proto.gpr` with `sparklib.gpr`; sources condensed in appendix A). Messages from `spark-lemmas-*` instantiations in `sparklib` itself are filtered.

| Proto | Question | Result |
|---|---|---|
| `b1` | contracted `not null access` in a record | legal, flow clean; `Global` aspect refused on access types |
| `b2` | user `"="` on the record, default `"="` in `Formal.Vectors` | legal |
| `b3` | control without `"="`; raw access equality; `not null` element | errors as in 2.1; **warning in the generic body**: `null-excluding component "H" of object "Temp" must be initialized` + `Constraint_Error will be raised at run time` (any element type with a `not null` access component) |
| `b4` | call through a contracted access type; `'Access` checks | `Pre` checked, `Post` used; `'Access` checked for LSP and for global effects |
| `c1` | tagged handlers with class-wide contracts in `Unbounded_Vectors` | legal, `Dispatch` proved (the one finding is an overflow in my own `Post`); `Global'Class` does not exist in this GNATprove (`aspect "Global" does not permit attribute here`); needs `Elaborate_Body` (`E0003`); `Formal.Holders` is `private generic`, unusable |
| `a1` | per-application registry, opaque `Registry` (private part Off), index handles | proved at level 2; needs the `Registry` in its own package: instantiating `Formal.Vectors` in the same package fails with `premature use of type with private component` (the T3-3a failure) |
| `a2` | the same without a user `"="` on `Registry` | still legal (opaque equality) |
| `d1` | generic dispatcher over a formal `Run (Id, C)` with contracts | legal; the generic is **re-analysed per instantiation** (`precondition might fail, in instantiation at d1-app.ads:10`) |
| `e1` | opaque handle (private part Off), `=` on it, `limited with` cycle | proved at level 2, 0 findings |
| `m1` | middleware chain as explicit object, user code called only from an Off child | one honest finding, fixed with a rely/guarantee `Post`; all proved at level 2 |
| `p1` | sans-IO state machine: the core returns an `Action`, an Off driver runs it | proved; "the handler is requested only after every predicate succeeded" is a `Post` |
| `r1` | does GNAT check an access type's `Post` at run time under `-gnata`? | **not run**: the shell allowlist blocks executing a freshly built binary; unverified |

## 4. The options

Common notation. "Cascade" refers to the T3-3a measurement: the predicate is the root (3 062 of 3 150); hooks, middleware and handler follow. "Keeps `Foo'Access`" means the user still writes `Handler => Foo'Access` where `Foo` is a library-level subprogram, with a `not null` access type.

```mermaid
flowchart LR
  subgraph cycle["Why the predicate is special"]
    CTX["Context<br/>(Execution_Context)"] --> CMD["Command"]
    CMD --> PRE["Prerequisites<br/>Prerequisite_Definition.Predicate"]
    PRE -. "profile names Execution_Context<br/>via limited with: not SPARK" .-> CTX
  end
```

### Option A: per-application registry (indices, explicit object)

**Idea.** The callbacks live in a `Registry` component of the application (`Execution_Engine`, owned by `Root_Command`). Records store `Handler_Id`/`Predicate_Id` indices. Dispatch is `Invoke (Registry, Id, Context)` taking the registry as an `in` parameter; `Register (Registry : in out; Callback; Id : out)`.

**Legality.** Same as layer 1: records hold an integer. Measured for the table variant (E5: 3 062 FIXED); the per-application variant has the same record shape, so the FIXED set is **inferred**, not measured. Prototype `a1` proves the registry mechanics: `Is_Registered (R, Id)` as `Pre` of `Invoke`, `Register` `Post`, opaque `Registry` as a record component and `Formal.Vectors` element (`a1`, `a2`).

**Calls and true contract.** `Invoke (R : Registry; Id; C : in out Ctx) with Global => null, Pre => Is_Registered (R, Id)`. The callback cannot reach `R` through its parameters, so the T2 contract talks only about `C`. A callback that reaches the engine through a user-created global pointer breaks the contract, as in every option.

**AoRTE.** Null: impossible (full view `not null`). Invalid index: a `Pre`, provable from `Register`'s `Post` inside one registry; **an id from registry R1 used on R2 is a silent wrong call** unless a generation tag is added (extra field, extra proof). Capacity: unbounded `Ada.Containers.Vectors` in the Off part, or a bounded array with a `Pre` on `Register`; `Storage_Error` remains.

**Task safety.** No shared state. A registry is mutated only by its owner, so concurrent `Register` on one registry is a user race, as for any container.

**API.** Keeps `Foo'Access` via an Off overload of the attach operations. `Registry` must be threaded to the evaluation sites (`Evaluate_All (Command, Context)` has no engine today: add a parameter).

**Migration.** New: a registry package per family (or one generic), `Register` calls in every `Attach_*`/`Register_*` of `Execution`, `Hooks`, `Root_Command`; `Evaluate_All` signature; the docgen call sites; tests that compare `Get_Handler (...) = Foo'Access`.

**Proof cost.** Low; `Is_Registered` bookkeeping adds one precondition to every dispatch and one `Post` to every registration, plus the cross-registry hazard.

**Verdict.** Correct and legal, but it keeps the index indirection that nothing needs (see E): same FIXED set, more moving parts than a handle, and a hazard (wrong registry) the handle does not have. Useful only if records must be **serialisable or enumerable by id** (the command-IR dump does not need it: it dumps names, not callbacks).

### Option B: contracted access-to-subprogram types stored directly

**Idea.** Keep `access procedure` types in SPARK specs, add `Pre`/`Post`, store them in records, give each carrier record a user-defined `"="` (or compare ids) where equality is needed.

**What GNATprove 15 allows.** All of: declare the types in a SPARK spec with `Pre`/`Post` (`b1`); store them in records (`b1`); use the record as `Formal.Vectors` element when it has a user `"="` or is nested in one that does (`b2`, `b3`); call through them, with `Pre` checked and `Post` assumed (`b4`); check `Foo'Access` against the contract for SPARK-On targets (`b4`). It does **not** allow a `Global` aspect on the type, `=` on access values, or `'Access` of a subprogram with global effects (`b1`, `b3`, `b4`).

**Legality and cascade.** Handlers: legal today, no change needed once the predicate is fixed (T3-3a E12). Hooks: M2, 12 errors, cleared by one helper (E4; the helper must compare the three access fields in an Off body, or ids). Middleware: M3, needs the chain object. **Predicate: cannot be applied as is**: the profile names `Execution_Context` through a `limited with`. E1/E6 show it: a user `"="` changes nothing (3 150); changing the profile does (3 062 FIXED). B therefore needs the cycle broken: a profile over a cycle-free view type (for example a `Predicate_View` of metadata, command id and path declared before `Command`), which narrows what predicates can see (public API change) and must be designed.

**Calls and true contract.** SPARK calls `Callback (Context)` directly and assumes the type's `Pre`/`Post` and no global effects. T1 for SPARK callbacks, T2 for the rest. No Off dispatch body is needed.

**AoRTE.** Components must be **nullable** if they are elements of a formal vector: a `not null` component makes the generic's own `Temp : Element_Type` unelaboratable (`b3` warning, `Constraint_Error` at run time; compile-time warning only, not executed here). Then `Pre => Callback /= null` as today.

**Task safety.** Pure values. Task-safe once `Chain_State` is gone.

**API.** Keeps `Foo'Access`. Unlike E, **SPARK users can register callbacks from SPARK code** and get contract checking (T1).

**Migration.** Smallest for handlers and hooks (a helper, a few preconditions); the predicate profile change touches `Prerequisites` and every predicate in user code and tests (3 test files, 1 source pair).

**Proof cost.** Lowest: no extra units.

**Verdict.** Best for the non-cyclic families, **blocked for the predicate** unless the profile is redesigned. Its one real advantage over E (T1 for SPARK registrants) is of limited value for a framework whose registration API (`Root_Command`) is Off anyway.

### Option C: tagged handler objects with class-wide contracts

**Idea.** `type Handler is abstract tagged ...; procedure Run (H : Handler; C : in out Ctx) is abstract with Pre'Class, Post'Class`. Stored as `Handler'Class` in `SPARK.Containers.Formal.Unbounded_Vectors`.

**What GNATprove 15 allows** (`c1`): class-wide contracts with LSP checks (proved); an `Unbounded_Vectors` instance over `Handler'Class` (legal); dispatching calls assuming `Pre'Class`/`Post'Class`; overriding frames checked per SPARK RM 6.1.6 (the `G` write was rejected). It does **not** allow `Global'Class`, indefinite holders (`Formal.Holders` is a private generic), or `Foo'Access`.

**Cascade.** Not measured on `libs/cli`. The predicate cycle returns: an abstract primitive taking `Execution_Context`, in a type stored in `Command`, is the same cycle. **Inferred**, not tested: the same limited-view failure.

**Calls and true contract.** Dispatching call; T1 for SPARK overriders (strongest of all options, frame included), T2 otherwise.

**AoRTE.** Index into the vector: `Pre`. Deep copy of class-wide elements on every `Command`/`Context` copy (`Context` holds a `Command`): allocation on each copy, `Storage_Error`.

**API.** **Cannot keep `Foo'Access`.** Users define a type and an overriding per handler; the legacy style needs an adapter type that stores an access value, which is E again. Largest user-visible change.

**Migration.** Every use of a carrier: the type names occur in 13 files for handlers, 9 for hooks, 8 for middleware and 3 for predicates across `libs/*/src`, tests, examples and docgen (grep, files not call sites), plus all user code.

**Proof cost.** Highest: class-wide reasoning, ownership of the vector storage.

**Verdict.** The most expressive contracts, the worst fit: it needs the same cycle break as B, changes the idiom, and costs allocation. Not recommended.

### Option D: compile-time binding through generics

**Idea.** The library stores plain ids; dispatch is a generic with formal subprograms instantiated once per application (`d1`): `generic with procedure Run (Id : Handler_Id; C : in out Ctx) ...`. The user writes one `case Id is` dispatcher; no access values exist.

**What GNATprove 15 allows** (`d1`): contracts on generic formals, checked **per instantiation**; the instance sees the formal's `Pre`/`Post`. An actual with global effects: **not tested**, expected to be rejected (unverified).

**Cascade.** Eliminates the carrier access values completely (no M1, no M2, no M3 once the chain is explicit). Not measured on `libs/cli`.

**Calls and true contract.** Fully static. If the user's dispatcher is SPARK, the whole call tree is **proved end to end**: the only option with no T2 at all for SPARK users.

**AoRTE.** An id with no `case` branch is a compile-time error for an enumeration, a `when others` for a number.

**Task safety.** Trivially: no state, no indirection.

**API.** **Cannot keep `Foo'Access`**; commands name a handler id. Scaling: the generic must be visible where `Execute_Command` runs, so `Execution`, `Root_Command` (8 600-line body) and everything above it become generic or take the instance, instantiated in every application: compile time and code size grow with the number of applications, and proofs are repeated per instance (`d1`).

**Migration.** The public architecture changes shape: `Root_Command` generic, every example and test re-instantiated.

**Proof cost.** Per instantiation, for the whole call tree.

**Verdict.** Strongest assurance, prohibitive reshape of a 118-unit library. Keep as a **future profile** for an application that wants end-to-end SPARK, not as the carrier design.

### Option E: opaque handles plus a parameter-only Off dispatch layer (recommended)

**Idea.** For each callback family one small package pair:

* `<Family>_Handle` (SPARK-On spec, private part `SPARK_Mode => Off`): `type Handle is private; No_Handle; Is_Null`. The full view is the (nullable) access-to-subprogram type, with the cyclic profile hidden in the Off part.
* `<Family>_Handle.Callbacks` (Off, `limited with Context`): the **public** `not null access` type users pass `Foo'Access` to, `To_Handle`, `Evaluate`/`Invoke`.
* SPARK records store `Handle`; SPARK units call a thin SPARK-spec dispatch procedure whose body is Off and is the **only** place user code is called.

```mermaid
flowchart TD
  U["User code: Foo'Access"] --> CB["Callbacks (Off)<br/>public not null access type<br/>To_Handle, Invoke"]
  CB -->|"To_Handle"| H["Handle (SPARK spec, Off private part)<br/>value: the access itself"]
  H --> REC["SPARK records store Handle<br/>Prerequisite_Definition, Hook_Entry,<br/>Handler_Entry, Chain"]
  REC --> CORE["Proved core: ordering, Chain bookkeeping, AoRTE"]
  CORE -->|"Invoke (H, Context)<br/>Global => null, Pre not Is_Null"| D["Dispatch bodies (Off)<br/>one line each: H.all (Context)"]
  D -.->|"only call of user code"| U
```

**Legality and cascade.** Predicate: **measured**, E3 (3 062 FIXED, identical multiset to the table variant). Hooks: E4 (M2 cleared by an Off equality helper; with a handle the helper disappears, `L.Hook = R.Hook` is opaque handle equality, legal in SPARK, `e1`, so the full-payload equality of A7 N6 / opaque:F24 is kept verbatim). Middleware: prototype `m1` (below). Handler: legal already; a handle is for uniformity only.

**Calls and true contract.** `Invoke (H : Handle; Context : in out Execution_Context) with Global => null, Pre => not Is_Null (H)`, no `Post` beyond what the type guarantees. This is T2 and it speaks only about parameters. For the chain, a rely/guarantee pair: `Proceed` has `Post => Next.Activation = Next.Activation'Old` (proved), the Off `Call_Middleware` states the same for the callback; true because a middleware can reach `Next` only through `Proceed` (`m1`: without it the prover reports `range check might fail ... call at line 22 should mention Next in a postcondition`, with it everything is proved at level 2).

**Middleware design (M3).** `Middleware_Procedure` takes `Next : in out Chain` instead of `Next_Procedure`; `Chain` is the former `Chain_State` as an explicit value (snapshot of applicable handles, cursor, consumed flags, activation), created on the stack by `Run_Middleware_Stage`. A nested chain inside one run (a nested `Execute_Command`; a nested public `Run` is rejected, ADR-0013, and the 2026-11-20 decision drops full re-entrancy) gets its own `Chain`: the save/restore of the global (A15, N5) is no longer needed, and the data race disappears. Middleware authors write `Proceed (Next, Context)` instead of `Next (Context)`. The API of middleware is internal to `Execution` and tests today (no `Root_Command` entry point), so the break is 5 test files.

**AoRTE.** Null: `Pre`. Index: none. Capacity: none beyond the existing `Max_*` of the vectors. Exceptions from user code: the Off dispatch body should convert `others` into a status (project convention: results, not exceptions) so no exception crosses SPARK frames; not prototyped, **unverified**.

**Task safety.** All values, no package state; each task owns its `Engine`, `Context` and `Chain`. Task-safe by construction once `Chain_State` is gone, which is stronger than ADR-0040's protected object (which also needed "a handler must not re-enter the table").

**API.** Keeps `Foo'Access` and `not null`. The type's name moves to the `Callbacks` child (for example `Prerequisites.Callbacks.Predicate_Function`); the two spellings the tests use (`Require_Predicate (Foo'Access)`, `Get_Handler (...) = Foo'Access`) need `Callbacks.Is_Same`/`Evaluate` in place of raw access comparison. `Require_Predicate` is declared `SPARK_Mode => Off` (a builder SPARK code never calls). Unlike B, a SPARK-On user cannot register a callback from SPARK code (the registering types are Off); the framework's registration surface is already Off.

**Migration, measured on E3/E4.** Predicate: 3 new files (50 lines) and 19 changed lines in `Prerequisites`. Hooks: 11 lines. Middleware: `execution.ads/.adb` plus 5 test files. Handler: none required. docgen: none unless the handler is converted.

**Proof cost.** Lowest of the options that hide the access: no table, no `Initializes`, no `Is_Registered`; flow 12-29 s.

**Variant E-pull (sans-IO), prototype `p1`.** The proved core never calls user code: `Next_Action (Machine, Action)` returns "evaluate this predicate" / "run this handler" / "stop", an Off driver loop executes the action and calls `Report`. Property proved: the handler is only requested after every predicate reported success. **No T2 contract exists at all** for the prerequisite/handler sequence, because SPARK never calls out; the driver is 20-40 Off lines whose only duty is to execute the action and report the result. Middleware around-advice needs a nested call, so `Proceed` remains an Off driver entry point (push) there. Recommended as the *second step* once E push is in: it turns the main execution path from T2 into T0 plus a tiny reviewed driver.

**Verdict.** Recommended.

## 5. Comparison

Measured = on `libs/cli`; proto = on a prototype; inferred = by argument from a measured shape; unverified = not tested.

| | A registry | B direct access | C tagged | D generics | **E opaque handle** |
|---|---|---|---|---|---|
| Package state | none | none | none | none | **none** |
| Predicate cascade (3 062) | inferred (= table shape) | **blocked** until profile redesign (E6 measured with stand-in) | inferred blocked (same cycle) | removes, unmeasured | **measured (E3)** |
| Hooks equality (12) | ids, inferred | measured helper (E4) | by construction | n/a | measured helper (E4); handle `=` makes helper unnecessary (proto `e1`) |
| Middleware (`Chain_State`) | chain object needed | chain object needed | chain object needed | chain object needed | **chain object, proved (`m1`)** |
| True contract | T2, params only | T1 for SPARK callers, T2 else | T1 incl. frame for SPARK overriders, T2 else | T0 for SPARK actuals | T2, params only; T0 on the sequence with E-pull |
| Callback reaches library state | no (registry not a parameter) | no | no | no | no |
| AoRTE | `Pre` on id; wrong-registry hazard; capacity | nullable component + `Pre`; `not null` element trap (`b3`) | allocation, `Storage_Error` | compile-time | `Pre not Is_Null`; no index, no capacity |
| Task safety | per registry | values | values (deep copies) | static | values |
| Keeps `Foo'Access` + `not null` | yes (Off overload) | yes | **no** | **no** | **yes** |
| SPARK user can register in SPARK code | no | **yes** (T1) | yes | yes | no |
| Migration (files) | registries per family, plumbing, tests | small, except predicate profile (public API) | all handlers, hooks, tests, examples | `Root_Command` generic, everything | 3 new + 2 changed (predicate), hooks 1 helper, chain: 2 + 5 tests |
| Proof cost | low + id bookkeeping | lowest | highest | per instantiation | low |
| Evidence | proto `a1`,`a2` | proto `b1-b4`, real E1/E4/E6 | proto `c1` | proto `d1` | **real E3/E4/E5, proto `e1`,`m1`,`p1`** |

## 6. Recommendation

Adopt **E with the opaque handle for the four callback families**, in the layer order already agreed, each layer gated by the FIXED/NEW multiset:

1. **Predicate** (the root, 3 062): `Predicate_Handle` + `Callbacks`. Measured: E3.
2. **Hooks** (M2): keep `Hook_Entry`'s full-payload equality; with `Hook_Handle` the comparison is opaque handle equality. Measured with the helper: E4 (3 074 FIXED, 2 NEW).
3. **Middleware** (M3): the explicit `Chain` replaces `Chain_State`. Proved in `m1`; to be measured on the real code.
4. **Handler**: legal as is; convert for uniformity when convenient, not required by any finding.
5. **E-pull** for `Execute_Command` once 1-3 are in: the sequence prerequisite → hooks → handler as a proved state machine (`p1`) with an Off driver.

Why E rather than B (the strongest rival): B cannot fix the root without a public API change (the predicate profile), and its main benefit, T1 for SPARK registrants, applies to a registration surface that is Off. Why not A: it adds an index and a registry that the prover does not need and that create a wrong-registry hazard. C and D change the idiom or the architecture for assurance the framework does not require today.

Residual trust, to be stated in the new ADR:

| # | Residual | Level | Mitigation |
|---|---|---|---|
| R1 | A non-SPARK callback modifies SPARK-visible state other than its parameters (for example, through a global pointer to the executing `Root_Command`) | T2 | the library owns no such state after `Chain_State`; document "a handler must not mutate the `Root_Command` that is executing it"; SPARK callbacks are checked (T1) |
| R2 | A callback raises | T2 | the Off dispatch body traps `others` and returns a status; **unverified** |
| R3 | A callback does not terminate | T2 | `Always_Terminates` on dispatch stays assumed; documented |
| R4 | The Off dispatch bodies and `To_Handle` conversions | reviewed | one line each, tested per family |

## 7. Consequences

### 7.1 Layer-1 branch (`track3/t3-3-l1-predicate`, 3c9362c and 2fdd242)

3c9362c touches 16 files (589 insertions, 30 deletions): 5 under `libs/cli/src`, 4 test files, the LLR file, the tech-spec, the migration map, the `.pot`, and the baseline commit 2fdd242 on top.

**Salvage:**

* The measurement and its gating: 3 062 FIXED is identical (E5 vs E3), so 2fdd242 (baseline update) stays valid **after re-measuring**, because the units analysed are the same. Re-run `tools/prove.sh cli -- -k` on the new code to refresh the 59 NEW and the exposed-check audit (`workflow/t3-3/layer1-new-audit.md`: its 17 "next layer" and 42 "exposed" classifications should carry over unchanged).
* The `Require_Predicate` Off overload and the `not null` public type (they move into `Callbacks`).
* The behavioural predicate tests in `aclida_cli_prerequisites_tests` (registration order, short-circuit, name, `Spark_Compatible`), minus the lines that go through `Register`/`Is_Registered`.
* The LLR, tech-spec and migration-map edits, **reworded**: they describe an index and `Register`; they must describe a handle and `To_Handle`.
* `po/aclida_cli.pot`: regenerate, do not carry over.

**Redo:**

* `Predicate_Index` and `Predicate_Index.Table` (5 files, 241 lines added; about 180 of them are the table, the protected object, `Initializes`, `Is_Registered`, deduplication and the forged-index prose) become `Predicate_Handle` and `Predicate_Handle.Callbacks`: 3 files, 50 lines (E3).
* Delete `aclida_predicate_index_table_tests` (190 lines: register, deduplicate, forged index, growth). Replace with a short handle test: round trip through `To_Handle`/`Evaluate`, `Is_Null`, equality of two handles made from the same `'Access`.
* Drop the `Initializes`/`Part_Of` follow-up of ADR-0040: there is no state.

### 7.2 ADR-0040: supersede

An amendment cannot keep the decision coherent: the Decision Outcome point 2 (unbounded table in a protected object), "Index guarantees", "Trust boundary" (admitted `Global => (Input => Table)`), the `Initializes`/`Part_Of` follow-up and the negative consequence about shared package state all go. What survives and must be restated: public API keeps `Foo'Access` with `not null`; root-first layer-by-layer delivery measured by multiset; no `pragma Assume` (ADR-0003). Proposed new ADR (number assigned by the maintainers, 0042 if free) records: the three mechanisms M1-M3 (correcting the "no primitive equality" premise), the trust ladder T0-T2 and the rule "a T2 contract speaks only of parameters", the opaque handle with Off private part and Off `Callbacks` child, the explicit `Chain`, and the residual trust table. Mark ADR-0040 `superseded by` it; update the T3-3 section of the Track 3 plan and KI-039's wording ("record component type whose primitive equality is not in SPARK" is a downstream symptom).

## 8. Not verified, and open questions

* **Not run**: any compile or test of the migrated code. Experiments are `gnatprove --mode=flow` runs on extending projects (phase 1-2 compile the SPARK closure; the whole library was not built, tests and examples were not migrated). Only the `standard` back end was used; the handle has no string content, so the wide/`uxstring` traps do not apply, but this was not run.
* **Proof mode**: the T3-3a "42 exposed" findings arise in `-k` full mode; E3/E4 were measured in flow mode. The unit set analysed is identical between E3 and E5, which makes the exposed set identical by construction, but it was not re-run.
* **Option A, C, D at scale**: prototypes only; their FIXED sets are inferred.
* **`not null` element trap** (`b3`): compile-time warning in the instantiated generic body; the run-time exception was not executed.
* **Access-type `Post` at run time** (`r1`): not run.
* **Generic actual with global effects** (D): not tested.
* **Re-entrancy rule R1**: whether the library's own examples ever mutate the executing `Root_Command` from a handler was not audited.
* **Predicate profile (B and any narrowing)**: what a cycle-free view should contain (metadata, command id, path?) is undesigned; E does not need it.
* **Open for the maintainers**: (1) E-pull as a follow-up item or part of T3-3; (2) whether R2 (exceptions out of callbacks) is trapped to a status or documented; (3) tracking item for the non-carrier package state of section 2.3.

## Appendix A: prototype sources (condensed)

`e1`, the opaque handle with a `limited with` cycle (proved at level 2, 0 findings):

```ada
--  Off: public API type (users keep Foo'Access)
limited with E1_Ctx;
package E1_Callback with SPARK_Mode => Off is
   type Handler_Procedure is not null access procedure (C : in out E1_Ctx.Ctx);
end E1_Callback;

--  SPARK spec, Off private part: the handle IS the access value
limited with E1_Ctx;
package E1_Handle with SPARK_Mode is
   type Handle is private;
   No_Handle : constant Handle;
   function Is_Null (H : Handle) return Boolean;
private
   pragma SPARK_Mode (Off);
   type Handle is access procedure (C : in out E1_Ctx.Ctx);
   No_Handle : constant Handle := null;
   function Is_Null (H : Handle) return Boolean is (H = null);
end E1_Handle;

--  SPARK record, full-payload equality including the handle, as Formal.Vectors element
function Same (L, R : Hook_Entry) return Boolean is (L.Prio = R.Prio and then L.H = R.H);

--  child: the only place the callback is called
procedure Invoke (H : Handle; C : in out E1_Ctx.Ctx)
  with Global => null, Pre => not Is_Null (H) and then C.Count < Natural'Last,
       Post => C.Count >= C.Count'Old;   --  body: SPARK_Mode Off, H.all (C)
```

`E3` on the real code: `aclida-cli-predicate_handle.ads` (same shape as `E1_Handle`, profile `(Context : Aclida.CLI.Context.Execution_Context) return Boolean` in the Off private part), `aclida-cli-predicate_handle-callbacks.ads/.adb` (Off: `Predicate_Function` `not null access`, `To_Handle`, `Evaluate`), and in `Prerequisites`: `Predicate : Aclida.CLI.Predicate_Handle.Handle` in the `Custom_Predicate` variant, `Require_Predicate` declared `SPARK_Mode => Off`, body `Item.Predicate /= No_Predicate and then Callbacks.Evaluate (Item.Predicate, Context)`.

`E4` on the real code: in `aclida-cli-hooks.ads`

```ada
function Callbacks_Equal (Left, Right : Hook_Entry) return Boolean;   --  body: SPARK_Mode => Off
function Hooks_Equal (Left, Right : Hook_Entry) return Boolean
is (Left.Priority = Right.Priority and then Left.Command_Id = Right.Command_Id
    and then Left.Hook_Point = Right.Hook_Point and then Callbacks_Equal (Left, Right));
```

`m1`, middleware chain as a value (all proved at level 2 except three `sparklib` lemma checks that belong to `sparklib`):

```ada
type Chain is record
   Mws : Mw_Array; Count : Natural range 0 .. Max; Index : Natural range 0 .. Max + 1;
   Handler : Handler_Handle; Finished : Boolean; Consumed : Flags; Activation : Natural range 0 .. Max;
end record;
procedure Proceed (Next : in out Chain; C : in out Ctx)
  with Global => null, Pre => Next.Count <= Max,
       Post => Next.Activation = Next.Activation'Old and then Next.Count = Next.Count'Old;
--  M1_Handle.Dispatch (body Off): Call_Middleware (M, C, Next) with the same Post (rely/guarantee)
```

`p1`, the sans-IO core: `Next_Action (M : in out Machine; Act : out Action)` with
`Post => (if Act.Kind = Run_Handler then M.State = Handler and then not M.Rejected and then M.Pos = M.Pred_Count)`, proved; `Action` is a flat record (a discriminated `out` parameter gives `discriminant check might fail`).

## Appendix B: commands

```
# prototype run (each /tmp/carrier-proto/<name>/proto.gpr)
cd /home/heziode/workspaces/aclida-next/libs/cli
alr exec -- gnatprove -P /tmp/carrier-proto/<name>/proto.gpr -j0 --output=oneline --report=fail --level=2     # or --mode=flow
# real-code experiment, one extending project per run (ext0 baseline ... ext6)
alr exec -- gnatprove -P /tmp/carrier-proto/real/extN.gpr --no-subprojects -k --mode=flow -j0 --output=oneline --report=fail
python3 -I /tmp/carrier-proto/real/cmp.py base.txt eN.txt
```

Raw outputs: `/tmp/carrier-proto/real/{base,e1,e2,e3,e4,e5,e6}.txt` (throwaway, not committed).
