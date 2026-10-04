<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `showcase_app tag`

## Usage

```
showcase_app tag [OPTIONS] <TAGNAME> [FORMAT]
```

## Description

Apply a typed label to a build artefact

## Options

| Option | Description |
| --- | --- |
| `--help, -h` | Display this help message and exit |

**Network options**
Settings that affect remote connectivity.

| Option | Description |
| --- | --- |
| `--checksum, -C CHECKSUM` | CRC-32 of the tagged artefact (required; allowed: \[0 .. 4294967295\]; env: SHOWCASE\_CHECKSUM) |

**Output options**
Settings that affect how results are rendered.

| Option | Description |
| --- | --- |
| `--ratio, -r RATIO` | Completion ratio (default: 0.5; allowed: \[0 .. 1\]; env: SHOWCASE\_RATIO) |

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
| `tag-name` | Tag identifier — lowercase ASCII, prefix 'svc-' (required; kind: string; allowed: \[length 3 .. 32; allowed characters: lower-alphanumeric + \['-'\]; starts with 'svc-'\]; env: SHOWCASE\_TAG\_NAME) |

**Output options**
Settings that affect how results are rendered.

| Argument | Description |
| --- | --- |
| `format` | Rendering format for the printed tag (kind: enumeration; default: text; case-insensitive; env: SHOWCASE\_FORMAT) |

Allowed values for `format`:

- `text` — Human-readable plain text
- `json` — Machine-readable JSON document
- `yaml` (aliases: `yml`)

## Constraints

- At most one of `--verbose`, `--quiet` may be given.
- `legacy-cache`: When `--use-cache` is given, `--quiet` must not be given. (warning) Reported as: --use-cache is deprecated and is ignored together with --quiet
- `tag --ratio` implies `tag --checksum`.

## Environment

| Variable | Effect |
| --- | --- |
| `SHOWCASE_MIRROR_URL` | Optional mirror used when the primary registry is unreachable (kind: string; default: https://mirror.example/aclida) |
| `SHOWCASE_NO_COLOR` | If set (any value), disable coloured output (kind: boolean\_presence; allowed: non-empty =\> false, empty/unset =\> true; case-insensitive; presence-mode: setting the variable, whatever its value, means false) |
| `SHOWCASE_CHECKSUM` | Read as the fallback value for `--checksum`. |
| `SHOWCASE_RATIO` | Read as the fallback value for `--ratio`. |
| `SHOWCASE_TAG_NAME` | Read as the fallback value for `tag-name`. |
| `SHOWCASE_FORMAT` | Read as the fallback value for `format`. |
| `SHOWCASE_VERBOSE` | Read as the fallback value for `--verbose`. |
| `SHOWCASE_QUIET` | Read as the fallback value for `--quiet`. |
| `SHOWCASE_DEBUG` | Read as the fallback value for `--debug`. |
| `SHOWCASE_USE_CACHE` | Read as the fallback value for `--use-cache`. |
| `SHOWCASE_CONFIG` | Read as the fallback value for `--config-file`. |

## See also

- [`showcase_app`](showcase_app.md)
- [`showcase_app install`](showcase_app-install.md)
- [`showcase_app remove`](showcase_app-remove.md)
- [`showcase_app config`](showcase_app-config.md)
- [`showcase_app stats`](showcase_app-stats.md)
- [`showcase_app concepts`](showcase_app-concepts.md)
- [`showcase_app recipes`](showcase_app-recipes.md)
- [`showcase_app shortcut`](showcase_app-shortcut.md)
- [`showcase_app help`](showcase_app-help.md)
- [`showcase_app version`](showcase_app-version.md)
- [`showcase_app completion`](showcase_app-completion.md)
