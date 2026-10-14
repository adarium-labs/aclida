# Remediation packet W2-RE — prerequisite messages keep the expected value (T11, human A7)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-re`, branch
`track2/w2-re-prereq-i18n`, base `track2/w2-review` (`d241dd8`). ONE attempt:
a gate still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

A translated prerequisite failure message for `Metadata_Key_Equals` and
`Environment_Variable_Equals` still names the expected value, and each kind
has its own msgid so a translator can tell them apart.

## CONTEXT (finding opus:F18 / T11 in `workflow/track2-review-campaign/W2-triage.md`)

`libs/cli/src/aclida-cli-prerequisites.adb` ~147-160 and ~201-214: the
`*_Equals` branches call `I18n_Calls.Tr_Template` with the msgid of the
"present" variant (`"the command '{0}' requires the metadata '{1}'"`,
`"the command '{0}' requires the environment variable '{1}'"` — the latter is
byte-identical to `Environment_Variable_Present`'s msgid) and only two
params; the expected value appears only in the untranslated `Default`.

## SPEC

1. New msgids with the value as a third placeholder, same context `"error"`:
   - `"the command '{0}' requires the metadata '{1}' = '{2}'"`,
     `Params => [Command_Name, Key, Expected_Value]`;
   - `"the command '{0}' requires the environment variable '{1}' = '{2}'"`,
     `Params => [Command_Name, Name, Expected_Value]`.
   `Default` text unchanged in meaning (it already renders `' = '`).
2. Regenerate `libs/cli/po/aclida_cli.pot` with
   `tools/i18n_extract/scripts/regen_pot.sh` (read its header for usage and
   any `--check` mode), and run `tools/lint_messages.sh` on it.
3. Tests FIRST (fail on the base, then pass), in the prerequisites test
   package (`libs/cli/tests/src/aclida_cli_prerequisites_tests.adb`) or the
   i18n tests: with a translation function installed that echoes the msgid and
   params, the two `*_Equals` failures pass a 3-element params array whose
   third element is the expected value, and their msgids differ from the
   `*_Present` ones. Tag with the prerequisites LLR id (grep
   `requirements/llr` for `Environment_Variable_Equals` / prerequisites).

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RE-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `tools/lint_messages.sh` clean; the `.pot` regenerated (state the diff).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-re-prereq-i18n` (`fix(i18n): ...`, no Co-Authored-By).

## DO NOT

- Touch hooks, execution, validation, help, `Run_Core` (other batches) or the
  prerequisite outcome record shape (N1, later batch).
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
