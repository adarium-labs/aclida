<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `showcase_app remove`

## Usage

```
showcase_app remove [OPTIONS] <PACKAGES>...
```

## Description

Remove one or more installed packages

## Options

| Option | Description |
| --- | --- |
| `--[no-]force, -F` | Skip confirmation and ignore dependents (default: false; env: SHOWCASE\_FORCE) |
| `--[no-]dry-run, -n` | Print the plan without removing anything (default: false; env: SHOWCASE\_DRY\_RUN) |
| `--help, -h` | Display this help message and exit |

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
| `packages` | One or more packages to remove (required; variadic; kind: string; env: SHOWCASE\_PACKAGES) |

## Constraints

- At most one of `--verbose`, `--quiet` may be given.
- `legacy-cache`: When `--use-cache` is given, `--quiet` must not be given. (warning) Reported as: --use-cache is deprecated and is ignored together with --quiet
- Exactly one of `remove --force`, `remove --dry-run` must be given.

## Environment

| Variable | Effect |
| --- | --- |
| `SHOWCASE_MIRROR_URL` | Optional mirror used when the primary registry is unreachable (kind: string; default: https://mirror.example/aclida) |
| `SHOWCASE_NO_COLOR` | If set (any value), disable coloured output (kind: boolean\_presence; allowed: non-empty =\> false, empty/unset =\> true; case-insensitive; presence-mode: setting the variable, whatever its value, means false) |
| `SHOWCASE_FORCE` | Read as the fallback value for `--force`. |
| `SHOWCASE_DRY_RUN` | Read as the fallback value for `--dry-run`. |
| `SHOWCASE_PACKAGES` | Read as the fallback value for `packages`. |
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
| 66 | Package not found (EX\_NOINPUT) |

## See also

- [`showcase_app`](showcase_app.md)
- [`showcase_app install`](showcase_app-install.md)
- [`showcase_app config`](showcase_app-config.md)
- [`showcase_app tag`](showcase_app-tag.md)
- [`showcase_app stats`](showcase_app-stats.md)
- [`showcase_app concepts`](showcase_app-concepts.md)
- [`showcase_app recipes`](showcase_app-recipes.md)
- [`showcase_app shortcut`](showcase_app-shortcut.md)
- [`showcase_app help`](showcase_app-help.md)
- [`showcase_app version`](showcase_app-version.md)
- [`showcase_app completion`](showcase_app-completion.md)
