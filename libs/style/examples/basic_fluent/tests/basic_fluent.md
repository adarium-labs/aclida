# Feature: basic_fluent — Aclida.Style fluent builder API

End-to-end scenarios for `basic_fluent` (run by `tools/run_e2e.sh` in the
example directory). The program builds deterministic capability snapshots, so
the true-color and no-color sections are stable; the "default capability"
section depends on the host and is not asserted.

## Scenario: the demo renders every section and succeeds

- When I run `./bin/basic_fluent`
- Then I get no error
- And the output contains `=== True-color output ===`
- And the output contains `=== No-color output (plain text fallback) ===`
- And the output contains `=== With_Attribute generic form ===`

## Scenario: the fluent chain composes SGR at true color

- When I run `sh -c "./bin/basic_fluent | cat -v"`
- Then the output contains `^[[1;3;38;2;255;80;80;100mSection Header^[[0m`
- And the output contains `^[[4;36mBody paragraph text.^[[0m`
- And the output contains `^[[1;3;38;2;100;200;100mBold+Italic+Green^[[0m`

## Scenario: the no-color snapshot falls back to plain text

- When I run `./bin/basic_fluent`
- Then the output contains `Merging bold and Italic+Green = Bold+Italic+Green`

## Scenario: With_Attribute emits the strikethrough attribute

- When I run `sh -c "./bin/basic_fluent | cat -v"`
- Then the output contains `^[[9;33mDeprecated API^[[0m`
