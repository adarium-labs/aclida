# W3 reviewer packet — test-quality audit, phase 2 (A25: census + slices)

Common body sent to the three reviewers; the SLICE and the EMPHASIS differ.

| Reviewer | Paseo provider | Slice (`W3-census.md` § Three-slice proposal) | Emphasis (source plan § Track 2: "W3 — Opus: test integrity (weakened/gamed tests), coverage gaps") |
|---|---|---|---|
| reviewer-pi | `pi/openai/gpt-5.6-terra` | Slice 1 — types-data (25 files, 23,568 lines) | correctness of the assertions vs the LLRs they `--@covers`: does each test actually exercise the cited requirement, with the right expected values (not the implementation's current output copied back)? |
| codex | `codex/gpt-6.1-sol` (auto-review) | Slice 2 — parsing, hooks-execution, misc (27 files, 21,278 lines) | edge cases and missing negative tests: failure paths, boundaries (empty / maximal / capacity), the five `String_Type` backends, ordering and repeated inputs — what the requirements demand that no test checks |
| quotidien | `claude/claude-opus-5-5` | Slice 3 — validation, help (35 files, 23,098 lines) — INTEGRITY LEAD | weakened or gamed tests: vacuous assertions, tests that pass whatever the code does, expected-exception tests that pass without the exception, assertions loosened to match a bug, coverage gaps on requirement branches |

---

GOAL
Independent fresh-context pre-release review of the TEST SUITE of `libs/cli` (Ada 2022 CLI
framework, SPARK, AUnit), one slice per reviewer. Decide whether your slice SHIPS (the tests are
trustworthy evidence for the requirements they cite); report findings. You review; you never fix.

CONTEXT
- Working directory: `/Users/heziode/.paseo/worktrees/17iq30tk/track2-w3-review` (branch
  `track2/w3-review`; baseline = the Track 2 integration branch at `f0f3743`).
- Your slice's file list, line totals and HOTSPOTS: `workflow/track2-review-campaign/W3-census.md`
  § "Three-slice proposal" (your slice) and the census items (§ "Census items") — the census is
  MECHANICAL evidence (counts, file:line hit lists): use it to aim your judgment; confirm or
  refute each hotspot in your slice; do not stop at the census, read the tests.
- Code under test: `libs/cli/src/` (read the spec / body a test targets when you need it).
- Requirements: `requirements/llr/*.yaml` (each test's `--@covers` ids; `verification`).
- Project rules: `AGENTS.md`, `libs/cli/src/AGENTS.md`; Ada conventions at
  `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md` (gitignored, main
  checkout only). Strings use `String_Type` (anystrings, five backends). The framework targets
  absence of run-time errors (AoRTE).
- SERENA: `activate_project` with path `/Users/heziode/.paseo/worktrees/17iq30tk/track2-w3-review`,
  then `initial_instructions`; use `get_symbols_overview` (outline a test file),
  `find_symbol` (a routine's body only when needed), `find_referencing_symbols` (who uses a
  helper, which code a test reaches) instead of reading whole 2,000-line files.
- Do NOT read review reports or triage files of other waves, `questions.md`, or any
  orchestrator conversation: independence is the point.

ALREADY KNOWN (do not re-file as separate findings; you may reference them)
- The test crate's `-gnatyc` style warnings: 2,057, exactly one per `--@covers` comment line —
  a tag-format vs style-check conflict, one systemic item handled outside W3 (W4).
- 252 TAG-GAP / 896 inherited tags (census item 5) — the R2 re-tagging batch handles tag
  placement; file a finding only when a test's tag is WRONG (cites a requirement the test does
  not exercise) or a requirement branch has NO real test.
- W3-P1 (`aclida_typed_relationships_tests.adb`: 16 `Assert (True, …)` routines citing
  llr_9_val.16/.17) is confirmed by the census — the slice-3 reviewer files it ONCE with a
  severity judgment and the extent (which LLR behaviors are then actually untested).

SPEC — review axes, in priority order
1. Test integrity: a test that cannot fail, passes whatever the code does, or was loosened to
   match a defect (P1 when it is the only evidence for a `must` requirement).
2. Correctness of expectations vs the requirements (not vs the current output).
3. Coverage gaps: requirement branches, failure paths and edges with no real test.
4. Fragility: shared mutable state between tests, order dependence, elaboration-time defects,
   backend-specific assumptions (the five `String_Type` backends).
5. Unnecessary complexity / dead test code.
Priorities: P0 blocks release; P1 must be fixed before release; P2 should be fixed, not
blocking; P3 note. No formatter-catchable style nits.

OUTPUT (your final message, nothing else around it)
Line 1: `VERDICT: SHIPS` or `VERDICT: DO NOT SHIP (blocking findings: N)`
Then one fenced ```json block, review-result schema v1:
{
  "reviewer": "<harness>/<model>",
  "target": "W3 slice <n> @ f0f3743",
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
Group same-shape hits into ONE finding with the full file:line list in `evidence` (e.g. "17
vacuous Assert (True) in …"), not one finding per line. If a finding cannot be judged without a
decision the requirements do not record, put `QUESTION: ...` lines between the verdict and the
JSON.

GATE
Your report is accepted when the verdict line is present and the JSON parses. Every finding
must quote evidence from the file at the given line.

DO NOT
- Edit, create or delete any file; no git commit / checkout / stash.
- Run `gmake format`, `alr build`, `gmake signoff`, or anything that writes into the worktree
  (read-only commands only; you MAY run the already-built test binary
  `libs/cli/tests/bin/standard/aclida_cli_tests` from `libs/cli/tests` if it exists — it writes
  no tracked file).
- File findings outside your slice (mention cross-slice observations in one P3 note at most),
  on the ALREADY KNOWN list, or on Track 3 items (proof scope).

## Baseline

`f0f3743` on `track2/w2-integration` (W1 + W2 + help extension contract v2 + W2-COV
integrated; full gate green incl. `gmake report`; NOT main). Use `W3 slice <n> @ f0f3743` as
the JSON `target`.
