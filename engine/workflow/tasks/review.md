# Task: Review

## Purpose

An independent, fresh-context review of the feature diff before merge: does the
change ship? The reviewer reviews; it never fixes.

## Inputs

- The diff only: `git diff origin/main..HEAD` in the feature worktree (or the
  range the orchestrator names), plus the files it touches.
- `AGENTS.md` (root) and the coding style `existing/CODING_STYLE.md` when
  available.
- The LLR statements the diff cites (`requirements/llr/*.yaml`).
- Not the conversation history, not the earlier agents' reports, not
  `workflow/<feature>/notes.md` — independence is the point.

## Outputs

The report, starting with the verdict line:

    VERDICT: SHIPS | DO NOT SHIP (blocking findings: N)

then the findings as JSON, review-result schema v1:

```json
{
  "reviewer": "<harness>/<model>",
  "target": "<diff range>",
  "verdict": "ships | do_not_ship",
  "findings": [
    {
      "id": "F1",
      "priority": "P0|P1|P2|P3",
      "confidence": "high|medium|low",
      "category": "correctness|tests|concurrency|coverage|complexity|spark|style",
      "file": "path:line",
      "statement": "one-sentence finding",
      "evidence": "the code or trace that proves it",
      "suggested_fix": "one sentence, no patch"
    }
  ]
}
```

Priorities: P0 blocks the merge (correctness, test gaming, proof hygiene); P1
must be fixed before release; P2 should be fixed, not blocking; P3 is a note.
The orchestrator stores the report in `workflow/<feature>/review.md`.

## Procedure

Review along these axes, in priority order:

1. **Correctness vs requirements:** each `--@covers <id>` and `implemented_by`
   points at behavior the statement actually demands.
2. **Test integrity:** existing tests weakened, deleted, skipped or made more
   permissive; a flaky test "fixed" by removing what makes it flaky. A green
   suite hiding a broken integration is P0.
3. **Concurrency / lifetime:** interleavings, ordering assumptions, resource
   lifetime.
4. **Missing tests:** requirement branches, `Result` failure paths, parsing
   edges (empty, adjacent, unicode, UTF-8 well-formedness and octet versus code point lengths).
5. **Unnecessary complexity:** abstractions without a second user, speculative
   generality, dead code.
6. **SPARK hygiene:** `pragma Assume`, `Annotate … Assume` or suppressed checks
   anywhere in the diff are P0.

Do not report style nits the formatter catches (`gmake format` runs in
`validate`).

## Oracle

The report starts with `VERDICT: SHIPS` and its JSON parses with
`"verdict": "ships"` and no P0 finding.

**Done when the verdict is `SHIPS`.** A `DO NOT SHIP` sends the chain back to
the owner task of each blocking finding.

**Human gate:** the human reads the verdict and the findings and decides the
merge.

## Escalation

Raise a question and stop if the diff cannot be judged without a decision the
requirements do not record. The reviewer edits nothing: the question, in the
`questions.md` format, heads the report under `QUESTION:`; the orchestrator
appends it to `workflow/<feature>/questions.md`.

## Paseo dispatch

- **Profile:** `reviewer-pi`.
- **Workspace:** the feature worktree workspace.
- **Agent:** `title: "[review] <feature>"`, `notifyOnFinish: true`; the prompt
  carries the diff range and this spec only — a fresh context, nothing from the
  orchestrator conversation.
- **DO NOT:** edit any file; run `gmake format`; commit; write
  `requirements/signoffs.yaml` or run `gmake signoff`.
- **Verification:** the orchestrator reads the raw report itself (verdict line,
  JSON validity, P0 count); it never trusts a summary.
