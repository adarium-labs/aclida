# Remediation packet W1-RE — hyperlinks only on detected capability (human TAKE, A1 (3))

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-re`, branch `track2/w1-re-hyperlinks`,
base `c8af440` (main 193bce1 + W1 run-state docs). ONE attempt: a gate still
red after 3 local fix tries = STOP and report.

## GOAL

OSC 8 hyperlinks are emitted only when the destination is a TTY whose
DETECTED capabilities support them (CONOPS §5.1: "Styled output — color,
emphasis, hyperlinks — is emitted only when the destination is a TTY whose
detected capabilities support it"). `tools/run_e2e.sh` then gives the same
result under `TERM=xterm-256color` as under `TERM=dumb`.

## CONTEXT

- Symptom: `tools/run_e2e.sh` (standard) fails one scenario,
  `libs/cli/examples/help_styles_demo/tests/help_styles_demo.md:32`, expecting
  `Hyperlink:              aclida`; with `TERM=xterm-256color` the binary
  emits OSC 8 around the label. With `TERM=dumb` all 28 scenario dirs pass.
  The e2e harness captures stdout (not a TTY).
- `libs/style/src/aclida-style.adb` ~977-979 and ~1010-1012: emission is
  decided by `Support = Supported or else Support = Likely_Supported`.
  `Termicap.Hyperlinks` (`../termicap/src/termicap-hyperlinks.ads` ~79-97):
  `Likely_Supported` is an environment heuristic (TERM / TERM_PROGRAM),
  `Supported` is a positive detection (e.g. XTVERSION promotion).
- Other consumers: `libs/cli/src/aclida-cli-help-formatters.adb` ~64, ~352-368,
  `aclida-cli-errors.adb` ~61, ~251, and the demo
  `libs/cli/examples/help_styles_demo/src/help_styles_demo_main.adb` ~96-104.
- Termicap is an external pinned dependency: NEVER modify `../termicap`.

## SPEC

1. Investigate first and write the finding into the report: why does the demo
   emit OSC 8 when stdout is not a TTY? (a) the TTY gate is missing or
   bypassed on this path (the demo calls `Aclida.Style.Hyperlink` directly
   with capabilities it built itself?), and/or (b) `Likely_Supported` counts
   as supported.
2. Fix both, in Aclida only:
   - the hyperlink decision requires a TTY destination — a non-TTY
     destination never gets OSC 8, whatever TERM says;
   - only `Supported` (positive detection) emits OSC 8; `Likely_Supported`
     and `Unknown` render the plain label (this is the human's "emit only on
     detected capability"). One decision function used by every call site
     above — no duplicated `Support = ...` expressions.
   If the demo builds its capabilities by hand (not through the TTY-aware
   path), make it use the framework path so the example shows the real
   behavior.
3. Requirement: find the LLR(s) on hyperlink emission (`grep -rn -i
   hyperlink requirements/llr`). If a statement says "likely supported"
   emits, amend it through `engine/workflow/tasks/llr.md` (cite CONOPS §5.1
   and Track 2 A1 (3) in `meta.decision`); if the statements already say
   "detected"/"supported", only the code changes. Never edit
   `requirements/conops.md`.
4. Tests FIRST (fail on `c8af440`, then pass), in the style test suite
   (`libs/style/tests`) and/or the terminal test support
   (`libs/aclida_terminal/tests/src/aclida_terminal_test_support.adb` builds
   capabilities with a chosen `Hyperlinks_Support`):
   - `Likely_Supported` → plain label, no ESC ] 8;
   - `Supported` + TTY → OSC 8;
   - `Supported` + non-TTY destination → plain label;
   - `Unknown` / `Unsupported` → plain label.
   Tag with the hyperlink LLR id(s).

## GATE (paste the tail of each into the report)

1. `cd libs/style && alr build` and `cd libs/cli && alr build` — zero compiler messages.
2. `libs/style` test suite (build + run its binary) — 0 failures.
3. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
5. `TERM=xterm-256color tools/run_e2e.sh` AND `TERM=dumb tools/run_e2e.sh` —
   both 0 FAIL (this is the defect's own oracle).
6. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w1-re-hyperlinks` (`fix(style): ...`, no Co-Authored-By).
Report → `workflow/track2-review-campaign/W1-RE-report.md`: the root cause
(step 1), files changed, requirement ids touched, behavior change for real
terminals (which terminals lose hyperlinks because they were only
`Likely_Supported` — say it plainly), gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `../termicap`, `config/*_config.*`,
  lockfiles, `requirements/conops.md`.
- Edit the e2e scenario's expectation to make it pass, or force `TERM` inside
  the harness/scripts — the fix is in the emission decision.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers, `Ada.Text_IO` (outside the ADR-0019 allowlist).
- Delete, skip or weaken a test.
