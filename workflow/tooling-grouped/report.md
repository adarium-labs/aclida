# tooling-grouped — rapport de lot (en construction)

## Décisions prises sans l'humain
(à compléter à la clôture : O-TG-1..n de notes.md)

## Backlog par destinataire

### Outillage
- Mini-lot CI `mode=none` (A-TG-6, humain 2026-12-27) : sur main, tools/ci/ci_plan.sh garde FAST_JOBS (push sur une
  branche avec PR ouverte) ou FULL_JOBS (schedule dont le SHA a déjà un run vert) quand MODE=none ; la liste devrait
  être vide (tous les jobs dépendent de `needs.plan.outputs.jobs`, confirmé par la revue Terra r1 de TG4). Mini-lot
  dédié après TG, avec table événement → jobs avant/après ; réduit le coût CI de ces deux cas.
- tools/i18n_extract : warnings de compilation préexistants (i18n_extract-pot.adb:126 -gnatwk ; i18n_extract-walk.adb:15
  ×2 -gnatwr, `Analysis` déjà visible), vus par TG6a, non corrigés (hors objectif).
- Baseline de preuve tools/proof_baseline/cli.txt : contenu ancien décoré (`[provers …]`, `gave up`, `e.g. when`) ;
  l'écriture est déjà normalisée (TG6b, fait démenti de A-TG-3) ; réécrire la baseline au format normalisé = commit
  baseline dédié, décision humaine, diff exact (aucun finding changé).
