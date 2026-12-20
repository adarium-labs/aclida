# pre-review-masking — rapport

Mini-lot outillage : la règle MASKING de `tools/pre_review.sh` ne fait plus échouer deux formes de
`SPARK_Mode => Off` équivalentes à la base ; tout Off réellement nouveau reste FAIL. Décision humaine
2026-12-20 : corriger l'outil plutôt qu'un waiver. Base main = origin/main = 1c93b4c4 (branche à jour).

## Statut : prêt à merger (décision humaine)

Tête : 8bded8d2. Commits : a3fa8eb9, 3415ca48 (docs workflow), 7bc551b9 (règles A et B), 1e613273 (journal),
ad250d48 (fix r1), b80bcc7c (fix r2), 8bded8d2 (tests M6). Rien poussé, rien mergé.

## Règles livrées (O-Mask-1..3, consensus orchestrateur + Astra 61d3a6b0)

- Règle A : en-tête de déclaration portant Off, reformaté (ex. 3 lignes → 1 par gnatformat) : même chemin,
  même portée qualifiée (paquets ; un en-tête dans un corps de sous-programme, tâche, protégé, entrée ou bloc
  est exclu), même en-tête normalisé, multiensemble HEAD ≤ BASE → NEEDS-EVIDENCE
  « reformatted pre-existing masking ».
- Règle B (extension du parent) : Off ajouté sur un corps x.adb → NEEDS-EVIDENCE
  « body Off under a spec Off in BASE » seulement si, dans BASE, la spec x.ads est Off et le corps n'a aucun
  SPARK_Mode propre (aspect ou pragma de sa partie déclarative), et si la spec reste Off dans HEAD.
  Appariement par profil exact, ou par nom unique sans surcharge quand seuls les types de paramètres changent.
- Tout le reste → FAIL, doute compris. Règle N existante, interface (options, format, codes retour) inchangées.
- Faux négatif admis : remplacement homonyme imitant exactement une migration de types (reste NEEDS-EVIDENCE).

## Preuves

| Contrôle | Résultat |
|---|---|
| Terra r1 44607bfa | DO NOT SHIP (2 P1 : portée paquets seule ; pragma du corps BASE) → ad250d48 |
| Terra r2 aed1b6b6 | DO NOT SHIP (2 P1 : `end;` sans nom ; pragma imbriqué) → Sonnet, b80bcc7c |
| Revue Terra r3 5b619b11 | SHIPS, 0 finding |
| Revue Terra r4 6e51096b (delta M6) | SHIPS, 0 finding |
| Mutants M1-M11 | 11/11 tués (M6 par « BASE declaration with SPARK_Mode aspect, no body », 8bded8d2) |
| `gmake test-pre-review` | RC 0, 158 cas (110 préexistants inchangés) |
| shellcheck, lignes ≤ 120 | RC 0, vide |
| VPS run b260986d, HEAD 8bded8d2 | `state=ok gate_rc=0` : pre-review 0, dco 0, ci-local-fast 0 (2074 s) |

Démo U5b (feat/utf8-u5b-arguments-command f4c0f331, lecture seule, `--base main`, 57 s) : avant, MASKING FAIL
sur 12 lieux ; après, MASKING PASS, arity.adb:451 en règle A, validation.adb 150, 175, 195, 207, 247, 268,
286, 308, 326, 350, 428 en règle B (11 corps, pas 4 : fait du brief corrigé), notes N existantes inchangées.

## Écarts et notes

- Le codeur a coupé des lignes > 120 colonnes préexistantes (27 dans le test, 4 dans le script) pour le gate.
- Deux directives shellcheck au niveau fichier (SC1091 déjà présent, SC2140), avec raison écrite.
- Escalade C1 : Haiku (2 refus) → Sonnet (SHIPS au premier round).
- Un pragma SPARK_Mode dans un bloc declare n'exclut plus le corps englobant (forme refusée par GNAT).
