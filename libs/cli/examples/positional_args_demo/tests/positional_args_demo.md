# Feature: positional_args_demo — string, enum, integer and variadic positionals

End-to-end scenarios for `positional_args_demo` (program name `converter`,
run by `tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges
standard error into the output.

A positional whose value fails conversion, or a surplus word, is reported
alone, with no arity error after it (KI-023): those scenarios pin the full
output.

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
- Then the output is
```
error: value 'yaml' is not one of the allowed values: 'text', 'binary', 'csv', 'json'
  |
  | converter convert a.txt b.txt yaml
  |                               ^^^^ for the argument '<format>'
exit: 2
```

## Scenario: a worker count out of range is rejected, with no arity error (KI-023)

- When I run `sh -c "./bin/positional_args_demo convert a b csv 17; echo exit: $?"`
- Then the output is
```
error: value '17' is not an integer in the range 1 .. 16
  |
  | converter convert a b csv 17
  |                           ^^ for the argument '<workers>'
exit: 2
```
- When I run `sh -c "./bin/positional_args_demo convert a b csv 0; echo exit: $?"`
- Then the output contains `error: value '0' is not an integer in the range 1 .. 16`
- And the output does not contain `is required`
- And the output contains `exit: 2`

## Scenario: two conversion errors are both reported, each on its own value

- When I run `sh -c "./bin/positional_args_demo convert a b yaml 17; echo exit: $?"`
- Then the output contains
```
error: value 'yaml' is not one of the allowed values: 'text', 'binary', 'csv', 'json'
  |
  | converter convert a b yaml 17
  |                       ^^^^ for the argument '<format>'
```
- And the output contains
```
error: value '17' is not an integer in the range 1 .. 16
  |
  | converter convert a b yaml 17
  |                            ^^ for the argument '<workers>'
exit: 2
```
- And the output does not contain `is required`

## Scenario: a missing required positional is rejected

- When I run `sh -c "./bin/positional_args_demo convert a b; echo exit: $?"`
- Then the output contains `error: the argument '<format>' is required`
- And the output contains `exit: 2`

## Scenario: a surplus argument is rejected, with no arity error (KI-023)

- When I run `sh -c "./bin/positional_args_demo convert a b text 1 extra; echo exit: $?"`
- Then the output is
```
error: unexpected argument 'extra'
  |
  | converter convert a b text 1 extra
  |                              ^^^^^
exit: 2
```
- When I run `sh -c "./bin/positional_args_demo convert a b csv 17 extra; echo exit: $?"`
- Then the output is
```
error: unexpected argument 'extra'
  |
  | converter convert a b csv 17 extra
  |                              ^^^^^
exit: 2
```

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
- Then the output contains `error: the argument '<sources>' is required`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/positional_args_demo archive; echo exit: $?"`
- Then the output contains `error: the argument '<output>' is required`
- And the output contains `error: the argument '<sources>' is required`
- And the output contains `exit: 2`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/positional_args_demo bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `= help: to list the commands, run 'converter --help'`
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
