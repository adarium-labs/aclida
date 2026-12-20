# pre-review-masking — plan

Lot : MASKING de `tools/pre_review.sh` reconnaît un Off préexistant reformaté par gnatformat.
Périmètre : `tools/pre_review.sh`, `tools/test_pre_review.sh`, doc associée (en-tête du script, AGENTS.md
§ pre-review). Jamais libs/ ni requirements/. Interface inchangée.

| # | Tâche | Agent | Statut |
|---|-------|-------|--------|
| D1 | Conception : position (notes.md) + avis Astra aveugle → O-Mask-1..3 | Astra 61d3a6b0 | oracle-passed |
| C1 | Code + tests règles A et B (O-Mask-1..3) + mutants | Haiku 0ff6b0c1, Sonnet e02e90d8 | oracle-passed |
| R1 | Revue aveugle | Terra r1-r4 | oracle-passed (SHIPS r3, r4) |
| V1 | Démo U5b + ligne rapide VPS (pre-review, dco, ci-local-fast) | runner f7ab53b5 | oracle-passed (b260986d) |
| M | Rapport « prêt à merger » au parent | orchestrateur | oracle-passed |

Oracles C1 : `gmake test-pre-review` RC 0, `shellcheck tools/pre_review.sh tools/test_pre_review.sh` RC 0,
`awk 'length > 120'` vide sur les fichiers touchés, mutants tués.
