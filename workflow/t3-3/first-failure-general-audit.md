# First-failure-general audit: the failure-text accessors and their length obligations

Scope: the human decisions of 2026-11-07 on first failure (`llr_1_cmd.22`, ADR-0042 amendment 2026-11-07) and the
review of `d175042`. Branch `track3/first-failure-general`. The accessors `Append_Failure_Text`
(`aclida-cli-context.adb`) and `Get_Error_Message` (`aclida-cli-context.ads`) are back in SPARK (SPARK_Mode On).
Their concatenations are not provable as the code stands. This audit records the eight `precondition might fail`
findings that GNATprove reports for them, decided by the human as "8 NEW audited" (not suppressed, not hidden behind
`SPARK_Mode => Off`). The proof baseline is not updated by this audit.

## The eight findings

`prove_diff cli` reports 86 findings against 78 in the baseline: the 8 below are NEW, all others unchanged.

| # | Line (col) | GNATprove message | Expression | Operand whose length is unknown |
|---|---|---|---|---|
| 1 | `aclida-cli-context.adb:391:27` | `precondition might fail` | `Separator & Ctx.State.Later_Error_Msg` | `Later_Error_Msg` (left of `&`: `Separator`, a constant of length 2) |
| 2 | `aclida-cli-context.adb:391:55` | `precondition might fail` | `(Separator & Later) & Separator` | the intermediate result (left) |
| 3 | `aclida-cli-context.adb:391:78` | `precondition might fail` | `Separator & Text` | `Text` (right) |
| 4 | `aclida-cli-context.adb:391:85` | `precondition might fail` | `(Separator & Text) & Separator` | the intermediate result (left) |
| 5 | `aclida-cli-context.adb:400:65` | `precondition might fail` | `Ctx.State.Later_Error_Msg & Separator` | `Later_Error_Msg` (left) |
| 6 | `aclida-cli-context.adb:400:77` | `precondition might fail` | `(Later & Separator) & Text` | the intermediate result (left), `Text` (right) |
| 7 | `aclida-cli-context.ads:317:33` | `precondition might fail` | `Ctx.State.Error_Msg & To_String_Type ("; ")` | `Error_Msg` (left) |
| 8 | `aclida-cli-context.ads:317:57` | `precondition might fail` | `(Error_Msg & "; ") & Ctx.State.Later_Error_Msg` | the intermediate result (left), `Later_Error_Msg` (right) |

The proof obligation is the precondition of `Ada.Strings.Unbounded."&"` (GNAT's SPARK-annotated `a-strunb.ads`):

    Pre => Length (Right) <= Natural'Last - Length (Left)

`Length` has no postcondition in GNAT's annotated unit, so GNATprove cannot bound the length of a `String_Type`
value. Every `&` on `String_Type` therefore carries this obligation.

## Why each one holds in practice (not by proof)

* **The operands are failure texts.** `Error_Msg` (the first failure's message) and `Later_Error_Msg` (the later
  texts, joined) are built only from diagnostic texts: the messages of `Set_Error` calls (handler and middleware
  error texts, hook rejection texts, provider and dump failure texts). `Text` is one such message. No operand is
  read from input data in bulk.
* **Overflow needs more than `Natural'Last` characters.** `Natural'Last` is 2 147 483 647. The obligation fails only
  when the sum of the operand lengths exceeds that count, so one run's recorded failure text would have to exceed
  about 2 GiB.
* **Each text is recorded once.** `Append_Failure_Text` adds a text only when no whole text equal to it is already
  reported (the separator-delimited search on lines 391-393). A text repeated by a callback is not added again.
  Reaching 2 GiB therefore needs at least that many distinct failure texts in one run.
* **A failure at this size is not a memory error.** If the precondition did fail, the library's check raises an
  exception in the `&` (`Assertion_Error` in these builds, which use `-gnata`). The exception leaves the `Set_Error`
  call and reaches the enclosing callback frame, which the chain catches as a callback error (ADR-0042 § 3). It is
  not an uncontrolled crash, but it is a run-time error, so this is the AoRTE gap the audit records.

## Reachability

* `Append_Failure_Text` is called from `Set_Error` and `Record_Failure`. Both are called by the framework (handler,
  hook, predicate and provider failure paths) and by user callbacks through `Set_Error`.
* `Get_Error_Message` is called by the execution results, the hooks, and the root command's diagnostics.
* A user callback that calls `Set_Error` in an unbounded loop with distinct texts is the only way to reach the
  overflow. The process would exhaust its memory well before 2 GiB of text in practice. This is reachable in theory
  and not in any normal use.

## Planned fix (follow-up, sibling repo)

Length postconditions in anystrings, the sibling repo that provides `String_Types`:

1. `Length` of a concatenation: `"&"` (all overloads) gets `Post => Length ("&"'Result) = Length (Left) + Length (Right)`,
   so the length of a result is known to the prover.
2. `Slice` gets `Post => Length (Slice'Result) = High - Low + 1`.
3. A bound on the run's failure text, owned by this repo: a documented maximum length as a named constant (see the
   cap decision), which lets the prover discharge the precondition from a state invariant instead of from the
   overflow argument above.

Until (1) and (3) land, these eight obligations stay open and are reported as NEW by `prove_diff`. No pragma `Assume`,
`Annotate`, or suppressed check is used.

## Requirements and tests

* `llr_1_cmd.22`, the first-failure rule: the accessors' behaviour is unchanged by this commit.
* `Test_Later_Plain_Error_Text_Is_Reported_After_First`, `Test_Later_Rejection_Text_Joins_Later_Plain_Errors`,
  `Test_Later_Error_Repeating_Recorded_Text_Is_Not_Repeated` pin the behaviour (the texts, the joining, the no-repeat rule).
* The standard suite (2426 tests), uxstring and wide_wide_string (2426 each) pass.

## Gate for this commit

See the commit message and the final report. The baseline is not updated: the proof baseline update is the
human's, after this review.
