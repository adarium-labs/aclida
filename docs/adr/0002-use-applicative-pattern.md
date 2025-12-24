# Use Applicative Pattern for Parser Composition

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-03

## Context and Problem Statement

How should we design the parser composition mechanism in Aclida? We need a pattern that:
- Allows combining parsers for different arguments
- Supports static analysis of the parser structure (for help generation)
- Is compatible with SPARK formal verification
- Provides good developer ergonomics

## Decision Drivers

* SPARK compatibility requires no side effects in parser definition
* Need to generate help text from parser structure before execution
* Ada's type system should be leveraged for safety
* Inspiration from optparse-applicative (Haskell) which solves similar problems

## Considered Options

* Monadic parser (like Cobra/Commander.js)
* Applicative parser (like optparse-applicative)
* Builder pattern only

## Decision Outcome

Chosen option: "Applicative parser pattern", because:
- The parser can be statically analyzed without execution
- Help generation works by traversing the parser structure
- No side effects in parser definition (SPARK compatible)
- Combines well with Ada's generic packages

### Positive Consequences

* Parser structure known at compile time
* Help text can be generated without running the parser
* Easier to formally verify
* Clean separation between definition and execution

### Negative Consequences

* More complex implementation
* Less familiar pattern for most Ada developers
* Cannot have parser choices that depend on previous parsing results

## Pros and Cons of the Options

### Monadic Parser

* Good, because flexible and expressive
* Good, because familiar from other CLI frameworks
* Bad, because cannot inspect structure before execution
* Bad, because harder to verify formally

### Applicative Parser

* Good, because structure is statically known
* Good, because no side effects in definition
* Good, because ideal for help generation
* Bad, because less flexible than monadic

### Builder Pattern Only

* Good, because simple and familiar
* Good, because works well in Ada
* Bad, because doesn't address composition needs
* Bad, because can be combined with applicative

## Links

* [optparse-applicative](https://hackage.haskell.org/package/optparse-applicative) - Haskell CLI library
* Related to: FUNC-PARSE-001 (parsing requirements)
