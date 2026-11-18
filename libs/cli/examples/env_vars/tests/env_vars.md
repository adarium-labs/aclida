# Feature: env_vars — typed standalone environment variables

End-to-end scenarios for `env_vars` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

A value read from the environment has no span on the command line: its
diagnostic names the variable in a `note:` line (KI-028).

## Scenario: all variables unset report UNSET

- When I run `env -u PORT -u LOG_LEVEL -u API_TOKEN -u ENABLE_CACHE ./bin/env_vars`
- Then I get no error
- And the output contains `== Env Vars Report ==`
- And the output contains `PORT        : source=UNSET value=`
- And the output contains `LOG_LEVEL   : source=UNSET value=`
- And the output contains `API_TOKEN   : source=UNSET value=<redacted>`
- And the output contains `ENABLE_CACHE: source=UNSET value=`

## Scenario: PORT is read from the environment

- When I run `env PORT=9090 ./bin/env_vars`
- Then I get no error
- And the output contains `PORT        : source=ENVIRONMENT value=9090`

## Scenario: PORT accepts the lower bound of its range

- When I run `env PORT=1 ./bin/env_vars`
- Then I get no error
- And the output contains `PORT        : source=ENVIRONMENT value=1`

## Scenario: LOG_LEVEL accepts the canonical enumeration image

- When I run `env LOG_LEVEL=warn ./bin/env_vars`
- Then I get no error
- And the output contains `LOG_LEVEL   : source=ENVIRONMENT value=WARN`

## Scenario: LOG_LEVEL accepts the registered alias

- When I run `env LOG_LEVEL=verbose ./bin/env_vars`
- Then I get no error
- And the output contains `LOG_LEVEL   : source=ENVIRONMENT value=DEBUG`

## Scenario: FORCE_COLOR in presence mode means true

- When I run `env FORCE_COLOR=1 ./bin/env_vars`
- Then I get no error
- And the output contains `FORCE_COLOR : source=ENVIRONMENT value=TRUE`

## Scenario: FORCE_COLOR unset or empty reports UNSET

In presence mode an unset variable, or an empty one (the entity does not
allow empty values), gives no value: the source is `UNSET`, not
`ENVIRONMENT` with `FALSE` (KI-028 point 3, FUNC-ENV-004 amendment). Any
non-empty value is a presence, `0` included.

- When I run `env -u FORCE_COLOR ./bin/env_vars`
- Then I get no error
- And the output contains `FORCE_COLOR : source=UNSET value=`
- And the output does not contain `FORCE_COLOR : source=ENVIRONMENT`
- When I run `env FORCE_COLOR= ./bin/env_vars`
- Then I get no error
- And the output contains `FORCE_COLOR : source=UNSET value=`
- And the output does not contain `FORCE_COLOR : source=ENVIRONMENT`
- When I run `env FORCE_COLOR=0 ./bin/env_vars`
- Then I get no error
- And the output contains `FORCE_COLOR : source=ENVIRONMENT value=TRUE`

## Scenario: a rejected sensitive value is not echoed (FUNC-SHELL-002-G)

API_TOKEN is sensitive and comes from the environment; its custom validator
rejects a too-short token. The framework names the variable but never the
value.

- When I run `sh -c "API_TOKEN=abc ./bin/env_vars; echo exit: $?"`
- Then the output contains `error: the value of 'API_TOKEN' does not pass validation`
- And the output does not contain `abc`
- And the output contains `exit: 2`

## Scenario: the sensitive API_TOKEN is redacted

- When I run `env API_TOKEN=s3cret ./bin/env_vars`
- Then I get no error
- And the output contains `API_TOKEN   : source=ENVIRONMENT value=<redacted>`
- And the output does not contain `s3cret`

## Scenario: ENABLE_CACHE accepts the value-mode spellings

- When I run `env ENABLE_CACHE=yes ./bin/env_vars`
- Then the output contains `ENABLE_CACHE: source=ENVIRONMENT value=TRUE`
- When I run `env ENABLE_CACHE=1 ./bin/env_vars`
- Then the output contains `ENABLE_CACHE: source=ENVIRONMENT value=TRUE`
- When I run `env ENABLE_CACHE=off ./bin/env_vars`
- Then the output contains `ENABLE_CACHE: source=ENVIRONMENT value=FALSE`

## Scenario: an out-of-range PORT is a usage error

- When I run `sh -c "PORT=99999 ./bin/env_vars; echo exit: $?"`
- Then the output is
```
error: value '99999' is not an integer in the range 1 .. 65535
  = note: the value comes from the environment variable 'PORT'
exit: 2
```

## Scenario: a non-numeric PORT is a usage error

- When I run `sh -c "PORT=abc ./bin/env_vars; echo exit: $?"`
- Then the output contains `error: value 'abc' is not an integer in the range 1 .. 65535`
- And the output contains `= note: the value comes from the environment variable 'PORT'`
- And the output contains `exit: 2`

## Scenario: an unknown LOG_LEVEL is a usage error

- When I run `sh -c "LOG_LEVEL=bogus ./bin/env_vars; echo exit: $?"`
- Then the output contains `error: value 'bogus' is not one of the allowed values: 'trace', 'debug'/'verbose', 'info', 'warn', 'err'`
- And the output contains `= note: the value comes from the environment variable 'LOG_LEVEL'`
- And the output contains `exit: 2`

## Scenario: an invalid ENABLE_CACHE is a usage error

- When I run `sh -c "ENABLE_CACHE=maybe ./bin/env_vars; echo exit: $?"`
- Then the output contains `error: value 'maybe' is not one of the allowed values: 'true'/'yes'/'1'/'on', 'false'/'no'/'0'/'off'`
- And the output contains `= note: the value comes from the environment variable 'ENABLE_CACHE'`
- And the output contains `exit: 2`

## Scenario: the help renders the environment section

- When I run `env API_TOKEN=s3cret ./bin/env_vars --help`
- Then I get no error
- And the output contains `Usage: env_vars [OPTIONS] [COMMAND]`
- And the output contains `Environment variables:`
- And the output contains `PORT [INTEGER]  HTTP server port`
- And the output contains `LOG_LEVEL [ENUMERATION]  Logging verbosity`
- And the output contains `ENABLE_CACHE [BOOLEAN]  Enable response caching`
- And the output contains `FORCE_COLOR [BOOLEAN]  Force colored output regardless of TTY`
- And the output contains `API_TOKEN [STRING]  API authentication token`
- And the output contains `[sensitive]`
- And the output does not contain `s3cret`

## Scenario: the version flag prints the application version

- When I run `./bin/env_vars --version`
- Then the output is `env_vars 0.1.0`
- And I get no error

## Scenario: an invalid UTF-8 byte in an enumeration value is replaced by U+FFFD (KI-046 A3, Q12)

- When I run `sh -c "LOG_LEVEL=a$(printf '\\377') ./bin/env_vars; echo exit: $?"`
- Then the output contains `error: value 'a�' is not one of the allowed values: 'trace', 'debug'/'verbose', 'info', 'warn', 'err'`
- And the output contains `= note: the value comes from the environment variable 'LOG_LEVEL'`
- And the output contains `exit: 2`

## Scenario: an invalid UTF-8 byte in a string environment value is kept as U+FFFD (KI-046 A3, Q12)

- When I run `sh -c "API_TOKEN=abc$(printf '\\377') ./bin/env_vars; echo exit: $?"`
- Then the output contains `API_TOKEN   : source=ENVIRONMENT value=<redacted>`
- And the output contains `exit: 0`