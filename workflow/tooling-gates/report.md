# tooling-gates — rapport

(en cours ; rempli à la clôture)

## Décisions prises sans l'humain
| Id | Décision | Avis Codex | Note |
|---|---|---|---|
| O-Tool-1 | étape de gate `prove` froide (archive mv, sans cache) | Astra 114c7cd8, consensus | |
| O-Tool-2 | étape `build-all-crates` dans closing | Astra, consensus | une ligne de plus |
| O-Tool-3 | `--unit` RC 1 sur tout finding ; libellés | Astra ; ralliement | accepté parent |
| O-Tool-4 | MASKING sur unités ajoutées sans SPARK_Mode | Astra, consensus | verdict modifié |
| O-Tool-5 | (f) prémisse démentie, aucun changement de .gpr | Astra, consensus | accepté parent |
| O-Tool-6 | classement backlog (9 points) | Terra fac2b246, consensus | accepté parent |
| O-Tool-7 | Q2 : `flow` reste incrémentale (après le prove froid) | Terra 84caa14e, consensus | écart connu |
| O-Tool-8 | MASKING : SPARK_Mode EXPLICITE sur toute unité ajoutée | Astra 7a8534d9, consensus | rupture U5b |
| O-Tool-9 | T5 r3/r4 : findings sur formes refusées par GNAT → P3 | Terra 434d4005, consensus | accepté parent |

O-Tool-9 : T5 avait 4 refus (Haiku ×2, Sonnet ×2). GNAT 16.1.0 (`gcc -c -gnat2022`) rejette les formes en cause :
`package Extra with SPARK_Mode (On) is` → `error: missing "is"` ; `pragma SPARK_Mode => On;` (configuration, ou
second pragma de tête de section) → `error: missing "("`. Une telle unité ne compile pas : elle ne peut ni passer la
clôture ni masquer de preuve. Reclassées P3 (backlog) ; règle de sévérité du lecteur MASKING : P0/P1 seulement si
une forme acceptée par GNAT neutralise la preuve ou contourne la convention. Appliquée selon la règle humaine du
2026-12-14 (échelle épuisée + revue Codex bornée qui confirme) ; acceptée par le parent.

O-Tool-3 : divergence initiale (orchestrateur : RC ≠ 0 seulement pour findings nouveaux) levée par ralliement
argumenté à Astra ; acceptée par le parent (2026-12-15). `prove-unit` rend 1 dès qu'un finding existe, baseline
comprise ; `prove-diff` reste le verdict ; la sortie ajoute une ligne « findings = baseline » / « findings
nouveaux » (sans effet sur le RC).

Réponse humaine : A-Tool-1 (Q1) = rétention N=2 archives de preuve par slug, anciennes → corbeille.

## Correctifs → test → RC

## Clôture

## Ruptures d'interface pour U5b
- `gmake prove-unit` / `tools/prove.sh --unit` : RC 1 dès qu'un finding de l'unité reste, même égal à la baseline
  (O-Tool-3). Lire la ligne « findings = baseline / nouveaux » ; le verdict reste `gmake prove-diff`.
- Étape de gate `prove` (remote-gate/local-gate) : froide ; archive le `.proof-cache` et les `obj/gnatprove` du
  worktree vers `$REMOTE_GATE_STATE/proof-archive/<UTC>/` avant de prouver ; plus d'amorçage depuis le clone
  partagé quand `prove` est demandé ; durée = preuve complète. Nom d'étape et fichiers .rc inchangés. Garde les
  2 dernières archives par slug (REMOTE_GATE_PROOF_ARCHIVES_KEEP), les autres → `trash` (A-Tool-1).
- pre-review MASKING : toute unité .ads/.adb AJOUTÉE sous libs/<crate>/src/ doit porter un SPARK_Mode explicite
  (`with SPARK_Mode => On` / `pragma SPARK_Mode (On);`, corps de paquet compris ; Off = dérogation humaine),
  sinon MASKING FAIL (O-Tool-8).

## Backlog
- Client `remote_gate` qui meurt après le lancement d'une étape (cas U5b : sortie tronquée à « launched prove »,
  aucun tableau final) : cause plausible côté outils agent, pas script — coupure à ~110 s d'une commande au
  premier plan par `ctx_shell`, ou fin de tour de l'agent qui tue son shell. Mitigé par la doc (runner.md § WAIT :
  `kill -0` du client, lecture des .rc hôte, `--resume`). Piste : un client qui se détache lui-même et rend un
  identifiant d'attente, ou exception d'allowlist humaine pour `setsid`/`nohup` (option C du parent, 2026-12-16 ;
  décision humaine éventuelle ; la consigne de lancement détaché a été retirée : allowlist + règle gmake seul).
- P3 O-Tool-9 : le lecteur MASKING accepte `with SPARK_Mode (On)` et ignore un second pragma SPARK_Mode invalide
  après un mode valide (tools/pre_review.sh:460, :591, :595) ; code non compilable, sans effet sur main.
