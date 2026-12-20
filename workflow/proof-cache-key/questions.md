# proof-cache-key — questions (ajout seul)

## Q1 (2026-12-20) — mécanisme d'admission du cache VC — ouverte, relayée au parent
Voir message parent ; options A (scrub avant/après) et B (adaptateur memcached loopback).

A-Cache-Q1 (humain via parent, 2026-12-20) : option A — scrub du vc/ de la crate et des dépendances avant et
après chaque invocation, sous verrou ; risque résiduel (faux rouge transitoire intra-exécution) accepté et
documenté. O-Cache-1..4 acceptés.

## Q2 (2026-12-20) — formes de sortie prouvée admises au rejeu — relayée au parent
A-Cache-Q2 (humain via parent, 2026-12-20) : option B — liste blanche exacte et ordonnée Z (z3 unsat + stats)
+ W (lignes `WARNING: (N,36): pattern does not contain all quantified variables.` avant z3 unsat + stats)
+ C1 (cvc5 : une seule ligne `unsat`, puis `(error "Can't get-info :reason-unknown when the last result wasn't
unknown!")`, puis statistiques) + C3 (alt-ergo : ligne `Valid` selon `alt_ergo_gnatprove_smt2.drv:11`, puis
`unsat`) ; C2 (réponses multiples, get-model) rejeté ; tout texte inattendu → rejet. Tests : un cas par forme
admise ; négatifs : forme proche altérée, non-réponse précédée d'une ligne blanchie, réponse tronquée avant unsat.

## Q3 (2026-12-20) — échelle d'escalade épuisée (revue r5, P1 nom de transit de refresh) — relayée au parent
A-Cache-Q3 (parent, règle humaine permanente 2026-12-14, 2026-12-20) : option A — Terra borné confirme à l'aveugle
le correctif `mktemp -d` ; s'il confirme, Opus neuf l'applique (test de collision) à refresh ET au schéma
`.pruning-<name>` de tools/prove_cold.sh ; round r6 Terra neuf ; refus r6 → retour au parent.
