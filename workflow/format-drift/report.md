# format-drift — rapport de clôture

Objet : la CI planifiée du 2026-12-21 (sur 52ab9876) a échoué à l'étape « gnatformat drift check »
(`.github/workflows/ci.yml:780`, commande `make format-all && git diff --exit-code`, gnatformat pin 26.0.0).
Le lot reformate tout le dépôt avec `gmake format-all` (gnatformat 26.0.0 local = pin CI).

## Commits (base main = 14a155d4)
- `65373ded` style: apply gnatformat to the whole repository (signé, aucun trailer IA) : 15 sources Ada,
  toutes dans `libs/cli` (8 src, 5 tests, 2 examples), plus la preuve
  `workflow/format-drift/whitespace_proof.sh` et sa sortie `whitespace_proof.txt`.
- commit `docs(workflow)` : notes.md et ce rapport (aucun code).

## Preuve « blancs seulement »
- Script : flux non blanc (`tr -d ' \t\r\n\f\v'`) identique main ↔ commit pour chaque fichier :
  `files=15 ok=15 diff=0`, `generated=0 long=0` ; rejoué par l'orchestrateur (RC 0) et par la relectrice.
- Revue Terra (neuve, à l'aveugle) : **SHIPS** au round 1. Contrôles indépendants : non-blancs 15/15 égaux,
  littéraux chaîne et caractère 15/15 égaux, aucun `config/*_config.*`, aucune ligne > 120.
  P2 non bloquant consigné : le script se limite aux `*.ads`/`*.adb` et `tr -d` masquerait un blanc dans
  un littéral (couvert ici par le contrôle de littéraux de la relectrice).
- Fichiers écartés : **aucun**.
- Contrôle de format complet (commande CI rejouée en local par le codeur) : `gmake format-all && git diff
  --exit-code` → 0 sur les sources (seul `.serena/project.yml`, modifié par l'outil Serena hors lot et non
  committé, apparaissait au diff brut).

## Gates (HEAD testé 65373ded ; .rc et .meta vérifiés par l'orchestrateur)
| Étape | Hôte | Run | RC | Durée |
|---|---|---|---|---|
| pre-review (BASE=main) | paseo-agents | 61d77d5855cc4a4f8a4f822671a3780e | 0 | 26 s |
| dco | paseo-agents | 61d77d58… | 0 | 0 s |
| coverage (coverage-test, coverage-report-xml, check-coverage) | paseo-agents | 61d77d58… | 0 | 2584 s |
| ci-local-fast (1er passage) | paseo-agents | 61d77d58… | 2 | 2998 s |
| ci-local-fast (relance) | paseo-agents | 7e913da06126413f8702186c1f218edd | **0** | 2677 s |
| check-client | local | — | 0 | — |
| check_help_surface.sh | local | — | 0 | — |
| check_framework_only.sh | local | — | 0 | — |
| check_execution_context.sh | local | — | 0 | — |

Le RC 2 du premier ci-local-fast : 6 « Job succeeded », échec dans le nettoyage de conteneur docker d'act
(`failed to remove container … context deadline exceeded`, original error nil) ; non reproduit à la relance.
Les trois sondes de compilation ont aussi réussi dans ci-local-fast (job AUnit, step « Compile-time probes »).

## Décisions
Aucune décision O-Fmt-n : rien n'a demandé d'arbitrage (pas d'écart, pas de waiver, pas d'API).

## Agents (tous archivés)
codeur Haiku ddbed682 ; relectrice Terra e1d5cac1 ; runners Haiku 4b993c18, 269f6540.

## Suite
Merge et push : à l'humain. Pas de nouveau gate nécessaire pour le commit docs (workflow/ uniquement).
