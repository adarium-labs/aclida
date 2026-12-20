# proof-cache-key — plan

Mini-lot outillage (décision humaine 2026-12-20) : le cache VC local
`.proof-cache/<versions>/<crate>/vc` a rejoué des résultats périmés (lot U5b,
`libs/cli/src/aclida-cli-validation.adb`). Périmètre : `tools/` (prove*, tests), doc.
Jamais `libs/` ni `requirements/`. Interface des cibles gmake inchangée.

Base : main = origin/main = 1c93b4c4. Branche : chore/proof-cache-key.

| Tâche | Agent | Statut |
|---|---|---|
| T1 diagnostic + test de reproduction (lecture seule, /tmp) | Sonnet 5.5 34e6281e | oracle-passed |
| T2 conception (Astra 7f146ff9 ; Q1 → A, humain) | Astra 7f146ff9 | oracle-passed |
| T3a génération + refresh + admission (non câblée) | Haiku a82092e2 | oracle-passed |
| T3b..T3h câblage, liste blanche, correctifs r1–r5 (Haiku→Sonnet→Opus) | voir notes | oracle-passed (r6 SHIPS) |
| T4 doc (prove-incrementally.md, AGENTS.md) | Haiku 688e7f32 | oracle-passed |
| T5 revue Terra aveugle (neuf par round) | Terra r1..r6 | oracle-passed (r6 SHIPS) |
| T6 ligne rapide VPS (pre-review BASE=main, dco, ci-local-fast) + démo rouge/vert | runner Haiku 3911bafe, 15d8466c | oracle-passed |
