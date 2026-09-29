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

## Scenario: commit without a message is refused by the handler

- When I run `sh -c "./bin/git_like_app commit; echo exit: $?"`
- Then the output contains `error: no commit message provided`
- And the output contains `usage: mygit commit -m <message>`
- And the output contains `exit: 1`

## Scenario: the message option without its value is a usage error

The quoted option name is not checked (KI-029).

- When I run `sh -c "./bin/git_like_app commit --message; echo exit: $?"`
- Then the output contains `requires a value`
- And the output contains `exit: 2`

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
- Then the output contains `url: expected exactly 1 value, got 0`
- And the output contains `exit: 2`
- And the output does not contain `Added remote`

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
- Then the output contains `Error: Unknown command 'bogus'.`
- And the output contains `exit: 2`

## Scenario: the root help lists the commands and the deprecation

- When I run `./bin/git_like_app --help`
- Then I get no error
- And the output contains `Usage: mygit [OPTIONS] [COMMAND]`
- And the output contains `-v, --[no-]verbose`
- And the output contains `(DEPRECATED: use 'branch' or 'switch' instead) Switch branches`
- And the output contains `remote      Manage set of tracked repositories`
- And the output contains `stash       Stash changes in a dirty working directory`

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
