# proof-cache-key — plan

Mini-lot outillage (décision humaine 2026-12-20) : le cache VC local
`.proof-cache/<versions>/<crate>/vc` a rejoué des résultats périmés (lot U5b,
`libs/cli/src/aclida-cli-validation.adb`). Périmètre : `tools/` (prove*, tests), doc.
Jamais `libs/` ni `requirements/`. Interface des cibles gmake inchangée.

Base : main = origin/main = 1c93b4c4. Branche : chore/proof-cache-key.

| Tâche | Agent | Statut |
|---|---|---|
| T1 diagnostic + test de reproduction (lecture seule, /tmp) | Sonnet 5.5 34e6281e | oracle-passed |
| T2 conception (position orchestrateur → avis Astra aveugle) | Astra 7f146ff9 | in-progress |
| T3 correctif clé + `--clean` vide le cache + test | Haiku 5.5 | todo |
| T4 doc (prove-incrementally.md, AGENTS.md) | Haiku 5.5 | todo |
| T5 revue Terra aveugle (neuf par round) | Terra | todo |
| T6 ligne rapide VPS (pre-review BASE=main, dco, ci-local-fast) + démo rouge/vert | runner Haiku | todo |
