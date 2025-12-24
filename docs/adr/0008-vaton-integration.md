# Vaton Library Integration for Numeric Conversion

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-24

## Context and Problem Statement

CLI arguments frequently include numeric values that must be converted from strings to integers, floats, or fixed-point types. These conversions can fail (invalid input) or overflow (value out of range). How should Aclida handle string-to-number conversion while maintaining SPARK Gold AoRTE (Absence of Run-Time Errors) guarantees?

## Decision Drivers

* SPARK Gold level requires absence of run-time errors (ADR-0003)
* String-to-number conversion is a common source of runtime errors
* Ada's standard Image/Value attributes can raise Constraint_Error
* Need provably correct conversion for safety-critical applications
* Related requirements: FUNC-VAL-001 (type-based validation), FUNC-VAL-006 (value validation)

## Considered Options

* Use Ada.Text_IO.Get procedures with exception handling
* Use Ada's Value attribute with exception handling
* Use Vaton library for formally verified conversion
* Implement custom conversion routines

## Decision Outcome

Chosen option: "Use Vaton library for formally verified conversion", because it provides SPARK-proven string-to-number conversion that guarantees AoRTE, aligning with our SPARK Gold target and eliminating a major source of potential runtime errors.

### Positive Consequences

* Provably correct numeric conversion (SPARK verified)
* No runtime exceptions from number parsing
* Clear error reporting (result type indicates success/failure)
* Supports integers with formal correctness proofs
* Aligns with SPARK Gold verification target

### Negative Consequences

* External dependency on Vaton library
* Must track Vaton version compatibility
* May need extensions for floating-point (if not covered)
* Additional learning curve for contributors

## Pros and Cons of the Options

### Ada.Text_IO.Get Procedures

* Good, because standard Ada library
* Good, because well-documented
* Bad, because raises exceptions on invalid input
* Bad, because not SPARK-compatible

### Ada's Value Attribute

* Good, because built into the language
* Good, because simple syntax
* Bad, because raises Constraint_Error on invalid input
* Bad, because not provable in SPARK

### Vaton Library

* Good, because SPARK-proven correctness
* Good, because designed for AoRTE
* Good, because returns result type (no exceptions)
* Good, because specifically designed for ASCII-to-number
* Bad, because external dependency

### Custom Conversion Routines

* Good, because full control over implementation
* Good, because can be SPARK-verified
* Bad, because duplicates existing work
* Bad, because significant development effort
* Bad, because risk of subtle bugs

## Integration Details

Vaton provides:
- `Scan_Integer`: SPARK-proven integer parsing
- Result types indicating success/failure with error information
- Formal proofs of absence of overflow and constraint errors

Aclida will:
- Use Vaton for all numeric option/argument conversion
- Wrap Vaton results in Aclida's error handling types
- Document Vaton as a required dependency

## Links

* [Vaton on GitHub](https://github.com/music-dude/vaton)
* Related to: FUNC-VAL-001, FUNC-VAL-006, FUNC-VAL-007
* Depends on: ADR-0003 (SPARK Gold Target)
* Complemented by: ADR-0010 (Functional Result Types)
