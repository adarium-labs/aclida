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

**Network options**
Settings that affect remote connectivity.

| Option | Description |
| --- | --- |
| `--port, -p PORT` | Server port (default: 8443; allowed: \[1 .. 65535\]; env: SHOWCASE\_PORT) |
| `--timeout, -t TIMEOUT` | Connect timeout in seconds (default: 30; allowed: \[0.1 .. 3600\]; env: SHOWCASE\_TIMEOUT) |
| `--host, -H HOST` | Registry hostname (default: registry.local; env: SHOWCASE\_HOST) |
| `--token, -T TOKEN` | API authentication token (env: SHOWCASE\_TOKEN; sensitive value) |

**Output options**
Settings that affect how results are rendered.

| Option | Description |
| --- | --- |
| `--format, -f FORMAT` | Result output format (default: text; case-insensitive; env: SHOWCASE\_FORMAT) |
| `--tag, -g TAG...` | Additional tag (may be repeated) (repeatable; env: SHOWCASE\_TAG) |

Allowed values for `--format`:

- `text` — Human-readable plain text
- `json` — Machine-readable JSON document
- `yaml` (aliases: `yml`)

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--[no-]verbose, -v` | Enable verbose diagnostics (default: false; env: SHOWCASE\_VERBOSE) |
| `--[no-]quiet, -q` | Suppress all non-error output (default: false; env: SHOWCASE\_QUIET) |
| `--debug, -d` | Increase debug verbosity (repeat for more) (repeatable; env: SHOWCASE\_DEBUG) |
| `-u` | Useless flag to show deprecation without description (default: false; deprecated) |
| `--[no-]use-cache` | Use the on-disk cache (default: true; env: SHOWCASE\_USE\_CACHE; deprecated: on by default since 0.4.0 drop the flag) |
| `--config-file, -c CONFIG_FILE` | Path to an alternate configuration file (env: SHOWCASE\_CONFIG) |

## Arguments

| Argument | Description |
| --- | --- |
| `package` | Package name to install (required; kind: string; env: SHOWCASE\_PACKAGE) |

## Constraints

- At most one of `--verbose`, `--quiet` may be given.
- `legacy-cache`: When `--use-cache` is given, `--quiet` must not be given. (warning) Reported as: --use-cache is deprecated and is ignored together with --quiet
- When `install --format` is `json`, `install --token` must be given.
- When `install --port` is given and `install --port` is less than `1024`, `--use-cache` must not be given.
- `install --token` requires `install --host` and `install --port`.
- `install --timeout` conflicts with `--use-cache`.

## Environment

| Variable | Effect |
| --- | --- |
| `SHOWCASE_MIRROR_URL` | Optional mirror used when the primary registry is unreachable (kind: string; default: https://mirror.example/aclida) |
| `SHOWCASE_NO_COLOR` | If set (any value), disable coloured output (kind: boolean\_presence; allowed: non-empty =\> false, empty/unset =\> true; case-insensitive; presence-mode: setting the variable, whatever its value, means false) |
| `SHOWCASE_PORT` | Read as the fallback value for `--port`. |
| `SHOWCASE_TIMEOUT` | Read as the fallback value for `--timeout`. |
| `SHOWCASE_HOST` | Read as the fallback value for `--host`. |
| `SHOWCASE_FORMAT` | Read as the fallback value for `--format`. |
| `SHOWCASE_TOKEN` | Read as the fallback value for `--token`. |
| `SHOWCASE_TAG` | Read as the fallback value for `--tag`. |
| `SHOWCASE_PACKAGE` | Read as the fallback value for `package`. |
| `SHOWCASE_VERBOSE` | Read as the fallback value for `--verbose`. |
| `SHOWCASE_QUIET` | Read as the fallback value for `--quiet`. |
| `SHOWCASE_DEBUG` | Read as the fallback value for `--debug`. |
| `SHOWCASE_USE_CACHE` | Read as the fallback value for `--use-cache`. |
| `SHOWCASE_CONFIG` | Read as the fallback value for `--config-file`. |

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | General failure |
| 2 | Usage error |
| 3 | Internal error |
| 4 | Rejected by a hook |
| 69 | Registry unavailable (EX\_UNAVAILABLE) |

## History

The install command first appeared in showcase\_app 0.1.0.

## Bugs

Report bugs at https://example.com/showcase\_app/issues.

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
