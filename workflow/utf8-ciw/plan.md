# CI-W — job CI Windows (chantier utf8-string-type)

Source : `workflow/utf8-string-type/migration-plan.md` ligne CI-W (décision A-W1, ~1,5 j), prérequis du lot U3w
(corps Windows du seam `Aclida.OS_Ingress`). ADR-0045 §4.1. Base : main 752ef03f.

## Fait bloquant
`libs/common/aclida_common.gpr:7-18` prend `src/windows` quand `ALIRE_HOST_OS=windows` ; ce répertoire n'existe
qu'à U3w. Avant U3w, aucun build natif Windows de `libs/common`, ni de ce qui en dépend (`libs/cli`, `libs/style`
qui compile `../common/src` directement), n'est possible. Forcer le scénario POSIX ferait aussi prendre les sources
POSIX de termicap, et les tests d'ingress existants injectent des octets POSIX invalides
(`aclida-os_ingress_tests.adb:403`) : résultat sans valeur ou rouge.

## Conception retenue (O-CIW-1, consensus avis aveugle Astra high, agent 99606957)
Confirmée par la décision humaine W1 = A (2026-12-08) ; la ligne CI-W du plan de migration est corrigée en T1.
- **Workflow séparé** `.github/workflows/windows.yml` : un job `windows-latest` x64 ; triggers PR → main, push → main
  sans filtre de chemin, cron hebdo, `workflow_dispatch` ; push sur `ci/windows-*` pour la reconnaissance
  (`gh workflow run` est réservé à l'humain, et un workflow absent de main n'est pas dispatchable). Hors
  `ci_plan.sh` (`FAST_JOBS` / `FULL_JOBS` / `needs_of` inchangés) ; act / ci-local-fast ciblent `ci.yml` : aucune
  régression Linux.
- **Toolchain** : `setup-alire@v4` (Alire 2.1.1 comme `ci.yml`), `gnat_native` 16.1.0, `gprbuild`, `gnatprove`
  16.1.0 installé et version vérifiée (pas de preuve : la preuve reste sur Linux). Cache Alire clé OS+arch+versions
  +empreinte des pins.
- **Siblings** : `tools/ci/checkout-siblings.sh` sous Git Bash avec `SIBLINGS_DIR` par défaut (clones voisins aux
  SHA épinglés, sans `ln -sfn`) ; build de termicap à son pin (chaîne de dépendances Windows).
- **Harnais de transport UTF-16** (Ada, bindings Win32 `SPARK_Mode Off` limités au harnais, hors des crates
  produit) : parent → `CreateProcessW` avec ligne de commande UTF-16 et bloc d'environnement
  (`CREATE_UNICODE_ENVIRONMENT`) ; l'enfant renvoie en hexadécimal les unités lues par `GetCommandLineW` et
  `GetEnvironmentVariableW` ; comparaison exacte. Vecteurs : argument vide, espaces entre guillemets, antislashs
  avant guillemet, caractère hors BMP, surrogate haute isolée, surrogate basse isolée, valeur d'environnement.
- **Assertions en attente — U3w**, listées à chaque run dans `$GITHUB_STEP_SUMMARY` (visibles, non bloquantes) :
  découpage différentiel contre `Ada.Command_Line`, octets WTF-8 exacts (`D800` → `ED A0 80` → `D800`), un U+FFFD
  par surrogate isolée côté texte, build natif `libs/common` + `libs/cli`, tests d'ingress unitaires.
- **Ce que U3w changera** : ajouter `src/windows`, les builds natifs common/cli et leurs tests au même job, brancher
  l'enfant du harnais sur `Aclida.OS_Ingress`, retirer les marques « en attente ». Le check requis (protection de
  branche, réglage humain) s'active à la fusion de U3w.

## Chaîne de tâches

| # | Tâche | Agent | Oracle | Statut |
|---|-------|-------|--------|--------|
| T0 | Exploration + plan + avis aveugle | orchestrateur, Haiku 12a86ea2, Astra 99606957 | plan.md commité | oracle-passed |
| T1 | `windows.yml` + harnais (`tools/ci/windows_ingress_harness/`) + résumé « en attente » | codeur Haiku neuf | YAML valide (actionlint si dispo, sinon `python -c yaml`) ; `act -l` liste les jobs de `ci.yml` inchangés ; `git diff main -- .github/workflows/ci.yml tools/ci/ci_plan.sh` vide ; `awk 'length > 120'` vide ; harnais compilé en syntaxe/sémantique (`gcc -c -gnatc` sur les unités sans dépendance Win32 si possible) | oracle-passed (commit `cd7e0227`: actionlint 0, `ci.yml`/`ci_plan.sh`/`run-local.sh`/`Makefile` diff vide, `act -l` identique à main + `windows-ingress`, six unités `-gnatc -gnatwa -gnatwe` RC 0, aucune ligne > 120) |
| T2 | Revue aveugle | Terra neuf | SHIPS | oracle-passed (r3 328743a9, code 45654dd6) |
| T3 | Run de reconnaissance Windows | runner Haiku, après **accord du parent pour le push** | run GitHub terminé ; durées par étape, versions, cache relevés ; vert ou correctifs (≤ 2 pushes de plus, chacun avec accord) | oracle-passed (Windows 48408777912 success, f1363e6e) |
| T4 | Non-régression Linux | runner Haiku, VPS paseo-agents | `gmake remote-gate REMOTE_ARGS="heziode@paseo-agents ci/windows-job ci-local-fast"` (ou étape équivalente de `tools/gate_steps.txt`) RC 0 | oracle-passed (31bcd864, RC 0, 1641 s) |
| T5 | Rapport prêt-à-merger | orchestrateur | RC et statut du run vérifiés soi-même | oracle-passed (report.md ; ci-local-fast VPS RC 0 sur aad07ca5) |

## Signalé au parent / à l'humain
- Check requis de protection de branche : réglage humain, à activer à la fusion de U3w.
- Écart au plan de migration (build common/cli + tests d'ingress reportés à U3w) : question Q-CIW-1.
