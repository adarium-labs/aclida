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
