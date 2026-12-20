# proof-cache-key — report

Branch `chore/proof-cache-key`, rebased on main 2eb44d85. Scope: tools/, docs, AGENTS.md, Makefile comments.

## Cause
gnatprove 16.1.0's file-backed VC cache wrapper stores gnatwhy3 output whenever gnatwhy3 exits 0, even when its
provers were killed, and stores raw prover output unchecked (crash text included); `--memlimit` and the binaries are
not in its entry key. Non-answers from a degraded run (OOM, load, low memlimit) were replayed forever
(incident U5b 2026-12-20: 34 spurious findings). Fixed upstream (spark2014 d51532b8b4), not in the pinned 16.1.0.

## Fix
- Generation `vc/p<policy>-<16 hex>`: policy revision, effective `--memlimit`, OS/arch, binary and Why3 driver
  digests; unresolvable → uncached with a message (O-Cache-2).
- Admission (A-Cache-Q2): exact ordered whole-file forms Z, W, C1, C3; everything else is a miss. Scrub of the
  crate's and dependencies' generation before and after every gnatprove invocation, under `flock`, physical-path
  pinning (A-Cache-Q1).
- `PROOF_CACHE=refresh` (O-Cache-1): crate-scoped purge under the lock, physical validation, `mktemp -d` staging;
  `-- --clean` keeps the cache. tools/prove_cold.sh pruning uses the same staging (A-Cache-Q3).
- Docs: docs/guide/how-to/prove-incrementally.md, AGENTS.md, script headers, Makefile comment.

## Decisions
O-Cache-1..4 (consensus orchestrator + Astra), A-Cache-Q1 (scrub), A-Cache-Q2 (whitelist B), A-Cache-Q3 (staging
fix, rule of 2026-12-14): see notes.md and questions.md.

## Accepted residual risks
- Within one gnatprove invocation, two obligations with byte-identical input share a key: a rejected answer can
  be replayed for the second before the post-scrub → transient false red, never a false green.
- Statistics truncated after an already complete proved answer are admitted.
- A malicious same-UID process tampering with a 0700 staging directory is outside the trust model.

## Operational notes for merge
- Existing `.proof-cache/<versions>/<crate>/vc/` entries (old layout, policy < 4) are never read again: dead weight,
  delete by hand. First local run after merge is cold.
- tools/prove_cold.sh refuses an old-format pruning intent (`.pruning-<name>`) left by a crash of main's version:
  retention then deletes nothing (WARNING, step RC unchanged) until a human removes it on that host.
- Warm runs now recompute VCs whose answers are not admitted.

## Evidence
- Reviews: Terra r1–r5 DO NOT SHIP (fixed; escalation Haiku → Sonnet → Opus), r6 SHIPS without findings.
- Tests: tools/test_prove_tools.sh 270 cases, tools/test_prove_cold.sh 212, gmake test-remote-gate 272.
- Real-prover demo (demo.md, final commit): main's tools B=64 ≠ C=8 (RED); branch B=8=C (GREEN).
- VPS fast line run 0bc3f0ee81ab464480a3db4a13214ef3 on b6dbe42a (heziode@paseo-agents), state=ok gate_rc=0:
  pre-review BASE=main 0 (5 s), dco 0 (1 s), ci-local-fast 0 (2071 s). Later commits touch workflow/ only.
