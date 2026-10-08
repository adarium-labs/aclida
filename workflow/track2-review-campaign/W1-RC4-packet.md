# Remediation packet W1-RC4 — float / fixed entry points trim like the integer ones (human TAKE, A3 "RC2-N1: treat it")

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-rc`, branch `track2/w1-rc-conversion`,
on top of `e62d8e6` (W1-RC3). ONE attempt: a gate still red after 3 local
fix tries = STOP and report.

Ada conventions (gitignored, NOT in this worktree — read them from the main
checkout, read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
and `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

Every `Aclida.Conversion` entry point treats surrounding spaces the same way:
`To_Float`, `To_Long_Float`, `To_Long_Long_Float`, the generic float
conversion (if any) and `To_Fixed` ignore leading and trailing spaces exactly
like the integer entry points and the generics (W1-RC2 / T5).

## CONTEXT

- Read `workflow/track2-review-campaign/W1-RC-report.md` § W1-RC2 (T5: the
  integer entry points now share `Parse_Integer_Literal`, trimming with
  `Ada.Strings.Fixed.Trim (..., Both)`) — the worker there reported that the
  float/fixed entry points still pass raw bytes to `Parse_String` and
  `Radix_Literals` rejects surrounding spaces as `Invalid_Character`.
- Code: `libs/common/src/aclida-conversion.adb` (`Parse_String`, the float
  helpers, `To_Fixed` / `Fixed_Point_Conversion`), spec comments in
  `aclida-conversion.ads`.

## SPEC

1. Route the float and fixed entry points through the same trimming as the
   integer ones (one shared helper, same characters, both ends). A string of
   only spaces, or empty after trimming, keeps the current failure result.
2. Update the spec comments of the affected functions to say that leading /
   trailing spaces are ignored (as `T'Value` does).
3. Tests FIRST (fail on `e62d8e6`, then pass), in
   `libs/common/tests/src/aclida_conversion_tests.adb`, tagged
   `--@covers llr_9_val.20`: `" 1.5 "` through `To_Float`, `To_Long_Float`,
   `To_Long_Long_Float` and `To_Fixed` (the `Deci` type) → success with the
   same value as `"1.5"`; `"   "` and `""` → failure unchanged; an inner space
   (`"1 .5"`) → still failure.

## GATE (paste the tail of each into the report)

1. `cd libs/common && alr build` and `alr build --release` — zero messages.
2. `cd libs/common/tests && alr build && ./bin/aclida_common_tests` — 0 failures (state the count).
3. `cd libs/cli && alr build` and `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
5. `gmake trace-check` — 0 errors.

Commit on `track2/w1-rc-conversion` (`fix(conversion): trim float and fixed
literals like integer ones`, no Co-Authored-By). Append "## W1-RC4" to
`W1-RC-report.md`: before/after behavior, files, gate tails.

## DO NOT

- Touch the boundary-test helpers or radix cases added by W1-RC3 (a separate
  decision, Q4, is pending on them); touch files outside `libs/common/src`,
  `libs/common/tests/src` and the report.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles,
  `requirements/**`.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers.
- Delete, skip or weaken a test.
