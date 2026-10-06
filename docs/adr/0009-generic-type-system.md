# Generic Type System for Constrained Value Types

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-24

## Context and Problem Statement

Aclida must support various Ada types for option and argument values: integers, floats, fixed-point, enumerations, and modular types. Each type has different constraints and validation needs. How should we structure the type system to support all these types while maintaining SPARK compatibility and allowing user-defined custom types?

## Decision Drivers

* Ada's type system is rich with constrained types, ranges, and predicates
* SPARK verification requires knowing type constraints at compile time
* The Constrained.Integers pattern from existing Ada libraries provides a template
* Users need to define custom validated types for their domains
* Related requirements: FUNC-VAL-001 (type-based validation), FUNC-VAL-002 (custom validators), FUNC-PARSE-002 (positional arguments with type validation)

## Considered Options

* String-only with runtime validation functions
* Generic packages per type family (integers, floats, etc.)
* Unified generic type system with constraints
* Tagged type hierarchy with validation interface

## Decision Outcome

Chosen option: "Generic packages per type family", generalizing the Constrained.Integers pattern to Floats, Fixed_Point, Enumerations, and Modular types; the Booleans and Strings families follow the same layout (see Type Family Packages). This provides type-safe, SPARK-verifiable handling for each type category while allowing user extension.

### Positive Consequences

* Compile-time type safety for each type family
* SPARK proofs can leverage type constraints
* Clear pattern for users to follow when adding custom types
* Separation of concerns between type families
* Range and constraint checking built into the type system

### Negative Consequences

* Multiple generic packages to instantiate
* Users must understand Ada's generic system
* More complex than simple string validation
* May need type family conversion utilities

## Pros and Cons of the Options

### String-Only with Runtime Validation

* Good, because simple implementation
* Good, because flexible
* Bad, because no compile-time type safety
* Bad, because all errors at runtime
* Bad, because poor SPARK verification

### Generic Packages per Type Family

* Good, because leverages Ada's type system
* Good, because SPARK-compatible
* Good, because compile-time constraint checking
* Good, because follows proven Constrained.Integers pattern
* Bad, because multiple packages to maintain

### Unified Generic Type System

* Good, because single abstraction
* Good, because consistent API
* Bad, because overly complex generic signatures
* Bad, because hard to specialize per type family

### Tagged Type Hierarchy

* Good, because object-oriented extensibility
* Good, because runtime polymorphism
* Bad, because dispatching less SPARK-friendly
* Bad, because runtime overhead

## Type Family Packages

The families are child packages of `Aclida.CLI.Types.Constrained`
(`libs/cli/src/aclida-cli-types-constrained-*.ads`). Each numeric and
enumeration family is generic over one formal `T` and provides derived
argument and option types, typed value storage, and type-level and
instance-level validators. The numeric families convert text through
`Aclida.Conversion` (ADR-0008, ADR-0021), so decimal, `0x`/`0o`/`0b` and Ada
based literals are accepted.

### Aclida.CLI.Types.Constrained.Integers
- Generic formal: `type T is range <>`
- Validates parsed values against the range of `T`
- Example: `type Port is range 1 .. 65_535;`

### Aclida.CLI.Types.Constrained.Floats
- Generic formal: `type T is digits <>`
- Handles decimal and scientific notation
- Example: `type Probability is digits 6 range 0.0 .. 1.0;`

### Aclida.CLI.Types.Constrained.Fixed_Point
- Generic formal: `type T is delta <>` (ordinary fixed point; a decimal
  fixed-point type does not match this formal)
- Delta and range constraints
- Example: `type Currency is delta 0.01 range 0.00 .. 999_999.99;`

### Aclida.CLI.Types.Constrained.Enumerations
- Generic formal: `type T is (<>)`
- Case-insensitive string-to-enum conversion, with aliases
- Help text generation from enumeration values
- Example: `type Log_Level is (Debug, Info, Warn, Error);`

### Aclida.CLI.Types.Constrained.Modular
- Generic formal: `type T is mod <>`
- Validates parsed values against the modulus of `T`
- Example: `type Byte is mod 256;`

### Aclida.CLI.Types.Constrained.Booleans
- Not generic: instantiates `Enumerations` with `Standard.Boolean`
- Boolean environment variables, in value-parsing mode (`true`/`false` plus
  numeric, yes/no and on/off alias groups) or presence mode
  (`FORCE_COLOR`/`NO_COLOR` style)

### Aclida.CLI.Types.Constrained.Strings
- Generic with an empty formal list, for consistency with the other families
- `String_Type` arguments, options and environment variables with built-in
  constraints (length, character policy, allowed and forbidden values,
  prefix, suffix, substring), a constraint builder and relationship helpers

## User Custom Types

Users can define custom constrained types by:
1. Defining the Ada type with appropriate constraints
2. Instantiating the matching generic package
3. Optionally providing custom validation predicates

## Links

* Inspired by: Constrained.Integers pattern
* Related to: FUNC-VAL-001, FUNC-VAL-002, FUNC-VAL-006, FUNC-PARSE-002
* Depends on: ADR-0008 (Vaton for numeric conversion)
* Complemented by: ADR-0006 (Generic String Abstraction)
