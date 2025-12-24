# Separate Lexer and Parser Architecture

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-24

## Context and Problem Statement

CLI argument parsing involves two conceptually distinct phases: breaking the input into tokens (lexing) and interpreting those tokens according to grammar rules (parsing). Should Aclida combine these phases or separate them into distinct components?

## Decision Drivers

* SPARK verification benefits from small, focused units with clear contracts
* Separation of concerns improves testability and maintainability
* Clap (Rust) successfully uses clap_lex as a separate lexer crate
* optparse-applicative (Haskell) uses parser-as-data for static analysis
* Related requirements: FUNC-PARSE-001 (POSIX/GNU syntax), FUNC-PARSE-006 (ambiguity resolution)

## Considered Options

* Combined lexer-parser (single pass)
* Separate lexer and parser (two-phase)
* Parser combinator approach (implicit lexing)

## Decision Outcome

Chosen option: "Separate lexer and parser (two-phase)", because it enables focused SPARK verification for each component, improves maintainability, and follows proven patterns from Clap's clap_lex and optparse-applicative's architecture.

### Positive Consequences

* Lexer has simple, provable contracts (tokenization)
* Parser can assume valid tokens (reduced proof burden)
* Easier to test each component in isolation
* Lexer can be reused for different parsing strategies
* Clear error attribution (lexer vs parser errors)

### Negative Consequences

* Two components to maintain instead of one
* Token stream intermediate representation
* Potential minor performance overhead from two passes
* Must define clean token interface

## Pros and Cons of the Options

### Combined Lexer-Parser

* Good, because single component to verify
* Good, because no intermediate representation
* Good, because potentially faster (single pass)
* Bad, because complex state machine
* Bad, because harder to prove correctness
* Bad, because errors harder to localize

### Separate Lexer and Parser

* Good, because focused verification targets
* Good, because proven pattern (Clap, optparse-applicative)
* Good, because better error messages
* Good, because reusable lexer component
* Bad, because two-phase processing
* Bad, because token interface design needed

### Parser Combinator Approach

* Good, because composable and expressive
* Good, because works well with applicative pattern
* Bad, because lexing is implicit and harder to verify
* Bad, because less control over tokenization

## Architecture Details

### Lexer Responsibilities
- Tokenize command-line arguments
- Recognize: short options (-f), long options (--flag), option-value pairs (--key=value), positional arguments
- Handle: combined short flags (-abc), -- delimiter, quoted strings
- Produce: Token stream with source location

### Parser Responsibilities
- Consume token stream
- Match tokens against command/option definitions
- Handle: subcommand routing, option inheritance, conflict detection
- Produce: Structured parse result or error

### SPARK Verification Targets
- Lexer: Token stream completeness, no input loss
- Parser: All tokens consumed or reported, valid parse tree structure

## Links

* Inspired by: [clap_lex](https://docs.rs/clap_lex/) (Rust)
* Inspired by: [optparse-applicative](https://hackage.haskell.org/package/optparse-applicative) (Haskell)
* Related to: FUNC-PARSE-001, FUNC-PARSE-006, FUNC-PARSE-007
* Depends on: ADR-0002 (Applicative Pattern)
