# Feature: env_vars — typed standalone environment variables

End-to-end scenarios for `env_vars` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

The `FORCE_COLOR` line is only checked when the variable is set: with the
variable unset or empty its reported source is wrong (KI-028).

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
- Then the output contains `Validation failed:`
- And the output contains `Env PORT: Invalid integer value: '99999'. Expected value in range 1 .. 65535`
- And the output contains `exit: 2`
- And the output does not contain `Env Vars Report`

## Scenario: a non-numeric PORT is a usage error

- When I run `sh -c "PORT=abc ./bin/env_vars; echo exit: $?"`
- Then the output contains `Env PORT: Invalid integer value: 'abc'`
- And the output contains `exit: 2`

## Scenario: an unknown LOG_LEVEL is a usage error

- When I run `sh -c "LOG_LEVEL=bogus ./bin/env_vars; echo exit: $?"`
- Then the output contains `Env LOG_LEVEL: Invalid enumeration value: 'bogus'. Valid values are: trace, debug/verbose, info, warn, err`
- And the output contains `exit: 2`

## Scenario: an invalid ENABLE_CACHE is a usage error

- When I run `sh -c "ENABLE_CACHE=maybe ./bin/env_vars; echo exit: $?"`
- Then the output contains `Env ENABLE_CACHE: Invalid enumeration value: 'maybe'`
- And the output contains `exit: 2`

## Scenario: the help renders the environment section

- When I run `env API_TOKEN=s3cret ./bin/env_vars --help`
- Then I get no error
- And the output contains `Usage: env_vars [OPTIONS] [COMMAND]`
- And the output contains `Environment variables:`
- And the output contains `PORT  HTTP server port`
- And the output contains `LOG_LEVEL  Logging verbosity`
- And the output contains `ENABLE_CACHE  Enable response caching`
- And the output contains `FORCE_COLOR  Force colored output regardless of TTY`
- And the output contains `API_TOKEN  API authentication token`
- And the output contains `[sensitive]`
- And the output does not contain `s3cret`

## Scenario: the version flag prints the application version

- When I run `./bin/env_vars --version`
- Then the output is `env_vars 0.1.0`
- And I get no error
