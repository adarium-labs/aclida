# U3w — rapport de lot (en construction)

## Décisions prises sans l'humain (à valider au merge ; réversibles d'ici là)
| Id | Objet | Revue Codex | Statut |
|---|---|---|---|
| O-U3w-2..5 | Décisions de conception après revue Astra df99f0d4 (questions.md § Décisions orchestrateur) | Astra high | consensus |
| O-U3w-6 | Post public de To_UTF_16 (option (d) du relecteur) | Astra high e72dffc8 | option nouvelle retenue |
| O-U3w-7 | Test_Walk_Text_And_Octets sans exigence promue | Terra 945b5360 | consensus |
| O-U3w-8 | Budget de preuve du découpeur | consigne parent | — |
| O-U3w-9 | Conception du corps Windows W3 | Astra high 9cc11cc4 | consensus |
| O-U3w-10 | Scission llr_8_parse.87/.88, Post exact de Trim_Argument | Astra high 8c557cae | consensus |
| O-U3w-11 | F1 provenance WTF-8, F3 noms d'env, F2 → Q-U3w-10 | Astra high 3e024246 | consensus |
| O-U3w-13 | llr_8_parse.72 : Post complet sur Is_WTF_8 (verification proof conservée) | Terra c78c2753 | divergence initiale levée par argument |
| O-U3w-12 | Test de l'échec de lecture d'environnement par substitution de corps dans un projet de test | Astra high 3c8842f8 | divergence initiale levée par argument ; tranchée par le parent |
| O-U3w-14 | 8cf71aaf = alignement des switches de l'unité predicate dans style (pas de hausse de budget) | Terra a30bf1b3 | consensus |
| O-U3w-15 | .72 ancré par lemme d'équivalence privé (remplace O-U3w-13) ; repli test au budget existant | Astra high 119cbc45 | option nouvelle retenue (divergence levée par argument) |
| O-U3w-16 | Couverture : conjoints redondants retirés de Is_WTF_8 (sens inchangé), tests des helpers privés, helpers fantômes en Ghost | Terra b9c84919 | consensus (B levée par argument) |
| O-U3w-17 | Promotion de llr_17_env_backlog.7 → hlr_6_cli_env_config.8 / llr_17_env.51 (W3b) | Terra 9e5424f1 | consensus |
| O-U3w-18 | llr_17_env.51 vérifiée par review TEST-GAP (règle NO_COLOR non observable sans TTY), test en --@covers none | Terra d75c016d | consensus |
| O-U3w-19 | Échecs W4 Windows = défauts de test (Long_Integer 32 bits, env en processus POSIX-only + couverture Windows par lanceur CreateProcessW) ; overriding Finalize + -gnatyO common | Terra 1e88f8b6 | consensus |
| O-U3w-20 | Correctif W4 r3 : retrait des `--@covers llr_8_parse.77..86` de `Run` de la sonde (harnais ; LLR déjà couvertes par les splitting_tests) ; copies de chemins bornées dans launch_w4.c (refus si trop long) ; decode_line vérifie la longueur restante et rejette les entrées tronquées | Terra b21ef2a2 | consensus |
| O-U3w-21 | W5 : attente de l enfant du harnais CI bornée DÈS CreateProcessW, lecture comprise (lecture non bloquante : PeekNamedPipe + délai, ou E/S overlapped), TerminateProcess puis attente confirmée, commentaire corrigé ; `timeout-minutes` d étape (position initiale orchestrateur) jugé insuffisant | Terra a3b39854 | divergence initiale levée par argument (la borne doit couvrir la lecture : exigence O-CIW-8) |
| O-U3w-22 | Sélection du corps OS d Aclida.OS_Ingress sous Windows sans action utilisateur : `[gpr-set-externals."case(os)"] windows = { ALIRE_HOST_OS = "windows" }` dans libs/common/alire.toml ET libs/style/alire.toml (style compile common/src et porte libs/cli) ; Alire 2.1.1 pose les externals de toute la solution dans l environnement de gprbuild (consommateurs transitifs compris) ; défaut révélé par le run CI 49498514018 (corps POSIX compilé sous Windows, 4 tests KO) ; run-w4.bat ne force plus la variable ; vérif tour sur libs/cli | Astra high d3f83e9b | consensus (emplacement style ajouté par le relecteur) |

## Exemptions validées par l'humain
- `PRE_REVIEW_ALLOW=MASKING` — **VALIDÉE** (A-U3w-12, 2026-12-14), limitée au corps Windows de la seam d'ingress,
  frontière B-OS-3 : unité unique `libs/common/src/windows/aclida-os_ingress.adb` (`SPARK_Mode` Off), liaisons
  `GetCommandLineW`, `GetEnvironmentVariableW`, `SetLastError`, `GetLastError`, `GetEnvironmentStringsW`,
  `FreeEnvironmentStringsW`. Passée explicitement à la clôture ; toute autre unité Off = nouvelle question.

## Décisions humaines du lot (rappel)
- A-U3w-10, A-U3w-11, Q-U3w-13 (B : .76 en test), décisions W2 et tags common.

## Backlog
- Outillage : `prove.sh` sans `--clean` + cache VC indexé seulement par la version des prouveurs +
  `remote_gate.sh:526` qui copie le cache partagé = findings fantômes (diagnostic Terra 4e0fbff1 : 32 faux nouveaux
  sur common au VPS @67af59b6) ; la clôture doit partir d'un état de preuve propre.
- P2 W2 r4 : Post exact de Trim_Argument (copie 'Old quadratique sous -gnata).
- P2 W4 r4 (Terra 5470a628) : decode_line de tools/ci/windows_w4/launch_w4.c:93 accepte UTF-8 surlong, surrogates encodés et U+0000 (harnais de test ; vecteurs versionnés non concernés).
- P3 W5 r2 (Terra f24a8064) : harness_launch.adb:350 confond WAIT_TIMEOUT et WAIT_FAILED après TerminateProcess ; message « terminated » même non confirmé (échec bien rendu).
- Hors lot (constat diag 0a085cbe) : les switches Compiler d aclida_common (dont -gnatW8) ne sont pas transitifs : un crate consommateur qui compile common/src sans eux échoue (illegal character dans aclida-utf_8-substitution.ads).

## Gate de clôture VPS (2026-12-14, runner 74f2e3d1) — commit 45dda259, état de preuve propre
Préparation : `.proof-cache` et 7 `obj/gnatprove` du worktree de slug déplacés (mv) vers
`~/remote-gate/u3w-proof-cache-backup/20261214-174259`, `.proof-cache` vide recréé.
| Étape | RC | Durée |
|---|---|---|
| build-dev / build-style-dev / build-style-release / build-release | 0 / 0 / 0 / 0 | 82 / 13 / 8 / 141 s |
| test-cli | 0 | 382 s |
| e2e | 0 | 231 s |
| prove (sans cache) | 0 | 2525 s |
| prove-diff common / style / reflow / layout / aclida-terminal / cli / docgen | 0 ×7 (8/8, 8/8, 0/0, 0/0, 0/0, 112/112, 0/0 ; aucun nouveau) | 2-3 s |
| flow | 0 | 49 s |
| coverage | 0 (89,77 % ≥ baseline 87,34 % ; aucun fichier en hausse) | 893 s |
| reqs (validate-reqs + trace-check) | 0 | 76 s |
| pot / dco | 0 / 0 | 15 / 6 s |
| pre-review BASE=main | 2 — seul MASKING (windows/aclida-os_ingress.adb:36, exemption A-U3w-12) | 35 s |
Pre-review locale `PRE_REVIEW_ALLOW=MASKING` : RC 0 (TREE, COMMITS 177, MASKING waived, TESTS, TRACE, FORMAT PASS).
Contre-épreuve tour sans cache @c12d907a (runner 89dbb0ae) : prove 0, prove-diff common 8/8 et style 8/8.

## Gate de clôture W6 (2026-12-14/15, runner 117d1fbd) — branche @2ab5323b, état de preuve propre
Tour pc-amd@pc-amd-wsl : worktree de slug absent au départ (créé neuf par remote-gate), clone partagé sans
`.proof-cache` → aucun ensemencement, aucun `mv` nécessaire (vérifié par l'orchestrateur : `.proof-cache` créé à 23:39
par la preuve elle-même). `.rc` et tested HEAD vérifiés par l'orchestrateur sur la tour.
| Étape | Hôte | RC | Durée |
|---|---|---|---|
| build-dev / build-style-dev / build-style-release / build-release | tour | 0 ×4 | 20 / 4 / 2 / 40 s |
| test-cli / e2e | tour | 0 / 0 | 91 / 213 s |
| prove (sans cache) | tour | 0 | 569 s |
| prove-diff common / style / reflow / layout / aclida-terminal / cli / docgen | tour | 0 ×7 (8/8, 8/8, 0, 0, 0, 112/112, 0 ; aucun nouveau) | 1-2 s |
| flow / coverage | tour | 0 / 0 (89,79 % ≥ baseline 87,34 % ; aucun fichier en hausse) | 10 / 247 s |
| reqs / pot / dco | tour | 0 ×3 | 45 / 26 / 1 s |
| pre-review BASE=main | tour | 2 — seul MASKING (windows/aclida-os_ingress.adb:36, exemption A-U3w-12) | 10 s |
| ci-local-fast | VPS | 0 | 2190 s |
Pre-review locale `PRE_REVIEW_ALLOW=MASKING` : RC 0 (TREE, COMMITS 231, MASKING waived, TESTS, TRACE, FORMAT PASS).
Aucune baseline modifiée.

## Prêt à merger (W6, 2026-12-15) — sous réserve du run CI Windows (Q-U3w-14)
- Sous-lots W0, W1, W2, W3, W3b, W4, W5 (local) : oracle-passed ; revues Terra finales SHIPS (W4 r4 5470a628, guide
  d7a4b952, W5 r2 f24a8064). Branche feat/utf8-u3w-windows-ingress, rien poussé ni fusionné ; main n'a pas avancé.
- Décisions prises sans l'humain (à valider au merge) : O-U3w-2..21 (tableau en tête de ce fichier).
- Exemption validée par l'humain : PRE_REVIEW_ALLOW=MASKING (A-U3w-12), seule cause du RC 2 de pre-review.
- CI Windows : jamais exécutée sur GitHub ; push = Q-U3w-14 (recommandé : `git push origin HEAD:ci/windows-u3w`, car
  windows.yml ne se déclenche en push que sur main et ci/windows-*). Le réglage « required check » reste humain.
- Écarts constatés : `C:\aclida-ci\alr-settings\indexes` (re)téléchargé le 2026-12-14 21:56 par run-w4 avant la
  config privée (config partagée = config CI-W, effet net nul) ; mtime de `C:\aclida-ci` modifié (entrées temporaires
  u3w-w4/u3w-w5 créées puis retirées). termicap traite NO_COLOR="" comme présent (Contains) en Auto, contraire à
  ADR-0019 « non vide » : lib sœur, défaut antérieur au lot (humain).
- Suivis : docgen SOURCE_DATE_EPOCH hors seam (A-U3w-4) ; llr_17_env.51 TEST-GAP (pas de TTY) ; P2/P3 du § Backlog.
- Backlog outillage : `~/.alire/bin/gnatprove` FSF 15 dans le PATH hors `alr exec` ; prove.sh sans --clean + cache VC
  indexé par version des prouveurs + remote_gate.sh:526 qui réensemence le cache (findings fantômes) ; remote-gate sur
  un hash crée un worktree par hash (disque VPS) → passer la branche.
- À retirer (accord humain via le parent) : worktree VPS `~/workspaces/aclida-remote-gate-ffb9811f4b0c`. Sauvegardes de
  cache : tour `~/remote-gate/u3w-proof-cache-backup/20261214-173000` (vide), VPS `…/20261214-174259` (à trancher).
