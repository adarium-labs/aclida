<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo help`

## Usage

```
doc_producer_demo help [COMMAND]...
```

## Description

Display help information for any command.
Usage: \<app\> help \[COMMAND...\]

Examples:
  \<app\> help          Show root help
  \<app\> help remote   Show help for 'remote' command
  \<app\> help remote add   Show help for 'remote add' command

## Options

| Option | Description |
| --- | --- |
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
| `command` | Command path to show help for (variadic) |

## Environment

| Variable | Effect |
| --- | --- |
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
- [`doc_producer_demo version`](doc_producer_demo-version.md)
- [`doc_producer_demo completion`](doc_producer_demo-completion.md)
