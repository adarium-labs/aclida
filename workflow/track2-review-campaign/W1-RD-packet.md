# Remediation packet W1-RD — parsing error channel unification (T1 + T2) + T3 partial

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-rd`, branch `track2/w1-rd-error-channel`,
base `f150f5c` (W1-RA + RA2 + RB, all re-reviews SHIPS). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, NOT in this worktree — read them from the main
checkout, read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
and `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

The lexer and the parser report failures through ONE error shape that cannot
be built incoherently, every advertised error state is reachable (or gone),
the two tokenizing pipelines agree on short-option clusters, and internal
state types are no longer public API.

## CONTEXT — findings (human TAKE, A1 (3); full text in
`git show track2/w1-review:workflow/track2-review-campaign/W1-review-opus.json` F5, F6, F7)

- T1 (opus F5): `Tokenize_Result.Status_Error` is now produced (capacity,
  W1-RA) but `Parse_Incomplete` (`parser.ads` ~126), `State_Error` (~100) and
  `Error_Other` (~136) are never produced (`grep` finds no producer).
- T2 (opus F6): three shapes — `Aclida.Results` (libs/common), `Tokenize_Result`
  (Status / Error_Message / Error_Position, `lexer.ads` ~92-97),
  `Parse_Result` (Status + Error_Message / Error_Position / Error_Kind /
  Error_Token / Error_Is_Long / Error_Loc, `parser.ads` ~137-148) — and
  nothing ties `Status` to `Error_Kind` (`Parse_String` builds `Parse_Error`
  with `Error_None`).
- T3 partial (opus F7, human: do NOT delete the string pipeline): unify the
  `-n5` cluster rule across `Process_Short_Options` (string pipeline:
  `[Short n, Value "5"]`) and `Process_Short_Options_With_Defs`
  (`[Short n, Short 5]` when n is a flag); delete only provably dead helpers;
  encapsulate the public internal state types (`Lexer_State`, `Quote_Kind`,
  `Lexer_Context`, `Initial_Context` in `lexer.ads` ~54-80; `Parser_State`,
  `Parser_Context`, `Initial_Context` in `parser.ads` ~96-116).
- Direction it must fit (X3, accepted for Track 3: check-then-add with
  preconditions, never exceptions — read
  `/Users/heziode/workspaces/Ada/aclida-next/workflow/ci-green-code-findings/x3-exception-error-channel.md`
  if present, else `git log --all -- '*x3-exception-error-channel.md'`).

## SPEC — orchestrator design ruling (human may override)

1. In the parent package `Aclida.CLI.Parsing` (`aclida-cli-parsing.ads`):
   move `Parse_Error_Kind` there WITHOUT `Error_None` and without any literal
   that has no producer (drop `Error_Other` unless the grep finds a
   producer), and add
   `type Parse_Diagnostic is record Kind : Parse_Error_Kind; Message : String_Type; Token : String_Type; Is_Long : Boolean; Loc : Source_Loc; Position : Natural; end record;`
   (move `Source_Loc` / `No_Loc` there too if they live in Tokens and the
   parent cannot see them — keep one declaration, renames elsewhere).
2. Discriminated results with defaulted (mutable) discriminants:
   - `type Tokenize_Status is (Status_Success, Status_Error);`
     `type Tokenize_Result (Status : Tokenize_Status := Status_Success) is record Tokens : Tok.Token_Vector (Tok.Max_Tokens); case Status is when Status_Error => Error : Parse_Diagnostic; when Status_Success => null; end case; end record;`
   - `type Parse_Status is (Parse_Success, Parse_Error);` (`Parse_Incomplete`
     deleted) and `Parse_Result` the same way (`Tree` always present, `Error`
     only in the `Parse_Error` variant).
   Keep `Is_Success` / `Is_Error`; add accessor functions with Pre
   (`function Error_Of (R : Parse_Result) return Parse_Diagnostic with Pre => Is_Error (R);`)
   so callers never read a field of the wrong variant. The lexer's capacity
   failure uses `Kind => Error_Too_Many_Arguments`.
3. `State_Error` deleted (no producer); the parser loop conditions that test
   it are simplified accordingly.
4. T3 partial:
   - Cluster rule: the declaration-free string pipeline cannot know that `n`
     takes a value, so it treats every cluster character as a short option
     (`-n5` → `[Short n, Short 5]`), matching the declaration-aware pipeline
     for flags. Update its tests and state the rule in the spec comment.
   - Delete helpers with no caller anywhere in `libs/` (production AND
     tests), e.g. `Process_Quoted_String` (`lexer.ads` ~274, body ~247) if the
     grep confirms; list every deletion with its grep evidence in the report.
     `Is_Known_Option` is now used (B6) — keep.
   - Move `Lexer_State`, `Quote_Kind`, `Lexer_Context`, `Parser_State`,
     `Parser_Context` and both `Initial_Context` constants to the private part
     or the bodies; remove fields that are never read (`Current_Quote`,
     `Escape_Next`, `Short_Opt_Index` per opus F7 — verify).
   - Record (report + `W1-RD-report.md`) that merging the two pipelines is a
     post-release design decision (human A1 (3)).
5. Callers: `aclida-cli-commands-root_command.adb` (lexer + parser results,
   diagnostics), the tests listed by `grep -rln "Parsing.Lexer\|Parsing.Parser" libs --include=*.ad?`
   — migrate field accesses to the new shape. Test migration is mechanical;
   no assertion may lose strength (each changed assertion explained).
6. ADR: add a dated "Amendment (Track 2 W1-RD)" paragraph to
   `docs/adr/0030-diagnostic-value-and-rendering.md`: the parsing error
   channel is a discriminated result carrying one `Parse_Diagnostic`, built
   only on failure; it is the shape the X3 check-then-add design extends
   (Track 3). No other ADR edits.
7. Requirements: none expected (no behavior change except the `-n5` string
   rule); if a statement describes `-n5` in the string pipeline, amend it via
   `engine/workflow/tasks/llr.md`. Run `gmake trace-check` to catch dangling
   `implemented_by` / `--@covers`.

## GATE (paste the tail of each into the report)

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures
   (state the count; it may only drop by tests of deleted dead helpers, each listed).
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. Build `libs/docgen` and every `libs/cli/examples/*` that `with`s a parsing unit.
6. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commits on `track2/w1-rd-error-channel` (e.g. `refactor(parsing): one
discriminated error channel`, `refactor(parsing): encapsulate lexer/parser
state`, `fix(parsing): one cluster rule across pipelines`, `docs(adr): ...`;
no Co-Authored-By). Report → `workflow/track2-review-campaign/W1-RD-report.md`:
the final types, deletions with evidence, every changed assertion with the
reason, gate tails.

## DO NOT

- Delete or merge the string pipeline (`Tokenize`, `Parse`, `Parse_String`,
  `Tokenize_Args`, `Tokenize_Args_With_Options`); change W1-RA/RB behaviors.
- Touch the value-conversion exception channel (`Add_Value_From_String`,
  constrained families) — that is X3 / Track 3.
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test (except tests of a deleted dead helper, listed).
