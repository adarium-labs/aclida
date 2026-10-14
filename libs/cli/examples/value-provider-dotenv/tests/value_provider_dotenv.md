# Feature: value_provider_dotenv — pluggable .env value provider

End-to-end scenarios for `value_provider_dotenv` (run by `tools/run_e2e.sh`
in the example directory). bbt 0.3.0 merges standard error into the output.

The provider serves an inline `.env` document (HOST, PORT, DB_PASS) in the
Configuration_Provider precedence slot: CLI > Environment > provider > Default.

## Scenario: with no argument every value comes from the provider

- When I run `./bin/value_provider_dotenv`
- Then I get no error
- And the output is
```
== Resolved values ==
host    = localhost (source: CONFIGURATION_PROVIDER)
port    = 8080 (source: CONFIGURATION_PROVIDER)
db-pass = <redacted> (source: CONFIGURATION_PROVIDER)
```

## Scenario: a command-line value overrides the provider

- When I run `./bin/value_provider_dotenv --host db.local`
- Then I get no error
- And the output contains `host    = db.local (source: CLI)`
- And the output contains `port    = 8080 (source: CONFIGURATION_PROVIDER)`
- And the output contains `db-pass = <redacted> (source: CONFIGURATION_PROVIDER)`

## Scenario: several command-line values override their entries only

- When I run `./bin/value_provider_dotenv --port 9090 --db-pass s3cr3t`
- Then I get no error
- And the output contains `host    = localhost (source: CONFIGURATION_PROVIDER)`
- And the output contains `port    = 9090 (source: CLI)`
- And the output contains `db-pass = <redacted> (source: CLI)`
- And the output does not contain `s3cr3t`

## Scenario: the sensitive option is redacted by the framework's flag

The handler reads `Args.Is_Sensitive` (FUNC-SHELL-003-E) instead of a
hard-coded redaction: if the framework stopped exposing the option's sensitive
flag, the value would appear here.

- When I run `./bin/value_provider_dotenv --db-pass hunter2`
- Then I get no error
- And the output contains `db-pass = <redacted> (source: CLI)`
- And the output does not contain `hunter2`

## Scenario: the version flag prints the application version

- When I run `./bin/value_provider_dotenv --version`
- Then the output is `value_provider_dotenv 0.1.0`
- And I get no error

## Scenario: the help lists the three options

- When I run `./bin/value_provider_dotenv --help`
- Then I get no error
- And the output contains `Usage: value_provider_dotenv [OPTIONS] [COMMAND]`
- And the output contains `--host <HOST>`
- And the output contains `--port <PORT>`
- And the output contains `--db-pass <DB_PASS>`
- And the output contains `Database password (sensitive)`

## Scenario: an option without its value is a usage error

The marker is an insertion point after the option.

- When I run `sh -c "./bin/value_provider_dotenv --host; echo exit: $?"`
- Then the output contains
```
error: option '--host' requires a value
  |
  | value_provider_dotenv --host
  |                             ^
  = help: write a value after '--host'
```
- And the output contains `exit: 2`
- And the output does not contain `Resolved values`

## Scenario: an option is not taken as the value of the previous option

- When I run `sh -c "./bin/value_provider_dotenv --host --port 1; echo exit: $?"`
- Then the output contains `error: option '--host' requires a value`
- And the output contains `  |                             ^`
- And the output contains `  = help: write a value after '--host'`
- And the output contains `exit: 2`
- And the output does not contain `Resolved values`

## Scenario: a repeated option is a usage error

- When I run `sh -c "./bin/value_provider_dotenv --host=a --host=b; echo exit: $?"`
- Then the output contains `error: option '--host' cannot be used more than once`
- And the output contains `  |                       ------   ^^^^^^ second occurrence`
- And the output contains `  = help: remove one of them`
- And the output contains `exit: 2`

## Scenario: an unknown option is a usage error

- When I run `sh -c "./bin/value_provider_dotenv --bogus; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 2`
