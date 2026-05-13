# Aclida Reflow Examples

This directory contains example applications demonstrating the Aclida Style lib.

## Examples Overview

| App | Demonstrates | Requirements |
|-----|-------------|--------------|
| `basic_fluent` | `New_Style` + fluent `.With_Foreground/.With_Bold/.With_Italic` chaining; `Default_Style`; `Merge`; `Render` | FUNC-STYLE-010, 011, 015, 016, 020 |
| `colors_and_downsampling` | `Hex` `#RRGGBB` / `#RGB` parsing; named 16-color helpers; `Render` at three `Color_Level` values | FUNC-STYLE-005, 006, 007, 022, 028 |
| `hyperlink_fallback` | `Hyperlink` (total) vs `Try_Hyperlink` (Result); `Plain_Text` and `Text_Then_URL` fallbacks; URL validation error | FUNC-STYLE-030..037 |
| `ansi_and_width` | `Strip_Ansi` round-trip, idempotency, lone-ESC tolerance; `Visible_Width` on ASCII / CJK / emoji / styled | FUNC-STYLE-040..046, 050, 051, 052 |

## Building

Build all examples at once from this directory:

```bash
alr build
```

Or build and run an individual example:

```bash
cd <exmalpe> && alr build && ./bin/<example_name>
```

## License

Apache-2.0 WITH LLVM-exception
