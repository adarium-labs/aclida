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
