# W1 triage — parsing core (libs/common + cli parsing) @ 193bce1

Reviewers (all `ok`, fresh contexts, worktree left clean):

| Reviewer | Verdict | P0 | P1 | P2 | P3 | Raw report |
|---|---|---|---|---|---|---|
| pi/gpt-5.6-terra (correctness) | DO NOT SHIP (3) | 3 | 0 | 0 | 0 | `W1-review-terra.json` |
| codex/gpt-6.1-sol (logic/edges) | DO NOT SHIP (4) | 0 | 4 | 1 | 0 | `W1-review-sol.json` |
| claude/claude-opus-5-5 (API) | DO NOT SHIP (4) | 0 | 4 | 6 | 7 | `W1-review-opus.json` |

Merge script (`review-orchestrator.mjs merge` + `triage`, severity map
P0→critical, P1→high, P2→medium, P3→low; inputs in `orchestrator-input/`):
25 raw findings, 25 unique by its strict title rule (no textual duplicate),
buckets blocking 10 / needs_attention 8 / monitor 7. The script's dedupe is
textual only; the clusters below group findings about the SAME defect by hand,
keeping each reviewer's id, priority and confidence (none dropped). A cluster
takes its highest priority.

## Blocking — P0/P1 → remediation now (no human gate)

| Cluster | Defect | Findings (reviewer:id priority/confidence) | Batch |
|---|---|---|---|
| B1 | Lexer appends tokens to the bounded `Max_Tokens` vector without a capacity check (string `Tokenize` and production `Tokenize_Args_Leveled`, incl. long short-option clusters) → run-time failure on caller input (AoRTE) | terra:F1 P0/high; opus:F1 P1/high | W1-RA |
| B2 | Parse tree hard-coded `Max_Nodes = 500` (< `Max_Tokens` default 1000, max 10000); parser adds nodes without capacity check → ~495 positionals violate `Process_Token`/`Add_*` Pre | terra:F2 P0/high; opus:F2 P1/high | W1-RA |
| B3 | Collector mode calls `Add_Unknown` past `MAX_UNKNOWN_PARAMETERS` (64) → Pre violation on the 65th unknown option | terra:F3 P0/high; opus:F3 P1/high (corroborated) | W1-RA |
| B4 | `To_Integer`/`To_Long_Integer`/`To_Long_Long_Integer` reject in-range values Vaton returns as `Big_Integer` (19+ digits, e.g. `Long_Long_Integer'Last`) | sol:F1 P1/high | W1-RC |
| B5 | `To_Fixed` range check in `Long_Float` rounds the bound, accepts a value above `'Last`, then the conversion raises `Constraint_Error` | sol:F2 P1/high; opus:F8 P2/medium (corroborated) | W1-RC |
| B6 | Option-aware tokenizer treats `=` at the first cluster position as a value separator, so a declared short option `-=` (permitted, llr_8_parse.22) never tokenizes | sol:F3 P1/high | W1-RB |
| B7 | String `Tokenize` drops explicit empty quoted words (`a "" b`, `-- ""`), unlike the argv path | sol:F4 P1/high | W1-RB |
| B8 | A flag with an attached value (`--verbose=x`, `-v=x`) silently records the flag and turns the value into an extra positional | opus:F4 P1/medium | W1-RB |

Orchestrator verification (raw code read, not summaries): B2 `ast.ads:308`
`Max_Nodes : constant := 500;`, `alire.toml:11` `Max_Tokens ... last = 10000,
default = 1000`; B3 `parser.adb:658` unguarded `AST.Add_Unknown`; B6
`lexer.adb:377-383` the `'='` branch runs before any short-option lookup at
`Pos = 2`; B8 `parser.adb:292-294` a standalone `Option_Value` becomes an
argument. B1/B4/B5/B7 rest on the quoted evidence; each batch must first
REPRODUCE the defect with a failing test — a finding whose test passes on the
baseline is reported as refuted, not "fixed".

### Orchestrator rulings for the remediation (the human may override)

- R-1 (B1-B3): a capacity overflow is a defined, checked failure, never a
  run-time error. The lexer returns `Status_Error`, the parser `Parse_Error`
  with a new `Error_Too_Many_Arguments` kind; `Run` ends with the usage-error
  code and a diagnostic naming the limit. The production caller
  (`root_command.adb` ~2929-2931) checks the lexer status (today it ignores
  it, opus:F5). `Max_Nodes` is derived from the crate config so the tree holds
  at least `Max_Tokens` nodes. Requirement-touching: one new LLR in
  `llr_8_parse` via the llr task spec (no LLR states a capacity limit today).
- R-2 (B8): a flag given an attached value is a parse error (usage code,
  "option '--x' does not take a value"), not `--flag=false` boolean syntax —
  no requirement grants that syntax; llr_8_parse.21 allows an attached value
  only on the LAST cluster character when it takes one.
- B7 is fixed in the string pipeline even though opus:F7 (P2, below) proposes
  deleting that pipeline: if the human takes F7, B7's fix goes with it.

### Batches

| Batch | Clusters | Files | Worktree / branch | Order |
|---|---|---|---|---|
| W1-RA | B1, B2, B3 | lexer, parser, ast (+ root_command caller), llr_8_parse | `track2-w1-ra` / `track2/w1-ra-capacity` | now |
| W1-RC | B4, B5 | libs/common conversion | `track2-w1-rc` / `track2/w1-rc-conversion` | now (disjoint files) |
| W1-RB | B6, B7, B8 | lexer, parser | branches off W1-RA's head | after W1-RA (same files) |

Cap: one remediation attempt per finding; a red gate escalates to the human.
Fix diffs get a fresh Terra re-review before the wave closes.

## Human triage gate — P2/P3 (which to take)

P2 (should fix, not blocking):

| Id | Finding | Reviewer | Conf. |
|---|---|---|---|
| T1 | Unreachable error channels (`Status_Error`, `Parse_Incomplete`, `State_Error`, `Error_Other`); production ignores `Lex_Result.Status` — W1-RA wires the capacity failure into the first two, the rest stays dead | opus:F5 | high |
| T2 | Three unrelated error-channel shapes (Aclida.Results vs Tokenize_Result vs Parse_Result); `Parse_Result` lacks a Status↔Error_Kind invariant; `Parse_String` builds `Parse_Error` with `Error_None` | opus:F6 | high |
| T3 | Unused second pipeline (string `Tokenize`/`Parse`/`Parse_String`/`Tokenize_Args`/`Tokenize_Args_With_Options`), dead helpers, public internal state types, diverging cluster rules (`-n5`) | opus:F7 | high |
| T4 | Quoted fragments inside a word (`"a"b`, `a"b c"`, `--opt="a b"`) split or keep quotes in the string tokenizer | sol:F5 | high |
| T5 | Non-generic `To_Integer` family does not trim spaces while the generics do; stale per-function comment | opus:F9 | medium |
| T6 | `--no-color` binds as negation of `color` when a flag `no-color` is also declared (declaration-order tie) | opus:F10 | medium |

P3 (notes):

| Id | Finding | Reviewer |
|---|---|---|
| N1 | `Get_Option_Value` conflates absent / empty / bare optional value, returns the first occurrence (vs Last_Wins) | opus:F11 |
| N2 | `Parse` Post is a tautology; constructor Posts incomplete | opus:F12 |
| N3 | Container equalities ignore fields while documented as "all fields" | opus:F13 |
| N4 | `Parse_Tree` public mutable record with redundant counters, no invariant | opus:F14 |
| N5 | `Integer_Vectors` unused; duplicate String_Vectors wrappers; two constructors with different default capacities | opus:F15 |
| N6 | `Tokenize_Args_Leveled` treats argv beyond `Levels'Range` as level 0 instead of a Pre | opus:F16 |
| N7 | Stale package headers (parser "future", `Aclida.Strings`, old SPARK status) | opus:F17 |

Suggested grouping if taken: T1+T2+N2+N4 (error-channel/API shape, one
design batch — likely an ADR touch), T3+T4 (decide the string pipeline: delete
it and T4 disappears), T5+N5 (common cleanup), T6, N1+N3+N6+N7 (small).

## Remediation results

| Batch | Commit | Gate (worker) | Orchestrator check | Re-review (Terra, fix diff only) |
|---|---|---|---|---|
| W1-RC (B4, B5) | `e4aa1ba` on `track2/w1-rc-conversion` | all 5 green; baseline reproduced (3 failed assertions + 2 unexpected errors) | common suite re-run 83/83; diff scan clean (the only `when others` is a case choice) | **SHIPS** — 0 blocking |
| W1-RA2 (RRA-F1/F2, A1 (1)) | `7457427` + report `b47f574` on `track2/w1-ra-capacity` | build, CLI 1950/1950 (3 new tests red on base `9c27c62`), 2 backends, `TERM=dumb` e2e, validate-reqs, trace-check green | diff scan clean, both silent `exit when`s gone, no assertion removed | **SHIPS** — 0 findings → **W1-RA closed** (B1-B3) |
| W1-RB (B6-B8, T4, T6) | `75690d4` + `d5efbcb` + `f150f5c` on `track2/w1-rb-lexer-semantics`; new `llr_8_parse.51`, `.12` amended, `.1`/`.22` review→test | build, CLI 1959/1959 (7 new tests red on base), 2 backends, `TERM=dumb` e2e, validate-reqs, trace-check green; B8 only in `Parse_With_Options` (plain `Parse` has no declarations) | diff scan clean, no assertion removed | **SHIPS** — 0 findings → **W1-RB closed** |
| W1-RD (T1+T2, T3 partial) | `4bcf429` + `4d61fc1` + report `a1aaf5b` on `track2/w1-rd-error-channel` (off `f150f5c`) | build + release, CLI 1959/1959, 2 backends, `TERM=dumb` e2e 28/28, docgen + `advanced_parsing` build, validate-reqs, trace-check green | diff scan clean; 6 changed assertions = accessor migration + the ruled `-n5` change (the string pipeline no longer attaches a value to a short option, `-ooutput.txt` → two... only `=` attaches) | **SHIPS** — 0 findings → **W1-RD closed**; lexer/parser line (RA → RA2 → RB → RD) closed |
| W1-RE (OSC 8, A1 (3)) | `4137dd5` on `track2/w1-re-hyperlinks`; `llr_27_style_hyperlink.3`, `.8` amended | style 174/174 (3 new tests red on base), CLI 1938/1938, 2 backends, e2e 28/28 under BOTH `TERM=xterm-256color` and `TERM=dumb`, validate-reqs, trace-check green | diff scan clean; the one flipped assertion is the intended change (`Likely_Supported` no longer emits); the `hyperlink_fallback` scenario edit documents the new four-state policy (not the scenario the defect broke) | **SHIPS** — 2 P3 (RRE-N1 = RE-Q1 confirmed independently; RRE-N2 stale `libs/style/examples/hyperlink_fallback/alire.toml:6` comment "OSC 8 emission when Supported / Likely_Supported") → triage gate |
| W1-RC2 (T5, RC-T1, RC-N1) | `81d3413` + `3161d1f` on `track2/w1-rc-conversion` | all 5 green (common 88/88, CLI 1938/1938, 2 backends, trace-check) | common suite re-run 88/88; diff scan clean, no assertion removed | **DO NOT SHIP** — 1 blocking (RRC2-F1) → **escalated** (one-attempt cap) |
| R0+R1 (pre-loaded) | `86c867e` + `744de8a` on `track2/r0-r1-hooks`; `llr_3_hooks_backlog.2` → `llr_3_hooks.14` | build, CLI 1947/1947, uxstring + wide_wide_string, validate-reqs, trace-check, check-workflow green; **e2e red: 1 scenario** (`help_styles_demo.md:32`, OSC 8 hyperlink emitted under `TERM=xterm-256color`), worker reproduced it on the base tree; `TERM=dumb` → 28/28 green | diff scan clean; touches no hyperlink/style file; exit-code test changes strengthen (count 4→5 + new description assert) | **DO NOT SHIP** — 1 blocking (RR0-F1) → **escalated** (one-attempt cap) |

| W1-RA (B1-B3) | `8ee452b` on `track2/w1-ra-capacity`; new `llr_8_parse.50` | build, CLI 1944/1944 (6 new tests red on baseline: CAPACITY_ERROR, ASSERTION_ERROR parser.ads:370 ×2, ast.ads:420, Exit_Internal), uxstring + wide_wide_string, e2e (`TERM=dumb`), validate-reqs, trace-check green; gnatprove check red — the pre-existing `(1 .. 0 => <>)` legality error (KI-039) | diff scan clean, no assertion removed; gnatprove error confirmed on base (`lexer.adb:523`) | **DO NOT SHIP** — 2 blocking (RRA-F1, RRA-F2) → **escalated** (one-attempt cap) |

RRA-F1 (P1, high, terra-rereview, CONFIRMED): Collector mode still silently
drops unknown parameters past 64 in `root_command.adb` (`8ee452b`) ~5647
(surplus positionals) and ~5665 (out-of-scope occurrences):
`exit when Ctx.Unknown_Parameter_Count (Context) >= AST.MAX_UNKNOWN_PARAMETERS;`
then normal execution. Those loops pre-date W1-RA (the packet pointed only at
the parser's `Add_Unknown`), but W1-RA's new `llr_8_parse.50` promises a usage
error, so code and requirement now disagree.
RRA-F2 (P1, high, terra-rereview, CONFIRMED): `Process_Token`
(`parser.adb:256` on `8ee452b`) checks `Length (Tree.Nodes) >= Max_Nodes`
before the token-kind case, so a stream that exactly fills the tree is
rejected at the `End_Of_Input` sentinel (which adds no node); the
`Parse_With_Options` path has no such check at its sentinel — the two entry
points disagree. Off-by-one introduced by the fix.
Proposed single follow-up batch (needs the human's go): replace both
root_command silent exits with the `Error_Too_Many_Arguments` usage failure
(before dropping anything); in `Process_Token` guard only the node-producing
branches; regression tests for 65 surplus positionals after `--` in Collector
mode, 65 out-of-scope occurrences, and exactly `Max_Nodes` arguments +
sentinel through both parser entry points. W1-RB stays held (it branches off
W1-RA's head).

| R0-2 (reservation, A1 (2)) | `0a2b2c7` on `track2/r0-r1-hooks`; `llr_7_exit_codes` amended + new `.16` | build, CLI 1954/1954 (2 repro tests red on base), 2 backends, `TERM=dumb` e2e 28/28, examples, validate-reqs, trace-check, check-workflow green | diff scan clean; 10 rewritten assertions moved from reserved codes to 5/69/0 with intent kept (report § R0-2) | **DO NOT SHIP** — 3 blocking (RR02-F1..F3) + F4 P2 → **escalated** (`questions.md` Q3) |

| R0-3 (A3: RR02-F1, F3, F4) | `a91f597` on `track2/r0-r1-hooks`; `llr_7_exit_codes.7` reworded, `.16` amended | build, CLI 1959/1959 (3 failed assertions + 1 error on base `0a2b2c7`), 2 backends, `TERM=dumb` e2e 28/28, examples, validate-reqs, trace-check, check-workflow green | diff scan clean, no assertion removed | **SHIPS** — 0 findings → **R0/R1 line closed** (RR02-F2 deferred: post-release encapsulation item with N4) |

| W1-RE2 (RE-Q1 b, RRE-N2) | `8f65f7a` on `track2/w1-re-hyperlinks`; `llr_27_style_hyperlink` amended | style 182/182 (new API red-first), CLI 1938/1938, 2 backends, e2e 28/28 under both `TERM`, validate-reqs, trace-check green; pty run: no XTVERSION answer → plain, +~0.16 s | diff scan clean, no assertion removed, termicap untouched, no `Get_Full` | **DO NOT SHIP** — 2 blocking (RRE2-F1 cache race, RRE2-F2 public test seam) → **escalated** (`questions.md` Q5) |

RE-Q1 (product consequence of W1-RE, for the human): root cause was double —
`Aclida.Style.Hyperlink`/`Try_Hyperlink` ignored `TTY_Stdout`, and treated the
passive `Likely_Supported` heuristic as support. After the fix only
`Supported` emits, and `Supported` comes only from Termicap's active
detection (`Get_Full` / `Detect_Full`, XTVERSION query). Orchestrator check:
NO `libs/*/src` path calls `Get_Full`/`Detect_Full`, so hyperlinks no longer
appear in any real terminal (Alacritty, foot, Ghostty, iTerm2, JediTerm,
kitty, Konsole, mintty, VSCode, VTE, Warp, Windows Terminal, WezTerm, Xterm
were all `Likely_Supported`). Options: (a) accept — hyperlinks stay off until
a feature wires active detection into the CLI capability path (TTY-only,
bounded timeout); (b) wire `Get_Full` now (new batch, W2/W4 scope);
(c) keep `Likely_Supported` emitting but only on a TTY (TTY gate alone fixes
the e2e defect; deviates from "detected").

RRC2-F1 (P1 as filed, high, terra-rereview, CONFIRMED): the new boundary
tests hard-code 64-bit literals (`aclida_conversion_tests.adb:816-818`
`"0x7FFF_FFFF_FFFF_FFFF"`, `"16#7FFF_FFFF_FFFF_FFFF#"`, ~900/919
`"-9223372036854775809"`) and infer `Long_Integer`'s range from `'Size`
(~1050 `Long_Is_64 := Long_Integer'Size = Long_Long_Integer'Size`). Correct
on every GNAT target the project builds (Long_Long_Integer is 64-bit), but not
portable Ada (RM leaves the ranges to the implementation; `hlr_13_nfr` bans
compiler-specific packages). Orchestrator recommendation: take it at P2 —
derive every bound image from the type attributes with
`Ada.Numerics.Big_Numbers` (decimal and radix), so the tests hold on any
target; one small follow-up **W1-RC3** with RRC2-F2.
W1-RC3 (`8d53c78` + `e62d8e6`, A2): gates green (common 88/88,
trace-check); orchestrator re-run 88/88, no 64-bit literal or `'Size` left,
library change comment-only. Re-review **DO NOT SHIP** — RRC3-F1 (negative
radix bounds untested, new scope) and RRC3-F2 (LLI-bound radix cases through
the narrower entry points dropped — regression) → escalated, `questions.md`
Q4.

W1-RC4 (RC2-N1, A3): `50f447b` on `track2/w1-rc-conversion` — `Parse_String`
is the single trimming point for integer, float and fixed entry points; new
test red on base `e62d8e6`; common 89/89 (orchestrator re-run), CLI
1938/1938, 2 backends, trace-check green; diff scan clean. Re-review
**SHIPS**, 0 findings → RC2-N1 closed.

W1-RE3 (A4 Q5): `9eb521d` on `track2/w1-re-hyperlinks` — atomic Reserve /
Wait / Publish cache, public API = `Hyperlink_Capabilities` +
`Refine_For_Destination` + `Needs_Confirmation`; style 182/182, CLI
1938/1938, 2 backends, e2e 28/28 under both `TERM`, validate-reqs,
trace-check green; diff scan clean. Re-review DO NOT SHIP (RRE3-F1, P1:
`Hyperlink_Capabilities` no longer executed by any test) → human A6: ACCEPT
→ **hyperlink line closed** (W1-RE, RE2, RE3).

**W4 item W4-T1 (P2, test infrastructure, from RRE3-F1 / A6):** build a
scripted pseudo-terminal harness that answers XTVERSION. Its FIRST customer
is the black-box concurrency test with two simultaneous callers of
`Aclida.Style.Hyperlink_Capabilities` (one query per stream asserted), which
moves the once-per-run guarantee from "protocol and review" to "exercised by
test" and closes RRE3-F1. Until it lands, the guarantee stays
review-exercised per A4/Q5. Second customer: the `TERM`-dependent e2e
scenarios.

W1-RC5 (A4, RRC3-F1/F2, orchestrator inline): `794c2da` + report `17f14ea`
— `radix_literals` already accepts a leading sign on every form (no library
change); new derived cross-width routine (12 values × decimal / signed hex /
signed Ada-based × 3 entry points); common 90/90, trace-check clean, warning
count unchanged. Re-review **SHIPS**, 0 findings → **conversion line closed**
(W1-RC, RC2, RC3, RC4, RC5).

Dry-run integration (`dryrun/track2-w1-integration`, worktree
`~/.paseo/worktrees/17iq30tk/dryrun-w1-int`, NOT main): merged the
lexer/parser line (`a1aaf5b`) and R0/R1 (`a91f597`). Conflicts: one hunk in
`root_command.adb` (parse-error dispatch — kept the W1-RD dispatch with
R0-3's `Usage_Code (Root_Cmd, Cmd.Path_Leaf (Classified_Path))`), plus a
semantic one git did not flag (W1-RA2's collector overflow called the
removed one-argument `Usage_Code (Root_Cmd)` → `Usage_Code (Root_Cmd,
Resolved_Cmd_Id)`); migration map regenerated. Result: CLI 1980/1980,
validate-reqs and trace-check 0 errors. Pre-existing on main (not touched by
any branch, for W3/W4): `libs/cli/tests/src/aclida_error_tests.adb` emits
`(style) two spaces required [-gnatyc]` warnings (test crate not built with
-gnatwe).

RRC2-F2 (P2, high, terra-rereview, CONFIRMED): `aclida-conversion.ads` ~180
package comment "Converts via Long_Float and checks range constraints"
contradicts the new exact-conversion contract under `To_Fixed`.
New note (W1-RC2 worker, not changed): `To_Float` / `To_Long_Float` /
`To_Long_Long_Float` / `To_Fixed` still reject surrounding spaces while every
integer entry point now trims — **RC2-N1** (P3, for the triage gate).

Pre-existing noted by W1-RA: `Run_Core` has a `when others` that turned the
lexer's capacity failure into `Exit_Internal` (the e2e caller test saw it) —
a swallowed-error pattern for W2's scope.

RR0-F1 (P1, high, terra-rereview, CONFIRMED by orchestrator read):
`Hook_Rejection_Code` (`root_command.adb:228-240` on `744de8a`) returns 78 only
when entry 78 is `From_Style`; an explicit `Add_Exit_Code (78, ...)` clears
`From_Style` (`command.adb:220`) and `Set_Exit_Code_Style` keeps explicit
entries (`command.adb:276-277`), so an application that customizes 78 and
installs `Style_Sysexits` gets hook rejections exiting 4. Root cause is the
packet's own instruction ("mirror `Usage_Code`"): the pre-existing
`Usage_Code` (`root_command.adb:216-226`) has the SAME defect for 64 (a
customized EX_USAGE under `Style_Sysexits` makes usage errors exit 2) — a new
pre-existing finding, **UC-F1** (P1, same file, outside W1 scope; W2 territory).
Proposed single fix for both (needs the human's go, since R0's one attempt is
spent): record the installed `Exit_Code_Style` on the command (set by
`Set_Exit_Code_Style`) and have `Usage_Code` and `Hook_Rejection_Code` select
64/78 from that style instead of entry provenance; tests: customized 64 and 78
under `Style_Sysexits`.

Pre-existing defect surfaced by the R0+R1 gate (not caused by the batch, not
remediated — for the human gate / W4 scope): the e2e suite depends on the
caller's `TERM` (hyperlink capability detection), so `tools/run_e2e.sh` is
red in an xterm-256color terminal and green under `TERM=dumb` (CI).

New findings from the W1-RC re-review (human gate):

| Id | Pri. | Finding | Reviewer |
|---|---|---|---|
| RC-T1 | P2 | Boundary tests incomplete: no lower-bound−1 for Long_Integer / Long_Long_Integer, no Big_Integer-sized hex / Ada-based literals through the three entry points, no fixed type with a non-binary Small (e.g. `delta 0.1`) | terra-rereview:F1 (high) |
| RC-N1 | P3 | `To_Fixed` no longer propagates `To_Long_Float`'s diagnostic for literals beyond Long_Float range (it now reports the fixed-point range error, or succeeds for a wide in-range fixed type) — document as intended | terra-rereview:F2 (high) |

## Human gate decisions (A1, 2026-10-08 — full text in `questions.md`)

Escalations:
- RRA-F1/F2 → GO, follow-up batch **W1-RA2** on `track2/w1-ra-capacity`
  (root_command silent exits → `Error_Too_Many_Arguments` usage failure before
  dropping; `Process_Token` guards node-producing branches only; 3 regression
  tests). Then Terra re-review, then W1-RB.
- RR0-F1 + UC-F1 → GO, follow-up batch **R0-2** on `track2/r0-r1-hooks` with
  the exit-code reservation policy (reserved framework-class codes,
  `Add_Exit_Code` fails cleanly with a documented result, helpers guarantee
  their codes, reserved set documented). 78/4 stands unless the work shows a
  better mapping. Orchestrator rulings on the reserved set and the API shape
  in `questions.md` § "Orchestrator rulings under A1 (2)".

Rulings: R-1 RATIFIED. R-2 RATIFIED — `--name=value` stays valid for options
declared with a value (CONOPS §2.2); only a flag declared without a value
rejects an attached value (GNU). B7 stays in W1-RB.

P2/P3:

| Id | Decision | Destination |
|---|---|---|
| T1 + T2 | TAKE as one batch: diagnostics-channel unification (wire or delete the unreachable channels; one error-shape story; input to the Track 3 X3 design) | W1 batch **W1-RD** (after W1-RB, same files) |
| T3 | PARTIAL: unify the `-n5` cluster rules across both pipelines, delete only provably dead helpers, encapsulate the public internal state types; do NOT delete the string pipeline; merging the pipelines = post-release design decision (recorded) | W1-RD |
| T4 | TAKE: quoted fragments — align the string tokenizer with argv semantics | W1-RB (same file as B7) |
| T5 | TAKE: `To_Integer` trim consistency + stale comment | **W1-RC2** (libs/common) |
| T6 | TAKE: explicit declaration beats the auto-negation synthesis for `--no-color` ties, deterministically | W1-RB |
| RC-T1 | TAKE: boundary tests (lower-bound−1, Big_Integer hex/Ada literals, non-binary Small) | W1-RC2 |
| RC-N1 | TAKE: one-line documentation of the `To_Fixed` behavior | W1-RC2 |
| e2e `TERM` / OSC 8 | TAKE: tighten hyperlink capability detection — emit only on detected capability (CONOPS §5.1) | **W1-RE** (libs/style / termicap use; W4 scope pulled forward) |
| `Run_Core` `when others` | TAKE: narrow to expected exceptions, print and fail loudly otherwise (Track 3 removes the exception path later) | W2 batch (root_command run path, W2 scope) |
| N1, N3, N4, N5, N6 | NOTE — no action now | — |
| N2 | NOTE → Track 3 queue (proof quality) | Track 3 |
| N7 | NOTE → folds into W5 (docs) | W5 |
