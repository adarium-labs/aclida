# CI-W — questions (ajout seul)

## Q-CIW-1 — Que fait le job CI Windows avant que le code Windows d'Aclida existe ?

QUESTION:
**Projet** : Aclida (framework CLI Ada/SPARK), chantier « une seule représentation de chaîne, UTF-8 ». **Lot CI-W** :
ajouter un job CI GitHub sur `windows-latest` (x64), prérequis du lot suivant **U3w**, qui écrira le code Windows de
lecture de la ligne de commande et de l'environnement (`GetCommandLineW` & co., conversion UTF-16 → UTF-8 sans perte).

**Problème** : le plan de migration (votre décision du job Windows) prévoit que CI-W compile `libs/common` et
`libs/cli` sous Windows et lance les tests d'ingress. Or `libs/common` choisit son corps de lecture OS par système
(`aclida_common.gpr`) et le corps Windows n'existe qu'au lot U3w : aujourd'hui, `libs/common` ne compile pas sous
Windows, donc ni `libs/cli` ni `libs/style`. Forcer le corps POSIX sous Windows compilerait peut-être, mais les tests
d'ingress injectent des octets invalides que Windows ne transmet pas tels quels : rouge ou vert trompeur.

**Déjà décidé, ne se rouvre pas** : un job Windows hébergé GitHub ; la preuve SPARK reste sur Linux ; pas de code
produit Windows dans CI-W (il appartient à U3w).

**Options** :
- **A (recommandée)** — CI-W livre le job avec : installation de la toolchain (GNAT 16.1.0, gnatprove 16.1.0),
  récupération et build de la bibliothèque sœur termicap, et un harnais de test autonome qui lance un processus
  enfant via `CreateProcessW` et vérifie au code UTF-16 près ce qu'il reçoit (argument vide, guillemets, antislashs,
  emoji hors BMP, surrogates isolées, variable d'environnement). Le build de `libs/common` / `libs/cli`, les tests
  d'ingress et les assertions d'octets UTF-8 sont affichés « en attente — U3w » dans le résumé de chaque run et
  ajoutés au même job par U3w. Coût : 1,5 j inchangé. Réversible. Le plan de migration est corrigé en conséquence.
- **B** — A, plus une compilation (sans tests) de `libs/common` + `libs/cli` avec le corps POSIX forcé, étiquetée
  « compilation seule, corps POSIX ». Coût : +0,5 j, risque de faux rouges (termicap prendrait aussi ses sources
  POSIX) et d'un vert sans signification sur l'ingress ; U3w devra la retirer.
- **C** — fusionner CI-W dans U3w (pas de job avant le code Windows). Coût : U3w démarre sans toolchain ni harnais
  mesurés ; l'installation Windows (durée inconnue) devient un risque de U3w.

**Avis aveugle** (Codex Astra, raisonnement élevé) : recommande A, indépendamment ; écarte B (sources POSIX de
termicap, vert trompeur) et un job en déclenchement manuel seul (régressions non vues sur les PR) ; C n'a pas été
soumise telle quelle. Consensus avec l'orchestrateur sur A.

**Sans réponse** : le lot continue sur A ; B s'ajoute ensuite sans rien défaire, C reste possible jusqu'au merge.

A (W1, humain, 2026-12-08, relayé par le parent) : **option A**. Toolchain + harnais `CreateProcessW` autonome ;
build `libs/common` / `libs/cli` et tests d'ingress affichés « en attente — U3w » ; corriger la ligne CI-W du plan de
migration dans ce lot, avec la trace de W1.

## W2 — accord de push (humain, 2026-12-08, relayé par le parent)
Oui : push de `ci/windows-job` à 31bcd864 vers origin (adarium-labs/aclida), aucune PR, aucun tag, rien sur main.
Chaque push correctif en cas de rouge = nouvelle demande d'accord (max 2).

## W3 — accord de pushes correctifs (humain, 2026-12-09, relayé par le parent)
Push autorisé de `ci/windows-job` vers origin (adarium-labs/aclida) : d'abord 79a68c70 (push correctif n° 1), puis
jusqu'à 4 pushes correctifs de plus (5 au total), chacun en fast-forward, sans `--force`.
- Chaque push correctif : relu à l'aveugle par un Codex Terra neuf (SHIPS), vérifié par actionlint, `act -l` inchangé
  (79a68c70 : déjà SHIPS par Terra 15b9a1f6 ; actionlint + `act -l` vérifiés avant le push).
- Interdits : tout push sur main, tout tag, toute PR, tout `gh workflow run` ; toute modification de
  `.github/workflows/ci.yml`, `tools/ci/ci_plan.sh`, `run-local.sh` ou `Makefile` sans question préalable.
- Stop + question autoportante (via le parent) si : plus de 5 pushes nécessaires, correction exigeant du code produit
  Windows (prévu pour U3w), un changement d'API ou une modification de baseline.
