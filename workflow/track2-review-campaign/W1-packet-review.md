# W1 reviewer packet (instantiated from engine/workflow/tasks/review.md)

Common body sent to all three reviewers; only the EMPHASIS line differs.

| Reviewer | Paseo provider | Emphasis |
|---|---|---|
| reviewer-pi | `pi/openai/gpt-5.6-terra` | correctness, concurrency/lifetime, resource ownership |
| codex | `codex/gpt-6.1-sol` (auto-review) | logic and edge cases (empty/adjacent/unicode/backend-specific string handling, boundary values) |
| quotidien | `claude/claude-opus-5-5` (plan mode) | API design (contract clarity, invariants, Result/error-channel shape, naming, misuse resistance) |

---

GOAL
Independent fresh-context pre-release review of the W1 scope of aclida-next
(Ada 2022 CLI framework, SPARK). Decide whether the scope SHIPS; report
findings. You review; you never fix.

CONTEXT
- Working directory: /Users/heziode/.paseo/worktrees/17iq30tk/track2-w1-review
  (branch track2/w1-review, baseline commit 193bce1).
- Scope (whole files, not a diff): read
  `workflow/track2-review-campaign/W1-scope.md` — it lists the 19 files, the
  context you may consult, and what is out of scope.
- Project rules: `AGENTS.md`, `libs/cli/src/AGENTS.md`,
  `libs/common/src/AGENTS.md`, `.opencode/ada-style-guide.md`. Strings use
  `String_Type` (anystrings, five backends: standard, uxstring, vss,
  wide_string, wide_wide_string). The framework targets absence of run-time
  errors (AoRTE): no bounded buffers fed by caller data, contracts callers can
  prove.
- Requirements: `requirements/llr/*.yaml` (cited by `--@covers` in tests and
  `implemented_by` in statements).
- Do NOT read workflow/*/notes.md, review.md, triage files of other waves, or
  any orchestrator conversation: independence is the point.

EMPHASIS
<per reviewer, see table>

SPEC — review axes, in priority order
1. Correctness vs requirements: behavior the cited LLRs demand vs code.
2. Test integrity (only if a scope behavior is untested or a test is gamed).
3. Concurrency / lifetime: ordering assumptions, aliasing, ownership,
   finalization, access values.
4. Missing tests on requirement branches, Result failure paths, parsing edges
   (empty, adjacent, unicode, backend-specific string handling).
5. Unnecessary complexity: abstraction without a second user, dead code.
6. SPARK hygiene: `pragma Assume`, `Annotate ... Assume`, suppressed checks
   = P0.
Priorities: P0 blocks release (correctness, test gaming, proof hygiene);
P1 must be fixed before release; P2 should be fixed, not blocking; P3 note.
No formatter-catchable style nits.

OUTPUT (your final message, nothing else around it)
Line 1: `VERDICT: SHIPS` or `VERDICT: DO NOT SHIP (blocking findings: N)`
Then one fenced ```json block, review-result schema v1:
{
  "reviewer": "<harness>/<model>",
  "target": "W1 scope @ 193bce1",
  "verdict": "ships | do_not_ship",
  "findings": [
    {
      "id": "F1",
      "priority": "P0|P1|P2|P3",
      "confidence": "high|medium|low",
      "category": "correctness|tests|concurrency|coverage|complexity|spark|style|api",
      "file": "path:line",
      "statement": "one-sentence finding",
      "evidence": "the code or trace that proves it (quote lines)",
      "suggested_fix": "one sentence, no patch"
    }
  ]
}
If a finding cannot be judged without a decision the requirements do not
record, put `QUESTION: ...` lines between the verdict and the JSON.

GATE
Your report is accepted when the verdict line is present and the JSON parses.
Every finding must quote evidence from the file at the given line.

DO NOT
- Edit, create or delete any file; no git commit/checkout/stash.
- Run `gmake format`, `alr build`, `gmake signoff`, or anything that writes
  into the worktree (read-only commands only: cat/grep/sed/git show/git log).
- File findings outside the W1 scope or on Track 3 items.
