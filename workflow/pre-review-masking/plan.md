# pre-review-masking — plan

Lot : MASKING de `tools/pre_review.sh` reconnaît un Off préexistant reformaté par gnatformat.
Périmètre : `tools/pre_review.sh`, `tools/test_pre_review.sh`, doc associée (en-tête du script, AGENTS.md
§ pre-review). Jamais libs/ ni requirements/. Interface inchangée.

| # | Tâche | Agent | Statut |
|---|-------|-------|--------|
| D1 | Conception : position (notes.md) + avis Astra aveugle → O-Mask-n | Astra | in-progress |
| C1 | Code + tests (reformaté → N ; vrai ajout, On→Off, renommage+Off → F ; mutants) | Haiku neuf | todo |
| R1 | Revue aveugle | Terra neuf / round | todo |
| V1 | Démo U5b lecture seule + ligne rapide VPS (pre-review BASE=main, dco, ci-local-fast) | runner Haiku | todo |
| M | Rapport « prêt à merger » au parent | orchestrateur | todo |

Oracles C1 : `gmake test-pre-review` RC 0, `shellcheck tools/pre_review.sh tools/test_pre_review.sh` RC 0,
`awk 'length > 120'` vide sur les fichiers touchés, mutants tués.
