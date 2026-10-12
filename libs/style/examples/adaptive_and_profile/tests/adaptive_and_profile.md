# Feature: adaptive_and_profile — Color_Profile and Adaptive_Color

End-to-end scenarios for `adaptive_and_profile` (binary
`adaptive_and_profile_main`, run by `tools/run_e2e.sh` in the example
directory). The adaptive colors depend on the host background detection, so the
scenarios assert only the deterministic construction and the directly pinned
profile renders.

## Scenario: the demo renders every section and succeeds

- When I run `./bin/adaptive_and_profile_main`
- Then I get no error
- And the output contains `=== Color_Profile construction ===`
- And the output contains `=== Background detection cache API ===`
- And the output contains `True_Color capabilities ===`
- And the output contains `Extended_256 capabilities ===`
- And the output contains `host terminal capabilities ===`

## Scenario: the hex constructor parses and the detection strategy mutates

- When I run `./bin/adaptive_and_profile_main`
- Then the output contains `Hex parse ok ("#B8860B"): TRUE`
- And the output contains `Current strategy: CACHED_WITH_AUTO_INVALIDATION`
- And the output contains `After Set_Background_Detection_Strategy (Always_Check): ALWAYS_CHECK`

## Scenario: the pinned Dark profile renders gold at true color and 256 color

- When I run `sh -c "./bin/adaptive_and_profile_main | cat -v"`
- Then the output contains `^[[3;38;2;255;215;0m! Warning (profile direct)^[[0m`
- And the output contains `^[[3;38;5;220m! Warning (profile direct)^[[0m`
