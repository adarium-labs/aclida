# tooling-gates — fiabiliser les gates de clôture
Base: 86640c81  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-gates  Branche: chore/tooling-gates

Objet (a)-(h) : notes.md § Objet. Cartographie : notes.md § Exploration. Décisions : notes.md O-Tool-1..6.
Sous-lots séquentiels (un seul écrivain dans le worktree), codeur Haiku neuf chacun. Chaque sous-lot : test
reproductible dans la suite de tests des scripts (`tools/test_*.sh`, cibles `gmake test-*`), shellcheck,
`awk 'length > 120'`, revue Terra aveugle → SHIPS (seuls P0/P1 bloquent).

| # | Tâche (détail sous le tableau) | Agent | Statut | Refus | Preuve |
|---|---|---|---|---|---|
| E | Exploration a-h + backlog | Haiku ecb46568 | oracle-passed | 0 | notes § Exploration |
| D | Avis aveugles conception + classement | Astra 114c7cd8, Terra fac2b246 | oracle-passed | 0 | O-Tool-1..6 |
| T1 | (a) étape `prove` froide | Haiku 7cabe978 | oracle-passed | 0 | ..14694215, Terra 84caa14e SHIPS |
| T1b | rétention N=2 archives (A-Tool-1) | Haiku b12d84e7 | oracle-passed | 0 | 22eaf483, Terra 219997f2 SHIPS |
| T2 | (c) RC et libellés de prove.sh | Haiku ×2 | oracle-passed | 1 | 1287eb45, Terra 026d7789 SHIPS |
| T3 | (e) PRE_REVIEW_ALLOW + (h) .rc toujours écrit | Haiku ×2 | oracle-passed | 1 | 34b103f4, Terra 54fcc25b SHIPS |
| P | Nettoyage P2/P3 T3 r2 + F4 (client mort) | Haiku ×2 | oracle-passed | 0 | 4eddd425, Terra 2d80fcb6 SHIPS |
| V | Ligne VPS (closing sans prove + ci-local-fast) | runner e9f938fc | oracle-passed | 0 | 14/14 RC 0 @18d8c21c |
| T4 | (b) étape `build-all-crates` | Haiku 939e3b72 | oracle-passed | 0 | 38e6b50f, Terra 9cf45100 SHIPS |
| T5 | (d) MASKING sur unités sans SPARK_Mode | Haiku ×2 ; Sonnet ×2 | oracle-passed | 4 | c5db7383, O-Tool-9 |
| T6 | (g) doc et gabarit runners | Haiku ×2 | oracle-passed | 1 | 0dd8fbba, Terra 383649c7 SHIPS |
| C | Clôture tour + ci-local-fast + sans cache | 3 runners | oracle-passed | 0 | 65432074, report.md |

- T1 : O-Tool-1 (archive mv, PROOF_CACHE=off, pas d'amorçage partagé) ; test faux hôte.
- T1b : A-Tool-1 : remote_gate.sh garde les 2 dernières archives `proof-archive/<UTC>` par slug, les autres →
  `trash` ; `trash` absent → avertissement, rien supprimé, jamais `rm` ; test faux hôte. + P2 T1 r1 :
  test_remote_gate.sh:563 rouge chez Terra (198/199), vert chez le codeur T1 : diagnostiquer, rendre déterministe.
- T2 : O-Tool-3 (`--unit` RC 0/1/2, « all proved » seulement sans finding) + ligne « findings = baseline /
  nouveaux » sans effet sur le RC (parent 2026-12-15) ; test faux alr.
- T3 : PRE_REVIEW_ALLOW transmis à l'étape pre-review (remote + local) ; local-gate écrit toujours un .rc (trap,
  refus avant lancement) ; tests.
- T4 : O-Tool-2 (avant test-cli, `--release` explicite) ; test faux alr ; mesure sur main.
- T5 : O-Tool-4 ; tests ; mesure sur main et l'historique récent.
- T6 : gabarit runner (engine/workflow) ; attente au premier plan, pas de moniteur, --resume, pas de
  `alr toolchain --select` (dev.md ×2, README workflow).
- C : rebase main, closing sur la tour (créneau parent) puis ci-local-fast ; démonstration du chemin sans cache.

Hors lot : (f) prémisse démentie, aucun changement (O-Tool-5) ; backlog classé en O-Tool-6 ; nettoyage des hôtes
partagés = Q1 (humain).
