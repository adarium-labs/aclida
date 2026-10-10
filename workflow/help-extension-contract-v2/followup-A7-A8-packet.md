# Follow-up packet — tests TG2 (A7) + example queries (A8)

Three ordered phases on `track2/help-contract-v2` (on top of the commit that contains this
file). Tests are written BEFORE the bodies they target; one commit per phase.

## Phase 1 — ads (A8): `libs/cli/src/aclida-cli-commands-root_command.ads`, `aclida-cli-help.ads`
- Replace `Get_Examples` (~1436) by
  `function Example_Count (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id)
   return Natural with Pre => Root /= null, Post => Example_Count'Result <= Aclida.CLI.Help.Max_Examples;`
  and `function Example_At (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id;
   Position : Positive) return Aclida.CLI.Help.Example_Entry with Pre => Root /= null and then
   Position <= Example_Count (Root, Id);` (both `@relation(FUNC-HELP-019)`).
- Rewrite the two `Add_Example` preconditions (~1448, ~1456) on `Example_Count (Root, …)`.
- In `aclida-cli-help.ads`: `Example_Vectors`, `Example_Vector`, `Examples_Equal` if only used
  by them, and `Help.Example_Count (Examples : Example_Vector)` move to the PRIVATE part (or
  are deleted if nothing in the framework needs them after Phase 3 — decide in Phase 3 and
  keep the spec consistent). `Example_Entry`, `Make_Example`, `Max_Examples` stay public.
- Oracle: every changed spec compiles with `-gnatc` (as in blueprint §3.0) and
  `gmake trace-check-code` 0 errors.

## Phase 2 — tests (A7 items 1-5, A8)
- `aclida_help_facade_tests.adb` :74 / :84 and `aclida_help_stack_probe_tests.adb` :87: no
  `Cmd.Command_Id := 0` (use a legal initial value or `Cmd.Command_Id_Extended` / a Boolean
  "set" flag — keep the test logic).
- `aclida_help_facade_tests.adb` :284: a non-reserved exit code in `Make_Facade_Root` (check
  the reserved set in `root_command.ads` ~1365 and `llr_7_exit_codes`).
- `Test_Free_Text_Queries` (~556): the epilogue IS wrapped on render (llr_12_help.15,
  consistent with `aclida_help_layout_tests.Test_Epilogue_Wrapped_Line_By_Line`).
- `Test_Overflow_Group_Exposed`, entry-overflow half: drive it through
  `Aclida.CLI.Help.Builder.Test_Seam.Route_Entry` (routing fixture) instead of 129 root options
  (a root is capped at `MAX_DECLARATIONS` = 64).
- `aclida_help_examples_tests.adb` (4 `Get_Examples` uses): migrate to `Example_Count` /
  `Example_At` (same assertions); ADD tests `--@covers llr_12_help.18`: count after N
  `Add_Example`, `Example_At` order, precondition failure past the count (Assertion_Error).
- Probe: `libs/cli/tests/probe_help_surface/src/help_surface_probe.adb` drops the
  `Example_Vector` / `Example_Vector_64` size checks; add a NEGATIVE probe naming
  `Help.Example_Vector` (expected "not a visible entity") wired into `check_help_surface.sh`.
- `Test_Public_Help_Types_Within_8KiB`: drop `Example_Vector`, keep the others.
- Oracle: the WHOLE test project must now also ELABORATE: run the standard test binary once
  even though new tests fail (report counts); `gmake trace-check` 0 errors.

## Phase 3 — implementation (bodies)
- `aclida-cli-commands-root_command.adb`: `Example_Count` / `Example_At` (filter
  `Root.Examples` by command id, no collection copy), delete `Get_Examples`; the topic / other
  users (~7665) unchanged.
- `aclida-cli-help-builder.adb` (~1130): build the Examples section by iterating
  `Example_Count` / `Example_At` straight into the heap IR (no `Example_Vector` local).
- Oracle (the implementation gate of the feature): `gmake test` 0 failures / 0 errors;
  `libs/cli/tests/scripts/run-all-backends.sh` ALL FIVE backends green incl. the help-surface
  probes (positive + every negative, size gate under 8 KiB on vss); `gmake trace-check-code`
  clean; `alr build` and `alr build --release` (libs/cli) zero messages; `.pot --check` up to
  date (regenerate with `--no-build` if only `#:` references moved).

## Rules
- Specs other than the ones listed in Phase 1 are frozen; tests are edited only in Phase 2;
  bodies only in Phase 3. Report per phase with raw oracle output.
- USE SERENA MCP for everything code-related (overview, find_symbol, references, symbol edits,
  diagnostics); plain tools for builds, git, scripts.
- Ada conventions: `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
  `ada-lessons-learned.md` (same directory). `String_Type` only. Format only changed lines.
- DO NOT: change any other `.ads`, requirements, ADRs, docs other than a one-line
  `docs/features.md` migration note for `Get_Examples` → `Example_Count` / `Example_At`; raise
  a stack size; use gprbuild outside `alr exec`; write `requirements/signoffs.yaml` or run
  `gmake signoff`. ONE attempt per phase: still red after 3 local fix tries = STOP and report.
- Commit on `track2/help-contract-v2` (Conventional Commits, no Co-Authored-By); never merge,
  rebase or push.
