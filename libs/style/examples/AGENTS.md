# CLI EXAMPLES

11 example applications demonstrating framework usage. Each has own `.gpr` + `alire.toml`.

## EXAMPLES
| App | Demonstrates |
|-----|-------------|

## HOW TO ADD

1. Use the alire skill to create a project.
2. In `alire.toml`, add dependency to the lib used (e.g. `aclida_style`) and pin to the grandap folder (`aclida_style = { path = "../.." }`)
4. Add to aggregate the new gpr path `<name>/<gpr_name>.gpr`
5. Build: `cd examples/{name} && alr build && alr run`
