# Functional Library for Result Types

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-24

## Context and Problem Statement

Aclida operations can fail: parsing may encounter invalid syntax, validation may reject values, type conversion may fail. Ada traditionally handles errors through exceptions, but exceptions are incompatible with SPARK's AoRTE (Absence of Run-Time Errors) requirement. How should Aclida handle and propagate errors while maintaining SPARK Gold compliance?

## Decision Drivers

* SPARK Gold target prohibits unhandled exceptions (ADR-0003)
* Parsing and validation naturally produce success/failure outcomes
* Error information must be preserved and propagated
* Functional programming patterns (Result/Either types) are proven solutions
* Related requirements: FUNC-VAL-005 (error messages), FUNC-PARSE-007 (unknown parameter handling)

## Considered Options

* Ada exceptions with SPARK exclusions
* Boolean success flags with out parameters
* Discriminated record result types (custom implementation)
* Functional library with generic Result types

## Decision Outcome

Chosen option: "Functional library with generic Result types", implementing a success/failure pattern similar to Rust's Result or Haskell's Either. This provides type-safe error handling without exceptions, enabling full SPARK verification.

### Positive Consequences

* No exceptions in SPARK-verified code paths
* Type system enforces error handling (can't ignore failures)
* Rich error information preserved in failure case
* Composable operations (map, and_then, or_else patterns)
* Clear success/failure semantics at every API boundary

### Negative Consequences

* Different paradigm from traditional Ada error handling
* Requires pattern matching or accessor functions
* May feel verbose compared to exception handling
* Contributors must learn functional patterns

## Pros and Cons of the Options

### Ada Exceptions with SPARK Exclusions

* Good, because familiar to Ada developers
* Good, because standard language feature
* Bad, because breaks SPARK AoRTE requirement
* Bad, because requires marking exception-raising code as non-SPARK

### Boolean Success Flags

* Good, because simple pattern
* Good, because SPARK-compatible
* Bad, because error information lost
* Bad, because easy to forget to check flag
* Bad, because awkward out parameter patterns

### Discriminated Record Result Types

* Good, because SPARK-compatible
* Good, because type-safe
* Bad, because requires boilerplate per result type
* Bad, because no generic combinators

### Functional Library with Generic Result Types

* Good, because generic and reusable
* Good, because type-safe error handling
* Good, because composable with map/bind operations
* Good, because SPARK-compatible
* Good, because proven pattern from functional languages
* Bad, because learning curve for imperative developers

## Result Type Design

```ada
generic
   type Success_Type is private;
   type Error_Type is private;
package Aclida.Results is
   type Result (Is_Success : Boolean := False) is record
      case Is_Success is
         when True  => Value : Success_Type;
         when False => Error : Error_Type;
      end case;
   end record;

   function Ok (Value : Success_Type) return Result;
   function Err (Error : Error_Type) return Result;
   function Is_Ok (R : Result) return Boolean;
   function Is_Err (R : Result) return Boolean;
   function Unwrap (R : Result) return Success_Type
      with Pre => Is_Ok (R);
   function Unwrap_Err (R : Result) return Error_Type
      with Pre => Is_Err (R);
end Aclida.Results;
```

## Error Handling Philosophy

1. **Explicit over implicit**: Errors are values, not control flow
2. **Composable**: Results can be chained with map/and_then
3. **Informative**: Error types carry context (position, expected vs actual)
4. **SPARK-first**: No exceptions in verified code paths
5. **User-friendly**: Final error display is human-readable

## Integration Points

- Lexer returns `Result<Token_Stream, Lexer_Error>`
- Parser returns `Result<Parse_Tree, Parser_Error>`
- Validators return `Result<Validated_Value, Validation_Error>`
- Type converters return `Result<Target_Type, Conversion_Error>`

## Links

* Inspired by: Rust's Result type, Haskell's Either type
* Related to: FUNC-VAL-005, FUNC-PARSE-007
* Depends on: ADR-0003 (SPARK Gold Target)
* Complemented by: ADR-0008 (Vaton uses similar result pattern)
