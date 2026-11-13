# T3-6a: unmasked proof findings (audit)

- Date: 2026-11-13. Branch: `track3/t3-6a-parse-i18n` (rebased on main 53163683).
- Update, same day (human decision): the 7 findings this branch had introduced are closed by bounding the quoted token at 4 096 characters (`llr_8_parse.55`, `Parsing.Bounded_Token`, `Parsing.Dashed`). The remaining findings are the 90 pre-existing ones listed here.
- Scope: the NEW findings of `tools/prove_diff.sh cli` on the branch after the legality errors in parser.adb and lexer.adb are gone.
- Numbers: 148 findings now (14 errors, 134 unproved checks), 75 in the baseline, **FIXED 17** (11 from this branch, 6 from main's help-renderer fix), **NEW 90**. All 90 are on lines outside every changed hunk of the branch (`BRANCH` column: 0).
- Of the 90 NEW: all pre-existing (code unchanged on main, never analysed before the legality errors were fixed).
- Baseline: not updated (human decision: accepted as debt after merge, see T3-6a2).

## Method and evidence

1. **Pre-existing test.** Each NEW finding is matched to its gnatprove line (`file:line:col`). A finding is `main` when its line lies outside every hunk of `git diff -U0 main -- <file>`: the code text there is byte-identical on main. A finding is `BRANCH` when its line lies in a hunk.
2. **Never analysed on main.** `tools/proof_baseline/cli.txt` holds 0 `check` entries for `aclida-cli-parsing-parser.adb`, `aclida-cli-parsing-lexer.adb`, `aclida-cli-parsing-parser.ads`, `aclida-cli-parsing-lexer.ads` and `aclida-cli-parsing.ads`. On main the only entries for these units are the 11 legality errors, which made gnatprove stop before the checks. `spark-containers-parameter_checks.ads` has 6 baseline checks; its 3 NEW postconditions come from an instance at `aclida-cli-parsing-parser.ads:310`, a line unchanged on main.
3. **Family** is read from the message text: flow-OUT (`OUT parameter`), initialisation (`not initialized`), overflow, Always_Terminates (termination), postcondition, loop-invariant (`loop invariant` / `loop at line` in the fix hint), precondition (other).

## Summary by file and family

| File | Family | Count | Severity | main | BRANCH |
|---|---|---:|---|---:|---:|
| `aclida-cli-parsing-parser.adb` | initialisation | 9 | high 9 | 9 | 0 |
| `aclida-cli-parsing-parser.adb` | overflow | 10 | medium 10 | 10 | 0 |
| `aclida-cli-parsing-parser.adb` | precondition | 22 | medium 22 | 22 | 0 |
| `aclida-cli-parsing-parser.adb` | loop-invariant | 2 | medium 2 | 2 | 0 |
| `aclida-cli-parsing-parser.adb` | termination | 4 | medium 4 | 4 | 0 |
| `aclida-cli-parsing-lexer.adb` | initialisation | 2 | high 2 | 2 | 0 |
| `aclida-cli-parsing-lexer.adb` | overflow | 8 | medium 8 | 8 | 0 |
| `aclida-cli-parsing-lexer.adb` | precondition | 5 | medium 5 | 5 | 0 |
| `aclida-cli-parsing-lexer.adb` | loop-invariant | 7 | medium 7 | 7 | 0 |
| `aclida-cli-parsing-lexer.adb` | termination | 5 | medium 5 | 5 | 0 |
| `aclida-cli-parsing-parser.ads` | flow-OUT | 8 | medium 1, low 7 | 8 | 0 |
| `aclida-cli-parsing-parser.ads` | overflow | 1 | high 1 | 1 | 0 |
| `aclida-cli-parsing-lexer.ads` | overflow | 1 | medium 1 | 1 | 0 |
| `aclida-cli-parsing-lexer.ads` | postcondition | 3 | medium 3 | 3 | 0 |
| `spark-containers-parameter_checks.ads` | postcondition | 3 | medium 3 | 3 | 0 |
| **Total** | | **90** | | **90** | **0** |

## Per-family detail

### initialisation

What GNATprove reports. Two shapes, both with severity `high` and kind `check`, all on the success return path or on a read of the whole result object:

- `return Result;` at the end of `Parse` (parser.adb:443) and `Parse_With_Options` (parser.adb:862), and at the early returns of `Tokenize` (lexer.adb:520, 546): `"Result.Error.Kind" is not initialized`.
- `if not Room_For_Node then` (parser.adb:571, 578, 614, 636, 656, 694, 762): the same message at the call of the nested expression function `Room_For_Node`, which reads `Result.Tree` only.

Why these are flow artefacts, not run-time defects, for (a) the success return paths:

- `Result` is a discriminated variant record (`Parse_Result (Status : Parse_Status := Parse_Success)`, `Tokenize_Result (Status := Status_Success)`). A declared `Result` gets the default discriminant, and on every path that reaches the success return it is `Parse_Success` (`Status_Success`). Its `Error` component (the `Parse_Error` variant) is then inactive. Ada never reads an inactive variant component on those paths: the return copies the discriminant and the `Tree` (`Result.Tree := AST.Empty_Tree` at parser.adb:417 and 558; `Result.Tokens := ...` in `Tokenize`).
- GNATprove's initialisation analysis of a variant record does not use the active variant at a return or at a whole-object read: it asks for every component to be initialised on the path, so the never-assigned `Error` is reported. The source of the uninitialised value is the `Error` local of `Parse` (parser.adb:415) and of `Parse_With_Options`, which `Process_Token` only sets on failure (its `Error` is an OUT parameter, see the flow-OUT family). The failure paths that were read for this note assign the full aggregate `Error => (Kind, Message, Token, Is_Long, Loc, Position)` (the three option-diagnostic aggregates in `Process_Token`, and the one in `Fail_Overflow`, parser.adb:545), so the value copied on the error path is initialised; the rest of `Process_Token` was not re-read for this note.
- The read at `Room_For_Node` is the same imprecision: the nested function's global is the whole object `Result`, not `Result.Tree`, so the call site is checked against the whole record.

The `Error_Of` caller obligation, (b), is not a finding here. `Error_Of` is declared with `Pre => Is_Error (Result)` (parser.ads:129-130, lexer.ads:85-86). Calling it on a success result violates that precondition: with run-time checks on (`-gnata`) the call raises `Assertion_Error`; with checks off, the inactive variant is selected and the discriminant check fails. In neither case does it return a garbage `Kind`. No `Error_Of` precondition appears among the NEW findings (`Is_Error` occurs 0 times), so the proof of the units discharges the calls inside them, and the callers in `Root_Command` are outside this proof.

Real or artefact, decided: the 11 `initialisation` highs are flow-analysis artefacts of the inactive `Error` variant. None of them is a run-time defect of the framework's own code paths. The open item is not a defect: a success result still carries an uninitialised `Kind` in its inactive part, which is harmless because no reader selects that variant. A cleaner type (a default for `Parse_Diagnostic.Kind`, or `Relaxed_Initialization` on the variant) would remove the findings and is planned for T3-6a2.

Location versus cause. "Outside the changed hunks" (the Method section) shows that the code at these lines is byte-identical on main. It does not by itself explain why no finding was recorded on main. The second piece of evidence is the baseline: `tools/proof_baseline/cli.txt` has 11 entries for the parser and lexer bodies (lines 61 to 71), all of them `error` (the legality errors that made gnatprove stop before the checks), and no `check` entry for `aclida-cli-parsing-parser.adb`, `aclida-cli-parsing-lexer.adb`, `aclida-cli-parsing-parser.ads`, `aclida-cli-parsing-lexer.ads` or `aclida-cli-parsing.ads`. So these lines were never analysed on main; the findings appear now because the legality errors are fixed, not because the code changed.

Family table (initialisation):


| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 449, 577, 584, 620, 642, 662 | 9 | `return Result;` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 520, 546 | 2 | `return Result;` | main: lines outside every changed hunk |

### flow-OUT

Process_Token has Error as an OUT parameter, but Error is meaningful only when Success = False. GNATprove requires every OUT component to be set on every return path. The contract, not the body, is the gap: annotate Error with Relaxed_Initialization, or make it IN OUT with a precondition. Not a run-time defect.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.ads` | 379, 379, 379, 379, 379, 379 | 8 | `Error   : out Parse_Diagnostic)` | main: lines outside every changed hunk |

### overflow

Natural/Integer arithmetic on positions bounded only by a String_Type length, which has no bound (the concatenation Pre has the same root, see the precondition family). Index + 1 in Advance is the high one; see the verdict table.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 190, 204, 313, 343, 446, 636 | 10 | `Next_Idx : constant Tok.Token_Index := Index + 1;` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 142, 157, 158, 237, 240, 279 | 8 | `Pos := Pos + 1;` | main: lines outside every changed hunk |
| `aclida-cli-parsing-parser.ads` | 394 | 1 | `is (Index + 1);` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.ads` | 246 | 1 | `Post => Tok.Length (Result_Tokens) in Tok.Length (Result_Tokens)'Old .. Tok.Length (Result_Tokens)'Old + 2;` | main: lines outside every changed hunk |

### precondition

Callers do not establish the precondition of a SPARK subprogram: lower bounds on Tok.First_Index, Context fields, and String_Type concatenation bounds (anystrings: Length (Right) <= Natural'Last - Length (Left)). The concatenation ones on caller data needed a bound, now given by llr_8_parse.55 where they were introduced. The seven concatenations this branch had introduced (message functions and Dashed) are closed by the bound of llr_8_parse.55.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 69, 70, 75, 76, 223, 295 | 22 | `& Decimal_Image (AST.Max_Nodes)` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 85, 86, 103, 281, 491 | 5 | `& Decimal_Image (Tok.Max_Tokens)` | main: lines outside every changed hunk |

### loop-invariant

Loops without a loop invariant that would carry the precondition inside the loop body. Code is unchanged; the SPARK_Mode Off era never reached these checks.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 511, 514 | 2 | `elsif Def.Level > Option_Vectors.Element (Options, Best).Level then` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 205, 208, 211, 214, 226, 234 | 7 | `Result := Result & LF_CT;` | main: lines outside every changed hunk |

### termination

Implicit Always_Terminates aspect on subprograms with loops that have no loop variant. The loops advance an index that is bounded by the input length; the variant is missing, not the termination.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 60, 428, 568, 694 | 4 | `while First <= Raw'Last and then Raw (First) = ' ' loop` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 76, 130, 156, 525, 526 | 5 | `while First <= Raw'Last and then Raw (First) = ' ' loop` | main: lines outside every changed hunk |

### postcondition

Postconditions of Tokenize_Args_Leveled / Tokenize_Args_With_Options (lexer.ads) need loop invariants in the body. The spark-containers ones come from the Options_Equal equality passed to Formal_Vectors (instance at parser.ads:310): Options_Equal has no postcondition stating it is an equivalence relation.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-lexer.ads` | 237, 246, 259 | 3 | `with Post => (if Success then Tok.Length (Result_Tokens) >= Tok.Length (Result_Tokens'Old));` | main: lines outside every changed hunk |
| `spark-containers-parameter_checks.ads` | 32, 37, 42 | 3 | `(generic instance of the SPARK containers library; instantiated at parser.ads:310)` | main: lines outside every changed hunk |

## High findings: real defect or flow artefact

| File | Line | Code | Verdict and reasoning |
|---|---:|---|---|
| `aclida-cli-parsing-lexer.adb` | 520 | `return Result;` | flow artefact: the empty-input path returns Status_Success with Tokens set; Error is inactive. |
| `aclida-cli-parsing-lexer.adb` | 546 | `return Result;` | flow artefact: the normal return path is Status_Success; Error is inactive. |
| `aclida-cli-parsing-parser.adb` | 449 | `return Result;` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 577 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 584 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 620 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 642 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 662 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 700 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 768 | `if not Room_For_Node then` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 868 | `return Result;` | flow artefact (see the initialisation section): the check is on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.ads` | 394 | `is (Index + 1);` | real contract gap, not reachable at run time: Advance has no precondition, and Index + 1 overflows only at Integer'Last; the token vector cannot hold more than its capacity (Max_Tokens by default), but Advance does not state that bound, so GNATprove cannot discharge it. |

Summary: the 11 `initialisation` highs are flow-analysis artefacts of the inactive Error variant; none is a run-time defect. The 1 `overflow` high is a real contract gap that the token-capacity bound makes unreachable at run time.

## Closed on this branch: the 7 findings introduced by the branch

The `&` of anystrings has `Pre => Length (Right) <= Natural'Last - Length (Left)`. The seven concatenations of caller text this branch had introduced (the three message functions in parser.adb and Dashed in parsing.ads) had no bound on that text. They are closed by the FIXED-9 pattern (llr_8_parse.55, human decision 2026-11-13):

- `Parsing.Bounded_Token` cuts the quoted token to `MAX_DIAGNOSTIC_TOKEN_LENGTH` (4 096) characters, the prefix plus the marker `" [truncated]"`, with a Post that proves the length and the unchanged case.
- `Parsing.Dashed` (Post: at most 4 098 characters) and the message builders (Pre: at most 4 098 characters) are proved from it. No pragma Assume.
- `Parse_Diagnostic.Token` keeps the full token; only the quoted text is bounded.

Pins: eight tests in `aclida_cli_parsing_parser_tests.adb` (`--@covers llr_8_parse.55`): token of exactly the bound quoted whole, token one character longer cut to the bound, for a missing value, an unexpected value and an unknown option, plus the translated text through `Localized_Message` with the identity translator.

## Appendix: NEW lines copied from `tools/prove_diff.sh cli`

```
  + cli|aclida-cli-parsing-lexer.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-lexer.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-lexer.adb|check|medium|implicit aspect Always_Terminates on "Decimal_Image" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|implicit aspect Always_Terminates on "Looks_Like_Negative_Number" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|implicit aspect Always_Terminates on "Skip_Whitespace" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|implicit aspect Always_Terminates on "Tokenize" could be incorrect, call to "Extract_Word" might be nonterminating [possible fix: annotate "Extract_Word" with aspect Always_Terminates]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|implicit aspect Always_Terminates on "Tokenize" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Input_Len + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: use pragma Overflow_Mode or switch -gnato13 or unit SPARK.Big_Integers]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Input_Len + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: use pragma Overflow_Mode or switch -gnato13 or unit SPARK.Big_Integers]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Name_Start + Eq_Pos [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 (e.g. when Pos = Positive'Last) [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 (e.g. when Pos = Positive'Last) [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: subprogram at line N should mention Tokens in a precondition]
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail, cannot prove High <= Length (Source)
  + cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail, cannot prove Starts_With (Arg, To_String_Type (")) [possible fix: subprogram at aclida-cli-parsing-lexer.ads:N should mention Arg in a precondition]
  + cli|aclida-cli-parsing-lexer.ads|check|medium|overflow check might fail, cannot prove upper bound for Tok.Length (Result_Tokens)'Old + 2 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: use pragma Overflow_Mode or switch -gnato13 or unit SPARK.Big_Integers]
  + cli|aclida-cli-parsing-lexer.ads|check|medium|postcondition might fail
  + cli|aclida-cli-parsing-lexer.ads|check|medium|postcondition might fail [possible fix: call at aclida-cli-parsing-lexer.adb:N should mention Tokens (for argument Result_Tokens) in a postcondition]
  + cli|aclida-cli-parsing-lexer.ads|check|medium|postcondition might fail, cannot prove Tok.Length (Result_Tokens) >= Tok.Length (Result_Tokens'Old)
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  + cli|aclida-cli-parsing-parser.adb|check|medium|implicit aspect Always_Terminates on "Decimal_Image" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-parser.adb|check|medium|implicit aspect Always_Terminates on "Parse" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-parser.adb|check|medium|implicit aspect Always_Terminates on "Parse_With_Options" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-parser.adb|check|medium|implicit aspect Always_Terminates on "Parse_With_Options" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Context.Current_Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1 (e.g. when Index = Token_Index'Last and Next_Idx = 0) [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: add precondition (Index <= Integer'Last - 1) to subprogram at aclida-cli-parsing-parser.ads:N]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: add precondition (Index <= Integer'Last - 1) to subprogram at aclida-cli-parsing-parser.ads:N]
  + cli|aclida-cli-parsing-parser.adb|check|medium|overflow check might fail, cannot prove upper bound for Taken + Ari.Delimited_Field_Count (Lookahead.Value, Opt_Def.Delimiters) [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: you should consider adding a postcondition to function Delimited_Field_Count or turning it into an expression function in its unit spec]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Best in a loop invariant]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Best in a loop invariant]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context and Tokens]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context and Tokens]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: subprogram at aclida-cli-parsing-parser.ads:N should mention Opt in a precondition]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens)
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens)
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens)
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens)
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens)
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens)
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens) [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context and Tokens]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail, cannot prove Index >= Tok.First_Index (Tokens) [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context and Tokens]
  + cli|aclida-cli-parsing-parser.ads|check|high|overflow check might fail, cannot prove upper bound for Index + 1 (e.g. when Index = Token_Index'Last) [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: add precondition (Index <= Integer'Last - 1) to subprogram at line N]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Is_Long" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Is_Long" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Loc.Arg" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Loc.Arg" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Loc.First" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Loc.First" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Loc.Last" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Loc.Last" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Message" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Message" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Position" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Position" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|low|"Error.Token" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Token" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|aclida-cli-parsing-parser.ads|check|medium|"Error.Kind" might not be initialized in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Kind" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  + cli|spark-containers-parameter_checks.ads|check|medium|postcondition might fail, in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-parsing-parser.ads:N [possible fix: you should consider adding a postcondition to function Options_Equal or turning it into an expression function]
  + cli|spark-containers-parameter_checks.ads|check|medium|postcondition might fail, in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-parsing-parser.ads:N [possible fix: you should consider adding a postcondition to function Options_Equal or turning it into an expression function]
  + cli|spark-containers-parameter_checks.ads|check|medium|postcondition might fail, in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-parsing-parser.ads:N [possible fix: you should consider adding a postcondition to function Options_Equal or turning it into an expression function]
```
