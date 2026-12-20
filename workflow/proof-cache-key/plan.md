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
| T3b classification Terra + câblage scrub avant/après + faux prouveur compteur | Haiku 5.5 | in-progress |
| T4 doc (prove-incrementally.md, AGENTS.md) | Haiku 5.5 | todo |
| T5 revue Terra aveugle (neuf par round) | Terra | todo |
| T6 ligne rapide VPS (pre-review BASE=main, dco, ci-local-fast) + démo rouge/vert | runner Haiku | todo |
