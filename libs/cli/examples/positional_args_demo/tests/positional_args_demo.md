# Feature: positional_args_demo — string, enum, integer and variadic positionals

End-to-end scenarios for `positional_args_demo` (program name `converter`,
run by `tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges
standard error into the output.

A positional whose value fails conversion is also reported with a spurious
arity line (KI-023): only the conversion line and the exit code are checked.

## Scenario: without a command the root handler lists the sub-commands

- When I run `./bin/positional_args_demo`
- Then I get no error
- And the output contains `Usage: converter convert <input> <output> <format> [workers]`
- And the output contains `Usage: converter archive <output> <sources...>`

## Scenario: convert with the three required positionals uses the default workers

- When I run `./bin/positional_args_demo convert input.txt output.bin binary`
- Then I get no error
- And the output contains `Converting input.txt -> output.bin`
- And the output contains `Format:  BINARY`
- And the output contains `Workers: 1`

## Scenario: convert with all four positionals

- When I run `./bin/positional_args_demo convert input.txt output.json json 4`
- Then I get no error
- And the output contains `Value:       input.txt`
- And the output contains `Value:       output.json`
- And the output contains `Value:       4`
- And the output contains `Converting input.txt -> output.json`
- And the output contains `Format:  JSON`
- And the output contains `Workers: 4`

## Scenario: the worker count accepts the upper bound of its range

- When I run `./bin/positional_args_demo convert input.txt output.csv csv 16`
- Then I get no error
- And the output contains `Format:  CSV`
- And the output contains `Workers: 16`

## Scenario: the enum positional is case-insensitive

- When I run `./bin/positional_args_demo convert a b CSV`
- Then I get no error
- And the output contains `Format:  CSV`

## Scenario: an unknown format is rejected with the allowed values

- When I run `sh -c "./bin/positional_args_demo convert a.txt b.txt yaml; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `format: Invalid enumeration value: 'yaml'. Valid values are: text, binary, csv, json`
- And the output contains `exit: 2`
- And the output does not contain `Converting`

## Scenario: a worker count out of range is rejected

- When I run `sh -c "./bin/positional_args_demo convert a b csv 17; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `workers: Invalid integer value: '17'. Expected value in range 1 .. 16`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/positional_args_demo convert a b csv 0; echo exit: $?"`
- Then the output contains `workers: Invalid integer value: '0'. Expected value in range 1 .. 16`
- And the output contains `exit: 2`

## Scenario: a missing required positional is rejected

- When I run `sh -c "./bin/positional_args_demo convert a b; echo exit: $?"`
- Then the output contains `format: expected exactly 1 value, got 0`
- And the output contains `exit: 2`

## Scenario: a surplus argument is rejected

- When I run `sh -c "./bin/positional_args_demo convert a b text 1 extra; echo exit: $?"`
- Then the output contains `Error: Unexpected argument 'extra'.`
- And the output contains `exit: 2`

## Scenario: archive collects every variadic source in order

- When I run `./bin/positional_args_demo archive out.tar file1.txt file2.txt`
- Then I get no error
- And the output contains `Creating archive: out.tar`
- And the output contains `[1]  file1.txt`
- And the output contains `[2]  file2.txt`
- And the output contains `  + file1.txt`
- And the output contains `  + file2.txt`

## Scenario: archive requires at least one source

- When I run `sh -c "./bin/positional_args_demo archive out.tar; echo exit: $?"`
- Then the output contains `sources: requires at least 1 value`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/positional_args_demo archive; echo exit: $?"`
- Then the output contains `output: expected exactly 1 value, got 0`
- And the output contains `sources: requires at least 1 value`
- And the output contains `exit: 2`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/positional_args_demo bogus; echo exit: $?"`
- Then the output contains `Error: Unknown command 'bogus'.`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/positional_args_demo --version`
- Then the output is `converter 1.0.0`

## Scenario: the root help lists both sub-commands

- When I run `./bin/positional_args_demo --help`
- Then I get no error
- And the output contains `Usage: converter [OPTIONS] [COMMAND]`
- And the output contains `convert     Convert a file to a different format`
- And the output contains `archive     Create an archive from source files`

## Scenario: the convert help shows the positionals, required and optional

- When I run `./bin/positional_args_demo convert --help`
- Then I get no error
- And the output contains `Usage: converter convert [OPTIONS] <input> <output> <format> [workers]`
- And the output contains `Allowed: text, binary, csv, json`
- And the output contains `[default: 1] Allowed: [1 .. 16]`

## Scenario: the archive help shows the variadic argument

Only the prefix is checked: the variadic indicator follows (`…`).

- When I run `./bin/positional_args_demo archive --help`
- Then I get no error
- And the output contains `Usage: converter archive [OPTIONS] <output> <sources`
- And the output contains `(required, 1 or more values)`
