# Aclida Style Examples

This directory contains example applications demonstrating the Aclida Style lib.

## Examples Overview

| App | Demonstrates | Requirements |
|-----|-------------|--------------|
| `basic_fluent` | `New_Style` + fluent `.With_Foreground/.With_Bold/.With_Italic` chaining; `Default_Style`; `Merge`; `Render` | FUNC-STYLE-010, 011, 015, 016, 020 |
| `colors_and_downsampling` | `Hex` `#RRGGBB` / `#RGB` parsing; named 16-color helpers; `Render` at three `Color_Level` values | FUNC-STYLE-005, 006, 007, 022, 028 |
| `hyperlink_fallback` | `Hyperlink` (total) vs `Try_Hyperlink` (Result); `Plain_Text` and `Text_Then_URL` fallbacks; URL validation error | FUNC-STYLE-030..037 |
| `ansi_and_width` | `Strip_Ansi` round-trip, idempotency, lone-ESC tolerance; `Visible_Width` on ASCII / CJK / emoji / styled | FUNC-STYLE-040..046, 050, 051, 052 |
| `adaptive_and_profile` | `Color_Profile` (`With_True_Color` RGB / hex, `With_Color_256`); `Adaptive_Color_For`; `With_Unknown_Background_Fallback`; background-detection cache (`Current_Background_Mode`, strategy, refresh) | FUNC-STYLE-060, 061, 063, 070..087, 091 |

## Building

Build all examples at once from this directory:

```bash
alr build
```

Or build and run an individual example:

```bash
cd basic_fluent && alr build && ./bin/basic_fluent
cd colors_and_downsampling && alr build && ./bin/colors_and_downsampling
cd hyperlink_fallback && alr build && ./bin/hyperlink_fallback
cd ansi_and_width && alr build && ./bin/ansi_and_width
cd adaptive_and_profile && alr build && ./bin/adaptive_and_profile_main
```

## License

Apache-2.0 WITH LLVM-exception
