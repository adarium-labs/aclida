<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `showcase_app install`

## Usage

```
showcase_app install [OPTIONS] <PACKAGE>
```

## Description

Install a package from the registry

## Options

| Option | Description |
| --- | --- |
| `--help, -h` | Display this help message and exit |

**Network options:**
Settings that affect remote connectivity.

| Option | Description |
| --- | --- |
| `--port, -p PORT` | Server port (default: 8443; allowed: [1 .. 65535]; env: SHOWCASE_PORT) |
| `--timeout, -t TIMEOUT` | Connect timeout in seconds (default: 3.00000E+01; allowed: [1.00000E-01 .. 3.60000E+03]; env: SHOWCASE_TIMEOUT) |
| `--host, -H HOST` | Registry hostname (default: registry.local; env: SHOWCASE_HOST) |
| `--token, -T TOKEN` | API authentication token (env: SHOWCASE_TOKEN; sensitive value) |

**Output options:**
Settings that affect how results are rendered.

| Option | Description |
| --- | --- |
| `--format, -f FORMAT` | Result output format (default: text; env: SHOWCASE_FORMAT) |
| `--tag, -g TAG...` | Additional tag (may be repeated) (repeatable; env: SHOWCASE_TAG) |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--verbose, -v` | Enable verbose diagnostics (default: false; env: SHOWCASE_VERBOSE) |
| `--quiet, -q` | Suppress all non-error output (default: false; env: SHOWCASE_QUIET) |
| `--debug, -d` | Increase debug verbosity (repeat for more) (repeatable; default: false; env: SHOWCASE_DEBUG) |
| `-u` | Useless flag to show deprecation without description (default: false; deprecated) |
| `--use-cache` | Use the on-disk cache (default: true; env: SHOWCASE_USE_CACHE; deprecated: on by default since 0.4.0 drop the flag) |
| `--config-file, -c CONFIG_FILE` | Path to an alternate configuration file (env: SHOWCASE_CONFIG) |

## Arguments

| Argument | Description |
| --- | --- |
| `package` | Package name to install (required) |

## Environment

| Variable | Effect |
| --- | --- |
| `SHOWCASE_MIRROR_URL` | Optional mirror used when the primary registry is unreachable (default: https://mirror.example/aclida) |
| `SHOWCASE_NO_COLOR` | If set (any value), disable coloured output (allowed: non-empty =\> false, empty/unset =\> true) |
| `SHOWCASE_PORT` | Read as the fallback value for `--port`. |
| `SHOWCASE_TIMEOUT` | Read as the fallback value for `--timeout`. |
| `SHOWCASE_HOST` | Read as the fallback value for `--host`. |
| `SHOWCASE_FORMAT` | Read as the fallback value for `--format`. |
| `SHOWCASE_TOKEN` | Read as the fallback value for `--token`. |
| `SHOWCASE_TAG` | Read as the fallback value for `--tag`. |
| `SHOWCASE_VERBOSE` | Read as the fallback value for `--verbose`. |
| `SHOWCASE_QUIET` | Read as the fallback value for `--quiet`. |
| `SHOWCASE_DEBUG` | Read as the fallback value for `--debug`. |
| `SHOWCASE_USE_CACHE` | Read as the fallback value for `--use-cache`. |
| `SHOWCASE_CONFIG` | Read as the fallback value for `--config-file`. |

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 64 | Usage error (EX\_USAGE) |
| 69 | Registry unavailable (EX\_UNAVAILABLE) |

## See also

- [`showcase_app`](showcase_app.md)
- [`showcase_app remove`](showcase_app-remove.md)
- [`showcase_app config`](showcase_app-config.md)
- [`showcase_app tag`](showcase_app-tag.md)
- [`showcase_app stats`](showcase_app-stats.md)
- [`showcase_app concepts`](showcase_app-concepts.md)
- [`showcase_app recipes`](showcase_app-recipes.md)
- [`showcase_app shortcut`](showcase_app-shortcut.md)
- [`showcase_app help`](showcase_app-help.md)
- [`showcase_app version`](showcase_app-version.md)
- [`showcase_app completion`](showcase_app-completion.md)
