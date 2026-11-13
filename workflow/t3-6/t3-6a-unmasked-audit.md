# T3-6a: unmasked proof findings (audit)

- Date: 2026-11-13. Branch: `track3/t3-6a-parse-i18n` (rebased on main 53163683).
- Scope: the 97 NEW findings of `tools/prove_diff.sh cli` after the legality errors in parser.adb and lexer.adb are gone.
- Numbers: 155 findings now (14 errors, 141 unproved checks), 75 in the baseline, **FIXED 17** (11 from this branch, 6 from main's help-renderer fix), **NEW 97**.
- Of the 97 NEW: **90 pre-existing** (code unchanged on main, never analysed) and **7 introduced by this branch** (the message functions moved from SPARK_Mode Off to SPARK on; their caller-data concatenations are now checked). The 7 are marked BRANCH below. The earlier estimate of 96 pre-existing was wrong by these 7.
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
| `aclida-cli-parsing-parser.adb` | precondition | 28 | medium 28 | 22 | 6 |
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
| `aclida-cli-parsing.ads` | precondition | 1 | medium 1 | 0 | 1 |
| `spark-containers-parameter_checks.ads` | postcondition | 3 | medium 3 | 3 | 0 |
| **Total** | | **97** | | **90** | **7** |

## Per-family detail

### initialisation

Parse_Result and Tokenize_Result are variant records whose Error part is a Parse_Diagnostic with no default for Kind. A function that returns the Success variant without assigning Error makes GNATprove require full initialisation of the object. On those paths Error is inactive and never read: callers test Is_Error first. Real wart, not a run-time defect of the framework: Error_Of on a success result returns an uninitialised Kind (an erroneous read if a caller ignores Is_Error). Fix candidates for T3-6a2: a default for Parse_Diagnostic.Kind, or Relaxed_Initialization on the variant.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 443, 571, 578, 614, 636, 656 | 9 | `return Result;` | main: lines outside every changed hunk |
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
| `aclida-cli-parsing-parser.adb` | 184, 198, 307, 337, 440, 630 | 10 | `Next_Idx : constant Tok.Token_Index := Index + 1;` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 142, 157, 158, 237, 240, 279 | 8 | `Pos := Pos + 1;` | main: lines outside every changed hunk |
| `aclida-cli-parsing-parser.ads` | 394 | 1 | `is (Index + 1);` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.ads` | 246 | 1 | `Post => Tok.Length (Result_Tokens) in Tok.Length (Result_Tokens)'Old .. Tok.Length (Result_Tokens)'Old + 2;` | main: lines outside every changed hunk |

### precondition

Callers do not establish the precondition of a SPARK subprogram: lower bounds on Tok.First_Index, Context fields, and String_Type concatenation bounds (anystrings: Length (Right) <= Natural'Last - Length (Left)). The concatenation ones have no bound on caller data in the framework. Those marked BRANCH are new in this branch: the message functions moved from SPARK_Mode Off to SPARK on, so their concatenations are now proved.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 38, 38, 43, 43, 46, 46 | 28 | `is (To_String_Type ("the option '") & Option_Name & To_String_Type ("' has no value"));` | mixed: see lines |
| `aclida-cli-parsing-lexer.adb` | 85, 86, 103, 281, 491 | 5 | `& Decimal_Image (Tok.Max_Tokens)` | main: lines outside every changed hunk |
| `aclida-cli-parsing.ads` | 71 | 1 | `is ((if Is_Long then To_String_Type ("--") else To_String_Type ("-")) & Token_Value);` | BRANCH: text new on this branch |

### loop-invariant

Loops without a loop invariant that would carry the precondition inside the loop body. Code is unchanged; the SPARK_Mode Off era never reached these checks.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 505, 508 | 2 | `elsif Def.Level > Option_Vectors.Element (Options, Best).Level then` | main: lines outside every changed hunk |
| `aclida-cli-parsing-lexer.adb` | 205, 208, 211, 214, 226, 234 | 7 | `Result := Result & LF_CT;` | main: lines outside every changed hunk |

### termination

Implicit Always_Terminates aspect on subprograms with loops that have no loop variant. The loops advance an index that is bounded by the input length; the variant is missing, not the termination.

| File | Lines (first 6) | Count | Sample code (first line) | Evidence |
|---|---|---:|---|---|
| `aclida-cli-parsing-parser.adb` | 54, 422, 562, 688 | 4 | `while First <= Raw'Last and then Raw (First) = ' ' loop` | main: lines outside every changed hunk |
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
| `aclida-cli-parsing-parser.adb` | 443 | `return Result;` | flow artefact: the loop-exit path returns Result with Status = Parse_Success; Error is inactive and never read on that path. |
| `aclida-cli-parsing-parser.adb` | 571 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 578 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 614 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 636 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 656 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 694 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 762 | `if not Room_For_Node then` | flow artefact: the check fires on the whole-object read of Result inside the nested expression function Room_For_Node, which reads only Result.Tree (assigned on line 558); the inactive Error variant is never read. |
| `aclida-cli-parsing-parser.adb` | 862 | `return Result;` | flow artefact: same as line 443 for Parse_With_Options. |
| `aclida-cli-parsing-parser.ads` | 394 | `is (Index + 1);` | real contract gap, not reachable at run time: Advance has no precondition, and Index + 1 overflows only at Integer'Last; the token vector cannot hold more than its capacity (Max_Tokens by default), but Advance does not state that bound, so GNATprove cannot discharge it. |
| `aclida-cli-parsing-lexer.adb` | 520 | `return Result;` | flow artefact: the empty-input path returns Status_Success with Tokens set; Error is inactive. |
| `aclida-cli-parsing-lexer.adb` | 546 | `return Result;` | flow artefact: the normal return path is Status_Success; Error is inactive. |

Summary: the 11 `initialisation` highs are flow artefacts of the inactive Error variant (the one real wart is the API read of Error_Of on a success result, see that family). The 1 `overflow` high is a real contract gap that the token-capacity bound makes unreachable at run time.

## Not closed on this branch: the 7 BRANCH findings

The `&` of anystrings has `Pre => Length (Right) <= Natural'Last - Length (Left)`. Every message and Dashed concatenation of caller data (Option_Name, Token_Value) therefore needs a bound on caller text that the framework does not have. The bound is a design decision (for example a maximum argv element length enforced by the lexer), not a local contract. The finding in `aclida-cli-parsing.ads:71` (Dashed) is one of these 7; it was not closed in this lot, as agreed in the human decision. No pragma Assume was used.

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
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Best in a loop invariant]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Best in a loop invariant]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context and Tokens]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: precondition of subprogram at aclida-cli-parsing-parser.ads:N should mention Context and Tokens]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: subprogram at aclida-cli-parsing-parser.ads:N should mention Opt in a precondition]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: subprogram at line N should mention Option_Name in a precondition]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: subprogram at line N should mention Option_Name in a precondition]
  + cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: subprogram at line N should mention Token_Value in a precondition]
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
  + cli|aclida-cli-parsing.ads|check|medium|precondition might fail [possible fix: subprogram at line N should mention Token_Value in a precondition]
  + cli|spark-containers-parameter_checks.ads|check|medium|postcondition might fail, in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-parsing-parser.ads:N [possible fix: you should consider adding a postcondition to function Options_Equal or turning it into an expression function]
  + cli|spark-containers-parameter_checks.ads|check|medium|postcondition might fail, in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-parsing-parser.ads:N [possible fix: you should consider adding a postcondition to function Options_Equal or turning it into an expression function]
  + cli|spark-containers-parameter_checks.ads|check|medium|postcondition might fail, in instantiation at spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-parsing-parser.ads:N [possible fix: you should consider adding a postcondition to function Options_Equal or turning it into an expression function]
```

