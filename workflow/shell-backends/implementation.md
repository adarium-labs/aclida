# shell-backends: implementation blueprint (plan task)

Feature slug `shell-backends`, branch `track2/shell-backends`, plan base `0647be7`.

Inputs:
- the approved tech spec `docs/tech-specs/shell-backends.md` (cited "TS §n");
- ADR-0038 (accepted, human design gate A59) and the nine ★ answers Q1–Q9;
- the LLRs `requirements/llr/llr_20_shell.yaml` .32, .34 and .39–.49 (A63; .40 is
  review-verified: **no removal API**);
- `workflow/shell-backends/notes.md`.

**Line numbers are those of `0647be7`.** Re-locate every site by symbol name, never by
line. Downstream agents read §0, §1, §2 and their own section only.

Pi / omp agents: use Serena (symbols overview, `find_symbol`, references, symbol edits,
diagnostics) for every Ada lookup and edit.

---

## 0. Decisions taken by this plan (binding on the downstream tasks)

Each closes an implementation question the spec left open, inside the approved design.
**P3 and P6 are the two the orchestrator should show the human at the `ads` checkpoint.**

| # | Decision | Why |
|---|---|---|
| P1 | **Chain:** ads → test-generation → example → implementation → validate → review. `prove` is **not** in the chain (§8). `coverage` optional, not in the chain. | TS §6 "no proof boundary moves"; `libs/cli` is red on `gmake prove` (KI-039). |
| P2 | **String handling changes: YES.** New code compares, joins and lower-cases `String_Type` (registry keys, selector validation, listing, detection iteration). No `Character_Type` arithmetic; no `Standard.String` crosses a public contract. Implementation gate runs `run-all-backends.sh uxstring wide_wide_string`; validate runs **all five**. | ADR-0006, AGENTS.md § Backend portability. |
| P3 | **No `Remove_Shell_Backend`, no `Registry.Remove`, no replacement operation — anywhere.** The illustrative `Remove` of TS §4.1 is superseded by llr_20_shell.40 (A63, review-verified). "Collision leaves the registry unchanged" is the only mutation-failure path. | llr_20_shell.40. |
| P4 | **Built-ins are pre-registered at root creation, in `New_Root_Command`** via `Aclida.CLI.Completion.Shells.Builtins` — not only inside `Add_Builtin_Completion_Subcommand` (which runs at first `Run`). `Add_Builtin_Completion_Subcommand` then builds the selector from the registry. Both symbols stay populated so llr_20_shell.39/.46 `implemented_by` resolves. | llr_20_shell.39 "when a root command is created"; .45 "built-ins first"; .44 closes the window at first `Run` (registering at `Run` would append built-ins *after* application backends). |
| P5 | **Registry storage** is `SPARK.Containers.Formal.Unbounded_Vectors` of a `Shell_Backend_Handle` wrapper holding a nullable class-wide access — the exact `Value_Provider_Vectors` pattern (ADR-0015, ADR-0037). No ownership: registration copies an access value only. | TS §6; ADR-0015/0037. |
| P6 | **(A68, supersedes the original exception-channel decision.) Selector rejection is non-raising, through a new dispatching query `Aclida.CLI.Arguments.Rejection_Message (Arg; Value : String_Type) return String_Type`** (base returns `Empty_String` = accept; §3.9). The registry-aware selector overrides it, returning the registry-derived invalid-value message for an unknown name and `Empty_String` otherwise; its `Add_Value_From_String` is total (stores accepted values, never raises). The parse path (`root_command.adb` ~4362–4388 positional and ~4449 the option site) consults `Rejection_Message` before `Add_Value_From_String`; when non-empty the parser emits the existing `invalid-value` diagnostic and the same did-you-mean via `Add_Value_Suggestion`/`Get_Accepted_Values`, without calling `Add_Value_From_String`. The selector owns the message, so the bytes are identical by construction (same `"value '{0}' is not one of the allowed values: {1}"` template + the quoted registry listing). Every other argument type keeps its current `Constraint_Error` conversion channel until X3 (Track 3). **Rejected:** the original `Enum_Argument` `Constraint_Error` reuse (A68 forbids the exception on this path); a Boolean `Accepts_Value` alone (it carries no message, so the parser would have to rebuild the quoted registry listing from `Get_Type_Info`, duplicating `Format_Invalid_Value_Error`); returning the failure from `Validate` (no span, no did-you-mean). A `Pre` on the selector's `Add_Value_From_String` cannot express the contract — an override may not strengthen the inherited precondition — so the parser guard plus the documented `Rejection_Message = Empty_String ⟺ accepted` equivalence is the contract. | A68; byte-identity (llr_20_shell.41) + llr_20_shell.46 "existing invalid-value diagnostic"; CONOPS §7.1 no-exception-as-control-flow. |
| P7 | **`Shell_Detection.Kind : Shell_Kind` becomes `Backend : Nullable_Shell_Backend_Access`** (null for `Not_Detected` / `Unrecognized_Shell`). A custom backend has no `Shell_Kind`. `Probe_Priority` (the built-in `Shell_Kind_Array`) stays. Breaking, pre-release, allowed. | llr_20_shell.49, TS §4.4. |
| P8 | **The fixed `Max_Probe_Names` buffer is removed.** `Detect_Shell` accumulates bindings in a local `SPARK.Containers.Formal.Unbounded_Vectors` of `Env_Binding` and copies them into a right-sized `Env_Binding_Array` for the pure core. No cap, no overflow branch, no caller-sized buffer. | TS §6 AoRTE; llr_20_shell.49. |
| P9 | **`Aliases`, `Is_Version_Supported`, `Generate_Install_Instructions`, `Reload_Hint`, `Unsupported_Message` are non-abstract conveniences** with default bodies; the four built-ins **override** them to delegate to the unchanged catalog/children (byte-identity). `Name`, `Display_Name`, `Description`, `Usage_Example`, `Minimum_Version`, `Generate_Script`, `Format_Output`, the five detection descriptors and `Is_Install_Supported`/`Resolve_Install_Path` are abstract. `Matches_Name` is a plain total. | llr_20_shell.32 wording + .41. |
| P10 | **Built-in instances are library-level aliased objects in `Shells.Builtins`** (immutable framework-owned; `Backend (Kind) return Shell_Backend_Access`). Applications' backends are caller-owned; the registry never owns either. No process-global *mutable* state (ADR-0037). | TS §4.4 option (a); ADR-0037. |
| P11 | **`Aclida.CLI.Completion.Shells.Arguments` is kept** (with its `Shell_Enums` and `Register_Catalog_Aliases`) even though `Add_Builtin_Completion_Subcommand` no longer uses it. It is an `implemented_by` target of llr_20_shell.31 and .46; deleting it would dangle under `trace-check`. | Traceability; pre-release source compatibility. |
| P12 | **`Aclida.CLI.Completion.Install` keeps its `Shell_Kind`-based built-in helpers** (`Is_Install_Supported`, pure `Resolve_Install_Path`, `Reload_Hint`, `Unsupported_Message`) and **adds** `Resolve_Install_Path_From_Environment (Backend, App_Name)`. The built-in backends delegate to the helpers. This keeps the `.pot` msgids in their current source file and the existing install tests compiling. | Byte-identity; .pot stability. |

---

## 1. Requirement → declaration → test → body map

| LLR | Declaration(s) (`implemented_by` spelling) | Test routine(s) carrying `--@covers` | Body |
|---|---|---|---|
| llr_20_shell.32 | `Aclida.CLI.Completion.Shells.Backend`, `Backend.Shell_Backend`, `Backend.Matches_Name` | `Test_Backend_Dispatching_Primitives`, `Test_Backend_Convenience_Totals`, `Test_Matches_Name_Case_Insensitive` | `aclida-cli-completion-shells-backend.adb` |
| llr_20_shell.34 (amended) | `Aclida.CLI.Completion.Install`, `Shells.Detect` | existing install + detect routines (migrated), `Test_Detect_Backend_Selected`, `Test_Install_Resolves_Through_Backend` | install/detect bodies |
| llr_20_shell.39 | `Shells.Builtins`, `Root_Command.Add_Builtin_Completion_Subcommand` | `Test_New_Root_Registers_Builtins_In_Order` | `New_Root_Command`, Builtins |
| llr_20_shell.40 (review) | `Root_Command`, `Shells.Registry` | **no test** (review: absence of a removal/replacement API); validate greps the public surface | — |
| llr_20_shell.41 | `Shells.Builtins`, the four `…Shell_Backend` children, `Shells.Detect` | `Test_Builtin_Scripts_Byte_Identical`, `Test_Builtin_Format_Output_Byte_Identical`, `Test_Builtin_Install_Paths_Byte_Identical`, `Test_Builtin_Listing_Byte_Identical`, `Test_Builtin_Detection_Byte_Identical`; e2e `completion_demo.md`; docgen dumps | Builtins |
| llr_20_shell.42 | `Shells.Registry`, `Registry.Register`, `Root_Command.Register_Shell_Backend` | `Test_Register_Appends_In_Order`, `Test_Register_Returns_Success`, `Test_Registry_Holds_Non_Owning_Handle`, `Test_Root_Register_Shell_Backend_Result` | Registry, root_command |
| llr_20_shell.43 | `Registry.Register`, `Root_Command.Register_Shell_Backend` | `Test_Register_Name_Collision_Fails`, `Test_Register_Alias_Collision_Fails`, `Test_Register_Collision_Leaves_Registry_Unchanged` | Registry, root_command |
| llr_20_shell.44 | `Root_Command.Register_Shell_Backend`, `Root_Command.Run` | `Test_Register_Before_Run_Succeeds`, `Test_Register_After_Run_Fails` | root_command |
| llr_20_shell.45 | `Root_Command.Handle_Completion`, `Registry.Length`, `Registry.Element` | `Test_Completion_Lists_Builtins_Then_Registered` | root_command |
| llr_20_shell.46 | `Shells.Registry`, `Shells.Arguments`, `Root_Command.Add_Builtin_Completion_Subcommand` | `Test_Selector_Accepts_Canonical_And_Alias`, `Test_Selector_Rejects_Unknown_At_Parse_Time`, `Test_Selector_Accepts_Registered_Backend` | Registry selector, root_command |
| llr_20_shell.47 | `Shells.Registry`, `Command.Serialization` | `Test_IR_AcceptedValues_Default_Golden`, `Test_IR_AcceptedValues_Includes_Registered`, `Test_IR_Allowed_Description_Registry_Derived` | Registry selector |
| llr_20_shell.48 | `Completion.Install`, `Root_Command.Handle_Completion`, `Backend.Resolve_Install_Path`, `Backend.Is_Install_Supported` | `Test_Install_Uses_Backend_Path`, `Test_Install_Unsupported_Falls_Back` | Install, root_command, Builtins |
| llr_20_shell.49 | `Shells.Detect`, `Detect.Detect_Shell_From_Env`, `Detect.Detect_Shell` | `Test_Detect_Builtins_First_Then_Registration`, `Test_Detect_Custom_Backend_Probes`, `Test_Detect_Unsupported_Version` | detect.adb |

The existing `--@covers` tags on llr_20_shell.30 (script/format), .33 (goldens), .28/.29
(engine) stay where they are; only the .34-tagged install/detect/selector routines migrate.

---

## 2. Ordering, ownership

### 2.1 Compile order (no cycles)

```
String_Types ─▶ Shells.Backend ◀─ Shells.Builtins ──▶ Shells (catalog), Install
                     ▲
              Shells.Registry ──▶ Arguments, Types, Arity, Results, Errors, I18n.Call_Sites
                     ▲
      ┌──────────────┼───────────────────────┐
 Shells.Detect  Completion.Install   Commands.Root_Command
```

`Backend` never withs `Shells`; `Registry` never withs `Root_Command`. `Shells` keeps its
catalog and no longer withs the new units.

### 2.2 Task ownership

| Task | May create / modify | Must not touch |
|---|---|---|
| ads | `libs/cli/src/aclida-cli-completion-shells-backend.ads`, `…-registry.ads`, `…-builtins.ads`; `…-completion-shells.ads`, `…-completion-shells-arguments.ads`, `…-completion-shells-detect.ads`, `aclida-cli-completion-install.ads`, `aclida-cli-commands-root_command.ads`, `aclida-cli-arguments.ads` (A68) | every `.adb`, tests, examples, docs, requirements |
| test-generation | `libs/cli/tests/src/aclida_shell_backend_tests.{ads,adb}` (new); `aclida_completion_tests.adb` (migrate .34 routines); `aclida_cli_tests.adb` (registration) | `libs/cli/src/*`, examples, requirements |
| example | `libs/cli/examples/custom_shell/**` (new); `examples/README.md` | `completion_demo` (golden byte-identical) |
| implementation | all `.adb` of §6, `libs/cli/po/aclida_cli.pot` (only if the extractor moves a line), `docs/architecture/06-shell-completion.md` + `03-building-blocks.md` (check only), `workflow/shell-backends/notes.md` | tests, examples, requirements, specs |
| validate | `workflow/shell-backends/validate.md` | everything else |

After **ads** the tree does not link: new specs have no body and `root_command.adb` still
calls the old signatures. That is expected until **implementation**. The ads and
test-generation oracles use `-gnatc` on named units (§3.0, §4.0) plus the generic gates,
whose "body not found" / link errors are accepted.

---

## 3. ads task — units and frozen public profiles

### 3.0 Oracle

```bash
cd libs/cli && alr build --stop-after=generation
for u in aclida-cli-arguments.ads aclida-cli-completion-shells-backend.ads aclida-cli-completion-shells-registry.ads \
         aclida-cli-completion-shells-builtins.ads aclida-cli-completion-shells.ads \
         aclida-cli-completion-shells-arguments.ads aclida-cli-completion-shells-detect.ads \
         aclida-cli-completion-install.ads aclida-cli-commands-root_command.ads; do
  alr exec -- gprbuild -P aclida_cli.gpr -c -u -gnatc src/$u || exit 1
done
cd ../.. && gmake trace-check-code
```

Every new declaration gets a CODING_STYLE doc comment (`@param` / `@return`) and an
`@relation(FUNC-SHELL-009)` (new units) or the predecessor's `@relation` tags. Package
headers carry Purpose / Responsibilities / Design Notes / SPARK Status.

### 3.1 `aclida-cli-completion-shells-backend.ads` — CREATE

`with Aclida.CLI.Completion; with Aclida.Results; with String_Types; use String_Types;`
`package … with SPARK_Mode => On`. Move `Shell_Name_Array` here (from `Shells`) and
`Install_Status` / `Resolved_Install_Path` here (from `Install`), so `Backend` depends on
nothing in the shell tree.

> **ads deviation (committed `e9b9845`).** `Shell_Name_Array` stays declared in
> `Aclida.CLI.Completion.Shells`; `Backend` (a child of `Shells`) inherits it. A parent
> cannot `with` its own child — GNAT reports `circular unit dependency` — so it cannot be a
> subtype of `Backend.Shell_Name_Array`. `Install_Status` / `Resolved_Install_Path` do
> move to `Backend` as stated. The unused `with Aclida.Results;` in `Backend` and the
> unused `private with Aclida.CLI.Completion.Install;` in `Builtins` are dropped (`-gnatwe`
> makes unused-with an error; the `Builtins` body will `with` `Install` itself).

```ada
type Shell_Name_Array is array (Positive range <>) of String_Type;

type Install_Status is (Supported, Unsupported, Undeterminable);
type Resolved_Install_Path is record
   Status : Install_Status := Supported;
   Path   : String_Type    := Empty_String;
end record;

type Shell_Backend is abstract tagged limited private;
type Nullable_Shell_Backend_Access is access all Shell_Backend'Class;
subtype Shell_Backend_Access is not null Nullable_Shell_Backend_Access;

--  Identity
function Name          (Self : Shell_Backend) return String_Type is abstract;
function Display_Name  (Self : Shell_Backend) return String_Type is abstract;
function Description   (Self : Shell_Backend) return String_Type is abstract;
function Usage_Example (Self : Shell_Backend; App_Name : String_Type) return String_Type is abstract;
function Aliases       (Self : Shell_Backend) return Shell_Name_Array;          --  default: empty
function Matches_Name  (Self : Shell_Backend; Value : String_Type) return Boolean
  with Global => null;

--  Version gate
function Minimum_Version (Self : Shell_Backend) return String_Type is abstract;
function Is_Version_Supported (Self : Shell_Backend; Version : String_Type) return Boolean
  with Global => null;                                                            --  default: Version_Meets_Minimum
function Version_Meets_Minimum (Minimum, Version : String_Type) return Boolean
  with Global => null;                                                            --  shared parser (moved from Shells)

--  Generation / formatting
function Generate_Script (Self : Shell_Backend; App_Name : String_Type) return String_Type is abstract;
function Format_Output
  (Self : Shell_Backend; Result : Aclida.CLI.Completion.Completion_Result) return String_Type is abstract;
function Generate_Install_Instructions (Self : Shell_Backend; App_Name : String_Type) return String_Type;

--  Detection descriptors
function Version_Env_Vars    (Self : Shell_Backend) return Shell_Name_Array is abstract;
function Edition_Env_Vars    (Self : Shell_Backend) return Shell_Name_Array is abstract;
function Hint_Env_Vars       (Self : Shell_Backend) return Shell_Name_Array is abstract;
function Shell_Name_Suffixes (Self : Shell_Backend) return Shell_Name_Array is abstract;
function Detection_Priority  (Self : Shell_Backend) return Natural is abstract;

--  Installation
function Is_Install_Supported (Self : Shell_Backend) return Boolean is abstract;
function Resolve_Install_Path
  (Self : Shell_Backend; App_Name : String_Type;
   Home, XDG_Data_Home, XDG_Config_Home : String_Type) return Resolved_Install_Path is abstract;
function Reload_Hint         (Self : Shell_Backend) return String_Type;            --  default: Empty_String
function Unsupported_Message (Self : Shell_Backend; App_Name : String_Type) return String_Type;  --  default: Empty_String

private
   type Shell_Backend is abstract tagged limited null record;
```

`Matches_Name` compares `Value` case-insensitively against `Name` and each `Aliases`
element (`To_Lower`). `Version_Meets_Minimum` hosts the `Parse_Major_Minor` logic carved
out of `aclida-cli-completion-shells.adb`; `Shells.Is_Version_Supported` keeps its body
unchanged and may call it, so built-in behaviour is byte-identical.

### 3.2 `aclida-cli-completion-shells-registry.ads` — CREATE

`with Aclida.CLI.Arguments; with Aclida.CLI.Arity; with Aclida.CLI.Completion.Shells.Backend;
with Aclida.Errors; with Aclida.Results;` and in the body `Aclida.CLI.I18n.Call_Sites`.
`SPARK_Mode => On`.

```ada
type Shell_Backend_Registry is tagged private;
type Shell_Backend_Registry_Access is access all Shell_Backend_Registry;

package Registry_Results is new Aclida.Results
  (Success_Type => Boolean, Error_Type => Aclida.Errors.String_Error);
subtype Result_Type is Registry_Results.Result;

procedure Register
  (Registry : in out Shell_Backend_Registry;
   Backend  : Shell_Backend_Access;
   Result   : out Result_Type);

function Find (Registry : Shell_Backend_Registry; Name : String_Type)
  return Nullable_Shell_Backend_Access;
function Length  (Registry : Shell_Backend_Registry) return Natural with Global => null;
function Element (Registry : Shell_Backend_Registry; Index : Positive) return Shell_Backend_Access
  with Pre => Index <= Length (Registry);

function Create_Selector
  (Registry    : not null Shell_Backend_Registry_Access;
   Name        : String_Type;
   Description : String_Type;
   Arity_In    : Aclida.CLI.Arity.Arity) return Aclida.CLI.Arguments.Argument_Access;
```

Storage: `Shell_Backend_Handle` wrapper + `Shell_Backend_Vectors` formal vector
(P5). `Register` does a case-insensitive collision walk over each element's `Name` and
`Aliases`; on collision it sets `Result` to failure naming the colliding value and
**does not append**; otherwise it appends and sets success. `Find` normalises with
`To_Lower` and returns the first backend whose `Matches_Name` holds. No removal/replacement
operation (P3).

**Selector type** (private, in the body or private part):
`Shell_Selector_Argument is new Aclida.CLI.Arguments.Argument` with a
`Registry : Shell_Backend_Registry_Access` field. It overrides:

- `Get_Type_Info` → `Kind_Enumeration`, `Case_Insensitive => True`, `Values` = one
  `Enumeration_Value_Info` per registered backend (Value = canonical `Name`,
  Description = backend `Description`, Aliases = backend `Aliases`). Mirrors
  `Enumeration_Type_Info` exactly so `acceptedValues` is byte-identical for the default
  registry.
- `Get_Allowed_Values_Description` → `Name` then `/`+each alias, joined `", "`
  (`"bash, zsh, fish, powershell/pwsh"` for the default registry).
- `Get_Allowed_Values_Detailed` → empty when every `Description` is empty, else one
  `(Label => Name, Description => Description)` per backend in order.
- `Get_Completion_Values` → canonical names, registration order.
- `Get_Accepted_Values` → canonical names, then aliases (mirrors `Build_Accepted_Values`).
- `Rejection_Message` → override (A68): return
  `"value '<v>' is not one of the allowed values: <Quoted allowed description>"` when
  `Find (Registry, Value) = null`, else `Empty_String`; built through
  `I18n_Call_Sites.Tr_Template` (msgid
  `"value '{0}' is not one of the allowed values: {1}"`, ctxt `"error"`) — the same
  literal template as `Format_Invalid_Value_Error` (P6) — and quoting the allowed listing
  exactly like `Valid_Values_Description (Quoted => True)`.
- `Add_Value_From_String` → total (A68): store the string only when accepted; never raise.
  The parser guarantees it is called only when `Rejection_Message` is empty.

### 3.3 `aclida-cli-completion-shells-builtins.ads` — CREATE

`with Aclida.CLI.Completion.Shells; with Aclida.CLI.Completion.Shells.Backend;` and
privately `Aclida.CLI.Completion.Install`. `SPARK_Mode => Off` (delegates to Non-SPARK
generation).

```ada
function Backend (Kind : Shell_Kind) return Shell_Backend_Access;
```

Returns one of four library-level aliased `Builtin_Backend` objects (P10), in the fixed
order `Bash, Zsh, Fish, Powershell`. `Builtin_Backend` (public if useful for tests) carries
`Kind : Shell_Kind` and overrides every primitive by delegating:
`Name/Display_Name/Description/Aliases/Usage_Example`, `Minimum_Version`,
`Is_Version_Supported` → the corresponding `Shells.Kind_*` / `Shells.*`; `Generate_Script`
/ `Format_Output` / `Generate_Install_Instructions` → `Shells.*`; the five detection
descriptors → `Shells.*`; `Detection_Priority` → 1 for Zsh, 2 for Bash, 3 for Fish, 4 for
Powershell; `Is_Install_Supported` / `Resolve_Install_Path` / `Reload_Hint` /
`Unsupported_Message` → the `Install` `Shell_Kind` helpers. Byte-identity is by
construction.

### 3.4 `aclida-cli-completion-shells.ads` — CHANGED

- `Shell_Name_Array` becomes `subtype Shell_Name_Array is Backend.Shell_Name_Array;`
  (source-compatible for tests and `Detect`). Add `with Aclida.CLI.Completion.Shells.Backend;`.
- `Shell_Kind`, the `Kind_*` catalog, `Parse_Shell_Name`, the `Supported_*` listings and
  `Generate_Usage` are unchanged.
- `Generate_Script` / `Format_Output` / `Generate_Install_Instructions` stay (the built-in
  convenience wrappers and the `implemented_by` targets of llr_20_shell.30/.33).
- Header: "Shell_Kind is the built-in catalog; extension goes through
  `Aclida.CLI.Completion.Shells.Backend` + `…Registry` (ADR-0038)."

### 3.5 `aclida-cli-completion-shells-arguments.ads` — KEPT (P11)

No signature change. Add a header note that the framework selection path now uses
`Shells.Registry.Create_Selector`; `Shell_Enums` remains the catalog-typed factory for
applications. No body change.

### 3.6 `aclida-cli-completion-shells-detect.ads` — CHANGED

- Add `with Aclida.CLI.Completion.Shells.Backend; with Aclida.CLI.Completion.Shells.Registry;`.
- `Probe_Priority` stays `constant Shell_Kind_Array := [Zsh, Bash, Fish, Powershell]`.
- `Shell_Detection` (P7):
  ```ada
  type Shell_Detection is record
     Status     : Detection_Status := Not_Detected;
     Backend    : Nullable_Shell_Backend_Access := null;
     Version    : String_Type := Empty_String;
     Shell_Name : String_Type := Empty_String;
  end record;
  ```
- Signatures:
  ```ada
  function Detect_Shell_From_Env
    (Registry : Shell_Backend_Registry_Access;
     Env      : Env_Binding_Array;
     Shell_Var_Name : String_Type := To_String_Type ("SHELL")) return Shell_Detection;
  function Detect_Shell (Registry : Shell_Backend_Registry_Access) return Shell_Detection;
  ```
- Header: detection order is the four built-ins as **Zsh, Bash, Fish, PowerShell**, then
  additional backends in registration order; each backend supplies its own descriptors.

### 3.7 `aclida-cli-completion-install.ads` — CHANGED

- Add `with Aclida.CLI.Completion.Shells.Backend;`.
- Re-export: `subtype Install_Status is Backend.Install_Status;`
  `subtype Resolved_Install_Path is Backend.Resolved_Install_Path;`.
- Keep unchanged: `Is_Install_Supported (Shell : Shells.Shell_Kind)`,
  pure `Resolve_Install_Path (Shell : Shells.Shell_Kind; …)`,
  `Reload_Hint (Shell : Shells.Shell_Kind)`,
  `Unsupported_Message (Shell : Shells.Shell_Kind; App_Name)` (P12).
- Add:
  ```ada
  function Resolve_Install_Path_From_Environment
    (Backend : Shell_Backend'Class; App_Name : String_Type) return Resolved_Install_Path;
  ```
  It performs the three `String_Types.Environment` reads and calls
  `Backend.Resolve_Install_Path`.

### 3.8 `aclida-cli-commands-root_command.ads` — CHANGED

- Add `with Aclida.CLI.Completion.Shells.Backend; with Aclida.CLI.Completion.Shells.Registry;`.
- **Public, near `Register_Value_Provider` (a "Shell backends (llr_20_shell.39–.48)" block):**
  ```ada
  procedure Register_Shell_Backend
    (Root : in out Root_Command; Backend : Shell_Backend_Access; Result : out Registry.Result_Type);

  function Register_Shell_Backend
    (Root : Root_Command_Access; Backend : Shell_Backend_Access) return Registry.Result_Type
    with Pre => Root /= null;

  function Shell_Backend_Count (Root : Root_Command_Access) return Natural
    with Pre => Root /= null;

  function Shell_Backend_At (Root : Root_Command_Access; Index : Positive) return Shell_Backend_Access
    with Pre => Root /= null and then Index <= Shell_Backend_Count (Root);
  ```
  `Register_Shell_Backend` fails when the registry is sealed (after the first `Run`, .44)
  or on a name/alias collision (.43), and succeeds otherwise (.42).
- **Private part, near `Value_Providers`:**
  `Shell_Backends : Shell_Backend_Registry;` and
  `Shell_Backends_Sealed : Boolean := False;`.
- `New_Root_Command` doc: "pre-registers the four built-in shell backends in the fixed
  order Bash, Zsh, Fish, PowerShell (.39)".
- `Run` doc: "seals the shell backend registry on entry (.44)".
- No `Remove_Shell_Backend` (P3).

### 3.9 `aclida-cli-arguments.ads` — CHANGED (A68)

Add ONE dispatching primitive to `Abstract_Argument` — the minimal non-exception rejection
path:

```ada
function Rejection_Message (Argument_Instance : Abstract_Argument; Value : String_Type) return String_Type
is (Empty_String);
```

The base implementation accepts every value (returns `Empty_String`), which the expression
function supplies in the spec; no `arguments.adb` change is needed for the default. The
registry-aware selector overrides it (§3.2, §6.2). Contract: `Rejection_Message (Arg, Value)
= Empty_String` exactly when `Add_Value_From_String (Arg, Value)` accepts `Value`; the
parser relies on the empty result (a `Pre` on the overriding `Add_Value_From_String` is not
used — an override may not strengthen the inherited precondition). `@relation(FUNC-DIAG-008)`.

### 3.10 ads freezes / `trace-check-code`

`gmake trace-check-code` must resolve every `implemented_by` of §1. New units register
their declarations. If the inventory omits a declaration (e.g. a subtype), **stop** and
write a `Q` in `questions.md`: an LLR `implemented_by` change is a requirements edit, not
an ads fix.

---

## 4. test-generation task

### 4.0 Oracle

```bash
cd libs/cli/tests && alr build        # compiles against the new specs; link failure expected
cd ../.. && gmake trace-check
```

Every routine cites its LLR with `--@covers <id>` as the **first editable line of the
body**. A test double `Toy_Backend` (in `aclida_shell_backend_tests.adb`) implements every
abstract primitive with fixed, known text (script `"# toy <app>"`, format `"T"`, priority
`100`, aliases `["t"]`, version var `"TOY_VERSION"`, suffix `"toy"`, install path
`"/toy/<app>"`, supported).

### 4.1 New suite `aclida_shell_backend_tests.{ads,adb}`

| Routine | `--@covers` | Check |
|---|---|---|
| `Test_Backend_Dispatching_Primitives` | llr_20_shell.32 | every abstract primitive called through `Shell_Backend'Class` returns the double's value |
| `Test_Backend_Convenience_Totals` | llr_20_shell.32 | `Aliases` default empty on a no-alias double; `Is_Version_Supported` from `Minimum_Version`; `Reload_Hint`/`Unsupported_Message` default empty |
| `Test_Matches_Name_Case_Insensitive` | llr_20_shell.32 | `Matches_Name ("TOY")`, `("t")` true; `("bash")` false |
| `Test_New_Root_Registers_Builtins_In_Order` | llr_20_shell.39 | fresh root: `Shell_Backend_Count = 4`; `Shell_Backend_At (i)` names = bash, zsh, fish, powershell |
| `Test_Register_Appends_In_Order` | llr_20_shell.42 | after registering Toy then a second double: count 6, `At (5/6)` are the doubles |
| `Test_Register_Returns_Success` | llr_20_shell.42 | `Is_Success` on a fresh backend |
| `Test_Registry_Holds_Non_Owning_Handle` | llr_20_shell.42 | `Registry.Element (…, 5) = Toy'Access` (identity), object is caller-owned/heap |
| `Test_Root_Register_Shell_Backend_Result` | llr_20_shell.42 | access overload returns `Is_Success`; count increments |
| `Test_Register_Name_Collision_Fails` | llr_20_shell.43 | registering a `"bash"` backend returns failure naming `bash` |
| `Test_Register_Alias_Collision_Fails` | llr_20_shell.43 | a `"pwsh"` alias collides with PowerShell's alias, case-insensitively (`"PWSH"`) |
| `Test_Register_Collision_Leaves_Registry_Unchanged` | llr_20_shell.43 | count and elements identical before/after a failed registration |
| `Test_Register_Before_Run_Succeeds` | llr_20_shell.44 | register, then `Run` |
| `Test_Register_After_Run_Fails` | llr_20_shell.44 | `Run` a no-op root once, then register → failure |
| `Test_Completion_Lists_Builtins_Then_Registered` | llr_20_shell.45 | captured `completion` with no positional lists bash, zsh, fish, powershell then toy, in that order |
| `Test_Selector_Accepts_Canonical_And_Alias` | llr_20_shell.46 | `Create_Selector` + `Add_Value_From_String` accepts `bash`, `BASH`, `pwsh`; `Is_Set` |
| `Test_Selector_Rejects_Unknown_At_Parse_Time` | llr_20_shell.46 | `csh` through the parse path emits the `invalid-value` diagnostic `value 'csh' is not one of the allowed values: 'bash', 'zsh', 'fish', 'powershell'/'pwsh'` and the did-you-mean `a similar value exists: 'zsh'`, with **no** `Constraint_Error`; `Rejection_Message (selector, "csh")` is non-empty and `Get_Type_Info` lists the four names |
| `Test_Selector_Rejection_Message_Non_Raising` | llr_20_shell.46 | `Rejection_Message (selector, "csh")` = the registry-derived message and `... ("bash")` = `Empty_String`; `Add_Value_From_String (selector, "csh")` does not raise and leaves the value unstored |
| `Test_Selector_Accepts_Registered_Backend` | llr_20_shell.46 | after registering Toy, `toy`/`t` accepted; listing gains `toy` |
| `Test_IR_AcceptedValues_Default_Golden` | llr_20_shell.47 | the root's `completion` positional `Get_Type_Info.Values` values = bash, zsh, fish, powershell with their descriptions; `Get_Allowed_Values_Description` = the default string |
| `Test_IR_AcceptedValues_Includes_Registered` | llr_20_shell.47 | after registering Toy, `Values` gains `toy` last |
| `Test_IR_Allowed_Description_Registry_Derived` | llr_20_shell.47 | the `x-aclida-allowed` description gains `, toy` |
| `Test_Install_Uses_Backend_Path` | llr_20_shell.48 | `Toy.Resolve_Install_Path` returns the toy path; the resolved value is non-empty |
| `Test_Install_Unsupported_Falls_Back` | llr_20_shell.48 | a double with `Is_Install_Supported => False` and a non-empty `Unsupported_Message` is reported unsupported |
| `Test_Detect_Builtins_First_Then_Registration` | llr_20_shell.49 | with `ZSH_VERSION` and a custom `TOY_VERSION` both set, Zsh wins; with only `TOY_VERSION`, the Toy backend is returned |
| `Test_Detect_Custom_Backend_Probes` | llr_20_shell.49 | Toy's `Version_Env_Vars`/`Hint_Env_Vars`/`Shell_Name_Suffixes` drive `Detect_Shell_From_Env` |
| `Test_Detect_Unsupported_Version` | llr_20_shell.49 | a version below `Minimum_Version` yields `Unsupported_Version` with `Backend` set |
| `Test_Builtin_Scripts_Byte_Identical` | llr_20_shell.41 | `Shells.Generate_Script (Kind, App)` = `Builtins.Backend (Kind).Generate_Script (App)` for all four |
| `Test_Builtin_Format_Output_Byte_Identical` | llr_20_shell.41 | idem for `Format_Output` over a fixed `Completion_Result` |
| `Test_Builtin_Install_Paths_Byte_Identical` | llr_20_shell.41 | `Install.Resolve_Install_Path (Kind, …)` = `Builtins.Backend (Kind).Resolve_Install_Path (…)` |
| `Test_Builtin_Listing_Byte_Identical` | llr_20_shell.41 | the default listing/detection results equal the catalog-derived ones (no custom backend) |
| `Test_Builtin_Detection_Byte_Identical` | llr_20_shell.41 | the four built-in detect paths return the same backend/version as the catalog |

### 4.2 Migrations in `aclida_completion_tests.adb`

- `Shell_Kind_Test_Case`: unchanged (catalog facts, `--@covers none`). Keep
  `Test_Parse_Shell_Name_Values`; `Parse_Shell_Name` still exists (P11).
- `Shell_Enum_Argument_Test_Case` (`Test_Typed_Shell_Argument_*`): retarget to
  `Registry.Create_Selector` with the default registry; the `.34` tags stay but move to the
  new routines (the old typed-`Shell_Kind` assertions no longer hold). Delete the
  `Shell_Enums.Get_Value`-based assertions and any assertion that an unknown value raises:
  under A68 the selector rejects through `Rejection_Message` and the parser emits the
  diagnostic (no `Constraint_Error`).
- `Shell_Detect_Test_Case`: call `Detect_Shell_From_Env (Registry, Env)`; assert
  `Detection.Backend` and `Builtins.Backend (Kind)` identity instead of `Detection.Kind`.
  Keep every `.34`/`.30` tag and every scenario (priority order, edition, `$SHELL`,
  hints, unrecognized, unsupported versions, minimum boundaries).
- Install class (`Test_*_Resolve_*`, `Test_Is_Install_Supported_Map`,
  `Test_Reload_Hint_And_Unsupported_Message`, `Test_Install_Writes_Script_To_Temp_Dir`):
  keep the `Shell_Kind` calls (P12); only the .34 tags remain valid unchanged.
- `Test_Shell_Catalog_Facts`, `Test_Supported_Shell_Listings`,
  `Test_Minimum_Version_Summary`, `Test_Generate_Usage_Lists_Catalog`: unchanged.
- Register the new suite in `aclida_cli_tests.adb`.

### 4.3 Backend-sensitive string cases

`Test_Matches_Name_Case_Insensitive`, `Test_Selector_Rejects_Unknown_At_Parse_Time` and
the listing tests exercise `String_Type` lower-case/compare on non-ASCII-safe paths; the
suite is run on all five backends by the validate gate. The non-ASCII case
(`Test_Matches_Name_Case_Insensitive` with a `To_String_Type` wide literal) is only run
where `To_String_Type` accepts a `Wide_Wide_String` (all backends do).

---

## 5. example task

### 5.0 Oracle

```bash
cd libs/cli/examples/custom_shell && alr build     # compile; link failure expected until implementation
```

### 5.1 New example `libs/cli/examples/custom_shell/`

A single-file app `src/custom_shell.adb` implementing a **toy Nushell-like backend**
`Nu_Backend`:

- `Name => "nu"`, `Display_Name => "Nushell"`, `Description => "Nushell completion script"`,
  `Aliases => ["nushell"]`;
- `Generate_Script` returns a fixed `"# Nushell completion for <app>"` script;
- `Format_Output` returns `"<value>\t<description>"` lines;
- `Minimum_Version => "0.90"`, `Is_Version_Supported` from the default;
- detection: `Version_Env_Vars => ["NU_VERSION"]`, suffix `"nu"`, priority `100`;
- `Resolve_Install_Path` returns `~/.config/nushell/completions/<app>.nu`, `Reload_Hint`
  `"Restart nu"`, `Is_Install_Supported => True`;
- registered with `Register_Shell_Backend (Root, Nu'Access)` before `Run`;
- prints: `completion` listing (built-ins then `nu`), `completion nu` script,
  `completion nu --install` note, and the accepted `completion nushell`.

`custom_shell.gpr`, `alire.toml` copied from `completion_demo`. Add a bbt scenario
`tests/custom_shell.md` pinning the listing tail, the script header and the alias
acceptance. Add the entry to `examples/README.md`. **Do not touch `completion_demo`**
(its golden is a .41 regression net).

---

## 6. implementation task

### 6.0 Oracle

```bash
gmake build
gmake test
libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string
gmake trace-check-code
```

### 6.1 `aclida-cli-completion-shells-backend.adb` — CREATE

- `Aliases` → `Shell_Name_Array'(1 .. 0 => Empty_String)`.
- `Matches_Name` → `To_Lower` compare against `Name` and each alias.
- `Version_Meets_Minimum` → the body of `Parse_Major_Minor` + `At_Least` carved out of
  `aclida-cli-completion-shells.adb`, unchanged.
- `Is_Version_Supported` default → the same Trim / empty / unparseable rules as
  `Shells.Is_Version_Supported`, calling `Version_Meets_Minimum (Minimum_Version, Version)`.
- `Generate_Install_Instructions` default → a minimal multi-line text naming
  `Display_Name`, `App_Name` and `Usage_Example`.
- `Reload_Hint` / `Unsupported_Message` default → `Empty_String`.

### 6.2 `aclida-cli-completion-shells-registry.adb` — CREATE

- `Shell_Backend_Handle` + `Shell_Backend_Vectors` (formal vector).
- `Register` collision walk; append on success; failure `Result_Type` names the colliding
  value (`Aclida.Errors` string). No removal.
- `Find`, `Length`, `Element` trivial.
- `Create_Selector` allocates a `Shell_Selector_Argument`, sets its inherited `Name`,
  `Description`, `Arity` via the `Arguments` setters, stores the registry access.
- The selector overrides as §3.2: `Rejection_Message` (A68) builds the invalid-value
  message with `I18n_Call_Sites.Tr_Template` (shared template, quoted registry listing
  exactly like `Valid_Values_Description (Quoted => True)`); `Add_Value_From_String` stores
  only accepted values and never raises.

### 6.3 `aclida-cli-completion-shells-builtins.adb` — CREATE

Four aliased `Builtin_Backend` objects + `Backend (Kind)`; overrides delegate per §3.3.

### 6.4 `aclida-cli-completion-shells.adb` — CHANGED

`Is_Version_Supported` may call `Backend.Version_Meets_Minimum` (same bytes). Everything
else unchanged.

### 6.5 `aclida-cli-completion-shells-detect.adb` — REWRITE

- Delete `Max_Probe_Names` and `Name_Buffer`.
- `Detect_Shell (Registry)`:
  1. read `SHELL` and, for each backend in detection order (§3.6), each of its
     `Version_Env_Vars`/`Edition_Env_Vars`/`Hint_Env_Vars`, appending `Env_Binding` to a
     local `SPARK.Containers.Formal.Unbounded_Vectors` (P8), deduplicated by name;
  2. copy to a right-sized `Env_Binding_Array (1 .. Count)`;
  3. `Detect_Shell_From_Env (Registry, Bindings, "SHELL")`.
- `Detect_Shell_From_Env`: build the ordered backend list = the four `Probe_Priority`
  Kinds resolved through `Registry.Find (Kind_Name …)`, then every registry `Element`
  whose access is not one of `Builtins.Backend (Kind)'Access`, in registration order.
  Then the existing five steps, calling each backend's descriptors and
  `Is_Version_Supported`; `Qualified` sets `Backend`.

### 6.6 `aclida-cli-completion-install.adb` — CHANGED

Add `Resolve_Install_Path_From_Environment (Backend, App_Name)` (§3.7); keep every
`Shell_Kind` helper unchanged.

### 6.7 `aclida-cli-commands-root_command.adb` — CHANGED

- **Parse path (A68).** At every CLI conversion call site (~4362 positional, ~4449
  option) query `Args.Rejection_Message (Reg_Arg.all, Value)` first; when non-empty, build
  the existing `invalid-value` diagnostic (`Diag.Error ("invalid-value", Rejection)`), the
  same `for the argument '<name>'` span and `Add_Value_Suggestion (D, Reg_Arg, Value,
  Root_Cmd.Suggestion_Settings)`, then set `Run_Conversion_Failed (J) := True`; only when
  empty run the existing `Add_Value_From_String` / `Set_Value_Source` block with its
  `Constraint_Error` handler, which still covers every other argument type.
- `New_Root_Command`: after initialising the fields, register the four built-ins via
  `Builtins.Backend (Kind)` (P4) and the registry `Register`.
- `Run_Core`: set `Root_Cmd.Shell_Backends_Sealed := True` on entry (before the built-in
  block) (.44).
- `Register_Shell_Backend` bodies: check the seal, then `Registry.Register`; the access
  overload forwards. `Shell_Backend_Count` / `Shell_Backend_At` forward to `Length` /
  `Element`.
- `Add_Builtin_Completion_Subcommand`: replace the `Shell_Args.Shell_Enums.Create_Argument`
  block with `Registry.Create_Selector (Root.Shell_Backends'Access, "shell", …, Ari.Optional)`;
  keep `Register_Catalog_Aliases` removed from this path (aliases live in the registry).
- `Handle_Completion`:
  - no positional → `Detect_Shell (Root.Shell_Backends'Access)`, branch on
    `Detection.Backend`; `Generate_Script (Detection.Backend, App_Name)`;
  - positional → `Find (Root.Shell_Backends, Get_String (Completion_Shell_Arg))`; `null`
    → the registry-derived "unknown shell" diagnostic; else
    `Generate_Script (Backend, App_Name)`;
  - `--install` → `Backend.Is_Install_Supported`, then
    `Install.Resolve_Install_Path_From_Environment (Backend, App_Name)`, then the
    unchanged `Write_And_Report (Path, Backend)` (change the `Shell_Kind` parameter to
    `Shell_Backend'Class` and use `Backend.Name`).
- `Handle_Complete`: replace `Parse_Shell_Name` + `Format_Output (Kind, …)` with
  `Find (Root.Shell_Backends, Env)`; on `null`, fall back to the first registered backend
  (today: Bash) and `Format_Output (Backend, Result)`.

### 6.8 Docs / `.pot`

- The `.pot` msgids must not change. If `regen_pot.sh` shifts only the
  `#: src/aclida-cli-completion-install.adb:NNN` comment lines because the file's line
  numbers moved, regenerate; if any **msgid** changes, stop and return to `ads`.
- `docs/architecture/06-shell-completion.md` / `03-building-blocks.md`: the architecture
  task already amended them; check only.

---

## 7. AoRTE / SPARK contracts

- **No new proof boundary.** Script generation, formatting, path concatenation and
  detection string handling stay `SPARK_Mode => Off` / Non-SPARK. `Backend`'s
  declarations are `SPARK_Mode => On` (abstract primitives have no bodies to prove;
  `Matches_Name`, the convenience totals and `Version_Meets_Minimum` are On).
  `Registry` declarations are On; its formal-vector storage mirrors `Value_Provider_Vectors`.
  `Root_Command` is not SPARK and gains no aspect.
- **AoRTE by construction.** No exception is control flow on the selector path: the
  parser guards with `Rejection_Message` and emits the standard diagnostic, and the
  selector's `Add_Value_From_String` is total (A68). The framework's pre-existing
  typed-conversion `Constraint_Error` channel remains for every other argument type (and
  its enum behaviour) until X3 (Track 3). Registration failures are `Registry.Result_Type`;
  `Find` returns `null` for an unknown name; the detector returns its discriminated
  `Shell_Detection`.
- **No bounded buffer fed by caller data.** P8 removes `Max_Probe_Names`; the registry is
  the only size source and it is unbounded.
- **Contracts callers can prove.** `Registry.Length` (`Global => null`),
  `Registry.Element` `Pre => Index <= Length (Registry)`,
  `Backend.Matches_Name` / `Version_Meets_Minimum` / `Is_Version_Supported`
  (`Global => null`). `Create_Selector` takes `not null Shell_Backend_Registry_Access`.
  `Abstract_Argument.Rejection_Message` is total (`Global => null`); the parser guard
  establishes the documented equivalence `Rejection_Message = Empty_String ⟹
  Add_Value_From_String accepts` (a `Pre` on the override is illegal: it would strengthen
  the inherited precondition).
- **`Root_Command` contracts**: `Shell_Backend_At` `Pre => Root /= null and then
  Index <= Shell_Backend_Count (Root)`; `Register_Shell_Backend` `Pre => Root /= null`.

---

## 8. prove task — NOT in the chain

TS §6 "no proof boundary moves": no unit enters or leaves the proof scope, no new Gold
unit, and `gmake prove` on `libs/cli` is red today (KI-039). The only provable surface is
the small `Registry` / `Backend` declaration set, which is covered by the contracts in §7
and the `-gnatc` ads oracle. The task spec marks `prove` optional; the plan records it as
**skipped**, and `validate` does not run `gmake trace-check-proof` for this feature
(the LLRs .39–.49 are `verification: test`, none `proof`).

---

## 9. validate task

```bash
gmake format && git diff --exit-code
gmake build
gmake test
libs/cli/tests/scripts/run-all-backends.sh standard wide_string wide_wide_string vss uxstring   # P2: all five
gmake e2e                       # completion_demo golden byte-identical
gmake trace-check
gmake report
```

Also confirm:
- `grep -rn "procedure Remove_Shell_Backend\|procedure Remove (Registry\|function Remove_Shell_Backend" libs/` is empty (review evidence for llr_20_shell.40);
- the public surface of `Root_Command` and `Shells.Registry` exposes no removal or
  replacement operation (same review);
- `grep -rn "Max_Probe_Names" libs/` is empty;
- `tools/i18n_extract/scripts/regen_pot.sh` reports no msgid diff;
- the docgen dumps (`libs/docgen/test-data/dumps/*.json`) are unchanged.

The report goes to `workflow/shell-backends/validate.md`.

---

## 10. Risks

| Risk | Task | Mitigation |
|---|---|---|
| The selector's invalid-value diagnostic drifts from the e2e golden | ads, implementation | P6/A68: the selector owns the message (`Rejection_Message`) and the parser reuses the identical diagnostic + `Add_Value_Suggestion`; the `Test_Selector_Rejects_Unknown_At_Parse_Time` routine and `completion_demo.md` pin the bytes |
| `Get_Type_Info` shape differs → IR `acceptedValues` / `x-aclida-allowed` drift | ads, implementation | §3.2 mirrors `Enumeration_Type_Info` and `Valid_Values_Description`; the docgen dumps and `Test_IR_*` pin it |
| Built-in bytes drift through the extra indirection | implementation | Builtins delegates to the unchanged catalog/children (P9/P12); `Test_Builtin_*_Byte_Identical`; `completion_demo` e2e |
| `Shell_Detection.Kind` removal breaks unrelated tests | test-generation | P7 migration list §4.2; `grep -rn "Detection.Kind" libs/cli/tests` |
| Registering built-ins at `Run` instead of creation reorders listing | implementation | P4; `Test_New_Root_Registers_Builtins_In_Order` |
| `Max_Probe_Names` removal reintroduces a cap | implementation | P8; `grep` + `Test_Detect_Custom_Backend_Probes` with many probe vars |
| `trace-check-code` cannot resolve a new declaration | ads | §3.10; stop and ask, do not edit requirements |
| Backend portability of new string code | implementation, validate | P2; uxstring + wide_wide_string at implementation, all five at validate |
| No-removal policy broken by a leftover `Remove` | implementation, validate | P3; validate greps |
| Library-level built-in instances seen as global state | ads, review | P10: immutable, framework-owned; ADR-0037 concerns mutable state only |
| `.pot` line-number churn mistaken for a msgid change | implementation | §6.8; compare msgids, not comments |
