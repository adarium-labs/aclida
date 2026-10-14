<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo`

Documentation producer reference app (feeds aclida-doc)

Version 0.1.0

Authors: Demo Maintainers, Demo Contributors

## Usage

```
doc_producer_demo [COMMAND] [OPTIONS]
```

## Description

doc\_producer\_demo is a documentation producer: its command registry
exists to be exported, not executed.  Dump it with \_\_dump-registry
and pipe the document into the external aclida-doc renderer to
obtain one man(7) page per command.

Value precedence: command line, then environment, then configuration providers (docprod.site-config; the first provider holding a value wins), then declared defaults.

## Options

| Option | Description |
| --- | --- |
| `--log-level, -l LOG_LEVEL` | Log verbosity for producer operations (error \| info \| debug) (env: DOCGEN\_LOG\_LEVEL) |
| `--config, -c CONFIG` | Path to an alternate configuration file (env: DOCPROD\_CONFIG) |
| `--token, -t TOKEN` | API authentication token (redacted in diagnostics) (env: DOCGEN\_TOKEN; sensitive value) |
| `--[no-]use-legacy-cache` | Render using the pre-1.1 cache layout (default: false; env: DOCGEN\_USE\_LEGACY\_CACHE; deprecated: the cache layout is always current since 1.1; drop the flag) |
| `--help, -h` | Display this help message and exit |
| `--version, -V` | Display version information and exit |

**Output options**
Settings that control how documentation is produced.

| Option | Description |
| --- | --- |
| `--profile, -P PROFILE` | Documentation profile to render (default: default; env: DOCGEN\_PROFILE) |

## Constraints

- `--config` and `--profile` must be given together or not at all.

## Commands

| Command | Description |
| --- | --- |
| [`doc_producer_demo pipeline`](doc_producer_demo-pipeline.md) | How this app feeds the doc renderers (topic) |
| [`doc_producer_demo help`](doc_producer_demo-help.md) | Display help for a command |
| [`doc_producer_demo version`](doc_producer_demo-version.md) | Display version information |
| [`doc_producer_demo completion`](doc_producer_demo-completion.md) | Generate shell completion scripts |

**Lifecycle commands**
Serve documents and manage configuration.

| Command | Description |
| --- | --- |
| [`doc_producer_demo config`](doc_producer_demo-config.md) | Read or update the producer configuration |
| [`doc_producer_demo serve`](doc_producer_demo-serve.md) | Run the demo document server |

**Content commands**
Collect and synchronise document sources.

| Command | Description |
| --- | --- |
| [`doc_producer_demo collect`](doc_producer_demo-collect.md) | Gather document sources for rendering |
| [`doc_producer_demo sync`](doc_producer_demo-sync.md) | Synchronise document sources with the remote registry |

## Environment

| Variable | Effect |
| --- | --- |
| `DOCGEN_LOG_LEVEL` | Read as the fallback value for `--log-level`. |
| `DOCPROD_CONFIG` | Read as the fallback value for `--config`. |
| `DOCGEN_TOKEN` | Read as the fallback value for `--token`. |
| `DOCGEN_PROFILE` | Read as the fallback value for `--profile`. |
| `DOCGEN_USE_LEGACY_CACHE` | Read as the fallback value for `--use-legacy-cache`. |
| `DOCGEN_INTERNAL_CENSUS` |  |

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | General failure |
| 2 | Usage error |
| 3 | Internal error |
| 4 | Rejected by a hook |

## Notes

Examples:
  doc\_producer\_demo \_\_dump-registry \| aclida-doc --output-dir man/
  doc\_producer\_demo config get render.allow\_tokens
  doc\_producer\_demo collect ./out ./man --exclude \*.tmp

Docs: https://aclida.dev/guide/how-to/man-pages
