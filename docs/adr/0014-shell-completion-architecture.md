# Shell Completion Architecture

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-04-17; amended 2026-10-06 (status, completion protocol, provider API)
* Extended by: ADR-0026 (completion polish, deferred pivot consumer)

## Context and Problem Statement

CLI applications benefit greatly from shell auto-completion, which provides TAB-completion for commands, options, and arguments. Aclida needs a shell completion system that supports Bash, Zsh, Fish, and PowerShell while fitting into the existing command model architecture. How should Aclida generate and serve completion scripts, and how should custom completion logic integrate with the argument hierarchy?

## Decision Drivers

* All major frameworks (Cobra, Clap, Click, Picocli, optparse-applicative) provide shell completion
* Completions must work with Aclida's existing command model and argument hierarchy (ADR-0011)
* The architecture must support both static completions (commands, options) and dynamic completions (custom providers)
* Ada's compiled nature favors a runtime callback model over build-time code generation
* SPARK compatibility for core completion logic is desirable (ADR-0003)
* The system must integrate with the Root_Command entry point (ADR-0013)
* Related requirements: FUNC-SHELL-001, FUNC-SHELL-004 through FUNC-SHELL-010

## Considered Options

* Static script generation only (Picocli approach)
* Runtime callback via built-in completion subcommand (Cobra approach)
* Environment variable trigger with runtime callback (Click approach)
* Hybrid: AOT static scripts + runtime dynamic engine (Clap approach)

## Decision Outcome

Chosen option: "Runtime callback via built-in completion subcommand", because it provides the best balance of simplicity, dynamic capability, and Ada compatibility while following the most widely adopted pattern (Cobra, optparse-applicative).

### Positive Consequences

* Single mechanism: one architecture serves all four shells
* Dynamic completions: custom providers evaluated at completion time with current context
* No build step: users generate scripts by running `app completion <shell>`
* Leverages existing command model: completions derived from registered commands and arguments
* Integrates naturally with Root_Command (ADR-0013) as a built-in subcommand
* Extensible: new shells can be added by implementing the shell backend interface

### Negative Consequences

* Requires binary execution on each TAB press (mitigated by fast Ada startup)
* Internal completion arguments add hidden complexity
* Shell-specific script templates must be maintained for each supported shell
* Completion subcommand adds a visible command to every application

## Architecture Overview

### Three-Layer Design

```
┌─────────────────────────────────────────────────────┐
│ Layer 1: Shell Scripts (generated, shell-specific)  │
│  Bash / Zsh / Fish / PowerShell script templates    │
│  Invoke binary with internal __complete arguments   │
├─────────────────────────────────────────────────────┤
│ Layer 2: Completion Engine (Ada, shell-agnostic)    │
│  Parse partial command line → determine context →   │
│  query command model → invoke custom providers →    │
│  return candidates with directives                  │
├─────────────────────────────────────────────────────┤
│ Layer 3: Completion Providers (Ada, user-defined)   │
│  Custom callbacks attached to arguments/options     │
│  Value hints for shell-native completion            │
│  Default providers from command model               │
└─────────────────────────────────────────────────────┘
```

### Completion Flow

1. User presses TAB in shell
2. Shell script calls: `app __complete -- <words...>`, with the cursor index in `ACLIDA_COMP_CWORD` and the shell name in `ACLIDA_COMPLETE_SHELL`
3. Completion engine parses partial command line using existing lexer (ADR-0007)
4. Engine determines context: expecting subcommand, option name, option value, or positional argument
5. Engine queries command model for candidates or invokes custom completion provider
6. Engine formats output: one candidate per line, with directive prefix
7. Shell script parses output and presents candidates to user

### Built-in Completion Subcommand

Integrated into Root_Command (ADR-0013) alongside existing `help` and `version` subcommands:

```
app completion bash        → outputs Bash completion script
app completion zsh         → outputs Zsh completion script
app completion fish        → outputs Fish completion script
app completion powershell  → outputs PowerShell completion script
app completion             → shows usage with installation instructions
```

### Shell Backend Interface

Each shell backend provides two capabilities:

1. **Script generation**: Produce the shell-specific completion script that sources into the user's shell
2. **Output formatting**: Format completion candidates in the format expected by the shell script

The interface is designed for extensibility — new shells can be added by implementing the backend and registering it.

### Custom Completion Providers

Attached to arguments and options in the polymorphic hierarchy (ADR-0011):

```ada
--  Aclida.CLI.Completion
type Completion_Provider_Access is access function (Incomplete : String_Type) return Completion_Result;

--  Aclida.CLI.Arguments
procedure Set_Completion_Provider
  (Argument_Instance : in out Abstract_Argument'Class; Provider : Aclida.CLI.Completion.Completion_Provider_Access);
procedure Set_Value_Hint
  (Argument_Instance : in out Abstract_Argument'Class; Hint : Aclida.CLI.Completion.Value_Hint_Kind);

--  On an option:
Set_Completion_Provider (Format_Option.all, Format_Completer'Access);

--  On a positional argument:
Set_Value_Hint (File_Argument.all, Aclida.CLI.Completion.File_Path);
```

Completion providers receive the incomplete input and return a list of candidates; a provider takes precedence over a value hint when both are set. Value hints provide a simpler alternative for common cases (file paths, directories).

### Internal Completion Protocol

The binary recognizes a hidden `__complete` command, called as
`app __complete -- <words…>` (the Bash script runs
`app __complete -- "${COMP_WORDS[@]:1}"`,
`libs/cli/src/aclida-cli-completion-shells-bash_backend.adb`):

* Words: every word after `--`, as the shell sees them, without the binary name
* `ACLIDA_COMP_CWORD` (environment): 0-based index of the word being completed
  in the full word array, binary name included; the last word when unset or
  invalid
* `ACLIDA_COMPLETE_SHELL` (environment): the shell whose output format to use;
  Bash when unset
* Output format: line 1 is the directive code (decimal bit flags,
  `Completion_Directive` in `libs/cli/src/aclida-cli-completion.ads`), then one
  candidate per line in the shell's format (`Format_Output` in
  `libs/cli/src/aclida-cli-completion-shells.ads`)

The handler lives in `libs/cli/src/aclida-cli-commands-root_command.adb`
(`__complete` handler, `Generate_Completions` call).

The `__complete` command is hidden from help and the completion subcommand listing.

## Pros and Cons of the Options

### Static script generation only (Picocli)

Generate a complete shell script that contains all completion logic statically.

* Good, because no runtime dependency on the binary for completions
* Good, because works even if binary is not in PATH
* Bad, because cannot support dynamic/custom completion providers
* Bad, because generated scripts grow very large for complex CLIs
* Bad, because limited to Bash/Zsh (Picocli has no Fish/PowerShell)

### Runtime callback via built-in subcommand (Cobra)

Shell scripts call back into the binary for completion candidates.

* Good, because completions always reflect current command model
* Good, because supports dynamic custom providers
* Good, because script templates are small and stable
* Good, because most widely adopted pattern (Cobra, optparse-applicative)
* Good, because supports all four shells uniformly
* Bad, because requires binary execution on each TAB press

### Environment variable trigger (Click)

Use environment variables to switch the binary into completion mode.

* Good, because no separate completion command needed
* Bad, because environment variable mechanism is confusing for users
* Bad, because less discoverable than a subcommand
* Bad, because pollutes the application's environment variable namespace

### Hybrid AOT + runtime (Clap)

Offer both static script generation and a dynamic completion engine.

* Good, because maximum flexibility
* Bad, because significantly more complex to implement and maintain
* Bad, because two code paths to test and debug
* Bad, because dynamic engine is still marked unstable in Clap after years

## Links

* Related to: ADR-0007 (Lexer-Parser Architecture) — reuses lexer for partial command line parsing
* Related to: ADR-0011 (Polymorphic Argument Hierarchy) — completion providers on arguments/options
* Related to: ADR-0013 (Root Command Entry Point) — completion subcommand alongside help/version
* Extended by: ADR-0026 (Completion polish, deferred pivot consumer)
* Implements: FUNC-SHELL-001, FUNC-SHELL-004, FUNC-SHELL-005, FUNC-SHELL-006, FUNC-SHELL-007, FUNC-SHELL-008, FUNC-SHELL-009, FUNC-SHELL-010
* Inspired by: Cobra (Go), optparse-applicative (Haskell), Clap (Rust)
