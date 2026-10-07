# Explanation

Explanation documentation is **understanding-oriented** and provides background, context, and design rationale.

## Design & Philosophy

- **[Design Philosophy](design-philosophy.md)**
  Why Aclida exists and its guiding principles

- **API Design Choices** (planned)
  Why the API looks the way it does

- **Comparison with Other Frameworks** (planned)
  How Aclida differs from Clap, Cobra, etc.

## Architecture

- **Parsing Algorithm** (planned)
  How argument parsing works internally

- **Command Tree** (planned)
  How commands and sub-commands are organized

- **Context Propagation** (planned)
  How values flow through the command hierarchy

## SPARK & Verification

- **SPARK Integration** (planned)
  Why and how we use SPARK for verification

- **Proven Properties** (planned)
  What properties are formally verified

## Patterns & Practices

- **Why Not an Applicative Parser** (planned)
  The optparse-applicative style was considered and never built (ADR-0002, superseded by ADR-0007 and ADR-0013)

- **Root Command Registration** (planned)
  How `New_Root_Command` and the captured-handle factories declare a command (ADR-0013, ADR-0015)

- **Error Handling Strategy** (planned)
  How errors are detected, reported, and recovered
