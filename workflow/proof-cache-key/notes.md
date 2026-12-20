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
