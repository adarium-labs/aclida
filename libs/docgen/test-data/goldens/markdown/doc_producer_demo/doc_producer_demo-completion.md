<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo completion`

## Usage

```
doc_producer_demo completion [SHELL]
```

## Description

Generate shell completion scripts for Bash, Zsh, Fish, or PowerShell. When SHELL is omitted, the current shell is auto-detected from the environment.
Usage: \<app\> completion \[SHELL\]

Examples:
  \<app\> completion              Emit the script for the current shell (auto-detected)
  \<app\> completion bash          Output Bash completion script
  \<app\> completion zsh           Output Zsh completion script
  eval "$(\<app\> completion bash)"  Enable completions

## Options

| Option | Description |
| --- | --- |
| `--install` | Auto-install the completion script to the per-shell XDG path (default: false; env: DOCGEN_INSTALL) |
| `--help, -h` | Display this help message and exit |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--log-level, -l LOG_LEVEL` | Log verbosity for producer operations (error \| info \| debug) (env: DOCGEN_LOG_LEVEL) |
| `--config, -c CONFIG` | Path to an alternate configuration file (env: DOCPROD_CONFIG) |
| `--token, -t TOKEN` | API authentication token (redacted in diagnostics) (env: DOCGEN_TOKEN; sensitive value) |
| `--profile, -P PROFILE` | Documentation profile to render (default: default; env: DOCGEN_PROFILE) |
| `--use-legacy-cache` | Render using the pre-1.1 cache layout (default: false; env: DOCGEN_USE_LEGACY_CACHE; deprecated: the cache layout is always current since 1.1; drop the flag) |

## Arguments

| Argument | Description |
| --- | --- |
| `shell` | Shell to generate completions for (auto-detected when omitted) |

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_INSTALL` | Read as the fallback value for `--install`. |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo serve`](doc_producer_demo-serve.md)
- [`doc_producer_demo collect`](doc_producer_demo-collect.md)
- [`doc_producer_demo sync`](doc_producer_demo-sync.md)
- [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md)
- [`doc_producer_demo help`](doc_producer_demo-help.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
