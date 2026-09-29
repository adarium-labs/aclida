# Feature: defaults_demo — unified defaults configuration

End-to-end scenarios for `defaults_demo` (run by `tools/run_e2e.sh` in the
example directory). The program takes no arguments and prints every scenario.

## Scenario: the demo runs every scenario and succeeds

- When I run `./bin/defaults_demo`
- Then I get no error
- And the output contains `Aclida.Defaults Unified Configuration -- Demo Application`
- And the output contains `=== Scenario 1: Unified Runtime Configuration`
- And the output contains `=== Scenario 2: Function Pointer Override`
- And the output contains `=== Scenario 3: Alire-Generated Configuration`
- And the output contains `=== Scenario 14: Exit Code Constants`
- And the output contains `All defaults-demo scenarios complete.`

## Scenario: the runtime configuration shows the framework defaults

- When I run `./bin/defaults_demo`
- Then the output contains `Terminal_Width mode: AUTO`
- And the output contains `Terminal_Width fallback:  80`
- And the output contains `Indent:  2`
- And the output contains `Option_Width:  24`
- And the output contains `Max_Suggestions:  3`
- And the output contains `Max_Completion_Items:  256`
- And the output contains `Title_Options: "Options:"`
- And the output contains `Builtin_Help_Long: "help"`

## Scenario: a string default is overridden then restored

- When I run `./bin/defaults_demo`
- Then the output contains `Before override: "Options:"`
- And the output contains `During override: "Custom Options (runtime override):"`
- And the output contains `After restore: "Options:"`

## Scenario: the Alire-generated configuration is readable

- When I run `./bin/defaults_demo`
- Then the output contains `Crate_Name: aclida_cli`
- And the output contains `Example capacity bound in runtime config: Max_Completion_Items = 256`

## Scenario: the exit code constants have their conventional values

- When I run `sh -c "./bin/defaults_demo; echo exit: $?"`
- Then the output contains `Exit_Success = 0`
- And the output contains `Exit_Failure = 1`
- And the output contains `Exit_Usage_Error = 2`
- And the output contains `Exit_Internal = 3`
- And the output contains `exit: 0`
