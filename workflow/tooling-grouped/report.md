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

### Lot propriétaire de libs/cli/src (U5e ou suivant)
- libs/cli/src/aclida-cli-conversion_boundary.adb:9 et .ads:17 : commentaires citant le scénario ACLIDA_CONVERSION_PROBE,
  retiré par TG7 (ccbc0e0c) ; à corriger par le lot qui possède ces fichiers.
