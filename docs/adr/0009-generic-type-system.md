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

Chosen option: "Generic packages per type family", generalizing the Constrained.Integers pattern to Floats, Fixed_Point, Enumerations, and Modular types. This provides type-safe, SPARK-verifiable handling for each type category while allowing user extension.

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

### Constrained_Integers
- Generic over base integer type and range
- Parses string to integer with bounds checking
- SPARK-proven overflow prevention
- Example: `type Port is new Integer range 1 .. 65535;`

### Constrained_Floats
- Generic over base float type and range
- Handles decimal and scientific notation
- Precision constraints
- Example: `type Probability is digits 6 range 0.0 .. 1.0;`

### Constrained_Fixed_Point
- Generic over fixed-point type
- Delta and range constraints
- Example: `type Currency is delta 0.01 digits 10;`

### Constrained_Enumerations
- Generic over enumeration type
- String-to-enum conversion (case-insensitive option)
- Help text generation from enumeration values
- Example: `type Log_Level is (Debug, Info, Warn, Error);`

### Constrained_Modular
- Generic over modular type
- Hexadecimal and octal input support
- Example: `type Byte is mod 256;`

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
