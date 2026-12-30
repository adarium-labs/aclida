# Feature: custom_shell — application-registered completion shell backend

End-to-end scenarios for `custom_shell` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output and matches
blanks and casing exactly.

The example registers a toy Nushell-like backend (`nu`, alias `nushell`) on its
root command before `Run`, so every scenario below exercises the extensible
shell backend API (FUNC-SHELL-009 / ADR-0038) through the built-in `completion`
subcommand.

## Scenario: the root command reports the registered backend

Registration through `Register_Shell_Backend` returned success, so the banner
prints. A collision or a post-`Run` registration would abort with a failure.

- When I run `./bin/custom_shell`
- Then I get no error
- And the output contains `custom_shell: the 'nu' backend (alias 'nushell') is registered`
- And the output contains `custom_shell completion nu         # the custom backend's script`

## Scenario: completion with no positional lists the built-ins then nu

llr_20_shell.45. `$SHELL` is cleared so detection cannot select a backend; the
framework reports `cannot find the current shell` and its `help:` line lists
the registered backends, built-ins first and the registered backend after
them. The scenario mirrors the in-process assertion in
`aclida_shell_backend_tests.adb`; only the names and their order are pinned.

- When I run `sh -c "env -u SHELL ./bin/custom_shell completion"`
- Then the output contains `error: cannot find the current shell`
- And the output contains `write the name of the shell`
- And the output contains `bash`
- And the output contains `zsh`
- And the output contains `fish`
- And the output contains `powershell`
- And the output contains `nu`

## Scenario: completion nu prints the custom backend's script

llr_20_shell.31/.41/.45. The selected backend's own `Generate_Script` output is
written to stdout byte-for-byte.

- When I run `./bin/custom_shell completion nu`
- Then I get no error
- And the output contains `# Nushell completion for custom_shell`

## Scenario: the alias nushell selects the same backend

llr_20_shell.46. Aliases are matched case-insensitively against the registry;
`nushell` resolves to the same `nu` backend, so the script is identical.

- When I run `./bin/custom_shell completion nushell`
- Then I get no error
- And the output contains `# Nushell completion for custom_shell`

## Scenario: an unknown shell selector is a usage error

llr_20_shell.46. The value is listed in the message, derived from the registry
(built-ins with their aliases, then the registered `nu`/`nushell`). The
suggestion is a `help:` line; the parse fails non-raising with exit 2.

- When I run `sh -c "./bin/custom_shell completion csh; echo exit: $?"`
- Then the output contains `error: value 'csh' is not one of the allowed values: 'bash', 'zsh', 'fish', 'powershell'/'pwsh', 'nu'/'nushell'`
- And the output contains `| custom_shell completion csh`
- And the output contains `^^^ for the argument '<shell>'`
- And the output contains `= help: a similar value exists: 'zsh'`
- And the output contains `exit: 2`

## Scenario: completion nu --install writes the backend's script

llr_20_shell.48. The target path comes from the backend's
`Resolve_Install_Path` (`$XDG_CONFIG_HOME`, else `$HOME/.config`, then
`/nushell/completions/<app>.nu`); parent directories are created. `HOME` is
redirected to a scratch directory inside the example, removed afterwards.

- When I run `sh -c "env HOME=./tmp-home XDG_DATA_HOME= XDG_CONFIG_HOME= ./bin/custom_shell completion nu --install; echo exit: $?; test -f tmp-home/.config/nushell/completions/custom_shell.nu && echo installed; rm -rf tmp-home"`
- Then the output contains `Installed custom_shell completions for nu:`
- And the output contains `exit: 0`
- And the output contains `installed`
- And there is no directory `tmp-home`

## Scenario: __complete under nu offers --help with its description

Format_Output writes each candidate as `value<TAB>description` followed by a
line feed. The scenario pins the observed value and description; bbt matches
text, so the TAB separator itself is not asserted.

- When I run `sh -c "env ACLIDA_COMPLETE_SHELL=nu ./bin/custom_shell __complete -- --help"`
- Then the output contains `--help`
- And the output contains `Display this help message and exit`
