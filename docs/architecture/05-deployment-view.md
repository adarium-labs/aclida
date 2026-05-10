# Deployment View

## Alire Package Structure

Aclida uses a mono-repo structure with separate Alire packages for each component:

```
aclida/
├── alire.toml                    # Meta-package (combines all)
├── libs/
│   ├── cli/
│   │   ├── alire.toml            # aclida_cli package
│   │   ├── aclida_cli.gpr
│   │   └── src/
│   ├── prompts/
│   │   ├── alire.toml            # aclida_prompts package (future)
│   │   └── ...
│   ├── style/
│   │   ├── alire.toml            # aclida_style package (future)
│   │   └── ...
│   ├── reflow/
│   │   ├── alire.toml            # aclida_reflow package (future)
│   │   └── ...
│   ├── layout/
│   │   ├── alire.toml            # aclida_layout package (future)
│   │   └── ...
│   └── progress/
│       ├── alire.toml            # aclida_progress package (future)
│       └── ...
├── common/
│   ├── alire.toml                # aclida_common package
│   ├── aclida_common.gpr
│   └── src/
└── examples/
    ├── alire.toml
    └── src/
```

## Package Dependencies

```
┌─────────────────────────────────────────────────────────────────┐
│                    Alire Package Graph                           │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│                    ┌─────────────────┐                          │
│                    │     aclida      │  Meta-package            │
│                    │    (future)     │                          │
│                    └────────┬────────┘                          │
│           ┌─────────────────┼─────────────────┐                 │
│           ▼                 ▼                 ▼                 │
│           ┌─────────────┐   ┌─────────────┐   ┌──────────────┐          │
│           │ aclida_cli  │   │aclida_prompts│  │ aclida_style │          │
│           │   (MVP)     │   │  (future)   │   │  (future)    │          │
│           └──────┬──────┘   └──────┬──────┘   └──────┬───────┘          │
│                  │                 │                 │                  │
│                  └─────────────────┼─────────────────┘                  │
│                                    ▼                                    │
│                        external dependencies                            │
│                  ┌──────────┐         ┌──────────┐                     │
│                  │ termicap │         │   umwi   │                     │
│                  └──────────┘         └──────────┘                     │
│                                    │                                    │
│                                    ▼                                    │
│                  ┌─────────────────┐                                    │
│                  │  aclida_common  │                                    │
│                  └────────┬────────┘                                    │
│           ┌───────────────┼───────────────┐                     │
│           ▼               ▼               ▼                     │
│     ┌──────────┐  ┌──────────────┐  ┌──────────────┐           │
│     │  vaton   │  │ functional   │  │   distance   │           │
│     │          │  │    lib       │  │     lib      │           │
│     └──────────┘  └──────────────┘  └──────────────┘           │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

The future terminal companion crates depend on external `termicap` and `umwi` packages; they are not part of the Aclida mono-repo itself.

## Alire Configuration

### libs/cli/alire.toml

```toml
name = "aclida_cli"
description = "SPARK-verified CLI parsing framework for Ada"
version = "0.1.0-dev"
authors = ["Aclida Contributors"]
licenses = "Apache-2.0 WITH LLVM-exception"
website = "https://github.com/aclida/aclida"
tags = ["cli", "parsing", "spark", "command-line"]

[build-profiles.validation]
gnatprove = true

[[depends-on]]
aclida_common = "^0.1.0"

[[depends-on]]
vaton = "^1.0.0"
```

### common/alire.toml

```toml
name = "aclida_common"
description = "Shared utilities for Aclida framework"
version = "0.1.0-dev"
authors = ["Aclida Contributors"]
licenses = "Apache-2.0 WITH LLVM-exception"

[[depends-on]]
# Minimal external dependencies
```

## Build System Integration

### Standard Build

```bash
# Build the CLI library
cd libs/cli
alr build

# Build with all checks enabled
alr build -- -gnata -gnatVa -gnatwe
```

### SPARK Verification

```bash
# Run SPARK proofs on CLI library
cd libs/cli
alr exec -- gnatprove -P aclida_cli.gpr --level=2

# Run with specific proof targets
alr exec -- gnatprove -P aclida_cli.gpr \
    --level=4 \
    --prover=cvc5,z3 \
    --timeout=60 \
    -u aclida-cli-internal-lexer.adb \
    -u aclida-cli-internal-parser.adb
```

### Test Execution

```bash
# Run unit tests
cd libs/cli
alr exec -- ./bin/aclida_cli_tests

# Run with coverage
alr exec -- ./bin/aclida_cli_tests --coverage
```

## Dependency Pinning

Internal crates use path dependencies for development:

```toml
# In libs/cli/alire.toml during development
[[pins]]
aclida_common = { path = "../../common" }
```

For releases, proper version constraints are used:

```toml
# In libs/cli/alire.toml for release
[[depends-on]]
aclida_common = "^0.1.0"
```

## Continuous Integration

### GitHub Actions Workflow

```yaml
# .github/workflows/ci.yml
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: alire-project/setup-alire@v2

      - name: Build
        run: |
          cd libs/cli
          alr build

      - name: SPARK Prove
        run: |
          cd libs/cli
          alr exec -- gnatprove -P aclida_cli.gpr --level=2

      - name: Test
        run: |
          cd libs/cli
          alr exec -- ./bin/aclida_cli_tests
```

## Release Artifacts

| Artifact | Description | Location |
|----------|-------------|----------|
| `aclida_cli` | Core CLI parsing library | Alire index |
| `aclida_common` | Shared utilities | Alire index |
| Documentation | API docs, guides | GitHub Pages |
| Examples | Sample applications | `examples/` directory |

## Platform Support

| Platform | Status | Notes |
|----------|--------|-------|
| Linux (x86_64) | Primary | CI tested |
| macOS (x86_64, ARM64) | Supported | CI tested |
| Windows (x86_64) | Supported | CI tested |
| Embedded (bare-metal) | Planned | Requires SPARK subset only |
