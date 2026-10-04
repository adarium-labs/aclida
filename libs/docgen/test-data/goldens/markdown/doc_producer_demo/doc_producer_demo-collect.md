<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo collect`

## Usage

```
doc_producer_demo collect [OPTIONS] <PATHS>...
```

## Description

Gather document sources for rendering

## Options

| Option | Description |
| --- | --- |
| `--exclude, -x EXCLUDE...` | Glob to exclude (may be repeated or listed, e.g. --exclude '\*.tmp;\*.bak') (repeatable; values separated by ',' or ';'; default: \*.tmp, \*.bak; env: DOCGEN\_EXCLUDE) |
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
| `paths` | Files or directories to gather (one or more) (required; variadic; kind: string; env: DOCGEN\_PATHS) |

## Constraints

- `--config` and `--profile` must be given together or not at all.

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_EXCLUDE` | Read as the fallback value for `--exclude`. |
| `DOCGEN_PATHS` | Read as the fallback value for `paths`. |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo serve`](doc_producer_demo-serve.md)
- [`doc_producer_demo sync`](doc_producer_demo-sync.md)
- [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md)
- [`doc_producer_demo help`](doc_producer_demo-help.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
- [`doc_producer_demo completion`](doc_producer_demo-completion.md)
