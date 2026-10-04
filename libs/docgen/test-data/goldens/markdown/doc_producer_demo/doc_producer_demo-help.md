<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo help`

## Usage

```
doc_producer_demo help [COMMAND]...
```

## Description

Display help information for any command.

## Options

| Option | Description |
| --- | --- |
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
| `command` | Command path to show help for (variadic; kind: string; env: DOCGEN\_COMMAND) |

## Constraints

- `--config` and `--profile` must be given together or not at all.

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_COMMAND` | Read as the fallback value for `command`. |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |

## Examples

| Example | Description |
| --- | --- |
| `doc_producer_demo help` | Show the help of the program |
| `doc_producer_demo help COMMAND` | Show the help of a command |
| `doc_producer_demo help COMMAND SUBCOMMAND` | Show the help of a nested command |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo serve`](doc_producer_demo-serve.md)
- [`doc_producer_demo collect`](doc_producer_demo-collect.md)
- [`doc_producer_demo sync`](doc_producer_demo-sync.md)
- [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
- [`doc_producer_demo completion`](doc_producer_demo-completion.md)
