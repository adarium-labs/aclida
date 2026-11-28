# Aclida

> A command-line framework for Ada 2022 - modern, safe, ergonomic.

**About the name.** *Aclida* is **CLI** set inside **Ada**: a·**CLI**·da. The
lowercase letters spell *Ada*, the capitals spell *CLI*, just as the framework
puts a command-line interface inside your Ada program.

[![License](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue.svg)](LICENSE)
[![Ada](https://img.shields.io/badge/Ada-2022-blue.svg)](https://ada-lang.io/)

Aclida is a CLI framework for Ada 2022, inspired by Clap (Rust), Cobra (Go),
Click (Python), picocli (Java) and optparse-applicative (Haskell), and
designed for SPARK verification.

> **Status: work in progress, no release yet.** The API is not stable and no
> version is published. See [STATUS.md](STATUS.md) and the
> [road to 1.0.0](docs/plans/2026-11-22-road-to-1.0.0.md).

## Features

- **Captured handles** - declare an argument once, read its typed value
  through the same handle in the handler (no lookup by name, ADR-0015)
- **Strong typing** - constrained integers, floats, enumerations, modular,
  fixed-point and string values checked by the parser
- **Command trees** - sub-commands, inheritable options, help topics, hooks
- **Validation** - relationship rules and value validators, every failure
  reported together with spans on the command line
- **Auto-generated help** - customizable sections, categories, styles
- **Shell completion** - Bash, Zsh, Fish, PowerShell, plus shells the
  application registers
- **Documentation** - man pages and Markdown from the Command IR dump
  (`aclida-doc`)
- **Internationalization** - one translation callback for every message
- **SPARK** - verification ladder of ADR-0003 (AoRTE target on `libs/cli`;
  not passing GNATprove yet, KI-039)

## See it in action

Recorded from the [`showcase_app`](libs/cli/examples/showcase_app) example, which
exercises every feature (see [`docs/assets`](docs/assets) to regenerate them).

**Diagnostics** point at the command line, rustc-style, and are reported together:

![Diagnostics](docs/assets/diagnostics.gif)

**"Did you mean?"** for mistyped commands and values:

![Suggestions](docs/assets/suggestions.gif)

**Typed values** from the command line, the environment or defaults:

![Typed values](docs/assets/typed-values.gif)

**Generated help** with categories, topics, environment variables and exit status:

![Help](docs/assets/help.gif)

**Sub-commands and shortcuts**:

![Sub-commands](docs/assets/subcommands.gif)

## Quick Start

The crate `aclida_cli` is not in the Alire index yet: pin it to a clone of
this repository, after the sibling crates are in place (see
[Building from a clone](#building-from-a-clone)).

```bash
alr init --bin hello_cli && cd hello_cli
alr with aclida_cli --use=/path/to/aclida/libs/cli
```

A root command with one captured positional argument (fragment; the complete,
compiled program and its setup are in the
[Getting Started tutorial](docs/guide/tutorials/01-getting-started.md)):

```ada
--  Library level: the handle and the handler
Name_Arg : constant Args.Argument_Access :=
  Strings.Create_Argument
    (Name        => To_String_Type ("name"),
     Description => To_String_Type ("Name to greet"),
     Arity_In    => Args.Optional_Single_Arity);

procedure Greet (Context : in out Aclida.CLI.Context.Execution_Context) is
begin
   Put_Line ("Hello, "
             & (if Strings.Has_Value (Name_Arg) then To_Latin_1 (Strings.Get_Value (Name_Arg)) else "World")
             & "!");
end Greet;

--  Main program
App : constant Root.Root_Command_Access :=
  Root.New_Root_Command
    (Name => To_String_Type ("hello_cli"), Description => To_String_Type ("A friendly greeting application"),
     Handler => Greet'Access);
...
Root.Set_Direct_Mode (App);
Root.Add_Argument (App, Name_Arg);
Status := Root.Run (App);
Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
```

```text
$ ./bin/hello_cli
Hello, World!
$ ./bin/hello_cli --help
hello_cli: A friendly greeting application
...
```

The 26 programs under [`libs/cli/examples/`](libs/cli/examples/README.md)
cover one area each, from `hello_world` to `showcase_app`.

## Project Structure

```mermaid
flowchart TD
    Root["aclida/"]
    Root --> Libs["libs/"]
    Root --> Meta["meta/aclida/: meta-package"]
    Root --> Reqs["requirements/: EARS requirements (CONOPS, HLR, LLR)"]
    Root --> Docs["docs/"]
    Root --> Tools["tools/: build, format, trace and roadmap tools"]
    Root --> Status["STATUS.md: current project status"]
    Libs --> Cli["cli/: aclida_cli, the CLI framework (src, tests, examples)"]
    Libs --> Common["common/: aclida_common, Results, Errors, containers, conversion"]
    Libs --> Style["style/: aclida_style, terminal styling"]
    Libs --> Reflow["reflow/: aclida_reflow, text wrapping and truncation"]
    Libs --> Term["aclida_terminal/: aclida_terminal, terminal output abstraction"]
    Libs --> Layout["layout/: aclida_layout, skeleton (TERMINAL-LAYOUT pending)"]
    Libs --> Docgen["docgen/: aclida_docgen, the aclida-doc man/Markdown renderer"]
    Docs --> Adr["adr/: Architecture Decision Records (MADR)"]
    Docs --> Arch["architecture/: arc42 architecture"]
    Docs --> Specs["tech-specs/: per-feature technical specifications"]
    Docs --> Guide["guide/: user documentation (Diátaxis)"]
```

## Documentation

| Section | Description |
|---------|-------------|
| [User Guide](docs/guide/) | Tutorials, how-tos, reference |
| [Requirements](requirements/) | EARS requirements |
| [Architecture](docs/architecture/) | Technical design |
| [ADRs](docs/adr/) | Design decisions |

## Packages

| Crate | Responsibility | Status |
|-------|----------------|--------|
| `aclida_cli` | CLI parsing, help, validation, completion | in development |
| `aclida_common` | Results, errors, containers | in development |
| `aclida_style` | Terminal styling | in development |
| `aclida_reflow` | Text wrapping | in development |
| `aclida_terminal` | Terminal output abstraction | in development |
| `aclida_docgen` | `aclida-doc`: man pages and Markdown | in development |
| `aclida_layout` | Boxes and tables | skeleton, not implemented |
| `aclida` | Meta-package | depends on `aclida_cli` only for now |

Every crate is at version `0.1.0-dev`. The external dependencies include
`anystrings`, `functional`, `termicap`, `umwi`, `distance`, `vaton` and
`radix_literals` (see the `alire.toml` of each crate).

## Requirements

- GNAT 15 or later, with Ada 2022 support (the validated compiler is listed in
  `tools/toolchain.expected`)
- Alire
- GNU make 4+ (`gmake`) for the verification targets of the root `Makefile`

## Building from a clone

```bash
git clone https://github.com/adarium-labs/aclida.git
cd aclida
tools/ci/checkout-siblings.sh          # the six sibling crates, next to the clone
gmake doctor                           # checks the toolchain
cd libs/cli && alr build
cd tests && alr build && ./bin/standard/aclida_cli_tests
```

`checkout-siblings.sh` clones six public crates at the commits pinned in
`tools/ci/siblings.txt`, into the parent directory of the clone. The
[contributing guide](CONTRIBUTING.md) lists the other gates.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Licensed under the [Apache License, Version 2.0 with LLVM Exceptions](LICENSE).

The LLVM exception relaxes the Section 4 redistribution requirements for object code embedded into compiled binaries, matching the licensing model used by the LLVM, Swift, and Rust compiler-rt projects.

## Acknowledgments

Inspired by:
- [Clap](https://github.com/clap-rs/clap) (Rust)
- [Cobra](https://github.com/spf13/cobra) (Go)
- [Click](https://click.palletsprojects.com/) (Python)
- [picocli](https://picocli.info/) (Java)
- [optparse-applicative](https://hackage.haskell.org/package/optparse-applicative) (Haskell)
