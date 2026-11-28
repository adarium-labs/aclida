# KI-051 synthesis: ownership and lifetime of a root command

Status: synthesis for the human, 2026-11-28. Branch `study/ki-049-root-ownership`. Nothing under `libs/`, `docs/adr/`
or `requirements/` changed. Inputs: `BRIEF.md` (decision D and the other human decisions, not reopened), `claude.md`,
`codex.md`, `review-of-claude-by-terra.md` (F-001…F-006), `review-of-codex-by-opus.md` (C1…C16 and 17 divergences),
spike 1 (`spikes/ki-051-ownership/`) and spike 2 (`spikes/ki-051-ownership-2/`, commit `59db3224`, README.md).
Site counts: `libs/cli` at this HEAD (`libs/cli/src` last changed in `97b71ee6`), regex count over `*.ad[sb]`.

## 0. In short

1. **Root**: `Root_Command` is `limited private`, owns its whole declaration tree and is bracketed by
   `Initialize` / `Destroy`. `Destroy` is total and frees everything; GNATprove proves the absence of leaks in SPARK
   clients (spike 1 and spike 2: 10 leak checks proved on three backends).
2. **Identity**: strictly increasing, `range 0 .. 2**63 - 1`, never wraps. Exhaustion is a precondition that a SPARK
   main discharges from `Initial_Condition` ("precondition of main program proved", spike 2). This closes F-001.
3. **Handles**: (root identity, slot index), opaque. Membership is **data**: the slot's definite descriptor (family,
   bounds) must be the handle type's own. The descriptor survives every later declaration and every run, so
   membership is provable across them, and it is executable, so `-gnata` still rejects stale and foreign handles
   at run time. A membership by tag cannot be written in SPARK (README.md of spike 2, "Open hierarchy").
4. **Arena**: argument objects live in a heap table of owning slots that grows on demand up to a published capacity
   (spike 2: 16 slots for 10 arguments, moves and frees proved). Typed values are stored in the slot in their
   family's representation; the typed extensions keep declaration data and behaviour.
5. **Handlers**: `Bind` stores the handler's captured handles by value with an access-to-subprogram; `Run` passes
   them with a separate read-only `Values` view. The handler proves its reads; no library variable is involved
   (ADR-0015 and ADR-0042 both hold). `Bind` proves that the captured handles are owned. A run follows ADR-0042's
   E-pull model (review R4-001): the proved core parses and returns an action, never calling user code; the `Off`
   dispatch B-CB-1 calls the handler and catches its exceptions into an outcome; the `Off` driver B-CB-2 executes
   the action and reports the outcome; the effect is declared as `User_Code.World` and propagates. The handler's
   precondition at the call is checked only with assertions enabled. The public `Run` is a function with
   `Side_Effects`. Spike 2 r5: 368 checks, 0 unproved, on three backends.
6. **Size first**: lot K1 (no API change) replaces the preallocated registry with heap-backed bounded containers.
   A probe on the real `Command` record (review T2, § 5.3) compiles and keeps the flow gate green. K1 is expected to
   bring back the vss session gate, measured by the protocol of § 5.3, and to unblock the pending umwi pin merge
   (question Q1).
7. **uxstring**: one blocking unit measured per crate shows that proof cannot reach zero today on `libs/common`
   (21 errors) or `libs/cli` (267 errors), independently of KI-051, and GNATprove 15.1.0 crashes on heap objects
   holding a `String_Type`. This is not a census of every shape (question Q2).
8. **Termination (review T1)**: a dispatching ghost validity of bindings, open or closed class, leaves 4 termination
   checks unproved; the retained boundary form has none (§ 3.4, question Q3).

## 1. Retained design

### 1.1 Ownership shape

```mermaid
flowchart TB
   Issuer["Identities (issuer state)<br/>Last_Issued strictly increasing"] -. "Issue" .-> Root
   Root["Root_Command (limited private)<br/>identity, commands, arena, bindings"] --> Cmds
   Cmds["command registry<br/>heap-backed, bounded (K1)"]
   Root --> Arena["Argument_Arena<br/>growing table of owning slots"]
   Arena --> Slot["slot = class-wide object + descriptor + value state"]
   Root --> Rules["owned rule trees (index leaves)"]
   Root --> Bind["owned bindings<br/>Env (handles by value) + handler access"]
   Root -. "references, not owned" .-> Ext
   Ext["providers, translators, shell backends<br/>(caller-owned, ADR-0037/0038/0042)"]
   H["Flag_Handle / typed Option_Handle / Command_Handle"] -. "Owns (View, H)" .-> Slot
```

### 1.2 API sketch (contracts as proved in spike 2; names to settle in K0)

```ada
package Aclida.CLI.Identities                      --  spike 2: K2.Identities
  with Abstract_State => Issuer_State, Initializes => Issuer_State, Initial_Condition => Last_Issued = NO_IDENTITY
is
   type Root_Identity is range 0 .. 2 ** 63 - 1;
   function Last_Issued return Root_Identity with Ghost, Global => Issuer_State;
   procedure Issue (Id : out Root_Identity)
   with Global => (In_Out => Issuer_State),
        Pre    => Last_Issued < MAX_IDENTITY,                 --  exhaustion: a contract, never a wrap
        Post   => Last_Issued = Last_Issued'Old + 1 and then Id = Last_Issued;
end Aclida.CLI.Identities;

type Root_Command is limited private
with Default_Initial_Condition => not Is_Live (Root_Command) and then Is_Reclaimed (Root_Command);

procedure Initialize (Root : in out Root_Command; Name : String_Type; Main : out Command_Handle)
with Global => (In_Out => Issuer_State),
     Pre    => Is_Reclaimed (Root) and then Last_Issued < MAX_IDENTITY,
     Post   => Is_Live (Root) and then Identity (Root) = Last_Issued and then Owns (Root, Main);
procedure Destroy (Root : in out Root_Command)               --  total: no precondition (C8)
with Global => null, Post => not Is_Live (Root) and then Is_Reclaimed (Root);

procedure Add_Subcommand (Root : in out Root_Command; Parent : Command_Handle; Name : String_Type;
                          Child : out Command_Handle; …)
with Pre  => Owns (Root, Parent) and then Can_Add_Command (Root),
     Post => Owns (Root, Child) and then Values_View (Root) = Values_View (Root)'Old and then …;

procedure Add_Flag (Root : in out Root_Command; Owner : Command_Handle; Flag : out Flag_Handle;
                    Long_Name : String_Type := Empty_String; …)         --  today's New_Flag parameters
with Pre  => Owns (Root, Owner) and then Values_View (Root).Count < MAX_ARGUMENTS and then …,
     Post => Extends (Values_View (Root), Values_View (Root)'Old)        --  every older handle stays owned
             and then Owns_Flag (Values_View (Root), Flag);

generic                                              --  each of the typed generics, e.g. Constrained.Integers
   type T is range <>;
package Typed_Integers is
   type Option_Handle is private;                    --  one type per instance: cross-instance use does not compile
   SLOT_DESCRIPTOR : constant Descriptor := (Integer_Family, Number (T'First), Number (T'Last));
   function Owns (View : Decl_View; Option : Option_Handle) return Boolean
   is (Refers (View, Ref_Of (Option)) and then View.Descs (Index_Of (Ref_Of (Option))) = SLOT_DESCRIPTOR) with Ghost;
   procedure Add_Option (Root : in out Root_Command; Owner : Command_Handle; Option : out Option_Handle; …);
   function Has_Value (Values : Arena; Option : Option_Handle) return Boolean
   with Pre => Is_Valid (Values) and then Owns (View (Values), Option);
   function Get_Value (Values : Arena; Option : Option_Handle) return T   --  conversion proved from the bounds
   with Pre => Is_Valid (Values) and then Owns (View (Values), Option) and then Has_Value (Values, Option);
end Typed_Integers;

generic                                              --  one instance per handler environment type
   type Env_Type is private;                          --  a record of the handles the handler captured
   with function Valid (View : Decl_View; Env : Env_Type) return Boolean with Ghost;
package Bindings is
   type Handler_Access is not null access procedure
     (Values : Arena; Env : Env_Type; Context : in out Execution_Context)
   with Pre => Is_Valid (Values) and then Valid (View (Values), Env);
   procedure Bind (Root : in out Root_Command; Cmd : Command_Handle; Env : Env_Type; Handler : Handler_Access)
   with Pre  => Owns (Root, Cmd) and then Valid (Values_View (Root), Env),   --  proved at binding time
        Post => Values_View (Root) = Values_View (Root)'Old;
private
   --  Binding extends the closed class K2.Roots.Abstract_Binding (private part of the root package).
   --  Its Invoke body is SPARK_Mode => Off: the ADR-0042 boundary, where Handler_Access'Pre is checked
   --  only with assertions enabled.
end Bindings;

--  A run, E-pull (ADR-0042 § 4). Core, proved, Global => null: no user code.
procedure Prepare_Run (Root : in out Root_Command; Argv : …; Act : out Run_Action)
with Always_Terminates, Global => null, Pre => Is_Live (Root),
     Post => Is_Live (Root) and then Values_View (Root) = Values_View (Root)'Old
             and then (if Act.Kind = Call_Handler then Has_Binding (Root, Act.Command));
function Run_Status (Act : Run_Action; Outcome : Handler_Outcome; Context : Execution_Context) return Exit_Code
is (if Act.Kind = Stop then Act.Status
    elsif Outcome.Kind = Handler_Raised then CALLBACK_ERROR      --  callback-error, exit 3 (ADR-0042 § 3)
    else Context.Status);
--  B-CB-1, the dispatch: body Off, the only call of user code; catches any exception into Outcome.
procedure Invoke_Handler (Root : Root_Command; Act : Run_Action; Context : in out Execution_Context;
                          Outcome : out Handler_Outcome)
with Global => (In_Out => User_Code.World),
     Pre    => Is_Live (Root) and then Act.Kind = Call_Handler and then Has_Binding (Root, Act.Command);

--  B-CB-2, the driver: body Off (Prepare_Run, then Invoke_Handler for Call_Handler, then Run_Status).
function Run (Root : in out Root_Command; Argv : …; Context : in out Execution_Context) return Exit_Code
with Side_Effects, Global => (In_Out => User_Code.World),          --  propagates to every caller
     Pre  => Is_Live (Root),
     Post => Is_Live (Root) and then Values_View (Root) = Values_View (Root)'Old;
```

A user writes (spike 2, `k2-app.ads`, `k2-scenario.adb`):

```ada
type Serve_Env is record
   Verbose : Flag_Handle;
   Port    : Ports.Option_Handle;
end record;
function Serve_Valid (View : Decl_View; Env : Serve_Env) return Boolean
is (Owns_Flag (View, Env.Verbose) and then Ports.Owns (View, Env.Port)) with Ghost;
procedure Serve (Values : Arena; Env : Serve_Env; Context : in out Execution_Context)
with Pre => Is_Valid (Values) and then Serve_Valid (View (Values), Env);
package Serve_Bindings is new Bindings (Serve_Env, Serve_Valid);
…
Serve_Bindings.Bind (App, Serve_Cmd, (Verbose => Verbose, Port => Port), Serve'Access);
Status := Run (App, Argv, Context);
Destroy (App);
```

What changes for the reader of a handler: it reads `Get_Flag (Values, Env.Verbose)` instead of
`Verbose.Get_Flag`. What does not change: the handler uses captured handles only (ADR-0015), and providers,
translators and shell backends stay caller-owned references (`root_command.ads:374-382, 418-424, 1466-1471`).

### 1.3 What a handler, a hook, a validator receives

- Handlers: `(Values : Arena; Env : Env_Type; Context : in out Execution_Context)`. `Values` is a separate `in`
  parameter, so `Execution_Context` carries no view (C1). Hooks and middleware get the same shape through the same
  generic. Validator callbacks that read arguments get `Values` and their captured handles (K5).
- Built-in handlers (help, version, completion, `__complete`, shortcut, `__dump-registry`) are dispatched inside
  `Run` with the whole root; `Current_Root` (126 references in 3 files of `libs/cli/src`) is deleted (K4).

## 2. Handle model

- **Representation**: `(Identity : Root_Identity; Index : Positive)`, private. `Refers`, `Identity_Of`, `Index_Of`
  and every `Owns` are ghost (no user code can branch on them).
- **Freshness** (F-001, C7): identities are issued strictly increasing from 1 and never reused; the issuer's `Pre`
  and `Post` make exhaustion a contract. Proved: re-`Initialize` of the same object yields slot 1 again under a
  new identity and the old handle is not owned; 32 roots created and destroyed next to a live one, no crossing
  (spike 2 oracle a). Rejected: `Initialize` without knowledge of the issuer, and after the last identity
  (`gnatprove-negative-standard.txt`, `k2-neg_identity.adb:17,27`).
- **Membership**: `Owns (View, H)` = same identity, index within the count, slot descriptor equal to the handle
  type's. `Extends (New, Old)` (same identity, prefix of descriptors unchanged) is the frame of every declaration;
  `View = View'Old` the frame of every run. Typed handles are distinct types per instance.
- **Misuse**: a stale or foreign handle is a precondition failure, statically in SPARK clients and with
  `Assertion_Error` under `-gnata` (spike 2 run-time probes, on four backends). **Without assertions** the index is
  still checked against the current table, so the read is never dangling, but it returns the value at that index
  of the current root, which is wrong. This is the documented semantics of question Q6.
- **Commands**: `Command_Handle` replaces the public `Command_Id` subtype, whose `Is_Registered_Command`
  precondition accepts an in-range id of another root (claude.md H4; API break allowed). Decided here, in K4.
- **Concurrency**: declaration and `Run` happen in one task. The framework already keeps process-wide run state
  (`requirements/llr/llr_1_cmd.yaml:418-436`), so this is a documented constraint, not a question (C10).

## 3. SPARK model

### 3.1 Ownership

- Arena: a pool-specific `access Slot_Array` whose slots hold a pool-specific `access Abstract_Argument'Class`.
  `Grow` allocates the next table (4, then doubling, capped by `MAX_ARGUMENTS`), moves every slot with a proved
  frame, then frees the old table; GNATprove proves the deallocation leaks nothing because every moved slot is null.
  Forgetting the children before freeing the table is rejected ("resource or memory leak might occur").
- Root: owns the arena, the rule trees (spike 1: recursive `Destroy`, `Decreases => Size`), the bindings. Forgetting
  the bindings in `Destroy` is rejected (postcondition `Is_Reclaimed`). A heap root used after a move is an
  ownership error (E0010).
- Client: the leak check at the end of scope of a root is proved through the private view because the private part
  of the root is SPARK. If a later lot puts it `Off`, the type needs the `Ownership` / `Needs_Reclamation`
  annotation (divergence 16).

### 3.2 Typed values and the open hierarchy (C11, R2 of claude.md)

The descriptor decides membership; the class-wide extension of each instance stays open (constraints, defaults,
help text, dispatching behaviour). Because a downcast to an instance's extension cannot be proved from a
descriptor, the parsed value lives in the slot in its family's representation: integer families as
`Long_Long_Long_Integer` within the descriptor's bounds, the string family as `String_Type`, enumerations by
position, and the multi-occurrence lists of ADR-0043 as a bounded vector per slot. This moves the parsed state of
ADR-0043 from the argument objects to the arena (an ADR-0043 amendment, § 6). Three tag-based forms were tried and
rejected with GNATprove evidence (spike 2 README, "Open hierarchy").

### 3.3 Units and SPARK_Mode

- `Identities` (new): On, proved in spike 2.
- `Argument_Arena` (new): On, proved in spike 2.
- `Root_Command` spec, declaration and lifetime bodies: On; the `Indefinite_Vectors` of `root_command.ads:2208`
  leaves in K5.
- `Root_Command` run core (`Prepare_Run`, `Run_Status`): On, `Global => null`, `Always_Terminates`: it never calls
  user code (ADR-0042 § 4).
- The dispatch B-CB-1: spec On with `Global => (In_Out => User_Code.World)`; bodies `Off`: `Invoke_Handler` (catches
  any exception into `Handler_Outcome`, ADR-0042 § 3) and the `Invoke` override of each `Bindings` instance (the call
  through `Handler_Access`).
- The driver B-CB-2: spec On (`Run`, `Side_Effects`, `Global => (In_Out => User_Code.World)`); body `Off`, the only
  caller of B-CB-1. Every SPARK caller of `Run` declares `User_Code.World` (propagation, ADR-0042 § 2).
- `Bindings` generic and the typed generics: On, proved per instance, except the `Invoke` bodies above.
- `Validation.Concrete_Conditions` / `_Effects`: On, owned trees (spike 1), K5.
- `Arguments` dispatching operations: On where `Pre'Class` holds (LSP), K4.

### 3.4 Termination of the binding validity, and the boundary (review T1)

Revision r2 of spike 2 (`59db3224`) proved the call into the handler too: `Run` required `Bindings_Valid`, a ghost
quantification over the owned bindings that dispatches to `Valid_For` (the environment type is open), kept by each
declaration through a dispatching ghost lemma. GNATprove 15.1.0 cannot prove termination of a dispatching call in
a function or an `Always_Terminates` ghost procedure, and an abstract primitive cannot carry `Always_Terminates`
("incorrect placement"): 4 `medium` termination messages, 396 of 400 checks proved. libs/cli met the same class
(`aclida-cli-completion-shells-backend.ads:60-64`).

Review T1 asked to close the class first. Two attempts, both archived in spike 2 (README.md, "T1"):

- closed class (`Abstract_Binding` in the private part of the root package, extended only by the child generic):
  the same 400 checks and the same 4 messages (`t1-closed-hierarchy.txt`); GNATprove does not use visibility to
  bound a dispatch;
- non-dispatching object invariant ("the stored environment is owned") as a `Type_Invariant`: "type invariant on
  tagged types is not yet supported" (`k2-probe_invariant.ads:12`).

So a `False_Positive` justification is **not** recommended: the 4 checks are an analysis limit that no restriction
available in SPARK 15 lets GNATprove see through.

Retained: the class stays closed, `Valid_For`, `Lemma_Extends` and `Bindings_Valid` are gone, and the call into the
handler follows ADR-0042 as written, in E-pull form. Revision r3 (`0ccd24e4`) only made the body of `Invoke` `Off`
and called it from `Run`, an On subprogram with `Global => null`: review R4-001 is right that this hid the effect
on user code and kept the call inside the proved core (ADR-0042 § 2 "Propagation", § 4). Revision r5 (spike 2,
`K2.Roots.Prepare_Run` / `Run_Status`, `K2.Roots.Invoke_Handler`, `K2.Run_Driver`):

- core On, `Global => null`, `Always_Terminates`: `Prepare_Run` parses and returns `Stop` (with its exit code) or
  `Call_Handler` on a bound command (proved `Post`); `Run_Status` maps the reported outcome to the exit code
  (`Handler_Raised` gives callback-error, 3);
- dispatch B-CB-1, spec `Global => (In_Out => User_Code.World)`, bodies `Off`: `Invoke_Handler` dispatches on the
  closed binding class, catches any exception (`when E : others`) into `Handler_Raised` with the exception name;
- driver B-CB-2, spec `Run` (`Side_Effects`, `Global => (In_Out => User_Code.World)`), body `Off`, 8 statements, the
  only caller of B-CB-1; `World` propagates to `K2.Scenario`, `K2.Report` and the main.

Result: 368 checks, 0 unproved, on standard, wide_wide_string and vss. Proved: `Bind` requires `Valid (View,
Env)`; every declaration only extends the view; the core's action is `Call_Handler` only for a bound command after
an accepted parse; `Destroy` frees the bindings; the handler body is proved under its precondition. Trusted
(B-CB-1, B-CB-2): that the driver executes the requested action and reports the real outcome, and that the
handler's precondition holds at the call. B-CB-2 tests, one per action kind (`run-standard.txt`): `Stop` with no
handler (exit 0), `Stop` on a rejected token (64), `Call_Handler` that returns (the scenario: the handler's 2),
`Call_Handler` that raises (3, callback-error, no exception escapes).

Semantics of the handler's precondition at the call (`run-standard.txt`, `run-standard-noassert.txt`):

- **with assertions** (`-gnata`, or `Assertion_Policy (Check)`): Ada evaluates the `Pre` of `Handler_Access` at the
  call in `Invoke`, and the `Pre` of `Bind`. Binding another root's handles, a misuse only a non-SPARK client can
  write, raises `Assertion_Error` at `Bind`;
- **without assertions**: neither is evaluated. The misuse is accepted, and the handler reads the slots of its own
  root at the same indices (spike 2: "foreign binding: NOT rejected; the handler read port= 8080"). A stale read after
  `Destroy` meets a null table (`Constraint_Error`); an old handle after re-initialization reads the new root's slot.
  Every read stays an index into the current root's table: a wrong value, never a dangling access (R7, Q6).

### 3.5 Backends

- standard, wide_wide_string, vss: spike 2 r5 proves the same 368 checks with no message. The private-wrapper
  backends need an explicit `:= Null_String_Value` on every `String_Type` component reached by a
  `Default_Initial_Condition` (spike 1, § 4.3 of claude.md).
- uxstring (F-005, C3): GNATprove 15.1.0 crashes on spike 2 (`GNAT BUG DETECTED` in `K2.Arguments.Free`: "This term
  has type bool, but is expected to have type _gnatprove_standard.Main.__type_of_heap -> bool"). Minimal
  reproducer: spike 1 probe a, 25 lines (a record with one `String_Type`, deallocated). Bounded checks of today's
  code, **one blocking unit per crate** (one command, one unit each, `ulimit -v 6000000`, `--mode=all --level=0`;
  this shows that the crate cannot reach zero, not how many units or shapes fail):
  `libs/common` `aclida-containers-string_vectors.adb` gives 21 errors ("memory accessed through objects of access
  type is referenced in Post but missing from the Global", in the `Formal.Vectors` instance);
  `libs/cli` `aclida-cli-command.adb` gives 267 SPARK legality errors ("`Exit_Code_Entry` is not allowed in SPARK (due
  to entity declared with SPARK_Mode Off)"). uxstring proof is therefore not available today, before any KI-051 lot.
  The proof gate already runs on `standard` (`tools/prove.sh:198`, default of `STRING_TYPE`).

## 4. Size

Today a root is 2 828 864 bytes (standard) to 9 128 576 bytes (vss); the registry
(`Commands : Command_Vector (Max_Commands)`, `aclida-cli-command.ads:822-823`) is 99.4 % to 99.7 % of it, because
each of its 256 slots carries the inline bounded vectors of a `Command` (`aclida-cli-command.ads:685-710`). The
suite builds about 1400 roots; under vss it exceeds 16 GiB (BRIEF.md). In spike 2 a root is 296 bytes (standard)
and 808 bytes (vss), and its arena allocates 16 slots for 10 arguments.

Decision: heap-backed bounded structures, grown on demand. The `Max_*` values stay as published capacities: every
public and internal mutator keeps a named precondition (`Can_Add_Command`, `Can_Add_Option`, …) before its container
call (F-004). The command-line input never sizes these vectors (that is KI-045's domain). Smaller defaults alone were
rejected (1400 × 2.3 MB still exceeds 3 GB under vss). With heap-backed vectors a stray by-value copy of the registry
costs a few headers, which removes the KI-037 stack risk of a stack-declared `App : Root_Command`.

K1 changes no public API, so it does not depend on the ownership design and can start at once (Q1). Its
feasibility on the real code is measured in § 5.3.

## 5. Migration plan

### 5.1 Measured sites

| item | `libs/cli/src` | `libs/cli/tests/src` | `libs/cli/examples` |
|---|---:|---:|---:|
| `Root_Command_Access` | 416 (9 files) | 1297 (71 files) | 40 (29 files) |
| `New_Root_Command (` | 2 | 307 (48 files) | 27 (27 files) |
| `New_App` helper calls | — | 456 (31 files) | — |
| `Argument_Access` / `Flag_Access` | 994 (52 files) | 1765 (79 files) | 247 (40 files) |
| handler profiles (`Context : in out`) | 70 (26 files) | 245 (31 files) | 184 (49 files) |
| value reads (`Get_Flag`, `Get_Value`, `Has_Value`, …) | 106 | 416 (46 files) | 211 (25 files) |
| `Command_Id` | 797 (18 files) | 648 (55 files) | 58 (13 files) |
| argument factories (`New_Flag`, `New_*Option`, …) | — | 156 (46 files) | 68 (17 files) |
| rule builders (`Present`, `Absent`, `And_Of`, …, `Add_Constraint`) | 98 (18 files) | 287 (13 files) | 35 (6 files) |
| `Current_Root` | 126 (3 files) | — | — |
| allocators `new` / `Unchecked_Deallocation` | 307 (59 files) / 7 | — | — |

27 example crates; 118 test bodies.

### 5.2 Sub-lots

```mermaid
flowchart LR
   K1a["K1a registry<br/>heap-backed"] --> K1b["K1b Command inner<br/>vectors"]
   K0["K0 design freeze<br/>ADR-0044, reqs"] --> K2["K2 arena +<br/>identities"]
   K1b --> K3["K3 limited root<br/>single-store"]
   K2 --> K3
   K3 --> K4["K4 handles, typed generics,<br/>bindings, Run"]
   K4 --> K5["K5 owned rule trees"]
   K4 --> K6["K6 tests, 16 batches"]
   K5 --> K6
   K6 --> K7["K7 examples, docs, e2e"]
   K7 --> K8["K8 remove legacy,<br/>SPARK On, close KI-051"]
```

**Gates.** Columns: **std** = CLI suite on `standard` and `tools/run_e2e.sh` (standard); **flow** =
`tools/prove.sh cli -- -k --mode=flow` then `tools/ci/check_prove_flow.sh` against `tools/proof_baseline/cli.txt`
(the CI pairing, `.github/workflows` prove-flow job); **diff** = `gmake prove-diff CRATE=cli` after
`gmake prove-unit UNIT=…` on every changed SPARK unit (no new finding; a baseline change is a human decision);
**cov** = the coverage ratchet (`tools/coverage_baseline.json`, never moved to hide a gap); **bk** =
`libs/cli/tests/scripts/run-all-backends.sh`; **e2e-all** = `tools/run_e2e.sh --all-backends`.

| lot | std | flow | diff | cov | bk | e2e-all | extra gate |
|---|---|---|---|---|---|---|---|
| K0 | n/a (1) | n/a (1) | n/a (1) | n/a (1) | n/a (1) | n/a (1) | Terra SHIPS; `validate-reqs`; `trace-check` |
| K1a | yes | yes | yes | yes | yes (2) | yes | exact-capacity test; probe § 5.3 |
| K1b | yes | yes | yes | yes | yes | yes | vss protocol § 5.3; KI-037 stack checks |
| K2 | yes | yes | yes, 0 unproved in the new units | yes | yes | yes | AUnit stale / foreign / re-init under `-gnata` |
| K3 | yes | yes | yes | yes | yes | yes | leak protocol § 5.3; callbacks on both kinds of root |
| K4 | yes | yes | yes | yes | yes | yes | new-API test per typed generic |
| K5 | yes | yes | yes, trees' leak checks proved | yes | yes | yes | rule tests |
| K6-01…16 | yes | n/a (3) | n/a (3) | yes | last batch only (4) | n/a (5) | grep ratchet; VmHWM logged |
| K7-1…3 | yes | n/a (3) | n/a (3) | yes | yes | yes | docs build; goldens |
| K8 | yes | yes | yes, net decrease | yes | yes | yes | legacy grep = 0 (F-002); Terra SHIPS |

Exceptions: (1) K0 changes documents only, no code. (2) After K1a the vss suite is expected to pass (the registry
no longer preallocates 256 commands); if it does not, `bk` stays red until K1b and K1a records the measured VmHWM.
(3) K6 and K7 change test and example code only, which is outside the proof scope (`tools/prove.sh` proves the
crates under `libs/`, not the tests); `flow` and `diff` would replay the previous lot's result. (4) K6 batches
touch no string handling (validation tiers of `CLAUDE.md`): the full five-backend run closes the last batch, and
any batch that touches string handling runs `bk` too. (5) e2e runs the examples, which K6 does not touch.

- **K0, design freeze** (S, 1 d; Opus writes, Terra reviews). Scope: ADR-0044 and the amendments (§ 6),
  requirements (§ 7), this design frozen; docs only.
- **K1a, registry** (M, 1.5-2 d; **proof: Sonnet**). Scope: `Command_Registry.Commands` becomes a
  `SPARK.Containers.Formal.Unbounded_Vectors` (probe § 5.3: compiles, flow gate green); `Can_Add_Command` before
  every append, public and internal; the internal by-value copies become reads (`root_command-internal.adb:10`).
  Sites: `aclida-cli-command.ad[sb]` (2 declarations, 4 calls), `root_command-internal.adb`.
- **K1b, inner vectors of `Command`** (M, 2 d; **proof: Sonnet**). Scope: options, aliases, subcommands,
  prerequisites, exit codes (`aclida-cli-command.ads:685-710`), same discipline, one vector per commit so that a
  vector that fails the flow gate is isolated (plan B of § 5.3 applies per vector).
- **K2, arena and identities** (M, 3 d; **proof: Opus**). Scope: new `Identities` and `Argument_Arena` (growing owning
  table, descriptors, family value state, `View` / `Extends`), from spike 2, not wired yet.
- **K3, limited root** (M, 2 d; **proof: Sonnet**). Scope: `Root_Command` limited private, `Initialize` / `Destroy`,
  owned arena and bindings (closed class, `Invoke` body `Off`). The legacy path is kept **separate**: a root uses
  either the legacy access store or the arena, never both (invariant `Legacy_Count = 0 or else Arena_Count = 0`);
  legacy roots keep today's API and leak as today until K8. Sites: `root_command.ad[sb]` (the 416 legacy references
  stay); the grep ratchet on legacy sites starts.
- **K4, handles and handlers** (L, 6-7 d; **proof: Opus**). Scope: `Add_*` through the root with `out` handles
  (untyped and the six typed generics, descriptors, family values); the `Bindings` generic; built-ins dispatched
  internally and `Current_Root` deleted; `Command_Handle`. The handler call stays on the existing E-pull path of
  libs/cli: `Execution_Machine` (core) asks for the handler, `Execution.Execute_Command` (B-CB-2) runs it, and the
  dispatch B-CB-1 `Handler_Handle.Callbacks.Invoke` changes from `Item.all (Context)` to a dispatch on the closed
  binding class with `(Values, Env, Context)`; no new boundary. `docs/proof/boundaries.md`: B-CB-1 amended (the
  `Invoke` bodies of the `Bindings` instances join it; the handler's `Pre` at the call is trusted, checked under
  `-gnata`); B-CB-2 unchanged. Tests added to the B-CB entries: a foreign environment rejected at `Bind` under
  `-gnata`; a bound handler that raises gives callback-error (exit 3) through the binding; a bound handler reads its
  captured handles through `Values`; one test per action kind stays. Sites: the new path for 994 `Argument_Access`
  / `Flag_Access` and 126 `Current_Root` references in src, the 6 generics.
- **K5, owned rule trees** (M, 2 d; **proof: Sonnet**). Scope: index leaves, `Add_Constraint` moves the tree in, env
  entities and value-provider bindings by handle. Sites: 98 rule references in src.
- **K6, tests** (16 batches, 1-2 d each, about 24.5 d; Haiku with the K4 pattern file). Each batch: `New_App` plus
  `Destroy` in teardown, `out` handles, `Bind`, reads through `Values`, `Command_Handle`; the full std gate; the
  grep ratchet (the legacy names `Root_Command_Access`, `New_Root_Command`, `Argument_Access`, `Flag_Access`,
  `Command_Id` must fall by the batch's count and never rise). Occurrences counted per unit (`.ads` + `.adb`) over
  `libs/cli/tests/src` with the nine patterns of § 5.1: 5577 in 97 units.

- K6-01 captured runs (455 occurrences, 2 d): `aclida_captured_run_tests` (455; `Nested_App` becomes a 2nd
  library-level fixture root).
- K6-02 constraint diagnostics (360 occurrences, 2 d): `aclida_constraint_diagnostics_tests` (360).
- K6-03 environment (388 occurrences, 1.5 d): `typed_env_vars` 225, `env_prefix_runtime` 88, `env` 40, `env_mapping`
  20, `scoped_env` 15.
- K6-04 root and runs (369 occurrences, 1.5 d): `root_command` 197, `run_reset` 100, `root_command_branch` 39,
  `run_core` 33.
- K6-05 arity (372 occurrences, 1.5 d): `optional_value` 182, `option_arity` 180, `arity` 10.
- K6-06 serialization (352 occurrences, 1.5 d): `command_serialization_aclida2` 167, `command_serialization` 139,
  `occurrence_help_ir` 21, `command_serialization_authors` 15, `dump_feed_support` 10.
- K6-07 delimiters, levels (347 occurrences, 1.5 d): `delimiter_dispatch` 165, `option_delimiter` 99,
  `option_level_binding` 83.
- K6-08 occurrences, values (336 occurrences, 1.5 d): `occurrence_policy` 150, `value_state` 119,
  `occurrence_test_support` 36, `static_default_value` 25, `unified_defaults` 6.
- K6-09 typed generics (376 occurrences, 1.5 d): `types_constrained_strings` 144, `_enumerations` 45, `_fixed_point`
  33, `_floats` 31, `_integers` 30, `_modular` 24, `radix_literal` 31, `constrained_enum_alias` 28,
  `constrained_enum_description` 10.
- K6-10 providers, completion (311 occurrences, 1.5 d): `value_providers` 135, `completion` 77, `shortcuts` 37,
  `shell_backend` 31, `completion_runtime` 17, `suggestion_policy` 13, `suggestions` 1.
- K6-11 help (420 occurrences, 2 d): `help_pipeline` 131, `help_layout` 78, `help_facade` 66, `help_topic` 64,
  `help_configuration` 48, `help` 33.
- K6-12 hooks, execution (339 occurrences, 1.5 d): `cli_hooks` 113, `middleware_outcome` 43, `execution` 43,
  `execution_context_narrow` 42, `exit_code` 40, `handler_captured_arg_access` 27, `cli_prerequisites` 16,
  `emergency_exit` 11, `execution_mirror` 4.
- K6-13 relationships, conditions (411 occurrences, 2 d): `typed_relationships` 94, `conflict_resolution` 87,
  `condition_explain` 81, `constraint_introspection` 76, `concrete_conditions_effects` 73.
- K6-14 validation, levels (283 occurrences, 1 d): `validation_callback_arg_ref` 72, `level_classification` 69,
  `constraint_shapes` 41, `scoped_constraints` 39, `declaration_checks` 34, `typed_constraints` 26, `validation` 2.
- K6-15 core misc (286 occurrences, 1 d): `arguments` 59, `command` 43, `i18n` 39, `parse_diagnostics` 31, `doc_facts`
  27, `test_category_descriptions` 23, `integration` 21, `type_info` 20, `utf8_argv` 19, `integration_support` 4.
- K6-16 remainder (172 occurrences, 1 d): the 19 units with 2-20 occurrences each (`help_stack_probe` 20 …
  `posix_compliance` 2).

  Unit names drop the `aclida_` prefix and `_tests` suffix after the first batch; the batches cover all 97 units.

- **K7, examples and docs** (3 batches, 1 d each; Haiku). K7-1: the 14 smallest examples; K7-2: the 13 others;
  K7-3: `docs/guide/` pages and recordings that show code, README, CHANGELOG (no `!`). Sites: 40 + 27 + 247 + 184 +
  211 + 68.
- **K8, removal and close** (M, 2 d; **proof: Sonnet**). Scope: delete `Root_Command_Access`, `New_Root_Command`,
  the access factories, the legacy store, `Arguments.Handle`; SPARK On per § 3.3; baselines ratcheted; KI-051 closed
  in `docs/known-issues.md`.

Total about 48 developer days (10 weeks of lots): K0 1, K1 4, K2 3, K3 2, K4 6, K5 2, K6 24.5, K7 3, K8 2. The
legacy/new separation (K3-K7) is what lets the test units migrate in batches while one test binary keeps compiling,
without the "foreign slots" that F-002 rejects: no application-allocated object ever enters an owned store, and
`Destroy` only exists on new roots.

### 5.3 K1 feasibility and measurement protocols (review T2, T3)

**K1a probe on the real code** (`spikes/ki-051-ownership-2/k1a-probe/`, `k1a.patch`, reverted after the run).
The registry `Command_Vectors` (`aclida-cli-command.ads:813-814, 823`) became a
`SPARK.Containers.Formal.Unbounded_Vectors` of the real `Command` record (with its `Category_Access` component),
with no preallocation; the four calls of the body were unchanged. Results, against an unmodified control run:

- `alr -n -C libs/cli build`: rc 0, no compiler message (control: rc 0);
- `tools/prove.sh cli -- -k --mode=flow` then `tools/ci/check_prove_flow.sh`: "ok — no finding beyond the
  baseline", 30 findings, the normalised finding lines identical to the control's (35 lines, empty `diff`);
- `gmake prove-unit UNIT=libs/cli/src/aclida-cli-command.adb`: 32 findings, as many as the baseline holds for the
  unit; `gmake prove-diff CRATE=cli`: **red, 3 NEW findings**: the equivalence obligations of `Commands_Equal`
  (`spark-containers-parameter_checks.ads:32,37,42`), which the baseline already holds for the bounded instance and
  which moved with the instance path. K1a therefore supplies the three lemmas (or an expression completion of
  `Commands_Equal`, `aclida-cli-command.ads:501`), a net decrease of 3, about half a day of proof work.

The formal route is kept. Plan B (`Ada.Containers.Vectors` behind an `Off` private part) is not needed and would
turn the proved registry queries into `Off` boundaries. The 2026-11-28 lesson does not apply: its errors came from
the container's default equality on an `access all` element component (`aclida-cli-arguments.ads:154`); here the
equality is the supplied `Commands_Equal` and `Category_Access` is `access constant` (`:193`). Cost of
K1a recalibrated to 1.5-2 d (above). The size gain and the vss suite are measured by the protocol below.

**vss protocol for K1a/K1b** (thresholds decided now, measured before K1 is declared closed):

1. `cd libs/cli/tests && STRING_TYPE=vss alr -n build`, then in the same shell `ulimit -v 6000000` and
   `./bin/vss/aclida_cli_tests > k1-vss-suite.txt 2>&1`. The test main prints `VmHWM` from `/proc/self/status` at
   exit (two lines added in K1b, test code). Accept: exit status 0; the same number of tests passed as on
   `standard`; no `Storage_Error`; `VmHWM` ≤ 2 GiB (today the suite exceeds 16 GiB; the cap is 6 GiB).
2. Per-root cost: `spikes/ki-051-ownership/measure` extended to declare 500 roots of one command and five options
   each, printing glibc `mallinfo2 ().uordblks` (bytes in use) and `VmRSS` before and after. Accept: in-use bytes
   per root ≤ 64 KiB on vss and ≤ 32 KiB on standard (today 9 128 576 and 2 828 864 bytes of storage per root).
   Before K3 there is no `Destroy`, so this measures the retained cost per root, not a leak.
3. K3 adds the leak protocol: 500 cycles of `Initialize`, the same declarations, `Destroy`, in one process. Accept:
   in-use bytes after cycle 500 equal in-use bytes after cycle 10 (difference 0), on standard and vss. RSS alone is
   not used as evidence of no leak (divergence 13).

## 6. Place in the 1.0.0 plan, ADRs

Order proposed (`docs/plans/2026-11-22-road-to-1.0.0.md`):
1b (done) → **K1a, K1b** → 3, 3b → **K0, K2-K8** → 2 (T3-13) → 2b → 4 … 12.

- K1 first: it restores the vss session gate (red today, BRIEF.md) for every later lot and unblocks the umwi pin
  merge, whose gate failed on the same vss OOM (independent of umwi).
- KI-051 before T3-13: T3-13 proves the validators, which read through `Argument_Access` today; K4/K5 change their
  profile, so the other order proves them twice (C12, claude.md § 6).
- KI-051 relative to 2b: both touch `Run`'s profile and sinks (`root_command.ads:1854-1858, 1884`); KI-051 touches
  79 test files, 2b the presentation call sites. Human choice, Q4.
- Lots 4-7 (KI-045, T3-6a2, T3-1) after K8, so `root_command.adb` is proved once on its 1.0.0 shape.

ADRs: **new ADR-0044** "Root ownership, argument arena and opaque handles" (identity issuer, arena, descriptor
membership, `Destroy`, bindings); **ADR-0015** amended (representation of a captured handle: opaque value, read
through `Values`, bound by `Bind`; intent unchanged); **ADR-0011** amended (storage: arena slots, typed values in
family representation, extensions keep declaration data); **ADR-0042** amended (binding carriers by value with an
access-to-subprogram `Pre`; `Run` / `Invoke` not `Always_Terminates`; Q3 outcome); **ADR-0043** amended
(occurrence state stored in the arena slot). ADR-0037/0038 unchanged (extensions stay caller-owned).
`docs/proof/boundaries.md` gets the new boundary list in K8.

## 7. Requirements to change (each change traced by `meta.decision`, D of 2026-11-28)

- `requirements/llr/llr_4_handler_captured_arg_access.yaml`: captured handles are opaque values bound with the
  handler; reads go through `Values`.
- `requirements/llr/llr_6_execution_context_narrow.yaml`: the context carries no view of the values.
- `requirements/llr/llr_5_validation_callback_arg_ref.yaml`, `llr_9_val.yaml`: validator callbacks get `Values` and
  handles; rules hold index leaves and are owned.
- `requirements/hlr/hlr_1_cli_commands.yaml` (root creation) and `hlr_3_cli_validation.yaml` (rules): `Initialize` /
  `Destroy`, ownership. New LLRs (EARS): "When the owner destroys a root, the framework shall reclaim every object
  the root owns"; "The framework shall never issue a root identity twice"; "While a root is live, a declaration
  shall keep every handle issued by the root owned"; "When the identity space is exhausted, initialization shall
  be a precondition failure"; arena capacity. The CONOPS leaf for an application's lifecycle must be checked first;
  if none covers it, its text goes to the human before the HLR (rule of the `hlr` agent).
- `requirements/llr/llr_1_cmd.yaml:418-436` gains the single-task constraint on declaration.

## 8. Risks

- **R1** uxstring proof unavailable (crash and legality errors, § 3.5). Certain today. Mitigation: Q2; upstream
  report with probe a; recheck at each GNATprove or anystrings upgrade; execution stays on the 5 backends.
- **R2** the handler's precondition at the call is not proved (ADR-0042 boundary, § 3.4). Certain. Impact: a misuse
  by a non-SPARK client is caught only with assertions. Mitigation: `Bind` proves ownership; Q3; guide requires
  `-gnata` in debug builds.
- **R3** typed values move to their family representation (lists of ADR-0043, fixed point, enumerations). Medium;
  K2/K4 take longer. Mitigation: spike the string and list families first, inside K2.
- **R4** migration churn (79 test files, 27 examples, recordings). Certain; costs time. Mitigation: the K3
  separation, Haiku batches, the grep ratchet.
- **R5** formal unbounded vectors change the proof obligations of the registry queries. Medium; proof rework in
  `command.adb`. Mitigation: K1 split, `prove-unit`, the same `Length` / `Element` model.
- **R6** non-SPARK applications forget `Destroy`. Certain; one root leaked at exit, harmful in loops. Mitigation:
  documented obligation, the tests' teardown; SPARK users get the leak check.
- **R7** a stale handle with assertions disabled reads the current root's slot. Low; a wrong value, never a dangling
  access. Mitigation: Q6; tests and examples build with `-gnata`.
- **R8** heap exhaustion (`Storage_Error`) during declaration. Low; outside AoRTE (SPARK assumes that allocation
  succeeds). Mitigation: documented; declarations are bounded by the capacities.

## 9. Findings of the two reviews

Every P1 and P2 finding is treated; none is refuted.

- **F-001** (P1): no wrap: `range 0 .. 2**63-1`, `Pre` / `Post` on `Issue`, `Initial_Condition` proved at the main;
  negatives `k2-neg_identity.adb:17,27,41`.
- **F-002** (P1): no foreign slots: K3 keeps the legacy store separate (one store per root), `Destroy` only exists on
  new roots, hard grep gate in K8.
- **F-003** (P2): spike 2 covers a stored access-to-subprogram callback with copied handles, same-place
  re-initialization, a typed generic, growth; its claims are bounded by its README tables.
- **F-004** (P2): K1 split; a named capacity `Pre` at every mutator; `prove-unit` gate; exact-capacity tests; argv
  never sizes these vectors.
- **F-005** (P2): R1 narrowed to the measured shapes and versions; today's crates measured on uxstring (§ 3.5); Q2
  amends the criterion.
- **F-006** (P3): Q6 states the assertion-disabled semantics; Q2 includes the criterion change; anti-wrap settled.
- **C1** (P1): `Values` is a separate `in` parameter (spike 2, oracle d); `Execution_Context` holds no view.
- **C2** (P1): form (b), `Bind` with `Env` by value and the `Pre` of `Handler_Access`, is proved; form (a) is
  rejected by SPARK ("access to subprogram with global effects", `k2-neg_bind_global.adb:9`) and its read is not
  provable (`k2-neg_handler.adb:8`).
- **C3** (P1): the uxstring oracle is replaced by § 3.5 and Q2.
- **C4** (P1): K1 first, no API change.
- **C5** (P1): totals and measured sites (§ 5.1); the standard tier and the flow gate in every gate; coexistence by a
  separate legacy store; Haiku only for K6 and K7.
- **C6** (P2): the growing table is spiked (oracle b); pages are not needed for dense indices.
- **C7** (P2): as F-001.
- **C8** (P2): `Destroy` is total, no `Pre` (spike 2 `K2.Roots.Destroy`).
- **C9** (P2): extensions stay caller-owned (ADR-0037/0038); codex's question 2 is dropped.
- **C10** (P2): the single-task constraint is documented (§ 2, header of `K2.Identities`).
- **C11** (P2): descriptor membership is proved; the tag forms were tried and rejected (spike 2 README).
- **C12** (P2): K1 now, KI-051 before T3-13; the order with 2b is Q4.
- **C13** (P2): spike 2 adds the reuse of a moved owner, a forgotten child, same-place re-initialization, the last
  identity, growth, the open hierarchy, the handler; root private part `Off` needs the annotation (§ 3.1).
- **C14-C16** (P3): KI-051 everywhere; one life predicate (`Is_Live`) and ghost `Owns`; citations corrected below.

C16 corrections: the parent-before-child invariant is `Is_Tree` at `aclida-cli-command.ads:850-855`; hooks are not at
`root_command.ads:321`; `SYNTHESIS.md:24` of the lib-split study does not say the split owns no CLI handle.

## 10. Divergences codex / claude, decided

1. Handler read view: a separate `Values` `in` parameter (C1; spike 2, oracle d).
2. Transport of captures: `Bind` generic, `Env` by value, `Pre` on the access-to-subprogram (spike 2, oracle d and
   its negatives).
3. Identity: strictly increasing, no wrap (F-001; spike 2, oracle a).
4. Precondition of `Destroy`: none, it is total (spikes 1 and 2).
5. Cell storage: a growing owning table for arguments; heap-backed bounded vectors for commands (oracle b; K1).
6. Size fix: first, K1 (BRIEF.md, vss OOM; C4).
7. Argument declaration: in place `Add_*` with an `out` handle, a value `Insert` inside (human choice, Q5).
8. Shape of `Run`: a function with `Side_Effects` (spike 2, oracle e).
9. Extensions: caller-owned references (C9; ADR-0037/0038).
10. `Nested_App`: a second library-level fixture root, as codex says (`Command_Handler` is library-level).
11. Plan order: K1 now; KI-051 before T3-13 (C12); the order with 2b is Q4.
12. uxstring: not provable today; the criterion is Q2 (§ 3.5).
13. Run-time proof of no leak: live bytes and blocks per init/destroy cycle, not RSS alone, as codex says (§ 4 of
    codex.md); the K1b and K3 gates log both.
14. Heap exhaustion: outside AoRTE, documented (R8), as codex says.
15. Coexistence during the migration: a separate legacy store, no foreign slots (F-002).
16. Client leak check: proved through a SPARK private part; the annotation is needed if it turns `Off` (§ 3.1).
17. claude.md weak points: growth is now spiked; `tools/prove.sh:198` is the `STRING_TYPE` default, not a
    standard-only gate (§ 3.5).

## 11. Questions for the human

Framework citations are under `/home/heziode/workspaces/aclida-next/existing/frameworks/`.

**Q1. Do we run a "size" lot first (K1a + K1b), with no API change, before the ownership work?**
It restores the vss session gate and unblocks the umwi pin merge, whose gate failed on the same vss OOM.
- (a) yes, now, before lots 3 and 3b and before K0;
- (b) inside the KI-051 sequence, after K0;
- (c) only lower `Max_Commands` (1400 × 2.3 MB still exceeds 3 GB under vss).
- Practice: no framework preallocates its registry. clap holds `args: MKeyMap` and `subcommands: Vec<Command>`
  (`clap/clap_builder/src/builder/command.rs:100-101`, `mkeymap.rs:17,94`), cobra `commands []*Command`
  (`cobra/command.go:221`), picocli `ArrayList` (`picocli/src/main/java/picocli/CommandLine.java:6272`).
- **Recommendation: (a).**

**Q2. Does uxstring proof count for 1.0.0, and how is the criterion worded?** Today's text
(`docs/plans/2026-11-22-road-to-1.0.0.md:9-12`): "1.0.0 ships when `libs/cli` is formally proved: 0 unproved check
on all `SPARK_Mode => On` code, and `Off` boundaries reduced to the unavoidable". It names no backend. One blocking
unit per crate shows that uxstring cannot reach zero today (§ 3.5), and GNATprove 15.1.0 crashes on it.

- (a) amend the criterion to this text: "1.0.0 ships when `libs/cli` is formally proved **on the `standard` string
  backend**: 0 unproved check on all `SPARK_Mode => On` code, and `Off` boundaries reduced to the unavoidable (I/O,
  calls into user code), each justified in `docs/proof/boundaries.md`. Every backend builds and passes the CLI suite
  and the e2e scenarios. Proof on the other backends is not a release criterion; its status is published in the
  release notes." Matrix:

  | backend | build | CLI suite + e2e | proof (gate) | proof (reported) |
  |---|---|---|---|---|
  | standard | required | required | **required, 0 unproved** | — |
  | wide_wide_string | required | required | not required | decision Q2-bis below |
  | vss | required | required | not required | decision Q2-bis below |
  | uxstring | required | required | not required | "not provable with GNATprove 15.1.0" |
  | wide_string | required | required | not required | not run |

  Q2-bis (separate decision under (a)): should a wide_wide_string and vss proof run be published with 1.0.0
  (spike 2 proves the same 368 checks on both; libs/cli has never been proved on them), or only standard?
- (b) make uxstring proof a 1.0.0 criterion: needs a non-controlled representation in anystrings (sibling change,
  human OK), explicit defaults on every `String_Type` component, and a GNATprove fix or workaround, date unknown;
- (c) drop the uxstring backend from 1.0.0.
- Practice: none of the eight frameworks is formally proved; they test on their runtimes (not a precedent).
- **Recommendation: (a)**, Q2-bis "standard only, others published when they reach zero", rechecked at each
  GNATprove or anystrings upgrade, with probe a reported upstream.

**Q3. Where does the proof of a handler call stop (§ 3.4)?** A dispatching ghost validity, open or closed class,
leaves 4 termination checks unproved (review T1); calling an `Off` body from the proved core breaks ADR-0042's
effect and E-pull rules (review R4-001).

- (a) E-pull as ADR-0042 writes it (spike 2 r5, 0 unproved): the core returns an action and never calls user code;
  the `Off` dispatch B-CB-1 calls the handler and turns an exception into an outcome (callback-error, exit 3); the
  `Off` driver B-CB-2 executes the action and reports the outcome; `User_Code.World` is declared and propagates.
  `Bind` proves that the captured handles are owned. At the call the handler's precondition is evaluated only with
  assertions enabled (`Assertion_Error` on misuse); without assertions a misuse reads the current root's slot at
  that index (a wrong value, never a dangling access, `run-standard-noassert.txt`). In libs/cli this reuses the
  existing B-CB-1 and B-CB-2 (K4);
- (b) amend ADR-0042 so that the driver may be `SPARK_Mode => On` (only the dispatch B-CB-1 stays `Off`): the driver
  then has its `Post` and the dispatch's `Pre` proved instead of trusted, with `User_Code.World` still declared and
  propagated and the core still free of user code. Justification: in the spike the driver has no exception handler
  and no I/O, so nothing forces it `Off`. Cost: an ADR amendment, and libs/cli's driver (`Execute_Command`) does
  more than the spike's (loop, middleware continuation, exception re-raise) and may not prove; not recommended by
  default;
- (c) keep the dispatching ghost validity and justify the 4 termination checks with `pragma Annotate (GNATprove,
  False_Positive, …)`: not recommended, the class cannot be closed in a way GNATprove uses;
- (d) a closed set of binding shapes with no dispatch, which forbids typed environments per handler.
- Practice: handlers are stored behind dynamic dispatch everywhere: cobra `Run func(cmd *Command, args []string)`
  (`cobra/command.go:136`), click `ctx.invoke(self.callback, **ctx.params)` (`click/src/click/core.py:1269`).
- **Recommendation: (a)**, recorded in `docs/proof/boundaries.md` (B-CB-1 amended, B-CB-2 unchanged) and ADR-0042.

**Q4. KI-051 (K0, K2-K8) before or after the library split 2b?**
- (a) before 2b (and before T3-13): 2b's X5 spike is then written against the new root API;
- (b) after 2b: 2b's presentation changes land first, KI-051 rebases 79 test files on them.
- Practice: not applicable (planning).
- **Recommendation: (a).**

**Q5. How are arguments declared (divergence 7)?**
- (a) in place through the root: `Add_Flag (App, Cmd, Verbose, Long_Name => …)`, today's factory parameters,
  handle `out`;
- (b) a value first, then `Add (App, Cmd, Spec, Verbose)`.
- Practice: (a) is cobra (`cmd.Flags().BoolVarP`, flags on the command, `cobra/command.go:156`), click, commander.js,
  cliffy; (b) is clap (`command.rs:100` `args`, `Command::arg` takes an `Arg` value).
- **Recommendation: (a)**, with (b) as the internal `Insert`.

**Q6. What does a stale or foreign handle do when assertions are disabled?**
With `-gnata` it is `Assertion_Error`; in SPARK clients it is a static rejection. Without assertions the index is
bounds-checked against the current table: no dangling access, but the read returns that index of the current root.
- (a) precondition only (ghost `Owns`), with this semantics documented and the guide requiring `-gnata` in debug;
- (b) also a public non-ghost `Owns` for non-SPARK callers to test;
- (c) a checked accessor that raises on misuse in every build (a run-time guard in a SPARK unit: defensive code,
  contrary to the SPARK way).
- Practice: clap panics in debug on an unknown id (`clap/clap_builder/src/parser/matches/arg_matches.rs:1319-1330`)
  and offers `try_get_one` returning an error (`:1081`); picocli throws (`CommandLine.java:9222`).
- **Recommendation: (a)**, (b) only if a real caller asks.

## 12. Revue r3 : réponses

Review `review-of-synthesis-by-terra.md` (NEEDS REVISION). Each finding was checked against the code and the
outputs before the answer.

- **T1 (P1)**: CONFIRMED, corrected. Closed class: same 4 messages
  (`spikes/ki-051-ownership-2/t1-closed-hierarchy.txt`); type invariant on a tagged type refused
  (`k2-probe_invariant.ads:12`); r3 boundary, 366 checks, 0 unproved, then E-pull in r5 (R4-001)
  (`gnatprove-level2-{standard,wide_wide_string,vss}.txt`, `0ccd24e4`); semantics with and without `-gnata` measured
  (`run-standard.txt`, `run-standard-noassert.txt`); § 3.4, Q3 rewritten, `False_Positive` no longer recommended.
- **T2 (P2)**: CONFIRMED, corrected. A K1a probe on the real `Command` record (`k1a-probe/`, reverted): build rc 0, flow
  gate green and identical to a control run, unit proof 32 findings as in the baseline, `prove-diff` red on 3
  relocated equivalence checks of `Commands_Equal` (pre-existing in the baseline for the bounded instance); K1a now
  supplies the three lemmas; plan B evaluated and not needed (§ 5.3); K1a 1.5-2 d.
- **T3 (P2)**: CONFIRMED, corrected. Gate table per sub-lot with justified exceptions (§ 5.2); vss protocol with
  commands and thresholds (§ 5.3: exit 0, same test count, no `Storage_Error`, `VmHWM` ≤ 2 GiB, in-use bytes per root
  ≤ 64 KiB vss / 32 KiB standard, leak difference 0 after K3); K6 split into 16 named batches of 1-2 d on 5577 counted
  occurrences in 97 units; totals recalibrated to about 48 d.
- **T4 (P2)**: CONFIRMED, corrected. The uxstring figures are qualified "one blocking unit per crate" (§ 0, § 3.5);
  Q2(a) is now a textual amendment with a backend matrix and a separate Q2-bis on wide_wide_string/vss proof; Q3
  follows T1's outcome and its (a) states the behaviour without assertions.
- **R4-001 (P1, r4)**: CONFIRMED, corrected. In r3, `K2.Roots.Run` (On, `Global => null`) called `Invoke`, whose body
  was `Off`, directly (`k2-roots.adb:112` at `0ccd24e4`): no `User_Code.World`, no outcome, no driver, contrary to
  ADR-0042 § 2 (declared and propagated effect) and § 4 (E-pull). Spike 2 r5 (`94ec5401`) splits the run into a
  proved core
  (`Prepare_Run`, `Run_Status`, `Global => null`), the dispatch B-CB-1 (`Invoke_Handler` and the `Invoke` bodies,
  `Off`, exceptions caught into `Handler_Outcome`) and the driver B-CB-2 (`K2.Run_Driver.Run`, `Off`), with
  `User_Code.World` declared and propagated to the scenario, the report and the main; 368 checks, 0
  unproved on three backends; B-CB-2 tested per action kind; § 1.2, § 3.3, § 3.4, K4 and Q3 updated (Q3(b) presents
  an ADR-0042 amendment for an `On` driver, not recommended by default).

## 13. Human decisions (2026-11-28)

The study was accepted by Terra r5 (`SOUND`, no finding). Answers to § 11:

| Question | Decision |
|---|---|
| Q1 size lot first | **(a)** K1a + K1b now, no API change, before lots 3/3b and K0; it restores vss and unblocks the umwi pin merge |
| Q2 1.0.0 criterion | **(a) amended, plus Q2-bis "publish"**: proved on `standard` (gate), every backend builds and passes the CLI suite and e2e; a `wide_wide_string` and `vss` proof run is **also published with 1.0.0**. The human notes this may change if the community prefers replacing anystrings with an in-house `Wide_Wide_String` handling |
| Q3 handler proof boundary | **(a)** E-pull as ADR-0042 writes it (B-CB-1 amended, B-CB-2 unchanged) |
| Q4 order | **(a)** KI-051 (K0, K2-K8) before the library split 2b and before T3-13 |
| Q5 argument declaration | **both** (commander.js style): a public per-family specification value plus `Add_* (App, Cmd, Spec, Handle)` with the handle `out` (Codex Astra opinion 2026-11-28: the 61 typed factory profiles keep their parameters and defaults, a named spec is reusable across sub-commands), **and** in-place shortcuts `Add_* (App, Cmd, Handle, Long_Name => …)`. Prototype first: `String_Type` size and copies per backend, insertion initialises the cell before the handle is delivered |
| Q6 stale or foreign handle | **(b)** precondition (ghost `Owns`) **plus a public non-ghost `Owns`** that non-SPARK callers can test |
