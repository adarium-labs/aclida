# Deployment View

## Alire Package Structure

Aclida uses a mono-repo structure with separate Alire packages for each component:

```mermaid
flowchart TD
    Root["aclida/"]
    Root --> Meta["meta/aclida/alire.toml: meta-package (aclida)"]
    Root --> Libs["libs/"]
    Libs --> Cli["cli/: alire.toml (aclida_cli), aclida_cli.gpr, src/, tests/, examples/"]
    Libs --> Common["common/: alire.toml (aclida_common), aclida_common.gpr, src/"]
    Libs --> Style["style/: alire.toml (aclida_style)"]
    Libs --> Reflow["reflow/: alire.toml (aclida_reflow)"]
    Libs --> Terminal["aclida_terminal/: alire.toml (aclida_terminal)"]
    Libs --> Layout["layout/: alire.toml (aclida_layout, skeleton)"]
    Libs --> Docgen["docgen/: alire.toml (aclida_docgen, the aclida-doc tool)"]
    Cli --> Examples["examples/: one alire.toml per example application"]
```

Corrected (Track 2 W5): the meta-package lives in `meta/aclida/`, `common`
is under `libs/`, the examples are under `libs/cli/examples/`, and there is
no `prompts` or `progress` crate yet.

## Package Dependencies

```mermaid
flowchart TD
    Meta["aclida (meta-package)"]
    Cli["aclida_cli (MVP)"]
    Style["aclida_style"]
    Reflow["aclida_reflow"]
    Terminal["aclida_terminal"]
    Layout["aclida_layout (skeleton)"]
    Docgen["aclida_docgen (aclida-doc)"]
    Common["aclida_common"]
    Prompts["aclida_prompts (future, no crate)"]
    subgraph External["external dependencies"]
        Termicap["termicap"]
        Umwi["umwi"]
        Anystrings["anystrings"]
        Vaton["vaton"]
        Radix["radix_literals"]
        Functional["functional"]
        Distance["distance"]
    end
    Meta --> Cli
    Meta -.->|"future"| Prompts
    Docgen --> Cli
    Docgen --> Common
    Cli --> Style
    Cli --> Terminal
    Cli --> Termicap
    Cli --> Distance
    Cli --> Functional
    Terminal --> Style
    Terminal --> Termicap
    Terminal --> Umwi
    Reflow --> Style
    Reflow --> Umwi
    Layout --> Style
    Style --> Termicap
    Style --> Umwi
    Style --> Distance
    Style --> Vaton
    Style --> Radix
    Style --> Functional
    Common --> Functional
    Common --> Vaton
    Common --> Radix
    Cli --> Anystrings
    Common --> Anystrings
```

Corrected (Track 2 W5) from the `alire.toml` files: the meta-package depends
on `aclida_cli` only; `aclida_style` compiles `libs/common/src` itself;
`distance` is used by `aclida_cli` and `aclida_style`, not by
`aclida_common`. Every crate also depends on `gnatprove` and `sparklib`.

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

### Toolchain

`tools/toolchain.expected` declares two per-crate policies, checked by
`tools/check_toolchain.sh` against what each crate itself RESOLVES
(`alr show --solve`), never against the machine-global `alr toolchain --select`
selection. Library crates (`libs/*` and their tests/examples) support a range
with a floor of GNAT 15 (llr_39_nfr.5). `gnat_native 15.1.2` is the VALIDATED
family compiler (2026-10-27): every library-family crate resolves it, and
`build_all_crates`, `gmake test`, `run-all-backends.sh` (all five anystrings
backends) and `run_e2e.sh --all-backends` pass on it. 16.1.0 remains admitted by
the floor and is what CI's library jobs resolve (KI-001). The tracer
(`engine/ada_tracer`) and the i18n extractor (`tools/i18n_extract`) keep the
exact `gnat_native 15.1.2` their manifest pins / solution fix; the tracer's
pins are also drift-checked by `gmake check-tracer-solution`. `gmake doctor`
prints the global selection as information only, then every crate with its
resolved toolchain and policy; `gmake check-toolchain-libs` and
`gmake check-toolchain-tracer` gate `build` and the tracer targets. A crate out
of policy fails with its resolved version, expected policy and advice (KI-042).
The library-family crates share build artifacts (`obj/`, `lib/`) and Alire
solves one compiler per closure, so they must all resolve the same
`gnat_native`; `gmake doctor` fails, listing every library-family crate and its
resolved version, when they disagree. Aligning a lagging crate is a
repo-relative procedure: back its `alire/alire.lock` up next to itself, delete
and re-solve (`alr update` keeps a lockfile that pins another compiler), and
roll back by restoring the backup (KI-042, `tools/toolchain.expected`). Alire's
dependency build caches are keyed by dependency hash rather than by compiler, so
they can hold mixed-compiler `.ali` files after a switch; that state is outside
the repository and the operator clears it. The build-path prerequisite stays
per-crate only: closure consistency is a diagnostic, not a build gate. The
machine-wide toolchain selection stays on 15.1.2 by human decision (2026-10-27);
the repository still does not depend on it.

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
