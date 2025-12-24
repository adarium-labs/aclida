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
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘   │   │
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
