# format-drift — notes (orchestrateur)

Lot FORMAT : reformater tout le dépôt (`gmake format-all`), commit `style:` unique, blancs seulement.
Branche `style/format-drift`, base main = origin/main = 14a155d4.
Parent : 0f56a99f-5c28-4a44-9d69-e8b886667807 (srv_tKppX7rQUaTw).

## Faits établis (2026-12-22)
- Étape CI « gnatformat drift check » (`.github/workflows/ci.yml:780`, étape `:825-826`) :
  `make format-all && git diff --exit-code` ; gnatformat installé par `tools/ci/ci_tools.sh install gnatformat`
  (pin `gnatformat=26.0.0`, `tools/ci/ci_tools.sh:52`).
- gnatformat local : `~/.alire/bin/gnatformat` = GNATformat 26.0.0 (976b276ba6) → même version que la CI.

## Plan
| Tâche | Agent | Statut |
|---|---|---|
| T1 format-all + preuve blancs + commit | codeur Haiku ddbed682 (archivé) | oracle-passed : 65373ded, 15 fichiers libs/cli, preuve rejouée par l'orchestrateur diff=0 long=0 |
| T2 revue bornée de la preuve | Terra e1d5cac1 (archivé) | SHIPS r1 ; P2 non bloquant : script filtré *.ads/*.adb, tr -d masquerait un blanc dans un littéral, suppression → échec brut. Contrôles indépendants Terra : non-blancs 15/15 égaux, littéraux chaîne/caractère 15/15 égaux, config vide, >120 vide, trailers OK. P2 consigné, non corrigé (le commit ne contient que 15 .ads/.adb M + 2 fichiers de preuve A). |
| T3 gate VPS (pre-review:BASE=main dco ci-local-fast coverage[=check-coverage]) + local check-client + 3 sondes | runner Haiku 4b993c18 (archivé) | run 61d77d5855cc4a4f8a4f822671a3780e, HEAD 65373ded (vérifié .rc/.meta par ssh) : pre-review 0, dco 0, coverage 0 (2584 s), ci-local-fast 2 (2998 s : 6 « Job succeeded », échec = nettoyage conteneur docker d'act « context deadline exceeded », original error nil). Local HEAD 65373ded : check-client 0, check_help_surface 0, check_framework_only 0, check_execution_context 0 ; les 3 sondes aussi Success dans ci-local-fast. |
| T3b relance ci-local-fast seul (RC propre) | runner Haiku 269f6540 (archivé) | oracle-passed : run 7e913da06126413f8702186c1f218edd, RC 0, 2677 s, HEAD 65373ded (vérifié par ssh) |
| T4 report.md + message parent | orchestrateur | oracle-passed ; lot prêt à merger (merge/push = humain) |

Remarque : `.serena/project.yml` modifié dans le worktree par l'outil Serena (hors lot, non committé, à ne pas toucher).
check-client et les sondes ne sont pas des étapes de `tools/gate_steps.txt` → runner local sous flock.
| T4 report.md + message parent | orchestrateur | todo |

## Décisions
(aucune pour l'instant ; planification pure)

## Agents
