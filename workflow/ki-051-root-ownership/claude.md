# KI-051 study: ownership and lifetime of a root command (Claude)

Status: study for the human, 2026-11-28. Branch `study/ki-049-root-ownership` at `7af0798f` (base main `01032d41`;
`libs/cli/src` is identical in both, so every `file:line` below holds for main).
Nothing under `libs/`, `docs/adr/` or `requirements/` changed. The defect is **KI-051** (KI-049 and KI-050 are
the `shortcut add` defects, `docs/known-issues.md:25-26`); the folder was then named `ki-049-root-ownership`.
Inputs: `BRIEF.md` (decision D, do not reopen), the code at `01032d41`, `existing/frameworks/`, and the spike
`spikes/ki-051-ownership/` (§ 7, commands and outputs).

## 0. Recommendation in short

1. Implement D as **two layers**. An *argument arena* package (`Aclida.CLI.Argument_Arena`) owns every
   argument object behind a pool-specific access type that no client can name. A `limited private` root owns
   one arena, the command registry, the rule trees and the built-in surface. `Initialize` / `Destroy` bracket
   the root's life. `Destroy` frees everything, and frees the rule trees recursively.
2. **Handles = root identity + index** (64-bit modular identity issued by `Initialize`, never 0). They are
   opaque, and their only accessors are ghost. Each accessor has the precondition `Owns (Values, Handle)`.
   After `Destroy`, or with another root's handle, `Owns` is False. GNATprove rejects the call statically in
   SPARK code, `-gnata` rejects it at run time elsewhere, and there is never a dangling access. The spike
   proves all of this (§ 7).
3. Arguments are **declared through the root** (`Add_Flag (App, Cmd, Verbose, Long_Name => …)`, with `Verbose`
   an `out` handle). The root copies the class-wide value into its arena, so no public access value into the
   tree ever exists. The typed generics keep their parameter lists and gain typed handles.
4. A handler receives a **read-only view of the arena**: `(Values : Argument_Arena.Arena; Context : in out
   Execution_Context)`. It reads `Get_Flag (Values, Verbose)`. This is clap's model: the handler gets the
   matches, not the command.
5. **Size first.** The registry and the inner vectors of `Command` become heap-backed formal unbounded vectors.
   The `Max_*` values stay as provable capacity bounds, but they are no longer preallocated. That brings a
   root from 2.8 MB (standard) / 9.1 MB (vss) down to roughly the size of its contents. It is also a
   prerequisite of D: a limited root declared on the stack would overflow the 8 MiB stack under vss (KI-037).
6. Migration is in 9 ordered sub-lots (§ 5). The first one (size) restores the vss suite at once and changes
   no API. Place it right after lot 1b and before T3-13 / 2b (§ 6).
7. New risk found by the spike: on the **uxstring** backend GNATprove 15.1 crashes ("GNAT BUG DETECTED") on any
   SPARK reasoning about a heap object that holds a `String_Type`. It also fails flow analysis on a plain
   formal vector of `String_Type`, a shape libs/cli already uses. So uxstring proof is blocked today,
   independently of KI-051, and the proof gate is standard-only (`tools/prove.sh:198`). See § 8 R1.

## 1. The defect, re-measured

The brief's mechanism holds at `01032d41`. `New_Root_Command` allocates `new Root_Command`
(`libs/cli/src/aclida-cli-commands-root_command.adb:1479`) and returns
`Root_Command_Access is access all Root_Command'Class` (`…root_command.ads:127-128`). Nothing frees it. The
other allocations are never freed either:

- built-in flags: `Setup_Builtin_Flags` (`…root_command.adb:1460-1468`) and `New_Flag`
  (`aclida-cli-arguments.adb:614`);
- arguments allocated by the typed factories: `aclida-cli-types-constrained-integers.adb:69-291` and the five
  sibling generics;
- rule conditions: `new Present_Condition'(Target => Option_Instance)` and its siblings
  (`aclida-cli-validation-concrete_conditions.adb:334-366`).

Arguments are created *before* the root, as library-level access constants
(`examples/hello_world/src/hello_world_handler.ads`), and the root stores the access values it receives
(`Custom_Arg_Entry.Arg`, `…root_command.ads:2266-2269`).

Storage size measured by the spike (`spikes/ki-051-ownership/measure/sizes.txt`), in bytes,
`'Max_Size_In_Storage_Elements`:

| backend | `String_Type` | `Flag` object | `Command` slot | `Command_Registry` | `Root_Command` |
|---|---:|---:|---:|---:|---:|
| standard | 48 | 248 | 11 016 | 2 812 976 | 2 828 864 |
| wide_wide_string | 48 | 256 | 11 016 | 2 812 976 | 2 828 864 |
| uxstring | 64 | 384 | 17 160 | 4 385 840 | 4 403 792 |
| vss | 112 | 768 | 35 592 | 9 104 432 | 9 128 576 |

The registry (`Commands : Command_Vector (Max_Commands)`, `aclida-cli-command.ads:822-823`, 256 slots) is 99.4 %
to 99.7 % of a root. Each slot carries `Options : Par.Option_Vector (Par.Max_Options)` and the other bounded
vectors inline (`aclida-cli-command.ads:685-710`). These figures match the brief's RSS per root (2.7 MiB /
8.8 MiB). One root costs as much whether it declares one command or 256.

There are two defects, and they compound. The leak multiplies the size by the ~1400 roots of the suite, and
the size makes each leaked root expensive. Fixing either one alone does not restore the vss suite under a
6 GiB cap: 1400 × 9.1 MB ≈ 12.7 GB without the leak fix, and leaked roots with no size fix.

## 2. Q1: target public API

### 2.1 Shape

```mermaid
flowchart TB
   App["Root_Command (limited private)"] --> Reg["Command registry<br/>formal unbounded vector of Command"]
   App --> Arena["Argument_Arena.Arena (limited private)<br/>owned class-wide arguments"]
   App --> Rules["rule trees (owned, recursive)"]
   App --> Builtins["built-in surface<br/>(help/version flags = arena entries)"]
   App --> Hooks["hooks, middleware, handlers<br/>(access-to-subprogram, not owned)"]
   App --> Ext["providers, translators, backends<br/>(user objects, non-owning, unchanged)"]
   H1["Command_Handle"] -. "Owns (App, H)" .-> Reg
   H2["Flag_Handle / typed handles"] -. "Owns (Values, H)" .-> Arena
```

What the root **owns** (frees in `Destroy`): the arena, the registry, the rule trees, the env-entity table,
the examples, the doc facts, the metadata. What it **references without owning**: handlers, hooks and
middleware (access-to-subprogram values), value and shortcut providers, translators, shell backends supplied by
the application, and categories (`Category_Access is access constant`, `aclida-cli-arguments.ads:193`). Those
are application objects, normally at library level, and stay as they are (ADR-0042 callback carriers).

### 2.2 Root (sketch, `Aclida.CLI.Commands.Root_Command`)

```ada
type Root_Command is limited private
  with Default_Initial_Condition => not Is_Live (Root_Command) and then Is_Reclaimed (Root_Command);

type Command_Handle is private;                       --  replaces the public Command_Id subtype

function Is_Live (Root : Root_Command) return Boolean with Ghost, Global => null;
function Is_Reclaimed (Root : Root_Command) return Boolean with Ghost, Global => null;
function Owns (Root : Root_Command; Cmd : Command_Handle) return Boolean with Ghost, Global => null;
function Main (Root : Root_Command) return Command_Handle
  with Pre => Is_Live (Root), Post => Owns (Root, Main'Result);
--  Root-level views of the arena (the handler gets the arena itself, § 2.4): Owns (Root, Flag) is
--  Argument_Arena.Owns of the root's arena, and so are Get_Flag (Root, Flag) and the typed Get_Value.
function Owns (Root : Root_Command; Flag : Flag_Handle) return Boolean with Ghost, Global => null;

procedure Initialize
  (Root        : in out Root_Command;
   Name        : String_Type;
   Description : String_Type := Empty_String;
   Handler     : Command_Handler := null)
with
  Global => (In_Out => Identity_State),
  Pre    => Is_Reclaimed (Root),
  Post   => Is_Live (Root) and then Command_Count (Root) = 1;

procedure Destroy (Root : in out Root_Command)
with Global => null, Post => not Is_Live (Root) and then Is_Reclaimed (Root);

procedure Add_Subcommand
  (Root    : in out Root_Command;
   Parent  : Command_Handle;
   Name    : String_Type;
   Child   : out Command_Handle;
   Handler : Command_Handler := null;
   Mode    : Command_Mode := Mode_Default)
with
  Pre  => Owns (Root, Parent) and then Command_Count (Root) < Max_Commands,
  Post => Owns (Root, Child)
          and then Command_Count (Root) = Command_Count (Root)'Old + 1
          and then Kinds (Root) = Kinds (Root)'Old;        --  + the other ghost frames, as in the spike

--  Every setter takes the root in out and a command handle; every query takes it in.
procedure Set_Version (Root : in out Root_Command; Version : String_Type) with Pre => Is_Live (Root);

function Run (Root : in out Root_Command; Argv : String_Vectors.Vector) return Exit_Code
with Side_Effects, Pre => Is_Live (Root), Post => Is_Live (Root);     --  SPARK functions with side effects
```

`Run` stays a function, marked `Side_Effects` (SPARK ≥ 24), so the 31 examples keep
`Status := Root.Run (App);`. SPARK only allows such a call as the right-hand side of an assignment, so a test
that writes `Assert (Run (App, Argv) = 0)` gets a temporary (`ada-lessons-learned.md:278` describes how an
`in out` function made today's flow pass fail). The other choice, `procedure Run (Root; Argv; Status : out)`,
costs more at the call sites for no proof gain.

The type is limited and private and has no access type, so it cannot be copied or aliased. A program declares
`App : Root_Command;` at library level, or locally in `main` once the size lot is done (§ 4).

### 2.3 Arguments and typed generics

Arguments are declared through the root. The parameter lists of today's factories move unchanged onto `Add_*`;
only the handle becomes an `out` parameter:

```ada
--  Aclida.CLI.Arguments (untyped flag)
procedure Add_Flag
  (Root        : in out Root_Command;
   Owner       : Command_Handle;
   Flag        : out Flag_Handle;
   Long_Name   : String_Type := Empty_String;
   Short_Name  : Character_Type := Character_Type'Val (0);
   Description : String_Type := Empty_String;
   …)                                                   --  the New_Flag parameters, unchanged
with
  Pre  => Owns (Root, Owner) and then Has_Declaration_Capacity (Root)
          and then not Has_Conflicting_Declaration (Root, Owner, Long_Name, Short_Name),
  Post => Owns (Root, Flag) and then not Get_Flag (Root, Flag);

--  Inside generic Aclida.CLI.Types.Constrained.Integers (T)
type Option_Handle is private;                          --  typed: cannot be passed to another instance
procedure Add_Option (Root : in out Root_Command; Owner : Command_Handle; Option : out Option_Handle; …);
function Has_Value (Values : Argument_Arena.Arena; Option : Option_Handle) return Boolean
with Pre => Owns (Values, Option);
function Get_Value (Values : Argument_Arena.Arena; Option : Option_Handle) return T
with Pre => Owns (Values, Option) and then Has_Value (Values, Option);
```

Internally, `Add_Option` builds an `Integer_Option'(…)` value and calls the arena's
`Insert (Arena, Owner, Item : Abstract_Argument'Class, Index : out)`. The arena allocates
`new Abstract_Argument'Class'(Item)` in its own pool-specific type. The application never holds an access
value, before or after the declaration. That is the "no public access value into the tree" rule, by
construction.

The hierarchy itself is unchanged (ADR-0011: `Abstract_Argument` / `Argument` / `Option` / `Flag` /
`Environment_Variable`, extended by the typed generics). Only its storage and its handles change.

Practice: in-place declaration on the command is the majority. cobra declares flags on the command
(`cmd.Flags().BoolVarP`); click, commander.js and cliffy do the same (decorators, `.option()`). clap builds an
`Arg` value and moves it into the `Command` (`clap_builder/src/builder/command.rs:74,133`). Aclida's in-place
`Add_*` is the cobra/click shape, and its internal `Insert` of a value is the clap shape.

### 2.4 Handlers, hooks, middleware, validators

```ada
type Command_Handler is access procedure
  (Values : Argument_Arena.Arena; Context : in out Aclida.CLI.Context.Execution_Context);
```

The handler profile is declared next to `Argument_Arena`, below `Execution` in the dependency graph, so there
is no cycle with the root. `Run (Root : in out …)` passes its own arena as an `in` actual (`Root.Arena`), which
is legal because the handler gets no other alias of the root. Hooks, middleware, validation callbacks and
value-provider callbacks that read argument values get the same `Values` parameter.

Built-in handlers (help, version, completion, `__complete`, shortcut, `__dump-registry`) no longer go through
the user handler table. `Run` dispatches them internally with the whole root. That deletes the process-wide
alias `Current_Root : Root_Command_Access` (`…root_command.adb:1183-1222`), which SPARK forbids and D makes
pointless.

`Execution_Context` keeps its present role (path, unknown parameters, diagnostics). It does not hold the arena:
a view stored in a record would be an access discriminant or an observer component, which SPARK rejects or
restricts.

Practice: clap hands the handler `ArgMatches`, the parsed-values store, not the `Command`
(`clap_builder/src/parser/matches/arg_matches.rs:118`). click passes `ctx.params` (`click/src/click/core.py:818`).
cobra passes the `*Command`, and values are read through `cmd.Flags()` (`cobra/command.go:1688`). The majority,
and the shape that suits SPARK, is a read view of the values.

### 2.5 Rules (typed constraints)

`Present (Values, Handle)`, `Absent`, `And_Of`, `Or_Of` and `Not_Of` build an owned condition tree whose leaves
hold **arena indices**, not `Argument_Access` (today `Target : Argument_Access`,
`aclida-cli-validation-concrete_conditions.ads:144-147`). `Add_Constraint (Root, Owner, Rule : in out Rule_Tree)`
moves the tree into the root (`Post => Rule = null`), and `Destroy` frees it recursively. The spike proves this
shape (`Ki051.Conditions`, `Ki051.Roots.Add_Rule`).

## 3. Q2: handle model

```ada
type Flag_Handle is private;           --  full view: record Identity : Root_Identity; Index : Positive; end record
function Owns (Values : Arena; Flag : Flag_Handle) return Boolean is
  (Is_Live (Values)
   and then Identity_Of (Flag) = Identity (Values)
   and then Index_Of (Flag) <= Count (Values)
   and then Is_Flag_Slot (Values, Index_Of (Flag)))
with Ghost;
```

- **Representation.** A handle is a pair (root identity, arena index). `Root_Identity` is `mod 2**64`. 0 means
  "no root", and `Initialize` issues `Successor (Last_Issued)`, skipping 0 on wrap-around. Identity is per root
  and per `Initialize`: re-initializing a destroyed root gives it a new identity.
- **No generation counter.** The tree only grows: no argument is removed before `Destroy`. An index therefore
  never changes meaning during a root's life, and the identity covers the life boundary.
- **Precondition.** Every accessor requires `Owns`. `Owns`, `Identity_Of` and `Index_Of` are ghost, so program
  code cannot inspect or forge a handle.
- **After `Destroy`.** `Is_Live` is False, so `Owns` is False for every handle. SPARK callers get a proof
  failure, `-gnata` raises `Assertion_Error`, and without assertions the index is still bounds-checked inside a
  table, so a dead handle can never become a dangling access.
- **Another root.** Two roots alive at once have different identities. A SPARK client can prove this for roots
  initialized one after the other: the spike proves `not Owns (Other, Verbose)`. A 64-bit wrap-around would
  have to hit an identity still alive, which means 2^64 initializations in one process.
- **Typed handles.** Each typed generic instance has its own handle type. Passing an `Integers` handle to a
  `Strings` instance is a compile-time error. The tag membership that backs the downcast
  (`Integer_Option (Element).Value`) is part of `Owns` for that instance (§ 4.3, R2).
- **Commands.** `Command_Handle` follows the same model and replaces the public `Command_Id` subtype, whose
  `Is_Registered_Command` precondition accepts another root's id that happens to be in range
  (`…root_command.ads:771-776`).

A stronger alternative was considered and rejected: a generic "branded root" (`package App is new Roots.Brand`)
whose handle types are distinct per application, making cross-root use a compile-time error. Tests build
roots in loops (about 1400 per run), so one generic instance per root is not workable.

The practice is the same everywhere: none of the eight frameworks prevents a foreign id statically. clap
panics in debug builds on an unknown id (`arg_matches.rs:1319-1330`) and returns `MatchesError` from
`try_get_one` (`:1081`, `:1311`). picocli throws `PicocliException` (`picocli/…/CommandLine.java:9222`).
The precondition plus `-gnata` is the Ada counterpart of clap's debug panic, and SPARK callers get the static
version.

## 4. Q3 and Q4: SPARK model and size

### 4.1 Ownership inside the tree

- `Argument_Arena` holds `type Argument_Ptr is access Abstract_Argument'Class` (pool-specific), private and
  never exported. Every value of it has exactly one owner, an arena slot. Slots past `Count` are null (arena
  invariant, part of `Is_Live`). `Destroy` frees every slot in a loop whose invariant is "slots 1 .. I are
  null". GNATprove proves the leak checks: at the assignment into a free slot, at deallocation, and at the end
  of scope of a root in the client. The spike proves the client check with the full view in SPARK, so the
  `Ownership` / `Needs_Reclamation` annotation is not needed.
- Rule trees: `type Condition_Ptr is access Condition_Node`, with `Destroy` recursive. The second recursive
  call (`And_Of`) cannot use a structural variant, because once the first call has cleared `C.Left`, `C` is no
  longer the value it had on entry. It uses `Decreases => Size (C)` (ghost `Big_Natural`) instead, and the
  spike proves it.
- Move-in operations (`Add_Constraint`, `Make_And`) take `in out` pointers and end with `Post => X = null`.
  SPARK then forbids reading the moved variable.
- The model is **ghost**: `Kinds`, `Presences`, `Counts` and `Identity`. Every operation states a frame
  condition over it (`Kinds (Root) = Kinds (Root)'Old`, …). `'Old` cannot apply to a limited root, but it
  applies to a ghost function of it. Without these frames a client cannot prove that a handle stays valid
  across an unrelated `Add_*`, and the spike's first run failed exactly there.
- Equality: SPARK only compares pointers with `null`. The model therefore uses `Kinds` and `Presences`, never
  pointer identity.

### 4.2 Which units can be `SPARK_Mode => On`

- `Argument_Arena` (new): On, spec and body (the spike's shape).
- `Root_Command` spec: no `SPARK_Mode` today, with an `Ada.Containers.Indefinite_Vectors` in the private part
  (`…root_command.ads:2208`). Target: On, once the typed rules move to owned trees and that vector goes.
- `Root_Command` body: no `SPARK_Mode` today. Target: On for the declaration and lifetime operations; `Run`
  keeps its Off boundaries (I/O, user callbacks, ADR-0042).
- `Arguments`: no `SPARK_Mode` today. Target: On for the value accessors over the arena; the dispatching
  operations need LSP (`Pre'Class`).
- Typed generics: On today (`…integers.ads:67`) but built on `Argument_Access`. Target: On, with typed handles.
- `Validation.Concrete_Conditions` / `_Effects`: no `SPARK_Mode` today. Target: the spike's owned-tree shape, On.

### 4.3 Backends and `String_Type`

Under `standard`, `wide_wide_string` and `vss` the spike proves with no message, the same 297 checks on each
backend. The private-wrapper backends needed one change: GNATprove cannot see that their private
`String_Type` is default-initialized (no DIC in anystrings), so the root's `Default_Initial_Condition` needs an
explicit default on each `String_Type` component (`Name : String_Type := Null_String_Value`). Under
`uxstring`, GNATprove 15.1 crashes (R1).

The open point for libs/cli is the **open hierarchy**. The spike's `Kinds` model is a closed enumeration
(flag, value). The typed generics add one extension per instance, so `Owns (Values, Option_Handle)` must say
"slot I holds an `Integer_Option'Class` of this instance". There are two provable forms:

- (a) a ghost model `Element (Values, I) return Abstract_Argument'Class` plus a membership test in the
  instance's `Owns`, with frames stating that elements other than I are unchanged;
- (b) a per-slot ghost "kind key" that each instance draws from a library-level ghost counter at elaboration.

Neither is in the spike. Sub-lot K0 settles the form with a second spike (§ 5).

### 4.4 Size (Q4)

**Decision proposed: heap-backed bounded structures, grown on demand.** The `Max_*` values stay as
*capacities*, which are the provable bounds in the preconditions (`Command_Count < Max_Commands`), but nothing
is preallocated.

- `Command_Registry.Commands`: `SPARK.Containers.Formal.Unbounded_Vectors (Command_Id, Command)` instead of
  `Formal.Vectors … (Max_Commands)`. These containers are already used in the root
  (`…root_command.ads:2187-2188, 2302-2303`). Their spec is SPARK and their private part is controlled
  (`sparklib …formal-unbounded_vectors.ads:1026, 1041`), so they free their storage when the root is
  finalized or cleared.
- Inside `Command`: `Options`, `Aliases`, `Subcommands`, `Prerequisites` and exit codes, the same change. A
  `Command` slot shrinks from 11-36 KB to a few hundred bytes. A root costs about its contents.
- `Custom_Args` (`MAX_DECLARATIONS + 6` slots, `…root_command.ads:2260-2285`) and `Provider_Sensitive` become
  the arena and a per-slot field.
- Smaller defaults alone were rejected. A lower `Max_Commands` (say 64) only divides the cost by 4: 1400
  roots × 2.3 MB is still 3.2 GB under vss. It also changes a published capacity and stays proportional to
  the bound, not to the use.
- **KI-037.** The large frames came from by-value copies of the registry. With heap-backed vectors a
  `Command_Registry` value is a few headers, so a stray copy costs little, and a stack-declared
  `App : Root_Command` fits the 8 MiB stack. That makes the size lot a **prerequisite** of D, not an
  afterthought: without it, D moves the 9.1 MB from a leaked heap object onto the stack.
- Proof cost: a formal unbounded vector's model is a functional sequence. Bounded and unbounded vectors expose
  the same `Length` / `Element` model, so the proofs of the registry queries are expected to survive with
  small changes. KI-045 (capacities derived from the input) and T3-3 already lean this way
  (`docs/known-issues.md`, KI-045 "bounded until T3-3 (unbounded containers)").
- Measured alternative, probe f: the arena itself as a formal unbounded vector of `Abstract_Argument'Class`,
  so no SPARK pointer at all. Indefinite elements are allowed (`…unbounded_vectors.ads:13`). Under
  `standard` its own operations prove. The instance then needs termination and equivalence lemmas for the
  dispatching `"="` (four `medium` messages from `spark-containers-parameter_checks.ads:32-42` and
  `…unbounded_vectors.ads:19`). Mutation goes through `Replace_Element` (copy out, change, copy in), and the
  rule trees still need pointers. That is a fallback, not the recommendation (question H5).

## 5. Q5: migration plan

Sites at `01032d41`, counted with grep:

| item | count |
|---|---:|
| `Root_Command_Access` in `libs/cli/src` | 416 |
| `Root_Command_Access` in `libs/cli/tests/src` | 1296 |
| `New_Root_Command` calls in tests | 311 |
| `New_App` helper calls in tests | 456 |
| test files involved | 68 |
| `Argument_Access` / `Flag_Access` in tests and examples | 2299 |
| handler bodies (`Context : in out … Execution_Context`) in src, tests and examples | 279 |
| value reads (`Get_Flag` / `Get_Value` / `Has_Value` / `Get_Values` / `Get_Flag_Count`) in tests and examples | 593 |
| examples | 31 |

```mermaid
flowchart LR
   K0["K0 design freeze<br/>ADR + reqs + spike 2"] --> K1["K1 size<br/>heap-backed registry"]
   K1 --> K2["K2 Argument_Arena<br/>new unit, proved"]
   K2 --> K3["K3 limited root<br/>+ transitional shims"]
   K3 --> K4["K4 handles + Values<br/>handler profile"]
   K4 --> K5["K5 rule trees owned"]
   K4 --> K6["K6 tests, batches"]
   K5 --> K6
   K6 --> K7["K7 examples, docs, e2e"]
   K7 --> K8["K8 remove old API,<br/>SPARK On, close KI-051"]
```

Every gate includes the project's standard tier: the CLI suite on `standard`, `tools/run_e2e.sh` (standard),
`gmake prove-diff` (no new finding against `tools/proof_baseline/cli.txt`), `tools/prove.sh cli -- -k
--mode=flow` and `tools/ci/check_prove_flow.sh` (`ada-lessons-learned.md:278`), and the coverage ratchet.

**K0, design freeze** (S, no dependency).
- Scope: ADR-0044 "Root ownership and opaque handles", which amends ADR-0015 (representation of a handle) and
  ADR-0011 (storage). CONOPS/HLR/LLR changes traced by `meta.decision` (FUNC-HCAA-001..005, FUNC-CMD-011,
  `llr_4_handler_captured_arg_access.yaml`, `llr_6_execution_context_narrow.yaml`). Spike 2: open-hierarchy
  `Owns` (§ 4.3 a/b) and the `Values` handler profile against one typed generic.
- Gate: spike 2 proved at level 2 with no message; Terra review of the ADR.

**K1, size** (M, no dependency; may start before K0 closes).
- Scope: heap-backed `Command_Registry` and inner `Command` vectors (§ 4.4). No public API change.
- Gate: the suite on `standard` **and `vss`** under `ulimit -v 6000000`, with peak RSS recorded against
  `measurements/`; the T3-8 KI-037 checks (8 MiB stack).

**K2, argument arena** (M, after K0).
- Scope: new `Aclida.CLI.Argument_Arena` (owned class-wide slots, identity, handles, `Owns`, `Destroy`), SPARK
  On, with unit tests. Not wired into the root yet.
- Gate: the unit has 0 unproved checks and its leak checks are proved; AUnit tests for stale and foreign
  handles under `-gnata`.

**K3, limited root** (M, after K1 and K2).
- Scope: `Root_Command` becomes limited private; `Initialize` / `Destroy`; every operation takes
  `in out Root_Command`. Transitional: `Root_Command_Access` and its overloads stay as thin wrappers
  (`Root.all`), and the root's arena hosts **foreign slots** (allocated by the application, never freed) for
  the old `Add_Flag (App, Flag_Access)` path.
- Gate: the suite is green with no test change; a test shows that `Destroy` frees owned slots only.

**K4, handles and handler profile** (L, after K3).
- Scope: the new `Add_*` that declare through the root with `out` handles (untyped, and the six typed
  generics); built-in flags as arena entries (`Get_Help_Flag` returns a `Flag_Handle`); handler profile
  `(Values, Context)`; built-ins dispatched internally and `Current_Root` deleted; `Command_Handle`.
- Gate: new-API tests for each generic; e2e unchanged.

**K5, owned rule trees** (M, after K4).
- Scope: rule trees with index leaves (§ 2.5); `Add_Constraint` moves the tree in; recursive `Destroy`. Env
  entities and value-provider bindings move to handles (`Env_Entity_Handle.Ptr` is an access today,
  `…root_command.ads:2296-2300`).
- Gate: rule tests green; the tree's leak checks proved.

**K6, tests** (9 × S, after K4 and K5).
- Scope: the tests migrate in **batches of 6-8 files** (about 9 batches over 68 files). Each batch adds
  `Destroy` to its teardown. `Nested_App` (`aclida_captured_run_tests.adb:441,501,568,580`) moves into its
  test's scope.
- Gate per batch: suite green, the grep ratchet on old-API sites falls, peak RSS logged. Last batch:
  `run-all-backends.sh`.

**K7, examples and docs** (M, after K6).
- Scope: the 31 examples, the `docs/guide/` pages and recordings that show code, README, and a CHANGELOG entry
  (no `!`).
- Gate: `tools/run_e2e.sh --all-backends`; the docs build.

**K8, removal and close** (M, after K7).
- Scope: delete `Root_Command_Access`, `New_Root_Command`, the access factories, the foreign slots and
  `Arguments.Handle` (its full view is an access, `aclida-cli-arguments-handle.ads`). SPARK On where § 4.2 says.
  Ratchet the baselines. Close KI-051 in `docs/known-issues.md`.
- Gate: the session-close tier (`run-all-backends.sh`, `run_e2e.sh --all-backends`); `prove-diff` shows a net
  decrease or no change; Terra SHIPS.

The foreign slots in K3-K7 keep a single storage path: the parser sees one table, whether a slot is owned or
foreign. That is what lets the tests migrate file by file while one test binary keeps compiling. Without them,
K4 to K6 would be one big-bang change of about 750 sites. They are a migration device, not an API: they ship
in no release and K8 deletes them. Each batch is mechanical: the same three rewrites (declaration → `out`
handle, `Add_*` call shape, read through `Values`), which a Haiku developer can do with the K4 pattern file.

Effort estimate: K0 1 d, K1 2-3 d, K2 2 d, K3 2 d, K4 4-5 d, K5 2 d, K6 about 5 d, K7 2 d, K8 2 d. Total about
4 weeks of lots (L).

## 6. Q6: interactions and place in the plan

- **Lot 2 (T3-13, validators provable).** The validator callbacks read arguments through `Argument_Access`.
  Proving them, then changing their profile to `(Values, Handle)` in K4/K5, would mean proving them twice. So
  KI-051 K0-K5 should come **before** T3-13.
- **Lot 2b (library split, phase 1).** It changes the CLI public presentation types (help styles, terminal)
  and needs its own study first. KI-051 touches all 68 test files; 2b touches the presentation call sites.
  Doing KI-051 first avoids rebasing 2b's test changes across the root API change. The X5 spike of 2b
  ("empty consumers per archetype") should be written against the new root API.
- **Lots 4-5 (KI-045 capacities).** K1 replaces preallocation with capacities, which is the ground KI-045
  rules on (ADR-0040:132 vs T3-3). K1 should go first, or the KI-045 study should include it.
- **Lots 6-7 (T3-6a2, T3-1, proofs of `cli`).** They must come after K8. Proving `root_command.adb` before its
  API changes would waste the proof (KI-048 P7d already added +69 coverage lines there).
- **Session-close gate.** It is red today on `vss` (the suite is OOM-killed). K1 fixes that alone, without the
  ownership work, so every later lot can close its session properly.

Proposed order: 1b (done) → **K1** → 3 and 3b (small, user-visible) → **K0, K2-K8** → 2 (T3-13) → 2b → 4 … 12.
K1 can start at once, because it changes no public API and K0 does not need to be closed first.

## 7. Q7: spike, `spikes/ki-051-ownership/`

Standalone Alire crate `ki051_ownership` (main `ki051_ownership.adb`). It depends on `anystrings` (path pin
`../../../anystring`), `sparklib` (local `sparklib.gpr` copied from `libs/common`) and `gnatprove`; GNAT 15.2.1,
gnatprove 15.1.0.

- `Ki051.Arguments`: a class-wide tagged hierarchy (`Flag_Argument`, `Value_Argument`), the pool-specific
  `Argument_Ptr`, and `Free`.
- `Ki051.Conditions`: an owned recursive tree with index leaves; `Evaluate` (structural variant); move-in
  `Make_Not` / `Make_And`; recursive `Destroy` (`Decreases => Size`).
- `Ki051.Roots`: the limited private root, ghost identity state, `Initialize` / `Destroy`, opaque
  `Command_Handle` / `Flag_Handle` / `Value_Handle`, ghost `Owns`, frames over the ghost models, and the
  `Add_Rule` move-in.
- `Ki051.Scenario`: a SPARK client with two roots, a rule tree, a simulated parse, handler reads, cross-root
  and post-`Destroy` assertions, and the leak checks at end of scope.
- `ki051_ownership.adb`: the main, SPARK Off. It runs the scenario, then reads a stale handle at run time.
- `src/negative/`: probes that must be rejected, and the uxstring crash probes a-g (`KI051_NEGATIVE=yes`).
- `measure/`: crate `ki051_measure`, built against `libs/cli`, which gives the § 1 table.

### 7.1 Commands and results

```bash
cd spikes/ki-051-ownership
STRING_TYPE=<b> alr -n build
STRING_TYPE=<b> alr -n exec -- bin/<b>/ki051_ownership
STRING_TYPE=<b> alr -n exec -- gnatprove -P ki051_ownership.gpr --no-subprojects -j2 \
   --output=oneline --level=2 --report=all
```

Run (identical on standard, uxstring, wide_wide_string and vss):

```text
scenario: verbose=TRUE force=FALSE output=TRUE rules_hold=TRUE
stale read: rejected by the precondition (Assertion_Error)
```

GNATprove level 2 (`gnatprove-level2-<b>.txt`):

| backend | checks | flow | provers | unproved | messages |
|---|---:|---:|---:|---:|---|
| standard | 297 | 109 | 188 | 0 | none |
| wide_wide_string | 297 | 109 | 188 | 0 | none |
| vss | 297 | 109 | 188 | 0 | none |
| uxstring | — | — | — | — | GNAT BUG DETECTED in `ki051-arguments.adb` (`Free`), R1 |

On standard the 297 checks split into: run-time checks 121, assertions 13, functional contracts 42, termination
58, initialization 22, data dependencies 39, flow dependencies 2. Among the infos:
`ki051-scenario.adb:9:07` and `:10:07` "absence of resource or memory leak at end of scope proved", for the two
roots. Every `Destroy` path, the move-in assignments and the recursive variants (`ki051-conditions.adb:48-52`)
are proved.

Negative probes, standard (`gnatprove-negative-standard.txt`,
`… -XKI051_NEGATIVE=yes … -j1 --report=fail`):

```text
ki051-negative.adb:9:07: medium: resource or memory leak might occur at end of scope         (root not destroyed)
ki051-negative.adb:25:20: medium: precondition might fail, cannot prove Is_Live (Root)        (read after Destroy)
ki051-negative.adb:38:20: medium: precondition might fail, cannot prove Identity_Of (Handle) = Identity (Root)
                                                                                              (handle of another root)
ki051-negative.adb:47:07: medium: resource or memory leak might occur at end of scope         (rule tree dropped)
```

These are the four expected rejections. The same run also reports the probe-f container lemmas (§ 4.4).

uxstring crash probes (`gnatprove-probes-uxstring.txt`, `gnatprove-probes-standard.txt`; each is
`… -u ki051-probe_<p>.adb`):

- a, `Free` of a plain record holding a `String_Type`: GNAT BUG on uxstring; proved on standard.
- b, `Free` of a class-wide tagged record holding a `String_Type`: GNAT BUG on uxstring; proved on standard.
- c, `Free` of a class-wide tagged record with scalar components only: proved on both.
- d, as a, with the deallocation body `SPARK_Mode => Off`: proved on both.
- e, a SPARK caller of d that allocates, moves and frees: GNAT BUG on uxstring; proved on standard.
- f, the arena as a formal unbounded vector of `Abstract_Argument'Class`: GNAT BUG on uxstring; on standard
  its own code proves, with 4 container lemma messages.
- g, a formal unbounded vector of plain `String_Type` (the shape of `String_Type_Vectors` today): flow errors
  in the instance on uxstring; proved on standard.

The bug box reads "This term has type bool, but is expected to have type `_gnatprove_standard.Main.__type_of_heap
-> bool`". It comes from UXStrings' `UXString`, which is tagged and controlled
(`uxstrings5.ads:46, 454`), behind anystrings' Off private part
(`anystring/src/strings/uxstring/string_types.ads:384-392`).

Size probe: `cd measure && STRING_TYPE=<b> alr -n build -- -j4 && STRING_TYPE=<b> alr -n exec --
bin/<b>/ki051_measure`. Each backend builds `libs/cli` in this worktree in about 85 s. Results are in § 1.

What the spike does **not** cover: the open hierarchy (§ 4.3), dispatching parse operations (LSP), the
`Values` handler profile through an access-to-subprogram, and the heap-backed registry. These go to K0's
spike 2 or to K1.

## 8. Q8: risks

- **R1.** GNATprove 15.1 crashes or fails flow analysis on uxstring for any heap object or formal vector that
  holds a `String_Type` (probes a, b, e, f, g). Probe g's shape exists in libs/cli today, so uxstring proof
  is very likely already broken (inferred; not run on libs/cli because that is a heavy job). Likelihood:
  certain on uxstring. Impact: proof on uxstring is impossible. Mitigation: the gate stays on standard, as it
  is today; report the bug upstream with probe a as the reproducer; recheck with the next gnatprove. Probe d
  (an Off deallocation body) is a local workaround but does not cover the callers (probe e).
- **R2.** The open-hierarchy `Owns` of the typed generics (§ 4.3) does not prove cleanly. Likelihood: medium.
  Impact: blocks SPARK On for the generics' accessors. Mitigation: spike 2 in K0, before K2; fallback (b),
  ghost kind keys.
- **R3.** `Side_Effects` functions or the dispatching parse operations need LSP (`Pre'Class`) work on the
  hierarchy. Likelihood: medium. Impact: K4 takes longer. Mitigation: settle it in spike 2; fallback
  `procedure Run`.
- **R4.** Migration churn: 68 test files, 31 examples, the docs recordings. Likelihood: certain. Impact: time.
  Mitigation: foreign slots (K3-K7) allow batches; a grep ratchet; Haiku-sized batches.
- **R5.** The heap-backed registry changes the proof obligations of the registry queries (formal unbounded vs
  bounded model). Likelihood: medium. Impact: proof rework in `command.adb`. Mitigation: K1 runs
  `prove-diff`; the model functions stay the same.
- **R6.** Non-SPARK applications forget `Destroy`. Likelihood: certain. Impact: one root leaked at process
  exit, harmless; harmful in loops (tests). Mitigation: a documented obligation; the tests' teardown; SPARK
  users get the leak check.
- **R7.** A 64-bit identity wrap-around makes a stale handle match a live root. Likelihood: negligible (2^64
  initializations). Mitigation: documented; the precondition still bounds-checks the index.

## 9. Questions for the human

Each question was checked against `existing/frameworks/` (citations above). No Codex opinion was requested
for these questions: the orchestrator collects `codex.md` in parallel.

**H1. What does a handler receive to read values?**
- (a) `(Values : Argument_Arena.Arena; Context : in out Execution_Context)`, read `Get_Flag (Values, H)`.
  clap `ArgMatches` (`arg_matches.rs:118`), click `ctx.params` (`core.py:818`).
- (b) the whole root, `(Root : Root_Command; Context …)`. cobra passes `*Command` (`command.go:1688`).
  It exposes the declaration API to handlers.
- (c) the values copied into `Context`. Re-reading a typed value from a copy cannot prove it converts.
- **Recommendation: (a).**

**H2. How are arguments declared?**
- (a) in place: `Add_Flag (App, Cmd, Verbose, Long_Name => …)`, factories become `Add_*`. cobra, click,
  commander.js, cliffy.
- (b) a value first, then `Add (App, Cmd, Spec, Verbose)`. clap (`command.rs:74,133`).
- **Recommendation: (a)** publicly, with (b) as the internal `Insert`.

**H3. What happens on misuse of a handle (stale or foreign)?**
- (a) precondition only (ghost `Owns`): SPARK proves it, `-gnata` checks it. Matches clap's debug panic
  (`arg_matches.rs:1319-1330`).
- (b) also a public, non-ghost `Owns` so non-SPARK code can test it (clap `try_get_one`, `:1081`).
- (c) a total accessor that returns a default. That is defensive code and hides bugs.
- **Recommendation: (a)**, and (b) only if a real caller asks.

**H4. Should `Command_Id` also become an opaque `Command_Handle`?** It is a public `Natural` subtype today, and a
foreign id in range passes `Is_Registered_Command`.
- (a) yes, in K4.
- (b) keep `Command_Id`.
- **Recommendation: (a).** Same model and same lot, mechanical.

**H5. How should the arena be stored?**
- (a) SPARK pool-specific pointers in a growing table, with leak checks proved (the spike).
- (b) a formal unbounded vector of the class-wide type, with no SPARK pointer (probe f). It costs equality
  lemmas and copy-on-update, and the rule trees still need pointers.
- **Recommendation: (a).**

**H6. Where does KI-051 go in the plan?**
- (a) K1 right away; K0 and K2-K8 before lot 2 (T3-13) and lot 2b.
- (b) after 2b.
- **Recommendation: (a)**, for the reasons in § 6. K1 alone restores the vss session gate.

**H7. What do we do about the uxstring proof crash (R1)?**
- (a) keep the proof gate on standard, report upstream, and state "proved on standard" in the 1.0.0 claim.
- (b) make uxstring proof a 1.0.0 criterion. That needs a workaround in anystrings (for example a
  non-controlled representation) or a fixed gnatprove.
- **Recommendation: (a)**, after the human checks how the 1.0.0 proof claim is worded (Q9 of the Track 2
  study).
