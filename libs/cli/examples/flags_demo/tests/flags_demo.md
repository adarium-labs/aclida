# Feature: flags_demo — flag types and patterns

End-to-end scenarios for `flags_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

## Scenario: every flag is disabled by default

- When I run `./bin/flags_demo`
- Then I get no error
- And the output contains `=== Flags Demo Output ===`
- And the output contains `Verbose mode: disabled`
- And the output contains `Debug mode:   disabled`
- And the output contains `Force mode:   disabled`
- And the output contains `Quiet mode:   disabled`
- And the output contains `Special mode: disabled`

## Scenario: the long flags enable verbose and debug

- When I run `./bin/flags_demo --verbose --debug`
- Then I get no error
- And the output contains `Verbose mode: ENABLED`
- And the output contains `Debug mode:   ENABLED`
- And the output contains `Force mode:   disabled`

## Scenario: the negated flag reads as disabled

The handler reads the flag value, not whether the flag appeared.

- When I run `./bin/flags_demo --no-verbose`
- Then I get no error
- And the output contains `Verbose mode: disabled`
- When I run `./bin/flags_demo --no-debug`
- Then the output contains `Debug mode:   disabled`

## Scenario: a negated flag combines with a non-negatable flag

- When I run `./bin/flags_demo --no-verbose --force`
- Then I get no error
- And the output contains `Verbose mode: disabled`
- And the output contains `Force mode:   ENABLED`

## Scenario: the short-only flag enables special mode

- When I run `./bin/flags_demo -S`
- Then I get no error
- And the output contains `Special mode: ENABLED`

## Scenario: the hidden-default flag enables quiet mode

- When I run `./bin/flags_demo --quiet`
- Then the output contains `Quiet mode:   ENABLED`
- When I run `./bin/flags_demo -q`
- Then the output contains `Quiet mode:   ENABLED`

## Scenario: combined short flags enable each flag

- When I run `./bin/flags_demo -vdf`
- Then I get no error
- And the output contains `Verbose mode: ENABLED`
- And the output contains `Debug mode:   ENABLED`
- And the output contains `Force mode:   ENABLED`
- And the output contains `Special mode: disabled`

## Scenario: a repeated short flag is a usage error

- When I run `sh -c "./bin/flags_demo -vv; echo exit: $?"`
- Then the output contains `error: option '-v' ('--verbose') cannot be used more than once`
- And the output contains `= help: remove one of them`
- And the output contains `exit: 2`
- And the output does not contain `Verbose mode`

## Scenario: a repeated long flag is a usage error

- When I run `sh -c "./bin/flags_demo --verbose --verbose; echo exit: $?"`
- Then the output is
```
error: option '--verbose' cannot be used more than once
  |
  | flags_demo --verbose --verbose
  |            --------- ^^^^^^^^^ second occurrence
  |            |
  |            first occurrence
  = help: remove one of them
exit: 2
```

## Scenario: a flag and its negation together are a usage error

The message quotes the form typed second; a note names the relation
between the two forms (KI-029).

- When I run `sh -c "./bin/flags_demo --verbose --no-verbose; echo exit: $?"`
- Then the output is
```
error: option '--no-verbose' cannot be used more than once
  |
  | flags_demo --verbose --no-verbose
  |            --------- ^^^^^^^^^^^^ second occurrence
  |            |
  |            first occurrence
  = help: remove one of them
  = note: '--verbose' and '--no-verbose' set the same option
exit: 2
```

## Scenario: the non-negatable flag has no negated form

- When I run `sh -c "./bin/flags_demo --no-force; echo exit: $?"`
- Then the output contains `error: unknown option '--no-force'`
- And the output contains `exit: 2`

## Scenario: an unknown option is a usage error

- When I run `sh -c "./bin/flags_demo --bogus; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `| flags_demo --bogus`
- And the output contains `exit: 2`

## Scenario: a misspelled option gets a suggestion

- When I run `sh -c "./bin/flags_demo --verbos; echo exit: $?"`
- Then the output contains `error: unknown option '--verbos'`
- And the output contains `= help: a similar option exists: '--verbose'`
- And the output contains `exit: 2`

## Scenario: the help lists the flag kinds

- When I run `./bin/flags_demo --help`
- Then I get no error
- And the output contains `Usage: flags_demo [OPTIONS] [COMMAND]`
- And the output contains `-v, --[no-]verbose`
- And the output contains `-d, --[no-]debug`
- And the output contains `-f, --force`
- And the output contains `-q, --[no-]quiet`
- And the output contains `Enable special mode (short-only)`
- And the output does not contain `--no-force`

## Scenario: the version flag prints the application version

- When I run `./bin/flags_demo --version`
- Then the output is `flags_demo 1.0.0`
- And I get no error
