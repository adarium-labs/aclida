# Feature: package_manager_app — production-like package manager CLI

End-to-end scenarios for `package_manager_app` (program name `pkg`, run by
`tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges standard error
into the output.

The sub-command option `install --version` shadows the built-in version flag
inside `install` (KI-024).

## Scenario: without a command the root handler prints an overview

- When I run `./bin/package_manager_app`
- Then I get no error
- And the output contains `pkg - A package manager for Ada libraries`
- And the output contains `Usage: pkg <command> [options] [args]`
- And the output contains `Run 'pkg <command> --help' for command help.`

## Scenario: install a package

- When I run `./bin/package_manager_app install aunit`
- Then I get no error
- And the output is

```
Resolving dependencies...
Installing aunit...
Successfully installed aunit
```

## Scenario: the global verbose and quiet flags change the install output

- When I run `./bin/package_manager_app install aunit --verbose`
- Then the output contains `  Checking aunit...`
- When I run `./bin/package_manager_app -v install aunit`
- Then the output contains `  Checking aunit...`
- When I run `./bin/package_manager_app install aunit --quiet`
- Then the output does not contain `Resolving dependencies...`
- And the output contains `Successfully installed aunit`

## Scenario: install as a dev dependency

- When I run `./bin/package_manager_app install gnatcoll --dev`
- Then I get no error
- And the output contains `Successfully installed gnatcoll as a dev dependency`
- When I run `./bin/package_manager_app install gnatcoll`
- Then the output does not contain `dev dependency`

## Scenario: install --no-dev reads the flag value

`--no-dev` sets the dev flag to false; the handler must read the value, so the
"dev dependency" suffix is absent.

- When I run `./bin/package_manager_app install gnatcoll --no-dev`
- Then I get no error
- And the output contains `Successfully installed gnatcoll`
- And the output does not contain `as a dev dependency`

## Scenario: remove a package

- When I run `./bin/package_manager_app remove aunit`
- Then I get no error
- And the output contains `Removing aunit...`
- And the output contains `Successfully removed aunit`

## Scenario: a missing required package argument is a usage error

- When I run `sh -c "./bin/package_manager_app install; echo exit: $?"`
- Then the output is
```
error: the argument '<package>' is required
  |
  | pkg install
  |            ^
exit: 2
```
- When I run `sh -c "./bin/package_manager_app remove; echo exit: $?"`
- Then the output contains `error: the argument '<package>' is required`
- And the output contains `exit: 2`

## Scenario: the install --version option shadows the built-in version flag (KI-024)

Inside `install`, `--version` is the user option: it takes a value and selects
the version to install. It never prints the application version.

- When I run `./bin/package_manager_app install gnatcoll --version=2.0`
- Then I get no error
- And the output is
```
Resolving dependencies...
Installing gnatcoll@2.0...
Successfully installed gnatcoll
```
- And the output does not contain `pkg 1.0.0`
- When I run `./bin/package_manager_app install gnatcoll --version 2.0`
- Then the output contains `Installing gnatcoll@2.0...`
- When I run `sh -c "./bin/package_manager_app install --version=2.0; echo exit: $?"`
- Then the output contains `error: the argument '<package>' is required`
- And the output does not contain `pkg 1.0.0`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/package_manager_app install gnatcoll --version; echo exit: $?"`
- Then the output contains `error: option '--version' requires a value`
- And the output contains `= help: write a value after '--version'`
- And the output contains `exit: 2`

## Scenario: search with a limit, in both spellings

- When I run `./bin/package_manager_app search json --limit 5`
- Then I get no error
- And the output contains `Searching for 'json'...`
- And the output contains `json-ada (0.1.0)`
- And the output contains `  JSON parser for Ada`
- And the output contains `Found 1 package(s).`
- When I run `./bin/package_manager_app search json --limit=5`
- Then the output contains `json-ada (0.1.0)`

## Scenario: the limit caps the number of results

- When I run `./bin/package_manager_app search a --limit 1`
- Then I get no error
- And the output contains `aunit (26.0.0)`
- And the output does not contain `gnatcoll (24.0.0)`

## Scenario: a limit outside 1 .. 100 is a validation error

- When I run `sh -c "./bin/package_manager_app search json --limit 0; echo exit: $?"`
- Then the output is
```
error: value '0' is not an integer in the range 1 .. 100
  |
  | pkg search json --limit 0
  |                 ------- ^
exit: 2
```
- When I run `sh -c "./bin/package_manager_app search json --limit abc; echo exit: $?"`
- Then the output contains `error: value 'abc' is not an integer in the range 1 .. 100`
- And the output contains `exit: 2`

## Scenario: search results in JSON

The output is the JSON document alone: no progress line, no comma after the
last element.

- When I run `./bin/package_manager_app search json --json`
- Then I get no error
- And the output is

```
{"results": [
  {"name": "json-ada", "version": "0.1.0", "description": "JSON parser for Ada"}
]}
```

- When I run `./bin/package_manager_app search a --json --limit 2`
- Then the output is

```
{"results": [
  {"name": "aunit", "version": "26.0.0", "description": "Ada unit testing framework"},
  {"name": "gnatcoll", "version": "24.0.0", "description": "GNAT component collection"}
]}
```

- When I run `./bin/package_manager_app search nothing --json`
- Then the output is

```
{"results": [
]}
```

## Scenario: list the available and the installed packages

- When I run `./bin/package_manager_app list`
- Then I get no error
- And the output contains `Available packages:`
- And the output contains `  aunit 26.0.0`
- And the output contains `  xmlada 24.0.0`
- When I run `./bin/package_manager_app list --installed`
- Then the output is

```
Installed packages:

  aunit 26.0.0
  gnatcoll 24.0.0
  xmlada 24.0.0
```

## Scenario: list in JSON

- When I run `./bin/package_manager_app list --json`
- Then I get no error
- And the output contains `{"packages": [`
- And the output contains `  {"name": "aunit", "version": "26.0.0"},`
- And the output contains `  {"name": "xmlada", "version": "24.0.0"}`
- And the output contains `]}`
- When I run `./bin/package_manager_app list --installed --json`
- Then the output is

```
{"packages": [
  {"name": "aunit", "version": "26.0.0"},
  {"name": "gnatcoll", "version": "24.0.0"},
  {"name": "xmlada", "version": "24.0.0"}
]}
```

## Scenario: package information in text and in JSON

- When I run `./bin/package_manager_app info gnatcoll`
- Then I get no error
- And the output contains `Name:        gnatcoll`
- And the output contains `Version:     24.0.0`
- And the output contains `Description: GNAT component collection`
- When I run `./bin/package_manager_app info gnatcoll --json`
- Then the output contains `  "name": "gnatcoll",`
- And the output contains `  "maintainers": ["ada@example.com"]`
- When I run `./bin/package_manager_app --json info aunit`
- Then the output contains `  "version": "26.0.0",`

## Scenario: information on an unknown package is reported through Report_Error

ADR-0030: the diagnostic points at the package argument on standard error and
the run exits with the root usage code.

- When I run `sh -c "./bin/package_manager_app info nope; echo exit: $?"`
- Then the output contains
```
error: package 'nope' not found
  |
  | pkg info nope
  |          ^^^^
```
- And the output contains `exit: 2`

## Scenario: update the package index

- When I run `./bin/package_manager_app update`
- Then I get no error
- And the output contains `Updating package index...`
- And the output contains `Package index updated successfully.`
- And the output contains `6 packages available.`
- When I run `./bin/package_manager_app --verbose update`
- Then the output contains `  Fetching from https://alire.ada.dev/index/...`
- When I run `./bin/package_manager_app --quiet update`
- Then the output does not contain `Updating package index...`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/package_manager_app bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `= help: to list the commands, run 'pkg --help'`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/package_manager_app instal aunit; echo exit: $?"`
- Then the output contains `error: unknown command 'instal'`
- And the output contains `= help: a similar command exists: 'install'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/package_manager_app --version`
- Then the output is `pkg 1.0.0`

## Scenario: the help shows categories, global options and the epilogue

- When I run `./bin/package_manager_app --help`
- Then I get no error
- And the output contains `Usage: pkg [OPTIONS] [COMMAND]`
- And the output contains `Format Options`
- And the output contains `--[no-]json`
- And the output contains `-v, --[no-]verbose`
- And the output contains `-q, --[no-]quiet`
- And the output contains `Discovery Commands`
- And the output contains `Package Commands`
- And the output does not contain `Package Commands:`
- And the output contains `pkg search json --limit=5`
- And the output contains `For more information, visit: https://example.com/pkg/docs`

## Scenario: sub-command help shows its argument and options

- When I run `./bin/package_manager_app install --help`
- Then I get no error
- And the output contains `Usage: pkg install [OPTIONS] <package>`
- And the output contains `<package>`
- And the output contains `--[no-]dev`
- When I run `./bin/package_manager_app search --help`
- Then the output contains `Usage: pkg search [OPTIONS] <query>`
- And the output contains `-l, --limit <LIMIT>`
