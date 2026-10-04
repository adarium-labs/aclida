<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo sync`

## Usage

```
doc_producer_demo sync [OPTIONS]
```

## Description

Synchronise document sources with the remote registry

## Options

| Option | Description |
| --- | --- |
| `--[no-]dry-run, -n` | Report the sync plan without transferring anything (default: false; env: DOCGEN\_DRY\_RUN) |
| `--help, -h` | Display this help message and exit |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--log-level, -l LOG_LEVEL` | Log verbosity for producer operations (error \| info \| debug) (env: DOCGEN\_LOG\_LEVEL) |
| `--config, -c CONFIG` | Path to an alternate configuration file (env: DOCPROD\_CONFIG) |
| `--token, -t TOKEN` | API authentication token (redacted in diagnostics) (env: DOCGEN\_TOKEN; sensitive value) |
| `--profile, -P PROFILE` | Documentation profile to render (default: default; env: DOCGEN\_PROFILE) |
| `--[no-]use-legacy-cache` | Render using the pre-1.1 cache layout (default: false; env: DOCGEN\_USE\_LEGACY\_CACHE; deprecated: the cache layout is always current since 1.1; drop the flag) |

## Constraints

- `--config` and `--profile` must be given together or not at all.

## Environment

| Variable | Effect |
| --- | --- |
| `DOCPROD_SYNC_TOKEN` | Credential presented to the remote registry (required; kind: string; sensitive value; empty values allowed) |
| `DOCGEN_DRY_RUN` | Read as the fallback value for `--dry-run`. |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |

**Output options**
Settings that control how documentation is produced.

| Variable | Effect |
| --- | --- |
| `DOCPROD_REGION` | Region of the remote registry (kind: string; default: eu) |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo serve`](doc_producer_demo-serve.md)
- [`doc_producer_demo collect`](doc_producer_demo-collect.md)
- [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md)
- [`doc_producer_demo help`](doc_producer_demo-help.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
- [`doc_producer_demo completion`](doc_producer_demo-completion.md)
