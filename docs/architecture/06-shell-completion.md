# Shell Completion - Technical Specification

> Derived from ADR-0014 (Shell Completion Architecture)
> Requirements: FUNC-SHELL-001, FUNC-SHELL-004 through FUNC-SHELL-010

## Overview

Shell completion provides TAB-completion for commands, options, and arguments across Bash, Zsh, Fish, and PowerShell. The architecture uses a runtime callback model: thin shell scripts call back into the application binary via a hidden `__complete` command, and a shell-agnostic completion engine returns candidates.

## Package Hierarchy

All packages are flat in `libs/cli/src/` following existing conventions.

```
Aclida.CLI.Completion                        -- Core engine + types
Aclida.CLI.Completion.Shells                 -- Shell backend interface
Aclida.CLI.Completion.Shells.Bash            -- Bash script generation + output formatting
Aclida.CLI.Completion.Shells.Zsh             -- Zsh script generation + output formatting
Aclida.CLI.Completion.Shells.Fish            -- Fish script generation + output formatting
Aclida.CLI.Completion.Shells.Powershell      -- PowerShell script generation + output formatting
```

Files:
```
aclida-cli-completion.ads / .adb
aclida-cli-completion-shells.ads / .adb
aclida-cli-completion-shells-bash.ads / .adb
aclida-cli-completion-shells-zsh.ads / .adb
aclida-cli-completion-shells-fish.ads / .adb
aclida-cli-completion-shells-powershell.ads / .adb
```

## Integration Points

### 1. Root_Command (ADR-0013)

Two built-in subcommands added, following the same pattern as `Add_Builtin_Help_Subcommand` and `Add_Builtin_Version_Subcommand`:

- **`completion`** — Visible subcommand. Takes a positional argument (shell name) and outputs the corresponding shell script. No argument shows usage with installation instructions.
- **`__complete`** — Hidden subcommand. Called by shell scripts during TAB completion. Accepts `--words` (the partial command line) and `--cursor` (word index). Returns completion candidates to stdout.

New package variables in Root_Command (alongside `Help_Subcommand_Id`, `Version_Subcommand_Id`):
```ada
Completion_Subcommand_Id  : Command_Id_Extended := 0;
Complete_Subcommand_Id    : Command_Id_Extended := 0;  --  __complete (hidden)
```

New internal procedures:
```ada
procedure Add_Builtin_Completion_Subcommand (Root : Root_Command_Access);
procedure Handle_Completion (Context : in out Execution_Context);
procedure Handle_Complete (Context : in out Execution_Context);
```

A public procedure to disable the built-in completion subcommand (for apps that don't want it):
```ada
procedure Disable_Completion (Root : Root_Command_Access);
function Has_Completion (Root : Root_Command_Access) return Boolean;
```

### 2. Arguments (ADR-0011)

Two new fields added to `Abstract_Argument`:

```ada
type Abstract_Argument is abstract tagged record
   ...  --  existing fields
   Value_Hint          : Value_Hint_Kind := No_Hint;
   Completion_Provider : Completion_Provider_Access := null;
end record;
```

New public API on `Abstract_Argument`:

```ada
procedure Set_Value_Hint (Argument_Instance : in out Abstract_Argument'Class; Hint : Value_Hint_Kind);
function Get_Value_Hint (Argument_Instance : access Abstract_Argument) return Value_Hint_Kind;

procedure Set_Completion_Provider (Argument_Instance : in out Abstract_Argument'Class; Provider : Completion_Provider_Access);
function Get_Completion_Provider (Argument_Instance : access Abstract_Argument) return Completion_Provider_Access;
```

New parameters on argument constructors such as `Create_Argument`,
`Create_Option`, and `New_Flag`:
```ada
Value_Hint          : Value_Hint_Kind := No_Hint;
Completion_Provider : Completion_Provider_Access := null;
```

## Core Types (Aclida.CLI.Completion)

### Value_Hint_Kind

Enumeration for shell-native completion hints. Maps to shell-specific behaviors (e.g., Bash `compopt -o filenames`).

```ada
type Value_Hint_Kind is
  (No_Hint,        --  No hint (default)
   File_Path,      --  File path completion
   Dir_Path,       --  Directory path completion
   Username,       --  System username completion
   Hostname,       --  Hostname completion
   Url,            --  URL completion (no shell-native, but hint for custom providers)
   Command_Name,   --  Executable name completion
   Environment);   --  Environment variable name completion
```

### Completion_Directive

Bit-flag type controlling shell behavior for a set of completion candidates.

```ada
type Completion_Directive is mod 2**8;

Directive_Default           : constant Completion_Directive := 0;
Directive_No_Space          : constant Completion_Directive := 1;  --  Don't add trailing space
Directive_No_File_Completion : constant Completion_Directive := 2;  --  Suppress fallback to file completion
Directive_Keep_Order        : constant Completion_Directive := 4;  --  Preserve order (don't sort)
Directive_Filter_File_Ext   : constant Completion_Directive := 8;  --  Filter by file extension (with Ext hint)
```

Using modular arithmetic allows combining directives: `Directive_No_Space or Directive_Keep_Order`.

### Completion_Item

A single completion candidate. The type is private (its record holds the
text as `Aclida.UTF_8_Storage.Stored_String`), so callers build an item with
`Make_Item` and read it with `Value_Of` and `Description_Of`. The public profiles,
copied from `libs/cli/src/aclida-cli-completion.ads`:

```ada
function Make_Item
  (Value : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Completion_Item;

function Value_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String;        --  The completion text
function Description_Of (Item : Completion_Item) return Aclida.UTF_8.UTF_8_String;  --  Optional description (for Zsh/Fish)
```

### Completion_Result

The full return value from the completion engine.

```ada
--  No item cap: the vector is unbounded and shells page their own candidate
--  lists.  The former Max_Completion_Items constant was never used; config-v2
--  (ADR-0037, accepted) deletes it.

package Completion_Item_Vectors is new
  SPARK.Containers.Formal.Unbounded_Vectors
    (Index_Type => Positive, Element_Type => Completion_Item);

type Completion_Result is record
   Items      : Completion_Item_Vectors.Vector;
   Directive  : Completion_Directive := Directive_Default;
end record;
```

### Completion_Provider_Access

Callback type for custom completion providers. Receives the incomplete input (what the user has typed so far for this argument/option) and returns completion candidates.

```ada
type Completion_Provider_Access is access function
  (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result;
```

This is defined in `Aclida.CLI.Completion` and imported by `Aclida.CLI.Arguments`.

### Completion_Context

Internal type representing the state of completion analysis. Not part of public API.

```ada
type Completion_State is
  (Expecting_Subcommand,   --  Next word could be a subcommand name
   Expecting_Option_Value, --  Next word is the value for the previous option
   Expecting_Positional,   --  Next word is a positional argument
   Expecting_Any);         --  Could be option or positional (e.g., after --)

type Completion_Context is record
   State          : Completion_State;
   Command_Id     : Aclida.CLI.Command.Command_Id;
   Current_Option : Aclida.CLI.Arguments.Argument_Access;  --  null if not mid-option
   Position_Index : Natural;  --  index into positional arguments consumed so far
end record;
```

## Core Engine (Aclida.CLI.Completion)

### Generate_Completions

The main engine function. Shell-agnostic. Called by `Handle_Complete`.

```ada
function Generate_Completions
  (Registry          : Aclida.CLI.Command.Command_Registry;
   Root_Id           : Aclida.CLI.Command.Command_Id;
   Words             : Aclida.Containers.String_Vectors.Vector;
   Cursor            : Positive;
   Argument_Lookup   : Argument_Lookup_Access := null;
   Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;
   Positional_Lookup : Positional_Lookup_Access := null) return Completion_Result
with Pre => Cursor <= Natural (Aclida.Containers.String_Vectors.Length (Words));
```

The signature is the one of `aclida-cli-completion-engine.ads` (package `Aclida.CLI.Completion.Engine`).

**Algorithm:**

1. Walk `Words(1..Cursor-1)` to determine the resolved command path (using command registry resolution — same logic as normal parsing, but lenient on errors).
2. Determine `Completion_Context`: what is the cursor word expecting?
   - If previous word was an option that takes a value → `Expecting_Option_Value`
   - If resolved command has subcommands and no `--` seen → `Expecting_Subcommand` (may also suggest options)
   - If `--` was seen → `Expecting_Positional`
   - Otherwise → `Expecting_Any`
3. Generate candidates based on context:
   - **Expecting_Subcommand**: Return subcommand names (with descriptions) + option names starting with current prefix
   - **Expecting_Option_Value**: Check for custom completion provider on the option; fall back to value hint
   - **Expecting_Positional**: Check for custom completion provider on the positional arg at `Position_Index`; fall back to value hint
   - **Expecting_Any**: Merge option names + positional completions
4. Filter candidates by prefix match against `Words(Cursor)` (the incomplete word)
5. Return `Completion_Result`

### Helper Functions

```ada
--  Get all option/flag names for a command (long and short forms). A second overload takes
--  Already_Used (the long names already on the line) before Argument_Lookup.
function Get_Option_Completions
  (Registry          : Aclida.CLI.Command.Command_Registry;
   Target_Command_Id : Aclida.CLI.Command.Command_Id;
   Prefix            : Aclida.UTF_8.UTF_8_String;
   Argument_Lookup   : Argument_Lookup_Access := null;
   Default_Policy    : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single)
   return Completion_Result;

--  Get subcommand name completions for a command.
function Get_Subcommand_Completions
  (Registry          : Aclida.CLI.Command.Command_Registry;
   Target_Command_Id : Aclida.CLI.Command.Command_Id;
   Prefix            : Aclida.UTF_8.UTF_8_String) return Completion_Result;

--  Apply value hint to produce shell-specific directives.
function Apply_Value_Hint
  (Hint : Value_Hint_Kind) return Completion_Result;
```

## Shell Backend Interface (Aclida.CLI.Completion.Shells)

> **ADR-0038 (Proposed):** the interface is now *open*. `Shell_Kind` below is retained as the
> built-in catalog type only; the extension mechanism is the abstract
> `Aclida.CLI.Completion.Shells.Backend.Shell_Backend` and the per-root
> `Shell_Backend_Registry`. See `docs/tech-specs/shell-backends.md` and ADR-0038.

### Shell_Kind (built-in catalog)

```ada
type Shell_Kind is (Bash, Zsh, Fish, Powershell);
```

### Backend Operations

Each shell backend provides two operations:

```ada
--  Generate the shell completion script that the user sources.
--  The script calls back into the binary via __complete.
--  @param App_Name The application binary name (for the script)
--  @return The complete shell script as a string
function Generate_Script
  (Shell    : Shell_Kind;
   App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

--  Format completion result for the shell script to parse.
--  Each shell expects different output format.
--  @param Shell The target shell
--  @param Result The completion candidates
--  @return Formatted output string (written to stdout)
function Format_Output
  (Shell  : Shell_Kind;
   Result : Completion_Result) return Aclida.UTF_8.UTF_8_String;
```

### Shell-Specific Formatting

| Shell | Script format | Output format |
|-------|---------------|---------------|
| Bash | `_app_completion()` function using `compgen` | One value per line |
| Zsh | `#compdef app` with `_app()` function | `value:description` per line |
| Fish | `complete -c app -n ...` | `value\tdescription` per line |
| PowerShell | `Register-ArgumentCompleter` | `value\tdescription` per line |

### Extensibility (ADR-0038)

The four built-in shells are instances of the abstract tagged `Shell_Backend`
(`Aclida.CLI.Completion.Shells.Backend`), pre-registered in the fixed order Bash, Zsh, Fish,
PowerShell on every root command. A backend's dispatching primitives cover identity
(`Name`, `Display_Name`, `Description`, `Aliases`, `Usage_Example`), the version gate, generation
and formatting, the detection descriptors (version/edition/hint variables, `$SHELL` suffixes,
`Detection_Priority`) and install resolution (`Is_Install_Supported`, `Resolve_Install_Path`,
`Reload_Hint`).

An application adds a shell at setup time (before the first `Run`) with
`Register_Shell_Backend` on its `Root_Command`. The per-root `Shell_Backend_Registry`
(`Aclida.CLI.Completion.Shells.Registry`) stores only non-owning handles, in registration order;
a name/alias collision fails fast with a `Result_Type`, and the registry-aware selector for
`completion <shell>` derives its accepted values and its help/IR listing from the registry
(ADR-0037: no process-global registry; ADR-0015: captured handles). Detection
(`Shells.Detect`) and install (`Completion.Install`) iterate the registry instead of the closed
catalog.

## Internal Completion Protocol

The `__complete` hidden subcommand:

```
app __complete -- word1 word2 word3
```

Where the last word is the incomplete word being completed. The `--cursor` option specifies which word index (1-based) is being completed. Default: last word.

**Output format:**
```
<directive_code>
<value>\t<description>
<value>\t<description>
...
```

Line 1: Decimal integer — the completion directive code.
Lines 2+: One candidate per line. Value and description separated by a TAB character. Description is optional.

## Runtime Flow

### Script Generation (`app completion bash`)

```mermaid
sequenceDiagram
    actor User
    participant Shell as User's shell
    participant App as app (Root_Command.Run)
    participant Backend as Bash Shell_Backend
    User->>Shell: eval "$(app completion bash)"
    Shell->>App: app completion bash
    App->>App: Handle_Completion reads the positional "bash"
    App->>App: selects the "bash" backend in the root's registry
    App->>Backend: Generate_Script ("app")
    Backend-->>App: Bash completion script
    App-->>Shell: script on stdout
    Shell->>Shell: sources the script
```

### TAB Completion (runtime)

```mermaid
sequenceDiagram
    actor User
    participant Script as Completion script
    participant App as app (Root_Command.Run)
    participant Engine as Completion engine
    participant Backend as Bash Shell_Backend
    User->>Script: app cl, then TAB
    Script->>App: app __complete -- app cl
    App->>App: Handle_Complete reads --words ["app", "cl"], --cursor 2
    App->>Engine: Generate_Completions (registry, engine, root_id, words, cursor)
    Engine->>Engine: resolves the root command, "cl" is a subcommand prefix
    Engine-->>App: Completion_Result with two items: clone, clean
    App->>Backend: Format_Output (result)
    Backend-->>App: "0\nclone\tClone a repository\nclean\tClean build artifacts\n"
    App-->>Script: formatted output
    Script-->>User: presents "clone" and "clean"
```

## SPARK Boundaries

| Package | SPARK Level | Rationale |
|---------|-------------|-----------|
| `Aclida.CLI.Completion` | Silver | Core engine: no runtime errors, but uses access types for providers |
| `Aclida.CLI.Completion.Shells` | Non-SPARK | Shell script generation uses I/O and complex string formatting |
| Shell backends (Bash, Zsh, Fish, PowerShell) | Non-SPARK | Template string output |

## Modifications to Existing Packages

### Aclida.CLI.Arguments

**New with clause:**
```ada
with Aclida.CLI.Completion;  --  For Value_Hint_Kind, Completion_Provider_Access
```

**New fields in Abstract_Argument (private section):**
```ada
Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
```

**New public subprograms:**
- `Set_Value_Hint` / `Get_Value_Hint`
- `Set_Completion_Provider` / `Get_Completion_Provider`

**New parameters in argument constructors** (`Create_Argument`,
`Create_Option`, `New_Flag`):
- `Value_Hint : Value_Hint_Kind := No_Hint`
- `Completion_Provider : Completion_Provider_Access := null`

### Aclida.CLI.Commands.Root_Command

**New with clause:**
```ada
with Aclida.CLI.Completion;
with Aclida.CLI.Completion.Shells;
```

**New fields in Root_Command (private section):**
```ada
Completion_Enabled : Boolean := True;
```

**New package variables:**
```ada
Completion_Subcommand_Id : Command_Id_Extended := 0;
Complete_Subcommand_Id   : Command_Id_Extended := 0;
```

**New public subprograms:**
- `Disable_Completion` / `Has_Completion`

**New private subprograms:**
- `Add_Builtin_Completion_Subcommand`
- `Handle_Completion` (visible `completion` subcommand handler)
- `Handle_Complete` (hidden `__complete` subcommand handler)

**Modification to `Run`:**
- After adding built-in help/version subcommands, also call `Add_Builtin_Completion_Subcommand` (if `Completion_Enabled`).
- Before full parsing, check if first argument is `__complete` for early dispatch (to avoid validation errors on partial input).

## Dependency Notes

**Circular dependency avoidance:** `Aclida.CLI.Completion` depends on `Aclida.CLI.Command` and `Aclida.CLI.Arguments`. `Aclida.CLI.Arguments` needs `Value_Hint_Kind` and `Completion_Provider_Access` from `Aclida.CLI.Completion`. This creates a potential circular dependency.

**Resolution:** Define `Value_Hint_Kind` and `Completion_Provider_Access` in `Aclida.CLI.Completion` as a pure-types package with no dependency on `Arguments` or `Command`. Then `Arguments` withs `Completion` (types only), and the completion engine body withs `Arguments` and `Command`. Alternatively, create a small `Aclida.CLI.Completion.Types` package for just the shared types if the circular dependency cannot be resolved.

## Error Handling

- The completion engine **never raises exceptions**. Invalid input (malformed words, out-of-range cursor) returns an empty `Completion_Result`.
- The `__complete` handler catches all exceptions and outputs an empty result (directive 0, no items). This ensures TAB never breaks the user's shell.
- Uses Result pattern where applicable, consistent with ADR-0010.

## Testing Strategy

Tests will be written against the `.ads` specifications before implementation:

1. **Unit tests for core engine:** `Generate_Completions` with various word/cursor combinations
2. **Unit tests for partial resolution:** `Generate_Completions` on partial command lines with valid/invalid paths
3. **Unit tests for each shell backend:** `Generate_Script` produces valid shell syntax, `Format_Output` matches expected format
4. **Integration tests via Root_Command:** Full flow through `Handle_Complete` with mock command trees
5. **Value hint / custom provider tests:** Verify provider callbacks are invoked correctly
