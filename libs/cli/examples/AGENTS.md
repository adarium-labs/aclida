# CLI EXAMPLES

27 example applications demonstrating framework usage. Each has its own `.gpr` + `alire.toml`.

## EXAMPLES
| App | Demonstrates |
|-----|-------------|
| `hello_world` | Minimal setup, single argument, captured handles |
| `flags_demo` | Boolean flags, short/long forms, negation |
| `options_demo` | Typed options with defaults, delimited values, default hint |
| `subcommands_app` | Hierarchical command tree |
| `validation_app` | Type constraints and validation |
| `help_demo` | Help pipeline customization (order, hide/show, renderers) |
| `git_like_app` | Complex real-world CLI (subcommands, global options) |
| `package_manager_app` | Production-like CLI |
| `completion_demo` | Shell completion providers and value hints |
| `defaults_demo` | Framework defaults, per-root tunables, i18n |
| `value-provider-dotenv` | Pluggable value provider with a `.env` backend |
| `env_vars` | Standalone typed environment variables |
| `env_mapping` | Environment-variable mapping and precedence |
| `positional_args_demo` | Typed and string positional arguments |
| `constrained_strings_demo` | Constrained string arguments and validators |
| `relationships_demo` | Argument relationships/conflicts |
| `advanced_parsing` | Edge cases in parsing |
| `ls_like` | POSIX-style short options, optional-value `--color[=WHEN]` |
| `help_styles_demo` | Per-root help palette and error palette |
| `hook_points` | Named hook points API |
| `telemetry_hook` | Hooks reading command data for telemetry |
| `prerequisites` | Login-gated command execution via prerequisites |
| `showcase_app` | Exhaustive framework demonstration |
| `command-shortcuts` | Single-token argv expansion via providers |
| `doc_producer_demo` | Producer app whose registry dump feeds aclida-doc |
| `custom_shell` | Application-registered completion shell backend (ADR-0038) |
| `raw_argv_demo` | Raw argv octets and UTF-8 text of a string argument (`Get_Raw_Value`, `Get_Value`) |

## HOW TO ADD
1. Copy `hello_world/` as scaffold
2. Create `alire.toml` with `[[depends-on]] aclida_cli = "*"`
3. Create `{name}.gpr` importing `aclida_cli.gpr`
4. Add to aggregate `aclida_cli_examples.gpr` (keep all 26 entries: the list is a gate)
5. Build: `cd examples/{name} && alr build && alr run`
