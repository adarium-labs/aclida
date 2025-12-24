# Explanation

Explanation documentation is **understanding-oriented** and provides background, context, and design rationale.

## Design & Philosophy

- **[Design Philosophy](design-philosophy.md)**
  Why Aclida exists and its guiding principles

- **[API Design Choices](api-design.md)**
  Why the API looks the way it does

- **[Comparison with Other Frameworks](comparison.md)**
  How Aclida differs from Clap, Cobra, etc.

## Architecture

- **[Parsing Algorithm](parsing.md)**
  How argument parsing works internally

- **[Command Tree](command-tree.md)**
  How commands and sub-commands are organized

- **[Context Propagation](context.md)**
  How values flow through the command hierarchy

## SPARK & Verification

- **[SPARK Integration](spark.md)**
  Why and how we use SPARK for verification

- **[Proven Properties](proofs.md)**
  What properties are formally verified

## Patterns & Practices

- **[Applicative Pattern](applicative.md)**
  The functional programming pattern used for composition

- **[Builder Pattern](builder.md)**
  How the fluent API is implemented

- **[Error Handling Strategy](errors.md)**
  How errors are detected, reported, and recovered
