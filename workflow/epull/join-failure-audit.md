# E-pull wiring audit: the concatenation in `Join_Failure_Message`

Scope: the two `precondition might fail` findings that GNATprove reports for `Join_Failure_Message`
(`libs/cli/src/aclida-cli-execution.adb`, the concatenation `First & To_String_Type ("; ") & Later`). Branch
`track3/epull-step3-wiring`. This is the same obligation as the four accepted in
`workflow/t3-3/first-failure-general-audit.md`, on a different expression, and it is audited the same way. The
decision is the orchestrator's of 2026-11-08, applying the human's precedent of 2026-11-07 for `String_Type`
concatenation: no `SPARK_Mode => Off` island hides the obligation, and the root fix is in anystrings.

## The NEW findings

| # | Line (col) | GNATprove message | Expression | Operand whose length is unknown |
|---|---|---|---|---|
| 1 | `aclida-cli-execution.adb:346:23` | `precondition might fail` | `First & To_String_Type ("; ")` | `First` (left) |
| 2 | `aclida-cli-execution.adb:346:47` | `precondition might fail` | `(First & "; ") & Later` | the intermediate result (left), `Later` (right) |

The obligation is the precondition of `Ada.Strings.Unbounded."&"` (the same as in the t3-3 audit): `Length (Right) <= Natural'Last - Length (Left)`.
`Length` has no postcondition in GNAT's annotated unit, so GNATprove cannot bound the length of a `String_Type` value.

The two findings are the only ones this change adds to the execution unit. The other four it reported (the capacity check of
`Insert_Middleware_Entry` and the two `Register_*` postconditions that depend on it) are proved by the contract added to
`Insert_Middleware_Entry` (`Pre`: the registry is below `Max_Middleware`; `Post`: the count grows by one; loop invariant on the
search position).

## When the overflow is reachable

The bound is `Natural'Last` = 2 147 483 647 characters. The obligation fails when `Length (First) + Length (Later) + 2`
exceeds it. The two operands are the first and the later failure texts of one run, and both are built from user input:

* `Join_Failure_Message` is called in `Post_Hooks` (`Execute_Command`) with `Mw_Message` (the message of a raising
  middleware, handler or predicate, built from the exception message the user code raised) and with a post-hook rejection
  text (`Msg`). A user callback that raises with a message of about 1.1e9 characters, followed by a post hook that rejects
  with a similar text, reaches the bound. As for the t3-3 accessors, the bound is reached by a finite input.
* The cost is memory, not time, and the code does not rule out that the host runs out of memory first.
* Nothing in the library caps a failure text.

## What happens if the precondition fails at run time

The run-time library ignores the precondition (the same `Assertion_Policy` of the run-time as in the t3-3 audit). The overflow
is caught in the body of `Sum` (`a-strunb.adb`, `Overflow_Check` unsuppressed) and raises `Constraint_Error`.

* `Join_Failure_Message` is a pure function: no state is written before the concatenation, so no half-written state exists.
* The exception propagates out of `Post_Hooks`, out of the `Execute_Command` body (which converts only `Assertion_Error` to
  `Driver_Fault`), and out of the run. The root command does not turn it into a callback error. For a nested `Execute_Command` (a chain started
  from a middleware; a nested public `Run` is rejected, ADR-0013), the exception reaches the enclosing frame as an exception that is not `Driver_Fault` and is caught there
  as a callback exception (exit 3). That is the same outcome as a user callback raising `Constraint_Error`, and no state is lost.

## Why the proof is not discharged here

The expression is in the SPARK body of `Join_Failure_Message`, which stays `SPARK_Mode On`. The proof needs a length
postcondition for `String_Type` (the anystrings `Length` contract), which does not exist in the library yet. The root fix is in
anystrings (the follow-up "anystrings length postconditions", which adds the `Length` postconditions and the length
bound of `&`). Until then the four t3-3 accessors and these two findings are the same known obligation, and the proof baseline
records them as audited NEW.

## Gate for this change

The proof baseline is updated only with these two findings as NEW and the three legality errors of the `Execute_Command` body as
FIXED. See the commit `build(prove): record the E-pull wiring baseline (2 audited NEW)` and the final report.

## RESOLVED (2026-11-09): FIXED-9, bounded failure text

Status: **RESOLVED**. The two `precondition might fail` findings of `Join_Failure_Message` (`aclida-cli-execution.adb`) are no
longer reported. The sections above describe the state before this change and are kept as the record.

* **What fixed them.** `Join_Failure_Message` bounds both operands first (`Bounded_Failure_Text`, human decision 2026-11-09,
  FIXED-9), so its joined text is at most `2 * MAX_FAILURE_TEXT_LENGTH + 2` characters, and it joins with a `String` literal
  (`String'("; ")`, length 2 by construction). The length contracts are those of anystrings `feat/length-contracts` commit
  `6e1b617`. No Pre is added to any caller. Decision: ADR-0042, amendment 2026-11-09; requirement `llr_1_cmd.51`.
* **Proof result.** Part of the crate run of `tools/prove_diff.sh cli`: **FIXED 9, NEW 0** (the two findings of this audit are
  among the nine). `aclida-cli-execution.adb` proves with 0 unproved checks (`gmake prove-unit`).
* **Not changed.** The `Execute_Command` legality errors and the `Insert_Middleware_Entry` capacity proof of the E-pull wiring
  are outside this section.
