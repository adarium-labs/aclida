# Feature: constrained_strings_demo — constrained string arguments and options

End-to-end scenarios for `constrained_strings_demo` (run by `tools/run_e2e.sh`
in the example directory). bbt 0.3.0 merges standard error into the output.

Relationship-rule and custom-validator messages are only checked on their
correct parts: the rule context names positionals "option --name" and the
custom-validator header is repeated (known defects).

## Scenario: register accepts a valid account

- When I run `./bin/constrained_strings_demo register ada --email=ada@example.com`
- Then I get no error
- And the output contains `username : ada`
- And the output contains `email    : ada@example.com`
- And the output contains `format   : text`
- And the output contains `Registration complete.`

## Scenario: register accepts the json format with an e-mail

- When I run `./bin/constrained_strings_demo register ada --email=ada@example.com --format=json`
- Then I get no error
- And the output contains `format   : json`
- And the output contains `Registration complete.`

## Scenario: a long username does not need an e-mail

- When I run `./bin/constrained_strings_demo register adalovelace --format=yaml`
- Then I get no error
- And the output contains `email    : (not provided)`
- And the output contains `format   : yaml`

## Scenario: a 3 to 5 character username requires an e-mail

- When I run `sh -c "./bin/constrained_strings_demo register ada; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `Required option --email is missing`
- And the output contains `exit: 2`

## Scenario: the json format requires an e-mail

- When I run `sh -c "./bin/constrained_strings_demo register adalovelace --format=json; echo exit: $?"`
- Then the output contains `Required option --email is missing`
- And the output contains `exit: 2`

## Scenario: the username length is checked

- When I run `sh -c "./bin/constrained_strings_demo register x --email=ada@example.com; echo exit: $?"`
- Then the output contains `username: Value length 1 is below minimum 3`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/constrained_strings_demo register abcdefghijabcdefghijabcdefghijabc --email=a@b.c; echo exit: $?"`
- Then the output contains `username: Value length 33 exceeds maximum 32`
- And the output contains `exit: 2`

## Scenario: the username character set is checked

- When I run `sh -c "./bin/constrained_strings_demo register ada!x --email=a@b.c; echo exit: $?"`
- Then the output contains `username: Character '!' is not in allowed characters: alphanumeric + ['-']`
- And the output contains `exit: 2`

## Scenario: the custom e-mail validator rejects a malformed address

- When I run `sh -c "./bin/constrained_strings_demo register ada --email=invalid; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `e-mail address must contain exactly one '@'`
- And the output contains `exit: 2`

## Scenario: length and e-mail errors are reported together

- When I run `sh -c "./bin/constrained_strings_demo register x --email=invalid; echo exit: $?"`
- Then the output contains `username: Value length 1 is below minimum 3`
- And the output contains `e-mail address must contain exactly one '@'`
- And the output contains `exit: 2`

## Scenario: the type-level validator and the non-empty rule apply to the e-mail

- When I run `sh -c "./bin/constrained_strings_demo register ada '--email= a@b.c'; echo exit: $?"`
- Then the output contains `value must not begin with a space`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/constrained_strings_demo register ada --email=; echo exit: $?"`
- Then the output contains `--email: Value must not be empty`
- And the output contains `exit: 2`

## Scenario: the format must be an allowed value

- When I run `sh -c "./bin/constrained_strings_demo register ada --email=a@b.c --format=other; echo exit: $?"`
- Then the output contains `--format: Value 'other' is not in allowed values: 'json', 'yaml', 'text'`
- And the output contains `exit: 2`

## Scenario: tag accepts a service tag with a log file

- When I run `./bin/constrained_strings_demo tag svc-backend --output=/tmp/run.log`
- Then I get no error
- And the output contains `tag name : svc-backend`
- And the output contains `output   : /tmp/run.log`
- And the output contains `Tag applied.`

## Scenario: a temporary tag is accepted without an output

- When I run `./bin/constrained_strings_demo tag svc-tmp-x`
- Then I get no error
- And the output contains `tag name : svc-tmp-x`
- And the output contains `output   : (not logged)`

## Scenario: a temporary tag forbids the output option

- When I run `sh -c "./bin/constrained_strings_demo tag svc-tmp-x --output=/tmp/a.log; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `Forbidden option --output`
- And the output contains `exit: 2`

## Scenario: the tag name must start with svc-

- When I run `sh -c "./bin/constrained_strings_demo tag no_prefix; echo exit: $?"`
- Then the output contains `name: Value must start with 'svc-'`
- And the output contains `exit: 2`

## Scenario: the output path must end with .log and contain a slash

- When I run `sh -c "./bin/constrained_strings_demo tag svc-db --output=/tmp/run.txt; echo exit: $?"`
- Then the output contains `--output: Value must end with '.log'`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/constrained_strings_demo tag svc-x --output=run.log; echo exit: $?"`
- Then the output contains `--output: Value must contain '/'`
- And the output contains `exit: 2`

## Scenario: a missing username is a usage error

- When I run `sh -c "./bin/constrained_strings_demo register; echo exit: $?"`
- Then the output contains `username: expected exactly 1 value, got 0`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/constrained_strings_demo --version`
- Then the output is `constrained_strings_demo 0.1.0-dev`

## Scenario: the help lists the commands and their arguments

- When I run `./bin/constrained_strings_demo --help`
- Then I get no error
- And the output contains `Usage: constrained_strings_demo [OPTIONS] [COMMAND]`
- And the output contains `tag         Apply a service tag (shows prefix/suffix/substring validation)`
- When I run `./bin/constrained_strings_demo register --help`
- Then the output contains `Usage: constrained_strings_demo register [OPTIONS] <username>`
- And the output contains `-e, --email <EMAIL>`
- And the output contains `-f, --format <FORMAT>`
- When I run `./bin/constrained_strings_demo tag --help`
- Then the output contains `Usage: constrained_strings_demo tag [OPTIONS] <name>`
- And the output contains `-o, --output <OUTPUT>`
