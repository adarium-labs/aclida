# Design Philosophy

This document explains the guiding principles behind Aclida's design.

## Why Aclida Exists

Ada is used in domains where correctness matters: aerospace, defense, medical devices, and critical infrastructure. Yet until now, Ada lacked a modern CLI framework that:

1. Leverages Ada's type system for safety
2. Supports formal verification with SPARK
3. Provides a pleasant developer experience
4. Matches the features of frameworks in Go, Rust, and Python

Aclida fills this gap.

## Guiding Principles

### 1. Safety First

Ada's raison d'être is writing correct software. Aclida embraces this:

- **Strong typing**: Use Ada types (ranges, enums) for validation
- **Compile-time checks**: Catch errors before runtime
- **SPARK compatibility**: Enable formal proofs where needed
- **No undefined behavior**: All edge cases handled explicitly

### 2. Developer Experience Matters

Safety shouldn't mean suffering. Aclida aims for:

- **Fluent API**: Readable, chainable method calls
- **Smart defaults**: Works out of the box for common cases
- **Clear error messages**: Help users fix problems quickly
- **Complete documentation**: Examples for every feature

### 3. Progressive Complexity

Simple things should be simple. Complex things should be possible.

```ada
-- Simple: 3 lines for a basic CLI
App := Create ("hello")
   .Add_Argument (Named ("name"))
   .Handler (Greet'Access);

-- Complex: Full-featured app with validation, hooks, sub-commands
-- All the power when you need it
```

### 4. Separation of Concerns

The framework separates:

- **Definition** from **execution**
- **Parsing** from **validation**
- **Core logic** from **I/O**

This separation enables:
- Testing without side effects
- SPARK verification of parsing
- Customization at each layer

### 5. Minimal Dependencies

Aclida depends only on Ada's standard library for the core. This ensures:

- Portability across compilers
- Reduced supply chain risk
- Smaller binary sizes
- Embedded system compatibility

## Inspiration and Differentiation

### From Clap-rs (Rust)

We borrowed:
- Derive-style declarative definition
- Strong type validation
- Excellent error messages with suggestions

We adapted:
- Rust's macros become Ada's generics
- Ownership concepts don't apply in Ada

### From Cobra (Go)

We borrowed:
- Hierarchical command structure
- Persistent flags across sub-commands
- The "Triad" (flags > env > config > defaults)

We adapted:
- Go's interface{} becomes Ada's strong types
- Error handling uses Ada exceptions

### From optparse-applicative (Haskell)

We borrowed:
- Applicative pattern for parser composition
- Pure parsers that can be analyzed statically
- Separation of parser and runner

We adapted:
- Monads become simpler Ada constructs
- Lazy evaluation handled differently

### From Click/Typer (Python)

We borrowed:
- Decorator-style definition approach
- Type inference from function signatures
- Built-in shell completion

We adapted:
- Dynamic typing becomes static typing
- Runtime reflection becomes compile-time generics

## Trade-offs

Every design involves trade-offs. Here are ours:

| We Prioritize | Over |
|---------------|------|
| Safety | Maximum flexibility |
| Clarity | Brevity |
| Standards compliance | Novel syntax |
| SPARK compatibility | Dynamic features |
| Ada idioms | Copying other languages |

## The Result

Aclida aims to be:

> The CLI framework Ada developers wish they always had—safe, ergonomic, and powerful.

Whether you're building a simple utility or a complex application for a safety-critical domain, Aclida provides the tools you need without compromising on Ada's core values.
