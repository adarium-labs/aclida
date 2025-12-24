# System Context and Scope

## Business Context

Aclida is a CLI framework for Ada that enables developers to build command-line applications with:
- Argument parsing
- Command hierarchies
- Help generation
- Shell integration

### External Actors

```
┌─────────────────────────────────────────────────────────────────┐
│                          Environment                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌──────────┐    Command Line     ┌─────────────────────────┐  │
│  │   User   │ ─────Arguments────► │    CLI Application      │  │
│  │          │ ◄────Output──────── │    (using Aclida)       │  │
│  └──────────┘                     └─────────────────────────┘  │
│                                              │                   │
│  ┌──────────┐    Env Variables              │                   │
│  │   Shell  │ ───────────────────────────────┤                   │
│  │(bash/zsh)│ ◄──Completion Scripts──────────┤                   │
│  └──────────┘                               │                   │
│                                              │                   │
│  ┌──────────┐    Config Files               │                   │
│  │   File   │ ───────────────────────────────┘                   │
│  │  System  │                                                    │
│  └──────────┘                                                    │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### Actor Descriptions

| Actor | Description | Interaction |
|-------|-------------|-------------|
| User | End user running the CLI application | Provides command-line arguments, receives output |
| Shell | User's shell environment (bash, zsh, fish, PowerShell) | Provides env variables, receives completion scripts |
| File System | Operating system file system | Provides config files, receives output files |
| Application Developer | Developer building a CLI with Aclida | Uses Aclida API to define CLI structure |

## Position in Ada CLI Ecosystem

Aclida aims to fill the gap in the Ada ecosystem for a modern, SPARK-compatible CLI framework. While Ada has basic command-line argument support (`Ada.Command_Line`), it lacks a comprehensive solution comparable to:

| Framework | Language | Key Inspiration |
|-----------|----------|-----------------|
| [Clap](https://crates.io/crates/clap) | Rust | Lexer separation (clap_lex), derive macros |
| [Cobra](https://cobra.dev/) | Go | Command hierarchy, persistent flags |
| [optparse-applicative](https://hackage.haskell.org/package/optparse-applicative) | Haskell | Applicative parser pattern, static analysis |
| [Commander.js](https://github.com/tj/commander.js) | JavaScript | Fluent API, simple ergonomics |
| [Picocli](https://picocli.info/) | Java | Annotation-based, type conversion |

**Aclida's unique position**: The only SPARK-verified CLI framework with formal correctness proofs (SPARK Gold level per ADR-0003).

## Technical Context

```
┌─────────────────────────────────────────────────────────────────┐
│                     Aclida Framework                             │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                    aclida (meta)                         │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐   │   │
│  │  │   cli   │ │ prompts │ │ console │ │  progress   │   │   │
│  │  │  (MVP)  │ │ (future)│ │ (future)│ │  (future)   │   │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘   │   │
│  └─────────────────────────────────────────────────────────┘   │
│                              │                                   │
│                              ▼                                   │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │                  External Dependencies                   │   │
│  │  ┌──────────┐ ┌────────────────┐ ┌──────────────────┐  │   │
│  │  │  Vaton   │ │ Functional Lib │ │  Distance Lib    │  │   │
│  │  │(ADR-0008)│ │  (ADR-0010)    │ │ (typo suggest)   │  │   │
│  │  └──────────┘ └────────────────┘ └──────────────────┘  │   │
│  └─────────────────────────────────────────────────────────┘   │
│                              │                                   │
│                              ▼                                   │
│  ┌─────────────────────────────────────────────────────────┐   │
│  │              Ada Standard Library                        │   │
│  │  ┌──────────────┐ ┌───────────────┐ ┌────────────────┐ │   │
│  │  │ Ada.Text_IO  │ │ Ada.Strings   │ │ Ada.Containers │ │   │
│  │  └──────────────┘ └───────────────┘ └────────────────┘ │   │
│  └─────────────────────────────────────────────────────────┘   │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

### External Dependencies

| Dependency | Purpose | ADR Reference |
|------------|---------|---------------|
| **Vaton** | SPARK-proven ASCII-to-number conversion | ADR-0008 |
| **Functional Library** | Result types for exception-free error handling | ADR-0010 |
| **Distance Library** | Levenshtein distance for typo suggestions (FUNC-VAL-004) | - |

All dependencies are selected for SPARK compatibility and formal verification support.

### Technical Interfaces

| Interface | Protocol/Format | Description |
|-----------|-----------------|-------------|
| Command Line | POSIX/GNU conventions | Standard argument syntax |
| Environment | OS environment variables | Configuration override |
| Config Files | JSON, YAML, TOML | Persistent configuration |
| Shell Completion | Shell-specific scripts | Tab completion support |
| Standard Output | Text/ANSI | User-facing output |
| Standard Error | Text | Error messages |

## Scope

### In Scope (Phase 1 - CLI Core)

- Argument parsing (POSIX/GNU)
- Command/sub-command hierarchy
- Type validation
- Help generation
- Error messages

### In Scope (Phase 2 - Extended Features)

- Interactive prompts
- Shell completion generation
- Environment variable mapping
- Configuration file support

### Out of Scope

- GUI interfaces
- Network communication
- Database access
- Application-specific business logic
