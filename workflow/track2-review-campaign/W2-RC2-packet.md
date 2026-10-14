# Remediation packet W2-RC2 — help overflow: explicit group, translated marker (Q10 / A8)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rc`, branch `track2/w2-rc-help`, on
top of `f3b9633` (W2-RC). ONE attempt: a gate still red after 3 local fix
tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

When the help's group list is full, no option is ever displayed under
another category's title, and the overflow marker is translatable.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RC-report.md` and the findings in
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q10, A8):
- RRC-F1: `libs/cli/src/aclida-cli-help-builder.adb` ~160-175 folds an entry
  of a new category into the uncategorised group or group 1 when
  `Group_Vectors.Length (Groups) = Max_Groups_Per_Section` — shown under that
  group's title.
- RRC-F2: `Overflow_Marker` (~101-106) builds "… N more" in English
  (`To_String_Type (" more")`), bypassing `I18n_Calls`.

## SPEC (human A8: option A)

1. Reserve the last group slot for an explicit overflow group: when a new
   category arrives and only that reserved slot is left, create (once) a
   group whose title comes from `I18n_Calls` (msgid e.g. "Other options",
   context "help") and put every further new-category entry there. An entry
   is never added to a group of another category. With
   `Max_Groups_Per_Section = 1`, the single group is the overflow group or
   the only category — state the rule in the code comment.
2. `Overflow_Marker` goes through `I18n_Calls.Tr_Template` (msgid
   "… {0} more" or equivalent with the ellipsis handled as today for backends
   without U+2026, context "help", the count as a parameter).
3. Regenerate `libs/cli/po/aclida_cli.pot` with
   `tools/i18n_extract/scripts/regen_pot.sh` (use `--no-build` if the
   extractor binary is already built — the tool does not rebuild on this host,
   see W2-RE report) and run `tools/lint_messages.sh`.
4. Tests FIRST (fail on `f3b9633`, then pass), in
   `libs/cli/tests/src/aclida_help_layout_tests.adb` (or the help builder
   tests), tagged with the help LLR ids already used by W2-RC:
   - more categories than `Max_Groups_Per_Section` → the extra entries appear
     under the overflow group title, no entry under another category;
   - the marker and the overflow title pass through a test translation
     function (assert the translated text appears).

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RC-report.md`, section "## W2-RC2")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` and `TERM=xterm-256color tools/run_e2e.sh`.
5. `tools/lint_messages.sh`; `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rc-help` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change normal help output (no overflow → identical goldens); touch the
  C5 `Percent_Of` fix; touch T1 / T2 / N4 / T7 (next batch W2-RH).
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or
  anything outside the repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
