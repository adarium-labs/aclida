# Remediation packet W1-RB — lexer/parser semantics (B6, B7, B8 + T4, T6)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-rb`, branch
`track2/w1-rb-lexer-semantics`, base `b47f574` (W1-RA + W1-RA2, re-review
SHIPS). ONE attempt: a gate still red after 3 local fix tries = STOP and
report; never loop. Findings: `workflow/track2-review-campaign/W1-review-sol.json`
F3, F4, F5 and `W1-review-opus.json` F4, F10; summary + human decisions in
`git show track2/w1-review:workflow/track2-review-campaign/W1-triage.md`
(B6, B7, B8, T4, T6) and `questions.md` A1.

## GOAL

Five behaviors of the tokenizer/parser become correct and deterministic,
each locked by a test that fails on `b47f574`.

## SPEC (line numbers at `b47f574`)

1. **B6** (sol F3, P1) — `libs/cli/src/aclida-cli-parsing-lexer.adb` ~446:
   the option-aware cluster loop treats `=` as a value separator even at the
   first cluster position (`Pos = 2`), so a declared short option `-=`
   (`=` is in the permitted set, `llr_8_parse.22`) never tokenizes. Fix: at
   the first position, resolve `=` as an option character when it is a
   declared short option; `=` after a value-taking option keeps its separator
   role. Tests: `-=` declared as a flag → `Short_Option ("=")`; `-o=val`
   (o takes a value) unchanged.
2. **B7** (sol F4, P1) — `Tokenize` (string pipeline) ~573
   `if Length (Word) > 0 then` drops explicitly quoted empty words. Fix:
   `Extract_Word` (~161) reports whether a word was present independently of
   its decoded length; an explicitly quoted empty word yields an
   `Argument ("")` token, also after `--`. Tests: `a "" b` → 3 arguments;
   `-- ""` → one empty positional; `a  b` (two spaces) → 2 arguments.
3. **T4** (sol F5, P2, human TAKE) — same tokenizer: quote handling only at a
   word's start, closing quote ends the word. Align with the argv/shell
   semantics: quote transitions anywhere in a word, the word continues past a
   closing quote until unquoted whitespace. Tests: `"a"b` → `ab`;
   `a"b c"` → `ab c`; `--opt="a b"` → option `opt` with value `a b`;
   unterminated quote → the existing error/behavior, state it in the report.
4. **B8** (opus F4, P1; ruling R-2 RATIFIED with clarification) —
   `parser.adb` ~355 (`when Tok.Option_Value => -- Standalone value ...
   treat as arg`) and the flag branch ~730-746: `--verbose=x` / `-v=x` on a
   flag declared WITHOUT a value silently becomes flag + extra positional.
   Fix: a flag declared without a value followed by an attached
   `Option_Value` from the same argv element (same `Loc.Arg`) → `Parse_Error`
   with a NEW kind `Error_Unexpected_Value` (add before `Error_Other`, handle
   it in every `case` over the kind); `Run` ends with `Usage_Code` and the
   diagnostic `option '--verbose' does not take a value` (short form
   `option '-v' ...`) through the same path as other parse errors. CONOPS §2.2
   stays intact: `--name=value` remains valid for options declared WITH a
   value (GNU convention). Do it in BOTH parser entry points (`Parse` and
   `Parse_With_Options`). Requirement (follow `engine/workflow/tasks/llr.md`):
   ONE new statement at the end of `requirements/llr/llr_8_parse.yaml`
   ("If an attached value is given to a flag declared without a value, then
   the framework shall end the run with the usage-error status and a
   diagnostic naming the flag."), parent `hlr_2_cli_parsing.1` (as
   llr_8_parse.21), verification test, implemented_by Parser + Root_Command,
   status implemented, `meta.decision` citing W1 B8 / R-2 / A1 (4).
   Tests: `--verbose=x` and `-v=x` → usage code + diagnostic; `--name=v` on a
   value option → unchanged success; `-vx` cluster unchanged.
5. **T6** (opus F10, P2, human TAKE) — `Find_Def` (~504) + the `no-` match
   (~227): with a flag `color` declared before a flag `no-color`, `--no-color`
   binds as the negation of `color`. Fix: an exact long-name match always
   beats the `no-` negation synthesis, independently of declaration order and
   at the same visibility level (level precedence rules unchanged).
   Requirement: amend `llr_8_parse.12` (negatable flags) with that tie rule
   through the llr task spec (`meta.decision` citing T6 / A1 (3)). Tests:
   both declaration orders → `--no-color` sets `no-color`, never negates
   `color`; `--no-colour` (no such flag) still negates `colour` if declared.

All new tests tagged `--@covers` with the statement they verify (22, the new
statement, 12, and the tokenizer statements of the string pipeline — find
them with `grep -n "Tokenize\b\|string pipeline\|quoted" requirements/llr/llr_8_parse.yaml`).

## GATE (paste the tail of each into the report)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`
   (quote handling touches character iteration).
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commits on `track2/w1-rb-lexer-semantics` (one per item is fine, Conventional
Commits, no Co-Authored-By). Report →
`workflow/track2-review-campaign/W1-RB-report.md`: per item: baseline failure
(test + observed), fix, files; new/amended requirement ids; every existing
test assertion changed, with the reason; gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- Delete or merge the string pipeline (T3 is a separate, partial batch);
  change the capacity logic of W1-RA/RA2.
- Make `--name=value` invalid for value-taking options.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`, `String`/`Unbounded_String` for
  stored data.
- Delete, skip or weaken a test.
