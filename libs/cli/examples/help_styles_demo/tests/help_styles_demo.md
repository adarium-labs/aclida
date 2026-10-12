# Feature: help_styles_demo — per-root help palette and error palette

End-to-end scenarios for `help_styles_demo` (binary `help_styles_demo_main`,
run by `tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges
standard error into the output.

## Scenario: the five sections are rendered

- When I run `./bin/help_styles_demo_main`
- Then I get no error
- And the output contains `1. Default palettes`
- And the output contains `2. Per-root palette override`
- And the output contains `3. Plain palette`
- And the output contains `4. Error palette`
- And the output contains `5. Background mode`

## Scenario: the default help and error palettes label every role with its sample

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Help roles (13):`
- And the output contains `Section_Header:         Section Header:`
- And the output contains `Usage_Prefix:           Usage:`
- And the output contains `Literal:                --verbose, -v`
- And the output contains `Placeholder:            <FILE>`
- And the output contains `Placeholder_Delimiter:  [`
- And the output contains `Command_Name:           build`
- And the output contains `Required_Marker:        *`
- And the output contains `Default_Annotation:     [default: 8080]`
- And the output contains `Allowed_Annotation:     Allowed: trace|debug|info`
- And the output contains `Env_Annotation:         [env: MY_APP_PORT]`
- And the output contains `Deprecated_Annotation:  (DEPRECATED: use --new-flag instead)`
- And the output contains `Number_Value:           8080`
- And the output contains `String_Value:           info`
- And the output contains `Error roles (4):`
- And the output contains `Error_Message:          Error: missing required argument`
- And the output contains `Argument_Name:          --port`
- And the output contains `Suggestion:             did you mean --verbose?`

## Scenario: the per-root palette override is applied to one root

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Changed roles:`
- And the output contains `Help rendered with the per-root palette:`

The custom palette must reach the rendered help, not only the labelled
samples: under FORCE_COLOR the help block's section header is the override's
Bright_Cyan + Bold (`96`) instead of the default bold.

- When I run `sh -c "FORCE_COLOR=1 ./bin/help_styles_demo_main | cat -v | sed -n '/--- begin styled help ---/,/--- end styled help ---/p'"`
- Then the output contains `^[[1;96mOptions:^[[0m`

## Scenario: the plain palette recipe is shown

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Plain palette recipe: (others => Aclida.Style.Default_Style)`
- And the output contains `Section_Header:         Section Header:`

The plain root's rendered help must carry no escape sequence, even under
FORCE_COLOR.

- When I run `sh -c "FORCE_COLOR=1 ./bin/help_styles_demo_main | cat -v | sed -n '/--- begin plain help ---/,/--- end plain help ---/p' | grep -q -F '^[[' && echo HAS_ESCAPE || echo NO_ESCAPE"`
- Then the output contains `NO_ESCAPE`

## Scenario: the error palette is formatted with a custom palette

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Default error palette:`
- And the output contains `unknown command 'comit'`
- And the output contains `After override (Error_Message -> Bright_Red + Bold):`

## Scenario: the background mode is reported

- When I run `./bin/help_styles_demo_main`
- Then the output contains `Detected mode:`
- And the output contains `Adaptive styles resolve against this mode.`

## Scenario: the output is plain text when it is not a terminal

- When I run `sh -c "./bin/help_styles_demo_main | cat -v"`
- Then the output does not contain `^[[`
- And the output contains `Error_Message:          Error: missing required argument`

## Scenario: FORCE_COLOR renders the palette colours

- When I run `sh -c "FORCE_COLOR=1 ./bin/help_styles_demo_main | cat -v"`
- Then the output contains `^[[1m1. Default palettes^[[0m`
- And the output contains `Literal:                ^[[1;94m--verbose, -v^[[0m`
- And the output contains `Placeholder:            ^[[95m<FILE>^[[0m`
- And the output contains `Default_Annotation:     ^[[2m[default: 8080]^[[0m`

## Scenario: the error palette override changes only the error message colour

- When I run `sh -c "FORCE_COLOR=1 ./bin/help_styles_demo_main | cat -v"`
- Then the output contains `^[[1;31m`
- And the output contains `^[[1;91m`
