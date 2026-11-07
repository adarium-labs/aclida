# First-failure-general audit: the failure-text accessors and their length obligations

Scope: the human decisions of 2026-11-07 on first failure (`llr_1_cmd.22`, ADR-0042 amendment 2026-11-07) and the
reviews of `d175042` and `c51982c`. Branch `track3/first-failure-general`. The accessors `Append_Failure_Text`
(`aclida-cli-context.adb`) and `Get_Error_Message` (`aclida-cli-context.ads`) are in SPARK (SPARK_Mode On), with the
behaviour of `c51982c`. Their concatenations of `String_Type` are not provable as the code stands. This audit records
the `precondition might fail` findings that GNATprove reports for them. They are NEW to `prove_diff`, and the human
decided "8 NEW audited" (not suppressed, not hidden behind `SPARK_Mode => Off`). The proof baseline is not updated by
this audit.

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
the state record gained fields. The two `Append_Failure_Text` lines are at 400.

The proof obligation is the precondition of `Ada.Strings.Unbounded."&"` (GNAT's SPARK-annotated `a-strunb.ads`):

    Pre => Length (Right) <= Natural'Last - Length (Left)

`Length` has no postcondition in GNAT's annotated unit, so GNATprove cannot bound the length of a `String_Type`
value. Every `&` on `String_Type` therefore carries this obligation.

## Why each one holds in practice (not by proof)

* **The operands are failure texts.** `Error_Msg` (the first failure's message) and `Later_Error_Msg` (the later
  texts, joined) are built only from diagnostic texts: the messages of `Set_Error` calls (handler and middleware
  error texts, hook rejection texts, the default rejection text of a point, provider and dump failure texts). `Text`
  is one such message. No operand is read from input data in bulk.
* **Overflow needs more than `Natural'Last` characters.** `Natural'Last` is 2 147 483 647. The obligation fails only
  when the sum of the operand lengths exceeds that count, so one run's recorded failure text would have to exceed
  about 2 GiB.
* **Repeats are skipped, not counted.** `Append_Failure_Text` skips a text that equals the first message or the text
  appended last (line 391 of `aclida-cli-context.adb`). This is an exact whole-text comparison, not a substring test.
  It does not bound the total: alternating texts (`a`, `b`, `a`, ...) are each appended. Reaching 2 GiB therefore
  needs about 2 GiB of appended text in one run, which takes a very large number of `Set_Error` calls.
* **A failure at this size is not a memory error.** If the precondition did fail, the library's check raises an
  exception in the `&` (`Assertion_Error` in these builds, which use `-gnata`). The exception leaves the `Set_Error`
  call and reaches the enclosing callback frame, which the chain catches as a callback error (ADR-0042 § 3). It is
  not an uncontrolled crash, but it is a run-time error, so this is the AoRTE gap the audit records.

## Reachability

* `Append_Failure_Text` is called from `Set_Error`, `Record_Failure`, and the hook dispatch (`Rejection_Text`, for a
  rejection after a recorded failure). Those are called by the framework (handler, hook, predicate and provider
  failure paths) and by user callbacks through `Set_Error`.
* `Get_Error_Message` is called by the execution results, the hooks, and the root command's diagnostics.
* A user callback that calls `Set_Error` in a loop that never ends is the only way to reach the overflow. The process
  would exhaust its memory well before 2 GiB of text in practice. This is reachable in theory and not in any normal use.

## Planned fix (follow-up, sibling repo)

Length postconditions in anystrings, the sibling repo that provides `String_Types`:

1. `Length` of a concatenation: `"&"` (all overloads) gets `Post => Length ("&"'Result) = Length (Left) + Length (Right)`,
   so the length of a result is known to the prover.
2. `Slice` gets `Post => Length (Slice'Result) = High - Low + 1`.
3. A bound on the run's failure text, owned by this repo (see the cap decision), which lets the prover discharge the
   precondition from a state invariant instead of from the overflow argument above.

Until (1) and (3) land, these four obligations stay open and are reported as NEW by `prove_diff`. No pragma `Assume`,
`Annotate`, or suppressed check is used.

## Behaviour pinned by this change

* `Test_Post_Hook_Clear_Error_Keeps_First_Failure` and `Test_Middleware_Clear_Error_After_Next_Keeps_First_Failure`:
  a recorded failure is not erased by `Clear_Error` from a hook or from a middleware after its `Next`.
* `Test_Rejection_Without_Own_Text_After_Failure_Appends_Default_Once`, `Test_Rejection_With_Own_Text_After_Failure_Appends_Once`:
  a rejection reports its own text, or the default text of its point, once, after the recorded failure.
* `Test_Later_Text_Equal_To_A_Part_Is_Appended`: a later text equal to a part of an earlier one is still reported.

## Gate for this commit

See the commit message and the final report. The baseline is not updated: the proof baseline update is the human's,
after this review.
