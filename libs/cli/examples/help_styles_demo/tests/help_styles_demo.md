# Feature: help_styles_demo — default help styles palette

End-to-end scenarios for `help_styles_demo` (binary `help_styles_demo_main`,
run by `tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges
standard error into the output.

## Scenario: the three sections are rendered

- When I run `./bin/help_styles_demo_main`
- Then I get no error
- And the output contains `1. Default palette`
- And the output contains `2. Runtime override`
- And the output contains `3. Background mode`

## Scenario: the default palette labels every field with its sample

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Section_Header:         Section Header:`
- And the output contains `Usage_Prefix:           Usage:`
- And the output contains `Literal:                --verbose, -v`
- And the output contains `Placeholder:            <FILE>`
- And the output contains `Command_Name:           build`
- And the output contains `Argument_Name:          <input>`
- And the output contains `Required_Marker:        *`
- And the output contains `Default_Annotation:     [default: 8080]`
- And the output contains `Allowed_Annotation:     Allowed: trace|debug|info`
- And the output contains `Env_Annotation:         [env: MY_APP_PORT]`
- And the output contains `Deprecated_Annotation:  (DEPRECATED: use --new-flag instead)`
- And the output contains `Error_Message:          Error: missing required argument`
- And the output contains `Suggestion_Invalid:     --verboze`
- And the output contains `Example_Code:             $ myapp build --release`
- And the output contains `Hyperlink:              aclida`

## Scenario: the runtime override section shows before and after

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Before override:`
- And the output contains `After override (Bright_Red + Bold):`

## Scenario: the background mode is reported

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Detected mode:`
- And the output contains `Adaptive styles (e.g. Suggestion_Invalid) resolve against this mode.`

## Scenario: the output is plain text when it is not a terminal

- When I run `sh -c "./bin/help_styles_demo_main | cat -v"`
- Then the output does not contain `^[[`
- And the output contains `Error_Message:          Error: missing required argument`

## Scenario: FORCE_COLOR renders the palette colours

- When I run `sh -c "FORCE_COLOR=1 ./bin/help_styles_demo_main | cat -v"`
- Then the output contains `^[[1m1. Default palette^[[0m`
- And the output contains `Literal:                ^[[1;94m--verbose, -v^[[0m`
- And the output contains `Placeholder:            ^[[95m<FILE>^[[0m`
- And the output contains `Default_Annotation:     ^[[2m[default: 8080]^[[0m`

## Scenario: the runtime override changes only the error message colour

- When I run `sh -c "FORCE_COLOR=1 ./bin/help_styles_demo_main | cat -v"`
- Then the output contains `Error_Message:          ^[[1;31mError: missing required argument^[[0m`
- And the output contains `Error_Message:          ^[[1;91mError: missing required argument^[[0m`
