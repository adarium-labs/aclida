<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo config get`

## Usage

```
doc_producer_demo config get [OPTIONS] <KEY>
```

## Description

Print a configuration value

## Options

| Option | Description |
| --- | --- |
| `--help, -h` | Display this help message and exit |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--store, -s STORE` | Configuration store used by get/set (default: ~/.config/docprod/config.toml; env: DOCGEN\_STORE) |
| `--log-level, -l LOG_LEVEL` | Log verbosity for producer operations (error \| info \| debug) (env: DOCGEN\_LOG\_LEVEL) |
| `--config, -c CONFIG` | Path to an alternate configuration file (env: DOCPROD\_CONFIG) |
| `--token, -t TOKEN` | API authentication token (redacted in diagnostics) (env: DOCGEN\_TOKEN; sensitive value) |
| `--profile, -P PROFILE` | Documentation profile to render (default: default; env: DOCGEN\_PROFILE) |
| `--[no-]use-legacy-cache` | Render using the pre-1.1 cache layout (default: false; env: DOCGEN\_USE\_LEGACY\_CACHE; deprecated: the cache layout is always current since 1.1; drop the flag) |

## Arguments

| Argument | Description |
| --- | --- |
| `key` | Configuration key to read (e.g. render.allow\_tokens) (required; kind: string; env: DOCGEN\_KEY) |

## Constraints

- `--config` and `--profile` must be given together or not at all.

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_KEY` | Read as the fallback value for `key`. |
| `DOCGEN_STORE` | Read as the fallback value for `--store`. |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | General failure |
| 2 | Usage error |
| 3 | Internal error |
| 4 | Rejected by a hook |
| 67 | Key not found (EX\_NOTFOUND) |

## See also

- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo config set`](doc_producer_demo-config-set.md)
