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

## Q-CIW-2 — Autoriser des pushes de plus pour faire passer le harnais Windows ?

QUESTION:
**Projet** : Aclida (framework CLI Ada/SPARK), chantier « une seule représentation de chaîne, UTF-8 ». **Lot CI-W** :
ajouter un job CI GitHub `windows-latest` (fichier séparé `.github/workflows/windows.yml`) qui installe la toolchain,
compile la lib sœur termicap et lance un petit programme de test autonome (le « harnais », hors code produit) : il
relance un processus enfant par l'API Windows `CreateProcessW` et vérifie, unité UTF-16 par unité, ce que l'enfant
reçoit (argument vide, guillemets, antislashs, emoji hors BMP, surrogates isolées, variables d'environnement).
C'est le prérequis du lot U3w (lecture native UTF-16 de la ligne de commande sous Windows).

**Où on en est** : vous avez autorisé 5 pushes correctifs sur la branche `ci/windows-job` (décision W3). Les 5 sont
consommés, chacun relu à l'aveugle (SHIPS). Ils ont levé, dans l'ordre, des pannes d'outillage : pipe `| head` sans
SIGPIPE sous Windows, fins de ligne CRLF, synchronisation des builds partagés d'Alire, réinstallation réseau de msys2.
Dernier run (48395381875, commit 9ab13571) : installation complète en ~90 s (cache hit ~598 Mo), termicap compile,
le harnais compile ; **à l'exécution, les 9 vecteurs échouent tous** avec « launch or Win32 call failed ». Le CI Linux
est vert sur chaque push.

**Diagnostic indépendant** (Codex Terra, raisonnement élevé, lecture du code) : le message vient d'un échec côté
parent, avant toute sortie de l'enfant (8 points possibles : contrôle des tailles de structures, CreatePipe,
SetHandleInformation, CreateFileW("NUL"), CreateProcessW, ReadFile, attente, code de sortie). Les structures Win32 x64
sont vérifiées correctes champ par champ. Cause **probable** : `CreateProcessW` (résolution du chemin de l'enfant,
`lpApplicationName` nul) ; non prouvée, car le harnais n'imprime pas `GetLastError`. Estimation : 2 runs (un
d'instrumentation, un de correctif), 3 au pire.

**Déjà décidé, ne se rouvre pas** : W1 (job séparé, harnais autonome, build common/cli « en attente — U3w »), aucun
push sur main, ni tag, ni PR, ni `gh workflow run` ; `ci.yml`, `ci_plan.sh`, `run-local.sh`, `Makefile` inchangés.

**Options** :
- **A (recommandée)** — autoriser **3 pushes de plus** (même règle : fast-forward, revue Terra neuve à l'aveugle
  SHIPS, actionlint, `act -l` inchangé). Le 1er push combine l'instrumentation (étape fautive + `GetLastError`,
  chemin de l'enfant) et le correctif le plus probable (`lpApplicationName` explicite), pour viser le vert en 1 run.
  Ne touche que `tools/ci/windows_ingress_harness/` (code de test) et au besoin `windows.yml`. Coût : ~1 h d'agents,
  3 runs Windows (~3 min chacun, gratuits : dépôt public). Réversible.
- **B** — livrer CI-W sans le harnais bloquant : l'étape harnais passe en `continue-on-error` et rejoint la liste
  « en attente — U3w ». Coût : 1 push. Le job est vert, mais la vérification UTF-16 (le cœur du lot) n'est pas faite ;
  U3w hérite d'un harnais cassé.
- **C** — arrêter CI-W ici et fusionner le reste dans U3w. Coût : aucun push ; U3w démarre avec un job rouge.

**Sans réponse** : le lot est **bloqué** (aucun push possible) ; rien d'autre ne tourne. La branche reste à 9ab13571 sur
origin (+ commits de journal locaux).

A (W4, humain, 2026-12-09, relayé par le parent) : **ni A, ni B, ni C tels quels** : reproduire d'abord le job Windows
sur la tour **pc-amd-wsl, côté Windows, dans un dossier isolé**, avant tout nouveau push.
- Accès : `ssh pc-amd@pc-amd-wsl` (WSL2) ; interop WSL→Windows active ; `cmd.exe`/`powershell.exe` par chemin absolu
  (`/mnt/c/Windows/System32/…`) ; Git for Windows dans `C:\Program Files\Git` (bash.exe = shell du job GitHub).
- Autorisé : tout installer dans **`C:\aclida-ci\` seul** : Alire Windows 2.1.1 (zip), son msys2, cache/toolchains
  (réglages Alire confinés : `-s`/`ALR_SETTINGS_DIR` dans C:\aclida-ci), clones des dépôts voisins aux pins, copie du
  worktree. Interdits : PATH système/utilisateur, registre, variables d'environnement persistantes, dotfiles Windows ou
  WSL, tout autre dossier Windows, installeurs. Tout doit se défaire en supprimant C:\aclida-ci\ (ne pas le supprimer
  sans demander). Un seul job lourd à la fois (`flock /tmp/aclida-heavy.lock` côté WSL).
- Objectif : reproduire les étapes de windows.yml (gnat_native 16.1.0 + gprbuild, gnatprove optionnel, siblings aux
  pins, termicap avec `dependencies.shared false`, build + exécution du harnais), instrumenter le harnais (étape fautive
  + GetLastError), itérer en local avec un codeur Haiku neuf jusqu'à 9/9 vecteurs OK. Chaque commit de correctif : revue
  Terra neuve à l'aveugle (SHIPS) + actionlint + `act -l` inchangé. Mêmes interdits (ci.yml, ci_plan.sh, run-local.sh,
  Makefile, code produit Windows, API, baselines).
- Puis **un seul push de confirmation (n° 6)**, fast-forward, sans --force, quand le local est vert. Rouge sur GitHub :
  stop + question autoportante via le parent.
- Limite connue : Windows 11 desktop ≠ Windows Server 2025 ; signaler tout écart constaté.
- Runner/codeur : agent lancé localement (dev) qui exécute par SSH, au premier plan, appels < 10 min, ne rend jamais la
  main pendant un job. Rapport au parent à chaque jalon (installation + durée, premier diagnostic GetLastError, local
  vert, push, run final), ≤ 300 mots.
