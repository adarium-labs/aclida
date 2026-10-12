# Feature: colors_and_downsampling — hex parsing and color-level downsampling

End-to-end scenarios for `colors_and_downsampling` (run by `tools/run_e2e.sh` in
the example directory). The program is self-contained (deterministic
capabilities) and takes no argument.

## Scenario: the demo renders every section and succeeds

- When I run `./bin/colors_and_downsampling`
- Then I get no error
- And the output contains `=== #RRGGBB parsing ===`
- And the output contains `=== #RGB shorthand (digit duplication) ===`
- And the output contains `=== Invalid hex inputs ===`
- And the output contains `=== Named 16-color helpers ===`

## Scenario: valid hex parses and downsamples at each color level

- When I run `sh -c "./bin/colors_and_downsampling | cat -v"`
- Then the output contains `Hex #ff5733 parsed OK`
- And the output contains `  TrueColor : ^[[1;38;2;255;87;51mHello from #ff5733^[[0m`
- And the output contains `  256-color : ^[[1;38;5;203mHello from #ff5733^[[0m`
- And the output contains `  16-color  : ^[[1;91mHello from #ff5733^[[0m`

## Scenario: 3-digit shorthand expands by digit duplication

- When I run `./bin/colors_and_downsampling`
- Then the output contains `Hex #f80 parsed OK`
- And the output contains `Hex #ada parsed OK`

## Scenario: invalid hex is rejected through the Err path

- When I run `./bin/colors_and_downsampling`
- Then the output contains `Hex ff5733 rejected: missing # prefix`
- And the output contains `Hex #gg0000 rejected: invalid hex digit at position 2`
- And the output contains `Hex #12345 rejected: length must be 4 or 7 characters`

## Scenario: named 16-color helpers render at Basic_16

- When I run `sh -c "./bin/colors_and_downsampling | cat -v"`
- Then the output contains `^[[1;93;44mBright Yellow on Blue^[[0m`
- And the output contains `^[[1;93;44mSame style at True_Color caps^[[0m`
