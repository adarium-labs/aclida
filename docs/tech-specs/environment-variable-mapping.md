# Technical Specification: Environment Variable Mapping for Options and Arguments

**Requirements:** FUNC-SHELL-002, FUNC-SHELL-002-A, FUNC-SHELL-002-B, FUNC-SHELL-002-C, FUNC-SHELL-002-D, FUNC-SHELL-002-E, FUNC-SHELL-002-F, FUNC-SHELL-002-G, FUNC-SHELL-002-H
**Date:** 2026-05-02
**Status:** Implemented (roadmap DEF-VAL-ENV done)

## 1. Overview

This specification defines how Aclida options and arguments can be backed by
environment variables. The feature lets a developer associate any
`Option`, positional `Argument`, or `Flag` with a named environment variable
(or have one derived automatically from a configurable application-level
prefix). When the option is not supplied on the command line, the framework
reads the variable through the `String_Types` environment API, applies the same parsing,
arity, and validation pipeline as for CLI input, reports failures via the
`Aclida.Results` Result pattern, and surfaces the binding in help output.

The design adds **no new SPARK-verified packages**. It extends the existing
`Abstract_Argument` record with four new optional fields (env name, sensitivity
flag, empty-string acceptance, and a derived/explicit discriminator), introduces a small
`Aclida.CLI.Environment` helper package that centralises name derivation and
delegates environment access to the public `String_Types` API from the
`anystrings` crate, and integrates resolution directly into the parsing stage.
This ensures that environment values remain in `String_Type` throughout the
Aclida boundary, receive the same precedence and validation rigor as
command-line tokens, and preserve the ordered resolution: CLI → env → reserved
config slot → default. Help rendering, error formatting, and diagnostic logging
are extended to display or suppress bindings and values according to the
sensitivity flag.

## 2. Affected Packages

| Package | Change | Rationale |
|---------|--------|-----------|
| `Aclida.CLI.Arguments` (.ads/.adb) | Add `Env_Name`, `Env_Is_Explicit`, `Sensitive`, and `Allow_Empty_Env` fields to `Abstract_Argument`. Add corresponding accessors and mutators. Extend factory functions. | Env binding, sensitivity, and empty-string behavior are properties of the argument definition. |
| `Aclida.CLI.Environment` (NEW pair) | Small leaf package providing: env name derivation (`Derive_Env_Name`), reading helper (`Read`) returning an `Env_Reading` record (Source, Value), and multi-value decoding logic. Its env access is implemented through `String_Types.Get_Env` and `String_Types.Env_Exists` from `anystrings`, not by calling `Ada.Environment_Variables` directly. | Centralises name derivation rules and keeps Aclida's env-facing boundary on the project-standard `String_Type` API. |
| `Aclida.CLI.Commands.Root_Command` (.ads/.adb) | Add `Env_Prefix : String_Type` field. Add prefix management subprograms. | The prefix is application-level state owned by the root command. |
| `Aclida.CLI.Parsing.Parser` (.adb) | Integrate environment resolution into the value binding phase. When a CLI value is missing for an argument, the parser consults `Aclida.CLI.Environment` to resolve and decode environment values before moving to defaults. | Integrating into the parser ensures environment values undergo identical validation and arity checks as CLI tokens. |
| `Aclida.CLI.Errors` (.ads/.adb) | Add error-kind constructors that identify the environment variable as the value source. | FUNC-SHELL-002-D and FUNC-SHELL-002-F require source identification in errors. |
| `Aclida.CLI.Help.Builder` (.adb) | Emit an `Annot_Env` annotation for both options and positional arguments when an environment mapping exists; `Aclida.CLI.Help.Renderer` renders `[env: NAME]` and respects sensitivity flags. | FUNC-SHELL-002-E and FUNC-SHELL-002-G. |
| `Aclida.CLI.Completion` (.adb) | Suppress sensitive values in completion expansion. | FUNC-SHELL-002-G. |
| `Aclida.Logging` (Existing) | Update log formatters to redact sensitive values sourced from environment variables. | FUNC-SHELL-002-G. |

No changes to `Aclida.CLI.Parsing.Lexer` or `Aclida.CLI.Parsing.Tokens`. The
parser's value-binding logic is updated, but its core AST construction and
SPARK-Gold properties are preserved by delegating resolution to the new
Layer-4 helper.

## 3. Type Design

### 3.1 Argument extensions (`Aclida.CLI.Arguments`)

Three fields are added to the private record of `Abstract_Argument` to support
environment mapping, along with an explicit opt-in for empty-string handling:

```text
record Abstract_Argument
   ...
   Env_Name        : String_Type := Empty_String;  -- explicit or derived
   Env_Is_Explicit : Boolean     := False;         -- true if set via Set_Env_Name
   Sensitive       : Boolean     := False;         -- FUNC-SHELL-002-G
   Allow_Empty_Env : Boolean     := False;         -- FUNC-SHELL-002-F
end record;
```

The `Env_Is_Explicit` discriminator ensures that automatic prefix derivation is
only applied when no explicit name was provided (FUNC-SHELL-002-B).
`Allow_Empty_Env` defines the mechanism for empty-string acceptance: by default,
an empty environment variable is treated as unset; when `True`, it is accepted
as a valid empty value for the argument.

### 3.2 Environment package (`Aclida.CLI.Environment`)

A new leaf package, parent `Aclida.CLI`, declares:

* `type Env_Source is (Unset, Empty, Present)` — the three POSIX-distinct
  states used by FUNC-SHELL-002-F.
* `type Env_Reading is record Source : Env_Source; Value : String_Type; end record;`
  — the wrapped result of a single lookup.
* `function Derive_Env_Name (Long_Name : String_Type; Prefix : String_Type) return String_Type` —
  applies the FUNC-SHELL-002-B normalisation: upper-case, replace `-` with `_`,
  prepend `Prefix & "_"`.
* `function Read (Name : String_Type) return Env_Reading` — uses
  `String_Types.Env_Exists (Name)` plus `String_Types.Get_Env (Name)` so the
  environment boundary stays on the public `anystrings` API and all names /
  values remain `String_Type`.
* `function Decode_Multi_Value (Raw : String_Type; Delimiter : Character_Type) return String_List` —
  Implements multi-value decoding per FUNC-SHELL-002-H:
    * Single raw string source from environment.
    * Delimiter-based decoding using FUNC-PARSE-015 semantics.
    * Preserves order of appearance.
    * **Forbids** shell-style whitespace splitting.
    * **Forbids** interpreting `++` (append mode) inside environment contents.
    * **Forbids** silent truncation, padding, merging, or discarding.

### 3.3 Root command extension (`Aclida.CLI.Commands.Root_Command`)

A single new field stores the prefix:

```text
Env_Prefix : String_Type := Empty_String;  -- empty = automatic naming disabled
```

### 3.4 Value-source precedence model

To make the precedence rules of FUNC-SHELL-002-C explicit and future-proof,
introduce a `Value_Source` enumeration:

```text
type Value_Source is (CLI, Environment, Configuration_File, Default, Unset);
```

Each argument records its current value's source. The parser resolves values
in the order: CLI → Environment → (Configuration_File: skipped) → Default.
Environment resolution happens during the parser's binding phase, ensuring
identical validation for all input channels.

## 4. Interface Design

### 4.1 Builder/factory extensions

`New_Argument`, `New_Option`, and `New_Flag` gain parameters for environment
mapping:

```text
function New_Option
  (Long_Name           : String_Type := Empty_String;
   ...                                              -- existing parameters
   Env_Name            : String_Type := Empty_String;     -- NEW
   Sensitive           : Boolean     := False;            -- NEW
   Allow_Empty_Env     : Boolean     := False;            -- NEW
   ...
```

### 4.2 Resolution flow (During Parsing)

Environment resolution is integrated into the parser's value assignment logic.
When the parser identifies that an argument has not been provided via CLI tokens:

1.  **Identity Resolution**: Compute `Effective_Name` via `Resolve_Effective_Name`.
2.  **Environment Lookup**: Call `Aclida.CLI.Environment.Read(Effective_Name)`.
3.  **Empty String Mechanism**: 
    * If `Source = Empty` and `Allow_Empty_Env = False`, treat as `Unset`.
    * If `Source = Empty` and `Allow_Empty_Env = True`, proceed with empty string.
4.  **Multi-Value Decoding**:
    * For any option or argument whose arity accepts multiple values, treat the
      environment variable as a single raw string source and use
      `Decode_Multi_Value` with the configured delimiter.
    * Apply each resulting logical value to the same parsing, arity, and
      validation pipeline used for CLI-supplied values, preserving source
      order.
    * Do not apply shell-style whitespace splitting and do not interpret `++`
      or any other CLI-only separator semantics inside environment contents.
5.  **Precedence Enforcement**: If an environment value is found and valid, mark
    `Arg.Source := Environment` and skip subsequent sources (config/default).
6.  **Error Handling**: If environment parsing fails, emit `Invalid_Env_Value`
    identifying the variable name.

Aclida does not call `Ada.Environment_Variables` directly in this flow. All
environment reads go through `String_Types` (`Get_Env`, `Env_Exists`), which is
the public `anystrings` facade used elsewhere for string operations.

### 4.3 Required-option satisfaction (FUNC-SHELL-002-F)

A required argument is satisfied if `Arg.Source` is `CLI` or `Environment`. If
unsatisfied, the error message includes the environment variable name as a hint.

### 4.4 Help rendering (FUNC-SHELL-002-E)

`Aclida.CLI.Help.Builder` emits an `Annot_Env` annotation for **both options
and positional arguments** when an environment mapping exists, and
`Aclida.CLI.Help.Renderer` renders it as `  [env: NAME]`.
For sensitive arguments, the name is shown but the value is never accessed or
displayed.

### 4.5 Sensitive-value handling (FUNC-SHELL-002-G)

1.  **Errors & Diagnostics**: `Aclida.CLI.Errors` and any diagnostic output
    redact values of sensitive arguments.
2.  **Logs**: Log entries covering argument assignment must redact values
    sourced from sensitive environment variables.
3.  **Completion**: Completion scripts must not include runtime values of
    sensitive environment variables.
4.  **Help**: Handled by §4.4.

## 5. SPARK Strategy

*   `Aclida.CLI.Environment` — `SPARK_Mode => Off` because environment access
    goes through `String_Types` env operations, whose public contract in
    `anystrings` is explicitly `SPARK_Mode (Off)` around environment handling.
*   `Aclida.CLI.Parsing.Parser` — Remains `SPARK_Mode => On` (Gold target). The
    parser calls `Aclida.CLI.Environment` as a "trusted provider" of values. This
    preserves existing proofs by treating environment resolution as a value
    supply analogous to the lexer's token supply.
*   `Aclida.CLI.Arguments` — Simple record extensions; no proof impact.


Postconditions worth adding (Silver level):

* `Resolve_Effective_Name` returns `Empty_String` iff the argument has no
  explicit env name and (the prefix is empty or the argument has no long
  name).
* `Derive_Env_Name` length equals `Prefix'Length + 1 + Long_Name'Length` when
  both are non-empty.

## 6. Dependencies

| Dependency | Source | Purpose |
|------------|--------|---------|
| `String_Types` (`anystrings`) | Existing crate | All env names and values stay in `String_Type`; Aclida uses the public env API (`Get_Env`, `Env_Exists`) instead of direct stdlib calls. |
| `Aclida.Results` | `libs/common` | Returning errors from env parsing/validation. |
| `Aclida.CLI.Arity` | Existing | Driving multi-value decoding under FUNC-SHELL-002-H. |
| FUNC-PARSE-015 implementation | Existing in `Aclida.CLI.Parsing.Parser` | Splitting env values on the configured delimiter. The split helper SHOULD be extracted into a thin reusable function so both CLI parsing and env resolution call the same routine — see §8 risk. |

No new Alire dependencies. No changes to `aclida_cli.gpr`. The design assumes
Aclida continues to depend on `anystrings` and uses its public `String_Types`
facade rather than reaching down to backend-specific env encodings.

## 7. Error Handling

All env-related errors flow through `Aclida.Results` with the existing
`CLI_Error` enumeration extended (or specialised via the existing
`Suggestion`/`Location` fields). Two new error kinds:

* `Invalid_Env_Value` — parsing or validation failure of an env-sourced
  value. Message template:
  `Invalid value for option '--<long>': environment variable <NAME>=<value-or-redacted> is not a <type-description>`.
  For sensitive arguments the value is replaced with `<redacted>`.
* `Missing_Required_With_Env_Hint` — required argument unsatisfied after CLI
  and environment resolution/validation; message
  template includes `(or set environment variable <NAME>)` when an effective
  env name exists.

The framework MUST NOT raise an exception for env-sourced failures and MUST
NOT silently discard a malformed value. Errors, diagnostic output, and log
entries produced by the framework MUST identify the environment variable as
the value source when relevant, while applying sensitive-value redaction from
§4.5. Empty-string handling follows FUNC-SHELL-002-F: by default empty ==
unset; per-argument opt-in ("explicitly accepts empty") uses the
`Allow_Empty_Env` flag defined in §3.1 and exposed in §4.1. This flag is
evaluated during parse-time binding before required-option checks are applied.

## 8. Risks and Open Questions

1.  **Reuse of FUNC-PARSE-015 splitter**: Environment decoding must use the
    same logic as CLI parsing.
    *Mitigation*: The parser's internal split logic is exposed via
    `Aclida.CLI.Environment.Decode_Multi_Value` so both call the same routine.

2.  **`Value_Source` location**:
    *Resolution*: A new package `Aclida.CLI.Value_Source` is created to house
    the enumeration, ensuring it is accessible to both the parser and future
    configuration file resolvers.

3.  **Subcommand env scoping**: Click and Cobra accumulate prefixes per
    subcommand level.
    *Resolution*: This slice implements only root-level prefixes per
    FUNC-SHELL-002-B. Subcommand accumulation is deferred.

4.  **POSIX env name validity**:
    *Resolution*: ASCII letters, digits, and `_`, not starting with a digit.
    Enforced by preconditions on `Set_Env_Prefix` and `Set_Env_Name`.

## 9. Framework Survey

### Click (Python) — `src/click/core.py`
*   **`resolve_envvar_value`** lives on `Parameter` and is called inside
    `consume_value`. Aclida adopts this "during-parsing" resolution timing,
    ensuring environment values are treated as first-class input tokens.

### optparse-applicative (Haskell)
*   No first-class env support; users compose `<|>` with a custom reader.
    Confirms env support is a feature that should sit cleanly beside the
    parser's value assignment logic, exactly where Aclida integrates it.

### Cross-framework takeaways adopted
*   **During-parsing resolution**: From Click; ensures identical validation
    and arity checks for all input sources.
*   **Single value source recorded per argument**: From viper's precedence
    model. Aclida implements it as the `Value_Source` enum.
*   **Env value never appears in errors/logs when sensitive**: From Clap's
    safety-first approach.
