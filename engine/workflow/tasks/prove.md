# Task: Prove (gnatprove)

## Purpose

Keep the SPARK proof targets proven after the change (ADR-0003: Gold for the
core; absence of run-time errors at the least), and tie the proof evidence to
the `proof`-verified LLR statements. Optional in the chain: the plan says
whether the feature needs it.

## Inputs

- `workflow/<feature>/notes.md` — what changed in the proof scope.
- The SPARK units the feature touches (`SPARK_Mode` specs and bodies).
- The feature's LLR statements declaring `proof`.
- `tools/prove.sh` (what `gmake prove` runs, crate by crate).

## Outputs

- Contracts, loop invariants, ghost code and lemmas so that `gmake prove` is
  clean.
- A contract that is the evidence of a `proof`-verified LLR statement carries
  `--@covers <id>` on the line directly above the aspect (or above the `with`
  opening a one-line aspect list) — `engine/requirements/docs/README.md`.

## Procedure

1. Run the oracle to list the unproved checks.
2. Discharge them by strengthening contracts, adding loop invariants or
   proof-only ghost code — never by weakening what is proven.
3. Tag the contracts that are LLR evidence.
4. Re-run until clean.

**Hard rule:** never discharge an obligation with an escape hatch — no
`pragma Assume`, no `pragma Annotate (GNATprove, …, Assume …)`, no suppressed
checks, no `SPARK_Mode => Off` added to dodge a proof. If the code can no longer
be proven without one, stop and escalate: that broken invariant is the finding.

## Oracle

```bash
gmake prove
gmake trace-check-proof
```

**Done when both exit 0** — no unproved check, no proof traceability gap.

While iterating on one unit, `tools/prove.sh --unit <file>` exits 1 on any finding, even one that
`tools/proof_baseline/` already records; `gmake prove-unit UNIT=<file>` exits 2 for the same case (make reports
a failed recipe). Read its `findings = baseline` or `NEW findings vs baseline` line, then take the verdict from
`gmake prove-diff` on the whole crate. The `prove` step of the `closing` preset
runs cold (`tools/prove_cold.sh` archives the caches and proves with `PROOF_CACHE=off`), so a closing green is
not a warm-cache result.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if a check cannot
be discharged without an escape hatch (name the obligation and why), or if
proving it would change a contract in a way that alters intended behavior.

## Paseo dispatch

- **Profile:** `architecte` — proof scoping and repair is hard-reasoning
  work; Opus overthinks on one-shot hard tasks while Fable does not run
  out of room (the flaky-test/concurrency lesson from the model survey).
  Escalate to `architecte` is the default here, not the exception.
- **Workspace:** the feature worktree workspace.
- **Agent:** `title: "[prove] <feature>"`, `notifyOnFinish: true`; the prompt
  names the feature slug, the units in scope and this spec.
- **DO NOT:** use `pragma Assume`, `Annotate … Assume`, suppressed checks or
  `SPARK_Mode => Off` to close a proof; edit `libs/*/tests/src/**` or
  `requirements/**`; write `requirements/signoffs.yaml` or run
  `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it also greps the diff for `Assume` and suppressed checks. It never
  trusts the agent's word.
