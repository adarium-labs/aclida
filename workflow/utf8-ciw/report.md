# CI-W — rapport : prêt à merger

Lot CI-W (chantier utf8-string-type) : job CI GitHub `windows-latest` x64, fichier séparé
`.github/workflows/windows.yml`, plus le harnais de transport UTF-16 autonome `tools/ci/windows_ingress_harness/`.
Prérequis du lot U3w. Conception : `plan.md` (O-CIW-1, décision humaine W1 = A). Journal : `notes.md`.
Décisions humaines : `questions.md` (W1, W2, W3, W4).

## Commit à merger

- **HEAD rebasé localement sur main b5a5dc3f : `aad07ca5`** (O-CIW-9). Il s'agit de 37 commits, tous signés
  `Signed-off-by`, sans co-auteur ni marqueur breaking. Ce rapport s'y ajoute en un commit de documentation.
- `git diff f1363e6e aad07ca5 -- .github/workflows/windows.yml tools/ci/windows_ingress_harness` est **vide**. Le
  contenu testé sur GitHub (f1363e6e) est donc identique au contenu à merger.
- Fichiers touchés hors `workflow/` : `.github/workflows/windows.yml` et `tools/ci/windows_ingress_harness/**` seuls.
  Aucun changement dans `ci.yml`, `tools/ci/ci_plan.sh`, `tools/ci/run-local.sh`, `Makefile`, `libs/`, ni dans les
  baselines.
- Merge prévu : fast-forward de main sur ce HEAD, après accord humain. Le push de main déclenchera `windows.yml`
  sur main, ce qui sert de contrôle post-merge.
- `origin/ci/windows-job` reste à **f1363e6e**, non rebasé, sans push forcé. Sa suppression demande un accord
  humain.

## Runs et gates (statuts vérifiés par l'orchestrateur)

| Vérification | Commit | Résultat |
|---|---|---|
| Windows ingress [48408777912](https://github.com/adarium-labs/aclida/actions/runs/48408777912) | f1363e6e | **success**, 2 min 21 s |
| CI Linux [48408778040](https://github.com/adarium-labs/aclida/actions/runs/48408778040) | f1363e6e | **success**, 14 min |
| `ci-local-fast` sur le VPS paseo-agents (`remote-gate`) | aad07ca5 | **RC 0**, 1999 s (`.rc` 0, `.meta` head aad07ca5, « PASS workflow-push ») |
| actionlint, `act -l` (jobs de main + `windows-ingress`) | aad07ca5 | RC 0, aucun job en moins |

Historique des pushes sur `ci/windows-job` : un push de reconnaissance (W2) et 6 pushes correctifs (W3 : 5 ; W4 :
1 de confirmation). Chaque correctif a été relu à l'aveugle par un Codex Terra neuf, avec un verdict SHIPS. Les
causes levées successivement :

1. `gnatprove --version | head -1` : Windows n'a pas de SIGPIPE, l'écriture échoue en DEVICE_ERROR.
2. CRLF dans `siblings.txt` : le SHA lu conservait un `\r`. Correction : `core.autocrlf false` avant le checkout.
3. « Could not sync build dir » d'Alire (`Builds.Sync`, masque l'exception d'origine). Correction :
   `dependencies.shared false`.
4. Le déplacement de `cache.dir` imposait une réinstallation réseau de msys2. Correction : retour au cache par
   défaut.
5. Disposition mémoire des structures Win32 x64 dans le harnais : `SECURITY_ATTRIBUTES` faisait 20 octets au lieu
   de 24. Correction : clauses de représentation et instrumentation `GetLastError`. Le diagnostic et la correction
   ont été faits sur la tour pc-amd-wsl, sous Windows 11, dans `C:\aclida-ci\` (W4).

## Installation et cache (run vert 48408777912)

- Install Alire (setup-alire 2.1.1) : 61 s, dont la restauration de son cache (**hit**, ~598 Mo) en 31,5 s.
  Sélection de la toolchain gnat_native 16.1.0 + gprbuild : 1 s. gnatprove 16.1.0 installé et vérifié : 17 s.
  **Total d'installation : 79 s.**
- Le cache `actions/cache` « Cache Alire releases » était en **miss** à ce run. Il a été **sauvé** au post-step
  (614 Mo). Les prochains runs devraient le restaurer. Un run sans aucun cache, mesuré sur le run 3, prenait environ
  2 min 45 s d'installation.
- Matérialisation des dépôts frères : 7 s. Build de termicap à son pin : 22 s. Harnais : build en 2 s, exécution
  en 1 s.
- Versions : Windows Server 2025 10.0.26100 (image windows-2025-vs2026 20261129.326.1), x86_64, alr 2.1.1,
  GNAT 16.1.0, GPRbuild 26.0.0 (crate gprbuild 26.0.1), GNATprove 16.1.0 avec Why3 1.8.2+git.

## Vecteurs du harnais CreateProcessW (Windows Server 2025, run 48408777912)

| # | Vecteur | Résultat |
|---|---|---|
| 1 | argument vide | OK |
| 2 | espaces entre guillemets | OK |
| 3 | antislashs avant un guillemet | OK |
| 4 | antislash final entre guillemets | OK |
| 5 | caractère hors BMP dans un argument (U+1F600) | OK |
| 6 | surrogate haute isolée (D800) | OK |
| 7 | surrogate basse isolée (DC00) | OK |
| 8 | hors BMP et surrogate basse isolée dans l'environnement | OK |
| 9 | guillemets, espaces et antislash dans l'environnement | OK |

Bilan : `vectors: 9 failed: 0`. Le même résultat est obtenu sur Windows 11 23H2, sur la tour.

## En attente — U3w (affiché dans le résumé de chaque run, non bloquant)

- Build natif de `libs/common` et `libs/cli` sous Windows (`src/windows` n'existe qu'à U3w).
- Tests unitaires d'ingress (`Aclida.OS_Ingress`).
- Octets WTF-8 exacts via `Aclida.OS_Ingress` : `D800` → `ED A0 80` → `D800`, via `To_UTF_16`.
- Un U+FFFD par surrogate isolée côté texte.
- Test différentiel du découpage des arguments contre `Ada.Command_Line`.

À reprendre aussi en U3w (signalé en revue, non bloquant) :
- **O-CIW-8** : si `ReadFile` échoue hors ERROR_BROKEN_PIPE, `WaitForSingleObject(INFINITE)` peut bloquer. Le
  risque est borné par `timeout-minutes: 60` ; il faut passer à une attente bornée.
- Le résumé affiche « Alire cache hit : not run » sur un miss, car `CACHE_HIT` est vide. C'est cosmétique.
- La ligne « alire cache.dir (effective) » affiche `ERROR: Setting key 'cache.dir' is not defined` avec le cache par
  défaut. C'est attendu et non bloquant (`|| true`).

## Réglages humains

- **Au merge d'U3w** : rendre le check `windows-ingress (windows-latest, x86-64)` obligatoire sur main, dans la
  protection de branche. CI-W ne l'active pas, faute de build Windows des crates produit avant U3w.
- Suppression de `origin/ci/windows-job` (f1363e6e) après le merge : avec votre accord.
- Tour pc-amd-wsl : `C:\aclida-ci\` (~635 Mo et plus) reste en place pour U3w. Sa suppression défait tout et
  demande votre accord. Dans votre profil Windows, `CURL_INSECURE=1` et `CURL_CA_BUNDLE` (HKCU) désactivent la
  vérification TLS de curl pour tout le compte. Ces réglages n'ont pas été touchés ; à revoir de votre côté.

## Écarts et commentaires périmés

- `ci.yml` l. 34-36 : le commentaire « termicap is pinned at a5401a2 … That commit is NOT on the public remote yet,
  so the sibling checkout fails until it is pushed » est **périmé**. a5401a29 est publié : les runs CI et Windows
  le récupèrent. `ci.yml` est hors périmètre ; correction à faire dans un lot dédié.
- `ci.yml` passe l'entrée `alr-version` à `setup-alire@v4` (×36). L'action l'ignore (`Unexpected input(s)`).
  Signalé, hors périmètre.
- Tour Windows 11 23H2 contre GitHub Windows Server 2025 : aucun écart de comportement du harnais. Écarts
  d'environnement de la tour : msys2 extrait d'une archive au lieu d'être préinstallé, cache Alire confiné, et
  `curl.exe` de Windows substitué au curl cygwin de msys2 pour le TLS.
