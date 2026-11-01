# Vaton Library Integration for Numeric Conversion

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-24
* Amended by: ADR-0021 (integration path: radix_literals front-end in front of Vaton)

## Context and Problem Statement

CLI arguments frequently include numeric values that must be converted from strings to integers, floats, or fixed-point types. These conversions can fail (invalid input) or overflow (value out of range). How should Aclida handle string-to-number conversion while maintaining AoRTE (Absence of Run-Time Errors) guarantees (ADR-0003)?

## Decision Drivers

* ADR-0003 sets absence of run-time errors (AoRTE, SPARK Silver) as the blanket target of `libs/cli`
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

Chosen option: "Use Vaton library for formally verified conversion", because it provides SPARK-proven string-to-number conversion that guarantees AoRTE, aligning with the verification target of ADR-0003 and eliminating a major source of potential runtime errors.

### Positive Consequences

* Provably correct numeric conversion (SPARK verified)
* No runtime exceptions from number parsing
* Clear error reporting (result type indicates success/failure)
* Supports integers with formal correctness proofs
* Aligns with the ADR-0003 verification target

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

## Superseded in part (2026-11-01)

The call path described under *Integration Details* (`Parse_String`, then a
dispatch on `Vaton.Number_Kind`) no longer exists. `Aclida.Conversion` reads
every numeral through `Radix_Literals.Parse_Exact`, which returns the exact
value `Significand * Radix ** Scale` without building a `Vaton.Number`, and
converts that value with its own bounded `Big_Integer` arithmetic: integers by
an exact range test, `Float` and `Long_Float` by a correctly rounded division
(ties to even), fixed-point types by division by `Small` (ties away from
zero). Vaton rounded a numeral through the platform's `Long_Long_Float` and
raised on some exponents, which broke AoRTE and made the results platform
dependent (80-bit x87 versus binary64). `aclida-conversion.adb` no longer
`with`s `Vaton`; `libs/common` does not depend on it directly, it comes in
through `radix_literals`. The decision to use Vaton for digit-run construction
still holds inside `radix_literals` (ADR-0021); the rest of this record is kept
as written, as history.

## Integration Details

Vaton provides:
- `Vaton.Number`, a discriminated value whose `Kind` (`Vaton.Number_Kind`)
  names the smallest standard type that holds the parsed value, or `NaN`
- SPARK-proven construction of that value from decimal digit runs

Since ADR-0021, Aclida reaches Vaton through the `radix_literals` front-end.
The call path, all in `Aclida.Conversion` (`libs/common/src/aclida-conversion.adb`):

1. `Parse_String` takes the UTF-8 byte view of the caller's `String_Type`
   (`As_UTF_8`) and calls `Radix_Literals.Parse` on it.
2. `Radix_Literals.Parse` handles sign, radix prefixes and Ada based literals,
   and builds the value with Vaton. On `Radix_Literals.Ok` its result carries
   a `Vaton.Number`; any other status is folded into `(Kind => Vaton.NaN)`.
3. The public conversions (`To_Integer`, `To_Long_Float`, the generic
   `Signed_Conversion`, `Modular_Conversion`, `Fixed_Point_Conversion`, …)
   dispatch on `Vaton.Number_Kind` and return an `Aclida.Results` result
   (ADR-0010).

The numeric constrained types of `libs/cli` (`Integers`, `Floats`,
`Fixed_Point`, `Modular`) convert through these `Aclida.Conversion` generics.
`aclida-conversion.adb` is the only unit that `with`s `Vaton`.

## Links

* [Vaton on GitHub](https://github.com/mhatzl/vaton)
* Related to: FUNC-VAL-001, FUNC-VAL-006, FUNC-VAL-007
* Depends on: ADR-0003 (SPARK Gold Target)
* Complemented by: ADR-0010 (Functional Result Types)
