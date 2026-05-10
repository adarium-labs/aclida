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
│   ├── cli/              # Core CLI parsing
│   │   ├── alire.toml
│   │   ├── src/
│   │   └── tests/
│   ├── prompts/          # Interactive prompts (future)
│   ├── style/            # Terminal styling (future)
│   ├── reflow/           # Text reflow (future)
│   ├── layout/           # Terminal layout (future)
│   └── progress/         # Progress bars (future)
├── meta/
│   └── aclida/           # Meta-package combining all
│       └── alire.toml
├── docs/                 # Shared documentation
├── examples/             # Cross-library examples
└── tools/                # Development tools
```

## Alire Integration

Each library will have its own `alire.toml`:

```toml
# libs/cli/alire.toml
name = "aclida_cli"
version = "0.1.0"
description = "CLI argument parsing for Ada"

# meta/aclida/alire.toml
name = "aclida"
version = "0.1.0"
description = "Complete CLI framework for Ada"
[[depends]]
aclida_cli = "^0.1.0"
aclida_prompts = "^0.1.0"
aclida_style = "^0.1.0"
aclida_reflow = "^0.1.0"
aclida_layout = "^0.1.0"
aclida_progress = "^0.1.0"
```

Future terminal companion crates may themselves depend on external libraries such as `termicap` and `umwi`, but those are not Aclida mono-repo libraries.

## Links

* Related to: VIS-003 (modular architecture)
* [Alire package manager](https://alire.ada.dev/)
