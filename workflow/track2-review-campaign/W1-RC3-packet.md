# Remediation packet W1-RC3 — portable boundary tests + stale comment (human GO, A2)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-rc`, branch `track2/w1-rc-conversion`,
on top of the W1-RC2 commits (`81d3413`, `3161d1f`). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

## GOAL

The conversion boundary tests hold on any Ada target (no hard-coded 64-bit
values, no range inferred from `'Size`), and the spec documents the exact
fixed-point conversion consistently.

## CONTEXT

- Read `workflow/track2-review-campaign/W1-RC-report.md` (W1-RC + W1-RC2).
- RRC2-F1: `libs/common/tests/src/aclida_conversion_tests.adb` ~816-818
  (`HEX_LL_LAST_IMAGE := "0x7FFF_FFFF_FFFF_FFFF"`, `ADA_LL_LAST_IMAGE :=
  "16#7FFF_FFFF_FFFF_FFFF#"`), ~881-919 (`"-9223372036854775809"`, `'Size`
  comparisons), ~1050 (`Long_Is_64 := Long_Integer'Size = Long_Long_Integer'Size`).
- RRC2-F2: `libs/common/src/aclida-conversion.ads` ~180
  `--  Converts via Long_Float and checks range constraints` contradicts the
  exact-conversion comment under `To_Fixed`.

## SPEC

1. Tests: compute every boundary input from the target type's attributes
   (`T'First`, `T'Last`) with `Ada.Numerics.Big_Numbers.Big_Integers`
   (`To_Big_Integer`, `+ 1` / `- 1`, `To_String` / `Big_Integer'Image` —
   strip the leading space): decimal images, and hexadecimal / Ada-based
   images (write a small test-local helper that renders a Big_Integer in base
   16 for `0x…` and `16#…#`). Expectations come from the attributes, never
   from hard-coded values or `'Size`. Keep every case the W1-RC2 tests cover
   (bound, one past, lower bound − 1, all three integer entry points, decimal
   / hex / Ada-based), and keep the `Deci` (Small 0.1) fixed-point cases.
   Remove `Long_Is_64` and any `'Size`-based branching.
2. Spec: replace the stale package-level comment so it states the exact
   conversion (consistent with the `To_Fixed` comment).
3. No change to `libs/common/src/aclida-conversion.adb` behavior.

## GATE (paste the tail of each into the report)

1. `cd libs/common && alr build` and `alr build --release` — zero messages.
2. `cd libs/common/tests && alr build && ./bin/aclida_common_tests` — 0 failures,
   test count ≥ 88 (state the count).
3. `gmake trace-check` — 0 errors.

Commit on `track2/w1-rc-conversion` (`test(conversion): derive boundary images
from type attributes` + `docs(conversion): ...` or one commit; no
Co-Authored-By). Append "## W1-RC3" to `W1-RC-report.md`: what changed, the
list of cases before/after (none lost), gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles,
  `requirements/**`; touch files other than the conversion tests, the
  conversion spec comment and the report.
- Drop or weaken any boundary case; use `'Size` to decide expectations.
- Change the float/fixed trimming (RC2-N1 is a note, not taken).
