<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `doc_producer_demo pipeline`

## Usage

```
doc_producer_demo pipeline [OPTIONS]
```

## Description

PIPELINE - how doc\_producer\_demo feeds the doc renderers

doc\_producer\_demo is a documentation producer: its registry exists
to be exported, not read.  Run

```
  doc_producer_demo __dump-registry | aclida-doc --output-dir man/
```

to render one man(7) page per command.  The ROFF layer must survive
these producer-string shapes (escaping golden coverage):
\- a line that starts with a hyphen
.a line that starts with a period
'a line that starts with a single quote
backslashes such as \\mnt\\share and a Windows path C:\\Users\\demo
matched quotes: "aclida-doc" plus one stray 'quote'.

Render contract: docs/requirements/man-pages.sdoc (MAN-PAGE-GEN).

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

## Constraints

- `--config` and `--profile` must be given together or not at all.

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
- [`doc_producer_demo help`](doc_producer_demo-help.md)
- [`doc_producer_demo version`](doc_producer_demo-version.md)
- [`doc_producer_demo completion`](doc_producer_demo-completion.md)
