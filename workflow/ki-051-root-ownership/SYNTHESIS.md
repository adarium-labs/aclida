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
   (ADR-0015 and ADR-0042 both hold). `Run` is a function with `Side_Effects`.
6. **Size first**: lot K1 (no API change) replaces the preallocated registry with heap-backed bounded containers.
   It brings back the vss session gate and unblocks the pending umwi pin merge (question Q1).
7. **uxstring**: proof is broken today on `libs/common` (21 errors) and `libs/cli` (267 errors in one unit),
   independently of KI-051, plus a GNATprove 15.1.0 crash on heap objects holding a `String_Type` (question Q2).
8. **Residual**: 4 termination checks of the ghost validity of bindings (dispatching ghost calls) stay unproved in
   spike 2 (question Q3).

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
     Post   => Is_Live (Root) and then Identity (Root) = Last_Issued and then Owns (Root, Main)
               and then Bindings_Valid (Root);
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
             and then (if Bindings_Valid (Root)'Old then Bindings_Valid (Root))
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
   with Pre  => Owns (Root, Cmd) and then Bindings_Valid (Root) and then Valid (Values_View (Root), Env),
        Post => Bindings_Valid (Root) and then Values_View (Root) = Values_View (Root)'Old;
end Bindings;

function Run (Root : in out Root_Command; Argv : …; Context : in out Execution_Context) return Exit_Code
with Side_Effects,                                    --  not Always_Terminates: calls user code (ADR-0042)
     Pre  => Is_Live (Root) and then Bindings_Valid (Root),
     Post => Is_Live (Root) and then Values_View (Root) = Values_View (Root)'Old and then Bindings_Valid (Root);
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
- `Root_Command.Run`: On for parse and dispatch (`Side_Effects` proved in spike 2); the call into user code stays the
  ADR-0042 boundary.
- `Bindings` generic and the typed generics: On, proved per instance.
- `Validation.Concrete_Conditions` / `_Effects`: On, owned trees (spike 1), K5.
- `Arguments` dispatching operations: On where `Pre'Class` holds (LSP), K4.

### 3.4 Residual: termination of the ghost validity of bindings

`Bindings_Valid` quantifies over the owned bindings and calls `Valid_For`, a dispatching ghost function (the
environment type is open). GNATprove 15.1.0 cannot prove termination of a dispatching call in a function or in an
`Always_Terminates` ghost procedure, and an abstract primitive cannot carry `Always_Terminates` (tried: "incorrect
placement"). Result in spike 2: 4 `medium` termination messages, 396 of 400 checks proved, on standard,
wide_wide_string and vss. libs/cli met the same class (`aclida-cli-completion-shells-backend.ads:60-64`). Every
overriding is an expression function of the generic over the user's ghost `Valid`, so no recursion exists; but no
`Assume` or justification was added. Options are in Q3.

### 3.5 Backends

- standard, wide_wide_string, vss: spike 2 proves the same 400 checks with the same 4 messages. The private-wrapper
  backends need an explicit `:= Null_String_Value` on every `String_Type` component reached by a
  `Default_Initial_Condition` (spike 1, § 4.3 of claude.md).
- uxstring (F-005, C3): GNATprove 15.1.0 crashes on spike 2 (`GNAT BUG DETECTED` in `K2.Arguments.Free`: "This term
  has type bool, but is expected to have type _gnatprove_standard.Main.__type_of_heap -> bool"). Minimal
  reproducer: spike 1 probe a, 25 lines (a record with one `String_Type`, deallocated). Bounded checks of today's
  code (one command, one unit each, `ulimit -v 6000000`, `--mode=all --level=0`):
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

K1 changes no public API, so it does not depend on the ownership design and can start at once (Q1).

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
   K4 --> K6["K6 tests, ~10 batches"]
   K5 --> K6
   K6 --> K7["K7 examples, docs, e2e"]
   K7 --> K8["K8 remove legacy,<br/>SPARK On, close KI-051"]
```

**Gate of every sub-lot** (the "standard tier"): CLI suite on `standard`; `tools/run_e2e.sh` (standard);
`tools/prove.sh cli -- -k --mode=flow` and `tools/ci/check_prove_flow.sh` (flow gate,
`.opencode/ada-lessons-learned.md`);
`gmake prove-diff` (no new finding; a baseline change is a human decision); the coverage ratchet
(`tools/coverage_baseline.json`, never moved to hide a gap). From K1b on, every sub-lot also closes with
`libs/cli/tests/scripts/run-all-backends.sh` and `tools/run_e2e.sh --all-backends` (red on vss today, green after
K1b). Proof lots add `gmake prove-unit UNIT=…` on the changed units with 0 new unproved check.

- **K0, design freeze** (S, 1 d; Opus writes, Terra reviews). Scope: ADR-0044 and the amendments (§ 6),
  requirements (§ 7), this design frozen; docs only. Extra gate: Terra SHIPS, `gmake validate-reqs`,
  `gmake trace-check`.
- **K1a, registry** (M, 1.5 d; **proof: Sonnet**). Scope: `Command_Registry.Commands` becomes a
  `SPARK.Containers.Formal.Unbounded_Vectors`; `Can_Add_Command` before every append, public and internal; the
  internal by-value copies become reads (`root_command-internal.adb:10`). Sites: `aclida-cli-command.ad[sb]`,
  `root_command-internal.adb`. Extra gate: `gmake prove-unit UNIT=aclida-cli-command.adb`; a test at exactly
  `Max_Commands`.
- **K1b, inner vectors of `Command`** (M, 1.5 d; **proof: Sonnet**). Scope: options, aliases, subcommands,
  prerequisites, exit codes (`aclida-cli-command.ads:685-710`), same discipline. Extra gate: the vss suite under
  `ulimit -v 6000000` green, peak RSS and live blocks per root against `measurements/`; the T3-8 KI-037 checks
  (8 MiB stack); sizes from `spikes/ki-051-ownership/measure`.
- **K2, arena and identities** (M, 3 d; **proof: Opus**). Scope: new `Identities` and `Argument_Arena` (growing owning
  table, descriptors, family value state, `View` / `Extends`), from spike 2, not wired yet. Extra gate: the units
  have 0 unproved check and their leak checks are proved; AUnit tests of stale, foreign and re-initialized handles
  under `-gnata`.
- **K3, limited root** (M, 2 d; **proof: Sonnet**). Scope: `Root_Command` limited private, `Initialize` / `Destroy`,
  owned arena and bindings. The legacy path is kept **separate**: a root uses either the legacy access store or the
  arena, never both (invariant `Legacy_Count = 0 or else Arena_Count = 0`); legacy roots keep today's API and leak
  as today until K8. Sites: `root_command.ad[sb]` (the 416 legacy references stay). Extra gate: `Destroy` frees the
  owned store; callbacks tested on both kinds of root; the grep ratchet on legacy sites starts.
- **K4, handles and handlers** (L, 5-6 d; **proof: Opus**). Scope: `Add_*` through the root with `out` handles
  (untyped and the six typed generics, descriptors, family values); the `Bindings` generic; `Run` with
  `Side_Effects`; built-ins dispatched internally and `Current_Root` deleted; `Command_Handle`. Sites: the new path
  for 994 `Argument_Access` / `Flag_Access` and 126 `Current_Root` references in src, the 6 generics. Extra gate:
  new-API tests for each generic; e2e unchanged; Q3 applied.
- **K5, owned rule trees** (M, 2 d; **proof: Sonnet**). Scope: index leaves, `Add_Constraint` moves the tree in, env
  entities and value-provider bindings by handle. Sites: 98 rule references in src. Extra gate: the trees' leak
  checks proved; rule tests.
- **K6, tests** (about 5 d; Haiku with the K4 pattern file). Scope: about 10 batches of 6-8 files: `New_App` plus
  `Destroy` in teardown, `out` handles, `Bind`, reads through `Values`; `Nested_App` becomes a second library-level
  fixture root (divergence 10). Sites: 1297 + 307 + 456 + 1765 + 245 + 416 + 648 + 287 over 79 files. Gate per
  batch: suite green, the legacy-site grep falls, peak RSS logged.
- **K7, examples and docs** (2-3 d; Haiku). Scope: the 27 examples, the `docs/guide/` pages and recordings that show
  code, README, CHANGELOG (no `!`). Sites: 40 + 27 + 247 + 184 + 211 + 68. Extra gate: `run_e2e.sh --all-backends`,
  docs build, goldens.
- **K8, removal and close** (M, 2 d; **proof: Sonnet**). Scope: delete `Root_Command_Access`, `New_Root_Command`,
  the access factories, the legacy store, `Arguments.Handle`; SPARK On per § 3.3; baselines ratcheted; KI-051 closed
  in `docs/known-issues.md`. Extra gate: grep of the legacy names = 0 (hard gate, F-002), `prove-diff` net decrease,
  Terra SHIPS.

Total about 25-27 developer days (5 weeks of lots). The legacy/new separation (K3-K7) is what lets the 79 test files
migrate in batches while one test binary keeps compiling, without the "foreign slots" that F-002 rejects: no
application-allocated object ever enters an owned store, and `Destroy` only exists on new roots.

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
- **R2** ghost validity of bindings: 4 termination checks (§ 3.4). Certain. Mitigation: Q3.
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

**Q2. Does uxstring proof count for 1.0.0?** The criterion says "libs/cli formally proved" without a backend.
Today uxstring proof fails on `libs/common` and `libs/cli` (§ 3.5), and GNATprove 15.1.0 crashes on any heap
object holding a `String_Type`.
- (a) amend the criterion: proof on `standard` (gate), checked on `wide_wide_string` and `vss` at lot close;
  uxstring executed on every backend but not proved, until GNATprove is fixed; report probe a upstream;
- (b) make uxstring proof a 1.0.0 criterion: needs a non-controlled representation in anystrings (sibling change,
  human OK) and a GNATprove fix or workaround, date unknown;
- (c) drop uxstring from 1.0.0.
- Practice: none of the eight frameworks is formally proved; they test on their runtimes (not a precedent).
- **Recommendation: (a)**, rechecked at each GNATprove or anystrings upgrade.

**Q3. How do we close the 4 termination checks of the bindings' ghost validity (§ 3.4)?**
- (a) keep full proof of the handler call and justify these 4 checks with `pragma Annotate (GNATprove,
  False_Positive, "might be nonterminating", reason)`, listed in `docs/proof/boundaries.md` (a justification, not
  an `Assume`; it would count as "Justified", not "Unproved");
- (b) put the dispatch from `Run` to the handler behind the ADR-0042 `Off` boundary ("calls into user code", already
  allowed by the criterion): no dispatching ghost validity, `Bind` still proves `Valid` at binding time, and the
  handler's `Pre` at the call is checked at run time only;
- (c) a closed set of binding shapes (no dispatching), which would forbid typed environments per handler.
- Practice: handlers are stored behind dynamic dispatch everywhere: cobra `Run func(cmd *Command, args []string)`
  (`cobra/command.go:136`), click `ctx.invoke(self.callback, **ctx.params)` (`click/src/click/core.py:1269`).
- **Recommendation: (a)**: the proof of the handler call is the point of ADR-0015 under D; (b) is the fallback.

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
