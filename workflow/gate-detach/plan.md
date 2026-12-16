# gate-detach — plan

Lot outillage : client de gate auto-détaché (décision humaine A-Detach-1, 2026-12-16). Branche `chore/gate-detach`,
base `main` = `origin/main` = d6ae9d44.

Problème : l'outil shell des agents coupe toute commande au premier plan vers 110 s ; le client `gmake remote-gate`
meurt pendant les longues étapes et le runner reprend par `--resume` (7 reprises sur une clôture tour).

Cible : `gmake remote-gate REMOTE_ARGS="…" DETACH=1` démarre le pilote détaché côté script et rend un identifiant ;
une commande d'attente bornée (~90 s), réentrante, rend l'état (en cours / tableau final + RC) et détecte un pilote
mort (consigne `--resume`). Mode premier plan inchangé (U5b l'utilise en parallèle).

| # | Tâche | Agent | Oracle | Statut |
|---|---|---|---|---|
| T0 | Interface : avis aveugle Astra high | Astra 2f0fd0e4 | consensus O-Detach-1 | oracle-passed |
| T1 | gate_detach.py + remote_gate `--detach` + attente + tests faux hôte | Haiku neuf | `gmake test-remote-gate`, test-gate-detach, shellcheck, awk 120 | in-progress |
| T2 | local_gate : équivalent détaché (si retenu en T0) | Haiku neuf | `gmake test-local-gate`, `tools/test_run_detached.sh` | todo |
| T3 | Doc : runner.md § WAIT, AGENTS.md § Remote hosts, aide Makefile | Haiku neuf | awk 120, cohérence revue | todo |
| T4 | Revue Terra aveugle par sous-lot (SHIPS) | Terra neuf/round | SHIPS | todo |
| T5 | Démo VPS : étape > 110 s attendue par la commande d'attente, sans reprise ; ligne VPS rapide (pre-review, dco, ci-local-fast) | runner Haiku | .rc vérifiés, head= | todo |
| T6 | report.md « prêt à merger » → parent | moi | — | todo |
