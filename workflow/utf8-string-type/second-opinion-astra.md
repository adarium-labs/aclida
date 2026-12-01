# Second opinion — Codex Astra (gpt-6.2-astra, high), agent 6fa635c6, 2026-12-01
Input: docs at d520b3e8, open questions of every phase-1 document. Read-only, judged independently.

1. Q1 SPARKlib UTF-8 acquisition — vendor a renamed, private SPARKlib subset for the prototype; pin source
   commit, record the patch, find which units GNAT 16.1 actually needs before maintaining the full closure.
   Path pin burdens downstream builds; original unit names risk collisions with a future release. Keep the
   equivalence lemma private: ADR-0045:118 exposes the vendor name in the public ghost contract (switching
   upstream would then be client-visible). Budget closing 2 client checks + 1 library check
   (/tmp/gnat16-check/sparkutf8/obj/gnatprove/gnatprove.out:37, :165).
2. Q2 anystrings Unicode helpers — copy selectively for 1.0 (case mapping, tables, generator provenance,
   regression cases; maximal-subpart replacement, proved). Replacement body is SPARK Off today
   (anystring/src/anystrings_utf_8_replace.adb:17); 3x expansion bound (.ads:91) is a real ingress obligation.
   Third option: shared Unicode-only crate. Name an owner for Unicode updates.
3. Q3 Windows raw getter — if "raw" promises native identity, prefer lossless ingress (WTF-8 or a
   Windows UTF-16 accessor) with a route back to wide OS calls. Accepting GNAT's converted bytes is cheapest
   but is an explicit exception to D3; changing bytes after 1.0 is observable. GNAT flags unverified.
4. Q4 interop — ship verified conversion examples for all three libraries incl. how a SPARK caller
   establishes validity; adapter crates later on demand. UXStrings operation still unidentified (ADR:290).
5. Q-R1 CONOPS — approve backend-clause removals; keep leaf 3.5 under Values; specify valid text,
   replacement per maximal ill-formed subpart, raw value per occurrence; verification mechanism to LLRs.
6. Q-M1 proof cadence — full CLI proof diff on each independently merged sub-lot; changed-unit proofs
   between merges; alternative: integration branch with NEW = 0 before each grouped merge. Cadence is
   planning, relaxing the merge gate needs the human. Reconcile the two checkpoint schedules
   (migration-plan.md:60 vs :133).
7. Q-M2 lot 3b — keep frozen; rebase after migration, before K3; remove the diagram's `3b → U5e`
   prerequisite under the wait option (migration-plan.md:81, :106).
8. Q-F1 forum — split: design decision + measured SPARKlib result now, literal proofs after U0; omit Windows
   claims; give versions and proof level (forum-draft.md:110).
Missed human choice: does 1.0 guarantee raw recovery for ENVIRONMENT values as well as argv? D3 names argv;
proposed leaf 3.5 extends it to the environment (requirements-changes.md:37).
