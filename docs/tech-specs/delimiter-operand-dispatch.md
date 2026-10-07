# Technical Specification: Delimiter Operand Dispatch and Unexpected Positional Arguments

**Requirements:** FUNC-PARSE-006 (amended), FUNC-PARSE-023 (new)
**Roadmap:** `DELIMITER-OPERAND-DISPATCH` — fixes `docs/known-issues.md` KI-002
**Date:** 2026-09-28
**Status:** Implemented (roadmap DELIMITER-OPERAND-DISPATCH done)

## 1. Overview

Two defects, one change set:

1. **`--` does not end command processing (KI-002).** The lexer and parser already turn
   every token after the first `--` into a positional `Node_Argument`. But the parse tree only
   records *that* a delimiter was seen (`Parse_Tree.Has_Delimiter`), not *where*. So three places
   in the run path still treat post-`--` operands as command words:
   - `Command.Resolve_Command` walks all positional tokens looking for sub-command names
     (`app -- help` resolves the built-in `help`).
   - The direct-mode `version` hack in `Run_With_Argv` binds a trailing `version`.
   - Step 6.5 of `Run_With_Argv` ("Unknown command") fires on post-`--` operands
     (`app -- foo` → `Unknown command 'foo'.`).

   A fourth defect was found during this analysis: `Should_Early_Exit` scans **raw argv past `--`**
   for `--help`/`-h` and `--version`/`-V`. So `app -- --help` prints help, which breaks
   FUNC-PARSE-006 AC6.
2. **Surplus positionals are silently dropped.** `Sync_AST_To_Handles` (Step 7.3) binds positional
   tokens in declaration order and ignores the rest. FUNC-PARSE-023 turns this into a usage error
   (Strict mode only).

Design principle: record the delimiter position once in the parse tree (SPARK, provable). Derive a
single *command-word limit* from it, and make every "is this token a command word?" decision
consult that limit. Surplus detection reuses the index that the binding loop already computes.
There are no new public types beyond one AST field and one AST expression function.

## 2. Affected Packages

| Package / file | Change |
|---|---|
| `Aclida.CLI.Parsing.AST` (`aclida-cli-parsing-ast.ads/.adb`, SPARK) | New field `Delimiter_Index`; new expression function `Command_Word_Limit`; `Empty_Tree` / `Mark_Delimiter` contracts updated |
| `Aclida.CLI.Parsing.Parser` (`aclida-cli-parsing-parser.adb`) | No functional change (already calls `Mark_Delimiter` on the first `--` and treats the rest as operands). Test-only additions |
| `Aclida.CLI.Parsing.Lexer` | No change: after the first `--`, both `Tokenize_Args` and `Tokenize_Args_With_Options` emit a further `--` (and `++`, `-x`, empty strings) as `Argument` tokens. AC7 already holds at lexer level |
| `Aclida.CLI.Command` (`aclida-cli-command.adb`, SPARK) | `Resolve_Command` stops at `Command_Word_Limit`. `Resolve_Arguments` (alias vector, test-only caller) unchanged |
| `Aclida.CLI.Commands.Root_Command` (`aclida-cli-commands-root_command.adb`) | `Should_Early_Exit` stops at `--`; version hack and Step 6.5 bounded by the limit; Step 6.5 generalised per the FUNC-PARSE-023 exception; `Sync_AST_To_Handles` reports the first surplus index; new Step 7.5.1 emits `Error: Unexpected argument '{0}'.` |
| `docs/tech-specs/i18n.md` §4.6.I table | Add the new msgid row (doc follow-up in Phase 6) |
| `docs/known-issues.md` | KI-002 → resolved (Phase 7) |

## 3. Type Design

`Aclida.CLI.Parsing.AST.Parse_Tree` gets one new component:

```ada
type Parse_Tree is record
   Nodes            : AST_Vector (Max_Nodes);
   Argument_Count   : Natural;
   Option_Count     : Natural;
   Flag_Count       : Natural;
   Has_Delimiter    : Boolean;   --  True if -- was present
   Delimiter_Index  : Natural;   --  Argument_Count when the FIRST -- was seen;
                                 --  meaningful only when Has_Delimiter (0 otherwise)
   Has_Variadic_Sep : Boolean;
   Has_Stdio        : Boolean;
   Unknown_Params   : Unknown_Parameter_Vector (MAX_UNKNOWN_PARAMETERS);
end record;
```

`Has_Delimiter` is kept. `app -- x` gives `Delimiter_Index = 0` and `app x` gives no delimiter, so
the Boolean is what tells "absent" apart from "at 0". The only aggregate that builds a
`Parse_Tree` is `Empty_Tree` (verified: no other aggregate in `src/` or `tests/src/`).

## 4. Interface Design

### 4.1 AST (`aclida-cli-parsing-ast.ads`)

```ada
function Empty_Tree return Parse_Tree
with
  Post =>
    Empty_Tree'Result.Argument_Count = 0
    and then Empty_Tree'Result.Option_Count = 0
    and then Empty_Tree'Result.Flag_Count = 0
    and then not Empty_Tree'Result.Has_Delimiter
    and then Empty_Tree'Result.Delimiter_Index = 0;

--  Mark delimiter presence. Only the first call records a position: a later
--  call (not produced by the lexer, but kept total) changes nothing.
--  @relation(FUNC-PARSE-006)
procedure Mark_Delimiter (Tree : in out Parse_Tree)
with
  Pre  => Natural (Length (Tree.Nodes)) < Max_Nodes - 1,
  Post =>
    Tree.Has_Delimiter
    and then Tree.Argument_Count = Tree.Argument_Count'Old
    and then (if Tree.Has_Delimiter'Old
              then Tree.Delimiter_Index = Tree.Delimiter_Index'Old
              else Tree.Delimiter_Index = Tree.Argument_Count);

--  Number of leading positional tokens that may be command words
--  (sub-command names). Tokens at indices > Command_Word_Limit came after
--  "--" and are operands only.
--  @relation(FUNC-PARSE-006)
function Command_Word_Limit (Tree : Parse_Tree) return Natural
is (if Tree.Has_Delimiter
    then Natural'Min (Tree.Delimiter_Index, Tree.Argument_Count)
    else Tree.Argument_Count)
with Post => Command_Word_Limit'Result <= Tree.Argument_Count;
```

`Natural'Min` makes the `<= Argument_Count` bound hold by construction. No type invariant or
extra frame conditions are needed on `Add_Argument`.

Body: `Mark_Delimiter` sets `Tree.Delimiter_Index := Tree.Argument_Count` inside the existing
`if not Tree.Has_Delimiter` branch. `Empty_Tree` adds `Delimiter_Index => 0`.

### 4.2 Command resolution (`aclida-cli-command.adb`)

`Resolve_Command` keeps its signature and contract. The body uses
`Limit : constant Natural := AST.Command_Word_Limit (Tree)` in place of `Tree.Argument_Count` in
three places:

- **Early exit:** `if Limit = 0 then return Resolution_Success_Result (Path, 1)`. With
  `app -- x`, the root is resolved and binding starts at token 1.
- **`Implicit_Root => False` root-name check:** it is guarded by the same early exit, so it never
  reads a post-`--` token.
- **Resolution loop:** `while Arg_Index <= Limit and then …`. The result's `Remaining_Args` is
  still the first unconsumed index. That can be `Limit + 1`, which is the first operand after
  `--`, so FUNC-PARSE-006 ("continuing after positional values bound before `--`") comes for
  free.

The direct-mode early return is unchanged. It already binds from `Arg_Index`, delimiter or not.

`Resolve_Arguments` (alias vector, no tree, only called from `aclida_command_tests`) knows nothing
about delimiters and is left unchanged. Shortcut expansion does not call it.

### 4.3 Run pipeline (`aclida-cli-commands-root_command.adb`)

**(a) `Should_Early_Exit`** (public; spec comment updated): both loops `exit` when
`Arguments (I) = "--"`. The `--version` loop then scans only up to the delimiter, and the
`--help` loop also stops there (it already stops at the first non-option). The `__complete` /
`__dump-registry` bypass runs first, as before, so the completion tests
(`__complete -- --help`) are unaffected.

**(b) Direct-mode `version` hack (after Step 6):** add
`and then Resolution.Remaining_Args <= AST.Command_Word_Limit (Parse_Result.Tree)`.
`app -- version` binds `version` as an operand (AC5).

**(c) Step 6.5 "Unknown command"**, rewritten as the mode-dependent FUNC-PARSE-023 exception.
This follows the user decision of 2026-09-28. It fires when all of these hold:

- the resolved command (at **any depth**, no longer root-only) has `Subcommand_Count > 0`;
- `Resolution.Remaining_Args in 1 .. AST.Command_Word_Limit (Tree)`, so the token comes before
  `--`;
- the first token does not start with `-` (existing check, keeps negative numbers out);
- a mode check on the resolved command:
  - `Mode_Normal` → always (positionals of a command-mode command with sub-commands are
    reachable only after `--`);
  - `Mode_Hybrid` → only if `not Has_Positional_Arguments (Root_Cmd, Resolved_Id)`, the
    FUNC-CMD-007 fallback, which now works through `Run`;
  - `Mode_Direct` → never;
  - `Mode_Topic` is unreachable here, because Step 6.2 returned earlier.

  Write this as an exhaustive `case Cmd.Get_Mode (Resolved_Cmd_Check)` with no `when others`, as
  REQ-TOPIC-002 asks.

This is today's root behaviour for command mode, unchanged before `--`. The deltas are:

- it is bounded by `--`;
- hybrid mode falls back to positional binding;
- it now applies to nested commands.

**Nested generalisation — chosen, and required by the text.** FUNC-PARSE-023 says "the resolved
command (at any depth)", and AC12 pins it. Keeping it root-only would not preserve today's
behaviour either. `app shortcut foo` currently drops `foo` and prints the bare-group help
(exit 0). Under FUNC-PARSE-023 without the nested exception it would become
`Unexpected argument 'foo'`. `Unknown command 'foo'` with the group's sub-command suggestions is
the consistent and more helpful error.

New body-local helper (used by the hybrid branch), modelled on `Minimum_Remaining_Positionals`:

```ada
--  True when at least one registered positional argument belongs to Command_Id.
--  @relation(FUNC-PARSE-023)
function Has_Positional_Arguments
  (Root_Cmd : Root_Command_Access; Command_Id : Cmd.Command_Id) return Boolean;
```

Suggestions keep using `Collect_Subcommand_Names (Root_Cmd.Registry, Resolved_Id)`, which is
already parameterised on the resolved command.

**(d) `Sync_AST_To_Handles`** (body-local) gets one new `out` parameter:

```ada
procedure Sync_AST_To_Handles
  (Root_Cmd            : Root_Command_Access;
   Resolved_Cmd_Id     : Cmd.Command_Id;
   Parse_Tree          : AST.Parse_Tree;
   Remaining_Args      : Natural;
   Context             : in out Ctx.Execution_Context;
   Validation_Errors   : in out Val.Aggregate_Result;
   First_Surplus_Index : out Natural);   --  0 = every positional token was bound
```

After the Step 7.3 loop:

```ada
First_Surplus_Index :=
  (if Next_Positional_Index in 1 .. Parse_Tree.Argument_Count
   then Next_Positional_Index
   else 0);
```

This is exact. The allocator gives each argument `Min (Max_For_Arg, Remaining - Min_For_Later)`,
so a token is left unbound only when every positional argument is at its maximum. Variadics with
`Natural'Last` maximum absorb everything (023 AC7). A value rejected by `Add_Value_From_String`
still advances the index, so it counts as bound and its error goes to validation.

**(e) New Step 7.5.1: surplus positional check**. It is placed immediately after the Step 7.5
help/version flag dispatch, so `--help` wins (023 AC6). It comes before Step 7.6 validation, the
validation hooks and the handler:

```ada
if First_Surplus_Index > 0
  and then Par."=" (Root_Cmd.Unknown_Mode, Par.Mode_Strict)
then
   declare
      Token : constant String_Type := AST.Get_Argument (Parse_Result.Tree, First_Surplus_Index);
   begin
      Term.Emit_Line
        (Stderr_Sink,
         Term.Plain
           (I18n_Calls.Tr_Template
              (Msgid   => "Error: Unexpected argument '{0}'.",
               Ctxt    => "error",
               Params  => [1 => Token],
               Default => To_String_Type ("Error: Unexpected argument '") & Token
                          & To_String_Type ("'."))));
   end;
   return Exit_Usage_Error;
end if;
```

In Permissive and Collector modes nothing happens. Surplus tokens stay unbound and are never
passed to `Ctx.Add_Unknown_Parameter`, because Step 7.4.1 copies only `Tree.Unknown_Params`,
which the parser fills with unknown *options*.

**Why a direct `Emit_Line` rather than `Validation_Errors`:** the aggregate path prints a
`Validation failed:` header followed by `Get_All_Errors`, so it can never produce the exact
single-line diagnostic FUNC-PARSE-023 prescribes. The direct form matches the other usage errors
(`Unknown option '{0}'.`, `Unknown command '{0}'.`): same sink, same `Tr_Template` / ctxt
`"error"` pattern, same `Exit_Usage_Error`, no `On_Validation_Failure` hook. Placing it after
Step 7.5 gives the "part of validation, help wins" ordering. Placing it before Step 7.6 makes it
win over arity and relationship errors, which the requirement leaves unspecified.

**Mode source.** `Root_Cmd.Unknown_Mode` is the value the parser (Step 6) and the Collector copy
(Step 7.4.1) already use. The per-command `Unknown_Mode_Override` is not consulted anywhere at run
time today. Honouring it only here would make unknown options and surplus positionals disagree
(see §8).

### 4.4 Walkthrough of the acceptance criteria

| Invocation | Limit | Resolution | 6.5 | Binding / surplus | Outcome |
|---|---|---|---|---|---|
| `app -- help` (cmd mode, 1 positional) | 0 | root, RA=1 | skip (1 > 0) | `help` → pos | handler runs (006-AC1) |
| `app -- foo` (subcmds, no positional) | 0 | root, RA=1 | skip | surplus=1 | `Unexpected argument 'foo'` (006-AC2, 023-AC1) |
| `app sub -- sub2` (`sub` 1 positional) | 1 | root/sub, RA=2 | n/a | `sub2` → sub pos | (006-AC3) |
| `app -- sub` (hybrid, 1 positional) | 0 | root, RA=1 | skip | `sub` → root pos | root handler (006-AC4) |
| `app -- version` (direct, 1 positional) | 0 | root, RA=1 | direct | hack skipped (1 > 0) | bound (006-AC5) |
| `app -- --help` | 0 | — | — | early exit stops at `--`; lexer → Argument | bound (006-AC6) |
| `app -- a -- b` (variadic) | 0 | root, RA=1 | skip | `a`,`--`,`b` | (006-AC7) |
| `app sub extra` (leaf, no positional) | 2 | root/sub, RA=2 | no subcmds | surplus=2 | Unexpected `extra` (023-AC2) |
| `app a b` (direct, 1 positional) | 2 | root, RA=1 | direct | surplus=2 | Unexpected `b` (023-AC3) |
| `app sub a -- b c` (1 positional) | 2 | root/sub, RA=2 | n/a | `a` bound, surplus=3 | Unexpected `b` (023-AC4) |
| `app foo` (builtins only, no positional) | 1 | root, RA=1 | **fires** | — | Unknown command + suggestions (023-AC5) |
| `app foo` (cmd mode, 1 positional + subcmds) | 1 | root, RA=1 | **fires** (normal) | — | Unknown command (023-AC10) |
| `app foo` (hybrid, 1 positional + subcmds) | 1 | root, RA=1 | skip (hybrid, has positional) | `foo` → root pos | root handler (023-AC11) |
| `app grp foo` (cmd-mode group, no match) | 2 | root/grp, RA=2 | **fires** (nested) | — | Unknown command, grp suggestions (023-AC12) |
| `app sub extra --help` | 2 | root/sub | n/a | surplus=2 | Step 7.5 help first (023-AC6) |

## 5. SPARK Strategy

- `Aclida.CLI.Parsing.AST` (SPARK_Mode On): the new `Post` clauses are discharged directly from
  the body assignments. `Command_Word_Limit` is an expression function, so its body is visible to
  the prover and its `Post` holds by `Natural'Min`. Target: no new unproved checks.
- `Aclida.CLI.Command` (SPARK_Mode On): the precondition of `AST.Get_Argument`
  (`Index <= Tree.Argument_Count`) inside the resolution loop now follows from
  `Arg_Index <= Limit` and `Limit <= Argument_Count`, the post of `Command_Word_Limit`. `Tree` is
  mode `in`, so `Limit` is a constant; no loop invariant is needed beyond what is proved today.
- `Root_Command` body is not in SPARK. It is unchanged in that respect.
- Verify with `cd libs/cli && alr exec -- gnatprove -P aclida_cli.gpr -u aclida-cli-parsing-ast.adb -u aclida-cli-command.adb`
  and then the full project run. Compare against the current baseline; no regression is allowed.

## 6. Dependencies

None new. Uses the existing `Aclida.CLI.I18n.Call_Sites.Tr_Template`, `Aclida.CLI.Arity` and
`Aclida.CLI.Suggestions`.

## 7. Error Handling

- New diagnostic: `Error: Unexpected argument '{0}'.` (ctxt `error`, param 0 = token as decoded
  code points, emitted verbatim). It is written to stderr, returns `Exit_Usage_Error`, and no
  handler runs. The msgid must be added to `docs/tech-specs/i18n.md` §4.6.I. No `.pot`/msgid
  registry file exists in the repo; `existing/spec-cli` has none for run-path messages.
- `Unknown command '{0}'.` is unchanged in text. It now also fires below the root (the resolved
  command has sub-commands and no positional).
- No exceptions; Result/early-return pattern as in the rest of `Run_With_Argv`.

### Test plan

New suite `libs/cli/tests/src/aclida_delimiter_dispatch_tests.ads/.adb`, registered in
`aclida_cli_tests.adb`, run through `Root.Run (App, Argv)` like `aclida_utf8_argv_tests`:

- A library-level handler sets a "ran" Boolean.
- Assertions check `Exit_Code`, the "ran" flag, and captured-handle values.
- Messages are checked through a translation-callback spy installed with
  `Set_Translation_Function`. The spy records `(Msgid, Params)`, because Run's stderr is not
  capturable in-process.

| Test | Covers |
|---|---|
| `--` + `help` on cmd-mode root with 1 positional → bound, handler ran, exit 0 | 006-AC1 |
| `-- foo`, subcommands, no positional → exit 2, spy saw `Unexpected argument` msgid with `foo`, never `Unknown command` | 006-AC2, 023-AC1 |
| `sub -- sub2` → sub's positional = `sub2`, `sub2` handler not run | 006-AC3 |
| hybrid `-- sub` → root handler ran, sub handler not run | 006-AC4 |
| direct `-- version` → bound, no version handler | 006-AC5 |
| `-- --help` and `-- -V` → bound, exit 0, handler ran | 006-AC6 |
| `-- a -- b` on variadic → 3 values in order | 006-AC7 |
| `help` prints help (exit 0, root handler not run); `sub x` resolves sub | 006-AC8 |
| leaf `sub extra` → exit 2, `extra` | 023-AC2 |
| direct `a b` → exit 2, `b` | 023-AC3 |
| `sub a -- b c` → exit 2, `b` only (spy param) | 023-AC4 |
| `foo` on builtins-only root → `Unknown command` msgid | 023-AC5 |
| `sub extra --help` → exit 0, sub handler not run, no `Unexpected` msgid | 023-AC6 |
| variadic `files a b c d` → 4 values | 023-AC7 |
| cases 023-AC1..4 with `Set_Unknown_Parameter_Mode` Permissive and Collector → handler ran, surplus unbound, `Unknown_Parameter_Count = 0` | 023-AC8 |
| spy returns a rewritten string for the new msgid → exit 2 and the spy was called with ctxt `error` and 1 param | 023-AC9 |
| cmd-mode root with 1 positional + subcommands, `foo` → exit 2, `Unknown command` msgid, handler not run; `-- foo` → bound | 023-AC10, 006-AC1 |
| hybrid root with 1 positional + subcommands, `foo` → bound, root handler ran; hybrid root with none → `Unknown command` | 023-AC11 |
| nested cmd-mode group `grp foo` → `Unknown command` (suggestions from grp) | 023-AC12 |

Unit additions:

- `aclida_cli_parsing_parser_tests`: `Delimiter_Index`/`Command_Word_Limit` for `a -- b c`
  (1/1), `-- x` (0), no delimiter (= count), `a -- b -- c` (second `--` is an operand; count 4,
  limit 1). The last one uses the `Tokenize_Args` path.
- `aclida_command_tests`: `Resolve_Command` on trees with a delimiter; `sub -- sub2` →
  `Remaining_Args = 2`, path length 2.
- `aclida_completion_tests`: `Should_Early_Exit` returns `Continue` for `-- --help`, `-- -h`,
  `-- --version`.
- `aclida_utf8_argv_tests.Test_Positional_After_Delimiter_Non_ASCII`: drop the `Set_Direct_Mode`
  KI-002 workaround (or add a command-mode twin).

**Expected breakages to fix:**

- In-process AUnit suites: none identified. Every existing `Root.Run (…, Argv)` call (env-prefix,
  help-topic, value-providers, utf8, serialization) passes no surplus positionals.
  `help`/`__complete`/`shortcut add|remove` are `Any_Count`.
- Behaviour changes to re-verify, with the test update recorded if any:
  - `app version extra` and `app completion bash extra` → Unexpected argument.
  - `app shortcut foo` → Unknown command instead of the bare-group help.
  - `app foo` on a **hybrid** root that declares a positional → binds instead of
    `Unknown command`.
- Out-of-crate: re-run the `libs/docgen` tests. `aclida-doc` declares no positional, so
  `aclida-doc … -- foo` now gives `Unexpected argument 'foo'`, which is the KI-002 expectation.
  Also re-run the example smoke builds.
- Backends: the new code only compares whole `String_Type` values and slices nothing. Still run
  one wide backend and `uxstring` (the token in the diagnostic must round-trip decoded code
  points, like 023 `{0}`).

## 8. Risks and Open Questions

- **Resolved (user decision 2026-09-28), formerly Q1:** the "Unknown command" exception is
  mode-dependent:
  - **command mode** keeps it even when positionals are declared; those positionals are reachable
    after `--`, which protects typo suggestions;
  - **hybrid mode** falls back to positional binding;
  - **direct mode** never reports it.

  This is recorded in the FUNC-PARSE-023 statement, its AC10–AC12, and its COMMENT.
- **Generalising Step 6.5 below the root** is now explicit in the requirement (AC12). It changes
  `app <group> foo` from silently dropping `foo` (and possibly showing the group's help) to
  `Unknown command 'foo'` with suggestions.
- **Per-command `Unknown_Mode_Override`** is not honoured at run time today, for options or for
  this new check. The spec uses `Root_Cmd.Unknown_Mode` for consistency. Fixing overrides is a
  separate issue.
- **Completion engine** (`__complete -- words…`): the words arrive as operands and still bind to
  `__complete`'s `Any_Count` argument. The engine itself may still suggest sub-commands after a
  user-typed `--`. That is out of scope (SHELL-COMP-POLISH).
- **Side effects before the surplus check:** Steps 7.4.5–7.4.8 (env, providers, defaults) run
  before Step 7.5.1, as they do before the help flag today. They are harmless: no handler runs.
- **Error-ordering:** a surplus token now wins over missing-required/relationship errors. The
  requirement leaves this open; it is documented here.

## 9. Framework Survey

- **clap** (`existing/frameworks/clap/clap_builder/src/parser/parser.rs`):
  - Model: a `trailing_values` Boolean is set on the first `is_escape()` token (`--`, ~L130–138).
    Sub-command lookup (`possible_subcommand`, ~L112–127) is guarded by `if !trailing_values`,
    so operands after `--` are never sub-commands.
  - Surplus positional → `match_arg_error` (~L503–570). After `--`, a token that names a
    sub-command gets the `unnecessary_double_dash` hint. Before `--`:
    - with sub-commands and a did-you-mean candidate → `invalid_subcommand`;
    - with sub-commands and **no positionals** → `unrecognized_subcommand`;
    - otherwise → `unknown_argument` ("unexpected argument 'x' found").

    This is the same split as our Step 6.5 exception versus the Unexpected-argument error.
- **picocli** (`existing/frameworks/picocli/src/main/java/picocli/CommandLine.java`):
  - An `endOfOptions` flag (~L13384, set at ~L13823/13975) makes the remaining tokens positional
    parameters.
  - Unconsumed tokens collect into `unmatched`. Unless `isUnmatchedArgumentsAllowed()`, it throws
    `UnmatchedArgumentException` (~L13691, class ~L18749): "Unmatched argument at index N: 'x'".
  - The allow-unmatched switch is the analogue of our Permissive mode.
- **cobra** (`existing/frameworks/cobra/command.go`, `args.go`):
  - `stripFlags` / `argsMinusFirstX` break at `--` (L688, L726), so sub-command lookup never sees
    post-dash args.
  - `ArgsLenAtDash()` (L901) exposes the positional count at the dash, the same idea as our
    `Delimiter_Index`.
  - Surplus handling is per-command validators; `legacyArgs` (args.go L28) reports
    `unknown command` only for roots with sub-commands, and `NoArgs` rejects extras.
- **Takeaway:** every surveyed framework stores the delimiter as a position or flag at parse time
  and gates sub-command lookup on it. Rejecting surplus operands by default with an opt-out is the
  norm (clap, picocli); cobra leaves it to validators. The Aclida design follows the clap shape
  with the smallest data addition (cobra-style index).
