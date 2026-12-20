# proof-cache-key — notes

## Faits d'entrée (U5b, 2026-12-20)
- `aclida-cli-validation.adb` : 6 tentatives → « step limit » (34 findings, dont `Max_Errors <= 32`) ;
  check seul → 46 steps ; `PROOF_CACHE=off` → 0 ; cache vide → 0 ; après déplacement de 3 586
  entrées écrites le 2026-12-20 (archive `/tmp/u5b-s5e-fix4/vc-archive-2026-12-20/`) → 0.
- `tools/prove.sh <crate> -- --clean` ne vide pas `vc/`.
- Clé actuelle du répertoire (O-Tool-1) : versions des prouveurs seulement
  (`tools/prove_lib.sh` `prove_version_token`). Sous ce répertoire, la clé d'entrée est celle de
  Why3 (`--memcached-server=file:DIR`) : nom = SHA-1, contenu = sortie brute du prouveur
  (ex. statistiques z3 `:added-eqs …`).

## Position de l'orchestrateur (écrite avant l'avis Astra)
Hypothèses à départager par T1 :
- H1 : la clé Why3 ne couvre pas tout ce qui change l'interprétation de la sortie
  (limite de steps / timeout / niveau / options prouveur) ; la valeur, sortie brute, est
  ré-interprétée sous les limites courantes → « step limit » d'un résultat stocké sous d'autres limites.
- H2 : un résultat non déterministe (timeout mural, mémoire, prouveur tué sous charge) est stocké
  puis rejoué indéfiniment.
- H3 : la clé hache une forme de la tâche qui omet une partie du contexte (contrats importés).
Correctif visé (à confirmer après T1) :
1. Tout paramètre qui change le résultat entre dans la clé du répertoire (`prove_lib.sh` : hachage
   versions + switches effectifs `--level/--steps/--timeout/--prover/--proof/--mode` + `Proof_Switches`
   du `.gpr`), ou bien les résultats non déterministes ne sont jamais rejoués.
2. `-- --clean` vide aussi `vc/` de la crate visée (jamais les autres crates ni les autres worktrees).
3. Test déterministe : crate jouet sous `/tmp` qui reproduit le rejeu périmé (rouge avant, vert après).

## T1 (Sonnet 34e6281e, 2026-12-20) — rapport `/tmp/proof-cache-key-t1/report.md`, repro `repro.sh`
- Clé d'entrée = `spark_memcached_wrapper` (gnatprove 16.1.0, SHA-1) : sel `%t` (timeout) + fichier d'entrée
  entier + ligne de commande (steps inclus via `rlimit=%S`…) ; `--memlimit` hors clé ; binaires non hachés.
- Stockage : sortie de gnatwhy3 stockée dès que son code retour est 0, même si ses prouveurs ont été tués ;
  sortie brute des prouveurs stockée sans contrôle. Corrigé en amont (spark2014 `d51532b8b4`, 2026-08-25,
  `Has_Prover_Answer`), absent de notre 16.1.0.
- H1 : CONFIRMÉE pour `--memlimit` seul (steps/timeout dans la clé). H2 : CONFIRMÉE (repro : z3 tué par
  `--memlimit=30` → texte de crash stocké, rejoué sous limites par défaut ; B ≠ C). H3 : RÉFUTÉE pour la VC.
- Archive U5b : 669 tentatives « High failure (signaled) », 15 « Failure (interrupted) » dans des JSON stockés ;
  69 VC « Step limit exceeded » à ≤ 75 steps (limite 11 200), écrits 02:5x–04:0x le 12-20 → signature de
  conditions dégradées (OOM/charge), cohérente avec H2 ; mécanisme exact non reproduit sur jouet.
- T1 déconseille de vider `vc/` sur `--clean` (`prove.sh:34-36`, measurements (d)) ; propose une purge explicite.

## Position de conception de l'orchestrateur (avant Astra)
1. Assainissement après chaque exécution (`tools/`), local à la crate : supprimer du `vc/` les entrées écrites
   pendant l'exécution qui ne portent pas une réponse propre de prouveur (équivalent `Has_Prover_Answer` :
   JSON gnatwhy3 avec une tentative signaled/interrupted/failure, step limit très en dessous de la limite,
   sortie brute sans réponse sat/unsat/unknown, fichier vide). Testé par fixtures (déterministe, sans prouveur).
2. Jeton de répertoire = versions + empreinte des switches de limite effectifs (`--steps/--timeout/--memlimit/
   --level/--prover/--proof/--ce-steps/--mode`) ; `Proof_Switches` du `.gpr` couverts par la clé d'entrée.
3. `--clean` garde le cache (mesure (d)) ; option documentée `PROOF_CACHE=refresh` qui vide le `vc/` de la
   crate demandée avant l'exécution. Interface gmake inchangée (variable d'environnement).
4. Démo rouge/vert : `repro.sh memlimit` adapté à `tools/prove.sh` (rouge sur main, vert après).

## Avis Astra (7f146ff9) et consensus
- O-Cache-1 (consensus) : `-- --clean` garde le cache ; purge documentée `PROOF_CACHE=refresh`, limitée à la
  crate demandée et à ce worktree, sous verrou ; captures conservées.
- O-Cache-2 (consensus, position orchestrateur affinée par Astra) : l'espace de noms (répertoire) ajoute ce que
  la clé d'entrée ignore : révision de politique de cache, `--memlimit` effectif, empreinte des binaires réels
  (gnatprove, wrapper, gnatwhy3, prouveurs, drivers/config Why3), OS/arch. Identité non résolue → pas de
  réutilisation. Timeout/steps/level/provers/Proof_Switches déjà dans la clé d'entrée.
- O-Cache-3 (consensus, orchestrateur rallié à Astra) : règle d'admission. JSON gnatwhy3 jamais rejoué ; sortie
  brute admise seulement si réponse complète unique `unsat` dans un format de driver vérifié ; tout le reste = miss.
- O-Cache-4 (consensus) : tests par faux prouveur + compteur d'invocations via le point d'entrée normal
  (rejeté → 2 exécutions, admis → 1), entrées héritées, memlimit changé, dépendances, clean vs refresh avec
  sentinelle de crate voisine ; démo réelle optionnelle A (memlimit bas) / B tiède / C froid, B = C.
- DIVERGENCE (Q1 au parent) : mécanisme d'application de la règle. Orchestrateur : scrub du `vc/` avant et après
  chaque invocation gnatprove. Astra : adaptateur loopback au protocole memcached qui ne persiste que les
  valeurs admises (scrub ne couvre pas le rejeu intra-invocation de deux VC à clé identique).

## T3a (Haiku a82092e2) — 599499b4..3581b341, test_prove_tools 0 (116), test_prove_cold 0 (169)
- Génération `vc/p2-<16 hex>` (réelle : p2-681d723b9f18a70b, change avec --memlimit) ; refresh ; admission +
  scrub non câblés. Solveurs hachés via PATH et `libexec/spark/bin` (alr exec which échoue pour alt-ergo/cvc5).
- Recensement archive U5b : 850/3584 admis avec la règle stricte. Rejetés : 763 `unsat` + ligne `(error …)`
  cvc5 (get-info/get-model après unsat), 882 alt-ergo `; File … Valid … (steps)` + `unsat`. Classification
  de ces formes demandée à Terra (d1ecec42) avant de les admettre.
- Ancien `<crate>/vc/` (avant génération) non migré : poids mort, à documenter.

## T3b (Haiku 40480955) 517932ab..b14df27b — règle stricte (Terra d1ecec42 : seul z3 unsat+stats), scrub câblé,
146 cas. Politique p3. Q2 (liste blanche cvc5/alt-ergo) posée au parent, sans réponse : règle stricte en place.
## T4 (Haiku 688e7f32) 4790b88b — docs. T3c (Haiku ebae059d) 53c18d44 — démo réelle crate common :
avant B=64 findings ≠ C=8 (ROUGE), après B=8=C (VERT). Détails demo.md.
## Revue Terra r1 (6c534d5c) DO NOT SHIP — refus 1/2 pour T3 :
P1 refresh suit les liens symboliques hors dépôt ; P1 refresh sans vc/.lock ; P1 échec `flock -x 9` ignoré ;
P2 `--memcached-server` utilisateur non respecté pour les dépendances. → T3d correctifs (Haiku neuf).

## T3d (Haiku c7530a04) abb9d0a2..442e6c12 — F1..F4 r1 corrigés (158 cas). 266d3ab5 largeur demo.md.
## Revue Terra r2 (8f811371) DO NOT SHIP — refus 2/2 pour T3 → ESCALADE Sonnet 5.5 neuf (T3e) :
P1 échec de hachage d'un driver Why3 avalé dans la boucle (`prove_lib.sh:134`) → génération réutilisée ;
P1 TOCTOU de refresh : validation lexicale avant verrou puis mv/rm par chemins absolus (`prove.sh:338`, `:379`).

## T3e (Sonnet 8b79fd88) 73f11233..9cdcd2bc — G1/G2 r2 corrigés + scrub par noms relatifs, mémo (168 cas).
## Revue Terra r3 (ddb55826) DO NOT SHIP — refus 1/2 au niveau Sonnet :
P1 TOCTOU du scrub : test « pas un lien » puis `cd -P` plus tard (`prove_lib.sh:310`, `:315`).
→ T3f (Sonnet neuf) : correctif r3 + liste blanche A-Cache-Q2 (commit séparé).

## T3f (Sonnet 55e5a1d4) 0bb1321d..a06cfd90 — H1 r3 corrigé ; liste blanche A-Cache-Q2 (politique p4) ; 213 cas ;
recensement Z 569 / W 281 / C1 753 / C3 882 / rejet 1101. Risque signalé : stat cvc5 tronquée après unsat admise.
## Revue Terra r4 (98e08609) DO NOT SHIP — refus 2/2 au niveau Sonnet → ESCALADE Opus 5.5 neuf (dernière tentative
avant le parent) : P1 refresh, contrôle « dans le dépôt » lexical (`$REPO/../external` passe) ; P1 test compteur
faux prouveur seulement pour Z (manque W, C1, C3) ; P2 doc dit p3, code p4.

## T3g (Opus 95096ae3) 38533167..f7244375 — J1..J3 r4 corrigés + verrou ouvert par nom relatif + tests macOS ; 261 cas.
## Revue Terra r5 (bc3de21f) DO NOT SHIP — refus 1 au niveau Opus (dernière tentative épuisée) → Q3 au parent :
P1 nom de transit `.refresh-$(date +%s)-$$` non réservé (`prove.sh:377-378`) : s'il existe déjà comme répertoire,
`mv` y place la génération et `rm -rf` supprime aussi son contenu préexistant.

## A-Cache-Q3 appliqué : Terra borné (6f39ab53) CONFIRMED mktemp -d ; T3h (Opus b6bc5935) d0a42654, ac9dbfcd
(refresh + prove_cold.sh `.pruning.XXXXXX/victim`, intent au nouveau format). Effet hôtes : une intention à l'ancien
format (crash de l'ancien prove_cold pendant un élagage) est refusée → la rétention ne supprime plus rien tant qu'un
humain ne l'a pas retirée.
## Revue Terra r6 (a55301fe) : SHIPS, aucun finding (270 / 212 / 272 vérifications).
→ T6 validation : ligne rapide VPS (pre-review BASE=main, dco, ci-local-fast) + démo rejouée sur le commit final.
