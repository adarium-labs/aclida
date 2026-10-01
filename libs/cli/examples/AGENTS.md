# CLI EXAMPLES

11 example applications demonstrating framework usage. Each has own `.gpr` + `alire.toml`.

## EXAMPLES
| App | Demonstrates |
|-----|-------------|
| `hello_world` | Minimal setup, single argument |
| `flags_demo` | Boolean flags, short/long forms |
| `options_demo` | Typed options with defaults, delimited values, default hint |
| `subcommands_app` | Hierarchical command tree |
| `validation_app` | Type constraints and validation |
| `help_demo` | Custom help formatting |
| `git_like_app` | Complex real-world CLI (subcommands, global options) |
| `package_manager_app` | Production-like CLI |
| `ls_like` | POSIX-style short options, optional-value `--color[=WHEN]` |
| `relationships_demo` | Argument relationships/conflicts |
| `advanced_parsing` | Edge cases in parsing |

## HOW TO ADD
1. Copy `hello_world/` as scaffold
2. Create `alire.toml` with `[[depends-on]] aclida_cli = "*"`
3. Create `{name}.gpr` importing `aclida_cli.gpr`
4. Add to aggregate `aclida_cli_examples.gpr`
5. Build: `cd examples/{name} && alr build && alr run`
