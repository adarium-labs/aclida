# Root Command Entry Point Pattern

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-01-07; amended 2026-10-06 (built-in sub-commands, Run overloads); amended 2026-10-09 (nested Run unsupported); amended 2026-10-09 (nested rejection state-free and untranslated, A17); amended 2026-10-10 (amended by ADR-0036); amended 2026-11-20 (nested rejection is a permanent contract, Q1)
* Supersedes: ADR-0002 (command definition)
* Amended by: ADR-0036 (§ Root_Command Features — `Set_Section_Renderer`'s callback receives the `Help_Document` handle and a section position instead of a `Help_Section` value; proposed)

## Context and Problem Statement

CLI applications need a unified entry point that handles the complete execution lifecycle: argument reading, parsing, command resolution, handler dispatch, and error handling. How should Aclida structure this entry point to minimize boilerplate while providing flexibility?

## Decision Drivers

* Users expect minimal setup code for simple applications
* Built-in help (`--help`) and version (`--version`) are universally expected
* Error handling should be consistent and user-friendly
* Advanced users need access to underlying components
* Related requirements: FUNC-CMD-011, FUNC-CMD-012, FUNC-CMD-015

## Considered Options

* Provide only low-level components (registry, parser, executor separately)
* Single `Run` procedure taking all configuration
* Root_Command type with builder pattern and unified `Run` function
* Macro/annotation-based approach (not viable in Ada)

## Decision Outcome

Chosen option: "Root_Command type with builder pattern and unified Run function", providing a high-level abstraction that handles the complete lifecycle while exposing components for advanced use.

### Positive Consequences

* Minimal boilerplate for simple applications
* Automatic `--help/-h` and `--version/-V` flags
* Unified error handling and exit code management
* Components accessible for advanced customization
* Familiar pattern from Clap (Rust), Cobra (Go)

### Negative Consequences

* Additional abstraction layer to understand
* May hide complexity that advanced users want to control
* Built-in flags may conflict with user-defined flags (addressed by deferred resolution)

## Root_Command Features

### Automatic Built-in Flags

```ada
--  Automatically added:
--  --help / -h     Display help and exit
--  --version / -V  Display version and exit
```

Both use `No_Negation => True` and `Hide_Default_Value => True` for clean help output.

### Built-in Subcommands

```ada
--  Automatically available:
--  app help [command]  Display help for command
--  app version         Display version info
```

The first `Run` of a root installs the built-in sub-commands once
(`Builtin_Surface` in `libs/cli/src/aclida-cli-commands-root_command.ads`;
`Run_Core` in `libs/cli/src/aclida-cli-commands-root_command.adb`):

| Sub-command | Visibility | Installed | ADR |
|-------------|-----------|-----------|-----|
| `help [command]` | visible | always | this ADR |
| `version` | visible | always | this ADR |
| `completion <shell>` | visible | unless `Disable_Completion` was called | ADR-0014 |
| `__complete -- <words…>` | hidden | with `completion` | ADR-0014 |
| `__dump-registry` | hidden | always | ADR-0023 |
| `shortcut add/remove/list` | visible | only when the application calls `Register_Builtin_Shortcut_Command` | ADR-0020 |

### Deferred Conflict Resolution

If user defines conflicting short options:
- User's `-h` takes precedence; help uses `-?` as fallback
- User's `-V` takes precedence; version uses long-form only

### Unified Run Function

```ada
function Run (Root_Cmd : Root_Command_Access) return Exit_Code;

--  Same pipeline on an explicit argv (user tokens only, no program name)
function Run (Root_Cmd : Root_Command_Access; Argv : Aclida.Containers.String_Vectors.Vector) return Exit_Code;

--  Same, writing the framework's output to injected sinks (FUNC-CMD-022)
function Run
  (Root_Cmd : Root_Command_Access;
   Argv     : Aclida.Containers.String_Vectors.Vector;
   Stdout   : aliased in out Aclida.Terminal.Terminal;
   Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code;
```

The parameterless `Run` reads `Ada.Command_Line`; the two overloads are the
seams for tests and embedders.

Handles:
1. Read arguments from `Ada.Command_Line`
2. Check for `--version` early exit
3. Add help flags recursively to all subcommands
4. Tokenize and parse command-line input
5. Resolve command path
6. Execute validation
7. Dispatch to appropriate handler
8. Handle exceptions with formatted error messages
9. Return appropriate exit code

### Nested Runs Are Not Supported (2026-10-09; permanent contract, 2026-11-20)

The rejection below is a **permanent contract**, not a limit to lift before
release (human decision Q1, 2026-11-20, Track 2 remnants study § H). A REPL or
an embedded shell that needs to run commands stays outside `Run`.

`Run` is not re-entrant. A `Run` invoked from a handler, hook or middleware
while another `Run` is in progress on any root is detected by a process-wide
"run in progress" flag set at the start of `Run_With_Argv` and cleared on every
exit. Every public `Run` overload checks the flag FIRST, before any sink change
or other framework-state access, so the nested call touches none of the outer
run's state — its injected sinks included — and returns `Exit_Internal`. The
rejection is a fixed, untranslated `error: nested Run is not supported` line
written directly to the already-active outer stderr sink, deliberately not
through the diagnostic renderer or the translation seam: a raising host
translation callback must not be able to break the clean rejection.

The limitation is structural, not incidental: a run writes parsed values into
the declaration objects (`Reset_Run_State (Root_Cmd)`) and mutates process-wide
state (`Current_Root`, the reported diagnostics, the translation seam), none of
which can be saved and restored safely for a second concurrent run.

Full re-entrancy — moving per-run argument storage out of the command
declarations into a per-run frame — was recorded as a post-release architecture
item. **Dropped** (human decision 2026-11-20, Track 2 remnants study § H, Q1):
full re-entrancy is not planned, and no ADR records a per-run frame.
A `Pre => not Run_In_Progress` contract was considered and rejected: a handler,
hook or middleware cannot reasonably prove the outer run is over, and the
detection must be a loud, defined, testable failure rather than an assertion or
undefined behaviour.

### Component Access

For advanced use, components are accessible:
```ada
Registry : Command_Registry := Get_Registry (Root);
Engine   : Execution_Engine := Get_Engine (Root);
```

> **Superseded in part by [ADR-0043](0043-option-occurrence-state-and-registry-queries.md) (D5, T3-8 lot L5).**
> `Get_Registry` is removed. It returned the whole registry by value (KI-037). Read the root's
> registry through `Has_Root (Root)`, `Command_Count (Root)` and `Get_Command (Root, Id)`, which
> read it in place.
>
> **Amended 2026-11-25 (KI-048 P7e-8, D-l, human decision):** `Get_Engine` is removed. It returned
> the engine by value, so a handler attached to the returned copy never reached the root. The
> component-access example above is no longer valid.

## Metadata Support

```ada
Set_Version (Root, "1.0.0");
Add_Author (Root, "Jane Developer");
Set_Epilogue (Root, "See https://example.com for docs");
Set_Metadata (Root, "license", "Apache-2.0 WITH LLVM-exception");
```

## Example Usage

```ada
Root : Root_Command_Access := New_Root_Command
  (Name        => "myapp",
   Description => "My CLI application");

Set_Version (Root, "1.0.0");
Add_Subcommand (Root, Init_Cmd, Handle_Init'Access);
Add_Subcommand (Root, Build_Cmd, Handle_Build'Access);

--  Single entry point handles everything
return Run (Root);
```

## Links

* Inspired by: Clap (Rust), Cobra (Go), Commander.js
* Related to: FUNC-CMD-011, FUNC-CMD-012, FUNC-CMD-013, FUNC-CMD-014, FUNC-CMD-015
* Implemented in: `Aclida.CLI.Commands.Root_Command`
* Depends on: ADR-0007 (Lexer-Parser), ADR-0011 (Polymorphic Arguments)
