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
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │                    aclida (meta)                                 │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌──────────┐    │   │
│  │  │   cli   │ │ styling │ │ reflow  │ │ layout  │ │ prompts  │    │   │
│  │  │  (MVP)  │ │ (future)│ │ (future)│ │ (future)│ │ (future) │    │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────┘ └──────────┘    │   │
│  └─────────────────────────────────────────────────────────────────┘   │
│                              │                                         │
│                              ▼                                         │
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │                  Layered Terminal Stack                         │   │
│  │  ┌──────────────┐ ┌──────────────┐ ┌───────────────┐           │   │
│  │  │ aclida_style │ │ aclida_reflow│ │ aclida_layout │           │   │
│  │  │  (styling)   │ │  (wrapping)  │ │   (boxes)     │           │   │
│  │  └──────────────┘ └──────────────┘ └───────────────┘           │   │
│  │          ▲                  ▲                 ▲                │   │
│  │          └──────────┬───────┴─────────┬──────┘                │   │
│  │                     ▼                 ▼                        │   │
│  │             external `termicap`   external `umwi`             │   │
│  └─────────────────────────────────────────────────────────────────┘   │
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

### Implemented (Phases 1-7.7 Complete)

**Core CLI Features:**
- POSIX/GNU argument parsing with full Guideline 5 compliance
- Nested command/sub-command hierarchy (unlimited depth)
- Type-safe validation with constrained types
- Comprehensive help generation with categories, epilogues, arity display
- Intelligent error messages with typo suggestions

**Phase 7.5-7.7 Additions:**
- Polymorphic argument hierarchy (ADR-0011)
- Root_Command entry point with Run() (ADR-0013)
- POSIX short option attached values (`-p1234`, `-vp1234`) (ADR-0012)
- Built-in help/version flags and subcommands
- Deferred flag conflict resolution
- Command and option categories for organized help
- Long descriptions and epilogue text
- Type-safe handler value access

**Current Status:** 590+ tests, ~80% coverage, Phase 7.7 complete

### In Scope (Phase 8 - Documentation & Polish)

- User documentation (tutorials, guides)
- API documentation improvements
- Example applications
- Performance optimization

### Future Phases

- Interactive prompts
- Shell completion generation
- Environment variable mapping
- Configuration file support

### Out of Scope

- GUI interfaces
- Network communication
- Database access
- Application-specific business logic
