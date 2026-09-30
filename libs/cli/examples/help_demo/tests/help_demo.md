# Feature: help_demo — help pipeline customization API

End-to-end scenarios for `help_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

The program prints seven help-rendering scenarios for a demo `myserver`
application and ignores its arguments. Help alignment and wrapping are not
pinned (KI-020): only single, correct lines are checked.

## Scenario: the demo prints the seven scenarios and succeeds

- When I run `./bin/help_demo`
- Then I get no error
- And the output contains `Help Pipeline Customization API -- Demo Application`
- And the output contains `=== Scenario 1: Default Rendering (Width => 80)`
- And the output contains `=== Scenario 2: Custom Section Order (Examples before Options)`
- And the output contains `=== Scenario 3: Hide Sections (See_Also, Inherited_Options)`
- And the output contains `=== Scenario 4: Custom Section Renderer (ASCII box for Description)`
- And the output contains `=== Scenario 5: Group Display Priority (Output before Connection)`
- And the output contains `=== Scenario 6: Width Variation (40 vs 120 columns)`
- And the output contains `=== Scenario 7: String_Type Generate_Help Output`

## Scenario: arguments are ignored

- When I run `./bin/help_demo --bogus`
- Then I get no error
- And the output contains `=== Scenario 7: String_Type Generate_Help Output`

## Scenario: the default rendering shows the demo application help

- When I run `./bin/help_demo`
- Then the output contains `myserver: A demonstration server showcasing the Aclida help pipeline.`
- And the output contains `version: 2.0.0-beta`
- And the output contains `Usage: myserver [OPTIONS] [COMMAND]`
- And the output contains `-H, --host <HOST>  Hostname or IP address to bind`
- And the output contains `-v, --[no-]verbose`
- And the output contains `serve  Start the server in foreground mode`
- And the output contains `See https://aclida.example.com for full documentation.`

## Scenario: option categories are rendered with their descriptions

- When I run `./bin/help_demo`
- Then the output contains `  Connection`
- And the output contains `  Options controlling the network endpoint.`
- And the output contains `  Output`
- And the output contains `  Options that control logging and output verbosity.`

## Scenario: the enum option lists its values with their descriptions

`Warn` is shown with its custom representation `warning`; `info` has no
description.

- When I run `./bin/help_demo`
- Then the output contains `-L, --log-level <LOG_LEVEL>  Log level  [default: info]`
- And the output contains `debug     Verbose diagnostic tracing`
- And the output contains `warning   Recoverable problems only`
- And the output contains `error     Fatal, unrecoverable failures`

## Scenario: hidden sections can be shown again

- When I run `./bin/help_demo`
- Then the output contains `(See_Also section restored via Show_Section)`

## Scenario: the custom renderer draws an 80-column ASCII box

Every box line is exactly 80 columns wide and the description is wrapped
inside the box.

- When I run `./bin/help_demo`
- Then the output contains `+--- Description --------------------------------------------------------------+`
- And the output contains `| myserver is a multi-mode network server used to demonstrate how the Aclida   |`
- And the output contains `| help pipeline produces structured, readable output from a strongly-typed     |`
- And the output contains `| intermediate representation.                                                 |`
- And the output contains `+------------------------------------------------------------------------------+`
- And the output contains `(Renderer cleared -- default rendering restored)`

A blank line separates the box from the usage line, as after the default
Description section (bbt ignores blank lines, hence the `grep` window and
the `|` markers).

- When I run `sh -c "./bin/help_demo | grep -A2 -e '^+-*+$' | sed 's/^/|/'"`
- Then the output is

```
|+------------------------------------------------------------------------------+
|
|Usage: myserver [OPTIONS] [COMMAND]
```

## Scenario: the group display priority is reported

- When I run `./bin/help_demo`
- Then the output contains `Output priority: -10  Connection priority: 0`

## Scenario: the help is rendered at 40 and 120 columns

- When I run `./bin/help_demo`
- Then the output contains `--- Width 40 ---`
- And the output contains `--- Width 120 ---`
- And the output contains `-p, --port <PORT>  TCP port to listen on  [default: 8080]  Allowed: [1 .. 65535]`

## Scenario: the String_Type output reports its length

- When I run `./bin/help_demo`
- Then the output contains `(String_Type length:`

## Scenario: colour is off when the output is not a terminal

- When I run `sh -c "./bin/help_demo | cat -v"`
- Then the output does not contain `^[[`
