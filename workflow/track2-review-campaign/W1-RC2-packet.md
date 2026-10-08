# Remediation packet W1-RC2 — conversion follow-ups (human TAKE, A1 (3))

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-rc`, branch `track2/w1-rc-conversion`,
on top of `e4aa1ba` (W1-RC fix, re-review SHIPS). ONE attempt: a gate still
red after 3 local fix tries = STOP and report.

## GOAL

Three taken findings on `Aclida.Conversion` (libs/common): T5, RC-T1, RC-N1.

## CONTEXT / SPEC

Read `workflow/track2-review-campaign/W1-RC-report.md` first (what the fix did).

1. **T5** (opus F9, P2): the non-generic `To_Integer`, `To_Long_Integer`,
   `To_Long_Long_Integer` do NOT trim leading/trailing spaces, while
   `Signed_Conversion` / `Modular_Conversion` do ("ignores leading and
   trailing spaces, as T'Value does", `aclida-conversion.ads` ~137). Make the
   three non-generic functions trim exactly like the generics (same helper,
   same character set), so `To_Integer (" 42")` and
   `Signed_Conversion (Integer).To_Signed (" 42")` agree. Fix the stale
   per-function comment (`aclida-conversion.ads` ~92 says "decimal digits,
   optional leading minus sign, underscores" while the package header
   accepts 0x/0o/0b, based literals and `+`): describe what is really
   accepted. Check whether the float/fixed entry points trim; if they do
   not, report it (do not change them).
2. **RC-T1** (terra re-review F1, P2): extend the boundary tests
   (`libs/common/tests/src/aclida_conversion_tests.adb`, the
   `Exact_Boundary_Test_Case`, `--@covers llr_9_val.20`) — table-driven where
   it fits:
   - lower bound − 1 → Failure for `Long_Integer` and `Long_Long_Integer`
     (and `Integer`);
   - Big_Integer-sized hexadecimal (`0x7FFF_FFFF_FFFF_FFFF`,
     `0x8000_0000_0000_0000`) and Ada-based (`16#7FFF_FFFF_FFFF_FFFF#`) literals
     through each of the three integer entry points, at the bound and one
     past;
   - one fixed type with a non-binary Small (e.g.
     `type Deci is delta 0.1 range -1.0E15 .. 1.0E15` with `for Deci'Small use 0.1`):
     `'First`, `'Last` succeed exactly, one Small past each → Failure.
   If a new test exposes a real defect, report it and STOP (do not fix
   beyond T5/RC-N1 scope).
3. **RC-N1** (terra re-review F2, P3): one comment line on `To_Fixed` in the
   spec stating the behavior: a numeral is converted exactly (no Long_Float
   intermediate), so a literal beyond Long_Float range yields the fixed-point
   range error (or succeeds for an in-range wide fixed type).

## GATE (paste the tail of each into the report)

1. `cd libs/common && alr build` and `alr build --release` — zero messages.
2. libs/common tests (`cd libs/common/tests && alr build && ./bin/aclida_common_tests`) — 0 failures.
3. `cd libs/cli && alr build` and `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
5. `gmake trace-check` — 0 errors.

Commit on `track2/w1-rc-conversion` (`fix(conversion): ...` / `test(conversion): ...`,
no Co-Authored-By). Append "## W1-RC2" to
`workflow/track2-review-campaign/W1-RC-report.md`: per item what changed,
the trimming behavior before/after, any defect a new test exposed, gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles,
  `requirements/conops.md`; touch files outside `libs/common/src`,
  `libs/common/tests/src` and the report.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers that turn a run-time error into `Failure`.
- Delete, skip or weaken a test.
