# W3 phase 1 packet — mechanical census of the test suite (A25)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w3-review`,
branch `track2/w3-review`, created from `track2/w2-integration` at `f0f3743` (all of W2 + help
contract v2 + W2-COV integrated, full gate green). ONE attempt.

## GOAL

A fact base for the W3 test-quality review of `libs/cli/tests/src/` (173 files, ~74k lines):
every test routine located, classified and flagged by MECHANICAL checks, so that three reviewers
can each take a third of the files and spend their judgment on the flagged hotspots. You
measure; you never fix a test.

## SCOPE

`libs/cli/tests/src/**` (the AUnit suite of `libs/cli`, incl. the test seams), plus
`libs/cli/tests/probe_help_surface/` and `libs/cli/tests/scripts/` for the probe wiring. Context
you may read: `requirements/llr/*.yaml` (statement ids, `verification`), the trace inventories
produced by `gmake trace-check` (`obj/analysis/test_inventory.json`, `code_inventory.json`), the
`Makefile` trace targets, `libs/cli/tests/src/aclida_cli_tests.adb` (suite registration).

## CENSUS (each item: the exact command / script, the counts, and the full list of hits with
## file:line and routine name)

1. Inventory: every test routine (`procedure Test_*` registered through AUnit), per file:
   count, registered or not (a routine defined but never registered = finding), and the total
   (should match the 2055 tests the runner reports — reconcile any difference).
2. Vacuous or always-true assertions: `Assert (True…)`, `Assert (X = X)`, assertions on a
   constant, `Assert (not False)`, assertion messages without a condition, conditions that are
   literally true after constant folding (best effort, list the pattern used). Carried item
   W3-P1: `aclida_typed_relationships_tests.adb` citing llr_9_val.16/.17 — confirm and extend.
3. Routines with NO assertion at all (no `Assert`, no `AUnit.Assertions.*`, no helper that
   asserts — list the helpers you treat as asserting).
4. Exception swallowing: handlers `when others => null;`, `when others =>` that do not
   re-raise or `Assert (False…)`, `exception` blocks in tests that turn a failure into a pass;
   expected-exception tests that would also pass if NO exception is raised (no
   `Assert (False, "expected …")` after the call).
5. Trace tags: routines without any `--@covers` tag (TAG-GAP), tags naming an id that does not
   exist in `requirements/`, tags on statements whose `verification` is not `test`; the number of
   LLRs covered ONLY by suite-level / inherited tags vs by a routine-level tag (the "inherited"
   census the R2 re-tagging batch needs). Use the trace tool's own inventory where possible.
6. Duplicates and dead code: identical routine bodies (normalised whitespace), duplicate
   routine names across files, test files not registered in `aclida_cli_tests.adb`, helpers
   never called.
7. Runtime-only defects (A7 lesson — the test-generation `-gnatc` oracle missed them):
   declarations that could fail at elaboration (range-constrained objects initialised outside
   their range, e.g. `Command_Id := 0`), use of reserved exit codes in fixtures, global mutable
   state shared between tests without reset (list package-level variables in test bodies and
   whether each test resets them).
8. Weakening signals: `Assert` messages or comments containing "TODO", "FIXME", "skip",
   "disabled", "temporarily", "known failure", "workaround"; commented-out `Assert` lines.
9. Size and shape: per file line count and routine count; the 15 longest routines; files over
   2,000 lines.
10. Compiler style warnings of the test crate (`-gnatyc` etc., carried item): build the test
    project and count the warnings per kind and per file (no fix).

## SLICING PROPOSAL

From the census, propose THREE balanced slices of the files (by lines AND by flag density) for
the three reviewers — Terra (correctness of the assertions vs the LLRs), Sol (edge cases and
missing negative tests), Opus (integrity lead: weakened / gamed tests, coverage gaps) — e.g. by
feature area (parsing / validation / help / hooks+execution / types / misc), with each slice's
file list, line total and hotspot list.

## OUTPUT

`workflow/track2-review-campaign/W3-census.md` (summary table first, then one section per census
item with the full hit lists, then the slicing proposal) and the scripts you used under
`workflow/track2-review-campaign/W3-census/` (shell / awk / Python run via `uv run` or plain
`python3 script.py` — NOT `python3 -c`, the shell policy blocks inline interpreters). Commit both
on `track2/w3-review` (Conventional Commits, no Co-Authored-By).

## RULES

- SERENA FIRST: `activate_project` with path
  `/Users/heziode/.paseo/worktrees/17iq30tk/track2-w3-review`, then `initial_instructions`; use
  Serena (`get_symbols_overview`, `find_symbol`, `find_referencing_symbols`) for symbol-level
  questions (registered routines, helpers, references); scripts / grep for bulk pattern counts.
- DO NOT edit any test, source, requirement or doc; never write `requirements/signoffs.yaml` or
  run `gmake signoff`; never merge, rebase or push.
