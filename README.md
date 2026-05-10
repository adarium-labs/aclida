# Aclida

> **A**da **CLI** Framework - Modern, Safe, Ergonomic

[![License](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue.svg)](LICENSE)
[![Ada](https://img.shields.io/badge/Ada-2012+-blue.svg)](https://ada-lang.io/)
[![SPARK](https://img.shields.io/badge/SPARK-Gold-yellow.svg)](https://www.adacore.com/about-spark)

Aclida is a modern CLI framework for Ada, combining:
- The **safety** and performance of Clap-rs (Rust)
- The **hierarchical architecture** of Cobra (Go)
- The **ergonomics** of Commander.js (Node.js)
- The **formal verification** capabilities of Ada/SPARK

## Features

- **Fluent API** - Readable, chainable command definition
- **Strong Typing** - Leverage Ada's type system for validation
- **SPARK Compatible** - Core logic formally verifiable
- **Auto-generated Help** - Professional help text out of the box
- **Shell Completion** - Bash, Zsh, Fish, PowerShell
- **Modular Design** - Use only what you need

## Quick Start

### Installation

```bash
alr with aclida_cli
```

### Hello World

```ada
with Ada.Text_IO; use Ada.Text_IO;
with Aclida.CLI;  use Aclida.CLI;

procedure Hello is
   procedure Greet (Ctx : Context) is
   begin
      Put_Line ("Hello, " & Ctx.Get_Argument ("name") & "!");
   end Greet;

   App : constant Command := Create ("hello")
      .Description ("A friendly greeting")
      .Add_Argument (Named ("name").Default_Value ("World"))
      .Handler (Greet'Access);
begin
   App.Execute;
end Hello;
```

```bash
$ ./hello
Hello, World!

$ ./hello Ada
Hello, Ada!

$ ./hello --help
hello - A friendly greeting

Usage:
  hello [name]

Arguments:
  name    (default: World)
```

### Complex Example

```ada
with Aclida.CLI; use Aclida.CLI;

procedure Git_Like is
   App : constant Command := Create ("myapp")
      .Description ("A Git-like application")
      .Add_Option (Long ("verbose").Short ('v').Flag.Global)
      .Add_Command (
         Create ("clone")
            .Description ("Clone a repository")
            .Add_Argument (Named ("url").Required)
            .Add_Option (Long ("branch").Short ('b').Default_Value ("main"))
            .Handler (Clone_Handler'Access))
      .Add_Command (
         Create ("commit")
            .Description ("Record changes")
            .Add_Option (Long ("message").Short ('m').Required)
            .Handler (Commit_Handler'Access));
begin
   App.Execute;
end Git_Like;
```

## Project Structure

```
aclida/
├── libs/
│   ├── cli/          # Core CLI parsing (aclida_cli)
│   ├── style/        # Terminal styling (Lip Gloss-like feel)
│   ├── reflow/       # Text reflow and wrapping
│   ├── layout/       # Terminal layout and boxes
│   ├── prompts/      # Interactive prompts
│   └── progress/     # Progress bars
├── common/           # Shared utilities (Results, Strings)
├── meta/
│   └── aclida/       # Meta-package combining all
├── docs/
│   ├── requirements/ # Formal requirements (StrictDoc)
│   ├── adr/          # Architecture Decision Records (MADR)
│   ├── architecture/ # Technical architecture (arc42)
│   └── guide/        # User documentation (Diátaxis)
├── examples/         # Example applications
├── STATUS.md         # Current project status
└── ROADMAP.md        # Development roadmap
```

## Documentation

| Section | Description |
|---------|-------------|
| [User Guide](docs/guide/) | Tutorials, how-tos, reference |
| [Requirements](docs/requirements/) | Formal specifications |
| [Architecture](docs/architecture/) | Technical design |
| [ADRs](docs/adr/) | Design decisions |

## Packages

| Package | Responsibility | Status |
|---------|----------------|--------|
| `aclida_cli` | Core CLI parsing | Phase 1 |
| `aclida_style` | Styling (Lip Gloss-like API) | Future |
| `aclida_reflow` | Text wrapping | Future |
| `aclida_layout` | Boxes and tables | Future |
| `aclida_prompts` | Interactive prompts | Future |
| `aclida_progress` | Progress indicators | Future |
| `aclida` | Meta-package (all above) | Future |

The terminal companion crates are expected to depend on external libraries `termicap` (capabilities and downsampling) and `umwi` (Unicode width and grapheme support).

## Requirements

- Ada 2012 or later
- GNAT, or any Ada compiler
- Alire (recommended)

## Design Principles

1. **Safety First** - Leverage Ada's type system
2. **Developer Experience** - Pleasant API, clear errors
3. **Progressive Complexity** - Simple things simple, complex things possible
4. **Minimal Dependencies** - Standard library only for core
5. **SPARK Compatible** - Enable formal verification

## Comparison

| Feature | Aclida | Clap (Rust) | Cobra (Go) | Commander.js |
|---------|--------|-------------|------------|--------------|
| Type safety | Ada types | Rust types | Interface{} | Runtime |
| Formal verification | SPARK | No | No | No |
| Hierarchical commands | Yes | Yes | Yes | Yes |
| Auto-completion | Yes | Yes | Yes | Limited |
| Zero dependencies | Yes | No | No | No |

## Contributing

We welcome contributions! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

Current priorities:
- Review requirements and ADRs
- API design feedback
- Documentation improvements

## License

Licensed under the [Apache License, Version 2.0 with LLVM Exceptions](LICENSE).

The LLVM exception relaxes the Section 4 redistribution requirements for object code embedded into compiled binaries, matching the licensing model used by the LLVM, Swift, and Rust compiler-rt projects.

## Acknowledgments

Inspired by:
- [Clap](https://github.com/clap-rs/clap) (Rust)
- [Cobra](https://github.com/spf13/cobra) (Go)
- [Commander.js](https://github.com/tj/commander.js) (Node.js)
- [optparse-applicative](https://hackage.haskell.org/package/optparse-applicative) (Haskell)
- [Click](https://click.palletsprojects.com/) (Python)

---

*Aclida: Making CLI development in Ada a pleasure.*
