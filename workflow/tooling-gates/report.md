# tooling-gates — rapport : PRÊT À MERGER

Branche `chore/tooling-gates`, base `origin/main` 86640c81 (main n'a pas bougé : fast-forward possible). Code gelé
et testé à **65432074** ; les commits postérieurs ne touchent que `workflow/tooling-gates/` (ce rapport, notes).
Rien poussé vers origin, rien fusionné. 51 commits (32 de code/doc listés ci-dessous + état de lot
`docs(workflow)`),
31 fichiers, +3663/−195. Tous `-s`, sans trailer IA, Conventional Commits (pre-review COMMITS PASS).

## Commits de code et de doc
| Sous-lot | Commits |
|---|---|
| T1 (a) étape `prove` froide | 33dd335d, ad9e422f, 14694215 (+38b1c674 question Q2) |
| T1b rétention + course remote_gate | 250a9c54, 22eaf483 |
| T2 (c) RC/libellés prove.sh | e40d7a88, 2e012be6, cb9a1611, 1287eb45 |
| T3 (e)+(h) dérogation explicite, .rc, signaux | 23dd018e, a395e20c, f30e8816, 34b103f4 |
| T4 (b) build-all-crates | c93bc3e1, 38e6b50f |
| T5 (d) MASKING SPARK_Mode explicite | 9caf3bec, 1e826c60, 638db27a, 5aa257a3, 75575486, c5db7383 |
| T6 (g) doc/gabarit runners | 7ea2948c, 7f2ac487, 3c57e67c, 0dd8fbba |
| P nettoyage + WAIT client mort | de3f76bb, eca41883, 3359e70a, 4eddd425, d50d906a, 65432074 |

## Correctifs → test → RC
Format : défaut → correctif → test reproductible (auto-test des scripts, RC 0) → revue.
- (a) clôture « sans cache » rejouant un cache périmé → étape `prove` = `tools/prove_cold.sh` : archive par `mv`
  `.proof-cache` + 7 `obj/gnatprove` du worktree dans `<état>/proof-archive/<UTC>/` (moves.txt), puis
  `PROOF_CACHE=off` ; plus d'amorçage depuis le clone partagé ; garde 2 archives, autres → `trash` (A-Tool-1) →
  `gmake test-prove-cold` 97/97 (sentinelles, mv échoué, lien hors worktree, resume, rétention R0-R6),
  `test-remote-gate` 221, démonstration réelle tour ci-dessous → T1 SHIPS 84caa14e, T1b SHIPS 219997f2.
- test remote_gate intermittent (198/199) → course `.rc`/vivacité et `.pid` effacé corrigées (state_script) →
  `test-remote-gate` ×3 verts, reproduction avant/après → T1b SHIPS.
- (b) closing sans build -gnatwe par crate → étape `build-all-crates` avant `test-cli`, `--release` réel à la
  passe release → `gmake test-build-all-crates` 11 (faux alr, mutant détecté) → T4 SHIPS 9cf45100.
- (c) prove-unit RC 0 avec findings, « all proved » trompeur → `--unit/--subp/--changed` RC 1 si un finding
  reste (baseline comprise), ligne « findings = baseline / NEW », « all proved » seulement sans finding, « no
  analysis » si rien analysé ; preuve complète et prove-diff : RC inchangés → `gmake test-prove-tools` 74
  (mutants) → T2 SHIPS 026d7789.
- (d) MASKING aveugle aux unités sans SPARK_Mode → toute .ads/.adb AJOUTÉE sous libs/<crate>/src/ porte un
  SPARK_Mode explicite (aspect, pragma légal, pragma de config ; instanciation : pragma de config) ; forme non
  reconnue → FAIL « undetermined » → `gmake test-pre-review` 110 (RC + message, mutants) → accepté O-Tool-9.
- (e) PRE_REVIEW_ALLOW non transmis → argument explicite `pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING`, validé,
  visible (commande, `.meta` `command=`, ligne `waiver:`), aucun relais d'environnement → `test-local-gate` 136,
  `test-remote-gate` 221 → T3 SHIPS 54fcc25b.
- (f) -gnatW8 non transmis → aucun changement : prémisse démentie sur main (O-Tool-5) → consensus Astra.
- (g) runners rendant la main avec un moniteur → `engine/workflow/runner.md` (gabarit ; § WAIT au premier plan
  borné ; client mort → .rc hôte + `--resume`), renvois README/dev.md ×2, AGENTS.md →
  `gmake check-workflow` 0 → T6 SHIPS 383649c7, P SHIPS 74f743e5 et 2d80fcb6.
- (h) local-gate sans .rc → `.rc` pour toute étape lancée (INT/TERM/HUP : 128+N, signal au groupe, `flock -F`,
  finalisation unique), `lost` = échec, hooks de test sous opt-in → `test-local-gate` 136, `test-run-detached` →
  T3 SHIPS, P SHIPS.

## Clôture (vérifiée par l'orchestrateur : chaque .rc et head= des .meta lus par ssh)
Tour `pc-amd@pc-amd-wsl`, preset `closing`, scripts de la branche, run 2026-12-16 03:25-03:57 CET :
| Étape | RC | Durée | head |
|---|---|---|---|
| build-dev / build-style-dev / -release / build-release | 0 ×4 | 23 / 4 / 2 / 42 s | 65432074f79b |
| build-all-crates | 0 | 93 s | 65432074f79b |
| test-cli (3161 tests) / e2e | 0 / 0 | 102 / 207 s | 65432074f79b |
| prove (froide) | 0 | 564 s | 65432074f79b |
| prove-diff ×7 (common 8/8, style 8/8, cli 112/112, autres 0 ; aucun nouveau) | 0 ×7 | 0-3 s | 65432074f79b |
| flow (« libs/cli now passes flow analysis ») | 0 | 11 s | 65432074f79b |
| coverage (89,79 % ≥ baseline 87,34 % ; aucun fichier en hausse) | 0 | 249 s | 65432074f79b |
| reqs / pot / dco | 0 ×3 | 44 / 26 / 0 s | 65432074f79b |
| pre-review BASE=main (tout PASS, aucune dérogation) | 0 | 1 s | 65432074f79b |
| ci-local-fast (VPS `heziode@paseo-agents`, « PASS workflow-push 1970s ») | 0 | 1973 s | 65432074f79b |

21/21 + ci-local-fast RC 0. Ligne VPS antérieure @18d8c21c (14 étapes, closing sans preuve + ci-local-fast) :
14/14 RC 0.

Démonstration du chemin sans cache réel (tour, même commit, 2e lancement `prove` + 7 prove-diff) : le worktree de
slug contenait le `.proof-cache` et les 7 `obj/gnatprove` (2,3 Go) de la clôture ; `prove.log` : « prove_cold:
archive …/proof-archive/20261216T025956Z (8 source(s)) » puis « proving from a cold start (PROOF_CACHE=off …) » ;
moves.txt : `.proof-cache` + 7 `libs/<crate>/obj/gnatprove` ; nouveaux `last-run.txt` tous postérieurs au début de
prove ; prove RC 0 (569 s), prove-diff ×7 RC 0, aucun nouveau finding. Clone partagé `~/workspaces/aclida-next` :
`git status` vide, HEAD 86640c81, aucun `.proof-cache` (jamais touché). Au premier lancement de la clôture, le
worktree de slug était neuf : archive « 0 source(s) », moves.txt vide (normal).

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
argumenté à Astra ; acceptée par le parent (2026-12-15). `tools/prove.sh --unit` rend 1 (`gmake prove-unit` : 2)
dès qu'un finding existe, baseline comprise ; `prove-diff` reste le verdict ; ligne « findings = baseline /
NEW findings » sans effet sur le RC.

Autres arbitrages : parent — `lost` local = échec (aligné sur remote) ; consigne « lancement détaché du client »
retirée (allowlist + règle gmake seul), option A + piste C au backlog. Réponse humaine : A-Tool-1 (Q1) = rétention
N=2 archives de preuve par slug, anciennes → corbeille.

## Ruptures d'interface pour U5b (à prendre au rebase)
- `tools/prove.sh --unit|--subp|--changed` : RC 1 (`gmake prove-unit` : 2) dès qu'un finding de l'unité reste, même
  égal à la baseline ; lire « findings = baseline / NEW findings » ; verdict = `gmake prove-diff` (O-Tool-3).
- Étape de gate `prove` : froide (preuve complète, ~10 min tour, ~40 min VPS), archive l'état de preuve du worktree
  de slug, plus d'amorçage partagé ; plus de `mv` manuel avant une clôture (règle 6 remplacée par l'étape). Nom
  d'étape et fichiers .rc inchangés. Rétention 2 archives par slug (`REMOTE_GATE_PROOF_ARCHIVES_KEEP`).
- Preset `closing` : une étape de plus, `build-all-crates`, avant `test-cli` (anciens noms et .rc conservés).
- pre-review MASKING : toute .ads/.adb AJOUTÉE sous libs/<crate>/src/ doit déclarer un SPARK_Mode explicite (corps
  de paquet compris ; instanciation : `pragma SPARK_Mode (On);` avant l'unité) ; Off = dérogation humaine.
- Dérogation pre-review : `pre-review:BASE=main:PRE_REVIEW_ALLOW=<CAT>` ; une variable exportée n'est plus relayée.
- `remote_gate.sh --resume` : réutilise un résultat seulement si même commit ET même commande (`command_b64`) ; les
  états d'avant ce lot sont relancés. `.meta` gagne `command=` (additif).
- local-gate : une étape `lost` fait échouer le run ; sur INT/TERM/HUP l'étape (groupe de processus) est arrêtée,
  SIGKILL après 10 s de grâce.

## Écarts des runners de clôture (consignés)
- Runner VPS @18d8c21c (e9f938fc) : 3e reprise lancée en tâche de fond Bash (contraire à runner.md § DO NOT).
- Runner ci-local-fast @65432074 (a1362b78) : client enveloppé deux fois dans `timeout 95/90` (hors gabarit ;
  sans effet sur le résultat, repris par `--resume`).
- Runner tour (c919076a) : un `pgrep -f` sur un motif de sa propre commande (sans effet).
- Tous : client coupé par `ctx_shell` (7 reprises tour, 2-3 VPS) ; le runner C2 observe que `kill -0` du PID client
  local ne voit pas le job auto-détaché par l'outil → suivi par `.owner`/fichiers pid de l'hôte.

## Actions humaines
- Merge / push : décision humaine (rien poussé ; aucune exemption, aucune baseline modifiée).
- Piste C : client gate auto-détaché ou exception d'allowlist `setsid`/`nohup` pour les runners (le gabarit actuel
  coûte une reprise par coupure de ~110 s).
- CLAUDE.md (non versionné, checkout principal) § Toolchain : la liste du preset `closing` (:98) ne mentionne ni
  `build-all-crates` ni les deux étapes style ; la consigne « mv du .proof-cache avant clôture » est obsolète.
- Suivi preuve 1.0.0 (hors périmètre) : sur main, 80 des 371 .ads/.adb de libs/*/src n'ont pas de SPARK_Mode
  explicite (dont 43 corps de paquet, ex. aclida-cli-hooks.adb, aclida-cli-completion-shells-registry.adb : corps
  non analysés par GNATprove) ; la baseline cli (112) sous-estime donc la dette de preuve.
- Disque hôtes : chaque archive de preuve pèse ~2,3 Go ; rétention 2 → ~4,6 Go par slug (plus le worktree).
- Items O-Tool-6 restants : .ali gnatprove 15 des libs sœurs partagées ; `alr toolchain --select` ;
  `~/.alire/bin/gnatprove` FSF 15 dans le PATH ; nettoyage des anciens worktrees/états scratch des hôtes.

## Backlog
- Client `remote_gate` qui meurt après le lancement d'une étape (cas U5b : sortie tronquée à « launched prove »,
  aucun tableau final) : cause plausible côté outils agent, pas script — coupure à ~110 s d'une commande au
  premier plan par `ctx_shell`, ou fin de tour de l'agent qui tue son shell. Mitigé par la doc (runner.md § WAIT :
  `kill -0` du client, lecture des .rc hôte, `--resume`). Piste : un client qui se détache lui-même et rend un
  identifiant d'attente, ou exception d'allowlist humaine pour `setsid`/`nohup` (option C du parent, 2026-12-16 ;
  décision humaine éventuelle ; la consigne de lancement détaché a été retirée : allowlist + règle gmake seul).
- P3 O-Tool-9 : le lecteur MASKING accepte `with SPARK_Mode (On)` et ignore un second pragma SPARK_Mode invalide
  après un mode valide (tools/pre_review.sh:460, :591, :595) ; code non compilable, sans effet sur main.
- `flock -F` non couvert par un test discriminant (masqué par le relais au groupe) ; descendant en `setsid` non
  atteint par le relais de signal (documenté) ; branche « survivant après SIGKILL » non testée.
- Hors lot (O-Tool-6) : regen_pot -j0 (prémisse démentie), filtre AUnit (code Ada libs/cli), prove-flow.txt (rien
  à faire), binaire cli lancé depuis libs/cli/tests (déjà respecté).
