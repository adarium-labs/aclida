# Remediation packet W1-RA — parsing capacity is a checked failure (AoRTE)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-ra` (branch `track2/w1-ra-capacity`,
base `a32e61a` = main 193bce1 + W1 run-state docs). ONE attempt: a gate still
red after 3 local fix tries = STOP and report; never loop.

## GOAL

No caller-supplied command line can make the lexer or the parser raise a
run-time error (contract or bounded-container failure) by its size. Every
capacity overflow becomes a defined error result that `Run` turns into a
usage-error exit with a diagnostic naming the limit.

## CONTEXT — the findings (full text: `workflow/track2-review-campaign/W1-review-terra.json`
F1-F3 and `W1-review-opus.json` F1-F3; summary in `W1-triage.md` B1-B3)

- B1 `libs/cli/src/aclida-cli-parsing-lexer.adb`: `Tokenize` (~481-508) and
  the production `Tokenize_Args_Leveled` (~640-674, cluster loop ~395) append
  into a `Tok.Max_Tokens` bounded vector with no capacity check; the private
  Pre `Tok.Length (Result_Tokens) < Tok.Max_Tokens - 10 / - 50`
  (lexer.ads ~229, ~249) is violated by long argv or a >50-char cluster.
  `Tok.Max_Tokens = Aclida_Cli_Config.Max_Tokens` (tokens.ads:183; config
  range 1..10000, default 1000).
- B2 `aclida-cli-parsing-ast.ads:308` `Max_Nodes : constant := 500;` while the
  parser adds one node per token (`parser.adb` ~338-351, ~465, ~502-571) under
  Pre `Length (Tree.Nodes) < Max_Nodes - 5` / `- 1`.
- B3 `parser.adb:658` `AST.Add_Unknown` unguarded vs
  `MAX_UNKNOWN_PARAMETERS = 64` (ast.ads:54, Pre ast.ads ~419-421).
- Production caller: `aclida-cli-commands-root_command.adb` ~2929-2931 passes
  `Lex_Result.Tokens` to the parser without checking `Lex.Is_Success`.

## SPEC — orchestrator ruling R-1 (W1-triage.md)

1. Lexer: before every append (including each cluster char and the end
   sentinel), check remaining capacity; on overflow stop and return
   `Status = Status_Error` with `Error_Message` naming the limit
   (e.g. "too many command-line arguments (limit 1000 tokens)") — build it
   with `String_Type` operations, no `Integer'Image` leading space. Remove /
   adjust the private Pre margins so they are provable from the new checks.
2. AST: `Max_Nodes` derived from the crate config so the tree holds at least
   `Tok.Max_Tokens` nodes (e.g. `Max_Nodes : constant := Aclida_Cli_Config.Max_Tokens + <fixed overhead>`
   — read how many non-token nodes a parse can add before choosing the
   overhead, and justify it in a comment).
3. Parser: before each `Add_*` (argument, option, flag, unknown), check
   capacity; on overflow return `Status = Parse_Error` with a NEW
   `Parse_Error_Kind` literal `Error_Too_Many_Arguments` (add it before
   `Error_Other`, and handle it in every `case` over the kind). Collector mode
   stops at `MAX_UNKNOWN_PARAMETERS` with the same error (do NOT silently
   drop).
4. root_command: check the lexer status; on `Status_Error` report the
   diagnostic through the same path as other parse errors and return
   `Usage_Code (Root_Cmd)`. Map `Error_Too_Many_Arguments` the same way.
5. Requirement (follow `engine/workflow/tasks/llr.md`): add ONE statement at
   the end of `requirements/llr/llr_8_parse.yaml` (next key, EARS "If ...
   then the framework shall ..."): if the command line exceeds the token
   capacity (`Max_Tokens` crate configuration) or the collector capacity
   (64 unknown parameters), the framework shall end the run with the
   usage-error status and a diagnostic naming the exceeded limit, without a
   run-time error. parent_req: the same `hlr_2_cli_parsing.<n>` as the
   tokenizer statements (llr_8_parse.21 uses `hlr_2_cli_parsing.1`);
   verification test; implemented_by Lexer, Parser, AST, Root_Command;
   status implemented; meta.decision citing W1 triage B1-B3 / ruling R-1.
6. Tests FIRST (they must fail on the baseline, then pass): in the existing
   lexer / parser test packages under `libs/cli/tests/src/`, tagged
   `--@covers llr_8_parse.<new>`:
   - argv of `Max_Tokens + 1` single-word args → lexer `Status_Error`;
   - one short cluster of 60 declared flag chars is NOT the failure mode any
     more (tokenizes or errors cleanly, no exception);
   - parser on a token stream of 600 positionals → success (B2: 500 cap
     gone) and on > capacity → `Error_Too_Many_Arguments`;
   - Collector mode with 65 unknown options → `Error_Too_Many_Arguments`;
   - end-to-end through `Root_Command.Run` with > `Max_Tokens` args → usage
     exit code + diagnostic on stderr.
   Record in the report the exception each test raised on the baseline.

## GATE (from the worktree; paste the tail of each into the report)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.
6. `cd libs/cli && alr exec -- gnatprove -P aclida_cli.gpr -u aclida-cli-parsing-lexer.adb -u aclida-cli-parsing-parser.adb -u aclida-cli-parsing-ast.adb --mode=check`
   — report the result as-is (libs/cli is not proof-green, KI-039; do not
   chase it, just do not add new errors).

Commit on `track2/w1-ra-capacity` (Conventional Commits, e.g.
`fix(parsing): capacity overflow is a checked usage error (AoRTE)`; no
Co-Authored-By). Report → `workflow/track2-review-campaign/W1-RA-report.md`:
per finding (terra F1-F3, opus F1-F3) reproduced? (test + baseline exception)
→ fixed?; files changed; new LLR id; gate outputs.

## DO NOT

- Merge, rebase, push, or touch `main`; edit `requirements/conops.md`,
  `config/*_config.*`, lockfiles, `alire.toml` config ranges.
- Use `pragma Assume`, `Annotate ... Assume`, suppress checks,
  `pragma Warnings (Off)`, or `exception when others` to swallow the failure.
- Use `Ada.Text_IO`; use `String`/`Unbounded_String` for stored data
  (`String_Type` only).
- Change the semantics of B6/B7/B8 (`=` short option, empty quoted words,
  flag with attached value) — they are another batch.
- Delete, skip or weaken a test.
