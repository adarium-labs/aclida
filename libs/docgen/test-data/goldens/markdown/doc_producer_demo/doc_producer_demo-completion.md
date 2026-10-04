<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo completion`

## Usage

```
doc_producer_demo completion [SHELL]
```

## Description

Generate shell completion scripts for Bash, Zsh, Fish, or PowerShell. When SHELL is omitted, the current shell is auto-detected from the environment.

## Options

| Option | Description |
| --- | --- |
| `--install` | Auto-install the completion script to the per-shell XDG path (env: DOCGEN\_INSTALL) |
| `--help, -h` | Display this help message and exit |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--log-level, -l LOG_LEVEL` | Log verbosity for producer operations (error \| info \| debug) (env: DOCGEN\_LOG\_LEVEL) |
| `--config, -c CONFIG` | Path to an alternate configuration file (env: DOCPROD\_CONFIG) |
| `--token, -t TOKEN` | API authentication token (redacted in diagnostics) (env: DOCGEN\_TOKEN; sensitive value) |
| `--profile, -P PROFILE` | Documentation profile to render (default: default; env: DOCGEN\_PROFILE) |
| `--[no-]use-legacy-cache` | Render using the pre-1.1 cache layout (default: false; env: DOCGEN\_USE\_LEGACY\_CACHE; deprecated: the cache layout is always current since 1.1; drop the flag) |

## Arguments

| Argument | Description |
| --- | --- |
| `shell` | Shell to generate completions for (auto-detected when omitted) (kind: enumeration; case-insensitive; env: DOCGEN\_SHELL) |

Allowed values for `shell`:

- `bash` — Bash completion script
- `zsh` — Zsh completion script
- `fish` — Fish completion script
- `powershell` — PowerShell completion script (aliases: `pwsh`)

## Constraints

- `--config` and `--profile` must be given together or not at all.

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_INSTALL` | Read as the fallback value for `--install`. |
| `DOCGEN_SHELL` | Read as the fallback value for `shell`. |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |

## Examples

| Example | Description |
| --- | --- |
| `doc_producer_demo completion` | Emit the script for the current shell |
| `doc_producer_demo completion bash` | Output the Bash completion script |
| `doc_producer_demo completion zsh` | Output the Zsh completion script |
| `doc_producer_demo completion --install` | Install the script for the current shell |
| `eval "$(doc_producer_demo completion bash)"` | Enable completions in the current Bash session |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo serve`](doc_producer_demo-serve.md)
- [`doc_producer_demo collect`](doc_producer_demo-collect.md)
- [`doc_producer_demo sync`](doc_producer_demo-sync.md)
- [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md)
- [`doc_producer_demo help`](doc_producer_demo-help.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
