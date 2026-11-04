# Independent study: SPARK-legal callback carriers

Date: 2026-11-04. Base: `9317ea93991097cf6745d110089cf6373fda9114`.
Branch: `track3/carrier-study-astra`. Analysis only; no production changes.

## Decision proposed

**Supersede ADR-0040. Separate callback storage legality from callback invocation
soundness. Prefer an explicit application-owned callback environment and an Ada
orchestrator outside the proved core for unrestricted callbacks.** The SPARK core
returns invocation requests and consumes validated responses; it does not call an
Off wrapper with a fictional frame condition. Retain direct, restricted SPARK
callbacks where their profile can use complete views and their effects are checked.

This is an architectural recommendation, not a claim that a complete replacement
has been proved. The evidence below establishes smaller feasibility boundaries.
The predicate cycle should be redesigned before introducing a universal registry.
Breaking APIs are allowed; preserving an unsafe ambient-state continuation API is
not a design constraint.

## Method and limits

I read the requested project instructions, ADRs 0015, 0040 and 0041, the Track 3
plan sections 1/T3-3a, KI-039, the carrier declarations and their storage paths,
and the normalized baseline. I did not read the other architect's study, its
branch, `/tmp/carrier-proto/`, or the layer-1 implementation branch.

Experiments use `/tmp/astra-proto/` and a `git archive HEAD` scratch copy at
`/tmp/astra-scratch/`. The original source tree was never edited. A copy rather
than a registered worktree avoids changing the shared Git administrative state.
Alire 2.1.0 is available in this sandbox; GNATprove comes from the installed
15.1.0 release copied into the scratch Alire cache. First-party and pinned
source dependencies were copied when the sandbox prohibited output directories
beside their original sources. No dependency sources were changed.

Initially, running Alire in the requested main checkout failed to create
`alire/tmp`; the escalation was rejected. The scratch environment resolved this.
A `--level=2` prototype reached proof but failed to connect to its local Why3
socket (`Operation not permitted`). **No deductive AoRTE success is claimed.**
Flow runs are the evidence in this study. A final scoped positive run of
`clients.adb core.adb objects.adb hidden_vectors.adb` completed with exit 0;
its only warning is the deliberately unused incoming value of `Good.X`. A tool exit alone is not counted as a
pass: individual-unit reports and diagnostics were inspected. Negative probes
are deliberately illegal; their project exits nonzero.

The scratch wrapper `/tmp/astra-bin/alr` selects `/tmp/astra-alire-settings` and
adds the copied dependency project directories to `GPR_PROJECT_PATH`. Commands:

```sh
# Scratch full-crate runs, sequentially:
PATH=/tmp/astra-bin:$PATH tools/prove.sh cli -- -k --mode=flow
# In /tmp/astra-scratch/libs/cli, isolated probes:
alr -s /tmp/astra-alire-settings -n exec -- gnatprove \
  -P /tmp/astra-proto/p.gpr --mode=flow --report=all
# Formal-vector opaque-carrier probe:
alr -s /tmp/astra-alire-settings -n exec -- gnatprove \
  -P /tmp/astra-proto/p.gpr --mode=flow --no-subprojects \
  -u hidden_vectors.adb --report=all
```

Captures are `baseline.log`, `profile-only.log`, `direct.log`, `direct2.log`,
`direct3.log`, `direct-flow.log`, `options2.log`, `enforcement.log`, `clients.log`,
`hidden-vector.log`, and `positive.log` under `/tmp/astra-proto/`. These temporary paths are
session evidence, not durable CI artifacts. Essential reproducer sources appear
below. No runtime, backend, or end-to-end tests were run: no product code changed.

## Root cause: a rejected profile, not a universal ban on callback records

The stored baseline is sorted and position-normalized: its first lines are not
necessarily the earliest causal diagnostics. The fresh scratch run exactly
matches its **3,150-line multiset** after `tools/prove_findings.sh` normalization.
Families remain A=1,047, B=1,201, C=618, D=28, E=256.

The concrete dependency cycle is:

```mermaid
flowchart LR
  P["Prerequisites.Predicate_Function"] --> L["limited Context.Execution_Context profile"]
  L --> C["Context contains Command_Definition"]
  C --> D["Command contains Prerequisite_Vector"]
  D --> P
  D --> R["Command_Registry"]
  R --> ROOT["Root_Command.Registry"]
  C --> E["Execution callback profiles"]
  E --> ENGINE["Root_Command.Engine"]
```

`aclida-cli-prerequisites.ads:57` declares an access function whose argument is a
limited view of `Execution_Context` (limited with at line 30). GNATprove reports
that this limited view is unsupported. `Prerequisite_Definition.Predicate` is
therefore not a legal component. The formal-vector instance at line 94 and the
`Command.Prerequisites` component at `aclida-cli-command.ads:237` propagate the
rejection. `Execution_Context.Command_Definition` contains `Command`, and handler,
hook and middleware profiles refer back to `Execution_Context`. `Root_Command`
privately contains both `Command_Registry` and `Execution_Engine` (lines 2334–2335).
Private visibility does not erase this dependency.

A second unsupported limited-view profile is `Evaluate_All` at prerequisites
line 153. It remains after the diagnostic experiment. The help renderer has a
separate limited-view issue. These are not repaired by changing pointer equality.

### Causal scratch intervention

Only these two source substitutions were made in the scratch copy:

```diff
-type Predicate_Function is access function (Context : Aclida.CLI.Context.Execution_Context) return Boolean;
+type Predicate_Function is access function (Context : Boolean) return Boolean;
-Item.Predicate (Context)
+Item.Predicate (True)
```

This intentionally changes semantics and breaks user predicate compatibility;
it is **not** a shipping patch. It isolates the limited-view profile while
retaining the access type, stored callback field, container and equality code.

| Run | Findings | Errors | Unproved checks | FIXED vs baseline | NEW vs baseline |
|---|---:|---:|---:|---:|---:|
| Pristine scratch | 3,150 | 3,150 | 0 | — | — |
| Complete Boolean profile only | 105 | 102 | 3 | 3,062 | 17 |

The 17 NEW findings are 12 access-equality errors in Hooks, one rejected
`Evaluate_All`, one access to a subprogram with global effects in Execution,
and three termination checks in Command. The predicate body is already
`SPARK_Mode => Off`; its own pointer comparison is not thereby proved.

The report explicitly flow-analyzes the Command and Context package surfaces
and portions of their operations. This is not simply hiding those units behind
Off. It is also not full proof: remaining operations are skipped or have errors.
Aggregate report totals include dependency/cached results and are not presented
as fresh proof totals.

The earlier T3-3a index intervention reported 107 findings, 3,062 FIXED and 19 NEW.
Those are historical measurements, not rerun here. Our independent complete-view
intervention removes the same number without replacing the pointer. Thus the
ADR's claimed necessity of an index table does not follow from that experiment.

### What equality really contributes

A plain access-function record and a restricted indirect call flow-analyze in
`Direct`. Explicit `L.F = R.F` is rejected (`direct2.log`). These are different
properties. Hooks deliberately compares all three callback fields
(`aclida-cli-hooks.ads:273–275`), exposing real equality errors once Context is
legal. Removing those comparisons without replacement would silently weaken
full-payload identity semantics. An explicit per-owner identity token, or an Ada
identity comparison outside the proved model, needs a deliberate specification.

Validators are another distinct case: `Validation.String_Validator_Function`
uses complete `String_Type`/result views; the private `Parameterized_Validator`
and `Validator_Chain` store it directly. The six constrained families each hold
`Type_Validator_Access` in argument/option variants. They do not all share the
predicate's limited-view cause. Treat each legality and invocation diagnostic
separately; do not extrapolate 3,062 to every validator.

## Invocation soundness is a separate obligation

`Global => (Input => Table)` says the *whole transitive call*, including user code,
only reads that global state. A callback that registers another callback writes
Table; one that updates a captured flag or application global writes other state.
Calling it outside a protected action avoids holding that lock, but does not make
the frame condition true. `In_Out => Table` still omits arbitrary application
state. An admitted contract is a proof assumption, not a license to assert a
known false condition. Tests cannot establish a universal frame for arbitrary Ada.

This interpretation is consistent with AdaCore's [Global-contract explanation](https://www.adacore.com/blog/spark-2014-rationale-data-dependencies):
the contract covers indirect global accesses as well as direct ones. Current
[SPARK restrictions](https://docs.adacore.com/spark2014-docs/html/ug/en/source/language_restrictions.html)
also distinguish pointer storage from pointer identity comparison. Those live
documents are secondary guidance here; local GNATprove 15.1 results control the
version-specific conclusions.

For unrestricted callbacks, the truthful boundary is **outside the proved caller**.
The Ada host may invoke arbitrary code; no SPARK caller relies on a claim about
that invocation's globals. On re-entry, validate all returned values and mutable
state required by the next core operation. Do not keep proof assumptions about
reachable aliased objects across an arbitrary call. The host must own the core
state and expose snapshots or restricted handles, not an uncontrolled alias to
its internal invariants. Full application AoRTE remains conditional on user code
being safe; the library cannot prove an arbitrary Ada callback safe.

## Options and comparison

“Flow accepted” below means the cited small mechanism passed legality/flow;
production integration, performance and deductive proof remain unverified.

| Design | Measured mechanism | True callback contract / enforcement | API and migration | Proof cost / boundary |
|---|---|---|---|---|
| Explicit per-application registry | `Core` accepts explicit state, checked ID and capacity result | Registry alone imposes no effect restriction; unrestricted invocation must remain in Ada host, or callbacks must be verified separately | Root owns registry; standalone execution takes it explicitly; attach may keep `Handler => Foo'Access` | Medium/high: ownership, IDs, lifetime and response validation; full registry unverified |
| Direct contracted access types | `Direct.Invoke` flow accepted with access-type `Pre`; `Bad'Access` with global writes rejected | Checked SPARK callbacks have no global effects; mutate explicit parameters only. Off producers remain trusted | Keeps `Foo'Access` and `not null`; complete callback context required; captured-handle globals need redesign | Lowest carrier-storage cost; high cost for effectful existing callbacks; full integration unverified |
| Opaque private handle, Off full view | Separate `Hidden` and `Hidden_Vectors` flow accepted | Opacity says nothing about invocation effects. Off invocation cannot truthfully promise purity for arbitrary code | Can retain adapter syntax; no table required for storage | Small trusted representation/equality surface; lifetime, equality model and invocation still obligations |
| Tagged/interface handler object | `Objects.Invoke` with class-wide precondition and `Global => null` flow accepted | Effects confined to `Self` and explicit arguments; overriding bodies must be analyzed; arbitrary Ada overrides are admitted | Handler object replaces access literal; factory adapter possible; heterogeneous ownership changes | High: dispatch contracts, ownership, aliasing, LSP and lifetimes; override enforcement not measured |
| Compile-time generic callback | `Clients.Binding` instance and call flow accepted | Actual checked body determines effects; no arbitrary runtime callback admission | Instantiation replaces dynamic registration; poor fit for runtime heterogeneous commands | Low for fixed configurations, high for dynamic framework; effectful instance variants unverified |
| Core never invokes user code | `Core.Prepare` returns checked request without callback call; flow accepted | No callback frame assumption in core; host validates state on re-entry | Ada facade can retain callbacks, core gets request/response protocol | Most honest unrestricted-code boundary; highest orchestration refactor cost |
| Split lightweight context / declarative checks | Complete-profile scratch intervention removes 3,062 | Pure predicates consume immutable view; built-in checks can consume host-observed data | Predicate profile changes, full handler profile need not change | Promising small first layer; real projected context and preservation of behavior unverified |

### Explicit registry: ownership matters more than the integer

Use an application object, never a package variable. Store callback slots on that
object; SPARK metadata holds a private ID and the host performs dispatch. A
registration procedure returns `(Success, Id)` or the project's Result equivalent.
A function that silently registers into ambient state is not a pure builder.
`Require_Predicate` therefore either consumes a previously registered ID or becomes
an Ada application-builder operation with explicit owner.

A private integer is not intrinsically valid: default initialization, an empty
registry, a different registry, copying a root, deletion, and owner destruction
all matter. Validate ID against the selected owner; use owner-scoped APIs and
lifetime rules. Reuse/removal requires generations or a nonreuse policy. Bounds
checks alone do not establish registry identity. A bounded registry can be AoRTE
if full capacity returns failure; an unbounded container still has allocation and
index-type limits. Neither “unbounded” nor “private” proves ADR-0040's claimed
impossibility of invalid indices.

For task safety, separate application instances share no table. Concurrent use
of one instance requires exclusive ownership, a frozen configuration with
separate run state, or an explicit protected owner. Copy the selected callback
under the lock and invoke outside it. Registration during a run needs snapshot
semantics, and destruction must wait for outstanding calls. This protects the
registry, not arbitrary globals in user handlers. These concurrency protocols
are proposed, not verified here.

### Direct callbacks: a restricted API, not an escape hatch

GNATprove 15.1 rejects `Global => null` placed on an access-to-subprogram type.
Access-type `Pre` is accepted. Taking `Bad'Access` is rejected when its checked
body writes a global (`enforcement.log`). Taking `Good'Access` and invoking it
through a nonnull type flow-analyze. Thus a useful restricted API exists without
pretending the access type supports arbitrary `Global` contracts.

Nonnull attachment can keep `Handler => Foo'Access`. Optional absence must be
represented separately (option/discriminant, separate no-handler overload, or
nullable storage checked before calling). Making every type nonnull would break
current default-null and legacy-hook representations. Callback preconditions
must hold at invocation; postconditions, termination and exception behavior need
separate proof. Flow success does not discharge those VCs.

ADR-0015's captured handles can remain in the unrestricted host path. For checked
callbacks, captured state reachable as globals must move into explicit state or
handler objects; do not claim unchanged semantics merely because the literal
`Foo'Access` still compiles in Ada.

### Opaque type: package placement changes the result

A separate package containing `type Handle is private` with an Off access-type
full view, embedded in a visible Holder, was accepted by a *different package's*
formal-vector instantiation. `Hidden_Vectors.Size` flow-analyzes. This disproves
the broad claim that an opaque access representation necessarily fails in formal
vectors. The historical same-spec “premature use” failure is not independently
reproduced here; it is consistent with instantiating before a private completion.

The probe contains no dispatch and proves no pointer lifetime property. Equality
of the hidden type is an abstract/trusted representation operation; its model
must preserve the intended identity equivalence. Avoid using opacity to smuggle
an invalid call contract across the boundary. A separate opaque package could
also break the predicate cycle, but the full Aclida variant is unverified.

### Handler objects and generics

Handler objects can carry formerly captured state in `Self`; explicit arguments
carry run state. A class-wide precondition allows dispatch callers to establish
requirements without knowing the extension. Every participating override must
have a sound effect specification and be verified, or be explicitly outside the
proof boundary. Containers of owning class-wide pointers introduce independent
lifetime and aliasing obligations. No allocation scheme was tested here.

The generic probe demonstrates a checked static binding without runtime lookup.
An attempted `Global` aspect directly on the generic formal procedure was rejected
by this toolchain; the successful instance uses a checked actual and a contract
on the exported operation. Do not promise a universal formal-aspect syntax based
on newer language/tool versions. A statically generated command dispatcher is
another possible closed-world specialization, unverified here.

### Core/host protocol

```mermaid
flowchart TD
  HOST["Ada application host, owns callbacks and I/O"] --> CORE["SPARK core: choose next request"]
  CORE --> REQUEST["Invocation ID + validated snapshot"]
  REQUEST --> HOST
  HOST --> USER["Arbitrary user callback"]
  USER --> HOST
  HOST --> VALIDATE["Validate response and rebuild core inputs"]
  VALIDATE --> CORE
```

This supports unrestricted handlers without a false Global assumption. It must
also cover predicates, validators and hooks, not just the final command handler.
Middleware needs an explicit per-run continuation object or request machine,
including consumed/finished state. An escaped continuation must be invalidated;
a second Next must preserve the existing one-shot behavior. A synchronous Ada
facade can hide the protocol, but preserving nested middleware semantics has not
been prototyped.

## Other package-level state on execution paths

Inventory from declaration searches in `libs/cli/src/*.ads` and `*.adb`, followed
by inspection. Line numbers refer to the base commit. Constants are excluded.
This is a source audit, not a complete compiler-generated call-graph proof.

| Location | Mutable state | Proposed destination |
|---|---|---|
| `execution.adb:245` | `Chain_State` including activation, consumed flags and handler | Explicit per-run continuation/stack frame; remove save/restore singleton |
| `commands-root_command.adb:144–194` | Default terminal objects, active sink pointers, `Current_Run`, `Run_In_Progress` | Application-owned terminals and explicit run object; per-instance re-entry policy |
| `commands-root_command.adb:748–771` | `Current_Root`, parse tree/error token, path IDs/word count, shortcut provider and captured shortcut arguments | Run object plus builder/application-owned builtin handler state |
| `i18n.adb:33–55` | Active translator/locale and locale detection cache | Explicit translation environment, captured once by host or passed per run |
| `diagnostics.adb:256` | `Reported_List` | Diagnostic collector in run state; explicit output parameter |
| `command-serialization.adb:107–120` | Buffer, first-element flag, walk input, visited array | Local dump/walk context passed through recursion; builtin dump handler uses it |
| `types-constrained-enumerations.adb:28–38` | Alias map, representation prefix/suffix/separator, explicit representations, descriptions | Per-definition immutable configuration after construction; avoid sharing across generic-instance users |
| `help.ads:1017,1025`; `help-builder.ads:182` | Live allocation counters | Explicit allocator/diagnostic context, or test-only instrumentation outside production core |
| `aclida-defaults.ads:87` | `Terminal_Width` configuration | Value in application/render configuration |
| `completion-shells-builtins.adb:146–149` | Four aliased backend instances | Per-registry values/owned instances, or immutable values if interface permits; pointer designation needs review |

Execution's snapshot/restore of `Chain_State` may support sequential nesting but
is not task isolation. Root's `Run_In_Progress` is process-wide policy, not a
per-application concurrency guarantee. Removing only a newly proposed callback
table leaves these issues intact. I18n and terminal dependencies also have host
state outside `libs/cli`; this audit does not claim to remove OS/environment state
or all transitive dependency caches.

Each proposed destination is unverified as an integrated refactor. No new
package-level registry or counters should be introduced to solve owner identity.

## Migration and verification plan

A lexical inventory finds carrier names in **22 CLI source files, eight CLI test
files, one example file, four docgen source files, one docgen test file and one
docgen script**. This is a lower bound, not the change count: inferred types and
`Foo'Access` associations need not mention a carrier name. A complete call-site
migration census remains unverified.

1. Separate prerequisite data and a lightweight complete predicate input view
   from full Command/Context. Move evaluation to a layer with complete views.
   Reproduce the baseline delta without the Boolean stub; preserve all predicate
   data semantics and ADR-0015 handle access policy.
2. Choose the effect boundary explicitly. Restricted SPARK callbacks and
   unrestricted Ada callbacks must not share an advertised proof guarantee.
   Implement request/response control where arbitrary callbacks run.
3. Move middleware, root-run, translation and diagnostic state into explicit
   owners. Decide copy, lifetime, freeze/re-entry and task-sharing policies.
4. Preserve callback identity with an explicit specification. Update Hooks,
   prerequisite equality and handler inspection tests; do not drop comparisons
   just to pass legality. Optional absence is a separate design decision.
5. Update constrained validators and conversion paths consistently with ADR-0041:
   invalid values return failure; unexpected user exceptions propagate. No
   catch-all converts a callback defect into validation failure.
6. Measure normalized findings per layer and inspect newly reachable units.
   Run deductive AoRTE, callback-contract negative tests, wrong-owner/stale-ID,
   capacity, re-entry/Next, exception and concurrency tests where applicable.
   Then run library/examples/docgen and backend portability validation.

Expected effort ranking is architectural judgment, not a measured estimate:
context splitting and direct restricted carriers are smallest; opaque packaging
adds a trust review; explicit registries touch attachment/dispatch ownership;
objects and the full core/host protocol are broader API/control-flow changes.
Proof cost follows mutable aliasing, termination and effect contracts more than
whether the carrier occupies an integer or pointer-sized field.

## ADR and in-progress layer-1 consequences

**Supersede rather than cosmetically amend ADR-0040.** Its central global table,
asserted invocation frame and necessity argument all change. Preserve it as
historical evidence and link a new decision correcting the causal account.
Revise the Track 3 plan and KI-039 explanation: the family-A text describes a
cascade, not a general prohibition on records containing subprogram access.

The in-progress layer-1 implementation was deliberately not inspected. Do not
merge a predicate table that admits the false callback frame. Reuse tests and
measuring infrastructure where applicable, but rebase the design on complete
profiles or explicit host dispatch. Registration/lookup-only code might survive
as application-owned storage; this is conditional, not an assessment of that
branch's code. The historical 3,062 FIXED result remains valid evidence of
unblocking; it does not validate its invocation semantics.

ADR-0015's prohibition on argument lookup by names/positions remains. Internal
callback IDs are not a reason to reintroduce such lookup. ADR-0041's result and
exception policy remains; its references to a mandatory index/Off-package carrier
architecture should be updated by the superseding decision.

## Open risks and unverified claims

- No deductive AoRTE proof completed in this sandbox (Why3 socket restriction).
- No complete production option was implemented; only the profile intervention
  has an independently measured full-crate delta. Counts for other options are unknown.
- The real lightweight context split, opaque predicate cycle break, and complete
  request/response execution protocol are unverified.
- Access-type postcondition compatibility, nested captured-handle behavior,
  callback termination and user exception guarantees were not proved.
- The interface probe verifies a dispatch caller, not arbitrary overrides or
  class-wide container ownership; generic effectful instances were not tested.
- The opaque vector probe validates separate-package legality, not the historical
  same-package failure, actual dispatch safety, or equality-model completeness.
- Capacity/ID checks in `Core` passed flow, not arithmetic AoRTE proof; real
  owner identity, reclamation, storage exhaustion and concurrent registration are open.
- Global-state removal destinations, task safety, migration totals and performance
  costs are proposals requiring implementation evidence.
- Exhaustiveness of the transitive global-state inventory is unverified.
- Broad Gold claims require functional postconditions and termination evidence,
  not merely legality, flow cleanliness or a reduced diagnostic count.

## Reproducer source excerpts

These deliberately use Integer/Boolean to isolate language mechanisms from
Aclida's anystrings and command architecture. They are throwaway probes, not
production API proposals. All units use `SPARK_Mode`; the opaque full view alone
is Off. The final project imports `sparklib` for the vector probe.

### p.gpr

```gpr
with "sparklib";
project P is
   for Source_Dirs use (".");
   for Object_Dir use "obj";
   package Compiler is
      for Default_Switches ("Ada") use ("-gnat2022");
   end Compiler;
end P;
```

### direct.ads

```ada
package Direct with SPARK_Mode is
   type Callback is access function (X : Integer) return Boolean;
   type Holder is record
      F : Callback;
   end record;
   type Safe_Callback is not null access procedure (X : in out Integer)
      with Pre => X < Integer'Last;
   procedure Invoke (F : Safe_Callback; X : in out Integer)
      with Pre => X < Integer'Last;
end Direct;
```

### direct.adb

```ada
package body Direct with SPARK_Mode is
   procedure Invoke (F : Safe_Callback; X : in out Integer) is
   begin
      F (X);
   end Invoke;
end Direct;
```

### limited_model.ads

```ada
limited with Full_Model;
package Limited_Model with SPARK_Mode is
   type Callback is access function (X : Full_Model.Context) return Boolean;
   type Holder is record
      F : Callback;
   end record;
end Limited_Model;
```

### full_model.ads

```ada
with Limited_Model;
package Full_Model with SPARK_Mode is
   type Context is record
      H : Limited_Model.Holder;
   end record;
end Full_Model;
```

### enforcement.ads

```ada
with Direct;
package Enforcement with SPARK_Mode is
   Counter : Integer := 0;
   procedure Bad (X : in out Integer);
   function Capture return Direct.Safe_Callback;
end Enforcement;
```

### enforcement.adb

```ada
package body Enforcement with SPARK_Mode is
   procedure Bad (X : in out Integer) is
   begin
      Counter := X;
   end Bad;
   function Capture return Direct.Safe_Callback is
   begin
      return Bad'Access;
   end Capture;
end Enforcement;
```

### hidden.ads

```ada
package Hidden with SPARK_Mode is
   type Handle is private;
   type Holder is record
      H : Handle;
   end record;
   function Same (L, R : Holder) return Boolean is (L = R);
private
   pragma SPARK_Mode (Off);
   type Handle is access procedure;
end Hidden;
```

### hidden_vectors.ads

```ada
with Hidden;
with SPARK.Containers.Formal.Vectors;
package Hidden_Vectors with SPARK_Mode is
   package Vectors is new SPARK.Containers.Formal.Vectors
     (Positive, Hidden.Holder, Hidden.Same);
   function Size (V : Vectors.Vector) return Natural;
end Hidden_Vectors;
```

### hidden_vectors.adb

```ada
package body Hidden_Vectors with SPARK_Mode is
   function Size (V : Vectors.Vector) return Natural is
     (Natural (Vectors.Length (V)));
end Hidden_Vectors;
```

### objects.ads

```ada
package Objects with SPARK_Mode is
   type Handler is interface;
   procedure Run (Self : in out Handler; X : in out Integer) is abstract
     with Global => null, Pre'Class => X < Integer'Last;
   procedure Invoke (Self : in out Handler'Class; X : in out Integer)
     with Global => null, Pre => X < Integer'Last;
end Objects;
```

### objects.adb

```ada
package body Objects with SPARK_Mode is
   procedure Invoke (Self : in out Handler'Class; X : in out Integer) is
   begin
      Run (Self, X);
   end Invoke;
end Objects;
```

### static_binding.ads

```ada
generic
   with procedure Callback (X : in out Integer);
package Static_Binding with SPARK_Mode is
   procedure Invoke (X : in out Integer) with Global => null;
end Static_Binding;
```

### static_binding.adb

```ada
package body Static_Binding with SPARK_Mode is
   procedure Invoke (X : in out Integer) is
   begin
      Callback (X);
   end Invoke;
end Static_Binding;
```

### clients.ads

```ada
with Hidden;
with Direct;
package Clients with SPARK_Mode is
   function Equal (L, R : Hidden.Holder) return Boolean;
   procedure Good (X : in out Integer) with Global => null;
   procedure Bound (X : in out Integer) with Global => null;
   function Get return Direct.Safe_Callback;
end Clients;
```

### clients.adb

```ada
with Static_Binding;
package body Clients with SPARK_Mode is
   function Equal (L, R : Hidden.Holder) return Boolean is (Hidden.Same (L, R));
   procedure Good (X : in out Integer) is
   begin
      X := 0;
   end Good;
   package Binding is new Static_Binding (Good);
   procedure Bound (X : in out Integer) is
   begin
      Binding.Invoke (X);
   end Bound;
   function Get return Direct.Safe_Callback is (Good'Access);
end Clients;
```

### core.ads

```ada
package Core with SPARK_Mode is
   subtype Id is Natural range 0 .. 4;
   type Registry is record
      Count : Id := 0;
   end record;
   procedure Register (R : in out Registry; Key : out Id; Success : out Boolean)
      with Global => null;
   function Valid (R : Registry; Key : Id) return Boolean is
      (Key /= 0 and then Key <= R.Count);
   procedure Prepare (R : Registry; Key : Id; Request : out Id)
      with Global => null;
end Core;
```

### core.adb

```ada
package body Core with SPARK_Mode is
   procedure Register (R : in out Registry; Key : out Id; Success : out Boolean) is
   begin
      Success := R.Count < Id'Last;
      Key := 0;
      if Success then
         R.Count := R.Count + 1;
         Key := R.Count;
      end if;
   end Register;
   procedure Prepare (R : Registry; Key : Id; Request : out Id) is
   begin
      Request := (if Valid (R, Key) then Key else 0);
   end Prepare;
end Core;
```
