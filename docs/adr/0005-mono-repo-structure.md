# Mono-repo Structure with Separate Libraries

* Status: accepted
* Deciders: Project maintainers
* Date: 2025-12-03

## Context and Problem Statement

Aclida is designed to be modular, with separate concerns:
- CLI parsing (core)
- Interactive prompts
- Terminal styling & layout
- Progress indicators

Should these be separate repositories or organized in a mono-repo?

## Decision Drivers

* Single Responsibility Principle suggests separation
* Users should be able to use only what they need
* Development coordination across modules
* Consistent versioning and releases
* Alire (Ada package manager) compatibility

## Considered Options

* Separate repositories per library
* Single monolithic package
* Mono-repo with separate libraries

## Decision Outcome

Chosen option: "Mono-repo with separate libraries", because:
- Single repository simplifies development coordination
- Each library is independently usable via Alire
- Shared documentation and tooling
- Atomic commits across related changes
- Meta-package provides "batteries included" option

### Positive Consequences

* Easy to maintain consistency across libraries
* Single PR can update multiple related components
* Shared CI/CD infrastructure
* Users can choose granularity

### Negative Consequences

* Repository can become large
* Need clear boundaries between libraries
* Must manage multiple Alire manifests

## Repository Structure

```
aclida/
├── libs/
│   ├── cli/              # aclida_cli — core CLI parsing
│   │   ├── alire.toml
│   │   ├── src/
│   │   ├── tests/
│   │   └── examples/     # example apps, each with its own alire.toml
│   ├── common/           # aclida_common — shared utilities (Results, Conversion, containers)
│   ├── style/            # aclida_style — terminal styling
│   ├── reflow/           # aclida_reflow — text reflow
│   ├── layout/           # aclida_layout — terminal layout
│   ├── aclida_terminal/  # aclida_terminal — styled-buffer terminal output
│   └── docgen/           # aclida_docgen — schema-only doc renderer over the Command IR dump
├── meta/
│   └── aclida/           # Meta-package
│       └── alire.toml
├── docs/                 # Shared documentation
├── requirements/         # Requirements corpus
└── tools/                # Development tools
```

Interactive prompts and progress indicators have no crate yet. There is no
root `examples/` directory: examples live under `libs/cli/examples/`.

## Alire Integration

Each library has its own `alire.toml` (for example `libs/cli/alire.toml`,
crate `aclida_cli`). The meta-package manifest, `meta/aclida/alire.toml`,
depends on `aclida_cli` only today:

```toml
[crate]
name = "aclida"
version = "0.1.0-dev"
description = "Complete CLI framework for Ada - meta-package"
# (authors, maintainers, licenses, website, tags omitted)

# Meta-package depends on all Aclida libraries
[[depends-on]]
aclida_cli = "^0.1.0"
# Future:
# aclida_prompts = "^0.1.0"
# aclida_style = "^0.1.0"
# aclida_reflow = "^0.1.0"
# aclida_layout = "^0.1.0"
# aclida_progress = "^0.1.0"
```

Terminal crates depend on external libraries such as `termicap` and `umwi`
(see `libs/style/alire.toml`); those are not Aclida mono-repo libraries.

## Links

* Related to: VIS-003 (modular architecture)
* [Alire package manager](https://alire.ada.dev/)
