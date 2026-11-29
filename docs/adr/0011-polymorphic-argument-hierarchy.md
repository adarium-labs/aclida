# Polymorphic Argument Type Hierarchy

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-01-07; amended 2026-10-06 (Environment_Variable, not-null Argument_Access); amended 2026-11-29 (ADR-0044)
* Amended by: ADR-0044 (§ Argument_Access Usage: storage of the argument objects and of their values)

## Context and Problem Statement

CLI frameworks must handle different kinds of command-line parameters: positional arguments, named options with values, and boolean flags. Each has distinct behavior for parsing, validation, and help generation. How should Aclida model these different parameter types while enabling uniform handling in command definitions?

## Decision Drivers

* Commands need to store mixed collections of arguments, options, and flags
* Help generation must work uniformly across all parameter types
* Parsing logic differs for each type (positional vs named, value vs boolean)
* Type-safe access to values is needed in command handlers
* Related requirements: FUNC-PARSE-016, FUNC-VAL-008, FUNC-HELP-005

## Considered Options

* Separate unrelated types with manual dispatching
* Single unified type with variant discriminant
* Polymorphic tagged type hierarchy with class-wide access
* Generic package per parameter kind

## Decision Outcome

Chosen option: "Polymorphic tagged type hierarchy with class-wide access", because it enables uniform storage via Argument_Access while preserving type-specific behavior through dispatching operations.

### Positive Consequences

* Uniform storage in command definitions via Argument_Access
* Help generation works polymorphically on any argument type
* Type-specific parsing and validation via dispatching
* Clear inheritance hierarchy documents relationships
* Extensible for future parameter types

### Negative Consequences

* Tagged types have some SPARK limitations
* Class-wide access requires care with memory management
* Dispatching adds minor runtime overhead
* More complex than simple record types

## Type Hierarchy

```mermaid
classDiagram
    class Abstract_Argument {
        <<abstract tagged>>
    }
    class Argument
    class Option
    class Flag
    class Environment_Variable {
        <<abstract>>
    }
    note for Argument "positional arguments with string storage"
    note for Option "named options with short/long names"
    note for Flag "boolean flags with negation support"
    note for Environment_Variable "standalone environment entity, no CLI name"
    Abstract_Argument <|-- Argument
    Argument <|-- Option
    Abstract_Argument <|-- Flag
    Abstract_Argument <|-- Environment_Variable
```

### Abstract_Argument

Base type providing common operations:
- `Get_Name`, `Get_Description`, `Get_Arity`
- `Is_Required`, `Is_Variadic`, `Is_Deprecated`
- `Get_Category`, `Get_Group_ID`
- Abstract: `Is_Set`, `Add_Value_From_String`, `Reset`, `Validate`

### Argument

Concrete type for positional arguments:
- String value storage via Vector
- Supports variadic arguments (multiple values)
- Value access via `Get_Value`, `Get_Values`

### Option

Extends Argument with named option support:
- Short name (single character, e.g., `-o`) — optional
- Long name (string, e.g., `--output`) — optional
- At least one of short or long name must be provided (enforced by precondition)
- Supports short-only (`-o`), long-only (`--output`), or both (`-o`/`--output`)
- Inherits value storage from Argument

### Flag

Boolean flags with special features:
- Short name and/or long name (same flexibility as Option)
- Default value support
- Negation support (`--no-verbose`) — only for flags with a long name
- Occurrence counting for repeated flags (`-vvv`)
- No value storage (boolean state only)

### Environment_Variable

Abstract type for a standalone environment entity (FUNC-ENV-002), declared as
`type Environment_Variable is abstract new Abstract_Argument with private` in
`libs/cli/src/aclida-cli-arguments.ads`:
- Its distinct tag lets the binding phase and the help builder dispatch on
  `Environment_Variable'Class`
- `Get_Name` returns the environment variable name; it has no short or long
  name and is never matched against command-line tokens
- Adds no fields; the metadata is inherited from `Abstract_Argument`
- Concrete per-family types live in the `Aclida.CLI.Types.Constrained.*`
  packages (`Integer_Environment_Variable`, `String_Environment_Variable`, …)
- Registered with `Add_Environment_Variable` (see ADR-0032)

## Argument_Access Usage

```ada
--  Nullable form, only for sites that need a "no handle yet" sentinel
type Nullable_Argument_Access is access all Abstract_Argument'Class;

--  Default form: every factory returns it, captured handles use it
subtype Argument_Access is not null Nullable_Argument_Access;

--  Store mixed parameters uniformly (a not-null element must be initialized)
Args : constant array (1 .. 5) of Argument_Access :=
  [String_Args.Create_Argument ("file", "Input file"),
   String_Args.Create_Option ("output", 'o', "Output file"),                 --  Both short and long
   New_Flag ("verbose", 'v', "Enable verbose output"),                       --  Both short and long
   New_Flag (Short_Name => 'S', Description => "Special mode"),             --  Short-only
   String_Args.Create_Option ("config-file", Description => "Config path")]; --  Long-only

--  Generate help polymorphically
for Arg of Args loop
   Put_Line (Format_Argument (Arg));  --  Dispatches to correct formatter
end loop;
```

> **Historical note (2026-10-09, Track 2 A22):** the snippet above documents the
type's polymorphic-dispatch intent. `Format_Argument` itself was deleted by
W2-RL (A20): help is now produced by `Aclida.CLI.Help.Builder` into an opaque
owning `Help_Document` handle and rendered by `Aclida.CLI.Help.Renderer`.

## Amended 2026-11-29 (ADR-0044): storage of the argument objects

The type hierarchy (`Abstract_Argument`, `Argument`, `Option`, `Flag`, `Environment_Variable`) and its dispatching
behaviour are unchanged. Their storage changes (KI-051, [ADR-0044](0044-root-ownership-argument-arena-opaque-handles.md)
§ 3):

* The argument objects live in the root's **arena**: a heap table of owning slots, freed by `Destroy`. No factory
  returns an `Argument_Access` to the application any more; declaration goes through the root (`Add_Flag`,
  `Add_Option`, `Add_Argument`, with a specification value or in place) and delivers an opaque handle.
* Each slot holds a definite descriptor (family and bounds) and the **parsed value** in the family's representation.
  The typed extensions keep the declaration data (constraints, defaults, help text) and the dispatching operations;
  they no longer hold the parsed values, because a downcast to an instance's extension cannot be proved from a
  descriptor (study § 3.2).
* The § Argument_Access Usage snippet is the legacy form; it stays valid for legacy roots until K8, which removes
  `Argument_Access` from the public API.

## Links

* Related to: FUNC-PARSE-016, FUNC-VAL-008, FUNC-HELP-005, FUNC-HELP-006
* Implemented in: `Aclida.CLI.Arguments`
* Depends on: ADR-0009 (Generic Type System for typed options)
