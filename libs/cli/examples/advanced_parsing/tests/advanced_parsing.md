# Feature: advanced_parsing — per-command options, typed arguments, unknown parameters

End-to-end scenarios for `advanced_parsing` (the `deploy` tool, run by
`tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges standard error
into the output.

## Scenario: the root command prints its overview

- When I run `./bin/advanced_parsing`
- Then I get no error
- And the output contains `deploy - a package deployment tool`
- And the output contains `build [target]   Build the application artifact`

## Scenario: build uses the default target

- When I run `./bin/advanced_parsing build`
- Then I get no error
- And the output contains `Value:          APPLICATION`
- And the output contains `Building application binary... done.`

## Scenario: build accepts a typed enum target

- When I run `./bin/advanced_parsing build docker`
- Then I get no error
- And the output contains `Value:          DOCKER`
- And the output contains `Building Docker image... done.`
- When I run `./bin/advanced_parsing build archive`
- Then the output contains `Building release archive... done.`

## Scenario: build rejects an unknown target

The conversion error is the only diagnostic: no spurious "at most 1 value"
error follows it (KI-023).

- When I run `sh -c "./bin/advanced_parsing build invalid; echo exit: $?"`
- Then the output is
```
error: value 'invalid' is not one of the allowed values: 'application', 'docker', 'archive'
  |
  | deploy build invalid
  |              ^^^^^^^ for the argument '<target>'
exit: 2
```

## Scenario: build collects a surplus argument as an unknown parameter

The application runs in Collector mode (FUNC-PARSE-007): the surplus
argument `archive` is collected and named by a warning, not reported as an
error (the "unexpected argument" error of FUNC-PARSE-023 is for Strict mode
only, FUNC-DIAG-013). The `build` handler does not list the collected
parameters.

- When I run `sh -c "./bin/advanced_parsing build docker archive; echo exit: $?"`
- Then the output contains `Value:          DOCKER`
- And the output contains `Building Docker image... done.`
- And the output contains `warning: unexpected argument 'archive'`
- And the output contains `= note: the command collects it as an unknown parameter`
- And the output does not contain `error:`
- And the output contains `exit: 0`

## Scenario: push collects unknown parameters for passthrough

- When I run `./bin/advanced_parsing push --force --docker-tag=v2.0 --registry=ghcr.io`
- Then I get no error
- And the output contains `[force] Overwriting existing artifact.`
- And the output contains `Collected 2 unknown parameter(s):`
- And the output contains `  [1] --docker-tag=v2.0`
- And the output contains `  [2] --registry=ghcr.io`
- And the output contains `Pushing artifact to registry... done.`

## Scenario: push lists long and short unknown parameters with the global verbose flag

- When I run `./bin/advanced_parsing -v push --foo=1 -x`
- Then I get no error
- And the output contains `  [1] --foo=1`
- And the output contains `  [2] -x`
- And the output contains `[verbose] Pushing artifact...`

## Scenario: push without unknown parameters

- When I run `./bin/advanced_parsing push`
- Then I get no error
- And the output contains `No unknown parameters collected.`
- And the output does not contain `[force]`

## Scenario: --no-force and --no-verbose read the flag values

Both negated spellings set their flag to false; the handler must read the
values, so neither the force nor the verbose line appears.

- When I run `./bin/advanced_parsing --no-verbose push --no-force`
- Then I get no error
- And the output contains `No unknown parameters collected.`
- And the output does not contain `[force]`
- And the output does not contain `[verbose]`

## Scenario: run reports the typed port without a space after the colon

- When I run `./bin/advanced_parsing run --port 3000`
- Then I get no error
- And the output contains `Port: 3000`
- And the output contains `Server running on http://localhost:3000`

bbt ignores white space when comparing, so the absence of the space is checked with grep.

- When I run `sh -c "./bin/advanced_parsing run --port 3000 | grep -c 'localhost: 3000'"`
- Then the output is `0`

## Scenario: run uses the default host and port

- When I run `./bin/advanced_parsing run`
- Then I get no error
- And the output contains `Value:  localhost (handler default)`
- And the output contains `Port: 8080`
- And the output contains `Server running on http://localhost:8080`

## Scenario: run accepts a host positional, a short port and verbose

- When I run `./bin/advanced_parsing run example.com -p 443 -v`
- Then I get no error
- And the output contains `Value:  example.com`
- And the output contains `[verbose] Starting server on example.com:443...`
- And the output contains `Server running on http://example.com:443`

## Scenario: run rejects a port out of range or not an integer

- When I run `sh -c "./bin/advanced_parsing run --port 0; echo exit: $?"`
- Then the output contains `error: value '0' is not an integer in the range 1 .. 65535`
- And the output contains `| deploy run --port 0`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/advanced_parsing run --port abc; echo exit: $?"`
- Then the output contains `error: value 'abc' is not an integer in the range 1 .. 65535`
- And the output contains `exit: 2`

## Scenario: an option missing its value is a usage error

The option keeps its dashes (KI-029).

- When I run `sh -c "./bin/advanced_parsing run --port; echo exit: $?"`
- Then the output contains `error: option '--port' requires a value`
- And the output contains `= help: write a value after '--port'`
- And the output contains `exit: 2`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/advanced_parsing bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `= help: to list the commands, run 'deploy --help'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/advanced_parsing --version`
- Then the output is `deploy 0.1.0`

## Scenario: the help lists the global options and the commands

- When I run `./bin/advanced_parsing --help`
- Then I get no error
- And the output contains `Usage: deploy [OPTIONS] [COMMAND]`
- And the output contains `-v, --[no-]verbose`
- And the output contains `build       Build the application artifact`
- And the output contains `push        Push artifact to registry`
- And the output contains `run         Run the application locally`

## Scenario: sub-command help shows the per-command options

- When I run `./bin/advanced_parsing run --help`
- Then I get no error
- And the output contains `Usage: deploy run [OPTIONS] [host]`
- And the output contains `-p, --port <PORT>`
- When I run `./bin/advanced_parsing push --help`
- Then the output contains `Usage: deploy push [OPTIONS]`
- And the output contains `-f, --[no-]force`
- When I run `./bin/advanced_parsing build --help`
- Then the output contains `Usage: deploy build [OPTIONS] [target]`
- And the output contains
```
Inherited Options:
  -v, --[no-]verbose  Enable verbose output  [default: false]
```
