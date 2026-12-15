# tooling-gates — fiabiliser les gates de clôture
Base: 86640c81  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-gates  Branche: chore/tooling-gates

Objet (a)-(h) : notes.md § Objet. Cartographie : notes.md § Exploration. Décisions : notes.md O-Tool-1..6.
Sous-lots séquentiels (un seul écrivain dans le worktree), codeur Haiku neuf chacun. Chaque sous-lot : test
reproductible dans la suite de tests des scripts (`tools/test_*.sh`, cibles `gmake test-*`), shellcheck,
`awk 'length > 120'`, revue Terra aveugle → SHIPS (seuls P0/P1 bloquent).

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| E | Exploration outillage (a-h + backlog) | Haiku lecture seule ecb46568 | oracle-passed | 0 | notes.md § Exploration |
| D | Avis aveugles : Astra 114c7cd8 (conception), Terra fac2b246 (classement) | Codex | oracle-passed | 0 | O-Tool-1..6 |
| T1 | (a) O-Tool-1 : étape `prove` froide (archive mv, PROOF_CACHE=off, pas d'amorçage partagé) + test faux hôte | codeur | todo | 0 | |
| T2 | (c) O-Tool-3 : prove.sh --unit RC 0/1/2, libellés ; test faux alr | codeur | todo | 0 | |
| T3 | (e) PRE_REVIEW_ALLOW transmis à l'étape pre-review (remote + local) ; (h) local-gate écrit toujours un .rc (trap, refus avant lancement) ; tests | codeur | todo | 0 | |
| T4 | (b) O-Tool-2 : étape `build-all-crates` avant test-cli, `--release` explicite ; test faux alr ; mesure sur main | codeur | todo | 0 | |
| T5 | (d) O-Tool-4 : MASKING sur unités ajoutées sans SPARK_Mode ; tests ; mesure sur main + historique | codeur | todo | 0 | |
| T6 | (g) doc runners : gabarit runner (engine/workflow), attente au premier plan, pas de moniteur, --resume, pas de toolchain --select (dev.md ×2, README workflow) | codeur (doc) | todo | 0 | |
| C | Clôture : rebase main, closing tour (créneau parent) + ci-local-fast, démonstration sans cache | runner | todo | 0 | |

Hors lot : (f) prémisse démentie, aucun changement (O-Tool-5) ; backlog classé en O-Tool-6 ; nettoyage des hôtes
partagés = Q1 (humain).
