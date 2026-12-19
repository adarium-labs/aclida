# Plan — proof-archive-retention

Mini-lot outillage : la rétention des archives de preuve supprime vraiment (A-Ret-1, humain 2026-12-19) ;
correction du plantage de `tools/remote_gate.sh` sur un `.meta` vide. Périmètre : `tools/` + tests, doc
(AGENTS.md, runner.md). Interface des gates inchangée (étapes, .rc, options).

| # | Tâche | Agent | Oracle | Statut |
|---|-------|-------|--------|--------|
| 0 | Avis aveugle sur les garde-fous | Astra | consensus | oracle-passed (O-Ret-1..8) |
| 1 | prove_cold.sh : suppression réelle + tests + doc | Haiku | tests, shellcheck | oracle-passed (97059f3d) |
| 2 | remote_gate.sh : .meta vide → échec + test | Haiku | tests, shellcheck | oracle-passed (8bcadeb5) |
| 3 | Revue aveugle (diff 1+2) | Terra | SHIPS | oracle-passed (SHIPS r1) |
| 4 | Ligne rapide VPS (pre-review, dco, ci-local-fast) | runner | RC 0 | oracle-passed (a25f678c) |
| 5 | Démo faux slug VPS (3e archive, df) | runner | df + ls | oracle-passed (démontré) |
| 6 | Rapport « prêt à merger » au parent | orchestrateur | report.md | oracle-passed |
