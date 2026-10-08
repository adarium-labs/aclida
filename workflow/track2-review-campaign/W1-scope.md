# W1 — frozen scope (parsing core)

- Baseline commit: `193bce1` (main; code identical to the campaign baseline
  `273ef04` — 193bce1 only adds `workflow/track2-review-campaign/plan.md`).
- Review workspace: `~/.paseo/worktrees/17iq30tk/track2-w1-review`
  (branch `track2/w1-review`, read-only intent).
- Mode: whole-file review of the scope at baseline (no diff exists — this is
  the pre-release audit of shipped code).

## Files (19 files, 4,130 lines)

`libs/common/src/` (all — 1,094 lines):

- `aclida.ads`
- `aclida-containers.ads`, `aclida-containers-integer_vectors.ads`,
  `aclida-containers-string_vectors.ads`, `aclida-containers-string_vectors.adb`
- `aclida-conversion.ads`, `aclida-conversion.adb`
- `aclida-errors.ads`, `aclida-errors.adb`
- `aclida-results.ads`, `aclida-results.adb`

`libs/cli/src/` parsing core (3,036 lines):

- `aclida-cli-parsing.ads`, `aclida-cli-parsing-tokens.ads`
- `aclida-cli-parsing-lexer.ads`, `aclida-cli-parsing-lexer.adb`
- `aclida-cli-parsing-parser.ads`, `aclida-cli-parsing-parser.adb`
- `aclida-cli-parsing-ast.ads`, `aclida-cli-parsing-ast.adb`

## Context the reviewers may read (not in scope — no findings filed against it)

- Callers of the scope in `libs/cli/src/` (e.g. `aclida-cli-commands-root_command.adb`)
  only to judge how the API is used.
- `requirements/llr/*.yaml` statements cited by `--@covers` / `implemented_by`.
- `AGENTS.md`, `libs/cli/src/AGENTS.md`, `libs/common/src/AGENTS.md`,
  `.opencode/ada-style-guide.md`.
- Tests in `libs/cli/tests/src/` and `libs/common/tests/` that exercise the scope
  (test-quality findings are W3's; only file a test finding here when a scope
  behavior has no test at all).

## Out of scope (do not file)

- Track 3 items: X3 check-then-add exception channel, proof scope widening,
  the 44 unproved checks.
- Style nits the formatter catches.
- W2 territory: validation, hooks, help/help-generation.
