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
- **SPARK compatibility**: AoRTE/SPARK Silver across `libs/cli`, Gold on designated core units, lexer first (ADR-0003)
- **No undefined behavior**: All edge cases handled explicitly

### 2. Developer Experience Matters

Safety shouldn't mean suffering. Aclida aims for:

- **Captured handles**: Declare an argument once, then read its value through the same typed handle (ADR-0015)
- **Smart defaults**: Works out of the box for common cases
- **Clear error messages**: Help users fix problems quickly
- **Complete documentation**: Examples for every feature

### 3. Progressive Complexity

Simple things should be simple. Complex things should be possible.

```ada
--  Simple: a root command, one captured handle, one handler
--  (fragment; the complete program is in the Getting Started tutorial)
App : constant Root.Root_Command_Access :=
  Root.New_Root_Command (Name => To_String_Type ("hello"), Handler => Greet'Access);
...
Root.Set_Direct_Mode (App);
Root.Add_Argument (App, Name_Arg);   --  Name_Arg : Argument_Access, read directly in Greet
Status := Root.Run (App);

--  Complex: sub-commands, validation rules, hooks, value providers,
--  help customization -- added on the same root when you need them
```

### 4. Separation of Concerns

The framework separates:

- **Definition** from **execution**
- **Parsing** from **validation**
- **Core logic** from **I/O**

This separation enables:
- Testing without side effects (`Run` takes an explicit argument vector and
  injected output sinks)
- SPARK verification of the core units, step by step (ADR-0003; `libs/cli`
  does not pass GNATprove yet, KI-039)
- Customization at each layer

### 5. Minimal Dependencies

Aclida keeps its dependencies few and each one is justified by an ADR (for example `anystrings`, ADR-0006, and `functional`, ADR-0010). This ensures:

- Portability across compilers
- Reduced supply chain risk
- Smaller binary sizes
- Embedded system compatibility

## Inspiration and Differentiation

### From Clap-rs (Rust)

We borrowed:
- Strong type validation
- Error messages with spans and suggestions (the rustc / clap diagnostic
  format, ADR-0030)
- Pluggable completion shell backends (clap's `Generator`, ADR-0038)

We adapted:
- clap's derive macros have no Ada equivalent: arguments are declared with
  the factories of generic packages, one instance per value type
- Ownership concepts don't apply in Ada

### From Cobra (Go)

We borrowed:
- Hierarchical command structure
- Persistent flags across sub-commands (inheritable options)
- Value precedence: command line > environment > configuration provider >
  default

We adapted:
- Go's interface{} becomes Ada's strong types
- Error handling uses the Result pattern (`Aclida.Results`, ADR-0010), not exceptions

### From optparse-applicative (Haskell)

We borrowed:
- Separation of parser and runner
- Help derived from the declared command model

(The applicative parser-composition pattern itself was never built; see ADR-0002, superseded.)

We adapted:
- Monads become simpler Ada constructs
- Lazy evaluation handled differently

### From Click/Typer (Python)

We borrowed:
- Built-in shell completion with a runtime callback
- Typed parameter values (click's parameter types)

We adapted:
- Decorators and type inference from function signatures have no Ada
  equivalent: the types come from generic instances
- Dynamic typing becomes static typing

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
