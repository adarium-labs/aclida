# Technical Specification: Option Occurrence Policy and Required Options

**Requirements:** FUNC-PARSE-024, FUNC-PARSE-025, FUNC-PARSE-026, FUNC-PARSE-027 (new); FUNC-PARSE-005
(clarifying comment), FUNC-PARSE-010, FUNC-PARSE-011,
FUNC-PARSE-014, FUNC-PARSE-015 (amended); FUNC-HELP-005 (amended), FUNC-HELP-015 (new);
REQ-IRJSON-014 (new); FUNC-SHELL-002-H, FUNC-SHELL-014 (amended)
**Design:** ADR-0029 (authoritative, accepted). **Roadmap:** `OPTION-OCCURRENCE-POLICY`. Fixes KI-003.
**Date:** 2026-09-28
**Status:** Implemented (roadmap OPTION-OCCURRENCE-POLICY done)

## 1. Overview

An option's `Arity` currently means two things at once: the values of one occurrence and the
number of occurrences. This lot splits them, as ADR-0029 decides:

- **Arity per occurrence.** Every option factory defaults to `Exactly (1)`. An option arity with
  minimum 0 fails the factory precondition. The parser stops a variadic occurrence at the arity
  maximum. Step 7.6 checks the arity of every option occurrence.
- **Occurrence policy** `Single | Repeatable | Last_Wins`, per option and per flag. Without an
  explicit policy, the root default applies (`Single` unless changed). A second `Single`
  occurrence is reported at a new Step 7.5.2.
- **`Required` options.** A declaration flag, checked at Step 7.6 against the value source (CLI,
  environment or provider satisfy it; the default does not).
- **Binding by command level** (FUNC-PARSE-027, maintainer decision). Each occurrence binds to
  the nearest declaration walking up from the command level where it appears. Today it binds to
  the first registered declaration of that name. Occurrences are then counted per bound
  declaration, so two distinct `--x` at two levels are no longer a repeat. Scoping is strict:
  an occurrence with no visible declaration (declared only below its level, on another branch,
  or non-inheritable on an ancestor) is handled like an unknown option under
  `Unknown_Parameter_Mode`.
- **Derived surfaces.** Completion `Is_Repeatable`, `:` env decoding, help annotations and
  placeholder, and the IR `x-aclida-occurrences` / `required` members all read the declared
  properties instead of guessing from the arity.

Design principles:

1. The parse tree records occurrence boundaries. The binding loop (Step 7.4) derives everything
   else from them: repeat detection, Last_Wins replacement and per-occurrence value counts.
2. Occurrence bookkeeping is **per run** (locals of `Run_With_Argv`) and never stored on a
   handle, so nothing has to be reset between runs.
3. The root default is resolved **lazily** through a single function. This is the same pattern
   as the environment prefix (`Environment.Resolve_Effective_Name` + `Get_Env_Prefix`).

## 2. Affected Packages

| Unit (file) | Change |
|---|---|
| **new** `Aclida.CLI.Occurrences` (`aclida-cli-occurrences.ads`, Pure, SPARK) | Policy types + `Effective` resolution function |
| `Aclida.CLI.Arguments` (`aclida-cli-arguments.ads/.adb`) | `Occurrences` field on `Abstract_Argument`; `Required` field on `Option`; `Is_Required` override for `Option`; `Is_Repeatable` re-derived; `New_Flag` parameter; flag `Value` field (negation fix) |
| `Aclida.CLI.Types.Constrained.{Strings,Integers,Floats,Fixed_Point,Modular,Enumerations}` | 3 `Create_Option` overloads each (18): new default arity, `Occurrences`, `Required`, `Pre` min ≥ 1. `Booleans` has no option factory (env-only): unchanged |
| `Aclida.CLI.Parsing.AST` (SPARK) | `Parsed_Option.Is_Continuation`; `Position` on `Parsed_Option`/`Parsed_Flag`; `Make_Option`/`Make_Flag` contracts; `Nodes_Equal` |
| `Aclida.CLI.Parsing.Parser` (SPARK) | `Option_Def.Max_Values`; bounded variadic capture |
| `Aclida.CLI.Command` (SPARK) | None in source (stores `Option_Def`; the new component comes along) |
| `Aclida.CLI.Commands.Root_Command` (`.ads/.adb`) | Root default setter/getter; Step 4 parser defs + spelling-shape check; Step 7.4 level-scoped binding + occurrence tracking; Steps 7.4.5/7.4.7 source arity; Step 7.5.2; Step 7.6 option arity + Required (whole path); completion and dump call sites |
| `Aclida.CLI.Completion.Engine` | `Default_Policy` parameter; `Is_Repeatable_Def` |
| `Aclida.CLI.Help` (`.ads` SPARK On / `.adb`) | `Annot_Repeatable` kind; `Get_Option_Arity_Description` |
| `Aclida.CLI.Help.Builder`, `.Layout`, `.Renderer` | Option annotation split, `(repeatable)`, ellipsis for Repeatable |
| `Aclida.CLI.Command.Serialization` | `Dump_Input.Default_Occurrences`; `x-aclida-occurrences` |
| `docs/tech-specs/i18n.md` §4.6 D/I/L | 7 new msgid rows (Phase 6 doc follow-up) |
| `libs/docgen` | Migration (§4.10) |

`Aclida.CLI.Command.Options.Extended_Option` (context mirror, `Value_Arity`) is untouched. It is
not a handle factory.

## 3. Type Design

### 3.1 `Aclida.CLI.Occurrences` (new, `with Pure`, SPARK)

```ada
type Occurrence_Declaration is (Root_Default, Single, Repeatable, Last_Wins);
subtype Occurrence_Policy is Occurrence_Declaration range Single .. Last_Wins;

function Effective (Declared : Occurrence_Declaration; Root : Occurrence_Policy)
   return Occurrence_Policy
is (if Declared = Root_Default then Root else Declared)
with Post => (if Declared /= Root_Default then Effective'Result = Declared);
```

- **Placement.** `Arguments` must store the declaration and `Root_Command` must hold the default.
  `Arguments` does not depend on `Command.Options` (where `Conflict_Strategy` lives), and it must
  not. A leaf Pure unit, the `Value_Source` precedent, can be `with`ed by `Arguments`,
  `Root_Command`, `Help.Builder`, `Serialization` and `Completion.Engine` without new edges.
- **"No explicit policy".** This is the literal `Root_Default`. `Occurrence_Policy` is a
  subtype, so the ADR's type name holds. User code writes `Occurrences => Args.Repeatable`
  through the `Arguments` re-exports (§4.1), and no Boolean pair or nullable is needed.
- **Why lazy resolution** (not stamping the default onto handles at registration or Run time):
  handles are often library-level and registered on several roots in tests. The setter can be
  called before or after registration. `Generate_Help` and the completion engine can run
  without `Run`. A stamped copy would go stale in all three cases. `Effective` has no state.

### 3.2 Argument records (private parts of `aclida-cli-arguments.ads`)

- `Abstract_Argument` (~line 766): `Occurrences : Occurrences.Occurrence_Declaration :=
  Root_Default;`. Positionals and env entities ignore it.
- `Option` (~line 847): `Required : Boolean := False;`.
- `Flag` (~line 859): `Value : Boolean := False;`. This is the value of the last applied
  spelling. Today `Set_Flag_Value (False)` sets `Set := True` and `Get_Flag` then returns True,
  so `--no-x` reads as set. FUNC-PARSE-025 AC5 (`Last_Wins`: the last spelling decides) needs
  this fixed. `Get_Flag` becomes `(if Set then Value else Default_Value)`.
  `Add_Value_From_String` sets `Value := True`. `Set_Flag_Value (V)` sets `Value := V`. `Reset`
  clears `Value`.
- The default field arity stays `Zero_Or_One`. It only matters for direct record use.
  Factories set the arity explicitly.

### 3.3 Parse tree (`aclida-cli-parsing-ast.ads`, SPARK)

`Parsed_Option` (line 101) gets `Is_Continuation : Boolean`: False for the first value of an
occurrence, True for values 2..n captured by the variadic loop. An occurrence is a
non-continuation `Node_Option` followed by its continuation nodes. A `Node_Flag` is always one
occurrence.

No spelling field is needed. `{0}` is rebuilt from the node:

- options: `"--" & Name` when `Is_Long`, `"-" & Name` otherwise;
- flags: `"--no-" & Name` for a negated long flag (`not Present`), `"--" & Name` or `"-" & Name`
  otherwise.

This holds because the parser keeps the token text: the long name, or the short char (parser
line 415/427/461). Aliases are the short char only (the IR "aliases" rule).

### 3.4 Parser definition (`aclida-cli-parsing-parser.ads` line 167)

`Option_Def` gets `Max_Values : Positive`: the per-occurrence arity maximum, `Positive'Last`
when unbounded. `Is_Variadic` keeps its meaning (`Max_Values > 1`, i.e. arity maximum > 1) and
stays a separate field so that existing callers keep compiling.

## 4. Interface Design

### 4.1 Arguments (`aclida-cli-arguments.ads`)

```ada
procedure Set_Occurrences (Argument_Instance : in out Abstract_Argument'Class;
                           Declared : Aclida.CLI.Occurrences.Occurrence_Declaration);
function Get_Declared_Occurrences (Argument_Instance : access Abstract_Argument)
   return Aclida.CLI.Occurrences.Occurrence_Declaration;
--  Positionals/env entities: Single. Options/flags: Effective (declared, Root_Default).
function Effective_Occurrences (Argument_Instance : Argument_Access;
                                Root_Default : Aclida.CLI.Occurrences.Occurrence_Policy)
   return Aclida.CLI.Occurrences.Occurrence_Policy;
procedure Set_Required (Argument_Instance : in out Option'Class; Required : Boolean);
```

- `Is_Required` (line 196): the doc changes to "options: the `Required` declaration;
  positionals/env entities: arity minimum > 0; flags: False". Implemented as a private
  `overriding function Is_Required (… : access Option)`. The base body (adb:35) is unchanged.
- `Is_Repeatable` (line 217) becomes
  `Is_Repeatable (Argument_Instance : Argument_Access; Root_Default : Occurrence_Policy)`. It is
  True iff `Is_Option or Is_Flag` and the effective policy is in `Repeatable | Last_Wins` ("a
  further occurrence is legal", FUNC-SHELL-014). The root parameter has no default, which forces
  every caller to supply it. The expression function moves to the body.
- `New_Flag` (line 620): adds `Occurrences : Occurrence_Declaration := Root_Default`. No
  `Required`.
- `Optional_Single_Arity` / `Required_Single_Arity` stay. The first is still used for
  positionals and env entities, the second for positionals.
- New constant `Single_Value_Arity : constant Arity := Exactly (1)` next to
  `Required_Single_Arity` (FUNC-PARSE-024): the default arity of every option factory. It has
  the same value as `Required_Single_Arity` but does not suggest "required" for options.
- **Policy re-exports** (FUNC-PARSE-025, example-checkpoint decision): so that a declaration
  needs only `Aclida.CLI.Arguments` (`Occurrences => Args.Repeatable`), `Arguments` re-exports
  `subtype Occurrence_Declaration is Aclida.CLI.Occurrences.Occurrence_Declaration` and the
  four literals as renaming functions (`function Repeatable return Occurrence_Declaration
  renames Aclida.CLI.Occurrences.Repeatable;`, same for `Root_Default`, `Single`,
  `Last_Wins`). Renaming functions are overloadable like the literals, so a unit that
  `use`s both packages still resolves by profile. No name in `Arguments` or in the typed
  generics clashes: the only homonym is the `Root_Default` formal of `Is_Repeatable` /
  `Effective_Occurrences`, which is local to their profiles. The core unit keeps its names.

### 4.2 Typed option factories

For every `Create_Option` overload in Strings (ads 341/369/398), Integers (247/268/290),
Floats (230/251/273), Fixed_Point (231/252/274), Modular (229/250/272) and
Enumerations (231/252/274):

- `Arity_In` default: `Optional_Single_Arity` → `Aclida.CLI.Arguments.Single_Value_Arity`
  (`Exactly (1)`).
- New parameters after `Inheritable`: `Occurrences : Aclida.CLI.Occurrences.Occurrence_Declaration
  := Aclida.CLI.Occurrences.Root_Default` and `Required : Boolean := False`.
- `Pre => (Length (Long_Name) > 0 or else Short_Name /= NUL) and then
  Aclida.CLI.Arity.Minimum_Required (Arity_In) >= 1` (FUNC-PARSE-024 AC2).
- The overloads taking `Default` or `Defaults` add `and then not Required` (FUNC-PARSE-026
  AC12): a required option's default could never apply, so the combination is rejected at
  declaration. `Set_Required (True)` on a default-carrying option stays legal; the runtime rule
  "a default does not satisfy `Required`" (Step 7.6, value-source check) still covers it.
- Bodies call `Set_Occurrences` and `Set_Required` next to the existing `Set_Arity`.

`Create_Argument` and `Create_Environment_Variable` are unchanged: same defaults, same
`Pre … = 0` on the env variants. Positional arity keeps counting the total value count.

### 4.3 Root_Command

```ada
procedure Set_Default_Occurrence_Policy (Root : Root_Command_Access;
                                         Policy : Aclida.CLI.Occurrences.Occurrence_Policy);
function Get_Default_Occurrence_Policy (Root : Root_Command_Access)
   return Aclida.CLI.Occurrences.Occurrence_Policy;
```

These sit next to `Set_Conflict_Strategy` (adb 848) and `Set_Env_Prefix` (ads 836). The private
field `Default_Occurrences : Occurrence_Policy := Single` defaults to `Single` in the
constructor.

### 4.4 Parser (Step 4 + Step 6)

- `Def_Option` / `Def_Long_Option` / `Def_Short_Option` get `Max_Values : Positive :=
  Positive'Last`, added to the Post and `Options_Equal`. `Def_Flag` sets 1.
- `Build_Option_Definitions` (root adb 2102-2105) passes `Is_Variadic => Args.Is_Variadic
  (Reg_Arg)` and `Max_Values => Ari.Maximum_Allowed (Args.Get_Arity (Reg_Arg))` (≥ 1 by the
  factory Pre).
- **Verified defect.** The variadic loop (parser adb 430-443) is unbounded: it stops only at a
  non-`Argument` token or end of input. New loop: `Taken : Positive := 1; while Taken <
  Opt_Def.Max_Values and then Context.Current_Index < Last_Index loop … exit when Lookahead.Kind
  /= Tok.Argument; Add_Option (… Is_Continuation => True); Taken := Taken + 1;`. Option tokens,
  `--` (`Delimiter`), `++` (`Variadic_Sep`) and end of input are not `Argument` tokens, so the
  existing stop conditions hold (FUNC-PARSE-024 AC5/6/7).
- **Attached values** (decided, FUNC-PARSE-024 AC9). An attached value (`--x=v`, `-xv`) arrives
  as an `Option_Value` token (lexer 283/403). It produces exactly one value and no continuation:
  the `Next_Is_Value` branch (parser 411-417) never enters the variadic loop. This is today's
  code, now normative. Step 7.6 validates the one-value occurrence, so `--pair=a b` with
  `Exactly (2)` is an arity error.
- **Spelling-shape check** (FUNC-PARSE-027 AC8). Parsing is flat: one lexer table and one parser
  table for the whole tree, built before command resolution. `Build_Option_Definitions`
  therefore rejects declarations that share a spelling (same long name, or same short char)
  but differ in token shape, i.e. flag vs value-taking option, or a different `Max_Values`.
  Same-shape redeclarations are fine: the first matching parser def is used, and its shape is
  shared. On a conflict, Step 4 writes the developer-facing literal `Internal error: conflicting
  declarations of option '<spelling>'` (not a msgid, like the existing "Internal error" literal
  at adb 3584) and returns `Exit_Internal` before tokenizing. The built-in help/version flags are
  already de-conflicted by `Setup_Builtin_Flags`, and their per-level copies have the same
  shape.
- Positional arity, Step 7.3 binding and surplus detection are unchanged. A token left over by a
  bounded occurrence becomes a positional (AC6/AC7).

### 4.5 `Run_With_Argv` (`aclida-cli-commands-root_command.adb`)

**Step 6.1 (new): level-scoped binding and the out-of-scope check (FUNC-PARSE-027).** This step
runs right after the `Cmd.Is_Resolved (Resolution)` success test (adb 3094-3136) and before
Step 6.2 (topic dispatch). That is the earliest point where the command path is known, and it
precedes everything a genuine unknown-option error precedes, except command resolution itself.
It computes, once, a body-local array
`Node_Target : array (AST index range) of Natural` (`0` = not bound, `Builtin` = built-in,
otherwise the `Custom_Args` index `J`). The array is then passed to `Sync_AST_To_Handles`.

- **Level of each node.** `Resolve_Command` (command.adb 477-552, always `Implicit_Root` from
  Run) appends `Path (k + 1)` for positional token `k`, for `k = 1 .. Path_Length - 1`. The
  command words are therefore exactly the first `Path_Length - 1` `Node_Argument` nodes, in
  node order. The walk keeps `Positionals_Seen`, which is incremented on every
  `Node_Argument`. The level of an option or flag node is
  `Path (1 + Natural'Min (Positionals_Seen, Path_Length - 1))`. Examples:
  - nodes before the first command word → root;
  - nodes between the words of `sub` and `sub2` → `sub`;
  - nodes after the last word, even after operands → leaf.

  Post-`--` tokens are `Node_Argument`s and are never options. The pre-version-hack path is
  used; the direct-mode `version` append (3174) adds a built-in-only level, so the scope
  result is identical either way.
- **Built-ins first.** The node spelling is compared with `help` / `Help_Short` and `version`
  / `Version_Short`, the conflict-resolved names from `Setup_Builtin_Flags` (adb 560-575).
  These flags are parser defs only: they are not in `Custom_Args` (verified,
  `Build_Option_Definitions` 2068-2080), and Step 7.5 reads them from the AST. On a match,
  `Node_Target := Builtin`: they are in scope at every level, and Step 7.4 skips them as today.
  - Built-in sub-command options (`completion --install`, registered with `Inheritable => False`
    on the completion command, adb 3717-3733) are ordinary `Custom_Args` entries and are in
    scope at their own level.
  - The `__complete` words arrive after `--` (bash backend line 37) and are never options.
- **Declaration lookup.** One body-local function
  `Bind_Target (Level_Index, Name, Is_Long, Want_Flag, Negated) return Natural` replaces the
  three first-registered loops (2292/2308, 2357, 2408/2424). It walks `Path (Level_Index)`,
  then `Path (Level_Index - 1)`, … up to `Path (1)`. At each command it takes the first `J`
  that meets all of the following:
  - `Custom_Args (J).Command_Id` is that command;
  - `not Is_Argument (J)` (the current loops omit this guard) and the same kind (flag or
    non-flag);
  - the spelling matches:
    - long: `Get_Name = Name`;
    - negated: `Get_Name = Name` and `not Has_Negation_Suppressed`;
    - short: `Get_Short_Name = Name (1)`;
  - **visibility**: the command is the level itself, or `Args.Is_Inheritable (J)`. A
    non-inheritable ancestor declaration is skipped and the walk continues upward.

  `Inheritable` is today read only by help and completion. It gains this parse-time meaning
  (FUNC-PARSE-027, B). There are no fallbacks: `0` means out of scope.
- **Out-of-scope nodes** (`Node_Target = 0` for a non-continuation option node or a flag
  node) follow `Root_Cmd.Unknown_Mode`:
  - **Strict.** Report the FIRST such node in command-line order and return
    `Exit_Usage_Error`. The Step 6 unknown-option emission (adb 3049-3075) is factored into a
    local `Emit_Unknown_Option (Unknown_Opt : String_Type)` and reused verbatim:
    - msgid `Error: Unknown option '{0}'.`, ctxt `error`;
    - `Format_Suggestions (Sug.Suggest_Option (Unknown_Opt, Collect_Option_Names (Root_Cmd)))`;
    - `Shortcut_Suffix`, stderr.

    `{0}` has today's parser form, the bare token text: `Name` for options and positive flags,
    `"no-" & Name` for a negated long flag, and the short char for a short spelling. No new
    msgid.
  - **Permissive.** The node and its continuations are marked ignored. Step 7.4 skips them:
    not bound, not counted.
  - **Collector.** Each value node of the occurrence (or the flag node) becomes an
    `AST.Unknown_Parameter` with these fields:
    - `Name` = the bare name as above, `Is_Long`;
    - `Value` = that node's value (`Empty_String` for flags);
    - `Position` = the option token index.

    These are added to the context by Step 7.4.1 after the parser-collected ones. The mode's
    existing `MAX_UNKNOWN_PARAMETERS` bound applies.

  *Deliberate difference from a spelling declared nowhere:* the value tokens that the flat
  parse attached to the occurrence stay consumed. They do not become positionals, because the
  shape of a declared spelling is global (spelling-shape check, §4.4). This avoids a re-parse
  and keeps command-word positions stable.
- **Precedence.** Identical to the genuine unknown-option error:
  - Pre-parse `Process_Early_Exit` (`Should_Early_Exit`, adb 462-517) still wins. It scans
    tokens up to the first non-option for `--help`/`-h`, and every token before `--` for
    `--version`/`-V`.
  - The in-run help/version dispatch (7.5), topic dispatch (6.2), unknown-command (6.5),
    surplus (7.5.1) and repeat (7.5.2) checks all come later, just as a parser `Parse_Error`
    at Step 6 preempts them today. So `app --subopt v sub --help` errors like
    `app --bogus v sub --help` does today (FUNC-PARSE-027 AC13).
  - Only difference: resolution runs first, so an unknown sub-command word is reported before
    an out-of-scope option.

**AST addition for the Collector position:** `Parsed_Option` and `Parsed_Flag` gain
`Position : Natural` (the option token index, `0` by default in `Make_*`). The parser sets it
from `Context.Current_Index` at 415/427/439/461. This is the same value the parser already
records for its own unknowns (parser 489).

**Step 7.4, `Sync_AST_To_Handles` (2194).** The signature gains the following parameters:
- in: `Node_Target`;
- out: `Occurrence_Log : out Occurrence_Log_Type`;
- out: `First_Repeat_Spelling : out String_Type` (`Empty_String` = none).

Both out types are private to the body. The log is an array `(1 .. AST.Max_Nodes)` of
`(Arg_Index : Positive; Value_Count : Natural)` plus a `Last : Natural` count. A local
`Occ_Count : array (1 .. Root_Cmd.Custom_Args.Count) of Natural := (others => 0)` counts
occurrences per handle. The three name-resolution loops disappear: the handle is
`Custom_Args (Node_Target (I)).Arg`. `Builtin` and ignored nodes are skipped (continuations
follow their start node).

`Origin_Id` for the context mirror is `Custom_Args (J).Command_Id` of the bound handle.
`Context.Conflict_Strategy` and `Ctx.Get_Option` are unchanged (FUNC-PARSE-005 comment).

Outcomes:

- `app --x a sub --x b` with two distinct declarations binds two handles with one occurrence
  each, so there is no error.
- With `--x` declared only on `app` (inheritable), both occurrences hit the same handle and
  count twice (FUNC-PARSE-025 AC6, AC19; FUNC-PARSE-027 AC1-7).

On each **occurrence start**, i.e. a `Node_Flag`, or a `Node_Option` with `not Is_Continuation`:

1. `Occ_Count (J) += 1`. For options only, open a log entry `(J, 0)`.
2. `P := Args.Effective_Occurrences (Arg, Root_Cmd.Default_Occurrences)`.
3. If `Occ_Count (J) > 1`:
   - `Single`: if `First_Repeat_Spelling` is empty, store the node spelling (§3.3). Skip binding
     for this occurrence and its continuations (nothing is printed: Step 7.5.2 exits first).
   - `Last_Wins`: `Args.Reset (Arg.all)`. The dispatching reset clears the string and typed value
     vectors, and for flags `Set`, `Value` and the count. Then bind normally. Result:
     `Value_Count` is that of the last occurrence (FUNC-PARSE-025 AC8).
   - `Repeatable`: bind normally (append; flags count).

Each option node (start or continuation) increments the open entry's `Value_Count`, then binds
as today (`Add_Value_From_String`, `Set_Value_Source (CLI)`, context mirror).

**Flag count** (decided: effective positive occurrences, FUNC-PARSE-025 AC13/16-18). Negated
flags count as occurrences of the same flag (for repeat detection). When applied:

- A **negated** occurrence always does `Args.Reset (Flag)` then `Set_Flag_Value (False)`: the
  count is 0 and `Value` is False, under every policy.
- A **positive** occurrence does `Add_Value_From_String` (count + 1, `Value` True), preceded by
  `Reset` under `Last_Wins` only.

So `Repeatable` `-vv --no-verbose -v` gives 1, `Last_Wins` gives 1 or 0 by the last spelling,
and `Single` gives 1 or 0. `Set_Flag_Value` itself only sets `Set`/`Value` and increments the
count on True. The reset lives in the sync, so the primitives keep their unit-test contract.

**Environment vs CLI.** Env binding (7.4.5) runs after this step and is gated on
`Value_Source = Unset`, so any CLI occurrence replaces env entirely (FUNC-PARSE-025 AC9). No
change is needed. Env and providers never touch `Occ_Count`: they are not occurrences.

**Step 7.4.5, `Bind_Option_Env_Bindings` (2741).** The multi-value condition (2769) becomes
`Args.Is_Variadic (Entity) or else (Args.Is_Option (Entity) and then
Args.Effective_Occurrences (Entity, Get_Default_Occurrence_Policy (Root_Cmd)) = Repeatable)`.
Flags keep pure presence. `Bind_Env_Entities` (standalone entities) is unchanged.

**Source arity** (decided: FUNC-PARSE-024 AC10/11, FUNC-SHELL-002-H):

- For an option, after binding the decoded list of `N` values, when the effective policy is
  `Single` or `Last_Wins`, run `Ari.Validate_Arity (Get_Arity, N)`. On failure, add
  `"Env " & Effective & ": " & fragment` (the existing env error label, redaction unaffected
  because the fragment carries counts only).
- For `Repeatable`, each decoded value is one occurrence of one value. Each is already
  converted and validated by `Add_Value_From_String`, and no list-level arity check runs.
- `N` is 1 when there is no decoding.

**Step 7.4.7, `Bind_Config_Providers` (2634).** The same rule applies to `VP.Length (Vals)` for
options. The label is the existing `provider '<name>' value for '<long>': ` prefix
(2671-2675). Defaults (7.4.8) are not checked.

**Step 7.5.2 (new)** runs right after 7.5.1 (3367-3387), after the help/version dispatch, and
before 7.6, hooks and the handler. If `First_Repeat_Spelling` is not empty, emit to stderr with
`I18n_Calls.Tr_Template (Msgid => "Error: Option '{0}' cannot be used more than once.", Ctxt =>
"error", Params => [1 => First_Repeat_Spelling], Default => …)`, byte-shaped like 7.5.1, and
return `Exit_Usage_Error`. Built-in `-h`/`--version` repeats are harmless because 7.5 returns
first (AC11). A surplus positional is reported first (AC15). This check runs regardless of
`Unknown_Mode`.

**Step 7.6 (3389).** Inside the existing per-argument loop, for each registered `J`, in this
order:

- (a) Positional arity: unchanged (`Is_Argument` and resolved command).
- (b) **Option per-occurrence arity**: for every log entry with `Arg_Index = J`, in
  command-line order, run `Ari.Validate_Arity (Get_Arity, Value_Count)`. On failure, add
  `Option_Label (Arg) & ": " & Error_Message`. The existing fragments are reused
  (FUNC-PARSE-024). There is no command-id filter: the occurrence exists on the command line.
  Entries overridden by Last_Wins are still validated ("every occurrence").
- (c) **Required**: `Args.Is_Option (Reg_Arg) and then Args.Is_Required (Reg_Arg)` and declared
  on ANY command of `Resolution.Path` (decided, FUNC-PARSE-026 "Scope" + AC11; `Inheritable`
  is irrelevant; commands outside the path are not checked). If `Get_Value_Source` is `Unset`
  or `Default`, add
  `Option_Label & ": " & I18n_Calls.Tr (To_String_Type ("required option is missing"),
  "error")`. The value source is set by 7.4 (CLI), 7.4.5 (Environment) and 7.4.7
  (`Configuration_Provider`) before 7.4.8 stamps `Default`. Checking the source, not
  `Has_Value`, is what makes "the default does not satisfy it" (FUNC-PARSE-026) hold. Order is
  verified: 7.4 → 7.4.5 → 7.4.6 → 7.4.7 → 7.4.8 → 7.5 → 7.5.1 → 7.5.2 → 7.6 (adb 3271-3389).
- (d) `Validate` and its catch: unchanged. The ad-hoc `"--" & Arg_Name` label at 3419 switches
  to `Option_Label`.

`Option_Label (Arg)` is a new body-local helper: `"--" & long`, or `"-" & short` when the option
has no long name. The aggregate prints under the existing literal `Validation failed:` header
(3460), exit `Exit_Usage_Error`.

**Reset between runs.** Occurrence state lives in the `Run_With_Argv` locals only. Handle values
and `Value_Source` are still never reset by `Run`. That is a pre-existing constraint: the env
gate already relies on it, and tests use fresh handles. It is noted in §8, not changed here.

### 4.6 Completion (FUNC-SHELL-014)

`Completion.Engine.Generate_Completions` and both `Get_Option_Completions` overloads (ads
175/204) get `Default_Policy : Aclida.CLI.Occurrences.Occurrence_Policy :=
Aclida.CLI.Occurrences.Single`. The default equals the framework default, so existing callers
keep compiling. The root call site (adb 4016-4021) passes
`Get_Default_Occurrence_Policy (Current_Root)`.

`Is_Repeatable_Def` (engine adb 294): with metadata, `Args.Is_Repeatable (Arg, Default_Policy)`.
Without metadata (`Argument_Lookup = null`), `Default_Policy /= Single`. The `Opt.Is_Variadic`
fallback is dropped: repetition no longer derives from the arity.

### 4.7 Help (FUNC-HELP-005, FUNC-HELP-015)

- `Aclida.CLI.Help` (ads 119): add `Annot_Repeatable` to `Annotation_Kind` and to the `Text`
  variant (ads 130). Add `function Get_Option_Arity_Description (Arity : Ari.Arity; Required :
  Boolean) return String_Type` (body `SPARK_Mode (Off)`, next to `Get_Arity_Description` at adb
  593). It returns the ten combinations of FUNC-HELP-005:
  - Required cases reuse the existing msgids. Only bare `(required)` keeps the `Required_Marker`
    style, as today.
  - Not-required exactly-1 returns `Empty_String`.
  - Not-required cases otherwise use the 4 new msgids (§7).
  - Kind mapping: `Exactly_N`, `One_Or_More` / `At_Least_N (1)` → "1 or more",
    `At_Least_N (N > 1)`, `Range_N_M` (1..1 → single-value case; N..N with N > 1 keeps the
    range wording).
  - Min-0 kinds are unreachable for options (factory Pre). They fall back to
    `Get_Arity_Description` for totality.

  `Get_Arity_Description` is unchanged (positionals, env entities).
- `Help.Builder.Build_Annotations` (262) gets `Default_Policy : Occurrence_Policy := Single`.
  - Arity annotation: `Get_Option_Arity_Description (Get_Arity, Is_Required)` when
    `Args.Is_Option (Arg)`, the existing call otherwise. Flags yield empty, as today.
  - Then, immediately after the arity annotation, an `Annot_Repeatable` annotation with text
    `Tr ("(repeatable)", "annotation")` when `(Is_Option or Is_Flag) and Effective = Repeatable`.
    Canonical order: Arity, Repeatable, Default, Allowed, Env, Deprecated.
  - Callers 427 and 498 pass `Root.Get_Default_Occurrence_Policy (Root_Cmd)`. Caller 956 (env
    section) keeps the default.
- `Build_Left_Column (Arg, Default_Policy)` (181): `Suffix_ST` (220) becomes `not Is_Flg and
  then (Is_Variadic or else Effective = Repeatable)` → `<META…>` (the existing
  `Variadic_Ellipsis` and its ASCII fallback). Flags get no ellipsis. `Build_Positional_Placeholder`
  is unchanged.
- `Help.Layout` (294) and `Help.Renderer` (191) get an `Annot_Repeatable` case arm rendered as
  plain text, like the arity arm. The options formatter's `Field_Arity` branch (renderer 526-527)
  also renders a following `Annot_Repeatable`, so the public `Option_Field` enum is unchanged.
- The usage line is unaffected (`[OPTIONS]`).

### 4.8 Command IR dump (REQ-IRJSON-014)

- `Dump_Input` gets `Default_Occurrences : Occurrence_Policy`. `Make_Dump_Input` (ads 310) gets
  a trailing `Default_Occurrences : Occurrence_Policy := Single` parameter. The
  `__dump-registry` handler (root adb ~4073) passes the root value.
- `Emit_Feed_Option` (584, options and flags): after the `x-aclida-sensitive` member (672),
  emit `Emit_Str (O_Level, "x-aclida-occurrences", "repeatable" | "last-wins")` iff
  `Effective_Occurrences (Handle, Walk_Input.Default_Occurrences) /= Single`.
- `"required"` (620) needs no code change: it reads `Args.Is_Required`, which is the declaration
  for options and False for flags.
- `Emit_Def_Option` (731, registry-only defs such as the built-ins) emits the member iff the root
  default is not `Single`: those defs have no explicit policy. Positional objects never carry
  the member.

### 4.9 Flag semantics summary

| Policy | `-vvv` | `--x --no-x` | `Get_Flag_Count` |
|---|---|---|---|
| Single | error `{0}`=`-v` | error `{0}`=`--no-x` | `--x` → 1, `--no-x` → 0 |
| Repeatable | count 3 | `Get_Flag` False, count 0 | positive occurrences since the last `--no-x` (`-vv --no-verbose -v` → 1) |
| Last_Wins | set, count 1 | `Get_Flag` False, count 0 | 1 if the last spelling is positive, else 0 |

### 4.10 docgen follow-up (`libs/docgen`)

- `aclida_docgen-command.adb` 94-178:
  - `--see-also` and `--no-section`: `Occurrences => Repeatable`, arity `Exactly (1)` (the
    default). `--no-section A B` then leaves `B` as an operand (FUNC-PARSE-025 AC7).
  - `--input`, `--section`, `--separator`, `--date`, `--title`, `--source`, `--manual`: drop
    `Arity_In => Ari.Optional`. Default `Exactly (1)`, root default `Single`.
  - `--output-dir` keeps `Exactly (1)`. It may adopt `Required => True` if docgen's own missing
    check is retired (docgen's choice; `Test_Missing_Output_Directory_Is_Usage` pins the current
    message).
- Remove `Last_Image` (227). Use `Get_Value` for single-valued options, and drop the
  last-index read in `Section_Value` (243).
- `tests/src/aclida_docgen_options_tests.adb`:
  - `Test_Repeated_Option_Last_Wins` (297) becomes "a repeated single-valued option is a usage
    error".
  - `Test_Repeatable_Options_Take_One_Value` (310) is now satisfied by the framework.
- ADR-0028 point 5 is already amended by ADR-0029.

## 5. SPARK Strategy

| Unit | Mode | Contract changes |
|---|---|---|
| `Aclida.CLI.Occurrences` | Pure, SPARK On | `Effective` expression function + Post (trivially proved) |
| `Parsing.AST` | On | `Make_Option (…; Is_Continuation : Boolean := False; Position : Natural := 0)` and `Make_Flag (…; Position : Natural := 0)`; Posts add the field equalities; `Nodes_Equal` compares the new fields; `Add_Option` / `Add_Flag` Pre/Post unchanged |
| `Parsing.Parser` | On (loops "proof deferred") | `Def_*` Posts add `Max_Values`; the bounded loop keeps the `Add_Option` Pre obligation that exists today. `Taken < Max_Values` strictly narrows the loop, so it introduces no new overflow (`Taken` ≤ `Positive'Last - 1` inside the loop) |
| `Command` | On | None (record component only) |
| `Help` spec | On | New declarations only; body islands Off (existing pattern) |
| `Types.Constrained.*` specs | On | `Pre` conjunct `Aclida.CLI.Arity.Minimum_Required (Arity_In) >= 1` (SPARK function) |
| `Arity` | On | None |
| `Arguments`, `Root_Command`, `Completion.Engine`, `Help.Builder`, `Serialization` | Off / N/A | None |

Validation: `alr exec -- gnatprove -P aclida_cli.gpr` must keep the AST and Parser levels.

## 6. Dependencies

No new crates. New edges only towards the Pure leaf `Aclida.CLI.Occurrences`. Reused:
`Arity.Validate_Arity` and its fragments, `I18n.Call_Sites.Tr` / `Tr_Template`,
`Environment.Decode_Multi_Value`, and the dispatching `Arguments.Reset` (typed overrides already
clear their typed vectors, e.g. strings adb 1313).

## 7. Error Handling

No exceptions: the Result/early-return style of `Run_With_Argv` is kept. New msgids (all
framework-owned, FUNC-I18N-004). No `.pot` or msgid-inventory file exists in `libs/`: the only
catalogue, `existing/spec-cli/workbench/**/showcase_app.pot`, is app-text only, and no test
enumerates msgids. The rows go into `docs/tech-specs/i18n.md` §4.6.

| msgid | ctxt | params | §4.6 table |
|---|---|---|---|
| `Error: Option '{0}' cannot be used more than once.` | `error` | 0 = spelling of the 2nd occurrence as typed | I |
| `required option is missing` | `error` | — | L (validation fragment) |
| `(exactly {0} values)` | `annotation` | 0 = count | D |
| `(1 or more values)` | `annotation` | — | D |
| `(at least {0} values)` | `annotation` | 0 = min | D |
| `({0} to {1} values)` | `annotation` | 0 = min, 1 = max | D |
| `(repeatable)` | `annotation` | — | D |

Parameterised annotations follow the D4 canonical-template rule of `Get_Arity_Description`:
trimmed decimals go to the callback, the identity default is `'Image` composition. The existing
`Errors` msgids `Missing required option '--{0}'` / `Required option '{0}' was not provided`
(table H) are not used on this path. The requirement fixes the fragment form.

Source-arity errors (env, provider) reuse the existing `Validate_Arity` fragments with the
existing labels, so they add no msgid. The spelling-shape conflict of Step 4 is a
developer-facing literal returning `Exit_Internal`; it is not routed through i18n, like the
existing `Internal error:` literal.

### Breakage inventory (for `/spec-to-test`, `/example-update`)

**A. Option declarations with minimum 0.** These fail the new Pre (16 sites):

- Examples (6):
  - `completion_demo_handler.ads:54` `--tag` (`Any_Count`)
  - `hello_world_handler.ads:82` `--greeting` (`Optional_Single_Arity`)
  - `env_mapping_handler.ads:41` `--search-path` (`Any_Count`)
  - `doc_producer_demo_args.ads:178` `--exclude` (`Any_Count`)
  - `options_demo_types.ads:97` `--include` (`Any_Count`)
  - `showcase_app_args.ads:208` `--tag` (`Any_Count`)

  Migration: `Any_Count` becomes `Occurrences => Repeatable` (plus `One_Plus` if one occurrence
  should stay greedy). `Optional_Single_Arity` is dropped.
- Tests (1): `aclida_completion_tests.adb:2175`.
- docgen (9): `aclida_docgen-command.adb` 99-178.

Positional and env-entity min-0 declarations (hello_world:72, ls_like:69, advanced_parsing:65/72,
positional_args_demo:106, showcase:289, env tests) are **unaffected**.

**B. Counting flag.** `showcase_app --debug` (`showcase_app_args.ads:118-121`, handler adb:100)
needs `Occurrences => Repeatable`.

**C. Tests that break by design:**

- `aclida_completion_tests.adb`:
  - `Test_Is_Repeatable_Contract` (2167): new signature, and repetition by policy.
  - `Test_Already_Used_Repeatable_Still_Suggested` (2207): relies on the dropped
    `Opt.Is_Variadic` fallback. Use `Default_Policy` or a lookup.
- `aclida_help_pipeline_tests.adb:1269/1271`: `(optional)` on `--port` disappears.
- `aclida_docgen_options_tests.adb:297`: last-wins becomes a usage error.
- IR fixtures `libs/docgen/test-data/dumps/{hello_world,showcase_app,doc_producer_demo}.json`
  and the man/markdown goldens of those 3 apps: regenerate. Option objects currently carry no
  `"required": true` (all 0). The drift is `x-aclida-occurrences` plus holder `maximum` changes
  from the migrations in A.
- `existing/spec-cli` goldens, if they are regenerated from these apps: separate repo, follow-up.

`aclida_arguments_tests.adb` flag tests (135, 164, 235) keep passing: they call the primitives
directly, and `Test_Set_Flag_Value` does not assert `Get_Flag` after `False`.

`aclida_conflict_resolution_tests.adb` builds execution contexts directly (`Ctx.Get_Option`), so
the level-scoped binding does not affect it. A `Run`-based test that declares one name at two
levels will now see each value on its own level's handle (FUNC-PARSE-027). None was found; the
full run will confirm.

**D. Reliance on the old acceptance** (options typed before their sub-command word; a
non-inheritable ancestor option used below its command). None was found in tests or examples:

- **Tests calling `Run` with argv** (7 files: `aclida_delimiter_dispatch_tests`,
  `aclida_env_prefix_runtime_tests`, `aclida_help_topic_tests`, `aclida_root_command_tests`,
  `aclida_value_providers_tests`, `aclida_utf8_argv_tests`, `aclida_command_serialization_tests`)
  use only built-ins or options at their declaring level (`--name`, `--report-origin`).
- **`Inheritable => False`** appears only in the five `aclida_types_constrained_*_tests`
  factory-metadata tests (line ~215, no `Run`) and on the built-in `completion --install`
  (own level).
- **Completion "before sub-command" tests** (`aclida_completion_tests.adb` 2283, 931) exercise
  the completion engine, not `Run`, so they are unaffected.
- **Not audited:** example READMEs and scripted invocations. `/example-update` should check
  them.

A same-line grep found no test that repeats an option or flag through `Run`. `/spec-to-test`
must still run the full suite on all backends, because multi-line argv builders are not
grep-visible.

## 8. Risks and Open Questions

**Resolved by the maintainer (2026-09-28).** All six earlier open items are decided and folded
into §4 and the requirements:

| Item | Decision | Where |
|---|---|---|
| 1 | Required options are enforced on the whole resolved path | FUNC-PARSE-026 |
| 2 | An attached value carries exactly one value, with no continuation | FUNC-PARSE-024 |
| 3, 4 | The flag count is the number of effective positive occurrences | FUNC-PARSE-025 |
| 5 | Env/provider values: one occurrence for `Single`/`Last_Wins`, one per value for `Repeatable` | FUNC-PARSE-024, FUNC-SHELL-002-H |
| 6 | Binding by command level | new FUNC-PARSE-027, FUNC-PARSE-005 comment |
| A | Out-of-scope occurrences follow `Unknown_Parameter_Mode`, reusing `Error: Unknown option '{0}'.` | FUNC-PARSE-027 AC10-13, FUNC-PARSE-007 comment |
| B | `Inheritable => False` stops visibility below the declaring command | FUNC-PARSE-027 AC6, FUNC-PARSE-013 comment |

No open question remains. Two points should be confirmed at spec review, because they follow
from the decisions rather than being stated by them:

- **Consumed values.** The values of an out-of-scope occurrence stay consumed in Permissive and
  Collector modes; they are not handed to positionals as they would be for a spelling declared
  nowhere (§4.5 Step 6.1, FUNC-PARSE-027 statement and AC11).
- **Resolution first.** An unknown sub-command word is reported before an out-of-scope option,
  because the scope check needs the resolved path.
- **Risk: shape conflicts.** The spelling-shape rule (§4.4) makes some trees that run today
  invalid, e.g. a root flag `-x` alongside a sub option `-x` with a value. Such trees were
  already mis-parsed today (flat table, first match wins), so failing loudly is safer. I have not
  audited `examples/` and `tests/` for such trees; the first full test run will surface any.
- **Risk: stale handle state.** Values and `Value_Source` persist across `Run` calls on the same
  handles (pre-existing). A reused handle could satisfy `Required` from an earlier run. The
  occurrence state is per run and not affected.
- **Risk: breadth.** 18 factory signatures, help renderers, IR goldens. Mitigate by validating on
  `standard`, one wide backend and `uxstring` (the ellipsis is a `String_Type` constant already).
- **Delimiter split (FUNC-PARSE-015).** Nothing to wire: no option can declare a runtime
  delimiter. The per-occurrence count of §4.5 is the hook for when one can.

## 9. Framework Survey

Paths are relative to `existing/frameworks/`. clap and picocli are detailed in ADR-0029
"Reference Behaviour". Summary:

- **clap 4.** It separates `num_args` (per occurrence) from `ArgAction`. `Set` errors on a repeat
  unless `args_override_self` / `overrides_with(self)` is set (`clap_builder/src/parser/
  parser.rs:1200-1208`). `Append` accumulates. A greedy `num_args` range is flagged by its own
  docs, which recommend "Append + single value" (`builder/arg.rs:1176-1190`), i.e. our
  `Repeatable` with `Exactly (1)`. `required(true)`: env satisfies it, a default does not. Env is
  never an occurrence (`parser.rs:1410-1415`, `1524-1527`). Global args count per level (we
  diverge on purpose).
- **picocli.** `arity` is per occurrence (`docs/index.adoc:2424`). A repeat throws
  `OverwrittenOptionException` unless `overwrittenOptionsAllowed`
  (`CommandLine.java:601-603`, `14350`). Collections accumulate. `required = true`. Defaults are
  not occurrences (`CommandLine.java:13747`).
- **cobra / pflag.** pflag is a dependency and is not vendored in `cobra/`. Scalar `Value.Set`
  overwrites (last wins, silently). Slice types (`StringSlice`/`StringArray`) replace the default
  on the first `Set` and then append, with comma splitting for slices. Required is enforced by
  cobra's `MarkFlagRequired` (annotation checked before `Run`). Counting uses `CountP`. This is
  the lenient model ADR-0029 rejects as a default.
- **click.** The parser actions (`click/src/click/parser.py:167-175`) are `store` (overwrite:
  last wins), `append` (`multiple=True`, `core.py:2138`) and `count`. `nargs` is a fixed
  per-occurrence count (`parser.py:77-94`). `required=True`: env (`envvar`) satisfies it,
  `default` pre-fills it. This is the same axis split as ours, with last-wins as the default.
- **optparse-applicative.** Composition by combinators: `option` matches once, and a second
  occurrence is left unmatched and reported as an invalid option
  (`src/Options/Applicative/Common.hs`). So in practice the default is strict. Repetition is
  explicit with `many` / `some` (`optparse_applicative_analysis.md:448`). Presence is expressed
  with `optional` rather than an arity. This matches our "strict by default, opt-in repeat,
  required independent of arity".

On binding by level (FUNC-PARSE-027): clap and picocli parse each sub-command with its own
matcher, so an option binds to the declaration of the level where it appears. clap
`global(true)` propagates a parent declaration down (`arg_matcher.rs:64-72`). Aclida reaches the
same lexical result with a flat parse plus level-scoped binding after resolution.

Takeaway: the strict frameworks (clap, picocli, optparse-applicative) all separate the two axes,
reject repeats by default, and make "required" a presence property independent of per-occurrence
count. Aclida follows them. It departs only in counting inherited occurrences on one handle
(ADR-0029 §3).
