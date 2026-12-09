# CI-W — notes d'orchestration

## Règles permanentes (humain, reprises de workflow/utf8-u3/notes.md + mandat parent)

- Revue AVEUGLE Codex Astra (conception, high) ou Terra (classification) avant tout arbitrage ou question ;
  mentionner consensus / divergence.
- Aucune modification de baseline de preuve/couverture ni d'exemption sans accord humain explicite, diff exact.
- Un agent ne rend JAMAIS la main pendant qu'un job tourne (le démon Paseo ferme les agents inactifs) ; attente
  au premier plan par appels < 10 min (`tail --pid`, `gh run watch` borné, boucle `test -f` + `timeout`).
- Un seul agent qui écrit par worktree. Codeur Haiku 5.5 neuf par tâche ; relecteur Terra neuf à l'aveugle ;
  escalade 2 refus → Sonnet → 2 → Opus → parent. Serena dans chaque prompt.
- `Ada.Strings.Unbounded` interdit dans libs/cli et libs/common.
- `awk 'length > 120'` sur les fichiers modifiés avant chaque commit.
- Jobs lourds locaux sous `flock /tmp/aclida-heavy.lock` (U4 tourne en parallèle dans un autre worktree).
- **Push vers origin = action externe : accord du parent avant tout push**, avec la liste exacte de ce qui est
  poussé et déclenché (workflow_dispatch sur la branche de préférence). Ni merge ni push de main.
- Required check de protection de branche : réglage humain, à signaler seulement.
- Le job ne doit rien régresser côté ci-local-fast / act Linux.
- Avant « prêt à merger » : ci-local-fast sur le VPS paseo-agents (runner, premier plan) + run Windows GitHub
  vert ; vérifier soi-même les RC / statuts.
- Commits Conventional, `git commit -s`, pas de Co-Authored-By, pas de marqueur breaking.
- Questions humaines : questions.md + section `QUESTION:`, français, autoportantes, avis aveugle, aucun
  identifiant nu.
- Handoff à ~120k tokens. Rapport au parent à chaque jalon, ≤ 400 mots.

## Journal

- 2026-12-08 — session 1 (Opus 5.5). Base main 752ef03f. Exploration déléguée (Haiku 12a86ea2, archivé).
  Fait bloquant : `libs/common/aclida_common.gpr:7-18` choisit `src/windows` si ALIRE_HOST_OS=windows, absent
  (U3w) → tout build Windows échoue aujourd'hui. Corps POSIX n'importe que `__gnat_getenv` et `memcpy`.
  Aucun précédent CI Windows ; `checkout-siblings.sh` fait `ln -sfn` (Git Bash ?).
- Avis aveugle de conception lancé : Astra high, agent 99606957-754f-4291-ada6-5ced83bf974e (Q1 périmètre
  avant U3w, Q2 tests CreateProcessW, Q3 intégration, Q4 reconnaissance).
- Avis Astra reçu (99606957) : option « harnais autonome + termicap, build common/cli reporté à U3w »,
  `windows.yml` séparé hors ci_plan.sh, SIBLINGS_DIR par défaut, gnatprove installé + version vérifiée,
  résumé « en attente — U3w » dans `$GITHUB_STEP_SUMMARY`, une reconnaissance à froid groupée. Retenu → O-CIW-1
  (plan.md). Écart au plan de migration → Q-CIW-1 (questions.md), non bloquante (on continue sur A).
- O-CIW-2 : reconnaissance par push sur `ci/windows-*` (trigger push de branche) car `gh workflow run` est réservé à
  l'humain et un workflow absent de main n'est pas dispatchable. Accord du parent requis avant le push.
- Prochaine action : T1 codeur Haiku neuf (windows.yml + harnais).
- W1 = A (humain, 2026-12-08) : consignée dans questions.md. La correction de la ligne CI-W de
  `workflow/utf8-string-type/migration-plan.md` (+ trace W1) entre dans T1.
- T1 rendu (Haiku 0d177f3c, archivé) : cd7e0227 (ci: windows.yml + harnais) + bb00883b (docs: CI-W/U3w/W1).
  Vérifié : tree propre, DCO sur 4 commits, diff vide sur ci.yml/ci_plan.sh/run-local.sh/Makefile. Gate rapporté :
  actionlint 0, act -l inchangé + windows-ingress, -gnatc 0 ×6, lignes ≤ 120. Points T3 : CreateProcessW réel,
  layouts x64, cache ~/AppData/Local/alire, syntaxe alr Windows, termicap obligatoire, harnais non lié ;
  commentaire ci.yml l.34-36 (pin termicap « non publié ») périmé, hors périmètre.
- T2 revue aveugle Terra lancée : agent 4c4b59d0-2326-4fca-955c-36a09b5ccf2e. Refus T1 : 0.
- T2 r1 (Terra 4c4b59d0, archivé) : DO NOT SHIP, 2 P1 (bloc d'environnement non trié harness_launch.adb:65 ;
  STARTF_USESTDHANDLES avec stdin NULL :112). Compteur refus T1 = 1.
- T1-fix1 (Haiku c4f513e0, archivé) : 45654dd6, F1/F2 CONFIRMED et corrigés (ordre ACLIDA_… < PATH < SystemRoot ;
  stdin = CreateFileW("NUL") héritable, fermé côté parent). -gnatc 0 ×9, lignes ≤ 120, diff protégé vide. Vérifié.
- T2 r2 revue aveugle Terra neuve : agent 11097586-9c84-4c99-89a4-435c10c0a647.
- T2 r2 (Terra 11097586, archivé) : DO NOT SHIP, 1 P1 « `with Interfaces` absent du corps harness_launch.adb ».
  **REFUTED** (O-CIW-3) : le `with Interfaces` du spec (harness_launch.ads:4) couvre le corps (RM 10.1.2/10.1.6) ;
  preuve orchestrateur : `alr -n exec -- gcc -c -gnat2022 -gnatc -gnatwa -gnatwe -gnatyM120 -Isrc
  src/harness_launch.adb` → RC 0 (worktree resté propre). Refus non compté (finding réfuté mécaniquement) ;
  compteur refus T1 = 1.
- T2 r3 revue aveugle Terra neuve (preuve mécanique exigée pour toute affirmation de compilation) :
  agent 328743a9-3d59-4118-b430-ba78317a43f6.
- T2 r3 (Terra 328743a9, archivé) : **SHIPS**, aucun finding ; actionlint 0, diff protégé vide, -gnatc 0 sur 5
  corps. T2 oracle-passed (code 45654dd6). Compteur refus T1 final = 1.
- Prochaine action : demande d'accord de push au parent (branche ci/windows-job → origin, nouvelle). Déclenche :
  windows.yml (push `ci/windows-*`) + ci.yml sous-ensemble push (text-io-gates, requirements, build-crates,
  unit-tests, prove-flow). Pas de PR, pas de dispatch.
- W2 = oui (push 31bcd864). T3 runner Haiku d67c8e11 (archivé) : poussé 31bcd864 → origin/ci/windows-job (vérifié
  `git ls-remote`). Runs vérifiés par l'orchestrateur (`gh run list`) : CI 48020378046 success ; Windows ingress
  48020378232 failure. Install Alire ~3 min 10 s, toolchain 2 s, gnatprove install+check ~38 s (OK : FSF 16.1.0,
  Why3 1.8.2), versions x86_64 / alr 2.1.1 / GNAT 16.1.0 / GPRBUILD 26.0.0. Échec étape « Show … versions » :
  `alr -n exec -- gnatprove --version | head -1` → `ADA.IO_EXCEPTIONS.DEVICE_ERROR : Invalid argument`.
  Diagnostic (O-CIW-4) : `head -1` ferme le pipe, Windows n'a pas de SIGPIPE, l'écriture suivante de gnatprove
  échoue en EINVAL ; `pipefail` propage. Même appel avec `tee` OK à l'étape précédente. Siblings, termicap,
  harnais : jamais exécutés.
- T4 runner Haiku 790dc727 en vol (ci-local-fast VPS sur 31bcd864).
- Prochaine action : T3-fix1 (codeur Haiku neuf) : plus aucun pipe fermé tôt dans windows.yml, puis revue Terra,
  puis demande d'accord de push correctif n° 1.
- T3-fix1 (Haiku ec738df5, archivé) : 01a95809, sorties capturées avant `head`, gnatprove non relancé ;
  checkout-siblings.sh sans pipe. Vérifié (tree propre, diff limité à windows.yml).
- Revue aveugle Terra 15b9a1f6 (archivé) : **SHIPS** ; a aussi revu les étapes jamais exécutées contre le log réel.
  P2 : `alr-version` ignoré par setup-alire@v4 (`Unexpected input(s)`) → retiré de windows.yml par
  l'orchestrateur (1 ligne, actionlint 0). Même entrée ×36 dans ci.yml : hors périmètre, signalé au parent.
- Prochaine action : demande d'accord de push correctif n° 1 (W2 : max 2).
- T4 (Haiku 790dc727, archivé) : `gmake remote-gate REMOTE_ARGS="heziode@paseo-agents 31bcd864 ci-local-fast"`
  RC 0, 1641 s (reprise `--resume` après plafond ctx_shell 120 s). Vérifié par l'orchestrateur sur l'hôte :
  `.rc` = 0, `.meta` head=31bcd864, log « PASS workflow-push 1639s ». Les commits suivants ne touchent que
  windows.yml et workflow/ : aucun effet sur act/ci.yml.
- 2026-12-09 — session 2 (Opus 5.5). W3 consignée (3841c803 ; questions.md). Avant push : actionlint 0 ; `act -l`
  normalisé = main b5a5dc3f + `windows-ingress` seul ; diff ci.yml/ci_plan.sh/run-local.sh/Makefile vide.
  **Push correctif n° 1/5** : 31bcd864..3841c803 (fast-forward, vérifié `git ls-remote`).
- Runner Haiku 2225c73e en vol : suit les runs Windows + CI de 3841c803.
- Runner 2225c73e (archivable) : Windows 48371435148 **failure** (vérifié `gh run view`, head 3841c803), CI 48371435728
  **success**. Étape « Show … versions » désormais verte (gnatprove 16.1.0, Why3 1.8.2+git). Install Alire 70 s,
  cache Alire **hit** (~598 Mo, restauration ~43 s), gnatprove 40 s ; job 2 min 51 s. Image windows-2025-vs2026,
  Windows Server 2025. Échec « Materialise the sibling checkouts » : `anystring: commit c5ca8f67… is not advertised`
  alors que c5ca8f67 = tête de master d'anystring (API GitHub). Message coupé en deux lignes dans le log : hypothèse
  orchestrateur CRLF (`siblings.txt` extrait avec autocrlf, `\r` dans le SHA ; aucun `.gitattributes`).
- Avis aveugle Terra edc2d5dc en vol (cause + correctif minimal + défauts du même type dans les étapes suivantes).
- Avis Terra edc2d5dc (archivable) : cause **CERTAIN** = CRLF (`checkout-siblings.sh:65` ne retire `\r` que du nom ;
  pas de `.gitattributes`). Recommandait `.gitattributes` limité à siblings.txt. **Arbitrage O-CIW-5** (divergence) :
  `core.autocrlf false` + `core.eol lf` global avant `actions/checkout` dans windows.yml seul — couvre aussi les clones
  frères et le harnais, mêmes octets que Linux, aucun fichier hors du lot.
- T3-fix2 (Haiku 9d802687, archivable) : 12db4719, windows.yml +7 seul, vérifié (tree propre, DCO). Revue aveugle
  Terra 2369d66b : **SHIPS**, aucun finding (checkout v4 reprend la config globale ; clés de cache : miss ponctuel).
- **Push correctif n° 2/5** : 3841c803..7317acf8 (avant : actionlint 0, `act -l` = main + windows-ingress, diff protégé
  vide). Runner Haiku 385e2ee6 (archivable). Vérifié `gh run view` : Windows 48376811354 **failure**, CI 48376811304
  **success** (head 7317acf8). Siblings tous OK (CRLF corrigé). actions/cache Alire **miss** (clé nouvelle, hash LF),
  pas de sauvegarde car job rouge ; setup-alire a sa propre clé (hit). Job 2 min 34 s. Échec « Build termicap at its
  pin » : après déploiement win32ada (unzip installé par msys2), `ERROR: Could not sync build dir from
  …\cache\releases\sparklib_16.1.0_6d13c714 to …\cache\builds\sparklib_16.1.0_6d13c714\960321ff3517389b`.
- Diagnostic aveugle Terra 25018007 en vol (le mode full-access a été refusé par le classifieur ; auto-review).
- Diagnostic Terra 25018007 : **CERTAIN** MAX_PATH dans `Alire.Builds.Sync` (dest. 143 + fichier sparklib 131 = 275).
  T3-fix3 (Haiku dc2aa947) : d6cc6beb, `cache.dir C:/a` après setup-alire + `C:/a` dans actions/cache + affichage de
  cache.dir. Revue Terra 58972249 : **SHIPS** (233 car. ; cache versionné par path) ; P2 commentaire faux
  (toolchain.dir suit cache.dir → C:/a/toolchains) corrigé par l'orchestrateur b4d8a781, revu Terra 23feace0 **SHIPS**.
- **Push correctif n° 3/5** : 7317acf8..1fab3730 (actionlint 0, `act -l` = main + windows-ingress, diff protégé vide).
  Runner Haiku f2fbc642 (archivable). Vérifié : Windows 48383105235 **failure**, CI 48383105219 **success**.
  `cache.dir (effective): C:/a` ; installation Alire 49 s + toolchain 85 s + gnatprove 30 s ≈ 2 min 45 s ; job 3 min 13 s ;
  setup-alire cache hit (~598 Mo), actions/cache miss, pas sauvé (job rouge). Échec termicap : `Could not sync build
  dir from C:/a\releases\win32ada_26.0.0_d9764d5f to C:/a\builds\win32ada_26.0.0_d9764d5f\d7fc4713…(64 hex)`.
  MAX_PATH ne suffit pas à l'expliquer ; reste 2 pushes. Diagnostic aveugle Terra (high) e8424738 en vol.
- Diagnostic Terra e8424738 (high) : « Could not sync build dir » = enveloppe de `Builds.Sync` qui masque l'exception de
  `Den.Filesystem.Copy` ; **MAX_PATH non démontré** (préfixe réel 95 → 226 ; win32ada ≈ 133) : le diagnostic
  25018007 était faux. T3-fix4 (Haiku ab985048) : 4dd0b62d, `dependencies.shared false` (plus de Builds.Sync),
  `cache.dir C:/a` gardé, réglage affiché, steps `alr -n -vv -d build` sur échec (termicap, harnais). Revue Terra
  3f71e043 : **SHIPS**, aucun finding (dépendances sous `<workspace>\alire\cache\dependencies`).
- **Push correctif n° 4/5** : 1fab3730..f039a4d6 (actionlint 0, `act -l` = main + windows-ingress, diff protégé vide).
  Runner f9342e07. Vérifié : Windows 48390092108 **failure** (« Select the toolchain », 2 min 58 s), CI 48390092097
  **success**. Cause (Terra 45bfc69f, **CERTAIN**) : `cache.dir C:/a` posé après setup-alire masque msys2 et la
  toolchain restaurés (cache par défaut) → réinstallation msys2 dans `C:/a\msys64`, miroir expiré. Les 85 s du run 3
  étaient cette réinstallation. Chemins sandboxés max : sparklib 202, win32ada 102.
- T3-fix5 (Haiku 2c51a39a) : ab0092c6, cache par défaut, `C:/a` retiré, `dependencies.shared false` gardé, `--get`
  non bloquant (RC 1 si clé absente, testé). Recommandation Terra « supprimer actions/cache + `--unset cache.dir` »
  **réfutée** (O-CIW-6) : `gh cache list` → seul cache Windows = setup-alire du 2026-12-08T08:34Z (avant C:/a), aucune
  entrée alire-Windows-* ; `--unset` d'une clé absente → RC 1. Revue Terra ab3ae8ea : **SHIPS**, aucun finding.
- **Push correctif n° 5/5** : f039a4d6..9ab13571 (actionlint 0, `act -l` = main + windows-ingress, diff protégé vide).
  Runner be87fb2e. Vérifié : Windows 48395381875 **failure**, CI 48395381838 **success**. Verts : setup-alire 68 s
  (cache hit ~598 Mo, 42 s), toolchain 2 s, gnatprove 20 s (install ≈ 90 s), siblings 7 s, **termicap 31 s (build OK)**,
  **build harnais 2 s OK**, `dependencies.shared = false`. Rouge : run du harnais, **9/9 vecteurs KO « launch or Win32
  call failed »** (aucun GetLastError imprimé). actions/cache miss, non sauvé. Budget de pushes W3 **épuisé** → stop,
  question au parent. Diagnostic aveugle Terra (high) b3dc9a2a en vol pour étayer la question.
- Diagnostic Terra b3dc9a2a : 8 points d'échec côté parent (tailles, CreatePipe, SetHandleInformation, CreateFileW NUL,
  CreateProcessW, ReadFile, attente, code de sortie) ; layouts x64 corrects ; cause PROBABLE CreateProcessW
  (lpApplicationName nul) ; non prouvée faute de GetLastError. Question Q-CIW-2 posée (49c173bf).
- **W4 (humain)** : reproduction locale sur la tour pc-amd-wsl côté Windows, tout dans `C:\aclida-ci\`, itération locale
  jusqu'à 9/9, puis un seul push n° 6 (détails : questions.md). Étape 1 : agent Haiku d'installation + reproduction
  (aucune écriture dans le worktree).
- Tour, passage 1 (Haiku 74dec9ef) : Windows 11 23H2 (22631.6199) ; C:\aclida-ci 635 Mo ; Alire 2.1.1 confiné (`-s`) ;
  « toolchain » **rouge** (282 s) : `alr toolchain` a lancé l'**installeur msys2** (interdit W4) → 5 raccourcis
  `Start Menu\Programs\MSYS2\*.lnk` + `AppData\Local\cache\qt-installer-framework` créés hors C:\aclida-ci, **supprimés**
  par l'agent (7 éléments datés de ce soir) ; HKCU uninstall/PATH intacts ; TEMP non vérifié. Plus curl exit 60 (TLS) :
  HKCU de l'humain contient `CURL_CA_BUNDLE=…\.curl\cacert.pem` + `CURL_INSECURE=1` (non touchés). Écarts GitHub :
  pas de msys2 préinstallé, cache.dir forcé sous C:\aclida-ci.
- Décision O-CIW-7 : msys2 extrait d'une archive de base dans C:\aclida-ci\msys64 (sans installeur), Alire pointé
  dessus (`msys2.install_dir`, `msys2.do_not_install`) ; CURL_* surchargés pour les processus des scripts seulement ;
  contrôle de propreté AppData/TEMP/menu Démarrer. Même agent relancé (sa propre tâche).
- Tour, passage 2 (74dec9ef, archivable) : msys2 extrait de `msys2-base-x86_64-20261120.tar.xz` dans
  C:\aclida-ci\msys64 ; Alire `msys2.install_dir`/`msys2.do_not_install` ; curl cygwin remplacé par une copie de
  System32\curl.exe dans C:\aclida-ci (CURL_* neutralisés pour les processus seulement) ; restes du passage 1 nettoyés,
  contrôle de propreté OK. Froid : settings 90 s, toolchain 17 s, gnatprove 34 s ; chaîne chaude 54 s. **9/9 KO
  reproduit** (vérifié : harness-run.rc = 1, HEAD c12c6be9).
- Codeur Haiku 267f03d4 (archivable) : passage instrumenté → « SECURITY_ATTRIBUTES is 20 bytes, x64 expects 24 » (cause
  réelle : layout des records Win32, pas CreateProcessW). 31d8480e : clauses de représentation (24/104/24), étape
  fautive + GetLastError, drainage du pipe. Tour **9/9 OK** (vérifié : build/run rc 0 ; arbre du harnais et
  windows.yml de la tour 98022b79 identiques à 31d8480e). Risques signalés : attente INFINITE, ReadFile en erreur.
  Revue aveugle Terra e9effffb en vol.
- Revue aveugle Terra e9effffb : **SHIPS** (layouts x64 exacts, handles fermés, GetLastError immédiat, vecteurs
  inchangés). P2 accepté (O-CIW-8) : `ReadFile` en erreur hors BROKEN_PIPE puis `WaitForSingleObject(INFINITE)` peut
  bloquer → borné par `timeout-minutes: 60` ; à reprendre en U3w (attente bornée). P3 : « 20 octets » = Size vs
  Object_Size, les clauses lèvent l'ambiguïté.
- **Push n° 6 (W4)** : 9ab13571..f1363e6e (actionlint 0, `act -l` = main + windows-ingress ; vs merge-base 752ef03f :
  seuls windows.yml, harnais, workflow/). Runner Haiku 1ac879a3 en vol.
- **O-CIW-9 (parent)** : ni push --force ni merge commit. Si Windows f1363e6e vert : rebase **local** sur b5a5dc3f
  (aucun fichier commun, merge-tree propre, vérifié par le parent), puis ci-local-fast VPS sur le HEAD rebasé
  (remote_gate pousse vers le bare du VPS, pas origin). Ce HEAD rebasé = futur fast-forward de main (accord humain) ;
  le push de main déclenchera windows.yml (contrôle post-merge). report.md : HEAD rebasé, `git diff f1363e6e <rebasé> --
  .github/workflows/windows.yml tools/ci/windows_ingress_harness` vide, origin/ci/windows-job reste à f1363e6e.
  Si rouge : stop + question.
- Runner 1ac879a3 (archivable). Vérifié `gh run view` : **Windows 48408777912 success**, **CI 48408778040 success**
  (f1363e6e) ; harnais **9/9 OK** sur Windows Server 2025 (image windows-2025-vs2026 20261129.326.1). Install 79 s
  (setup-alire hit ~598 Mo, 31,5 s ; toolchain 1 s ; gnatprove 17 s), termicap 22 s, harnais build 2 s / run 1 s ;
  job 2 min 21 s. actions/cache miss puis **sauvé** (614 Mo). Défaut cosmétique : `CACHE_HIT` vide sur miss → résumé
  « not run » (à reprendre en U3w).
- Rebase local sur b5a5dc3f → **aad07ca5** (37 commits signés ; diff windows.yml + harnais vs f1363e6e vide).
  Runner 384af5ac : `remote-gate heziode@paseo-agents aad07ca5 ci-local-fast` **RC 0**, 1999 s, 1 reprise `--resume` ;
  vérifié sur l'hôte : `.rc` 0, `.meta` head aad07ca5, « PASS workflow-push 1996s ».
- **report.md écrit : prêt à merger** (fast-forward de main sur ce HEAD, accord humain). origin/ci/windows-job reste à
  f1363e6e. Lot CI-W clos côté orchestrateur.
