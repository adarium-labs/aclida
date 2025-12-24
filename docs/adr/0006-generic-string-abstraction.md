# Generic String Abstraction for User-Chosen String Types

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-24

## Context and Problem Statement

Aclida needs to handle string data throughout the CLI parsing process. Ada has multiple string representations: Standard.String (Latin-1), Ada.Strings.Unbounded, UTF-8 encoded strings, VSS (Virtual String Subsystem), and UXStrings. How should we design the string handling to be both flexible and SPARK-compatible?

## Decision Drivers

* SPARK compatibility requires predictable, provable string operations
* Users may have different string requirements (UTF-8, Unicode, domain-specific)
* Standard.String is limited to Latin-1 but is simple and SPARK-compatible
* Future support for VSS/UXStrings should not require framework redesign
* Related requirements: FUNC-VAL-001 (type-based validation), FUNC-VAL-006 (value validation)

## Considered Options

* Hardcode Standard.String throughout
* Use Ada.Strings.Unbounded everywhere
* Generic signature package (Generic_Strings pattern)
* Abstract tagged type hierarchy

## Decision Outcome

Chosen option: "Generic signature package (Generic_Strings pattern)", because it allows users to instantiate Aclida with their preferred string type while keeping the core framework SPARK-compatible with Standard.String UTF-8 as the default.

### Positive Consequences

* Users can plug in VSS, UXStrings, or custom string types
* Core framework remains SPARK-verifiable with Standard.String
* No runtime overhead for users who use the default
* Clear abstraction boundary for string operations
* Supports future Unicode/UTF-8 enhancements without breaking changes

### Negative Consequences

* Additional complexity in generic instantiation
* Users must understand the generic package pattern
* String conversion may be needed at boundaries
* Documentation must explain instantiation clearly

## Pros and Cons of the Options

### Hardcode Standard.String

* Good, because simple and SPARK-compatible
* Good, because no generic instantiation needed
* Bad, because limited to Latin-1 (no UTF-8 support)
* Bad, because cannot support Unicode-aware applications

### Use Ada.Strings.Unbounded

* Good, because flexible length handling
* Good, because familiar to Ada developers
* Bad, because not SPARK-compatible
* Bad, because heap allocation overhead

### Generic Signature Package

* Good, because maximum flexibility
* Good, because SPARK-compatible when instantiated with Standard.String
* Good, because users choose appropriate string type
* Bad, because requires generic instantiation

### Abstract Tagged Type Hierarchy

* Good, because object-oriented extensibility
* Bad, because dispatching is less SPARK-friendly
* Bad, because runtime overhead
* Bad, because more complex implementation

## Implementation Notes

The Generic_Strings signature package will define:
- String type
- Character type
- Basic operations (Length, Element, Slice)
- Comparison operations
- Conversion functions

Default instantiation will use Standard.String with UTF-8 encoding assumption.

## Links

* Related to: FUNC-VAL-001, FUNC-VAL-006, FUNC-PARSE-002
* Enables: Future VSS/UXStrings integration
