<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `showcase_app`

Showcase of every Aclida CLI feature

Version 0.1.0

Authors: Aclida Contributors, Aclida Showcase Team

Contact: Aclida maintainers <maintainers@example.com>, <https://example.com/showcase_app>

## Usage

```
showcase_app [COMMAND] [OPTIONS]
```

## Description

showcase\_app is a synthetic command-line tool whose only purpose is to
exercise every public feature of the Aclida CLI framework in a single example.

## Options

| Option | Description |
| --- | --- |
| `--debug, -d` | Increase debug verbosity (repeat for more) (repeatable; env: SHOWCASE\_DEBUG) |
| `--[no-]use-cache` | Use the on-disk cache (default: true; env: SHOWCASE\_USE\_CACHE; deprecated: on by default since 0.4.0 drop the flag) |
| `--help, -h` | Display this help message and exit |
| `--version, -V` | Display version information and exit |

**Output options**
Settings that affect how results are rendered.

| Option | Description |
| --- | --- |
| `--[no-]verbose, -v` | Enable verbose diagnostics (default: false; env: SHOWCASE\_VERBOSE) |
| `--[no-]quiet, -q` | Suppress all non-error output (default: false; env: SHOWCASE\_QUIET) |
| `-u` | Useless flag to show deprecation without description (default: false; deprecated) |
| `--config-file, -c CONFIG_FILE` | Path to an alternate configuration file (env: SHOWCASE\_CONFIG) |

## Constraints

- At most one of `--verbose`, `--quiet` may be given.
- `legacy-cache`: When `--use-cache` is given, `--quiet` must not be given. (warning) Reported as: --use-cache is deprecated and is ignored together with --quiet

## Commands

| Command | Description |
| --- | --- |
| [`showcase_app concepts`](showcase_app-concepts.md) | Background reading on the domain model (topic) |
| [`showcase_app recipes`](showcase_app-recipes.md) | Step-by-step task walkthroughs (topic) |
| [`showcase_app shortcut`](showcase_app-shortcut.md) | Manage argv token expansion shortcuts |
| [`showcase_app help`](showcase_app-help.md) | Display help for a command |
| [`showcase_app version`](showcase_app-version.md) | Display version information |
| [`showcase_app completion`](showcase_app-completion.md) | Generate shell completion scripts |

**Lifecycle commands**
Install, remove and configure packages.

| Command | Description |
| --- | --- |
| [`showcase_app install`](showcase_app-install.md) | Install a package from the registry |
| [`showcase_app remove`](showcase_app-remove.md) | Remove one or more installed packages |
| [`showcase_app config`](showcase_app-config.md) | Inspect or modify configuration keys |

**Diagnostic commands**
Introspect, tag and inspect packages.

| Command | Description |
| --- | --- |
| [`showcase_app tag`](showcase_app-tag.md) | Apply a typed label to a build artefact |
| [`showcase_app stats`](showcase_app-stats.md) | Show filesystem statistics for one or more paths |

## Shortcuts

Shortcut providers, consulted in this order: `showcase_app.static`.

**Provider `showcase_app.static`**

| Alias | Expansion |
| --- | --- |
| `cg` | `showcase_app config get` |
| `set-host` | `showcase_app config set host` |

## Environment

| Variable | Effect |
| --- | --- |
| `SHOWCASE_MIRROR_URL` | Optional mirror used when the primary registry is unreachable (kind: string; default: https://mirror.example/aclida) |
| `SHOWCASE_NO_COLOR` | If set (any value), disable coloured output (kind: boolean\_presence; allowed: non-empty =\> false, empty/unset =\> true; case-insensitive; presence-mode: setting the variable, whatever its value, means false) |
| `SHOWCASE_VERBOSE` | Read as the fallback value for `--verbose`. |
| `SHOWCASE_QUIET` | Read as the fallback value for `--quiet`. |
| `SHOWCASE_DEBUG` | Read as the fallback value for `--debug`. |
| `SHOWCASE_USE_CACHE` | Read as the fallback value for `--use-cache`. |
| `SHOWCASE_CONFIG` | Read as the fallback value for `--config-file`. |
| `SHOWCASE_INTERNAL` |  |

## Files

- `$XDG_CONFIG_HOME/showcase_app/config.toml`: Default configuration read at start-up (override with --config-file)

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 1 | General failure |
| 2 | Usage error |
| 3 | Internal error |
| 4 | Rejected by a hook |

## Standards

Utility argument syntax follows POSIX.1-2017 sections 12.1 and 12.2.

## Notes

Examples:
  showcase\_app install ada --port 8443 --host repo.example.com --format json --token s3cr3t
  showcase\_app remove pkg-a pkg-b --force
  showcase\_app config set database.url postgres://db.example/aclida
  showcase\_app tag svc-backend --ratio 0.75 --checksum 0xDEADBEEF json
  SHOWCASE\_HOST=repo.local showcase\_app install ada

Documentation: https://example.com/showcase\_app

## DIAGNOSTICS

Errors name the offending argument and point at it on the command line; usage errors exit 2.

## Metadata

| Name | Value |
| --- | --- |
| `homepage` | https://example.com/showcase\_app |
| `license` | Apache-2.0 WITH LLVM-exception |

## License

Apache License 2.0 with LLVM Exception (`Apache-2.0 WITH LLVM-exception`), <https://spdx.org/licenses/LLVM-exception.html>

## See also

- `aclida(7)`
