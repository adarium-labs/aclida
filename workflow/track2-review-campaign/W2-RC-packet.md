# Remediation packet W2-RC — help capacity and arithmetic (C5, C12)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rc`, branch `track2/w2-rc-help`,
base `afccafe` (`track2/w1-integration` + W2 run state). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

`--help` can never fail at run time (AoRTE): no overflow for any legal width,
and no bounded-container failure for any legal number of options, groups or
categories.

## CONTEXT — findings (full text: `workflow/track2-review-campaign/W2-review-*.json`; summary `W2-triage.md` C5, C12)

- C5 `libs/cli/src/aclida-cli-help-layout.adb` ~385-387
  (`Cap : constant Natural := Width * 40 / 100;` with `Width : Positive`) and
  `aclida-cli-help-renderer.adb` ~694 (same expression): overflow for widths
  near `Positive'Last`.
- C12 `libs/cli/src/aclida-cli-help-builder.adb` ~105-115
  (`Append_Group_Entry`): `Definition_Vectors.Append (Group.Entries, ...)` and
  `Group_Vectors.Append (Groups, ...)` without a capacity check, while
  `Max_Entries_Per_Section` (default 32) and `Max_Groups_Per_Section`
  (default 8) are smaller than what a command may declare (`Max_Options`,
  default 100; any number of categories).

## SPEC

1. C5: one overflow-safe helper (e.g. `Percent_Of (Width, 40)` computing
   `(Width / 100) * 40 + (Width mod 100) * 40 / 100`) used at both sites; no
   other arithmetic on `Width` in the help packages may overflow — grep the
   help packages for `Width *` / `* Width` and fix every instance the same
   way (list them in the report).
2. C12: the help document can hold everything a command can legally declare.
   Preferred: derive the section capacities from the crate config so they
   cover the maxima (`Max_Entries_Per_Section >= Max_Options` plus the
   built-ins, and groups bounded by the number of possible categories); if a
   config value is set lower, the builder checks capacity before every
   `Append` and stops adding entries with a visible marker (a final
   "… N more" entry), never a run-time error. State in the report which
   config values changed and why (do not edit `config/*_config.*` — change the
   defaults in `libs/cli/alire.toml` only if needed, and say so).
3. Tests FIRST (fail on `afccafe`, then pass), tagged with the help LLR ids
   that cover rendering (grep `requirements/llr/llr_12_help.yaml`):
   - layout and renderer measurement with `Width => Positive'Last` (C5);
   - a command with `Max_Options` options in one group and more than 8
     categories → `--help` renders, exit 0, every option listed (or the
     visible marker if the config caps it) (C12).

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RC-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` and `TERM=xterm-256color tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rc-help` (Conventional Commits, no Co-Authored-By).
Report: per cluster reproduced → fixed; config/default changes; gate tails.

## DO NOT

- Change help text, layout or golden output beyond what C5 / C12 require;
  touch the Unicode alignment (T1) or short-only placeholder (T2) — they are
  at the triage gate.
- Touch hooks, validation or `Run_Core` (other batches).
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
