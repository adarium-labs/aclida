# Plan — proof-archive-retention

Mini-lot outillage : la rétention des archives de preuve supprime vraiment (A-Ret-1, humain 2026-12-19) ;
correction du plantage de `tools/remote_gate.sh` sur un `.meta` vide. Périmètre : `tools/` + tests, doc
(AGENTS.md, runner.md). Interface des gates inchangée (étapes, .rc, options).

| # | Tâche | Agent | Oracle | Statut |
|---|-------|-------|--------|--------|
| 0 | Avis aveugle Astra sur les garde-fous | Astra high | avis écrit, consensus/divergence | oracle-passed (O-Ret-1..8) |
| 1 | prove_cold.sh : suppression réelle + garde-fous + tests + doc | Haiku | test_prove_cold.sh, shellcheck, awk 120 | oracle-passed (97059f3d, 468411f6) |
| 2 | remote_gate.sh : .meta vide → étape en échec + test | Haiku | test_remote_gate.sh, shellcheck, awk 120 | oracle-passed (8bcadeb5) |
| 3 | Revue aveugle Terra (diff 1+2) | Terra | SHIPS | oracle-passed (SHIPS r1) |
| 4 | Ligne rapide VPS (pre-review BASE=main, dco, ci-local-fast) | runner Haiku | RC 0 partout | oracle-passed (run a25f678c) |
| 5 | Démo réelle faux slug VPS (3e archive supprime la plus ancienne, df avant/après) | runner Haiku | preuve df + ls | oracle-passed (démontré) |
| 6 | Rapport « prêt à merger » au parent | orchestrateur | report.md | oracle-passed |
