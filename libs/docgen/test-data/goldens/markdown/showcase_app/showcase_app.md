<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `showcase_app`

Showcase of every Aclida CLI feature

Version 0.1.0

Authors: Aclida Contributors, Aclida Showcase Team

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

## Environment

| Variable | Effect |
| --- | --- |
| `SHOWCASE_MIRROR_URL` | Optional mirror used when the primary registry is unreachable (default: https://mirror.example/aclida) |
| `SHOWCASE_NO_COLOR` | If set (any value), disable coloured output (allowed: non-empty =\> false, empty/unset =\> true) |
| `SHOWCASE_VERBOSE` | Read as the fallback value for `--verbose`. |
| `SHOWCASE_QUIET` | Read as the fallback value for `--quiet`. |
| `SHOWCASE_DEBUG` | Read as the fallback value for `--debug`. |
| `SHOWCASE_USE_CACHE` | Read as the fallback value for `--use-cache`. |
| `SHOWCASE_CONFIG` | Read as the fallback value for `--config-file`. |
| `SHOWCASE_INTERNAL` |  |

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Success |
| 2 | Usage error |
