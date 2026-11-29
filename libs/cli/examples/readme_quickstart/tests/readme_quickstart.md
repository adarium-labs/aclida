# Feature: readme_quickstart — the README quick start program

End-to-end scenarios for the program of the README "Quick Start" block (run by
`tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges standard error
into the output.

## Scenario: the quick start greets the world

- When I run `./bin/hello_cli`
- Then the output is `Hello, World!`
- And I get no error

## Scenario: the quick start greets the given name

- When I run `./bin/hello_cli Alice`
- Then the output is `Hello, Alice!`
- And I get no error

## Scenario: --help starts with the application description

- When I run `./bin/hello_cli --help`
- Then I get no error
- And the output contains `hello_cli: A friendly greeting application`
- And the output contains `Usage: hello_cli [OPTIONS] [COMMAND] [name]`
