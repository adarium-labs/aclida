# First-failure-general audit: the failure-text accessors and their length obligations

Scope: the human decisions of 2026-11-07 on first failure (`llr_1_cmd.22`, ADR-0042 amendment 2026-11-07) and the
reviews of `d175042`, `c51982c` and `acebdf9`. Branch `track3/first-failure-general`. The accessors `Append_Failure_Text`
(`aclida-cli-context.adb`) and `Get_Error_Message` (`aclida-cli-context.ads`) are in SPARK (SPARK_Mode On). Their
concatenations of `String_Type` are not provable as the code stands. This audit records the `precondition might fail`
findings that GNATprove reports for them. They are NEW to `prove_diff`, and the human decided "8 NEW audited" (not
suppressed, not hidden behind `SPARK_Mode => Off`). The proof baseline is not updated by this audit.

## The NEW findings

`prove_diff cli` reports 82 findings against 78 in the baseline: 4 NEW, all of them the precondition of `&` on
`String_Type` in the two accessors. The rest are unchanged.

| # | Line (col) | GNATprove message | Expression | Operand whose length is unknown |
|---|---|---|---|---|
| 1 | `aclida-cli-context.adb:400:65` | `precondition might fail` | `Ctx.State.Later_Error_Msg & Separator` (inside `Later_Error_Msg & Separator & Text`) | `Later_Error_Msg` (left) |
| 2 | `aclida-cli-context.adb:400:77` | `precondition might fail` | `(Later_Error_Msg & Separator) & Text` | the intermediate result (left), `Text` (right) |
| 3 | `aclida-cli-context.ads:329:33` | `precondition might fail` | `Ctx.State.Error_Msg & To_String_Type ("; ")` (in `Get_Error_Message`) | `Error_Msg` (left) |
| 4 | `aclida-cli-context.ads:329:57` | `precondition might fail` | `(Error_Msg & "; ") & Ctx.State.Later_Error_Msg` (in `Get_Error_Message`) | the intermediate result (left), `Later_Error_Msg` (right) |

Change against the previous audit (8 NEW, lines 391:27, 391:55, 391:78, 391:85 and 400:65, 400:77, and ads 317:33,
317:57): the four lines at `adb:391` were the separator-delimited substring test, which concatenated the whole
message. Review point 3 of `c51982c` replaces that test by a comparison with the first message and with the text
appended last, so those four concatenations are gone. The two `Get_Error_Message` lines moved from 317 to 329 because
the state record gained fields.

The obligation is the precondition of `Ada.Strings.Unbounded."&"` (GNAT's annotated `a-strunb.ads`):

    Pre => Length (Right) <= Natural'Last - Length (Left)

`Length` has no postcondition in GNAT's annotated unit, so GNATprove cannot bound the length of a `String_Type`
value. Every `&` on `String_Type` therefore carries this obligation.

## When the overflow is reachable

The bound is `Natural'Last` = 2 147 483 647 characters. The obligation fails when `Length (Left) + Length (Right)`
exceeds it. Nothing in the library caps a failure text, so the bound is reached by a finite input, not only by an
endless loop:

* A user callback that calls `Set_Error` three times with messages of about 1.1e9 characters each reaches it on the
  third call: the first message becomes `Error_Msg`, the second becomes `Later_Error_Msg`, and the third makes
  `Later_Error_Msg & "; " & Text` exceed the bound.
* The cost is memory, not time. The run keeps those strings in `Execution_State`, and the frame boundaries copy the
  state (`Before_State`, `Checkpoint_State`, `Raised_State`), so the memory needed is a multiple of the total message
  length. The code does not show that the host runs out of memory before the bound is reached. Whether it does depends
  on the host, and the code does not rule it out.
* Repeats do not count toward the bound: `Append_Failure_Text` skips a text that equals the first message or the text
  appended last (line 391 of `aclida-cli-context.adb`). This is an exact whole-text comparison, not a substring test.
  Alternating texts (`a`, `b`, `a`, ...) are each appended, so repeats do not bound the total either.

## What happens if the precondition fails at run time

The run-time library ignores the precondition. `a-strunb.ads` line 42 sets
`pragma Assertion_Policy (Pre => Ignore, Post => Ignore, Contract_Cases => Ignore, Ghost => Ignore)`, and that policy
applies to the build's run-time (`gnatprove_15.1.0 .../adainclude`). The overflow is caught in the body instead:
`Sum` (`a-strunb.adb` line 1649) is compiled with `Overflow_Check` unsuppressed and raises `Constraint_Error`.

So an overflow raises `Constraint_Error` inside the `&` call, at one of:

* `Append_Failure_Text`, `aclida-cli-context.adb:400` (the third and later texts).
* `Get_Error_Message`, `aclida-cli-context.ads:329` (each read of the message).

The write that raised is not applied: the assignment to `Later_Error_Msg` happens after the `&`. In `Set_Error` and
`Record_Failure`, `Error_Writes` is incremented before the append, so that count includes the failed write.

Where the exception goes depends on the caller:

* **A user callback calling `Set_Error`.** The call runs inside the callback's frame. The middleware boundary
  (`Run_Middleware`, `when Error : others`, `aclida-cli-middleware_chain-callbacks.adb` line 121) and the handler
  boundary (`Run_Handler`, line 84) catch it and record it as that callback's error. It does not escape `Execute_Command`.
  The hook boundary was not traced for this audit.
* **`Record_Raised_Outcome`** (`aclida-cli-execution.adb:289`) and the root command's `Fin_Context` call
  (`aclida-cli-commands-root_command.adb:8024`) run after the boundaries, outside any callback frame.
  `aclida-cli-execution.adb` has no exception handler, so a `Constraint_Error` there escapes `Execute_Command` to its
  caller. What each caller does with it was not traced for this audit.
* **`Get_Error_Message`** is called by the result readers (hooks, root command diagnostics). An overflow there escapes
  to that reader's caller.

In every case the exception is a run-time error, which is the AoRTE gap that this audit records. It is not a silent
wrong result.

## Planned fix (follow-up, sibling repo and this library)

1. **anystrings length postconditions** (sibling repo that provides `String_Types`): `"&"` (all overloads) gets
   `Post => Length ("&"'Result) = Length (Left) + Length (Right)`, and `Slice` gets
   `Post => Length (Slice'Result) = High - Low + 1`. With these, the prover knows the length of each concatenation.
2. **A bound in this library, once provable:** a named constant `MAX_ERROR_MESSAGE_LENGTH`, with truncation to the
   bound plus a marker when a text is appended. The bound is then an invariant of `Later_Error_Msg` and `Error_Msg`,
   so the preconditions at lines 400 and 329 are discharged from it. Then no run-time `Constraint_Error` is possible
   from these two `&` calls.

Until (1) and (2) land, these four obligations stay open and are reported as NEW by `prove_diff`. No pragma `Assume`,
`Annotate`, or suppressed check is used, and the human acceptance ("8 NEW audited") stands.

## Behaviour pinned by this change

* `Test_Post_Hook_Clear_Error_Keeps_First_Failure` and `Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure`:
  a recorded failure is not erased by `Clear_Error` from a hook or from a middleware after its `Next`.
* `Test_Middleware_Error_And_Exit_After_Successful_Next_Keeps_Exit`: when `Next` succeeds with no failure below it, the
  frame's own error and exit code 4 are not frozen (`Frozen_Below` is set only when a write happened during `Next`).
* `Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once`, `Test_Rejection_With_Own_Text_After_Failure_Appends_Once`:
  a rejection reports its own text, or the default text of its point, once, after the recorded failure.
* `Test_Later_Text_Equal_To_A_Part_Is_Appended`: a later text equal to a part of an earlier one is still reported.

## Known limitations

* **Outer error, then handler exit code 4 (accepted, human decision 2026-11-07).** A middleware records an error before
  its `Next`; the handler then sets exit code 4. The handler's code overwrites the recorded failure's code (1). The
  message stays the outer one. This is a known limitation, to be fixed by the E-pull migration. It is pinned by
  `Test_Outer_Error_Then_Handler_Exit_Four_Overwrites_Code`, which expects today's behaviour (exit 4) and is not a target.
* **Handler raise after an outer error (fixed 2026-11-08, human decision).** The phase transition into the handler
  erased the outer middleware's recorded failure, so a handler raise after `Next` ended as a success with exit 1. Fixed
  in `Aclida.CLI.Context.Set_Phase` (a recorded failure keeps the error phase); pinned by
  `Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure` and
  `Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure`. This limitation is removed.
* **Non-adjacent repeated failure texts may be appended twice.** `Append_Failure_Text` skips a text only when it equals the
  first message or the text appended last. A text that repeats after a different text is appended again: texts `b`,
  `c`, `b` (with `b` not the first message) report `b; c; b`. No test pins this in the current commit.

## Gate for this commit

See the commit message and the final report. The baseline is not updated: the proof baseline update is the human's,
after this review.
