# Technical Specification: Application-Registered Completion Shell Backends

**Requirements:** llr_20_shell.32 (FUNC-SHELL-009), llr_20_shell.34 (FUNC-SHELL-016), the
llr_20_shell.2x completion-engine statements, llr_21_command_ir_json_dump (shell facts in the IR)
**Date:** 2026-10-12
**Status:** Implemented (Track 2 A39; design gate passed 2026-10-12, A59, ADR-0038 accepted)

> **Current state (Track 2 W5, 2026-10-14).** Where this design and the code
> differ, the code is right: `New_Root_Command` registers the four built-in
> backends (Bash, Zsh, Fish, PowerShell, in that order); there is no removal
> or replacement operation (`llr_20_shell.40`), so `Remove_Shell_Backend` does
> not exist; the public operations are `Register_Shell_Backend` (procedure
> with a `Result` out parameter, and a function form on
> `Root_Command_Access`), `Shell_Backend_Count` and `Shell_Backend_At`. User
> documentation: [`docs/guide/how-to/shell-completions.md`](../guide/how-to/shell-completions.md).
**Driver:** ADR-0014 (Shell Completion Architecture), ADR-0037 (per-root configuration, no global
registry), ADR-0015 (captured handles), ADR-0006 (`String_Type`), ADR-0020 (provider conventions)

This document is a design; it produces **no Ada code**. The `ads` task turns each contract below
into a `.ads`.

---

## 0. Decisions at a glance

| # | Decision | Chosen |
|---|----------|--------|
| 1 | Package placement | New `Aclida.CLI.Completion.Shells.Backend` (abstract interface) and `…Shells.Registry` (registry + registry-aware selector); built-in instances in `…Shells.Builtins`; `Shell_Kind` demoted to the built-in catalog; registry field on `Root_Command`. |
| 2 | Type hierarchy and public API | **Option (a)** — abstract tagged `Shell_Backend` + per-root `Shell_Backend_Registry`; non-owning handles; `Register` returns a `Result_Type`; built-ins pre-registered. |
| 3 | String handling | `String_Type` only (ADR-0006); registry keys, script text and probe names stay `String_Type`; `To_UTF_8` only at the write boundary; five backends byte-identical. |
| 4 | SPARK strategy | Declarations `SPARK_Mode => On`-compatible like `Value_Providers`; bodies and script generation Non-SPARK; registry stored in the existing SPARK formal-vector pattern; no proof boundary moves. |
| 5 | Dependencies | None new. |
| 6 | Open questions | Q1–Q9 in §12. |

The boundary **does** move: the shell backend selection leaves the closed `Shell_Kind`
enumeration and becomes an application-facing, per-root extension point. That move needs
ADR-0038 (Proposed) and edits §6 of this document plus `docs/architecture/06-shell-completion.md`
(§13).

---

## 1. Problem

`llr_20_shell.32` says the framework "shall provide an extensible shell backend architecture
allowing developers to add support for additional shells beyond the four built-in ones, where a
shell backend interface defines the contract for script generation, each backend generates and
formats its shell-specific completion script and output, new shells can be registered at
application setup time, and the `completion` subcommand dynamically lists all registered shells".

The R2 re-tagging campaign found no honest test for that statement, and no implementation: the
current system is closed.

* `type Shell_Kind is (Bash, Zsh, Fish, Powershell)` (`libs/cli/src/aclida-cli-completion-shells.ads:70`);
  every catalog fact is a `case` over that enumeration (`aclida-cli-completion-shells.adb:88-330`).
* `Generate_Script`, `Format_Output`, `Generate_Install_Instructions` dispatch by `case`
  (`…shells.adb:356`, `:377`, `:398`); the four `…Shells.*_Backend` children are hard-wired.
* `Parse_Shell_Name` iterates the enumeration (`…shells.adb:332`).
* `Aclida.CLI.Completion.Install` and `…Shells.Detect` are `case`/catalog-driven over the same
  enumeration (`aclida-cli-completion-install.adb:34-213`, `…-detect.ads:73`).
* `Aclida.CLI.Completion.Shells.Arguments` instantiates
  `Aclida.CLI.Types.Constrained.Enumerations (T => Shell_Kind)`; the accepted-value set is the
  fixed enum type.
* The `completion` subcommand is wired in the body-local `Add_Builtin_Completion_Subcommand`
  (`aclida-cli-commands-root_command.adb`, called once per root from `Run`) with the enum-typed
  positional captured as `Root.Builtins.Completion_Shell_Arg`; `Handle_Completion` reads it via
  `Shell_Enums.Get_Value`.

`meta.status: implemented` on llr_20_shell.32 is therefore wrong. The human decision A39
(2026-10-11) is to **add the API** as a full feature episode. This spec defines the design; it
does not touch the requirement's `meta.status` (Q6).

### 1.1 What must not change

* The four built-in shells stay available by default and produce **byte-identical** scripts,
  formatted output, install paths, detection results and listings (goldens, e2e, `.pot`).
* The `completion` subcommand keeps its shape: one positional shell argument, the `--install`
  mode, the XDG paths, the environment detection, and the hidden `__complete` protocol
  (`llr_20_shell.34`).
* No process-global registry: state lives per `Root_Command` (ADR-0037).
* Handlers keep using captured handles; no argument/flag is resolved by name or index
  (ADR-0015).
* No new external dependency (ADR-0006, project conventions).

---

## 2. Framework survey

The reference clones live under `existing/frameworks/` (read-only, not in this worktree).
Citations are `path:line` in those clones. The question for each framework is narrow: **how does
an application add a completion shell?**

### 2.1 clap / clap_complete (Rust) — open `Generator` trait, closed `Shell` enum ✔

* `clap_complete::Generator` is a public trait with `file_name`, `generate`, `try_generate`
  (`clap/clap_complete/src/aot/generator/mod.rs:14`). The built-ins are concrete zero-sized
  types implementing it; `Shell` is only a convenience enum of the native ones
  (`clap/clap_complete/src/aot/shells/shell.rs:15`, `lib.rs:1-19`).
* `clap_complete_nushell` is a **separate crate** that implements `Generator for Nushell`
  (`clap/clap_complete_nushell/src/lib.rs:28,33`). This is the project's own evidence for
  "community-contributed support for shells such as Elvish, Nushell": a third party writes a
  type against the trait and calls the same `generate(generator, cmd, name, out)`.
* **Takeaway:** open interface + per-shell implementation + a convenience enum for the built-ins
  is the strongest precedent; the application passes a backend *value* into generation rather
  than selecting by enum.

### 2.2 click (Python) — global `ShellComplete` class map ⚠

* `ShellComplete` is the base class; `add_completion_class` mutates the module-level
  `_available_shells` dict and `get_completion_class` reads it
  (`click/src/click/shell_completion.py:200,429,436,456`).
* **Takeaway:** extensible, but through **process-global mutable state**. ADR-0037 forbids that
  shape for Aclida ("no global registry"); the mechanism is informative, the storage is not.

### 2.3 cobra (Go) — closed generators, open per-argument functions ⚠

* Script generation is fixed: `GenBashCompletionV2`, `GenZshCompletion`,
  `GenFishCompletion`, `GenPowerShellCompletion` (`cobra/completions.go:829-918`); the shell is
  selected by name in the built-in `completion` command. There is no shell-generator interface
  to implement.
* Extensibility is at the *candidate* level (`ValidArgsFunction`,
  `RegisterFlagCompletionFunc`), not at the *shell backend* level.
* **Takeaway:** cobra does not solve this problem; it solves the sibling problem Aclida already
  solved with completion providers (llr_20_shell.35).

### 2.4 picocli (Java) — closed static generators ⚠

* `AutoComplete.bash(...)` / `AutoComplete.zsh(...)` are static methods
  (`picocli/src/main/java/picocli/AutoComplete.java:525`); the generated scripts carry a
  `customCompletionFunction` hook for *candidates*, not for shells.
* **Takeaway:** closed at the shell level; not a model for llr_20_shell.32.

### 2.5 optparse-applicative (Haskell) — closed generators ⚠

* Completion scripts are functions (`BashCompletion`, etc. in
  `optparse-applicative/src/Options/Applicative/BashCompletion.hs`); no backend interface.
* **Takeaway:** closed.

### 2.6 Synthesis

| Concern | clap | click | cobra | picocli | optparse | **Aclida (this spec)** |
|---|---|---|---|---|---|---|
| Extension unit | `Generator` impl | `ShellComplete` subclass | — | — | — | `Shell_Backend` descendant/instance |
| Built-in representation | closed `Shell` enum + per-shell impls | classes in a dict | fixed generators | static methods | functions | pre-registered backend instances |
| Where the registry lives | caller passes the value | process-global dict | none | none | none | per `Root_Command` |
| Shell name → backend | enum parser | dict lookup | — | — | — | registry-aware selector |
| Can a third party ship a shell? | yes (separate crate) | yes (import + register) | no | no | no | yes (register on the root) |
| Global mutable state | no | **yes** | no | no | no | **no** (ADR-0037) |

The chosen shape (open abstract interface, built-ins as instances, per-root registry) is clap's,
with click's lookup semantics and ADR-0037's storage discipline.

---

## 3. Decision 1 — Package placement

Flat `src/`, dash-encoded file names, `Aclida.CLI.Completion.Shells.*` hierarchy (AGENTS.md
conventions).

| Package | File | Action | Role |
|---|---|---|---|
| `Aclida.CLI.Completion.Shells.Backend` | `aclida-cli-completion-shells-backend.ads/.adb` | **Create** | Abstract `Shell_Backend` tagged limited type and its dispatching primitives; `Shell_Backend_Access` / `Nullable_Shell_Backend_Access`; `Install_Status` and `Resolved_Install_Path` (moved here from `…Completion.Install`); `Shell_Name_Array` (moved from `…Shells`). |
| `Aclida.CLI.Completion.Shells.Registry` | `aclida-cli-completion-shells-registry.ads/.adb` | **Create** | `Shell_Backend_Registry` (ordered, per-root), `Register`, `Find`, `Length`, `Element`, `Remove`, and the registry-aware selector-argument factory. |
| `Aclida.CLI.Completion.Shells.Builtins` | `aclida-cli-completion-shells-builtins.ads/.adb` | **Create** | The four built-in `Shell_Backend` instances (a `Builtin_Backend` type carrying a `Shell_Kind`), delegating to the existing catalog and the four `…Shells.*_Backend` children. |
| `Aclida.CLI.Completion.Shells` | `…shells.ads/.adb` | **Modify** | Keeps `Shell_Kind` and the `Kind_*` catalog as the built-in facts; `Generate_Script` / `Format_Output` / `Generate_Install_Instructions` demoted to built-in convenience wrappers or re-exported through `Builtins`. |
| `Aclida.CLI.Completion.Shells.Arguments` | `…shells-arguments.ads/.adb` | **Modify** | Replaced by the registry-aware selector; `Shell_Enums` (the fixed `Shell_Kind` instantiation) is retired from the selection path. |
| `Aclida.CLI.Completion.Shells.Detect` | `…-detect.ads/.adb` | **Modify** | `Detect_Shell_From_Env` and `Detect_Shell` take a `Shell_Backend_Registry` handle and iterate backends; the fixed `Probe_Priority` constant becomes a per-backend `Detection_Priority`. |
| `Aclida.CLI.Completion.Install` | `aclida-cli-completion-install.ads/.adb` | **Modify** | Becomes a façade: environment reads + per-backend `Resolve_Install_Path` / `Reload_Hint` / `Unsupported_Message`. |
| `Aclida.CLI.Commands.Root_Command` | `…root_command.ads/.adb` | **Modify** | Private `Shell_Backends : Shell_Backend_Registry` field (or inside `Builtin_Surface`); public `Register_Shell_Backend`, `Shell_Backend_Count`, `Shell_Backend_At`, `Remove_Shell_Backend`; `Add_Builtin_Completion_Subcommand` pre-registers the four built-ins and builds the selector from the registry; `Handle_Completion` resolves through the registry. |

Rationale for splitting `Backend` / `Registry` / `Builtins`:

* `Backend` depends only on `String_Types`, `Aclida.Results` and `Aclida.CLI.Completion` (for
  `Completion_Result`). It is the interface third-party crates with-clause.
* `Registry` depends on `Backend`; it holds the ordered registry and the selector factory, so
  `Detect` and `Root_Command` with it without a cycle.
* `Builtins` depends on `Backend` and the existing catalog + four child backends. The four
  children are **not** modified; they remain the byte-identical script/format implementations.

Dependency direction:

```mermaid
flowchart BT
    ST["String_Types"]
    Backend["Shells.Backend"]
    Builtins["Shells.Builtins"]
    Registry["Shells.Registry"]
    Detect["Shells.Detect"]
    Install["Completion.Install"]
    Root["Commands.Root_Command"]
    ST --> Backend
    Builtins --> Backend
    Registry --> Backend
    Registry --> Builtins
    Detect --> Registry
    Install --> Registry
    Root --> Registry
```

No cycle: `Backend` never withs `Shells`, `Registry` never withs `Root_Command`.

---

## 4. Decision 2 — Type hierarchy and public API shape

Three candidates were evaluated.

### 4.1 Option (a) — abstract tagged `Shell_Backend` + per-root registry — **CHOSEN**

`Shell_Backend` is an abstract tagged limited type, with dispatching primitives. The four
built-ins are instances (`Builtin_Backend`) registered by the framework. The registry lives on
`Root_Command`. This matches ADR-0020 (provider conventions), the existing
`Value_Provider` (`libs/cli/src/aclida-cli-value_providers.ads:127-160`) and
`Shortcut_Provider` (`aclida-cli-shortcuts.ads:127-160`) shapes, and clap's `Generator` (§2.1).

Interface (names indicative; the `ads` task fixes signatures):

```ada
package Aclida.CLI.Completion.Shells.Backend
  with SPARK_Mode => On
is
   type Shell_Backend is abstract tagged limited private;
   type Nullable_Shell_Backend_Access is access all Shell_Backend'Class;
   subtype Shell_Backend_Access is not null Nullable_Shell_Backend_Access;

   type Install_Status is (Supported, Unsupported, Undeterminable);
   type Resolved_Install_Path is record
      Status : Install_Status := Supported;
      Path   : String_Type := Empty_String;
   end record;

   --  Identity
   function Name (Self : Shell_Backend) return String_Type is abstract;
   function Display_Name (Self : Shell_Backend) return String_Type is abstract;
   function Description (Self : Shell_Backend) return String_Type is abstract;
   function Aliases (Self : Shell_Backend) return Shell_Name_Array;
   function Usage_Example (Self : Shell_Backend; App_Name : String_Type) return String_Type is abstract;

   --  Version gate
   function Minimum_Version (Self : Shell_Backend) return String_Type is abstract;
   function Is_Version_Supported (Self : Shell_Backend; Version : String_Type) return Boolean;

   --  Generation and formatting (the LLR contract)
   function Generate_Script (Self : Shell_Backend; App_Name : String_Type) return String_Type is abstract;
   function Format_Output (Self : Shell_Backend; Result : Completion_Result) return String_Type is abstract;
   function Generate_Install_Instructions (Self : Shell_Backend; App_Name : String_Type) return String_Type;

   --  Detection descriptors (consumed by Shells.Detect)
   function Version_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is abstract;
   function Edition_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is abstract;
   function Hint_Env_Vars (Self : Shell_Backend) return Shell_Name_Array is abstract;
   function Shell_Name_Suffixes (Self : Shell_Backend) return Shell_Name_Array is abstract;
   function Detection_Priority (Self : Shell_Backend) return Natural is abstract;

   --  Installation
   function Is_Install_Supported (Self : Shell_Backend) return Boolean is abstract;
   function Resolve_Install_Path
     (Self : Shell_Backend; App_Name : String_Type;
      Home, XDG_Data_Home, XDG_Config_Home : String_Type) return Resolved_Install_Path is abstract;
   function Reload_Hint (Self : Shell_Backend) return String_Type;
   function Unsupported_Message (Self : Shell_Backend; App_Name : String_Type) return String_Type;

   --  Convenience, total, derived from the abstract primitives
   function Matches_Name (Self : Shell_Backend; Name : String_Type) return Boolean;
private
   type Shell_Backend is abstract tagged limited null record;
end Aclida.CLI.Completion.Shells.Backend;
```

> **Post-checkpoint refinement (A85).** The shipped declarations differ from
> this indicative sketch in two recorded ways. `Nullable_Shell_Backend_Access`
> is `access constant Shell_Backend'Class` (not `access all`): a mutable access
> component fails the SPARK formal container's `Copy_Element` ownership rule, so
> `Register` could not be proved with `access all`. Backends are therefore
> read-only through the registry — every primitive is a function, and
> registration still accepts the example's `Nu'Access` (access to a
> library-level mutable object converts to the access-to-constant handle).
> `Registry.Element` carries `Pre'Class => Index <= Length (Registry)` rather
> than a plain `Pre`, because a non-class-wide `Pre` on a dispatching primitive
> is illegal in SPARK; the observable contract is unchanged. The known proof
> limitations of these units are listed in ADR-0038 § "Known proof
> limitations".

Registry (order is registration order; `Find` is the only name lookup, and it exists to *select
a backend* from the subcommand's positional, not to retrieve argument values):

```ada
package Aclida.CLI.Completion.Shells.Registry is
   type Shell_Backend_Registry is tagged private;

   procedure Register
     (Registry : in out Shell_Backend_Registry;
      Backend  : Shell_Backend_Access;
      Result   : out Aclida.Results.Result_Type);   --  failure on collision (Q2)

   function Find (Registry : Shell_Backend_Registry; Name : String_Type) return Nullable_Shell_Backend_Access;
   function Length (Registry : Shell_Backend_Registry) return Natural;
   function Element (Registry : Shell_Backend_Registry; Index : Positive) return Shell_Backend_Access
     with Pre => Index <= Length (Registry);

   procedure Remove (Registry : in out Shell_Backend_Registry; Backend : Shell_Backend_Access; ...);
end Aclida.CLI.Completion.Shells.Registry;
```

Copy semantics of `Shell_Backend_Registry`: it holds **only non-owning references**, exactly
like `Value_Provider_Vectors` (`aclida-cli-commands-root_command.ads:2132-2143`). The caller
owns each backend; a library-level or heap-allocated instance lives at least as long as the
root. Registration copies an access value, never the backend.

**The selector.** `completion <shell>` must accept a registered backend's canonical name and
aliases, case-insensitively, and still reject unknown names with the current message + listing.
A plain `Shell_Kind` enum cannot. The chosen shape is a **registry-aware argument entity**
created by the registry package: an `Abstract_Argument` descendant that carries a non-owning
registry handle and overrides the dispatching validation/help/serialization queries so that:

* `Validate` accepts a name iff `Find` returns a backend (case-insensitive, aliases included);
* the "Invalid value" diagnostic lists the registered canonical names with their descriptions
  (byte-identical to today's `Valid_Values_Description` for the default registry);
* `Get_Allowed_Values_Description` / `Get_Allowed_Values_Detailed` return registry-derived text,
  so the help listing and the IR's `acceptedValues`/`allowedValues` stay populated (Q5);
* the completion engine offers registered names as candidates (via a completion provider or the
  allowed-values fallback).

The exact base (a constrained-string instance plus a case-normalizing validator, or a bespoke
`Argument` descendant) is Q8; the observable contract above is fixed.

### 4.2 Option (b) — keep `Shell_Kind` public + add a registered-backend handle — rejected

* Keeps the closed enumeration as the *public* selection surface and adds a second handle path.
  Two representations of "a shell", two dispatch paths (enum `case` plus registry lookup), two
  listing/merging paths, two detection paths.
* The LLR's "a shell backend interface defines the contract for script generation" would cover
  only the new shells; the built-ins would remain enum cases outside the interface.
* The dynamic listing would have to merge enum facts with registry entries; collision,
  ordering and byte-identity get harder to reason about.
* It is a smaller migration, but it institutionalises the split the LLR is trying to remove.

### 4.3 Option (c) — record of access-to-subprogram callbacks — rejected

* A record of `access function` fields (name, generate, format, install, detect) avoids a tagged
  type entirely and is the smallest public surface.
* It is **not extensible**: adding a primitive later changes the record (a public break);
  there is no `'Class`-wide dispatch; per-backend state/tag is impossible without more fields.
* Access-to-subprogram values in a long-lived per-root registry raise lifetime and
  accessibility questions the project already answers with tagged limited provider types.
* ADR-0020 settled provider conventions on abstract tagged dispatching; this option contradicts
  precedent for no benefit.

### 4.4 Consequences of (a)

* The **four built-ins become instances**, but their bodies delegate to the unchanged catalog and
  the four `…Shells.*_Backend` children, so all generated bytes, formatted output, install paths
  and detection results are identical.
* `Shell_Kind` remains a public **built-in catalog type** and the `Kind_*` functions remain, so
  existing goldens and tests that use them keep compiling. It is no longer the extension
  mechanism. Deprecating/removing it can be a later, separate cleanup.
* `completion <shell>` keeps working for bash/zsh/fish/powershell and gains every registered
  name; unknown names produce the same error class as today.
* Detection becomes registry-driven: the fixed `Probe_Priority` constant
  (`aclida-cli-completion-shells-detect.ads:73`) is replaced by per-backend
  `Detection_Priority` (Q4).
* `--install` becomes a backend query: `Is_Install_Supported` + `Resolve_Install_Path` +
  `Reload_Hint` (Q3). The built-ins delegate to the existing `Install` path logic unchanged.

---

## 5. Decision 3 — String handling

* **All names, aliases, descriptions, script text, probe names, install paths and messages are
  `String_Type`** through `anystrings` (ADR-0006). No `Standard.String` crosses a public
  contract. `String_Type` is the only string type in the new `.ads`.
* The registry keys are `String_Type`. Name comparison lower-cases with the existing
  `To_Lower`/`To_String_Type` helpers, preserving today's case-insensitive shell matching
  (Q10 / folded into Q2).
* Script bytes leave `String_Type` exactly at the existing boundary:
  `To_UTF_8 (Generate_Script (...))` for `Ada.Directories`/`Stream_IO` (already the pattern in
  `Write_And_Report`, `aclida-cli-commands-root_command.adb:7383-7414`) and `Term.Plain` for
  stdout. No new conversion is introduced.
* Environment reads stay on `String_Types.Environment` (`Get_Env` / `Env_Exists`) inside the
  wrapper layer; the pure detection core keeps taking `Env_Binding_Array` of `String_Type`.
* **Backend portability:** the new types and comparison logic must compile and behave identically
  on `standard`, `wide_string`, `wide_wide_string`, `uxstring` and `vss`. The new code adds no
  `Character_Type` arithmetic and no `String`/`String_Type` overload pair; script templates are
  unchanged. The byte-identical goldens are the regression net on all five backends
  (AGENTS.md § Backend portability; `.opencode/ada-lessons-learned.md` § String Types).

---

## 6. Decision 4 — SPARK strategy and AoRTE

**Proof scope (unchanged boundary).** Script generation, formatting and install-path string
concatenation remain **outside** the proof scope: they are complex string transforms already
marked Non-SPARK (`aclida-cli-completion-shells.ads` header: "SPARK Status: Non-SPARK";
`…-detect.ads`, `…-install.ads` likewise). This feature adds no new Gold unit and moves no Gold
boundary.

**Declarations.** `Shells.Backend` can be `SPARK_Mode => On` at the declaration level, mirroring
`Value_Providers` (`aclida-cli-value_providers.ads:69-77`): the abstract primitives have no
bodies to prove, and the derived totals (`Matches_Name`, `Reload_Hint`, `Unsupported_Message`)
are provable. Concrete built-in bodies stay `SPARK_Mode => Off` where they touch string
formatting, as today.

**Registry storage.** The per-root registry uses the established
`SPARK.Containers.Formal.Unbounded_Vectors`-of-wrapper-handle pattern
(`Value_Provider_Handle`, `Shortcut_Provider_Handle`,
`aclida-cli-commands-root_command.ads:2114-2164`). `Root_Command` is not `SPARK_Mode => On`, so
this changes neither its proof status nor its container discipline.

**AoRTE.** No exception is control flow:

* `Register` reports collisions through `Aclida.Results.Result_Type` (the
  `Register_Shortcut_Provider` precedent, `aclida-cli-commands-root_command.ads:388-405`).
* `Find` returns `null` for an unregistered name; the handler branches on null and emits the
  existing "unknown shell" diagnostic.
* The selector argument returns the standard `Aclida.CLI.Types.Validation_Result`.
* Detection keeps its discriminated `Shell_Detection` return (`Detected` / `Not_Detected` /
  `Unrecognized_Shell` / `Unsupported_Version`).
* No bounded buffer is fed by caller data. The detection wrapper's fixed `Max_Probe_Names := 32`
  (`…-detect.adb:17`) is replaced by iteration over the registry, so a registry of any size is
  handled without a cap or an overflow branch.
* `Length`/`Element` carry `Pre => Is_Valid (Registry) and Index <= Length (Registry)`; `Find` is
  total.

**Contracts callers can prove.** Amended 2026-11-03 (human decision: developer-data contracts for
shell completion): the developer-provided data is bounded by class-wide contracts (`Max_Name_Length`
for names, aliases and display names; `Max_Text_Length` for the usage example and the application
name), the registry holds at most `Max_Registered_Backends` backends and `Register` fails when it
is full, and the four operations that dispatch (`Matches_Name`, `Is_Version_Supported`,
`Generate_Install_Instructions`, `Registry.Find`) are procedures with an output parameter.

---

## 7. Decision 5 — Dependencies

**None new.** The feature uses only existing units:

| Used for | Existing unit |
|---|---|
| Result pattern | `Aclida.Results` |
| Strings | `String_Types` (anystrings) |
| Registry container | `SPARK.Containers.Formal.Unbounded_Vectors` (as `Value_Providers`) |
| Argument base / selector | `Aclida.CLI.Arguments`, `Aclida.CLI.Types.Constrained.Strings` |
| Completion result type | `Aclida.CLI.Completion` |
| Built-in script/format bodies | the four `Aclida.CLI.Completion.Shells.*_Backend` children |
| Environment reads | `String_Types.Environment` |
| Root integration | `Aclida.CLI.Commands.Root_Command` |

No Alire crate, no format parser, no filesystem library beyond the existing
`Ada.Directories`/`Stream_IO` use in `Write_And_Report`. This keeps ADR-0017's "no bundled
format parser" spirit and ADR-0006's interface-not-implementation rule.

---

## 8. The `completion` subcommand after the change

* `Add_Builtin_Completion_Subcommand` pre-registers the four built-ins in the fixed order
  `Bash, Zsh, Fish, Powershell` (so the default listing remains byte-identical), then creates the
  registry-aware selector argument and the hidden `__complete` subcommand as today.
* `Handle_Completion`:
  * no positional → `Detect_Shell (Registry)` as today (registry-driven);
  * positional → `Find (Registry, Name)`; `null` → the existing "unknown shell" error with the
    registry-derived supported list; else `Generate_Script (Backend, App_Name)`;
  * `--install` → `Is_Install_Supported`, then `Resolve_Install_Path_From_Environment (Backend,
    App_Name)`, then the unchanged `Write_And_Report (Path, Backend)`.
* `Handle_Complete` (`__complete`) uses `ACLIDA_COMPLETE_SHELL`, which is a shell **name**; it
  resolves through the registry (`Find`) instead of `Parse_Shell_Name` + enum dispatch. A name
  that no longer matches a registered backend falls back to the first registered backend (the
  current code falls back to Bash), preserving the "TAB never breaks" rule.

---

## 9. IR dump (`llr_21_command_ir_json_dump`)

Shells appear in the IR only as the `completion` subcommand's positional facts:
`acceptedValues`/`allowedValues` and the per-value descriptions
(`docs/tech-specs/command-ir-json-dump.md:158-190,213`). The registry-aware selector preserves
these by deriving them from the registry:

* default registry → exactly the four built-in names with the current descriptions (byte-identical
  IR golden);
* with registered backends → the additional names and their descriptions appear in
  `acceptedValues`, in registration order, with no dumper change.

No new IR facet is introduced: the scripts themselves were never in the IR. If the gate decides
the IR must **not** carry dynamic backends (Q5 option ii), the selector becomes an untyped
positional and the `completion` positional's `allowedValues` disappears — a golden change.

---

## 10. Migration

* Replace the `Shell_Enums`-based selector in `Add_Builtin_Completion_Subcommand`
  (`aclida-cli-commands-root_command.adb:7285-7295`) with the registry factory.
* Replace `Shell_Enums.Get_Value` in `Handle_Completion` (`:7544`) with `Find` + null check.
* Replace `Parse_Shell_Name` dispatch in `Handle_Complete` with `Find`.
* Replace `Shells.Detect.Probe_Priority` and the `Shells.*_Env_Vars`/`Shell_Name_Suffixes` calls
  with registry iteration over backend primitives; `Detect_Shell_From_Env` gains a registry
  parameter.
* `Install` keeps `Resolve_Install_Path_From_Environment` and `Reload_Hint` signatures, but takes
  a backend (or the handler passes backend primitives); `Install_Status` /
  `Resolved_Install_Path` move to `Backend` and `Install` re-exports them for source
  compatibility.
* Existing enum-based helpers/tests (`Shell_Args.Shell_Enums`, `Shells.Kind_*`) keep compiling
  where they read facts; tests that assert the selector's typed `Shell_Kind` value move to the
  registry-backed selector (the `test-generation` task derives them from the LLRs).
* `MAX_CUSTOM_ARGS`/`BUILTIN_DECLARATIONS` accounting for the shell argument is unchanged (the
  selector is still one captured argument).

---

## 11. Test and probe strategy (for the `test-generation` task)

1. **Open interface:** a test double implementing `Shell_Backend` produces a known script and
   format; registered on a root, `completion <custom>` emits it.
2. **Registry ordering/listing:** `completion` with no argument lists built-ins first; with a
   registered backend appended it lists the extra name in registration order.
3. **Collision:** registering a name/alias equal to a built-in or to a previous backend returns a
   failure `Result_Type` and leaves the registry unchanged (Q2).
4. **Selector validation:** registered names and aliases parse case-insensitively; unknown names
   are rejected with the registry-derived listing.
5. **Detection:** a registered backend with version/edition/hint probes is detected; built-in
   priority (Zsh, Bash, Fish, Powershell) is preserved.
6. **Install:** a registered backend with a path resolves and writes; one without support reports
   unsupported; built-in paths unchanged.
7. **Byte-identical goldens:** the four built-ins' scripts, formats, listings and detection
   results are unchanged, on all five `String_Type` backends.
8. **IR:** the default `completion` positional's `acceptedValues` golden is unchanged; with a
   registered backend it gains the extra name.

---

## 12. Open questions

Each has options for the human gate; **the recommendation is marked ★**.

1. **Can an application override or remove a built-in?**
   (a) ★ No: a collision on a built-in name/alias fails registration; built-ins are permanent.
   (b) Yes: a registered backend may replace a built-in in place (then `Shell_Kind` facts and the
   old enum helper diverge). (c) Remove allowed, override not.
   *Recommendation (a):* byte-identity and golden stability; removal/override can be a later
   additive feature.

2. **How are name collisions handled (case-insensitivity, aliases)?**
   (a) ★ Registration fails fast with a `Result_Type` naming the colliding name (the
   `Register_Shortcut_Provider` precedent); names and aliases share one flat, case-insensitive
   namespace. (b) Last-wins (silent shadowing, rejected by the shortcut-collision policy
   analogy). (c) First-wins silently.
   *Recommendation (a).*

3. **Where does `--install` put a script for a custom backend?**
   (a) ★ The backend supplies `Resolve_Install_Path`; a backend that cannot determine a portable
   path sets `Is_Install_Supported => False` and `Handle_Completion` reports the existing
   unsupported message. (b) The framework defines one default path
   (`${XDG_DATA_HOME:-~/.local/share}/<app>/completions/<name>`) for backends that do not
   override it. (c) `--install` is rejected for non-built-ins.
   *Recommendation (a):* the framework cannot know another shell's conventions.

4. **What is the detection priority of a custom backend?**
   (a) ★ Every backend exposes `Detection_Priority`; built-ins keep their current relative order
   [Zsh, Bash, Fish, Powershell] and custom backends get priorities after them, in registration
   order. (b) Strict registration order for everyone (would change built-in detection when a
   custom backend is registered). (c) Custom backends are never auto-detected; they must be
   named explicitly.
   *Recommendation (a):* preserves built-in detection byte-identity and lets a backend author
   claim "I am the real invoker".

5. **Does the IR expose registered shell names in the `completion` positional?**
   (a) ★ Yes: the selector derives `acceptedValues` from the registry, so the default IR golden
   is unchanged and registered shells appear. (b) No: the selector becomes an untyped string and
   the positional's `allowedValues` disappears (IR golden change). (c) Only built-ins appear.
   *Recommendation (a).*

6. **Does `meta.status` of llr_20_shell.32 move back?**
   Currently `implemented` with no honest test. (a) ★ The `llr` task resets it to `approved`
   (design agreed, implementation pending); `validate`/`review` restore `implemented` only when
   the new tests pass. (b) Leave `implemented` and fix it in the implementation commit.
   (c) Mark it `partially implemented`.
   *Recommendation (a):* an honest status during the episode; no requirement file is edited by
   this task.

7. **How wide is the byte-identical guarantee for the built-ins?**
   (a) ★ Scripts, formatted output, install paths, **and** listing/detection order/results.
   (b) Only scripts and formatted output; listing/detection may reorder.
   *Recommendation (a):* the e2e and `.pot` goldens cover listing text too.

8. **What is the selector argument's base type?**
   (a) ★ A registry-aware `Abstract_Argument` descendant created by the registry package,
   overriding validation/help/serialization queries. (b) A `Constrained.Strings` argument with a
   case-normalizing validator (needs a normalize hook the type may not offer). (c) A plain
   `String_Type` positional validated in `Handle_Completion` (loses parser-level rejection and
   the IR allowed-values).
   *Recommendation (a),* subject to what the constrained-string machinery already exposes; the
   observable contract in §4.1 is fixed either way.

9. **When may `Register_Shell_Backend` be called, and what happens after `Run`?**
   (a) ★ "Application setup time" = before the first `Run`; a post-`Run` registration returns a
   failure `Result_Type` (listing/output is already materialised). (b) Allowed until the first
   dispatch. (c) Allowed any time, re-listing on each use.
   *Recommendation (a):* matches the LLR wording and keeps the selector's allowed values and the
   IR stable.

---

## 13. arc42 / ADR updates

* **New ADR-0038 (Proposed):** "Application-Registered Completion Shell Backends behind an
  Abstract Interface and a Per-Root Registry" — records Decision 2 and the boundary move.
* **`docs/architecture/06-shell-completion.md`:** the "Shell Backend Interface" section gains the
  open interface + registry; the "Three-Layer Design" note that "new shells can be added by
  implementing the backend and registering it" becomes concrete (register on the root before
  `Run`); the stale "Shell_Kind enumeration" contract is corrected.
* **`docs/architecture/03-building-blocks.md`:** the package-hierarchy tree gains the
  `Aclida.CLI.Completion` branch (Backend / Registry / Builtins / Detect / Install).

## 14. Traceability

* llr_20_shell.32 — open interface (`Shell_Backend`), per-root registration
  (`Register_Shell_Backend`), dynamic listing (`completion` no-argument/supported list).
* llr_20_shell.34 — selector, `--install`, XDG paths, detection (registry-driven).
* llr_20_shell.30/33/38 — the four built-in backends and their byte-identical goldens (unchanged
  bodies).
* llr_21_command_ir_json_dump — the `completion` positional's `acceptedValues` (§9).
* ADR-0014 (extended), ADR-0015 (non-owning handles), ADR-0020 (provider conventions),
  ADR-0037 (per-root, no globals), ADR-0006 (`String_Type`).
