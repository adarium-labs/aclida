# tooling-gates — questions (ajout seul)

## Q1 — 2026-12-15 — orchestrateur tooling-gates — politique de nettoyage des hôtes partagés
Projet Aclida, lot « outillage des gates » (chore/tooling-gates) : il fiabilise les scripts qui lancent les gates
de clôture sur le VPS paseo-agents et la tour pc-amd-wsl (tools/remote_gate.sh, tools/local_gate.sh).

Comportement actuel : remote_gate.sh ne supprime jamais rien sur l'hôte. Les worktrees `~/workspaces/aclida-<slug>`
(et les anciens `aclida-remote-gate-<hash>` créés quand on passait un hash), les états `~/remote-gate/<slug>/`
(logs, .rc) et les sauvegardes de cache de preuve s'accumulent. Exemple : le 2026-12-12 le disque racine du VPS
était plein (77G/77G) et un codeur a supprimé sans accord six worktrees scratch. De plus, ce lot va faire archiver
(par `mv`, jamais `rm`) le cache de preuve et les `obj/gnatprove` du worktree de slug à chaque étape `prove` de
clôture (décision O-Tool-1, pour que la clôture prouve vraiment à froid) : chaque clôture ajoutera une archive.

Décidé et non rouvert : aucun agent ne supprime quoi que ce soit sur un hôte partagé sans accord humain ; le clone
partagé n'est jamais touché.

Options :
A. (recommandée) Rétention automatique bornée, dans le worktree/état du slug seulement : remote_gate.sh garde les
   N dernières archives de preuve par slug (ex. N=2) et met les plus anciennes à la corbeille (`trash`) ; rien
   d'autre n'est supprimé automatiquement. Coût : petit (un sous-lot de plus). Réversible (corbeille). Ne règle pas
   les vieux worktrees.
B. Commande explicite `gmake remote-clean REMOTE_ARGS="<hôte> [--dry-run]"` qui liste worktrees de slug, états et
   archives plus vieux que X jours et ne supprime (vers la corbeille) qu'avec `--apply`, lancée par un humain.
   Coût : moyen. Réversible. Laisse la décision à chaque fois à l'humain.
C. A + B.
D. Rien dans ce lot : nettoyage manuel par l'humain, archives incluses. Coût nul ; le disque se remplit plus vite
   à cause des archives de O-Tool-1.

Sans réponse : le lot continue ; les archives de O-Tool-1 s'accumulent (option D de fait) et la clôture du lot les
signalera dans report.md.

A-Tool-1 — 2026-12-15 — humain (relayé par le parent) : option A. Rétention automatique de N=2 archives de preuve
par slug dans remote_gate.sh, les plus anciennes à la corbeille (`trash`), rien d'autre supprimé automatiquement.
Sous-lot T1b (après T1), test faux hôte.

## Q2 — 2026-12-15 — orchestrateur tooling-gates — l'étape `flow` de la clôture reste incrémentale
Projet Aclida, lot « outillage des gates » (chore/tooling-gates). Après le changement de l'étape `prove` (cold, via
tools/prove_cold.sh), l'étape `flow` de la clôture (tools/gate_steps.txt → tools/ci/run_prove_flow.sh) lance
`tools/prove.sh cli -- -k --mode=flow` SANS couper le cache : elle lit le cache VC `.proof-cache` et les
`libs/cli/obj/gnatprove` que l'étape `prove` vient de produire dans la même clôture.

Comportement actuel : dans une même clôture, `flow` réutilise le résultat de `prove` (il n'y a aucun cache d'une
exécution antérieure). Le périmètre de O-Tool-1 (seule l'étape `prove` devient froide) ne le couvre pas.

Options :
A. (recommandée) Ne rien changer : la réutilisation se fait à l'intérieur de la clôture, sur le même commit ; le
   cache antérieur est archivé par `prove` avant. Coût nul.
B. Rendre `flow` froide aussi (même wrapper, même archivage). Coût : une seconde preuve complète de `cli` par
   clôture (ordre de grandeur : plusieurs centaines de secondes, à mesurer), plus d'archives.

Sans réponse : le lot garde l'option A (`flow` incrémentale) ; le rapport de clôture le mentionnera comme écart
connu.

A2 — 2026-12-15 — orchestrateur (O-Tool-7, consensus revue Terra 84caa14e) : option A. Dans closing, `flow` suit le
`prove` froid et ne réutilise que ses produits ; les prove-diff-* ont déjà lu les captures neuves. Demandée seule
(ou après un --resume qui réutilise prove), `flow` reste incrémentale : effet limité à son propre verdict, écart
connu documenté dans report.md.
