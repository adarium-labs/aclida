# Polymorphic Argument Type Hierarchy

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-01-07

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

```
Abstract_Argument (abstract tagged)
├── Argument (positional arguments with string storage)
│   └── Option (named options with short/long names)
└── Flag (boolean flags with negation support)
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

## Argument_Access Usage

```ada
type Argument_Access is access all Abstract_Argument'Class;

--  Store mixed parameters uniformly
Args : array (1 .. 10) of Argument_Access;
Args (1) := String_Args.Create_Argument ("file", "Input file");
Args (2) := String_Args.Create_Option ("output", 'o', "Output file");       --  Both short and long
Args (3) := New_Flag ("verbose", 'v', "Enable verbose output"); --  Both short and long
Args (4) := New_Flag (Short_Name => 'S', Description => "Special mode"); --  Short-only
Args (5) := String_Args.Create_Option ("config-file", Description => "Config path");    --  Long-only

--  Generate help polymorphically
for Arg of Args loop
   Put_Line (Format_Argument (Arg));  --  Dispatches to correct formatter
end loop;
```

## Links

* Related to: FUNC-PARSE-016, FUNC-VAL-008, FUNC-HELP-005, FUNC-HELP-006
* Implemented in: `Aclida.CLI.Arguments`
* Depends on: ADR-0009 (Generic Type System for typed options)
