# Feature: git_like_app — nested sub-commands and aliases

End-to-end scenarios for `git_like_app` (the `mygit` command, run by
`tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges standard
error into the output.

## Scenario: without a command the root handler prints the overview

- When I run `./bin/git_like_app`
- Then I get no error
- And the output contains `usage: mygit <command> [<args>]`
- And the output contains `Run 'mygit <command> --help' for command help.`

## Scenario: status reports a clean working tree

- When I run `./bin/git_like_app status`
- Then I get no error
- And the output contains `On branch main`
- And the output contains `nothing to commit, working tree clean`
- And the output does not contain `[verbose]`

## Scenario: the st alias runs status

- When I run `./bin/git_like_app st`
- Then I get no error
- And the output contains `nothing to commit, working tree clean`

## Scenario: the global verbose flag is seen by status

- When I run `./bin/git_like_app -v status`
- Then I get no error
- And the output contains `[verbose] Checking repository status...`
- When I run `./bin/git_like_app status --verbose`
- Then the output contains `[verbose] Checking repository status...`

## Scenario: status --no-verbose reads the flag value

`--no-verbose` sets the verbose flag to false; the handler must read the value,
so the verbose banner is not printed.

- When I run `./bin/git_like_app status --no-verbose`
- Then I get no error
- And the output contains `nothing to commit, working tree clean`
- And the output does not contain `[verbose]`

## Scenario: commit records the given message

- When I run `./bin/git_like_app commit -m "Initial commit"`
- Then I get no error
- And the output contains `[main abc1234] Initial commit`
- And the output contains ` 2 files changed, 15 insertions(+), 3 deletions(-)`
- And the output does not contain `[staging all changes]`

## Scenario: the ci alias commits and stages everything with -a

- When I run `./bin/git_like_app ci -m msg -a`
- Then I get no error
- And the output contains `[staging all changes]`
- And the output contains `[main abc1234] msg`

## Scenario: commit without a message is refused through Report_Error

The handler reports the missing message on the captured option handle
(ADR-0030): the diagnostic goes to standard error with the root usage code,
not the handler's own `usage:` line and exit 1.

- When I run `sh -c "./bin/git_like_app commit; echo exit: $?"`
- Then the output contains `error: no commit message provided`
- And the output contains `exit: 2`
- And the output does not contain `usage: mygit commit -m <message>`
- And the output does not contain `Aborting commit due to empty commit message.`

## Scenario: an explicit empty message reaches the handler

FUNC-PARSE-030 AC1 (ADR-0031): `-m ""` binds the empty value, so the handler
tells "empty" (`Aborting commit ...`) from "not given". `--message=` is the
same value in the attached form. Like the missing-message branch, this branch
reports through `Ctx.Report_Error` on the captured option handle (ADR-0030):
the diagnostic carries the `-m ''` span and the root usage code.

- When I run `sh -c "./bin/git_like_app commit -m ''; echo exit: $?"`
- Then the output contains
```
error: Aborting commit due to empty commit message.
  |
  | mygit commit -m ''
  |              -- ^^
```
- And the output contains `exit: 2`
- And the output does not contain `error: no commit message provided`
- And the output does not contain `requires a value`
- And the output does not contain `[main abc1234]`
- When I run `sh -c "./bin/git_like_app commit --message=; echo exit: $?"`
- Then the output contains `Aborting commit due to empty commit message.`
- And the output contains `exit: 2`
- And the output does not contain `requires a value`
- When I run `sh -c "./bin/git_like_app commit --message ''; echo exit: $?"`
- Then the output contains `Aborting commit due to empty commit message.`
- And the output contains `exit: 2`

## Scenario: the message option without its value is a usage error

The insertion point is just after the option.

- When I run `sh -c "./bin/git_like_app commit --message; echo exit: $?"`
- Then the output is
```
error: option '--message' requires a value
  |
  | mygit commit --message
  |                       ^
  = help: write a value after '--message'
exit: 2
```

## Scenario: branch lists local branches, and remote ones with -a

- When I run `./bin/git_like_app branch`
- Then I get no error
- And the output contains `* main`
- And the output contains `  feature/new-feature`
- And the output does not contain `remotes/origin/main`
- When I run `./bin/git_like_app br -a`
- Then the output contains `  remotes/origin/main`
- And the output contains `  remotes/origin/develop`

## Scenario: remote without a sub-command lists the remotes

- When I run `./bin/git_like_app remote`
- Then I get no error
- And the output is
```
origin
upstream
```

## Scenario: remote add registers a remote

- When I run `./bin/git_like_app remote add origin https://github.com/user/repo.git`
- Then I get no error
- And the output is `Added remote 'origin' -> https://github.com/user/repo.git`

## Scenario: remote add without the url is a usage error

- When I run `sh -c "./bin/git_like_app remote add origin; echo exit: $?"`
- Then the output contains `error: the argument '<url>' is required`
- And the output contains `exit: 2`
- And the output does not contain `Added remote`

## Scenario: remote add with an unknown option points at the option

`<url>` is an argument, not an option: `--url` is an unknown option of
`remote add`, and the marker is on the `--url` token.

- When I run `sh -c "./bin/git_like_app remote add origin --url x; echo exit: $?"`
- Then the output is
```
error: unknown option '--url'
  |
  | mygit remote add origin --url x
  |                         ^^^^^
exit: 2
```

## Scenario: remote remove and its rm alias remove a remote

- When I run `./bin/git_like_app remote remove origin`
- Then I get no error
- And the output is `Removed remote 'origin'`
- When I run `./bin/git_like_app remote rm origin`
- Then I get no error
- And the output is `Removed remote 'origin'`

## Scenario: remote list prints each remote once

- When I run `./bin/git_like_app remote list`
- Then I get no error
- And the output is
```
origin
upstream
```

## Scenario: remote list -v prints the fetch and push URLs

- When I run `./bin/git_like_app remote list -v`
- Then I get no error
- And the output is
```
origin  https://github.com/user/repo.git (fetch)
origin  https://github.com/user/repo.git (push)
upstream  https://github.com/org/repo.git (fetch)
upstream  https://github.com/org/repo.git (push)
```
- When I run `./bin/git_like_app remote ls -v`
- Then the output contains `upstream  https://github.com/org/repo.git (push)`

## Scenario: stash sub-commands

- When I run `./bin/git_like_app stash push -m WIP`
- Then I get no error
- And the output contains `Saved working directory and index state`
- And the output contains `  WIP`
- When I run `./bin/git_like_app stash pop`
- Then I get no error
- And the output contains `Dropped stash@{0}`
- When I run `./bin/git_like_app stash ls`
- Then I get no error
- And the output contains `stash@{1}: On main: def5678 Earlier work`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/git_like_app bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `= help: to list the commands, run 'mygit --help'`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/git_like_app remote ad; echo exit: $?"`
- Then the output is
```
error: unknown command 'ad'
  |
  | mygit remote ad
  |              ^^
  = help: a similar command exists: 'add'
exit: 2
```

## Scenario: the deprecated co alias warns and still runs (KI-034)

`checkout` (alias `co`) is deprecated. The warning names the word as typed,
goes to standard error, and the handler still runs.

- When I run `sh -c "./bin/git_like_app co; echo exit: $?"`
- Then the output is
```
warning: command 'co' is deprecated
  |
  | mygit co
  |       --
  = note: use 'branch' or 'switch' instead
* main
  develop
  feature/new-feature
exit: 0
```
- When I run `sh -c "./bin/git_like_app co 2>/dev/null"`
- Then the output does not contain `warning:`
- And the output contains `* main`
- When I run `sh -c "./bin/git_like_app checkout >/dev/null"`
- Then the output contains `warning: command 'checkout' is deprecated`

## Scenario: the root help lists the commands and the deprecation

- When I run `./bin/git_like_app --help`
- Then I get no error
- And the output contains `Usage: mygit [OPTIONS] [COMMAND]`
- And the output contains `-v, --[no-]verbose`
- And the output contains `(DEPRECATED: use 'branch' or 'switch' instead) Switch branches`
- And the output contains `remote      Manage set of tracked repositories`
- And the output contains `stash       Stash changes in a dirty working directory`

## Scenario: the help of a deprecated command shows the deprecation (KI-034)

- When I run `./bin/git_like_app checkout --help`
- Then the output contains `(DEPRECATED: use 'branch' or 'switch' instead) Switch branches`
- When I run `./bin/git_like_app co --help`
- Then the output contains `(DEPRECATED: use 'branch' or 'switch' instead) Switch branches`

## Scenario: remote --help shows the remote sub-commands

- When I run `./bin/git_like_app remote --help`
- Then I get no error
- And the output contains `Usage: mygit remote [OPTIONS] [COMMAND]`
- And the output contains `add     Add a remote named <name> for the repository at <url>`
- And the output contains `list    Show all configured remotes`

## Scenario: remote add --help shows the usage of add

- When I run `./bin/git_like_app remote add --help`
- Then I get no error
- And the output contains `Usage: mygit remote add [OPTIONS] <name> <url>`
- And the output contains `<url>   Repository URL  (required)`

## Scenario: the version flag prints the application version

- When I run `./bin/git_like_app --version`
- Then the output is `mygit 1.0.0`
- And I get no error
