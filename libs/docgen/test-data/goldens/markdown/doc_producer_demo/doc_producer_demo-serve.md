<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo serve`

## Usage

```
doc_producer_demo serve [OPTIONS] [DOCROOT] [INDEX]
```

## Description

Start a long-lived demo server that hands the rendered documents to
callers.  The server binds to --bind and exits non-zero when the
document store is unavailable (see EXIT STATUS).

## Options

| Option | Description |
| --- | --- |
| `--bind, -b BIND` | Address the demo document server listens on (default: 127.0.0.1; env: DOCGEN\_BIND) |
| `--open[=OPEN]` | Open the index in a browser (a bare --open uses the system browser) (env: DOCGEN\_OPEN) |
| `--title TITLE` | Title of the served document index (default: \<app name\> \<version\>; env: DOCGEN\_TITLE) |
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
| `index` | File name of the served index (kind: string; env: DOCGEN\_INDEX; deprecated: use --title) |

**Output options**
Settings that control how documentation is produced.

| Argument | Description |
| --- | --- |
| `docroot` | Directory the served index is built from (kind: string; default: ./site; env: DOCGEN\_DOCROOT) |

## Constraints

- `--config` and `--profile` must be given together or not at all.
- At least one of `serve --bind`, `serve --open` must be given.

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_BIND` | Read as the fallback value for `--bind`. |
| `DOCGEN_OPEN` | Read as the fallback value for `--open`. |
| `DOCGEN_TITLE` | Read as the fallback value for `--title`. |
| `DOCGEN_DOCROOT` | Read as the fallback value for `docroot`. |
| `DOCGEN_INDEX` | Read as the fallback value for `index`. |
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
| 69 | Document store unavailable (EX\_UNAVAILABLE) |
| 74 | I/O error while writing documents (EX\_IOERR) |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
- [`doc_producer_demo config`](doc_producer_demo-config.md)
- [`doc_producer_demo collect`](doc_producer_demo-collect.md)
- [`doc_producer_demo sync`](doc_producer_demo-sync.md)
- [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md)
- [`doc_producer_demo help`](doc_producer_demo-help.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
- [`doc_producer_demo completion`](doc_producer_demo-completion.md)
