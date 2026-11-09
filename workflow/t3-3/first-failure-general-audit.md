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

## E-pull step 8: the NUL-delimited key of later texts (3 NEW, accepted)

Human decision 2026-11-08 (plan step 8, limitation 2): a later failure text is reported once, wherever it stands in the
message. To match a whole text, `Append_Failure_Text` keeps each reported later text as an entry between two NUL
characters in `Execution_State.Reported_Texts`; `Index (Reported_Texts, Mark & Text & Mark) > 0` is the membership test.
The display message (`Later_Error_Msg`) is unchanged. `prove_diff cli` reports 84 against 81 in the baseline: 3 NEW, all
`precondition might fail` on `&` on `String_Type` in `Append_Failure_Text`, the same class as items 1 to 4 above.

| # | Line (col) | Expression | Operand whose length is unknown |
|---|---|---|---|
| 5 | `aclida-cli-context.adb:400:48` | `Mark & Text` (in `Entry_Key := Mark & Text & Mark`) | `Mark` (left) is known; `Text` (right) is not |
| 6 | `aclida-cli-context.adb:400:55` | `(Mark & Text) & Mark` | the intermediate result (left), `Mark` (right) |
| 7 | `aclida-cli-context.adb:418:63` | `Reported_Texts & Entry_Key` | `Reported_Texts` (left) |

The existing findings of the Later concatenation (`adb:415:65` and `adb:415:77`, `Later_Error_Msg & Separator & Text`) are
unchanged, so the NEW count is 3, not 5. The Error_Msg findings of `Get_Error_Message` are unchanged too.

Reachability. The first message is stored without concatenation (`Set_Error` and `Record_Failure` assign it directly), so
`Append_Failure_Text` runs only for later texts.

Per-expression bounds. Let `N` be `Natural'Last` (2147483647). The `&` on `String_Type` has the precondition
`Length (Right) <= N - Length (Left)` (the obligation of the audit above). Each of the five concatenations below has that
precondition for its own operands, and fails only when the accumulated length of its operands approaches `N`. No claim
is made here about which of them fails first.

| Expression | Fails when (characters) | Operands whose length grows |
|---|---|---|
| `Later_Error_Msg & Separator` (`adb:415:65`, existing) | `Length (Later) > N - 2` | the later texts accumulated in `Later_Error_Msg` |
| `(Later & Separator) & Text` (`adb:415:77`, existing) | `Length (Text) > N - (Length (Later) + 2)` | the same, and the new text |
| `Mark & Text` (`adb:400:48`, new) | `Length (Text) > N - 1` | the new text alone |
| `(Mark & Text) & Mark` (`adb:400:55`, new) | `Length (Text) > N - 2` | the new text alone |
| `Reported_Texts & Entry_Key` (`adb:418:63`, new) | `Length (Reported_Texts) + Length (Text) + 2 > N` | the keyed texts accumulated in `Reported_Texts` (each adds its length plus 2) |

The two `400` rows need one callback-supplied text of about 2.1e9 characters. The three others need the accumulated later
texts of one run to approach `N`. Nothing in the library caps a failure text, so both are finite input. No claim is made
that the host runs out of memory first.

What happens when one fails. The run-time library ignores the precondition, and the overflow is checked in the body of
the concatenation, which raises `Constraint_Error` inside `Append_Failure_Text`. The assignment whose right-hand side
raised is not performed; an assignment performed earlier in the same call is kept. `Append_Failure_Text` is reached from
`Set_Error` and `Record_Failure` for a later text, and from the hook engine's rejection path
(`aclida-cli-hooks.adb:371`). Where the exception is raised, call site by call site, is listed in the table of the next section.

Fix. (1) The anystrings length postconditions: `&` (all overloads) gets
`Post => Length ("&"'Result) = Length (Left) + Length (Right)`, so the prover can discharge each of the five from its
operands' lengths. (2) A bound in this library, `MAX_ERROR_MESSAGE_LENGTH`, with truncation when a text is appended, so the
accumulated lengths stay below `N` by invariant. Until (1) and (2) land, the five obligations stay open and are reported
as NEW by `prove_diff`.

Memory. The key copies the later texts, so the stored text volume of a run roughly doubles (the message and the key).
Each state copy (`Before_State`, `Checkpoint_State`, `Raised_State`) carries the key too. This is a cost of the key, not
a new bound.

The accepted position is the same as for items 1 to 4: the root fix is the anystrings length postconditions and the
length bound of the planned fix below. Until then these obligations stay open and are reported as NEW by `prove_diff`.

### The NUL question

A failure text may itself contain NUL (`Character'Val (0)`). Before the fix this could be wrong, and not only cosmetically:
the key `NUL t1 NUL NUL t2 NUL` contains `NUL x NUL b NUL` when `t1` is `x NUL b`, so a later text `b` matched inside the
entry of `x NUL b` and was dropped. The message then lost a text. `Test_Repeated_Failure_Text_Is_Reported_Once` pins this
case (`a`, then `x NUL b`, then `b` must report `a; x NUL b; b`); it failed before the fix.

The fix: a text that contains a NUL is not keyed (`Keyed := Index (Text, Mark) = 0`) and is never looked up in the
delimited key. It is matched only by exact equality with the first failure message, which is an unambiguous whole-text
comparison; a later text equal to the first message is therefore still reported once.
A key entry then never contains an inner NUL, so a match of `Mark & Text & Mark` for a NUL-free text is exact (the whole
entry, not a part of another). A text with a NUL can repeat in the message, which is the old behaviour for that text.

## Where an overflow in the failure text is raised, per call site (E-pull step 8)

Scope: every direct call site of `Append_Failure_Text`, of `Get_Error_Message` (the concatenation at
`aclida-cli-context.ads:329-333`), and of the routines that reach them (`Set_Error`, `Record_Failure`, and `Report` through
`Set_Error`). Found by search of `libs/cli/src` (`Get_Last_Error_Message` and `Error_Message_Of` are field reads without a
concatenation and are not listed). User code is not enumerated: a user callback that calls one of these routines is
inside the boundary of the callback it implements (rows B1 to B4).

Boundaries, each converts an exception raised inside the callback into a callback error (B) or a raise outcome:

* **B1 middleware**: `Run_Middleware`, `when Error : others` (`aclida-cli-middleware_chain-callbacks.adb:252`).
* **B2 handler**: `Run_Handler`, `when Error : others` (`aclida-cli-middleware_chain-callbacks.adb:284`).
* **B3 hook**: `Hook_Handle.Callbacks.Invoke`, `when Error : others` (`aclida-cli-hook_handle-callbacks.adb:38`); the legacy
  pre and post hooks (`aclida-cli-legacy_pre_hook_handle-callbacks.adb:33`, `aclida-cli-legacy_post_hook_handle-callbacks.adb:33`).
* **B4 predicate**: `Predicate_Handle.Callbacks.Evaluate`, `when Error : others` (`aclida-cli-predicate_handle-callbacks.adb:39`).

Outside a boundary, the exception escapes the library. `Execute_Command` (`aclida-cli-execution.adb`) has no exception
handler. `Run_Core` (`aclida-cli-commands-root_command.adb`, the handler at line 7973) emits the `internal-error`
diagnostic and re-raises. `Run_With_Argv` runs the finalizers and re-raises the original (lines 8076 and 8210). `Run`
restores the standard streams and re-raises (line 8283). So the exception leaves `Run`. If `Run` is itself called from a user
callback, that callback's boundary catches it instead. Escape path: E.

| Site | Enclosing routine | Inside a boundary? | If a `Constraint_Error` is raised there |
|---|---|---|---|
| `aclida-cli-context.adb:428` (`Append_Failure_Text (Ctx, Message)`) | `Set_Error` | as its caller | as the caller of `Set_Error` (rows S1 to S4) |
| `aclida-cli-context.adb:445` (`Append_Failure_Text (Ctx, Message)`) | `Record_Failure` | as its caller | as the caller of `Record_Failure` (rows R1 to R4) |
| `aclida-cli-hooks.adb:371` | `Execute_Hooks_At_Point`, rejection path, after `Invoke_Hook_Entry` returned | **outside B3** | escapes `Execute_Hooks_At_Point` to its callers (E) |
| S1 `aclida-cli-execution.adb:303` (`Ctx.Set_Error`) | `Record_Raised_Outcome`, called from `Adopt_Raised_State` (`:451`, in `Run_Stage`), `Predicate_Reported` (`:524`), `Pre_Hooks` (`:561`), `Post_Hooks` (`:615`) | **outside**: each call follows a returned callback | E |
| S2 `aclida-cli-execution.adb:529` (`Ctx.Set_Error`) | `Predicate_Reported`, predicate rejected | **outside B4**: `Evaluate_Predicate` returned | E |
| S3 `aclida-cli-commands-root_command.adb:6373` (`Ctx.Set_Error`) | `Run_Core`, before the argv-error hook point | **outside**: no callback is running | E |
| S4 `aclida-cli-context.adb:519` (`Set_Error` from `Report`) | `Report`; callers: `Handle_Help` (root `:2547`) and `Report_Error` (no library caller) | `Handle_Help` is attached as a handler (root `:2852`), so **inside B2**; `Report_Error` is called only by user code | as B2 (callback error) for `Handle_Help`; as the user's caller for `Report_Error` |
| R1 `aclida-cli-execution.adb:301` (`Ctx.Record_Failure`) | `Record_Raised_Outcome` (as S1) | **outside** | E |
| R2 `aclida-cli-commands-root_command.adb:2756`, `:2762` (`Ctx.Record_Failure`) | `Handle_Shortcut_List`, attached as a handler (root `:9342`) | **inside B2** | callback error (B2) |
| R3 `aclida-cli-commands-root_command.adb:8024` (`Ctx.Record_Failure`) | `Run_With_Argv`, outside any callback | **outside** | E (re-raised; `Run` re-raises at `:8283`) |
| R4 `aclida-cli-commands-root_command.adb:9051` (`Ctx.Record_Failure`) | `Handle_Dump_Registry`, attached as a handler (root `:8478`) | **inside B2** | callback error (B2) |
| G1 `aclida-cli-execution.adb:268` (`Get_Error_Message`) | `Raised_Callback_Result` (driver) | **outside** | E |
| G2 `aclida-cli-execution.adb:356`, `:363` | `Recorded_Failure` (driver) | **outside** | E |
| G3 `aclida-cli-execution.adb:470` | `Run_Stage` (driver) | **outside** | E |
| G4 `aclida-cli-execution.adb:570` | `Pre_Hooks` (driver) | **outside** | E |
| G5 `aclida-cli-execution.adb:635`, `:638`, `:650`, `:661`, `:668` | `Post_Hooks` (driver) | **outside** | E |
| G6 `aclida-cli-commands-root_command.adb:3699` (`Get_Error_Message`) | `Process_Early_Exit`, called from `Run_Core` (`:6696`) | **outside** | E |

Notes. `Get_Error_Message` concatenates only when `Later_Error_Msg` is non-empty. The rows marked "inside" are covered by the
boundary for an exception raised in that routine's own call; the state left by a raise is not traced here.

## Known limitations

* **Outer error, then handler exit code 4: fixed in E-pull step 8 (commit `c3e985ec`, human decision 2026-11-08).** A
  middleware records an error before its `Next`; the handler then sets exit code 4. The recorded failure's exit code is
  now frozen for the handler and everything after it: the run exits with 1. Pinned by
  `Test_Outer_Error_Then_Handler_Exit_Is_Frozen` (was `..._Exit_Four_Overwrites_Code`). This limitation is removed.
* **Handler raise after an outer error (fixed 2026-11-08, human decision).** The phase transition into the handler
  erased the outer middleware's recorded failure, so a handler raise after `Next` ended as a success with exit 1. Fixed
  in `Aclida.CLI.Context.Set_Phase` (a recorded failure keeps the error phase); pinned by
  `Test_Middleware_Error_Then_Handler_Raise_Keeps_First_Failure` and
  `Test_Middleware_Error_Then_Pass_Through_Then_Handler_Raise_Keeps_First_Failure`. This limitation is removed.
* **Non-adjacent repeated failure texts were appended twice: fixed in E-pull step 8 (human decision 2026-11-08).** Texts `b`,
  `c`, `b` after a first message now report `a; b; c`. `Append_Failure_Text` keys each reported later text (section
  "E-pull step 8" above). Pinned by `Test_Repeated_Failure_Text_Is_Reported_Once`, which also pins the NUL case. This
  limitation is removed.

## Gate for this commit

See the commit message and the final report. The baseline is not updated: the proof baseline update is the human's,
after this review.

## RESOLVED (2026-11-09): FIXED-9, bounded failure text

Status: **RESOLVED**. The five `precondition might fail` findings of `Append_Failure_Text` (`aclida-cli-context.adb`) and the
two of `Get_Error_Message` (`aclida-cli-context.ads`) are no longer reported; the sections above describe the state before
this change and are kept as the record.

* **What fixed them.** The failure text is bounded by contract, not by a buffer or an exception (human decision
  2026-11-09, FIXED-9). `MAX_FAILURE_TEXT_LENGTH = 65 536` characters; `Failure_Text` is a predicated subtype, so every
  write of `Error_Msg`, `Last_Error_Msg` and `Later_Error_Msg` is checked by GNATprove; the dedupe key `Reported_Texts` is a
  `Reported_Key` bounded by `MAX_REPORTED_TEXTS_LENGTH = 262 144`. Incoming texts are cut by `Bounded_Failure_Text` (the marker
  ` [truncated]` inside the bound); later texts fill the message to the bound, then are ignored. The length contracts come
  from anystrings `feat/length-contracts` commit `6e1b617` (pinned in `tools/ci/siblings.txt`). `Get_Error_Message` is
  at most `2 * MAX + 2`. Decision and policy: ADR-0042, amendment 2026-11-09; requirement `llr_1_cmd.51`.
* **Proof result.** `tools/prove.sh cli -- -k`, then `tools/prove_diff.sh cli`: **FIXED 9, NEW 0**. The 9 lines are removed
  from `tools/proof_baseline/cli.txt` (`gmake prove-baseline-update`, the only change to that file).
* **Not changed.** The other findings of `aclida-cli-context` and of the crate are not in scope of this section.
