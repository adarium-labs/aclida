# W2 reviewer packet (instantiated from engine/workflow/tasks/review.md)

Common body sent to all three reviewers; only the EMPHASIS line differs.
Baseline commit: recorded below when the review workspace is created.

| Reviewer | Paseo provider | Emphasis (source plan § Track 2: "W2 — Terra: correctness; Sol: edge cases") |
|---|---|---|
| reviewer-pi | `pi/openai/gpt-5.6-terra` | correctness: hook ordering / short-circuit / rejection paths, validation semantics vs requirements, exit codes, lifetime of contexts and access values, AoRTE |
| codex | `codex/gpt-6.1-sol` (auto-review) | edge cases: empty / maximal / repeated inputs to validation rules and relationships, prerequisites cycles and failures, help rendering at extreme widths (0, 1, very wide), long names, unicode and the five String_Type backends, hooks registered at every point with every priority |
| quotidien | `claude/claude-opus-5-5` | API design: validation / hook / help public surfaces — contracts callers can prove, error channels (consistency with the W1 discriminated Parse_Diagnostic shape and ADR-0030), misuse resistance, public mutable state, abstractions without a second user |

---

GOAL
Independent fresh-context pre-release review of the W2 scope of aclida-next
(Ada 2022 CLI framework, SPARK). Decide whether the scope SHIPS; report
findings. You review; you never fix.

CONTEXT
- Working directory: /Users/heziode/.paseo/worktrees/17iq30tk/track2-w2-review
  (branch track2/w2-review; baseline = the W1 integration branch, see
  "Baseline" below).
- Scope (whole files plus named regions of root_command, not a diff): read
  `workflow/track2-review-campaign/W2-scope.md` — it lists the files, the
  root_command regions, the context you may consult, what is ALREADY KNOWN
  (do not re-file) and what is out of scope.
- Project rules: `AGENTS.md`, `libs/cli/src/AGENTS.md`; Ada conventions at
  `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
  (gitignored — main checkout only). Strings use `String_Type` (anystrings,
  five backends). The framework targets absence of run-time errors (AoRTE):
  no bounded buffers fed by caller data, contracts callers can prove, no
  exception as control flow (CONOPS §7.1).
- Requirements: `requirements/llr/*.yaml`.
- Do NOT read workflow/*/notes.md, review reports or triage files of any wave,
  questions.md, or any orchestrator conversation: independence is the point.

EMPHASIS
<per reviewer, see table>

SPEC — review axes, in priority order
1. Correctness vs requirements.
2. Test integrity (only if a scope behavior is untested or a test is gamed).
3. Concurrency / lifetime.
4. Missing tests on requirement branches, failure paths, edges.
5. Unnecessary complexity.
6. SPARK hygiene: `pragma Assume`, `Annotate ... Assume`, suppressed checks = P0.
Priorities: P0 blocks release; P1 must be fixed before release; P2 should be
fixed, not blocking; P3 note. No formatter-catchable style nits.

OUTPUT (your final message, nothing else around it)
Line 1: `VERDICT: SHIPS` or `VERDICT: DO NOT SHIP (blocking findings: N)`
Then one fenced ```json block, review-result schema v1:
{
  "reviewer": "<harness>/<model>",
  "target": "W2 scope @ <baseline commit>",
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
- File findings outside the W2 scope, on the ALREADY KNOWN list, or on Track 3
  items.

## Baseline

`3810de6` on `track2/w1-integration` (W1 closed and integrated: lexer/parser,
conversion, hyperlink and hook-exit-status lines + run state; NOT main).
Review workspace branch `track2/w2-review` starts at that commit; use
`W2 scope @ 3810de6` as the JSON `target`.
