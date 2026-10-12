# Feature: ansi_and_width — Strip_Ansi and Visible_Width

End-to-end scenarios for `ansi_and_width` (run by `tools/run_e2e.sh` in the
example directory). The program is self-contained (deterministic capabilities)
and takes no argument.

## Scenario: the demo renders every section and succeeds

- When I run `./bin/ansi_and_width`
- Then I get no error
- And the output contains `=== Strip_Ansi: CSI (SGR) sequence ===`
- And the output contains `=== Strip_Ansi round-trip via Render ===`
- And the output contains `=== Strip_Ansi idempotency ===`
- And the output contains `=== Strip_Ansi: malformed / lone ESC ===`
- And the output contains `=== Visible_Width: plain ASCII ===`
- And the output contains `=== Visible_Width: CJK + emoji (umwi delegation) ===`
- And the output contains `=== Visible_Width invariant across Render ===`

## Scenario: Strip_Ansi removes SGR, tolerates a lone ESC and is idempotent

- When I run `./bin/ansi_and_width`
- Then the output contains `  Stripped: Hello, World!`
- And the output contains `  Round-trip equal: TRUE`
- And the output contains `  Idempotent: TRUE`
- And the output contains `  Stripped: beforeafter`

## Scenario: Visible_Width is invariant across a styled render

- When I run `./bin/ansi_and_width`
- Then the output contains `  Invariant holds: TRUE`
