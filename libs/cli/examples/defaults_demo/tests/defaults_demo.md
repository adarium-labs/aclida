# Feature: defaults_demo — framework defaults, per-root tunables and i18n

End-to-end scenarios for `defaults_demo` (run by `tools/run_e2e.sh` in the
example directory). The program takes no arguments and prints every scenario.

## Scenario: the demo runs every scenario and succeeds

- When I run `./bin/defaults_demo`
- Then I get no error
- And the output contains `Aclida Runtime Configuration -- Demo Application`
- And the output contains `=== Scenario 1: Framework Default Constants`
- And the output contains `=== Scenario 2: Process-Wide Terminal Width`
- And the output contains `=== Scenario 3: Per-Root Help Layout and Suggestion Policy`
- And the output contains `=== Scenario 4: Alire-Generated Configuration`
- And the output contains `=== Scenario 5: Exit Code Constants`
- And the output contains `All defaults-demo scenarios complete.`

## Scenario: the framework default constants are reported

- When I run `./bin/defaults_demo`
- Then the output contains `Default_Indent: 2`
- And the output contains `Default_Column_Gap: 2`
- And the output contains `Default_Left_Column_Cap_Percent: 40`
- And the output contains `Default_Max_Levenshtein_Distance: 3`
- And the output contains `Default_Max_Suggestions: 3`

## Scenario: the process-wide terminal width is honoured

- When I run `./bin/defaults_demo`
- Then the output contains `Mode before assignment: AUTO`
- And the output contains `Mode after assignment: FORCED`
- And the output contains `Resolved_Terminal_Width: 60`

## Scenario: the per-root layout and suggestion policy round-trip

- When I run `./bin/defaults_demo`
- Then the output contains `Get_Help_Layout.Indent: 4`
- And the output contains `Get_Help_Layout.Column_Gap: 3`
- And the output contains `Get_Help_Layout.Left_Column_Cap_Percent: 30`
- And the output contains `Get_Suggestion_Policy.Max_Distance: 2`
- And the output contains `Get_Suggestion_Policy.Max_Count: 1`

## Scenario: the per-root layout is honoured in the rendered help

The getter round-trip above does not prove the layout reaches the renderer.
The rendered help must indent option lines by the configured 4 columns and
separate the option from its description by the 3-column gap; the framework
default would render `  -v, --[no-]verbose  Enable verbose output`.

- When I run `./bin/defaults_demo`
- Then the output contains `    -v, --[no-]verbose   Enable verbose output`

## Scenario: the translation callback renames a help title

- When I run `./bin/defaults_demo`
- Then the output contains `Help at width 60, rendered through the translation callback:`
- And the output contains `Flags:`

## Scenario: the Alire-generated configuration is readable

- When I run `./bin/defaults_demo`
- Then the output contains `Crate_Name: aclida_cli`
- And the output contains `Max_Suggestion_Input_Length = 256`

## Scenario: the exit code constants have their conventional values

- When I run `sh -c "./bin/defaults_demo; echo exit: $?"`
- Then the output contains `Exit_Success = 0`
- And the output contains `Exit_Failure = 1`
- And the output contains `Exit_Usage_Error = 2`
- And the output contains `Exit_Internal = 3`
- And the output contains `exit: 0`
