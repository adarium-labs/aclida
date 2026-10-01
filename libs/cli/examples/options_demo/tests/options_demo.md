# Feature: options_demo — typed options with validation

End-to-end scenarios for `options_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

## Scenario: the defaults are used when no option is given

- When I run `./bin/options_demo`
- Then I get no error
- And the output contains `=== Options Demo Output ===`
- And the output contains `Value: 8080`
- And the output contains `CLI value: plain-text`
- And the output contains `CLI value: fast_mode`
- And the output contains `Output: Plain text format selected via trimmed prefix/suffix`
- And the output contains `(no include patterns specified)`

## Scenario: port, trimmed enum name and underscore profile together

- When I run `./bin/options_demo --port=3000 --format=pretty-json --profile=safe_mode`
- Then I get no error
- And the output contains `Value: 3000`
- And the output contains `Ada literal: FORMAT_PRETTY_JSON_ENUM`
- And the output contains `CLI value: pretty-json`
- And the output contains `Ada literal: PROFILE_SAFE_MODE_ENUM`
- And the output contains `Output: Pretty JSON format selected`

## Scenario: an explicit per-value representation selects the XML format

- When I run `./bin/options_demo --format=xml-doc`
- Then I get no error
- And the output contains `Ada literal: FORMAT_XML_ENUM`
- And the output contains `CLI value: xml-doc`
- And the output contains `Output: XML document format selected via explicit representation`

## Scenario: several options in one run

- When I run `./bin/options_demo --port=9000 --format=xml-doc --profile=safe_mode`
- Then I get no error
- And the output contains `Value: 9000`
- And the output contains `CLI value: xml-doc`
- And the output contains `CLI value: safe_mode`

## Scenario: short options are equivalent to the long ones

- When I run `./bin/options_demo -p 42 -f json -r fast_mode -i a`
- Then I get no error
- And the output contains `Value: 42`
- And the output contains `Ada literal: FORMAT_JSON_ENUM`
- And the output contains `Output: JSON format selected`
- And the output contains `Count: 1`

## Scenario: the repeatable include option keeps every occurrence in order

- When I run `./bin/options_demo --include=*.txt --include=*.md`
- Then I get no error
- And the output contains `Count: 2`
- And the output contains `[1]  *.txt`
- And the output contains `[2]  *.md`

## Scenario: a radix literal is accepted for the port

- When I run `./bin/options_demo --port=0x1F90`
- Then I get no error
- And the output contains `Value: 8080`
- When I run `./bin/options_demo --port 0x10`
- Then the output contains `Value: 16`

## Scenario: an out-of-range port is a validation error

The primary marker is on the value, the secondary one on the option.

- When I run `sh -c "./bin/options_demo --port=99999; echo exit: $?"`
- Then the output is
```
error: value '99999' is not an integer in the range 0 .. 65535
  |
  | options_demo --port=99999
  |              ------ ^^^^^
exit: 2
```
- When I run `sh -c "./bin/options_demo -p 99999; echo exit: $?"`
- Then the output contains
```
  | options_demo -p 99999
  |              -- ^^^^^
```

## Scenario: a non-numeric port is a validation error

- When I run `sh -c "./bin/options_demo --port=abc; echo exit: $?"`
- Then the output contains `error: value 'abc' is not an integer in the range 0 .. 65535`
- And the output contains `exit: 2`

## Scenario: an unknown format value lists the valid values

- When I run `sh -c "./bin/options_demo --format=yaml; echo exit: $?"`
- Then the output contains `error: value 'yaml' is not one of the allowed values: 'plain-text', 'json', 'xml-doc', 'pretty-json'`
- And the output contains `exit: 2`

## Scenario: a single-occurrence option given twice is a usage error

- When I run `sh -c "./bin/options_demo --port=1 --port=2; echo exit: $?"`
- Then the output is
```
error: option '--port' cannot be used more than once
  |
  | options_demo --port=1 --port=2
  |              ------   ^^^^^^ second occurrence
  |              |
  |              first occurrence
  = help: remove one of them
exit: 2
```

## Scenario: an option without its value is a usage error

- When I run `sh -c "./bin/options_demo --port; echo exit: $?"`
- Then the output contains `error: option '--port' requires a value`
- And the output contains `= help: write a value after '--port'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/options_demo --version`
- Then the output is `options_demo 1.0.0`
- And I get no error

## Scenario: the help lists the typed options and their defaults

- When I run `./bin/options_demo --help`
- Then I get no error
- And the output contains `Usage: options_demo [OPTIONS] [COMMAND]`
- And the output contains `-p, --port <PORT>`
- And the output contains `[default: 8080] Allowed: [0 .. 65535]`
- And the output contains `-f, --format <FORMAT>`
- And the output contains `-r, --profile <PROFILE>`
- And the output contains `[default: fast_mode] Allowed: fast_mode, safe_mode`
- And the output contains `-i, --include`
