VERDICT: DO NOT SHIP

```json
[
  {
    "id": "W5-SOL-001",
    "priority": "P1",
    "confidence": 0.97,
    "category": "tutorial/setup",
    "file": "docs/guide/tutorials/01-getting-started.md",
    "line": 43,
    "statement": "A newcomer with the documented prerequisite (an Aclida clone) is blocked at Step 2. The alr with command resolves sibling path pins immediately, but the six required sibling checkouts are mentioned only afterwards, without clone commands, repository locations or required revisions. Supply an actionable sibling setup before alr with, or link a complete setup procedure. The supplied review environment's existing symlinks conceal this problem.",
    "evidence": {
      "commands": [
        "python3 /tmp/w5-sol/newcomer.py (creates a scratch Aclida copy without pre-existing sibling checkouts)",
        "cd /tmp/w5-sol/newcomer && alr -s /tmp/w5-sol/settings -n init --bin fresh_cli",
        "cd /tmp/w5-sol/newcomer/fresh_cli && alr -s /tmp/w5-sol/settings -n with aclida_cli --use=/tmp/w5-sol/newcomer/aclida/libs/cli"
      ],
      "actual_output": "init exit 0: Success: fresh_cli initialized successfully.\nwith exit 1:\nERROR: Invalid manifest in pinned crate at /private/tmp/w5-sol/newcomer/aclida/libs/cli:\nERROR: Failed to load alire.toml:\nERROR:    Loading release from manifest: alire.toml:\nERROR:    pins:\nERROR:    anystrings:\nERROR:    Pin path is not a valid directory: /private/tmp/w5-sol/newcomer/anystring",
      "control": "With all six siblings already present, the documented worktree path pin resolves successfully (exit 0), and the verbatim tutorial builds with its documented -gnat2022 switch in the scratch copy (exit 0)."
    }
  },
  {
    "id": "W5-SOL-002",
    "priority": "P2",
    "confidence": 1.0,
    "category": "documentation/contradiction",
    "file": "docs/guide/how-to/validate-input.md",
    "line": 25,
    "statement": "The blanket statement that every validation failure returns 2 (or 64) and prevents the handler from running contradicts the documented As_Warning modifier. A failing warning rule prints a warning and permits successful execution. Qualify the statement as error/fatal failures and distinguish warning-only runs.",
    "evidence": {
      "commands": [
        "python3 /tmp/w5-sol/variants.py",
        "In the scratch copy of the complete example, replace Rel.Exactly_One ([Prod, Staging]) with Rules.As_Warning (Rel.Exactly_One ([Prod, Staging])); build with alr -s /tmp/w5-sol/settings -n build",
        "cd /tmp/w5-sol/validate_input && ./bin/validate_input"
      ],
      "actual_output": "build exit 0\nstdout: deploying on port 8080\nstderr:\nwarning: one of '--prod', '--staging' is required\n  |\n  | deploy\n  |       ^ add one of them here\n  = help: add one of '--prod', '--staging'\nprocess exit: 0",
      "source_confirmation": "The same page says As_Warning reports without blocking the handler. root_command.adb:7193-7194 blocks execution only when Diag.Has_Errors (Diags)."
    }
  }
]
```

Review scope: git diff 28b7624..8f5dad3, with the tutorial, validation how-to and exit-code reference prioritized. Findings above concern newly written guide text. Existing implementation behavior was used as the oracle, not reported as a new code defect.

Execution results:

- Alire 2.1.0, GNAT 16.1.0. All three complete guide programs were extracted verbatim and compiled through `alr build`, with the tutorial's `-gnat2022` addition; each exited 0. Source dependencies and Alire settings/cache were copied into `/tmp/w5-sol` for the subsequent controlled builds. Existing dependency/toolchain artifacts were copied, so this is not a clean network installation test.
- Tutorial: no arguments => `Hello, World!`, exit 0; `--help` => displayed guide help, exit 0; `--version` and positional `version` => `hello_cli 0.1.0`, exit 0. **Q1 is reproduced and honestly documented**, not a finding against this diff.
- `--bogus` => unknown-option diagnostic, exit 2; `--tims 2` => displayed suggestion for `--times`, exit 2; `--times 9` => displayed range diagnostic, exit 2. `Alice --times 3` and `Alice -s -t 2` match the shown greetings.
- Empty positional `''` => `Hello, !`, exit 0; `--times=` => `error: value '' is not an integer in the range 1 .. 5`, exit 2. Repeated `--times 2 --times 3` => `error: option '--times' cannot be used more than once`, occurrence spans and removal hint, exit 2. These do not contradict an explicit guide promise, but are useful tutorial additions.
- Validation: `--staging` => deployment, exit 0; port 80 and short sensitive token => shown diagnostics, exit 2. `--json --yaml` reports both nonfatal rule errors, exit 2; `--prod --json --yaml` reports only the first fatal rule, exit 2. All displayed example results match. Empty sensitive token also fails generically with exit 2; port 0 fails conversion with exit 2.
- Exit-code example: normal => REJECTED_RESERVED, exit 0; `--fail` => service unavailable, exit 69; `--reject` => policy error, exit 4; `--bogus` => unknown-option diagnostic, exit 2. Help lists the documented plain bundle plus 69.
- Changing only the scratch example's style to `Style_Sysexits`: `--bogus` exits 64, `--reject` exits 78, `--fail` remains 69, normal remains 0. A scratch declaration probe returns REJECTED_RESERVED for each of 2/3/4/64/78 and DECLARED for 0/1/70. These reference claims are correct.
- Relative links in the three focused pages resolve. Existing '(planned)' entries identify pages still absent; no newly introduced dangling promise requiring a separate finding was established. Direct-mode prose states the built-in-name exception; no undisclosed contradiction was found there.

Reproduction assets: `/tmp/w5-sol/setup.py`, `run.py`, `prepare.py`, `check.py`, `newcomer.py`, `variants.py`, `reserved.py`; verbatim runtime logs in `runs-hello_cli.json` and `runs-validate_input.json`. Variant scripts restore source text after execution; binaries may still reflect the last probe variant.

Reviewer execution incident (not a product finding): the lean-ctx shell rejected `/tmp/w5-sol` as a working directory and silently ran the initial `alr init` in the worktree instead. It created an untracked `hello_cli/`. Later, a pin-replacement command failed, and an incorrectly sequenced build ran once with the original worktree dependency pin, potentially changing generated artifacts there and in its external sibling dependencies. This violated the requested read-only constraint and was disclosed during the review. No tracked source/document edits or commits were made. Subsequent builds used the scratch copy, with explicit Python subprocess working directories. Final `git status --short` is `?? hello_cli/`; the accidentally created directory and generated artifacts were left untouched to avoid further changes to the shared worktree. Consequently this run cannot be represented as a fully read-only execution audit.
