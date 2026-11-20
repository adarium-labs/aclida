# Track 2 — questions to the human (append-only)

Format: `Q<n>` (asker, date) — question; `A<n>` — the human's answer, written
back by the orchestrator. An unanswered question blocks the task that raised
it. Track 1 decisions live in `workflow/track1-docs-cleanup/questions.md` and
are not re-asked.

## W1 gate (orchestrator, 2026-10-08) — ANSWERED

Q1 — W1 escalations and triage (`W1-triage.md`):
- (1) RRA-F1/F2: W1-RA's single attempt failed re-review (Collector mode still
  drops unknown parameters past 64 in root_command; `Process_Token` rejects an
  exactly full tree at the sentinel). Run the proposed follow-up batch?
- (2) RR0-F1 + UC-F1: R0's single attempt failed re-review (78 lost when the
  application declares its own 78 under `Style_Sysexits`; `Usage_Code` has the
  same pre-existing defect for 64). Run the combined fix?
- (3) Which P2/P3 findings to take (T1-T6, N1-N7, RC-T1, RC-N1, the
  `TERM`-dependent e2e defect, the `Run_Core` `when others` handler)?
- (4) Ratify rulings R-0 (hook code 78 under sysexits / 4 plain), R-1
  (capacity overflow = checked usage error + new LLR), R-2 (`--flag=value` on a
  flag = parse error)?

A1 (human, 2026-10-08):
- (1) GO for the follow-up batch on `track2/w1-ra-capacity`: both root_command
  silent exits become the `Error_Too_Many_Arguments` usage failure BEFORE
  anything is dropped; `Process_Token` guards only the node-producing
  branches; the three regression tests as scoped (65 surplus positionals after
  `--`, 65 out-of-scope occurrences, exactly `Max_Nodes` + sentinel through
  both parser entry points). Then Terra re-review of the fix diff, then W1-RB
  starts.
- (2) GO for the combined exit-code fix on `track2/r0-r1-hooks`, WITH a
  reservation policy for framework exit-class codes: framework-class codes (78
  and any other the class uses) are RESERVED; `Add_Exit_Code` on a reserved
  code fails cleanly with a documented Result (no silent shadowing, no
  `From_Style` clearing); the hook-rejection and `Usage_Code` helpers then
  guarantee their codes. Document the reserved set in the exit-code docs and
  help. The 78/4 ruling stands (78 = EX_CONFIG rejection class, 4 plain)
  unless the reservation work shows a better mapping — report any change.
- (3) TAKE: T1+T2 as ONE diagnostics-channel unification batch (wire or delete
  the unreachable channels, one error-shape story, feeds the Track 3 X3
  design); T4 (quoted fragments, align the string tokenizer with argv
  semantics); T5 (`To_Integer` trim consistency + stale comment); T6 (explicit
  declaration beats the auto-negation synthesis for `--no-color` ties,
  deterministic); RC-T1 (boundary tests: lower-bound−1, Big_Integer hex/Ada
  literals, non-binary Small); RC-N1 (one-line documentation of the
  `To_Fixed` behavior); the `TERM=xterm-256color` OSC 8 defect (tighten
  capability detection — CONOPS §5.1: emit only on detected capability); the
  `Run_Core` `when others` handler (narrow to expected exceptions, print and
  fail loudly otherwise; Track 3 removes the exception path later).
  T3 PARTIAL — do NOT delete the string pipeline (public API, just fixed by
  RRA-F2, B7 rides on it): take the consistency part (unify the `-n5` cluster
  rules across both pipelines, delete only provably dead helpers, encapsulate
  the public internal state types); merging the two pipelines is a
  post-release design decision — recorded.
  N1-N7 — notes, no action now; N2 (tautological Post, incomplete constructor
  Posts) → Track 3 queue (proof quality); N7 (stale package headers) → W5.
- (4) R-1 RATIFIED as ruled. R-2 RATIFIED with a clarification: CONOPS §2.2
  stays intact — `--name=value` remains valid for options declared with a
  value; only a flag declared WITHOUT a value rejects an attached value (GNU
  convention). B7's fix stays in W1-RB regardless of the T3 partial take.
- Continue W1: the two follow-up batches, re-reviews, then W1-RB, merge the
  wave per the loop, then W2. Nothing merges to main.

### Orchestrator rulings under A1 (2) — reportable, the human may override

- Reserved set = every code the framework itself returns for its own
  reasons, under both styles: plain `Exit_Usage_Error` (2), `Exit_Internal`
  (3), `Exit_Hook_Rejected` (4); sysexits 64 (EX_USAGE), 78 (EX_CONFIG), plus
  70 (EX_SOFTWARE) only if the run maps internal errors to 70 under sysexits
  (the worker verifies and reports). Reserved regardless of the installed
  style, since the run can emit them under any style. 0 and 1 stay
  declarable (handlers return them).
  Resolved before dispatch: the run returns `Exit_Internal` (3) under every
  style (`root_command.adb` ~5363, ~6364), never 70, so 70 is NOT reserved.
  Observation for W2 (not changed by R0-2): under `Style_Sysexits` an internal
  error exits 3, a code the sysexits table does not declare.
- API: the existing three-argument `Add_Exit_Code` procedures gain
  `Pre => not Is_Reserved_Exit_Code (Code)` (a contract callers prove — AoRTE
  style, no run-time branch to hide), and an overload with an
  `out Exit_Code_Declaration_Status` parameter (`Declared`,
  `Rejected_Reserved`) is the never-failing form that reports the rejection.
  Bundle installation (`Set_Exit_Code_Style`) is the only writer of reserved
  entries.
- "Help" documentation = the help exit-status section already lists the
  reserved codes whenever a style is installed (bundle entries); the docs
  (exit-code guide + `docs/tech-specs/exit-code-declaration.md`) and the
  `Add_Exit_Code` spec comments state the reserved set. The help table for
  `Style_None` is unchanged (lists declared codes only).

## W1-RC2 re-review (orchestrator, 2026-10-08) — ANSWERED

Q2 — W1-RC2's single attempt failed re-review (`W1-triage.md`): RRC2-F1
(boundary tests hard-code 64-bit bounds, filed P1; recommended P2 — derive
every bound image from the type attributes) and RRC2-F2 (P2, stale
"Converts via Long_Float" package comment). Run a follow-up W1-RC3 for both?
Take RC2-N1 (float/fixed entry points do not trim) now or keep it a note?

A2 (human, 2026-10-08) — "yes": GO for W1-RC3 with RRC2-F1 at P2 and
RRC2-F2. RC2-N1 not addressed by the answer → kept as a note (default), to be
re-offered at the next triage gate.

## R0-2 re-review (orchestrator, 2026-10-08) — ANSWERED (A3)

Q3 — R0-2 (`0a2b2c7`, all gates green) failed re-review, 3 P1 + 1 P2, all
CONFIRMED by the orchestrator's read (second failed attempt on the R0 line →
escalated, no retry):
- RR02-F1 (P1): `Usage_Code` / `Hook_Rejection_Code` read the ROOT's installed
  style only (`root_command.adb` ~224), while `Set_Exit_Code_Style (Root, Id,
  Style)` records a style per command → a subcommand with `Style_Sysexits`
  under a plain root exits 2/4, contradicting its own help table.
  Recommendation: after command resolution use the resolved command's style;
  before resolution (On_Initialize, On_Pre_Parse, errors before the path is
  known) the root's. Tests root-vs-subcommand.
- RR02-F2 (P1 as filed): `Command` is a public record and `Exit_Codes`
  (`aclida-cli-command.ads:226`) a public formal vector → a client can
  `Exit_Code_Vectors.Append` a reserved code and bypass the policy.
  Recommendation: downgrade to P2 — every supported API path enforces the
  reservation; the bypass is direct container mutation of a public record,
  the same class as N4 (`Parse_Tree` public mutable record). Route to one
  post-release encapsulation design item (private `Command` / private
  `Parse_Tree`), recorded, not fixed now.
- RR02-F3 (P1): the "never-failing" status overload calls `Add_Exit_Code`,
  whose Pre also requires `Length < Max_Exit_Codes or else Has_Exit_Code` →
  on a full table it violates a contract. Recommendation: add
  `Rejected_Capacity` to `Exit_Code_Declaration_Status`, test it.
- RR02-F4 (P2): `llr_7_exit_codes.7` still says a later bundle overwrites an
  explicit declaration ("last-write-wins"); the code keeps the explicit entry
  and a test asserts it. Recommendation: reword `.7` to the implemented rule.
Proposed: one batch **R0-3** = F1 + F3 + F4 (F2 recorded as P2 design item).

A3 (human, 2026-10-08) — answers to Q3, RE-Q1 (`W1-triage.md`) and RC2-N1:
- Q3: "ok pour ta proposition" → GO **R0-3** = RR02-F1 (resolved command's
  style after resolution, root's before) + RR02-F3 (`Rejected_Capacity`) +
  RR02-F4 (reword `llr_7_exit_codes.7`); RR02-F2 downgraded to P2 and
  recorded with N4 as one post-release encapsulation item (private `Command`,
  private `Parse_Tree`).
- RE-Q1: "do B" → wire active hyperlink detection into the CLI now
  (**W1-RE2**), plus RRE-N2 (stale `hyperlink_fallback/alire.toml` comment).
  Orchestrator ruling on the mechanism (reportable): NOT `Get_Full` (it runs
  every Tier 4 probe, worst case ~6 s per run); instead the targeted path
  Termicap already exposes — when the destination is a TTY and the passive
  result is `Likely_Supported`, call `Termicap.XTVERSION.IO.Query_And_Identify
  (Timeout_Ms => 100)` once per run and `Termicap.Hyperlinks.Refine_With_XTVERSION`
  (FUNC-HYP-009/010: promotes to `Supported` or demotes) — ~100 ms worst case,
  only when it can change the outcome.
- RC2-N1: "treat it" → TAKE: the float / fixed entry points trim like the
  integer ones (**W1-RC4**).

A4 (human, 2026-10-08) — answers to Q4 and Q5:
- Q4: "do A. if it's necessary, update the radix_literals lib (and add tests,
  and every features needed)" → the orchestrator fixes RRC3-F2 (re-derive the
  LLI-bound radix cases through every entry point) and RRC3-F1 (negative radix
  bounds) inline; if the sibling `radix_literals` library rejects a sign
  before `0x` / `16#`, extend it (feature + its own tests), authorized.
- Q5: "yes" → GO **W1-RE3** as recommended (atomic Reserve / Wait / Publish
  cache protocol; public API = `Hyperlink_Capabilities (Stream)` +
  side-effect-free `Refine_For_Destination`; hooks and cache reset out of the
  public spec).

## W1-RE2 re-review (orchestrator, 2026-10-08) — ANSWERED (A4)

Q5 — W1-RE2 (`8f65f7a`, gates green: style 182/182, CLI 1938/1938, e2e
28/28 under both `TERM`; worst case +100 ms per run) failed re-review, 2 P1,
both CONFIRMED (single attempt → escalated):
- RRE2-F1 (P1): the once-per-stream cache is not atomic —
  `Hyperlink_Cache.Get_Cached` (`aclida-style.adb` ~1063) and `Set_Cached`
  (~1068) are separate protected calls with the XTVERSION query between
  them, so two concurrent first callers both query.
- RRE2-F2 (P1): the public spec exposes the test seam —
  `type XTVERSION_Query is access function ...` (`aclida-style.ads` ~680),
  `Capabilities_Provider` (~683), the injectable `Hyperlink_Capabilities`
  parameters, and `procedure Refresh_Hyperlink_Cache` (~711) — so production
  code can fabricate capabilities or force re-probing.
Orchestrator check (no finding): `aclida-cli-errors.adb` keeps the passive
snapshot, but it only feeds the style config — diagnostics never call
`Hyperlink`, so no hyperlink path was left unconfirmed.
Recommendation — one batch **W1-RE3**: (F1) protected protocol: a
`Reserve (Stream, Owner : out Boolean, ...)` procedure that atomically
claims the slot or returns the cached value, an entry family `Wait (Stream)`
whose barrier is "slot ready" for non-owners, and `Publish (Stream, Caps)`;
the owner runs the query OUTSIDE the protected object (no potentially
blocking operation inside a protected action). (F2) public API reduced to
`Hyperlink_Capabilities (Stream)` plus a side-effect-free
`Refine_For_Destination (Passive, Is_TTY, XTV) return Terminal_Capabilities`
(the decision, testable without a terminal); query hook, provider and cache
reset move into the body; once-per-run rests on the protocol and review.

## W1-RE3 re-review (orchestrator, 2026-10-08) — ANSWERED (A6)

Q6 — W1-RE3 (`9eb521d`: atomic Reserve / Wait / Publish cache, public seam
removed; gates green — style 182/182, CLI 1938/1938, 2 backends, e2e 28/28
under both `TERM`, validate-reqs, trace-check) got DO NOT SHIP, 1 P1:
- RRE3-F1 (P1, tests): no test executes `Hyperlink_Capabilities` any more;
  the W1-RE2 `Test_Active_Query_Once_Per_Stream` (`Query_Calls = 1` through
  the injected hook) was retired with the hook; the rewrites exercise only
  the pure `Refine_For_Destination` / `Needs_Confirmation`. Suggested fix:
  black-box coverage through a controlled PTY / XTVERSION responder,
  including concurrent first callers, without a public seam.
The reviewer was asked to check the protocol for races, deadlocks and
blocking calls inside the protected object and filed nothing on it.
Orchestrator position: the finding is the trade-off A4 approved ("once-per-run
rests on the protocol and review") — accurate, but not a defect of the
remediation against its spec. Options: (a) accept W1-RE3, RRE3-F1 kept as a
P2 test-infrastructure item for W4 (a PTY XTVERSION responder harness — also
useful for the e2e `TERM` work); (b) one more batch now that builds the PTY
responder and the black-box tests (larger: harness + concurrency test).
Recommendation: (a).

A6 (human, 2026-10-08) — (a): ACCEPT W1-RE3. RRE3-F1 becomes a P2
test-infrastructure item owned by W4, sharpened: W4's scripted
pseudo-terminal harness (answers XTVERSION) has as its FIRST customer the
black-box concurrency test with two simultaneous callers of
`Hyperlink_Capabilities` — the once-per-run guarantee then goes from
"protocol and review" to "exercised by test", closing the P1. Until then the
guarantee stays review-exercised per A4/Q5 (noted in the W4 item). Proceed:
finish the W1 checks (CLI suite on all five backends, e2e under
`TERM=xterm-256color` and `TERM=dumb` across backends), turn the dry run into
the W1 integration branch (not main), close W1 in `plan.md`, start W2 with its
three reviewers. Nothing merges to main; next stop: the W2 P2/P3 triage gate.

## W1-RC3 re-review (orchestrator, 2026-10-08) — ANSWERED (A4)

Q4 — W1-RC3 (`8d53c78` + `e62d8e6`, gates green, 88/88) failed re-review,
2 P1 (tests), both CONFIRMED; third attempt on the RC test line → escalated:
- RRC3-F2 (P1, regression introduced by RC3): the `RADIX_ALL_REJECTED` /
  `RADIX_BOUND_AND_ABOVE` loops of RC2 (Long_Long_Integer-sized `0x…` /
  `16#…#` literals through the `Integer` / `Long_Integer` entry points) were
  dropped, not re-derived; the worker's "none lost" claim was wrong.
- RRC3-F1 (P1 as filed; new scope — RC-T1 never asked for it): no negative
  radix boundary (`'First`, `'First − 1` as `-0x…` / `-16#…#`) is tested.
Library code is untouched and its fix (B4/B5) SHIPPED; only test coverage
is at stake. The remaining work is one test file, ~100 lines (below the
delegation floor). Options: (a) orchestrator fixes both inline (re-derive the
LLI-bound radix cases through every entry point with Big_Integer range
expectations; add negative radix bounds if the library grammar accepts a
sign before `0x` / `16#` — else record that) → Terra re-review; (b) restore
F2 only, F1 as a P2 note; (c) accept as is, both as P2 notes.

## W2 gate (orchestrator, 2026-10-08) — ANSWERED

Q7 — C3 (`W2-triage.md`): `llr_9_val.17` ("short-circuit on the first
error") vs ADR-0030 + code ("validation collects every error"). Amend the
requirement (recommended) or change the code? And which W2 P2/P3 to take
(T1-T11, N1-N6)?

A7 (human, 2026-10-08) — "Q7. I valid, amend. For the rest, follow your
triage suggestion.":
- Q7: amend `llr_9_val.17` to ADR-0030 (validation collects every error,
  sorted and rendered together); no code change.
- P2/P3: the suggested grouping of `W2-triage.md` is taken:
  T6 + C6 follow-up (chain API), T7 (legacy help surface), T3 + T4 + T5 (hook
  API completeness), T8 + T9 + N3 (validation interface hygiene), T10 → X3 /
  Track 3 (routed, no Track 2 action), T1 + T2 + N4 (help rendering), T11
  (prerequisite i18n), N1 (error-shape story for prerequisite / execution
  outcomes, like W1-RD), N5 (re-entrant middleware chain), N6 (container
  equality). N2 (undeclared Pre comment) is outside the grouping → note,
  folded into the T1 + T2 + N4 batch only if it touches the same file.

### Orchestrator rulings under A7 (the human may override)

- T6 "delete or encapsulate": ENCAPSULATE — `Validator_Chain` is advertised as
  user API (`docs/features.md:89`, FUNC-VAL-002 "Custom validators"); keep
  the public operations, make the representation private, state its relation
  to the per-type `Add_Validator` in the spec; no deletion.
- T7 "delete or make real": MAKE REAL (correct the false contract) — the
  legacy help surface is exercised by 23 test packages and named as the
  existing path in `docs/tech-specs/help-topics.md`; fix the header that
  claims stub bodies raising `Program_Error`, document it as the legacy
  registry renderer; deleting it is a post-release design decision
  (recorded, like the W1 string-pipeline merge).
- Sequencing (same files as the running P1 batches): T11 starts now; T3 + T4
  + T5 after W2-RA; T6 + T8 + T9 + N3 after W2-RB; T1 + T2 + N4 + T7 after
  W2-RC; N1 + N5 + N6 after W2-RA and T11.

## W2-Q7 re-review (orchestrator, 2026-10-08) — ANSWERED (A8)

Q8 — The orchestrator's inline Q7 amendment (`7fc607f` on
`track2/w2-q7-llr`) got DO NOT SHIP from Terra, both CONFIRMED:
- RQ7-F1 (P1): the parent `hlr_3_cli_validation.6` (line ~118-122) still says
  "executed in declaration order with short-circuiting on the first error" —
  the amended `llr_9_val.17` now contradicts its parent. It is the only
  remaining short-circuit statement for validation (grep of requirements/hlr,
  requirements/llr, ADR-0030); CONOPS (§3.1, §3.2, signed) says nothing about
  first-error vs collect-all, so amending the HLR conflicts with nothing
  signed.
- RQ7-F2 (P2): the new test asserts the two messages by substring, weaker
  than the suite's exact `Assert_Text` rendering checks.
Recommendation (one follow-up, orchestrator inline, same branch): apply A7 to
the parent — amend `hlr_3_cli_validation.6` to "evaluated in declaration
order, every failure collected and reported together (ADR-0030)" through the
hlr task spec with a `meta.decision` citing A7 — and assert the exact
two-diagnostic stderr in the test; then Terra re-review.

## W2-RD re-review (orchestrator, 2026-10-08) — ANSWERED (A8)

Q9 — W2-RD (`456e415` on `track2/w2-rd-run-core`, gates green: CLI
1982/1982, 2 backends, e2e 28/28, validate-reqs, trace-check; new
`llr_7_exit_codes.17`) got DO NOT SHIP, 2 P1, both CONFIRMED (single attempt →
escalated):
- RRD-F1 (P1): `Finalize_Run` (`root_command.adb` ~6525-6549) calls
  `Hks.Execute_Hooks_At_Point` unguarded, then `raise;` (~6558-6560): an
  On_Finalize hook that raises while a `Program_Error` unwinds replaces it.
  And `Run_Core` sets `Run_Finalized := True` only AFTER its own finalizer
  returns (~6351-6361), so a hook raising there is caught, and
  `Run_With_Argv` finalizes a second time.
- RRD-F2 (P1): the exceptional-path finalizer always uses
  `Command_Id => Root_Cmd.Root_Id` (~6542); the normal path uses
  `Resolved_Cmd_Id` (~6354) → subcommand-scoped On_Finalize hooks run zero
  times when that subcommand's handler raises. Same defect class as the taken
  P2 T4 (subcommand On_Finalize skipped on error paths).
Recommendation — one follow-up **W2-RD2** on the same branch, absorbing T4
(removed from W2-RF): (F1) set the "finalization started" flag BEFORE
invoking the hooks; on the exceptional path save the original occurrence
(`Ada.Exceptions.Save_Occurrence`), run the finalizer in a block whose
handler swallows a finalizer failure only after printing it, then
`Reraise_Occurrence` the original; (F2) record the resolved command id in a
run-level variable as soon as resolution succeeds and finalize with it on
every path (root before resolution); tests: a raising On_Finalize hook during
a Program_Error unwind (original propagates, hook failure printed, finalize
once), subcommand-scoped On_Finalize on the success, error and re-raise
paths. Note: W2-RA changes `Execute_Hooks_At_Point`'s outcome parameter —
the wave merge reconciles the call sites.

## W2-RC re-review (orchestrator, 2026-10-08) — ANSWERED (A8)

Q10 — W2-RC (`dd83044` on `track2/w2-rc-help`; C5 overflow fixed with one
`Percent_Of` helper, C12 capacity checks + "… N more" marker, defaults
`Max_Entries_Per_Section` 32→128, `Max_Groups_Per_Section` 8→16; CLI
1983/1983, 2 backends, e2e both `TERM`, validate-reqs, trace-check green) got
DO NOT SHIP, 2 P1 (single attempt → escalated), both in its new overflow
fallback:
- RRC-F1 (P1): with the group list full, entries of a new category are folded
  into the uncategorised group or group 1 (`help-builder.adb` ~163) under
  that group's title — silently shown under an unrelated category.
- RRC-F2 (P1): the overflow marker is built in English
  (`... & To_String_Type (" more")`, ~103), bypassing `I18n_Calls`.
Recommendation — one follow-up **W2-RC2** on the same branch: reserve the
last group slot for an explicitly labelled overflow group (i18n title, e.g.
"Other options"), so no entry ever appears under another category's title;
build the marker with `I18n_Calls.Tr_Template` ("… {0} more", count param,
context "help"); regenerate the `.pot`; tests: more categories than
`Max_Groups_Per_Section` → the extra entries appear under the overflow
group, marker translated through a test translation function. The C5 part
(already correct) stays.

## W2-RA re-review (orchestrator, 2026-10-08) — ANSWERED (A8)

Q11 — W2-RA (`509490b` on `track2/w2-ra-hooks`; C1, C4, C8, C9, C11 fixed,
CLI 1987/1987, 2 backends, e2e, validate-reqs, trace-check green) got DO NOT
SHIP, 3 P1 (single attempt → escalated):
- RRA2-F1 (P1): a terminating `Short_Circuit` at On_Pre_Parse / On_Post_Parse
  / On_Validation_Success still exits 78/4 silently (`Emit_Hook_Rejection`
  prints only when the message is non-empty, `root_command.adb` ~255). The W2-RA
  packet asked "a rejection always prints a diagnostic", but R1's packet (and
  its test) ruled "a Short_Circuit carries no message and prints nothing" —
  the two orchestrator rulings contradict; the human decides which holds.
- RRA2-F2 (P1): `Execution` / `Root_Command` hook-registration contracts check
  the per-point bound but not `Total_Hook_Count < Max_Total_Hooks`, which the
  vector routine requires (`execution.ads` ~158 vs `hooks.ads` ~345-348) — the
  taken P2 T5, now filed as P1.
- RRA2-F3 (P1): event / finalizer points discard the new outcome
  (`pragma Unreferenced (Outcome, Error_Msg)` in `Fire_Error_Hooks` ~5146,
  On_Validation_Failure ~6333, both On_Finalize sites ~6376, ~6548) — a hook
  `Error` there is silently lost.
Recommendation — one follow-up **W2-RA2** on the same branch that also
absorbs the queued W2-RF (T3 + T5; T4 already moved to W2-RD2), since all of
it is the hook files:
- F1: a terminating Short_Circuit prints a deterministic diagnostic naming the
  hook point ("a hook stopped the run at On_Pre_Parse"), i.e. diagnosability
  wins over R1's "prints nothing" (update R1's test and the hook LLR text).
  Alternative: keep R1 (silent Short_Circuit) and amend the W2 expectation.
- F3: event points (On_Parse_Error, On_Command_Not_Found,
  On_Validation_Failure) and On_Finalize keep running every hook and do not
  change the exit code, but an `Outcome_Error` is reported as a warning
  diagnostic naming the point; documented in the hook LLRs and tested.
- F2 + T5: add the total-capacity term to every public registration
  contract (or a checked rejection result).
- T3: On_Parse_Error / On_Command_Not_Found hooks receive the diagnostic,
  argv and command context instead of an empty context.

## W2 escalations Q8-Q11 — ANSWERED (A8)

A8 (human, 2026-10-08), after a detailed fact-based explanation of each
question (in French, in the conversation):
- Standing note: the project is not yet published / open source, so CONOPS,
  HLR and LLR MAY be modified (through the requirement task specs). This
  supersedes the "`requirements/conops.md` stays untouched (signed digest)"
  standing rule of `plan.md`.
- Q8: A, WITH A NUANCE — validation collects by default; but when a failure
  prevents going further (ambiguity, a genuine problem that makes the rest
  meaningless), it must short-circuit. Amend `hlr_3_cli_validation.6` and
  `llr_9_val.17` accordingly, implement it, and assert exact output in the
  test (RQ7-F2).
- Q9: A → W2-RD2 (finalization started flag before hooks; original exception
  saved and re-raised; finalizer failure printed, not masking; finalize with
  the resolved command on every path; absorbs T4).
- Q10: A → W2-RC2 (explicit, translated overflow group; translated
  "… N more" marker; `.pot` regenerated).
- Q11-a: A, refined — a terminating `Short_Circuit` always prints a
  diagnostic; the hook can set its own message to display, otherwise the
  framework prints a generic message naming the hook point.
- Q11-b: A — the total-capacity term in every public registration contract.
- Q11-c: A — event / finalizer points keep running every hook and keep the
  exit code, but a hook `Error` is reported as a warning naming the point.
- Toolchain flag (`-mmacosx-version-min=14.0` in the `gnat_native 15.1.2` gcc
  wrappers): KEEP.
- RRG-F1: A — fix the comment and give a non-overriding application
  condition a better default than the empty name (e.g. its `Describe` text).
Q8, Q9, Q10 and Q11 above are therefore ANSWERED by A8.

### Orchestrator rulings under A8 (the human may override)

- Q8 "an error that prevents going further": a rule severity `Fatal` above
  `Error` (rule authors mark a rule as blocking), plus failures the framework
  itself classifies as blocking — a rule that cannot be evaluated soundly
  (a referenced argument present but its value unusable / ambiguous). Order:
  rules run in declaration order; warnings and errors are collected; the
  first `Fatal` (declared or framework-classified) stops evaluation, and the
  failures collected so far plus the fatal one are reported together.
- Batches: W2-RJ (Q8 + RRG-F1, validation line, base `track2/w2-rg-validation-api`
  + the Q7 commit), W2-RD2, W2-RC2, W2-RA2 (absorbs T3 + T5), in parallel;
  then W2-RH (help rendering, after W2-RC2) and W2-RI (after W2-RA2).

## W2-RD2 re-review (orchestrator, 2026-10-08) — ANSWERED (A12: "fais là A" → option A: W2-RD3, per-invocation run state + double-guarded failure report + nested-run tests, absorbs N5 from W2-RI)

Q12 — W2-RD2 (`336af82` on `track2/w2-rd-run-core`; finalize-started flag
before hooks, original exception saved + re-raised, resolved id recorded;
CLI 1988/1988, 2 backends, e2e 28/28, validate-reqs, trace-check green) got
DO NOT SHIP, 2 P1 + 1 P2, CONFIRMED (second attempt on the W2-RD line →
escalated):
- RRD2-F1 (P1): the run bookkeeping is package-level state
  (`Run_Initialized`, `Run_Finalized`, `Run_Skip_Finalize`, `Run_Last_Error`
  — pre-existing on the W2 baseline, `root_command.adb` lines 136-141 — plus
  the new `Run_Finalize_Cmd_Id`), reset by every `Run_With_Argv`. A handler
  that calls `Run` again (nested run — supported: the injected-sink `Run`
  already saves/restores its sinks for that case [history: A15 rejected nested `Run` on 2026-10-09; permanent since 2026-11-20, study § H Q1]) overwrites the outer run's
  state; if the outer handler then raises, the outer finalizer is skipped and
  the outer resolved id is lost. Same defect class as N5 (non re-entrant
  middleware `Chain_State`, queued in W2-RI).
- RRD2-F2 (P1): the guarded finalizer block (~6588-6600) emits the
  finalizer-failure diagnostic inside `when F : others` without a second
  guard — if building / emitting that diagnostic raises, it replaces the
  saved original exception.
- RRD2-F3 (P2): the subcommand success test already passed before the fix
  (not mutation-sensitive); no nested-run test.
Options: (A) W2-RD3 — one per-invocation run-state record (all bookkeeping
incl. the resolved id) saved and restored around each `Run_With_Argv`
(or passed through `Run_Core` / `Finalize_Run`), a second guard around the
failure report (on failure: drop the report, still re-raise the original),
nested-run tests; and move N5 (middleware re-entrancy) into it, same theme.
(B) Fix only F2 now; record nested runs as unsupported (document it, P2)
and leave N5 in W2-RI.

## W2-RC2 re-review (orchestrator, 2026-10-08) — ANSWERED (A13)

Q13 — W2-RC2 (`557807e` on `track2/w2-rc-help`; explicit translated overflow
group "Other options", translated "{0} more" marker, `.pot` regenerated;
CLI 1986/1986, 2 backends, e2e both `TERM`, lint, validate-reqs, trace-check
green) got DO NOT SHIP, 1 P1 (second attempt on the W2-RC line → escalated):
- RRC2-F1 (P1): the overflow group is found by its displayed title
  (`help-builder.adb` ~213: `Overflow_Index := Find_Group_Index (Groups,
  Overflow_Title)`); an application category whose (translated) title is
  "Other options" is taken for the overflow group and receives entries of
  unrelated overflowing categories.
Options: (A) W2-RC3 — give the overflow group a non-display identity (an
`Is_Overflow` field on the group, looked up by that flag, never by title) +
a collision regression test; (B) accept, document that an application must
not name a category "Other options" (P2 note).

## W2-RJ re-review (orchestrator, 2026-10-08) — ANSWERED (A14)

Q14 — W2-RJ (`198e7ef` on `track2/w2-rj-validation-fatal`; `Fatal` severity +
`As_Fatal`, collect-by-default loop that stops at the first blocking
failure, framework-classified blocking = a failed rule referencing an
argument whose conversion failed; HLR / LLR / ADR-0030 amended; CLI
1993/1993, 2 backends, e2e, validate-reqs, trace-check green) got DO NOT
SHIP, 2 P1 + 1 P2:
- RRJ-F1 (P1): the framework-classified test is structural
  (`Rule_References_Unusable_Argument`, `root_command.adb` ~3495: any
  conversion-failed handle among the rule's members / described nodes) — it
  also stops on a failure that does not depend on the bad value (a
  short-circuited branch such as `Always or else Value_Comparison (Bad)`, a
  presence-only relationship that merely names the option) → false stops.
- RRJ-F2 (P1): the Command IR serializer now emits `severity: "fatal"`
  (`aclida-cli-command-serialization.adb` ~1417-1420), but docgen accepts only
  "warning" / "error" (`aclida_docgen-json_reader.adb` ~1135) → an "unknown
  severity" warning, fatal semantics lost in generated docs.
- RRJ-F3 (P2): `llr_21_command_ir_json_dump` (REQ-IRJSON-021 "severity —
  always: error | warning"), ADR-0033 §9 and `llr_9_val.16` still list only
  error / warning.
Options: (A) W2-RJ2 — make the framework classification precise: a failure
is blocking only if a value-dependent leaf ACTUALLY EVALUATED on the failing
path read a conversion-failed argument (condition evaluation reports
"unknown" instead of a boolean for such a leaf); regressions for the
short-circuit and presence-only cases; plus F2 (docgen model / reader /
renderers accept and render "fatal") and F3 (IR requirement, ADR-0033,
llr_9_val.16 amended). (B) Same F2 + F3, but DROP the framework-classified
case: only rules declared `Fatal` stop validation (simpler and exact; a
conversion failure already produces its own diagnostic), and amend the
HLR / LLR text accordingly.

## W2-RD3 re-review (orchestrator, 2026-10-08) — ANSWERED (A15)

Q15 — W2-RD3 (`304aa01`; `Run_State` snapshot / restore in
`Run_With_Argv`, double-guarded failure report, middleware chain saved /
restored + `Finished` flag, new `llr_1_cmd.17`; CLI 1993/1993, 2 backends,
e2e 28/28, validate-reqs, trace-check green) got DO NOT SHIP, 1 P0 + 2 P1 +
2 P2 — THIRD failed attempt on the W2-RD line, which points to a design
limit rather than a code slip:
- RRD3-F1 (P0): re-entrancy is incomplete by construction — a run also
  mutates `Run_Locations` and `Run_Conversion_Failed` (package arrays),
  `Current_Root`, the process-wide reported diagnostics
  (`Diag.Clear_Reported`), the active translation seam (`I18n.Activate`) and,
  above all, the parsed argument values stored IN the declarations of the
  command tree (`Reset_Run_State (Root_Cmd)`). A nested `Run` on the same root
  therefore wipes the outer handler's parsed values; none of this is in
  `Run_State`.
- RRD3-F2 (P1): `Restore` is not exception-safe / exactly-once (a failing
  restore is retried by the handler; `Saved` elaborates before the handler).
  Same in the middleware chain save / restore.
- RRD3-F3 (P1): `Finished` makes a second `Next` a no-op only if the first
  reached the handler — outer A calls Next, inner B short-circuits, A calls
  Next again → the handler runs (contradicts `llr_1_cmd.17`); the test uses a
  single middleware.
- RRD3-F4 (P2): no test for nested runs in hooks / middleware, two sequential
  nested runs, or preservation of each state category.
- RRD3-F5 (P2): no LLR states the Root_Command re-entrancy / report-guard
  guarantees (`llr_1_cmd.17` covers only the chain).
Options:
(A) Full re-entrancy now: one run frame for ALL invocation state, including
moving parsed argument values out of the declaration objects into per-run
storage (every constrained value family stores its values in the option
object today) — an architecture change (ADR), large, high risk this close to
release.
(B) Make the contract explicit instead: nested `Run` (any root, since
several states are process-wide) is NOT supported — a process-wide
"run in progress" flag makes a nested call fail cleanly and loudly (a
documented contract / defined internal error, never silent corruption);
remove the partial `Run_State` snapshot it no longer needs (less code, no
F2); keep and fix the middleware part (F3: Next consumption per middleware
invocation, test with a short-circuiting inner middleware; nested chains
inside ONE run stay supported); write the LLR + an ADR note for the
limitation; record full re-entrancy as a post-release architecture item
(per-run argument storage), next to the `Command` / `Parse_Tree`
encapsulation item.
Orchestrator recommendation: (B).

## Q13 / Q14 / Q15 — ANSWERED (2026-10-09)

- A13 (Q13): A → W2-RC3 — the overflow group gets a non-display identity
  (`Is_Overflow`), looked up by that flag, never by title; collision test.
- A14 (Q14): A → W2-RJ2 — make the framework's blocking classification
  EXACT: a failure is blocking only if a value-dependent leaf actually
  evaluated on the failing path read a conversion-failed argument (an
  "unknown" evaluation state for such a leaf); regressions for the
  short-circuited branch and the presence-only relationship; plus RRJ-F2
  (docgen accepts / renders "fatal") and RRJ-F3 (IR requirement, ADR-0033,
  llr_9_val.16 list fatal / As_Fatal). `Run_Conversion_Failed` is process-wide
  state — it stays as is (nested runs become unsupported by A15).
- A15 (Q15): B → W2-RD4 — nested `Run` (any root) is NOT supported: a
  process-wide "run in progress" flag makes a nested call fail cleanly and
  loudly (defined error, never silent corruption); remove the partial
  `Run_State` snapshot; fix the middleware double-`Next` per invocation
  (RRD3-F3) with a short-circuiting inner-middleware test; LLR + ADR note on
  the limitation; full re-entrancy (per-run argument storage) recorded as a
  post-release architecture item next to the `Command` / `Parse_Tree`
  encapsulation item.
  **Update 2026-11-20 (Track 2 remnants study § H Q1):** the post-release item is
  dropped; nested `Run` stays rejected as a permanent contract (ADR-0013).

## W2-RC3 re-review (orchestrator, 2026-10-09) — ANSWERED (A16)

Q16 — W2-RC3 (`74bda9f` on `track2/w2-rc-help`; `Is_Overflow` flag, lookup by
flag; 2 collision tests red on base; CLI 1988/1988, 2 backends, e2e,
validate-reqs, trace-check green) got DO NOT SHIP, 1 P1 (third attempt on the
W2-RC line):
- RRC3-F1 (P1): an application category titled (or translated to) "Other
  options" that first arrives AFTER the overflow group exists — e.g. with
  `Max_Groups_Per_Section` = 1 or 2 — is appended to the overflow group
  instead of becoming a normal category (`help-builder.adb` ~235-239, ~253-264);
  the tests cover only the collision category arriving first, at default
  capacity.
Orchestrator assessment: this is the overflow policy A8 (answer to Q10) accepted — when no
group slot is left, EVERY new category overflows into the overflow group,
whatever its name; the late "Other options" category is not shown under
another category's title (its entries sit under a title equal to its own
name). The Q13 defect (an existing category absorbing other categories'
overflow) is fixed and tested.
Options: (A) accept W2-RC3 and close the W2-RC line; add the reviewer's
boundary cases (capacity 1 and 2, late literal and translated collision) as
tests that pin the documented policy (small, can ride with W2-RH); (B) define
a new policy where a collision category always gets its own slot (would need
to evict / re-route entries already placed — more design, low value).
Recommendation: (A).

## W2-RD4 re-review (orchestrator, 2026-10-09) — ANSWERED (A17)

Q17 — W2-RD4 (`527633f` on `track2/w2-rd-run-core`; nested Run detected via
`Run_In_Progress` → "nested Run is not supported" + `Exit_Internal`;
Run_State snapshot removed; middleware `Consumed` / `Activation`; new
llr_1_cmd.18, ADR-0013 note; CLI 1996/1996, 2 backends, e2e 28/28,
validate-reqs, trace-check green) got DO NOT SHIP, 2 P1, both small and in
the rejection path:
- RRD4-F1 (P1): the injected-sink `Run` overload sets `Active_Stdout` /
  `Active_Stderr` (~6710) BEFORE `Run_With_Argv` detects the nesting (~6612)
  → a nested injected Run touches state and prints its rejection to the
  nested call's stderr, not the outer run's.
- RRD4-F2 (P1): the rejection is rendered via `Diag_Render.Render` (~239),
  which calls the translation seam (`Calls.Tr ("error", "severity")`) → a
  raising translation callback breaks the clean rejection.
Recommendation (A): a small W2-RD5 — check `Run_In_Progress` first in every
`Run` overload (before any sink change) and emit a fixed, untranslated text
buffer directly on the already-active outer stderr (no `Render`, no I18n);
tests: nested injected-sink Run → outer sinks untouched, message on the outer
stderr; nested Run with a raising translation callback → clean
`Exit_Internal`. (B) accept as is, both as P2 notes.

## W2-RJ2 re-review (orchestrator, 2026-10-09) — ANSWERED (A18)

Q18 — W2-RJ2 (`c296a62` on `track2/w2-rj-validation-fatal`; exact Kleene
`Unknown` blocking classification, docgen `fatal`, IR / ADR-0033 /
llr_9_val texts; CLI 1997/1997, docgen 311/311, 2 backends, e2e 28/28,
validate-reqs, trace-check green) got DO NOT SHIP, 1 P1 — TEXT ONLY, the code
was not faulted:
- RRJ2-F1 (P1): `requirements/llr/llr_22_man_pages.yaml` ~804 still says the
  man-page constraint text is ``[<id>: ]<sentence>[ (warning)]`` with "the
  warning marker only for warning severity" — the renderer now also emits
  `(fatal)` (and llr_23 was updated).
Recommendation (A): a one-statement text amendment (`[ (warning)| (fatal)]`,
each marker only for its severity, `meta.decision` citing A14), done inline by
the next orchestrator on the same branch, then `gmake validate-reqs` /
`trace-check`, then a quick Terra re-review of that text diff → closes the
W2-RJ line. (B) accept and carry it as a P2 text item.

## Q16 / Q17 / Q18 — ANSWERED (2026-10-09)

- A16 (Q16): A → W2-RC3 accepted (`74bda9f`), the W2-RC line is closed; the
  overflow policy stands (no slot left → every new category overflows,
  whatever its name). The reviewer's boundary cases (capacity 1 and 2, late
  literal and translated "Other options") ride with W2-RH as tests that pin
  the policy (packet `0f6c499` on `track2/w2-rc-help`).
- A17 (Q17): A → W2-RD5 (packet `1677341` on `track2/w2-rd-run-core`): every
  `Run` overload checks `Run_In_Progress` first, before any sink change; the
  rejection is a fixed, untranslated line on the outer run's stderr (no
  `Render`, no I18n); tests for the nested injected-sink Run and the raising
  translation callback.
- A18 (Q18): A → `llr_22_man_pages` amended inline by the orchestrator
  (`e89fc7a` on `track2/w2-rj-validation-fatal`: pattern
  ``[<id>: ]<sentence>[ (warning)| (fatal)]``, each marker only for its
  severity, `meta.decision` citing A18); validate-reqs and trace-check
  0 errors; Terra re-review of `c296a62..e89fc7a` (W2-RJ3) to close the
  W2-RJ line.

## W2-RH re-review (orchestrator, 2026-10-09) — ANSWERED (A19)

Q19 — W2-RH (`948dfca`, `596aa3e`, `de34314`, report `a7fd355` on
`track2/w2-rc-help`; T1/T2 red on base; CLI 1993/1993 x3 backends, e2e 28/28
both TERM, validate-reqs, trace-check green; no golden changed) got DO NOT
SHIP, 3 P1 + 1 P2 + 1 P3 (all verified by the orchestrator in the code). T7
and N4 (code order kept, texts fixed) PASS.
- W2RH-R1 (P1, T1 incomplete): the live legacy renderer
  (`help.adb` ~108-128, `Render_Allowed_Block`, reachable from public
  `Generate_Help`) still measures labels with `Length`.
- W2RH-R2 (P1, T2 incomplete): short-only OPTIONAL-value options return the
  hard-coded `-x[=<VALUE>]` (`help-builder.adb` ~389) without the
  repeatable / variadic suffix that the long form gets (`Opt_Tail`).
- W2RH-R3 (P1, A16 not met): `Max_Groups_Per_Section` is a compile-time
  Alire constant (default 16); the tests run only at 16 and exercise only the
  "overflow group already exists" branch. Untested: capacity 2 (creation of
  the overflow group after one normal group, ~240-251) and capacity 1 (the
  single normal group is RETITLED to the overflow title and flagged
  `Is_Overflow`, ~253-264).
- W2RH-R4 (P2, N2): the corrected comment hides that a public call with a null
  `Root_Cmd` (null dereference) or an unregistered `Command_Id`
  (`Get_Command` Pre / index) raises; the limited-view claim is true.
- W2RH-R5 (P3): `llr_17_env.20` text changed without a `meta.decision`
  citing A7.
Options for R3: (A) a test seam — the routing routine takes its group limit
as a parameter defaulting to `Max_Groups_Per_Section` (the `Group_List`
capacity stays the config constant), reachable from the test suite (private
child or body-visible test hook) → capacity 1 and 2 tested in the normal
suite, every backend, no config change; (B) two extra small test crates whose
`alire.toml` sets `Max_Groups_Per_Section` = 1 / = 2 — real configurations,
but each build recompiles `libs/cli` under another config (slow, the shared
objects churn between crates); (C) accept the default-capacity tests, carry
capacity 1 / 2 as a P2 note.
For R4: (a) `Root_Cmd : not null …` (expressible through the limited view)
+ the comment states that an unregistered `Command_Id` violates
`Get_Command`'s precondition (Assertion_Error); (b) comment only.
Recommendation: W2-RH2 = R1 + R2 + R5 + R3 option (A) + R4 option (a), same
branch, one attempt, then Terra.

- A19 (Q19, 2026-10-09): R3 → (A) test seam (group limit as a parameter
  defaulting to `Max_Groups_Per_Section`, capacities 1 and 2 tested in the
  normal suite); R4 → (a) `Root_Cmd : not null` + the comment states the
  unregistered-`Command_Id` precondition. With R1, R2, R5 → W2-RH2.

## W2-INT review (orchestrator, 2026-10-09) — ANSWERED (A20)

Q20 — the Terra review of `track2/w2-integration` (`482a8bd`) PASSES every
merge resolution (RA × RD `Run_With_Argv` / `Finalize_Run`, Outcome API at
every hook call site on both finalize paths, original exception preserved,
execution / prerequisites / Root_Command interactions, no elaboration cycle,
`.pot` fresh and complete) but is DO NOT SHIP on one P1:
- W2-INT-001 (P1, AoRTE): the fixed-capacity help IR is huge and the public
  legacy help API (`Help.Formatters.Format_Terminal`, legacy `Generate_Help`,
  by-value `Help_Template` / `Help_Config`) raises `Storage_Error` on a
  normal 8 MiB main-thread stack. Measured with /tmp probes, `ulimit -s 8192`:
  sizes (bytes) Help_Template / Help_Config / Help_Document —
  base `3810de6` (32 entries, 8 groups): standard and wide_wide 1.51 M each,
  vss 3.89 M each; HEAD (W2-RC defaults 128 entries, 16 groups): standard and
  wide_wide 12.07 M each, vss 30.98 M each. Legacy `Format_Terminal` at 8 MiB:
  base standard / wide_wide OK, vss Storage_Error (pre-existing); HEAD
  Storage_Error on all three. The production `--help` path is SAFE on all
  three (Root_Command heap-allocates `Help_Document`). Integration fix
  `d842caa` only raised the AUnit runner stack 64 → 512 MiB: it hides the
  defect in tests. Note: `Help_Document` itself is 12-31 MB and the public
  `Build_Help_Document` returns it by value — any application calling the
  public builder directly on its stack is at the same risk.
Options: (A) delete the legacy help surface now (reverses the A7 T7 "make
real" ruling; breaking changes are free pre-release; its tests go, including
the W2-RH2 R1 legacy test) + 8 MiB stack probes of the production `--help`
path on every backend + `Build_Help_Document` made heap-safe (returns an
access / limited handle, or becomes private to the framework); (B) keep the
legacy surface but reimplement it as an adapter on the heap-backed
Builder / Renderer pipeline with an indirect representation of
`Help_Template` / `Help_Config` (no by-value giant), same probes and
`Build_Help_Document` fix — larger; (C) revert the W2-RC capacity defaults to
32 / 8 — standard / wide_wide legacy safe again, VSS still overflows
(pre-existing), not AoRTE; (D) accept, document a stack requirement, P2.
Recommendation: (A).

- A20 (Q20, 2026-10-09): (A) → W2-RL: delete the legacy help surface now
  (reverses the A7 T7 ruling), 8 MiB stack probes of the production `--help`
  path on every backend, `Build_Help_Document` heap-safe (no giant by-value
  result on the caller's stack), revert the `d842caa` runner-stack bump when
  no longer needed.

## W2-RI re-review (orchestrator, 2026-10-09) — ANSWERED (A21)

Q21 — W2-RI (`5038ce5` + report `b2eb0fa` on `track2/w2-ri-outcomes`; 2052/2052
x3 backends, e2e 28/28, validate-reqs, trace-check green, proof error set
unchanged) got DO NOT SHIP, 1 P1 (verified by the orchestrator in the code).
PASS: prerequisite `Evaluation_Result` (discriminated, guarded accessors),
`Error_Msg` only on failures, every observable exit code unchanged (base /
head `Run_Core` mapping compared), mutable defaulted discriminants safe, N6
full-payload equality (equivalence relation), tests red on base, LLRs, proof.
- W2-RI-R1 (P1): the exit code is NOT tied to the status. `Execution_Result`
  carries an always-present public component `Requested_Code :
  Requested_Exit_Code (Present : Boolean)` and `Has_Exit_Code` is just
  `Requested_Code.Present` (`execution.ads` ~284-320): any client aggregate
  can build `Exec_No_Handler` WITH a code, or `Exec_Success` WITHOUT one, and
  `Exit_Code_Of` accepts it. The engine itself builds them correctly; the
  type does not enforce the invariant that `llr_1_cmd.19` and the migration
  note claim.
Options: (A) put the code in the variant part itself (code-bearing statuses:
Success, Prerequisite / Pre-hook / Handler / Middleware / Post-hook error;
none for No_Handler and the two Rejected), drop `Requested_Exit_Code`,
`Has_Exit_Code` becomes a function of `Status` — the type then cannot
represent an invalid state (small, same shape as `Parse_Result`); (B) make
`Execution_Result` private with constructors + accessors (more API churn);
(C) accept, P2.
Recommendation: (A) as W2-RI2.

- A21 (Q21, 2026-10-09): (A) → W2-RI2: the exit code lives in the variant part
  of `Execution_Result` for the code-bearing statuses only; `Requested_Exit_Code`
  removed; `Has_Exit_Code` is a function of `Status`.

## W2-RL re-review (orchestrator, 2026-10-09) — ANSWERED (A22)

Q22 — W2-RL (`152fe08`, `47a5961`, report `005af7d` + `fab9c42` on
`track2/w2-rl-legacy-help`; legacy help surface deleted, 39 legacy tests
removed with production coverage mapped, 8 MiB `--help` stack probe green on
5 backends, runner stack back to 64 MiB, gate green) got DO NOT SHIP, 2 P1 +
1 P2 + 1 P3. PASS: deletion in src / tests / examples, probe non-vacuous,
deleted-test coverage, `help_demo`, requirements, `.pot`.
- W2-RL-001 (P1): the three `Root_Command.Generate_Help` overloads leak the
  heap `Help_Document` when building, `I18n.Activate` or rendering raises (an
  application section renderer can raise) — no cleanup on the exception path.
- W2-RL-002 (P1, AoRTE): `Help_Document` is still a PUBLIC ordinary record of
  12.07 MB (standard) / 31 MB (vss); any application can write
  `Doc : Help_Document;` and overflow an 8 MiB stack; `Build_Help_Document
  (Document : in out)` and `Renderer.Render (Doc : in)` rely on GNAT passing a
  by-copy type by reference (true today — /tmp probe — but not guaranteed by
  the language). Only the framework and its tests use `Help_Document` /
  Builder / Renderer; applications only see `Help_Section` (754 KB, custom
  section renderers) and `Root_Command.Generate_Help`.
- W2-RL-003 (P2): docs still describe deleted units as live
  (`docs/architecture/03-building-blocks.md` 247 / 410, ADR-0011 121,
  tech specs `environment-variable-mapping.md`, `help-pipeline-redesign.md`).
- W2-RL-004 (P3): `help-builder.ads` header still says "pure function,
  produces a Help_Document value, no external effects".
Options for R2: (A) opaque owning handle — `Help_Document` becomes a small
private handle that owns the heap IR (allocated by the builder, freed by
finalization / explicit `Free`, exactly once), Builder / Renderer take the
handle, the IR full view is only reachable by the framework and an internal
test-seam child (like `Help.Builder.Test_Seam`) → a 12 MB object on a stack is
impossible by construction; public Builder / Renderer kept; (B) remove
Builder / Renderer / `Help_Document` from the public surface (private
children), only `Root_Command.Generate_Help` remains, tests through an
internal seam — same effort, less flexible; (C) keep the public type,
document heap-only, P2 / post-release item.
Recommendation: W2-RL2 = R1 (exception-safe free, factored helper, test with
a raising section renderer) + R2 option (A) + R3 + R4.

- A22 (Q22, 2026-10-09): R2 → (A) opaque owning handle; with R1, R3, R4 →
  W2-RL2.

## W2-RL2 re-review (orchestrator, 2026-10-09) — ANSWERED (A23)

Q23 — W2-RL2 (`df1ecfc`, `742996d`, report `4ac2109`; `Help_Document` is now a
64-bit `limited private` owning handle, one exception-safe
`Generate_Help_Core`, live-document counter tests, 8 MiB probes for
`Run --help` and the Builder / Renderer handle API, 2014 x5, e2e green) got
DO NOT SHIP, 1 P1 + 2 P2. PASS: handle, ownership (idempotent `Free`, no
aliasing, no use-after-free), exception release, probes, migrated tests,
LLRs, gate.
- W2-RL-005 (P1): the bulk IR is still publicly declarable — `Section_Vector`
  (public subtype of the formal vector of public `Help_Section`):
  `S : Help.Section_Vector (Help.Max_Sections);` is 12.07 MB (standard) /
  30.98 MB (vss) → overflows 8 MiB. Also: `Help.Test_Seam` is a public,
  shipped child — any application can `with` it (it hands out an access to the
  full section vector and a global live counter).
- Side note (no finding id): `Renderer.Render` on an unbuilt / freed handle
  raises `Constraint_Error` (null dereference) — defined, but no documented
  precondition.
- W2-RL-006 (P2): `docs/tech-specs/enum-value-descriptions.md` (~79, 278,
  442, 532, 554) still gives present-tense instructions on the deleted
  `Format_Argument` / `Format_Option_Or_Flag`.
- W2-RL-007 (P2): the custom-renderer contract passes `Help_Section`
  (754 KB / 1.9 MB vss) and `Help.Layout` passes `Definition_List` by value —
  by-reference is GNAT behavior, not a language guarantee; acceptable as P2
  only if recorded durably (known-issues / backlog), post-release fix.
Options: (A) W2-RL3 — `Section_Vector` and its vector instance move to the
private part of `Help` (only the handle and `Help_Section` stay public); the
test seam moves OUT of the shipped library into the test project as a child
unit compiled from `libs/cli/tests/src` (a child unit in another project still
sees the parent's private part — not shippable, not `with`-able by
applications); public probe proving an application cannot declare a
document-sized object; `Is_Built (Handle)` precondition on Render; fix
W2-RL-006; record W2-RL-007 in `docs/known-issues.md` as a post-release item;
(B) accept: the framework no longer forces any large object onto the stack;
an application declaring a 12 MB object itself is its own choice; record
W2-RL-005 and W2-RL-007 as P2, fix only the docs and the Render precondition.
Recommendation: (A).

- A23 (Q23, 2026-10-10): (A) → W2-RL3 (packet `46a114d` on
  `track2/w2-rl-legacy-help`; also moves the W2-RH2 `Help.Builder.Test_Seam`
  out of the shipped library). Human rationale: "invalid states impossible"
  design philosophy + CONOPS 7.1 signed; consistency with A22; the seam hole is
  closed by the child-unit-in-test-project technique. Post-consent decisions
  already validated by the human: handle disposition, debug output changes,
  signature changes.
- Human finding folded into W2-RL3 (validated by the orchestrator in the
  code): `Render_Entries_With_Annotations` (`help-renderer.adb` ~944-998)
  allocates `new Definition_List (Max_Entries_Per_Section)` through a local
  access type and never frees it — a leak on every entries section / group
  render; fix + live-object tests (`Live_Help_Documents` pattern). Plus one
  look at the per-iteration 754 KB `Help_Section` copies of the renderer's
  `Section_Vectors.Element` loops.
- Human-scheduled DESIGN EPISODE (after W2 closes and its merge gate passes,
  BEFORE W3): architecture task → tech-spec amendment + ADR for a help
  custom-renderer contract v2. Option B, pull facade à la picocli: the callback
  receives the `Help_Document` handle + `Section_Kind` and pulls content
  through SPARK traversal-function accessors, copies never exceed ~8 KB;
  optionally composed with streaming emission into an `aliased in out
  Terminal` sink (Run-injected-sinks pattern; `Terminal_Buffer` is the
  styled-ready path). Evidence: cross-framework survey — none of clap, cobra,
  click, picocli, optparse-applicative passes a full section by value to an
  extension; the two converging patterns are facade-over-live-model and
  incremental emission. Goal: replace the W2-RL-007 known issue with a real
  contract before release (pre-release breaking is free; W3's test audit must
  target the final API shape). HUMAN GATE on the ADR before implementation.
  Root causes for the record: inline bounded formal vectors nested in value
  records (32768 Annotations inline-encoded), discriminated records paying the
  heaviest variant, the backend x16 factor multiplying through nesting,
  by-value contracts, shipped test seams.

## W2-RL3 re-review (orchestrator, 2026-10-10) — ANSWERED (A24)

Q24 — W2-RL3 (`4c6566b`, `0cbb87b`, `46549e4`, report `2f5f919`; 2018 x5,
e2e green) got DO NOT SHIP, 1 P1 — everything else PASSES (Terra re-ran the
public-API probes in /tmp: `Section_Vector` not visible, seam file not found,
positive build OK; merged-list release exactly once incl. exceptions, counter
private; three `Constant_Reference` loops, no alias / lifetime risk;
`Is_Built` lifecycle; docs and KI-040 accurate; standard suite 2018/2018).
- W2-RL3-001 (P1, gate wiring): the compile probes
  (`libs/cli/tests/scripts/check_help_surface.sh`, `tests/probe_help_surface`,
  one positive + two negative) are MANUAL ONLY — not called by
  `run-all-backends.sh`, `gmake test` or any gate; a future re-exposure of
  `Section_Vector` or a shipped seam would pass the normal gate.
Options: (A) a tiny W2-RL4: `run-all-backends.sh` calls
`check_help_surface.sh <backend>` after each successful AUnit run (positive and
both negatives mandatory), so the five-backend gate enforces it; re-run
`run-all-backends.sh`; quick Terra check; (B) accept, P2.
Recommendation: (A).

- A24 (Q24, 2026-10-10): (A) → W2-RL4, done inline by the orchestrator:
  `run_backend` in `libs/cli/tests/scripts/run-all-backends.sh` calls
  `check_help_surface.sh <backend>` after each successful AUnit run (positive
  probe + both negative probes mandatory); full five-backend run, then a quick
  Terra check.

## W3 shape (orchestrator, 2026-10-10) — ANSWERED (A25)

Q25 — W3 is the test-quality audit of `libs/cli/tests/src/` (173 files, ~74k lines, 6.5× the
W2 scope). Options: census + slices; full whole-scope review by the three reviewers; census
only, then decide.
- A25 (human, 2026-10-11): census + slices — phase 1 a mechanical census by codeur-pi
  (`W3-census-packet.md`), phase 2 three reviewers (Terra correctness, Sol edge cases, Opus
  integrity lead) each on one third of the files, guided by the census; then triage and the
  human P2/P3 gate as usual.

## W3 gate (orchestrator, 2026-10-11) — ANSWERED (A26, A27)

Q26 — W3 triage (`W3-triage.md` `2571ca2` on `track2/w3-review`): 5 P1 (T3-C1..C5, remediation
now) and 10 P2 + 1 P3 (T3-N1..N11). Which P2/P3 to take? Q27 — T3-C2: the "no regex operation"
rule (llr_10_constrained_strings.6, must) is an `Assert (True)`; replace it by a negative compile
probe or move the statement to review verification?
- A26 (human, 2026-10-11): take ALL (N1-N11), folded into the batches that already touch those
  files (W3-RC, W3-RD) plus two P2 batches (W3-RF help, W3-RG providers / env).
- A27 (human, 2026-10-11): negative compile probe (a program calling a regex operation on the
  string `Constraint_Builder` must be rejected by the compiler, on every backend through
  `run-all-backends.sh`); llr_10_constrained_strings.6 keeps `verification: test`.

## W3 remediation round (orchestrator, 2026-10-11) — ANSWERED (A28-A31)

Facts: RA, RB, RD shipped. Code defects found by the W3 test batches (verified by Terra):
RC/N2 `Last_Wins` replaced value converted but never validated (llr_8_parse.32/.34;
`root_command.adb` ~4459-4464 Reset, ~6486-6496 only validator call); RE 28 `Config` fields
not consumed (unreferenced, translated-branch-only, or frozen at elaboration: layout numbers,
`Prefix_Usage` / `Tag_*`, `Annotation_*`, `Msg_*`, `Max_*` thresholds, `Max_Completion_Items`,
`Builtin_*_Long`; llr_19_config.3/.5/.6/.7/.8/.9/.11); RF `With_Help_Hint` a no-op
(`Build_Error_Buffer` never reads `Show_Help_Hint`). Re-review residuals (tests only): RG-01/02/03,
RE R1/R2/R3, RRF-1, RC-R1 (`---invalid` unspecified), RRF-2 (63 blanket llr_12_help.9/.10 tags),
RRF-3 (`positional_args_demo` shell-integration test fails in a fresh worktree).
- A28 (human, 2026-10-11): fix the CODE for `Last_Wins` (validate every occurrence before the
  reset); llr_8_parse.32/.34 unchanged; the excluded test becomes the evidence.
- A29 (human): `Config` — design first: an architecture task decides field by field (wire vs
  remove, e.g. strings duplicating the i18n catalogue), tech-spec amendment + ADR + LLR
  amendments, HUMAN GATE before implementation; inserted before W3 closes.
- A30 (human): delete `With_Help_Hint` / `Show_Help_Hint` and their test (migration note).
- A31 (human): apply every test-only recommendation (RG2, RE2, RF2 width helper, `---invalid`
  kept as a TAG-GAP regression, the 63 tags to R2, investigate the `positional_args_demo`
  fragility).

## W3 follow-ups (orchestrator, 2026-10-11) — ANSWERED (A32, A33)

- W3-RE2 `0257165` re-review: one P2 (duplicate `@relation(FUNC-CONF-051)` added) — removed
  inline by the orchestrator (`22aa75b`, trace-check 0 errors); W3-RE line done.
- Q32 — W3-RG2 found a second code defect: a provider value that converts but fails a validator
  is reported without the provider's Name (llr_20_shell.15 requires provider Name + argument
  long name; `root_command.adb` ~3389-3404 vs the conversion path ~4744-4758).
  A32 (human): fix the CODE (W3-RG3), LLR unchanged.
- Q33 — config-v2 design gate (ADR-0037 "retire Aclida.Defaults.Config", spec
  `docs/tech-specs/config-v2.md`, `0c7c250` on `track2/config-v2`): Q1 per-root vs slimmed
  global; Q2 built-in names; Q3 Compose_Identity; Q4 Terminal_Width; Q5 Max_Completion_Items.
  A33 (human): Q1 A per-root records; Q2 read the real built-in flags; Q3-Q5 as recommended
  (add Compose_Identity, Terminal_Width process-wide, remove Max_Completion_Items); ADR-0037
  APPROVED, and `Help_Styles` brought INTO the same feature (consistent with Q1 A).

## W3-RC2 re-review (orchestrator, 2026-10-11) — ANSWERED (A34)

Q34 — W3-RC2 (`ba2845a`, Last_Wins validates replaced values) re-review DO NOT SHIP:
RC2-001 (P1) the new pre-reset `Args.Validate` lacks the `Run_Conversion_Failed` guard of step
7.6d (a partly-converted earlier occurrence can get a second `invalid-value`); RC2-002 (P1) it
adds a new instance of validation failure signalled by a caught `Constraint_Error`
(exception-as-control-flow, CONOPS §7.1; same pattern as step 7.6d and the typed `Validate`
overrides — the Track 3 X3 item); RC2-003 (P2) no positive custom-validator case.
- A34 (human, 2026-10-11): REFACTOR NOW — validation returns an explicit result consumed by
  both step 7.4 (Last_Wins) and step 7.6d; the typed `Validate` overrides stop raising
  `Constraint_Error` for a validation failure; genuinely unexpected exceptions still
  propagate. Plus RC2-001 guard + regression test and RC2-003 positive test (W3-RC3). The
  conversion channel (also `Constraint_Error`-based) stays for Track 3 X3.

## R2 result (orchestrator, 2026-10-11) — ANSWERED (A35)

Q35 — R2 (`2fc77db` + report `f7fdc7b`, comment-only, gmake test = base, trace-check 0, no LLR
lost evidence) moved 823 routines from banner tags to routine level by COPYING the banner's tag
set, without checking what each routine exercises (only `aclida_root_command_tests.adb` and
`aclida_concrete_conditions_effects_tests.adb` really narrowed): the metric looks precise, the
evidence is not.
- A35 (human, 2026-10-11): real narrowing — keep the two genuinely narrowed files, revert the
  banner copies to the honest banner state, then an R2b batch narrows routine by routine in
  parallel groups, each re-reviewed by Terra on a sample of tags.

## R2b sample reviews (orchestrator, 2026-10-11) — ANSWERED (A36, A37)

Q36/Q37 — the four R2b groups (A `bea3bf0`, B `4face42`, C `f022ac2`, D `f5c8ae4`) all got DO NOT
SHIP from their Terra sample reviews: no banner copying any more, but 10-20 % of the sampled tags
too broad or wrong (A: quoted-word tests on llr_8_parse.1, resolution tests on .7; B: empty input
on llr_8_parse.1, factory tests on .13 / .15; C: weak tags kept "to avoid dropping the last
evidence" on llr_17_env.12/.13/.16/.17/.25 and llr_9_val.8; D: ordinary middleware on
llr_1_cmd.17, Get_Type_Info on llr_21_command_ir_json_dump.22, one backend on
llr_7_exit_codes.12, byte-only Unicode checks on llr_12_help.15). Correcting them honestly leaves
several LLRs with NO test (trace-check requires complete coverage).
- A36 (human, 2026-10-11): an R2c pass per group by a STRONGER model (not codeur-pi) applying the
  findings AND re-auditing EVERY routine of the group, then a new Terra sample.
- A37 (human): write the missing tests (a targeted test batch R2-T after R2c, W3 rule: a failing
  new test = code defect reported; llr_7_exit_codes.12 needs a cross-backend comparison, to be
  checked in run-all-backends).

## R2c results (orchestrator, 2026-10-11) — ANSWERED (A38-A41)

R2c (Opus full re-audit) samples: C SHIPS (0/32 wrong), D SHIPS (0/34); A 30/30 precise on its
own files but llr_8_parse.7's only remaining carriers (25 routines of
`aclida_delimiter_dispatch_tests.adb`, outside the four groups) do not create the
sub-command-vs-positional conflict; B 3/30 wrong (two completion tests on llr_20_shell.28, an enum
count on llr_3_hooks.4) — sent back to the R2c-B worker. Statements left with no honest test:
llr_8_parse.15, llr_20_shell.32, llr_21_command_ir_json_dump.10 (B); llr_17_env.12/.13/.16/.17/.25
(C); llr_6_execution_context_narrow.4/.11, llr_7_exit_codes.12 (D); llr_8_parse.7 (A finding).
Suspected code defect: `Split_By_Delimiter ("")` returns no value vs llr_8_parse.49.
Orchestrator rulings: B's 3 tags fixed by its worker; delimiter_dispatch .7 tags and the .49 check
go to R2-T; llr_20_shell.34 text amended (it never describes the detection it is implemented by).
- A38 (human, 2026-10-11): `--version` is ROOT-ONLY — amend llr_8_parse.15 (`--help` global,
  `--version` root-only, matching the code and llr_21_command_ir_json_dump.18/.20); R2-T tests
  user-declared root global flags and `--help` before / after nested subcommands.
- A39 (human): llr_20_shell.32 — ADD the API: application-registered shell backends; a new feature
  (design episode: architecture → ADR, human gate → chain), scheduled after R2.
- A40 (human): llr_6_execution_context_narrow.4 — negative compile probe (removed
  `Get_Option (Ctx, Name)` must not compile), run by run-all-backends, trace tag on a companion
  AUnit test (A6 precedent).
- A41 (human): extend R2 with a SAMPLED audit (Terra) of the routine-level tags of the files
  outside the four groups (config-v2 files excluded); only files above 5 % wrong get a full
  Opus R2c pass.
- A42 (human, 2026-10-11 22:15): sub-agents are Paseo agents on Pi + DeepSeek V4.1 Flash
  (codeur-pi, thinking medium) — NOT claude/* providers (Opus / Fable). Supersedes the
  "stronger model" choice of A36 for R2c and the Fable prove worker. The five claude agents
  (prove 0b1cdd85, R2-T 99cccaca, R2c-E/F/G) were archived (their orphan prover run stopped) and
  relaunched on codeur-pi: prove eb574a62, R2-T bef79e6b, R2c-E e4ce6d93, R2c-F c290af9d,
  R2c-G 5a1f349b (same worktrees; partial uncommitted edits handed over for critical review).
  Terra stays the independent reviewer.
- A43 (human, 2026-10-11): R2c-F re-review flagged 2 "unit-level" kept tags
  (`Test_Effective_Root_Default_Resolves_To_Root` → llr_8_parse.33: resolution function only, not
  the Root_Command setter; `Test_Consistent_Value_Surface` → llr_8_parse.46 / llr_12_help.19: the
  consistency predicate guarding declaration, not the factory rejection itself). ACCEPTED: a test
  that asserts one clause the statement states is valid evidence (R2 rule 1); F merged.
- A44 (human, 2026-10-11): CODE DEFECT llr_8_parse.49 — `Aclida.CLI.Arity.Split_By_Char`
  (arity.adb:402) returns 0 values for "" (so `Split_By_Delimiter` / `Parse_And_Validate` too);
  the user path `--tags=` (Arguments.Split_Option_Value) already yields one empty value; no other
  library caller. FIX THE CODE: "" splits into one empty value; the R2-T test kept aside enters
  the commit. Done on `track2/r2-t` by the R2-T worker after the P2 re-review, full gate + Terra
  review of the fix diff. (Not chosen: unify the two split implementations; amend the statement.)
- A45 (human, 2026-10-11): R2-T re-review failed (validator "no identity" check only rejects
  `name` / `identity`; an `"id"` member would pass). SECOND ATTEMPT with an exact prescription:
  the `validators` object has exactly one member `"count": 1`; absent object fails cleanly. Done
  with the A44 Arity fix by the R2-T worker, then a fresh Terra re-review of the diff.
- A46 (human, 2026-10-12): R2-T2 CODE DEFECTS, Terra-confirmed (statement text unambiguous) —
  FIX THE CODE for all three: llr_17_env.21 (env help left column lacks `<NAME>` / `[TYPE]`,
  help-builder.adb:1308), llr_17_env.22 (opt-in option-bound reserved category renders last, not
  first; no public reposition / hide surface — builder.adb:1240-1252, Sort_Groups_In_Place),
  llr_17_env.24 (sensitive entity help leaks the clear-text default, builder.adb:520-530 — secret
  leak). Orchestrator sequencing: config-v2 rewrites help-builder and root_command.ads, so the
  fixes run on a branch off `track2/w2-integration` AFTER config-v2 and R2 merge; the R2-T2
  kept-aside tests (verbatim in R2-T2-report.md) enter that commit. A new public reposition / hide
  API for .22 goes through the ads human checkpoint.
- A47 (human, 2026-10-12): R2-T2 re-review failed on llr_17_env.23 (routines not asserting name AND
  reason; dump is not an error surface; validator route uncovered) — THIRD attempt on the tests
  (non-validator paths: value absent + exact name + exact reason; dump retagged; validator-route
  test kept aside for the fix batch).
- A48 (human): CODE DEFECT llr_17_env.23 — a sensitive option-bound env value leaks through the
  application validator's own message (root_command.adb:6551 publishes Get_Message verbatim).
  FIX: for a sensitive source the validation diagnostic is GENERIC ("value of <VAR> rejected by
  validation"), never the validator's text.
- A49 (human): CODE DEFECT llr_17_env.26 — validators attached to a standalone
  Environment_Variable never run (Bind_Env_Entities converts but never calls Validate; the
  Validate loop only walks Custom_Args, root_command.adb:6340). FIX THE CODE: run them in the
  binding phase with the validation diagnostics (+ A48 masking).
- ENV fix batch (after config-v2 + R2 merge, branch off integration): A46 (.21/.22/.24) + A48 + A49,
  with the kept-aside tests from R2-T2-report.md.
- A50 (human, 2026-10-12): config-v2 re-review SHIPS (F1/F2 proved; 4 unproved only in the
  third-party Damerau-Levenshtein generic) with a non-blocking P1: Compose_Identity's
  representational-limit fallback (return the template unchanged) is not stated by
  llr_16_i18n.7. AMEND llr_16_i18n.7 (+ spec comment, meta.decision A50), THEN MERGE config-v2
  into `track2/w2-integration` with the full gate.
- A51 (human, 2026-10-12): R2-T2 re-review 2 — committed tests OK (four .23 routines prove value
  absent + exact name + exact reason; none: retags true); the kept-aside A49 test (report text)
  not ready (does not reject the validator's REJECT-MARKER text; plain half does not prove this
  validator produced the failure). FOURTH attempt before merge, report text only, then a fresh
  Terra re-review.
- A52 (human, 2026-10-12): R2c-H re-review — `Test_Unknown_Option_Multiple_Suggestions` cites
  llr_9_val.5 while asserting only "≥ 2 suggestions" + plural prefix. STRENGTHEN THE TESTS, as
  several focused routines (exact count cap, exact candidates in distance-then-name order,
  length-derived distance limit, case-insensitive match, dedup); failing one = CODE DEFECT.
- A53 (human, 2026-10-12): R2c-H re-review 2 — `Test_Suggest_Order_Distance_Then_Name` never
  exercises the name tie-break among equal-distance candidates; ONE more targeted attempt (equal-
  distance candidates in non-alphabetical order, exact ordered list, mutation-checked).
- A54 (human, 2026-10-12, interface checkpoint): llr_17_env.22 PART B — ADOPT the worker's API as
  proposed (ENV-FIX-report.md): Set/Get_Option_Env_Category_Display_Priority,
  Set/Is_Option_Env_Category_Pinned_First (default True), Set/Is_Option_Env_Category_Hidden
  (default False), per-root storage (ADR-0037). (Not chosen: single priority knob; no API +
  statement amendment.)
- ENV-FIX review (Terra) DO NOT SHIP, 2 P0: .24 sensitive env help still shows allowed-values /
  delimiter / deprecation annotations; .26 default-resolved standalone env values bypass custom
  validators → sent back (one attempt) together with the A54 implementation.
- A55 (human, 2026-10-12): ENV-FIX re-review SHIPS with a P2 (identity-only help mask also applied,
  incompletely, to sensitive OPTIONS bound to an env variable — beyond llr_17_env.24). EXTEND THE
  REQUIREMENT: amend .24 (or add a statement) to cover sensitive option-bound env values in help,
  make the mask complete for both shapes, tests; then re-review and merge.
- A56 (human, 2026-10-12): ENV-FIX re-review 2 SHIPS with 2 P2 — FIX then merge: split the A55
  clause out of llr_17_env.24 into a new statement (RS.3 / W-RS3), add a sensitive env-bound FLAG
  help test.
- A57 (human, 2026-10-12): ENV-FIX re-review 3 SHIPS; remaining P2 (flag help shows no explicit
  required/optional status vs llr_17_env.34 "display only …") read as a cap on what may appear,
  not a mandate — MERGE NOW, carry as P3 follow-up.
- A58 (human, 2026-10-12): W4 starts NOW in parallel with A39, reviewers Terra + Sol + Opus (Opus
  reusable as a reviewer). Review workspace `track2-w4-review` (wks_748f684fb4d3e613, branch
  `track2/w4-review` off `0a66e1f`), scope + packet `f7329ea` (S1 build/CI Terra, S2 scripts/tools
  Sol, S3 examples Opus).
- A59 (human, 2026-10-12): A39 shell-backends design gate — six decisions, ADR-0038 and the nine ★
  recommendations (tech spec §12) APPROVED.
- A60 (human): W4 C1 — CI FULL PARITY (siblings at pinned commits, 5 backends, all crates, e2e
  both TERM, trace-check, coverage, report, flow baseline).
- A61 (human): W4 C4 — `-gnatwe` everywhere; the test crates disable only `-gnatyc` (keeps the
  `--@covers` form and the tracer).
- A62 (human): W4 P2/P3 — take all: C8-C9 scripts, C10-C15 examples honesty, C16-C20 cleanup.
  Remediation packet `6386a7a` (track2/w4-review): RA, RB, RC, RD in parallel; RE1 / RE2 after RC.
- A63 (human): A39 LLR gate — llr_20_shell.32/.34/.39-.49 APPROVED; .40 reworded to "no
  operation that removes or replaces a registered backend" (no removal API, design Q1).
- A64 (human, 2026-10-12): W4-RD re-review failed (P1 coupling gate passes on a directory named
  *.ali / grep status 2; P2 format_code.sh hides find/sort failures) — second targeted attempt.
- A65 (human): W4-RA sibling pins — the human PUBLISHES anystring 648d2cf (Heziode/anystring) and
  makes umwi b7b0e10 reachable; then CI pins plain public commits (drop the anystring patch and the
  umwi refs/pull/1/head workaround). Pending the human's publication.
- A66 (human, 2026-10-12): W4-RD re-review 2 failed (GPR find lacks -type f; no trap for temp
  files) — third attempt (two lines).
- A67 (human): A39 ads interface checkpoint — public API (Backend, Registry, Builtins,
  Root_Command, Detect, Install; commit e9b9845) VALIDATED.
- A68 (human): A39 blueprint P6 OVERRULED — the registry-aware selector rejects an unknown shell
  name through a RESULT channel now (no exception); the rest of the conversion stays on its
  current channel until X3. The ads worker designs the minimal non-exception path (e.g. a
  dispatching Accepts_Value query consulted by the parser, identical invalid-value + did-you-mean
  bytes) → second interface checkpoint before test-generation.
- A69 (human, 2026-10-12): W4-RB tracer — no committed (platform-specific) lock; EXACT `=version`
  pins for every dependency of the tracer solution in its manifest + a drift check.
- A70 (human): coverage policy — RATCHET on a committed baseline (overall stmt+mcdc % must not drop,
  per-file violations must not grow; `make coverage-baseline-update` only improves); 95 % stays a
  documented target. Also fix check_coverage.py to check the complete source inventory.
- A71 (human): A39 interface checkpoint 2 — `Abstract_Argument.Rejection_Message` (non-raising
  rejection, identical invalid-value + did-you-mean) VALIDATED; test-generation next.
- A72 (human, 2026-10-12): W4-RB re-review 2 failed (drift check accepts unlisted system-origin
  deps; RESET=0 accepted) — third targeted attempt: named allow-list for system deps (no version),
  RESET only when exactly 1.
- A73 (human, 2026-10-12): W4-RB re-review 3 failed (solver-output parser silently skips
  unexpected lines in the solution section) — fourth attempt, one rule: unrecognised lines fail.
- A74 (human, 2026-10-12): W4-RB re-review 4 failed (heading-like line ends the solution section)
  — fifth attempt: structured alr output if available, else the exact `Dependencies (graph):`
  terminator only.
- A75 (human, 2026-10-12): A39 example API checkpoint (custom_shell; usability notes: per-spec
  overriding redeclarations are normal Ada; Completion_Result not tagged → no prefixed
  Item_Count, pre-existing, noted for later) — VALIDATED; implementation launched.
- A76 (human, 2026-10-12): W4-RB last strict attempt (origin allowlist + canonical grammar), then
  merge whatever remains → done `d2707e2`, merged into integration `d98e132`.
- A77 (human): A39 contradictory tests — the two .42 routines start from an empty registry
  (`e112c5b`); implementation resumed.
- A78 (human): W4-RE1 re-review P2 (git_like_app empty-message golden lacks span / exit 2) —
  second targeted attempt.
- A79 (human): LIBRARY DEFECT — value-provider `Sensitive` never propagated
  (Bind_Config_Providers, root_command.adb ~4970-5007): FIX NOW (batch PROV-SENS, branch
  `track2/prov-sens` off `d1372c9`; LLR cited or added with meta.decision A79).
- A80 (human, 2026-10-12): PROV-SENS review P0 (llr_20_shell.14 promoted to test while a Failed
  lookup cannot be marked sensitive) — EXTEND THE API NOW (Lookup_Result / Make_Failed
  sensitivity; interface checkpoint before implementing); P1 (provider sensitivity not reset
  between runs) and P2 (raw value absence assertion) fixed in the same round.
- A81 (human): A39 implementation STOP Q2 — approve the three test/example-side fixes (Q2a
  allocator qualifier, Q2b first no-op Run before the IR dumps, Q2c format of the A39 test /
  example sources).
- A82 (human, 2026-10-13): PROV-SENS interface checkpoint — Lookup_Result sensitivity for every
  status, Make_Failed (Error; Sensitive), Is_Sensitive without Pre, sensitive Failed suppresses the
  provider-error note — APPROVED; implement + tests, then split llr_20_shell.14 if help/log stay
  review-only. (P1 run-scoped provider sensitivity and P2 fixed in `4879a2a`.)
- A83 (human, 2026-10-13): PROV-SENS re-review SHIPS with 2 P2 test-strength findings —
  strengthened (`04d20bc`, mutation-proven; re-review 2 SHIPS).
- A84 (human): CODE DEFECT P1 (Terra-confirmed) — a declared-sensitive argument with a CLI-sourced
  value leaks the validator text / raw value (sensitive generic path covers env + provider only,
  root_command.adb ~6741-6771; violates llr_20_shell.14) — FIX IN PROV-SENS: mask for every source
  when the argument is effectively sensitive; enumerate every raw-value diagnostic path.
- A85 (human, 2026-10-13): A39 feature review — P1 requirement conflict (.45 "list when no
  positional" vs .34 detection) → AMEND .45 (list when no positional AND detection recognises no
  backend); fix the P2 IR test; record the post-A67 refinements (access constant, Pre'Class) and the
  known proof limitations in ADR-0038 + tech spec.
- A86 (human): PROV-SENS re-review 3 — sensitive values leak through the argv excerpt that every span
  re-renders, and the A84 span suppression conflicts with llr_15_diagnostics.7 → REDACT IN THE
  EXCERPT (fixed marker, spans kept and aligned), revert the span suppression, add the clause to
  llr_15_diagnostics, full-diagnostic byte-identity test for non-sensitive options.
- A87 (human, 2026-10-13): A39 re-review P2 — assert the full built-in listing order (`a6ceadc`);
  re-review 2 APPROVED. A88 (human): MERGE A39 into integration → `ced97e7` (conflicts in the
  examples aggregate / README / AGENTS resolved by hand: 26 examples incl. custom_shell).
- A89 (human, 2026-10-13): PROV-SENS re-review 4 — P1-a pre-bind parser diagnostics render the
  secret before redaction (redact declared-sensitive value tokens from the token stream); P1-b the
  excerpt layout uses code points, not display width (pre-existing renderer defect made visible by
  llr_15_diagnostics.14) — FIX BOTH IN PROV-SENS (display width via the existing umwi facility).
- A90 (human, 2026-10-13): after the A39 + W4-RC2 merges, `gmake report` compiles again but FAILS
  the coverage ratchet (new A39 units 0 → 17 / 6 / 4 violations, install.adb 5 → 18,
  constrained-enumerations.adb 136 → 153 unexplained) — run the A39 COVERAGE TASK (real tests,
  justified exemptions only, explain the enumerations growth), never reset the baseline.
- A91 (human, 2026-10-13): PROV-SENS re-review 5 (argv scan duplicates the parser and leaks;
  stage-2 width clipping can raise on combining input; positional + test-matrix gaps) — THE PARSER
  RECORDS value-token attribution itself (single source of truth, incremental, conservative
  redaction of unparsed tokens when a sensitive argument is in scope); fix the width clipping
  (AoRTE); full test matrix; amend llr_15_diagnostics.14.
- A92 (human, 2026-10-13): PROV-SENS re-review 6 (sensitive positional across subcommand scope;
  fallback allowlist leaks values spelled like known options) — LAST simplified attempt: redact
  everything after the abort token when any argument is sensitive (no allowlist), scope-aware
  positional mapping, missing tests; then MERGE whatever remains, residuals → KI.
- A93 (human, 2026-10-13): siblings published — umwi pinned at mosteo/umwi 9b9bd64ddf66… (not
  b7b0e10), anystring at adarium-labs/anystring 648d2cfd9935…; W4-RA swaps to plain public pins
  (drops the anystring patch and the umwi PR-ref workaround) and checks the umwi b7b0e10 → 9b9bd64
  delta against the whole project.
- A94 (human, 2026-10-13): W4-RA re-review 2 P1 (warm CI cache skips the fetch, so a pin unreachable
  from its public remote still passes) — fix: fetch every run + verify the pin is contained in a
  fetched public ref.
- A95 (human, 2026-10-13): PROV-SENS coverage re-review — 3 test-strength P1 (excerpt / span
  assertions, one inexact tag, missing default-source note) — LAST targeted pass, then MERGE
  whatever remains (leftovers → the later weak-test batch). State before it: integration sync
  SHIPS, KI-041 added, coverage 82.37 % (4 reachable exemptions replaced by public-API tests).

## Housekeeping (orchestrator, 2026-10-14) — no new decision

Run-state corrections, no decision changed:
- The seven `— OPEN` headers left from 2026-10-08 now name the answer that closed them: Q8,
  Q9, Q10, Q11 → A8; Q13 → A13; Q14 → A14; Q15 → A15. The question text itself is unchanged.
- The Q16 assessment cited "A10". Track 2 has no A9, A10 or A11; Q10 was answered by A8. The
  reference now reads "A8 (answer to Q10)". (The "A10" in the HANDOFF config-v2 lines is
  config-v2's own `workflow/config-v2/questions.md` A10, a different namespace: see the
  numbering rule in HANDOFF.)
- Carried items allocated to named queues (`plan.md` § Queues): W1 N1/N3/N5/N6, the W3 weak-test
  batch, the `--help`-over-validation LLR gap, RRA3-F1, W-RS3 (`llr_1_cmd.17`). RRG-F1 is CLOSED:
  it was fixed by W2-RJ `198e7ef` (comment corrected, non-overriding conditions default to
  `To_String`), checked on integration `28b7624`.
- llr_20_shell.32: covered by A39 with no de-facto waiver. Five `--@covers` routines in
  `aclida_shell_backend_tests.adb`; `requirements/trace_waivers.yaml` waives only CONOPS leaves
  7.3, 7.4 and 8.1. `gmake trace-check` re-run by the orchestrator on `28b7624`: 0 errors,
  0 warnings. `gmake validate-reqs`: 0 errors, 1 warning (W-RS3 `llr_1_cmd.17`).
