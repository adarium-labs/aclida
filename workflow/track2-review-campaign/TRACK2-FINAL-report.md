# Track 2 — consolidated final report (multi-agent review campaign)

Source plan: `docs/plans/2026-10-05-pre-release-verification.md` § Track 2. Run state (plan,
decisions A1-A95, HANDOFF, every wave report) on branch `track2/w2-review`; integration on
`track2/w2-integration`. **Nothing is merged to `main`. The merge is the human's decision.**

## 1. State handed to the merge gate

| Item | Value |
|---|---|
| Integration head | `track2/w2-integration` (this report's commit; last code-bearing merge `e9635a9`, then the markdown-only W5-D merge `cb48c38`) |
| Relation to `main` | `main` (`193bce1`) is an ancestor, so the merge can fast-forward; 464 commits, 712 files, +183,338 / −15,747 lines |
| Run state | `track2/w2-review` (plan.md, questions.md, HANDOFF.md, packets, reviews). The integration branch carries an OLDER copy of `plan.md` / `questions.md`: bring the run-state branch in (or copy its `workflow/track2-review-campaign/`) before or at the merge so the decision log A1-A95 ships complete |
| CONOPS / waiver sign-offs | `gmake signoff`: all 4 items carry a current sign-off (CONOPS unchanged since 2026-10-05) |

## 2. Final gate (orchestrator re-run, `/tmp/track2_int_gate.sh`, logs `/tmp/w5-int-gate`)

On `e9635a9` (every code change of the campaign; W5-D after it is markdown only):

| # | Step | Exit | Result |
|---|---|---|---|
| 1-2 | builds dev / release | 0 / 0 | zero compiler messages (`-gnatwe` everywhere) |
| 3 | `gmake test` | 0 | cli 2245, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28: 0 failures |
| 4 | `run-all-backends.sh` | 0 | standard, uxstring, vss, wide_string, wide_wide_string + help-surface / regex / compile probes |
| 5-6 | e2e `--all-backends` TERM=dumb / xterm-256color | 0 / 0 | 161 ok / 0 FAIL each |
| 7 | format | 0 | no drift |
| 8-9 | validate-reqs / trace-check | 0 / 0 | 0 errors; 1 warning W-RS3 (`llr_1_cmd.17`, queued FG-7); no uncovered statement, no waiver beyond CONOPS 7.3 / 7.4 / 8.1 |
| 10 | check-workflow | 0 | ok |
| 11 | `.pot` check | 0 | in sync |
| 12 | `gmake report` | 0 | stmt+mcdc **82.37 %** (21882 / 26564), 178 sources all measured, ratchet green (no file's violations grew) |
| 13 | flow (`prove.sh cli --mode=flow`) | 1 | KI-039: 300 unique errors, set IDENTICAL to W4-CLOSE (positions only shifted by comment edits) |

After the W5-D merge (`cb48c38`, markdown only): validate-reqs, trace-check and check-workflow re-run,
results unchanged.

## 3. Campaign summary

| Wave | Scope | Outcome |
|---|---|---|
| prep / R0-R2 | packets, hook exit class, silent hook errors, `--@covers` re-tagging | R0/R1 integrated (reserved exit codes 2/3/4/64/78); R2 + R2b/R2c/R2-T/T2/T3: every routine re-audited, honest tags, missing tests written, 3 code defects fixed (A44, A46-A49) |
| W1 | parsing core | 25 findings; capacity overflow → checked usage error, lexer/parser semantics, conversion boundaries, OSC 8 capability, error channel |
| W2 | validation, hooks, help | 39 findings; collect-by-default + `Fatal` short-circuit, hook diagnostics, nested `Run` rejected (A15), legacy help removed, opaque owning help handle |
| DESIGN | help extension contract v2 (ADR-0036) | pull facade, KI-040 closed, proved at Silver |
| W3 | test-quality audit | census of 2055 routines; 5 P1 + 11 P2/P3 remediated; config-v2 (ADR-0037); ENV-FIX (secret masking, A46-A57) |
| A39 | application-registered shell backends (ADR-0038) | full feature chain, coverage task |
| W4 | build system, scripts, examples, CI | CI at full parity on published pins (fail-closed), reproducible tracer, coverage ratchet, `-gnatwe` everywhere, honest examples; PROV-SENS (sensitive values masked in every diagnostic, KI-041) |
| W5 | documentation | guide rewritten from the real API (every complete program compiled and run); stale headers (N7) + equality comments (N3); two terminal-layout specs merged; doc drift; **every ASCII diagram in docs converted to Mermaid** (44 in 25 files, all rendered by the reviewer); **Diátaxis audit** of `docs/guide` (content moved per quadrant, new how-to / reference pages) |

Process: 95 human decisions (A1-A95). Every fix diff was re-reviewed by a fresh Terra. Exceptions
explicitly decided by the human: PROV-SENS merged after A95 without another loop; W5 authored by
the `quotidien` profile (Claude Opus), an exception to A42.

W5 review trail: light review Terra SHIPS (1 P2) + Sol DO NOT SHIP (1 P1 sibling setup, 1 P2) →
one fix round → Terra re-review SHIPS; Mermaid / Diátaxis round (W5-D, the human's rule) → Terra
SHIPS, 44/44 diagrams rendered with mermaid-cli under /tmp.

## 4. Coverage

stmt+mcdc 82.37 % fully covered (baseline ratcheted at W4 close: 80.3 % at W2-COV → 81.45 % W3 →
82.06 % A39 → 82.37 %). The documented target stays 95 % (A70); the ratchet forbids regressions.
89 files still hold non-exempted violations (none grew). The one coverage exemption added in the
campaign is justified in place (`Mark_Redacted_Values` null guard).

## 5. Remaining known issues (`docs/known-issues.md`)

| ID | Status |
|---|---|
| KI-039 | open: `libs/cli` SPARK flow analysis red (impure functions in SPARK specs / container instantiations), 300 unique errors, unchanged. Track 3 |
| KI-041 | open, accepted for safety: sensitive-value redaction over-redacts the whole tail after a parse error; scope limits documented |
| KI-001 … KI-004, KI-040 | fixed |

## 6. Items for the human at the merge gate

Final-gate queue (`plan.md` § Queues on `track2/w2-review`, each with a recommendation):
- **FG-5** `--help` wins over required / repeat validation: no test-verified LLR (rec.: llr task before release).
- **FG-6** RRA3-F1: public hook-registration preconditions not evidenced (rec.: LLR + contract inventory check).
- **FG-7** W-RS3 `llr_1_cmd.17` (rec.: split the statement like A56).
- **FG-9** `tools/ci/checkout-siblings.sh` relinks `<repo parent>/<name>` even with `SIBLINGS_DIR`. This is what moved the shared Paseo sibling links into `/tmp/w4ra-rereview3.IaFKd5/cache` (at the CI pins, so every gate since W4-RA ran against the published set). Rec.: document the relink and add an opt-out before release; re-point the shared links (outside the repo, human).
- **FG-8** CI never executed on a GitHub runner; Linux tracer solve untested (first push = the test).
- **FG-1 … FG-4** to Track 3 / post-release (N1 accessor semantics, N5 dead code, N6 Pre, the weak-test batch).

W5 doc questions (`W5-report.md`, Q1-Q10), the ones that need a decision:
- Q1: in direct mode a positional named like a built-in sub-command (`version`) runs the built-in.
- Q2: the generic sensitive-validation message `value of {0} rejected by validation` breaks the message style guide.
- Q3: llr_3_hooks.14 wording vs plain-style exit 4.
- Q4: ADR-0038 cites a `Remove_Shell_Backend` that does not exist (amendment note?).
- Q5: client crates need `-gnat2022`, and the crate is not publishable while the six sibling path pins remain.
- Q6-Q10: smaller ones (diagnostic style-guide location, libs/layout loose ends, reflow mojibake, two example inconsistencies, contributor docs placement).

Not done in Track 2 (by design): STATUS.md / CHANGELOG refresh (best written against the
merged state; done in Track 2 remnants lot P1, 2026-11-20), Track 3 items (X3 exception value channel, proof-scope widening, the unproved
checks, KI-039).

## 7. Track 3 queue

X3 (exception → result channel, incl. the A68 residual conversion path), KI-039 flow errors in
`libs/cli`, the unproved checks / proof-scope widening, N2 tautological Posts + FG-3 (N6 Pre), T10,
FG-1 (accessor semantics, with X3); post-release architecture: per-run argument storage (full
`Run` re-entrancy, A15; **dropped**, human decision 2026-11-20, Track 2 remnants study § H, Q1: nested `Run` stays rejected as a permanent contract), private `Command` / `Parse_Tree`, merging the two lexer pipelines,
dead-code cleanup (FG-2), the weak-test batch (FG-4).
