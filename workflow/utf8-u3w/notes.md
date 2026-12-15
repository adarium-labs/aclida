# U3w — notes (orchestrateur)

## Règles permanentes (humain) — s'appliquent à toutes les sessions
- 2026-12-06 — Revue aveugle préalable de TOUT questionnement : question humaine ET arbitrage O-U4 tranché par
  l'orchestrateur (refus/acceptation d'écart, réfutation de finding, choix de représentation ; aucune exception pour les
  petits arbitrages). D'abord, revue indépendante de la problématique : Codex Astra high (choix de conception) ou Terra
  (classification, atteignabilité). Le problème lui est donné À L'AVEUGLE (code + faits, sans options ni
  recommandation). Puis comparer ; la décision ou la question indique « consensus » ou « divergence » et cite toute
  option nouvelle proposée par le relecteur. [Issue de cette revue REMPLACÉE par la règle 2026-12-14 ci-dessous ; la
  revue aveugle préalable reste la méthode.]
- 2026-12-14 (humain) — Si l'orchestrateur et une revue Codex aveugle (Astra conception, Terra classification)
  recommandent la MÊME option, l'orchestrateur DÉCIDE sans question : traçabilité et tags, tests, contrats privés,
  modifications de LLR/HLR, nouvelles chaînes .pot, outillage, ordre des sous-lots. Chaque décision est écrite en
  O-U3w-n (verdict Codex + faits) et listée dans report.md § « Décisions prises sans l'humain » ; l'humain les valide
  au merge ; réversibles d'ici là. Question OBLIGATOIRE seulement pour : merge ou push ; baseline ou exemption
  (PRE_REVIEW_ALLOW compris) ; changement d'API publique non décidé par le plan ou une ADR ; modification du CONOPS
  ou nouvelle ADR ; fait démenti après une décision humaine ; toute DIVERGENCE orchestrateur/Codex. L'échelle
  d'escalade épuisée n'est plus une question en soi : si une revue Codex bornée confirme la correction proposée, elle
  s'applique. Conséquence : la dérogation PRE_REVIEW_ALLOW=MASKING (corps Windows) reste à valider par l'humain dans
  le rapport (exemption).
- 2026-12-06 — Jamais `Ada.Strings.Unbounded` (ni appel ni nom) dans le code Aclida pour stocker des données (seule
  exception : la vue complète privée de `Aclida.UTF_8_Storage`, ADR-0045 §3). Si une preuve l'exige → le codeur
  s'arrête, question humaine.
- 2026-12-06 — (parent) Tout packet codeur exige, AVANT chaque commit et chaque gate : `awk 'length > 120'` sur les
  fichiers modifiés (sortie vide) et compilation des tests (build côté tests). Un gate complet ne sert jamais à trouver
  une ligne trop longue.
- 2026-12-07 — (parent) Le démon Paseo collecte l'exécution d'un agent resté IDLE : un agent qui rend la main pendant
  qu'un gate détaché tourne n'est jamais réveillé. Tout packet codeur/runner : ne JAMAIS rendre la main pendant un
  gate ; attendre au premier plan en boucle courte bornée (`tail --pid` ou `for i in $(seq 1 N); do test -f <étape>.rc
  && break; …; done`, chaque appel < 10 min, répété jusqu'au .rc), puis rapporter. Orchestrateur : agent sans
  notification dans le délai attendu → vérifier .rc/git log et relancer par send_agent_prompt.
- 2026-12-08 (parent, lancement U4) — Toute modif d'API Ada publique NON déjà décidée (plan, ADR-0045) → question
  avant de coder. Aucune modification de baseline preuve/couverture ni d'exemption sans accord humain explicite (diff
  exact). Ni code défensif, ni Assume, ni Annotate ; code inatteignable → humain. Codeurs : gates via
  `gmake local-gate LOCAL_ARGS="…"` uniquement. Clôture : `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl
  feat/utf8-u3w-windows-ingress closing"` (preuve sans cache) puis `ci-local-fast` sur le VPS ; vérifier chaque .rc
  soi-même. Un seul agent écrivain par worktree ; codeur Haiku 5.5 neuf par tâche ; relecteur Terra neuf par round,
  à l'aveugle ; escalade 2 refus → Sonnet 5.5 → 2 refus → Opus 5.5 → parent. Serena dans chaque prompt.
  Commits Conventional `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par fichier.
  Ni merge ni push. Handoff à ~120k tokens. Coordination jobs lourds : `flock /tmp/aclida-heavy.lock` (lot CI-W
  en parallèle).
- 2026-12-11 (parent) — Mémoire locale (16 Gio, ~14 pris ; gnat1 tué par OOM), valable pour tous les lots :
  (1) tout build/test local sous `flock /tmp/aclida-heavy.lock` et limité à `-j2` (`alr build -- -j2` ou équivalent
  gmake) ; (2) gates complets (gmake test, e2e, prove multi-unités) sur le VPS par `gmake remote-gate`, en local
  seulement compilation et tests ciblés ; (3) au plus 2 sous-agents vivants à la fois dans le lot ; archiver tout
  agent fini (libère son Serena/ALS).
- 2026-12-12 (parent) — Tout packet codeur commence par la commande de build IMPOSÉE
  `flock /tmp/aclida-heavy.lock alr build -- -j2` (ou le gmake équivalent sous flock) ; toute commande de build sans
  flock = refus du livrable (cause des OOM et objets abîmés). Après un build hors flock : vérifier les obj/ et, au
  moindre doute, recompiler propre sous flock.

- 2026-12-14 (parent, session 5) — (1) Tout codeur qui touche une spec, un contrat ou du code fantôme de common passe
  dans son gate `prove-diff` de common ET de style SUR LE VPS, crate entière (pas seulement les unités touchées) ; le
  local n'est pas un verdict pour ces findings. (2) Une revue en lecture seule ne remplace pas la preuve de la crate.
  (3) Rendre opaque ou déplacer un lemme dans une petite unité privée est autorisé pour réparer une preuve ; restent
  interdits : budget (--steps/Proof_Switches), Assume/Annotate, baseline.
- 2026-12-14 (parent, session 5) — Autorisation permanente pour toute ligne de clôture (VPS ou tour) : déplacer par
  `mv` (jamais rm) le `.proof-cache` et les `obj/gnatprove` du WORKTREE DE SLUG du lot vers
  ~/remote-gate/u3w-proof-cache-backup/<date>/, puis créer un `.proof-cache` vide (sinon remote_gate.sh:526 le
  réensemence). Le clone partagé n'est jamais touché.

## Journal
- 2026-12-12 — Lancement. Base main b3bfe398. Agents en vol : explorer lecture seule Haiku `436c8985-2734-429e-8b37-5fd14b9ea2dd` ; runner preuve common puis style Haiku `3f167017-ede8-4851-b33c-7a1b632010d0` (local, flock, -j2, logs /tmp/u3w-prove-{common,style}.{log,rc}).
- Runner preuve (2) Haiku `b24a00a4-ec5e-4cdc-b80c-e70eff89d0da` (remplace 3f167017, archivé).
- Prochaine action : rapport explorer → plan.md (sous-lots, delta API) → avis aveugle Astra high → rapport parent.
- Tour : tout usage de la tour (Linux ou Windows) = créneau à demander au parent ; U5a passe avant.
- O-U3w-1 corrigé par le parent : versions vérifiées DANS `alr exec -- bash -c …` depuis le crate (16.1.0). Preuve locale autorisée sous flock -j2 ; gate complet sur VPS.

## Backlog outillage
- `~/.alire/bin/gnatprove` (FSF 15.0) est dans le PATH hors `alr exec` : il masque le gnatprove 16.1.0 des crates pour
  toute commande lancée hors `alr exec` et est probablement à l'origine des .ali GNAT 15 dans les dossiers partagés des
  libs sœurs. À traiter par l'humain (retrait du PATH ou désinstallation).

## Faits d'exploration 1 (agent 436c8985, archivé)
- Plan U3w = migration-plan.md:42 ; dépend U3 + CI-W ; risques §5 l.152-154. ADR-0045 §4.1 = 0045:291-357 : déjà
  DÉCIDÉ : WTF-8 dans le même raw getter (pas d'accesseur Windows), texte = décodage UTF-16 direct (1 U+FFFD par
  surrogate isolée, PAS Algorithm R sur WTF-8), unités pures SPARK + bindings Off, `Aclida.UTF_8.WTF_8` public
  (`Is_WTF_8` expression function, `To_UTF_16 (Raw) return Wide_String with Pre => Is_WTF_8 (Raw)`), compilé partout ;
  oracle différentiel = Ada.Command_Line du même run-time GNAT, toute différence (jokers compris) = échec à résoudre.
- OS_Ingress : spec privée libs/common/src/aclida-os_ingress.ads (header l.27-32 prévoit déjà le corps Windows,
  « same specification holds ») ; corps POSIX src/posix/ (Off, __gnat_getenv + Ada.Command_Line) ; sélection
  aclida_common.gpr:7-17 (`ALIRE_HOST_OS` windows → src/windows, absent). Marques U3w : os_ingress.ads:31,
  os_ingress_value.ads:18. Tests libs/common/tests/src/aclida-os_ingress_tests.adb (13 routines).
- Aclida.UTF_8 : pas de `Is_UTF_8`, prédicat = `Is_Well_Formed` ; pas de WTF_8 nulle part.
- boundaries.md : format l.17-26 ; B-OS-2 (l.226-243) dérive (dit Ada.Environment_Variables, corps réel __gnat_getenv ;
  pas de champ Evidence ; « Owner » au lieu de « Owner ADR »).
- windows.yml : job `windows-ingress` ; marques U3w l.15-16, 24, 219-227 ; harnais tools/ci/windows_ingress_harness ;
  O-CIW-8 = harness_launch.adb:214-247 (ReadFile, WaitForSingleObject INFINITE) ; CACHE_HIT windows.yml:199/213.
- ci.yml : commentaire termicap périmé l.34-36 ; `alr-version` 36× dans setup-alire@v4 (raison à confirmer).
- Repro tour : utf8-ciw report.md:80-96, notes.md:144-182 (C:\aclida-ci, msys2 extrait, curl System32 copié,
  CURL_* neutralisés, CRLF via core.autocrlf false). CURL_INSECURE=1 dans HKCU humain (fin de lot : question).
- B5 backlog : closing ne compile pas reflow seul en -gnatwe (report.md:231-235).
- Guide : aucune page Windows ; voisins docs/guide/reference/api-command.md:65-76.
- Survey : aucun framework n'a d'accesseur brut spécifique Windows ; clap OsStr/WTF-8 (déjà dans ADR).
- Explorer 2 Haiku `faeb9551-2571-4b9a-af4b-255a202912af` : rtinit.c GNAT 16 (jokers, CommandLineToArgvW, page de
  code), règles CRT vs CommandLineToArgvW, itération env, corps POSIX, exigences existantes, harnais, setup-alire inputs.

## Faits d'exploration 2 (agent faeb9551, archivé ; sources GCC 16 dans /tmp/u3w-gcc)
- GNAT 16 rtinit.c : argv = découpeur maison `__gnat_get_argw (GetCommandLineW ())` (rtinit.c:242, 424), ni
  CommandLineToArgvW ni __wargv. Jokers `*`/`?` expansés par FindFirstFile (440-461) sauf argument entouré
  d'APOSTROPHES ; `"*.txt"` EST expansé (guillemets déjà retirés). Pas de correspondance → argument tel quel.
  Conversion WS2SC = WideCharToMultiByte(__gnat_current_codepage, 0) (mingw32.h:74-76), défaut CP_UTF8, env
  GNAT_CODE_PAGE (rtinit.c:366-376) → surrogate isolée = U+FFFD avant Ada. argv[0] = SearchPath (434).
  `""` dans zone entre guillemets : ferme puis rouvre (déduit, non exécuté) ≠ CRT (`""` → `"` littéral).
- Noms de fichiers : __gnat_os_filename (adaint.c ~746-760) WS2SC + encoding=utf8 ; côté Ada non vérifié.
- env : __gnat_getenv = getenv CRT étroit (env.c:88-90).
- Aucune itération d'environnement dans libs/*/src → aucun consommateur de GetEnvironmentStringsW.
- Contournements de la seam (lecture env directe Ada.Environment_Variables) : style.adb:109-115,
  aclida-terminal.adb:116-117 (NO_COLOR), aclida_docgen_main.adb:68-69 (SOURCE_DATE_EPOCH).
- OS_Ingress_Value : Environment_Value = Present + Raw Unbounded_String (existant) ; Text/Scalar_Count/Octets_Before
  calculés par Algorithm R (UTF_8_Steps.Second_Allowed refuse ED A0 → 3 U+FFFD pour ED A0 80). Donc un corps
  Windows qui remplit Raw en WTF-8 viole le header (1 U+FFFD par surrogate) si Value/Decoding restent tels quels.
- Exigences Windows déjà approuvées mais en backlog (hors chaîne tracée) : backlog/llr/llr_8_parse_backlog.yaml
  desc 1-3, backlog/llr/llr_17_env_backlog.yaml desc 1, backlog/hlr/hlr_2_cli_parsing_backlog.yaml desc 1,
  backlog/hlr/hlr_6_cli_env_config_backlog.yaml desc 1.
- Harnais CI-W : 9 vecteurs, l'enfant harness_probe lit GetCommandLineW/GetEnvironmentVariableW en hexa ; ne dépend
  d'aucune lib Aclida (gpr). OS_Ingress est un paquet PRIVÉ : un enfant externe ne peut pas le `with`.
- setup-alire@v4 inputs : version, branch, toolchain, msys2, cache ; PAS `alr-version` (« Unexpected input »), donc
  les 36 lignes `alr-version:` de ci.yml sont à supprimer ; alr installée = `version` 2.1.1.
- Tests common : tests/aclida_common_tests.gpr, enregistrement aclida_common_tests.adb:42.
- Astra high aveugle `df99f0d4-0fc8-432f-b0f6-a72569928f05` lancé sur P1-P8 (faits F1-F9 donnés sans options).
- 2026-12-12 ~21:55 — Parent : créneau Windows tour 45 min max pour confirmer par exécution les constats rtinit.c
  (`""`, jokers, U+FFFD) avant les questions. Runner preuve b24a00a4 archivé pour rester à 2 agents ; son job détaché
  `tools/prove.sh common` (pid 687479) attend le flock (log vide) → vérifier /tmp/u3w-prove-common.rc plus tard ; style
  à relancer. Sonde Windows Haiku `0695a908-5a28-41d2-a8e1-7424b093676f` (20 vecteurs, ADA/CRT/CommandLineToArgvW,
  résultats /tmp/u3w-win-probe/, nettoyage C:\aclida-ci\u3w-probe\). Libérer la tour sur demande du parent.

## Avis aveugle Astra high (df99f0d4, archivé) — résumé, comparé au plan (P1-P8)
- P1 découpeur : Astra = reproduire la grammaire GNAT 16 (`skip_argument` sur UTF-16, `""` → GNAT, consommer argv[0]
  sans SearchPath ; espace en tête → argv[0] vide, 1er mot = argument 1) ; oracle = nombre/ordre/octets de
  Argument(I) sur UTF-16 bien formé en CP_UTF8 ; arbitrage humain (amende ADR §4.1 « CRT rules »). Orchestrateur
  (plan) penchait CRT → DIVERGENCE, à trancher sur faits mesurés (sonde 0695a908).
- P2 jokers : littéraux (pas d'expansion, apostrophes littérales) ; décision humaine + amendement ADR et LLR
  backlog l.14-20 ; tester 0/1/n correspondances. CONSENSUS.
- P3 texte : parcours SPARK privé des unités UTF-16 partagé argv/env (un pas = paire valide ou unité seule → scalaire
  + largeur brute) ; l'instantané garde sa PROVENANCE (constructeurs Windows depuis UTF-16 ; Of_Octets garde
  Algorithm R) ; ne pas déduire la provenance du contenu. Lemme par induction : WTF-8 du préfixe parcouru avec
  triplet surrogate → 1 scalaire = texte direct, même compte, même décalage. Option nouvelle du relecteur (le plan
  envisageait une marche WTF-8 choisie par OS) → retenue.
- P4 arguments : copie de GetCommandLineW à l'élaboration ; deux passes (mesure puis remplissage) dans des tableaux
  de taille exacte ; prouver progression, égalité mesure/remplissage, représentabilité ; pas d'Unbounded. Retenu.
- P5 WTF_8 public : Is_WTF_8 (vide OK ; séquences UTF-8 minimales ou triplets surrogate ; interdit triplet haut suivi
  de triplet bas) ; To_UTF_16 Pre Is_WTF_8, Result'First = 1, Length <= Raw'Length, NUL préservé ; encodeur + lemmes
  privés ; représentabilité de l'encodeur (Wide_String long → String trop long). CONSENSUS avec la proposition.
- P6 harnais : enfant `Aclida.Ingress_Probe` (corps qui `with` la seam) dans un projet de test lié à aclida_common ;
  lanceur CreateProcessW indépendant inchangé ; attendus fournis par le parent (argv ET env). Retenu.
- P7 GetEnvironmentStringsW/Free : reporter jusqu'au 1er consommateur ; accord humain (exigence approuvée
  llr_17_env_backlog l.13, ADR 0045:337-340). CONSENSUS.
- P8 hors seam : style + terminal DANS le lot ; docgen (hors hiérarchie Aclida) → décision de périmètre, suivi
  distinct recommandé. À poser.
- P9 noms : vide / non WTF-8 / NUL / `=` → absent sans appel OS ; tampon dimensionné au max Win32 documenté
  (32767 + terminateur) pour lecture unique ; distinguer présent-vide et ERROR_ENVVAR_NOT_FOUND. CONSENSUS (absent).
- P10 : CI : fichier non-BMP créé par CreateFileW puis ouvert par l'API Ada étroite, GNAT_CODE_PAGE absente puis
  CP_UTF8 ; documenter CP_ACP ; épingler le run-time de l'oracle ; prove en ALIRE_HOST_OS=windows sous Linux.
- Sonde Windows 0695a908 archivée ; tour nettoyée (C:\aclida-ci\u3w-probe absent, vérifié) et LIBÉRÉE ~21:58. Résultats copiés dans workflow/utf8-u3w/win-probe/.
- Preuve common : rc 0, « all proved: common » (8 unproved = baseline), Summary logged in présent. Runner style + prove-diff Haiku `422a914b-59e2-4474-b38b-e609cb51368e` en vol.
- Questions Q-U3w-1..6 et décisions O-U3w-2..5 dans questions.md. Prochaine action : réponses du parent ; W0 (exigences) et W1 (WTF_8) peuvent démarrer sur les hypothèses par défaut.
- E0 fait (runner 422a914b archivé ; .rc vérifiés par l'orchestrateur) : prove style rc 0 (Summary logged in présent), prove-diff common rc 0, prove-diff style rc 0 ; 8 unproved = baseline dans chacun. Aucun agent en vol ; attente des réponses Q-U3w-1..6.
- 2026-12-12 ~22:20 — A-U3w-1..6 écrites ; plan.md : signatures WTF_8 + sous-lots W0-W6 (W3b NO_COLOR) ; Q-U3w-7 (Pre de représentabilité From_UTF_16, non bloquante). W0 lancé : codeur Haiku `1e543722-1884-46ca-9db6-53b502928d35` (exigences + amendement ADR-0045). Refus W0 : 0.
- W0 codeur 1e543722 : 5b9a4c5e (exigences backlog, convention README : promotion à l'implémentation) + ea1acb56 (ADR-0045 §4.1) ; validate-reqs 0, pre-review 0. Le codeur a utilisé git stash (restauré par SHA) car mes fichiers workflow non commités bloquaient TREE : désormais commiter plan/notes AVANT chaque dispatch. Revue Terra W0 r1 à lancer.
- W0 : Terra r1 d9540722 DO NOT SHIP (F1 Is_WTF_8 paire, F2 bascule 0 antislash, P2) → 27fcdcd3 ; Terra r2 e81ea596 SHIPS. Refus W0 = 0 (P2 seuls = SHIPS avec corrections, rappel parent 2026-12-13). Agents archivés. W1 suivant.
- W1 codeur Haiku 80e36a31 (archivé) : commits de reprise e2850ce8 bb5afc8e 7161d301 20520daa d9dfb89f (build + 152/152 tests verts ; promotion llr_8_parse.71-.75 + hlr_2_cli_parsing.13). Preuves ROUGES : wtf8_steps 9 (Put sans borne -4, limite de pas), utf_16_walk 1 (prédicat Text), wtf_8 ~15 ; round trip public indémontrable (Q-U3w-W1-1 : To_UTF_16 non caractérisé). Astra aveugle e72dffc8 sur Q-U3w-W1-1 + stratégie de preuve. Ensuite : preuves W1 par un Sonnet 5.5 NEUF (escalade : Haiku bloqué en preuve après 3+ tentatives). Écarts Haiku à relire en revue : Assertion_Policy Loop_Invariant => Ignore dans le walk ; Serena non utilisé ; backlog LLR renuméroté 1..14 (clés contiguës exigées).
- O-U3w-6 (Refined_Post, pas d'API) ; W1 preuves → Sonnet 5.5 neuf.
- 2026-12-13 — W1 preuves (Sonnet 5.5, commit 468adc23) : Put/Atom, To_UTF_16 (Refined_Post), From_UTF_16 (aller-retour public), Text, et 8 unités privées ghost (Prefix_Lemmas, Width_Lemmas, Validity, Predicate, Model, Encode) : 0 finding par unité ; prove common = baseline (8 dans aclida-conversion). Leçons de preuve :
  - le prouveur SANS `-f` rejoue des résultats périmés (findings fantômes « step limit » sur des VC triviales) ; en développement toujours `-f` ; les `prove-unit` du gate donnent 0 finding.
  - budget 11200 pas : une VC triviale échoue dès que le contexte contient les définitions quantifiées (Is_Well_Formed, Sequence_Width_At) ; remèdes : prédicats ghost opaques dans le corps d'une petite unité (Prefix_Lemmas, Validity, Model), procédure à contrat pour chaque corps de boucle (Append_Scalar, Append_Step, Append_Unit), invariants en forme soustractive, lemmes d'atome scindés par largeur.
  - `for some Back in 0 .. 2` : l'introduction de l'existentiel échoue sous cvc5 et Z3, passe sous Alt-Ergo : unité `Aclida.UTF_8_WTF8_Predicate` seule, drapeaux dans aclida_common.gpr (précédent : corps SPARKlib vendu).
  - tranches `S (S'First .. S'First + (N - 1))` : forme sans débordement ni warning -gnatww.
  - Assertion_Policy : Loop_Invariant/Assert/Pre/Post => Ignore conservés dans le walk et WTF_8 : invariants et lemmes appellent des fonctions fantômes retirées par Ghost => Ignore (compilation impossible sinon) ; Is_Well_Formed_Prefix évalué rendrait Text quadratique.
  - Bug réel (iii) corrigé : compteur `Done` d'unités écrites (To_UTF_16) ; AoRTE prouvée, non observable par test (entrée de longueur Natural'Last).
  - Lemme inverse (llr_8_parse.75) FAIT (suite) : lemme ghost privé `Lemma_Round_Trip` (corps de WTF_8) : From_UTF_16 (To_UTF_16 (Raw)) = Raw sous Is_WTF_8 et Raw'Length <= Natural'Last / 3. Preuve : Is_WTF_8 => Satisfies (Alt-Ergo, Predicate) => marche valide (Valid : un pas qui finit en O exclut tout pas couvrant O) ; Unique : deux chaînes Is_WTF_8 qui décodent les mêmes unités sont égales (récurrence sur les deux marches ; 4 octets vs deux triplets exclu par la règle de la paire ; un pas valide = Atom de son point de code). Seul To_UTF_16/From_UTF_16 publics + Refined_Post servent.
  - pre-review : TESTS échoue sur Test_Walk_Text_And_Octets (aclida-utf_8-wtf_8_tests.adb:154, test de Haiku) : aucun LLR promu ne couvre le texte du parcours (backlog llr_8_parse_backlog.14, parent hlr_2_cli_parsing_backlog.1, non promus) → Q-U3w-W1-2.
- W1 r1 Terra 945b5360 : DO NOT SHIP, F1 P2 (filiation des LLR promus .71-.75 ambiguë après renumérotation du backlog ; commentaire backlog l.9 faux). Refus W1 = 0 (P2 seul). O-U3w-7 (scission énoncé 14 → llr_8_parse.76). Renvoyé au Sonnet bfa3d412.
- Règle (parent 2026-12-13) : seuls P0/P1 bloquent ; un DNS avec seulement des P2 = SHIPS avec corrections, ne compte pas comme refus ; correction vérifiée par l'orchestrateur sans nouveau round sauf si elle touche du code.
- W1 clos : F1 CONFIRMED ed0f3f9a + c1eafc1e (requirements + 1 ligne --@covers ; aucun code) ; vérifié : diff, git status propre ; pre-review 6 PASS (rapport codeur). Sonnet bfa3d412 archivé. W2 (découpeur) suivant.

## HANDOFF (2026-12-13, orchestrateur Opus 5.5 n°1, contexte ~120k) — repartir de ce fichier seul
État : HEAD 57ec883e (+ fichiers W2 NON suivis : libs/common/src/aclida-os_ingress_splitting{,-model}.ad[sb], build
vert, preuve rouge 21 unproved sous --steps=11200). Aucun agent en vol (tous archivés). Aucun heartbeat. Rien poussé.
- W0, W1 : oracle-passed (plan.md). Compteurs de refus : W0 = 0, W1 = 0, W2 = 0 (règle parent : seuls P0/P1 bloquent ;
  un DNS à P2 seuls = SHIPS avec corrections vérifiées par l'orchestrateur, nouveau round seulement si du code change).
- W2 : codeur Haiku 9076da85 (archivé) bloqué en preuve après 3 tentatives (comme W1) → PROCHAINE ACTION : codeur
  Sonnet 5.5 NEUF sur W2, repartant des fichiers non suivis, avec les techniques W1 (unités ghost séparées,
  quantificateurs dans les corps de lemmes, fonctions ordinaires à contrat plutôt qu'expressions en boucle, indices
  relatifs / tests soustractifs, -f en développement). Écarts Haiku à reconsidérer : `MAX_LINE = 32 767` en Pre (le
  corps Windows W3 ne pourra pas l'établir depuis une donnée OS sans garde : préférer un domaine sans borne arbitraire,
  sinon question) ; Assertion_Policy Post restreinte. Q-U3w-W2-1 (budget de pas) : réponse orchestrateur à écrire =
  « d'abord A (réduire le modèle, Sonnet) ; B (Proof_Switches par unité, précédent W1 aclida-utf_8_wtf8_predicate) seulement
  après revue aveugle si A échoue ». Packet W2 initial : à recopier depuis l'historique de l'agent 9076da85 (ou réécrire :
  GOAL/CONTEXT/SPEC/GATE comme W1, tests = 20 vecteurs win-probe sauf V12/V13 attendus littéraux `*.txt`, promotion
  llr_8_parse_backlog 3-13 → llr_8_parse.77+ avec filiation datée).
- Référence grammaire : ~/.cache/u3w-ref/rtinit.c (skip_quoted_string l.92-168, skip_argument l.169-241,
  __gnat_get_argw l.242-290) ; jokers l.~420-465 exclus.
- Ensuite : W3 (corps Windows + bindings Off + itération interne d'env + snapshot à provenance O-U3w-2 + noms O-U3w-5 +
  boundaries.md, compile/preuve ALIRE_HOST_OS=windows), W3b (NO_COLOR style/terminal par la seam), W4 (tour, créneau à
  demander au parent), W5 (CI, push = question), W6 (clôture : remote-gate tour closing + ci-local-fast VPS, report.md,
  question CURL_INSECURE).
- Règles : questions.md en tête de notes.md (Règles permanentes) ; commiter plan/notes AVANT chaque dispatch (pre-review
  TREE) ; prove-unit rend RC 0 même avec findings ; versions seulement dans `alr exec -- bash -c` du crate ; max 2 agents.
- Backlog outillage : ~/.alire/bin/gnatprove FSF 15 hors alr exec ; docgen SOURCE_DATE_EPOCH hors seam (A-U3w-4, report).

## Session 2 (orchestrateur Opus 5.5 n°2, 2026-12-13)
- Repris du HANDOFF. O-U3w-8 écrit (A d'abord ; MAX_LINE à revoir). Codeur W2 Sonnet 5.5 neuf : voir ligne suivante.
- Codeur W2 Sonnet 5.5 `73c12231-dea1-4c0a-abc7-7641e31d5832` lancé (budget 11200 gardé, MAX_LINE à revoir, Assertion_Policy Post, tests 20 vecteurs, promotion llr_8_parse.77+). Seul agent en vol. Refus W2 = 0.
- W2 rendu par Sonnet 73c12231 (archivé) : 88cdc94b..5f59c890 ; 5 unités SPARK 0 non prouvé (PROOF_CACHE=off, 11200),
  prove common 8 = baseline, 163 tests, validate-reqs/pre-review/check-coverage RC 0 ; trace-check RC 2 (23
  E-TRACE-UNCOVERED : libs/common/tests hors TEST_CRATES, Makefile:95 ; llr_8_parse.71-.76 W1 déjà rouges → la
  clôture W1 n'avait pas passé trace-check). MAX_LINE supprimée (Pre `Line'First = 1` seule). Cause du blocage
  Haiku : cache VC périmé (.proof-cache/common/vc supprimé) → verdicts de preuve avec PROOF_CACHE=off.
  Vecteur 14 : ADA mesuré `'*.txt'` → `*.txt` (contredit questions.md « Faits mesurés ») ; codeur attend `'*.txt'`
  (A-U3w-2), 2e écart nommé dans llr_8_parse.86 → à vérifier.
- En vol : revue Terra r1 aveugle `d2cbacc7-b52b-4994-b5db-62bcc7e339ab` ; faits trace-check Haiku
  `59e0b08f-fec7-494f-83bb-8bc26a3b0ad2`. Puis arbitrage trace-check (revue aveugle Terra avant décision).
- Parent (2026-12-13) : (1) vecteur 14 = NOUVELLE question humaine (fait faux dans Q-U3w-2/« Faits mesurés ») après
  revue aveugle Astra (faits seuls) ; options (a) apostrophes littérales + 2e écart différentiel, (b) retrait comme GNAT
  (cohérent A-U3w-1), jokers toujours non développés ; coûts. (2) trace-check common = question humaine sur le modèle
  B5 (Q-B5-6 = 1 : crate dans TEST_CRATES, chaque routine taguée, `none:` avec raison précise ; waivers jugés
  inacceptables par Terra) ; revue aveugle + nombre de routines à taguer.
- Faits vecteur 14 (vérifiés orchestrateur) : results.txt:216-228 RAW `probe '*.txt'` → ADA 1 arg `*.txt` (2A2E747874),
  CRT et SHELL `'*.txt'`. rtinit.c:440-442 : quoted = argument (après découpage) commençant ET finissant par `'`,
  longueur > 1 ; l.491-496 : SANS joker, l'argument est rendu sans ses apostrophes extrêmes si
  `quoted && __gnat_do_argv_expansion` ; avec joker et quoted : pas d'expansion, apostrophes retirées (append_arg
  l.290-320, quoted → copie value+1 sans le dernier caractère). Donc GNAT retire les apostrophes extrêmes de TOUT
  argument `'…'` (avec ou sans joker), sauf si l'expansion est désactivée (__gnat_do_argv_expansion = 0).
  questions.md « Faits mesurés » disait `'*.txt'` → `'*.txt'` partout : FAUX pour ADA.
- W2 revue Terra r1 (d2cbacc7, archivé) : SHIPS, 0 finding (grammaire = rtinit.c, préconditions établissables par W3
  sans garde, politiques Ghost/Refined_Post Ignore jugées saines). W2 reste ouvert : questions vecteur 14 et
  trace-check common. Refus W2 = 0.
- Avis aveugle Astra high vecteur 14 `97f8dae1-b371-404c-a7db-6d2f54c4ce4e` (faits seuls). En vol aussi : Haiku
  trace-check 59e0b08f.
- Astra 97f8dae1 (archivé) : A (retrait comme GNAT), option nouvelle C (retrait autour d'un joker seulement). Q-U3w-8
  écrite (consensus A).
- Faits trace-check (Haiku 59e0b08f, archivé) : HEAD RC 2 (23 : .71-.76 test+proof, .77-.87 test) ; main RC 0 ;
  c1eafc1e RC 2 (12, .71-.76). Simulation TEST_CRATES + libs/common/tests sur main : 52 E-TRACE-UNTRACED
  (conversion 38, containers 5, results 9) + 2 E-TRACE-METHOD (os_ingress_tests.adb:200/:230 → .68/.69 proof seul).
  TEST_CRATES surchargeable en ligne de commande. Worktree frais : copier alire.lock + lier siblings.
- Avis aveugle Terra trace-check `1ea21d6b-e7e4-4a2b-83be-9e6264f48aa6` (inclut le volet proof de .71-.76).
- Terra 1ea21d6b (archivé) : A (TEST_CRATES + 52 tags + 2 METHOD) ; volet PROOF .71-.76 = ancres `--@covers` sur des
  Post réels (trace_chain.yaml:41-50, modèle os_ingress_decoding.ads:105), travail du lot. Q-U3w-9 écrite (consensus).
- Session 2 suite (2026-12-13) : A-U3w-8 (apostrophes = A) ; W3 lancé en parallèle (ordre parent) dans le worktree
  /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u3w-w3 (wks_f6795512bbbb0abb, branche feat/utf8-u3w-w3-windows-body).
  Phase 1 conception Haiku a2783993 (archivé) → a85189f8 (w3-design.md sur la branche W3) ; avis aveugle Astra
  9cc11cc4 (archivé) → O-U3w-9.
- W2 apostrophes Sonnet a529267f (archivé) : 617f0fa9..0f1e00a0 ; 0 non prouvé (prove.sh common -- --clean,
  PROOF_CACHE=off ; LEÇON : obj/gnatprove rejoue des échecs périmés même sans cache VC → --clean avant tout verdict),
  164 tests, prove-diff/validate-reqs/pre-review/check-coverage RC 0. ÉCART de conception : retrait par les tables
  (Trim_Argument : Starts+1, Lengths-2) ; les apostrophes restent dans Units hors argument ; arguments non contigus ;
  Total_Units les compte → W3 lit chaque argument par Starts/Lengths, n'encode pas Units en bloc. Soumis à la revue r2.
- En vol (2) : revue W2 r2 Terra aveugle `f06e05b3-9f60-4909-ba90-a352fd357c55` (42131b1b..0f1e00a0, juge aussi le
  contrat Units non contigu) ; W3 phase 2 Haiku `e2bc4410-8fd8-4b28-9739-930ca389589c` (worktree utf8-u3w-w3, rebase
  sur cddddbd2, puis stockage → itération → corps Windows → boundaries → exigences ; prévenu que le contrat Units
  peut changer). Q-U3w-9 sans réponse. Refus : W2 = 0, W3 = 0.

## HANDOFF (session 2 → session 3, 2026-12-13) — repartir d ici
(trash).

## État
- Branche principale feat/utf8-u3w-windows-ingress (worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u3w),
  HEAD a60d5524 au lancement du codeur. Rien poussé.
- Branche W3 feat/utf8-u3w-w3-windows-body (worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u3w-w3,
  wks_f6795512bbbb0abb), rebasée sur cddddbd2 par le codeur W3 ; à fusionner dans la branche principale à la fin de W3
  (merge local ou rebase, décision orchestrateur ; pas de push).
- W0, W1 oracle-passed. W2 : r1 SHIPS (88cdc94b..5f59c890) ; apostrophes A-U3w-8 (617f0fa9..0f1e00a0) ;
  r2 Terra f06e05b3 = DO NOT SHIP : R1 P1 (U+0000 au milieu de Line traité comme unité, GNAT s'arrête au NUL,
  rtinit.c:175 ; llr_8_parse.84 trop large), R2 P2 (commentaire Units l.79 faux depuis le retrait par tables).
  Contrat Units non contigu (apostrophes laissées dans Units hors tranche) NON relevé comme défaut par r2.
- Compteurs de refus : W2 = 1 (niveau Sonnet ; encore 1 → Opus 5.5 neuf) ; W3 = 0.

## Agents en vol (2)
- `1caf6a4f-cdde-4f06-8145-dc2b15c84c4c` Sonnet : corrections r2 (R1 : Pre « aucun U+0000 dans Line », test NUL,
  llr_8_parse.84 restreinte + carte ; R2 : commentaire). Worktree utf8-u3w. Ensuite : vérifier git log/status, revue
  Terra r3 NEUVE à l'aveugle (diff des corrections + contrat d'ensemble), puis prévenir W3 de se rebaser.
- `e2bc4410-8fd8-4b28-9739-930ca389589c` Haiku : W3 phase 2 (stockage Environment_Value sans Unbounded via vecteur
  formel SPARKlib → Iterate_Environment → corps Windows src/windows → boundaries.md B-OS-2/B-OS-3 → exigences).
  Prévenu (steer) de la Pre NUL à établir par construction (copie Off jusqu'au NUL, prémisse B-OS-3).
  Il rapporte ; s'il bloque en preuve après 3 tentatives il s'arrête (alors : Sonnet neuf).

## Questions
- Q-U3w-9 (libs/common/tests dans TEST_CRATES + 52 tags `none:` + 2 METHOD .68/.69) : posée au parent, SANS réponse.
  Volet PROOF .71-.76 (ancres `--@covers` sur des Post réels, trace_chain.yaml:41-50, modèle
  aclida-os_ingress_decoding.ads:105) = travail du lot, à faire (codeur) après la réponse ou en parallèle.
- O-U3w-9 (conception W3) consigné dans questions.md (cddddbd2).

## Leçons de la session
- obj/gnatprove rejoue des échecs « step limit » périmés même avec PROOF_CACHE=off : `tools/prove.sh <crate> -- --clean`
  avant tout verdict.
- Pendant qu'un codeur écrit dans un worktree, l'orchestrateur n'y commite pas (pre-review TREE) : notes en attente
  hors dépôt.

## Suite
W2 r3 → clôture W2 (oracle : build/tests/prove --clean/prove-diff/validate-reqs/pre-review ; trace-check après
Q-U3w-9) ; W3 rebase + revue ; W3b (NO_COLOR style/terminal par la seam) ; W4 (tour : créneau au parent) ;
W5 (CI, push = question) ; W6 (clôture : remote-gate tour closing + ci-local-fast VPS, report.md, CURL_INSECURE).

## Mise à jour (fin session 2) — W3 Haiku e2bc4410 ARCHIVÉ, bloqué en preuve au groupe 1
- Worktree utf8-u3w-w3 : HEAD f8502069 (rebasé), 2 fichiers NON commités aclida-os_ingress_value.ads/.adb (stockage
  par vecteur formel SPARKlib) : build RC 0, 4 checks medium non prouvés (step limit) : adb:29:37 (Pre Element dans
  Raw), adb:42:33 (invariant de boucle Count dans Of_Octets), ads:45:73 (borne basse Raw'Result'Length), ads:54:16
  (Post Of_Octets Length = Raw'Length). Groupes 2-5 non commencés ; lemme d'induction walk/raw non écrit.
- Option Haiku (b) « tableau borné 32 767 au lieu du vecteur » : à REJETER (règle AoRTE : pas de tampon borné
  alimenté par la donnée ; POSIX non borné ; contredit O-U3w-9 §2). Option (a) (miroir ghost de longueur, conversions
  explicites) = continuer O-U3w-9.
- Prochaine action W3 : codeur Sonnet 5.5 NEUF (même schéma que W1/W2 : Haiku bloqué en preuve → Sonnet), packet =
  celui de e2bc4410 (voir son historique Paseo) + ces 4 checks + techniques W1/W2 (unités ghost séparées, lemmes,
  `tools/prove.sh common -- --clean` PROOF_CACHE=off) + Pre NUL du découpeur à établir par construction (B-OS-3).
- Remarque Haiku : aclida-utf_8_storage utilise Unbounded = exception autorisée (ADR-0045 §3), rien à faire.
- Agents en vol : 1 seul, Sonnet 1caf6a4f (corrections W2 r2).

## Mise à jour finale (session 2)
- Sonnet 1caf6a4f (archivé) : R1 et R2 CONFIRMED et corrigés : 5b44a68e (Pre `Line'First = 1 and then (for all Unit
  of Line => Unit /= Wide_Character'Val (0))` sur Program_End, Total_Units, Argument_Count, Split ; test NUL retiré),
  3980a937 (llr_8_parse.84 restreinte), e3afaef6 (carte). Rapport : 164 tests, prove common (--clean puis 2e passe,
  PROOF_CACHE=off ; NB `--clean` sort sans prouver) 0 non prouvé os_ingress, 8 baseline conversion ; prove-diff,
  validate-reqs, pre-review RC 0.
- AUCUN agent en vol. Prochaines actions session 3 (en parallèle, 2 agents max) :
  1. revue Terra r3 NEUVE aveugle de 42131b1b..e3afaef6 (règle apostrophes + Pre NUL + contrat Units/Starts/Lengths) ;
  2. W3 : Sonnet 5.5 neuf dans utf8-u3w-w3 : d'abord rebase sur e3afaef6 (fichiers non commités : les commiter en WIP
     ou les reprendre), puis groupes 1-5 (voir § Mise à jour ci-dessus).

## Session 3 (orchestrateur Opus 5.5 n°3, 2026-12-13)
- A-U3w-9 = A consignée (questions.md). Tâche tags common : worktree principal, après la revue W2 r3.
- Agents en vol (2) : Terra `30b20060-4cb8-4b86-bf13-79d2bd8fb649` revue W2 r3 aveugle 42131b1b..e3afaef6 (lecture
  seule, worktree principal) ; Sonnet `f28b4b12-8325-4f88-8399-584d48be1df8` W3 dans utf8-u3w-w3 (WIP commit des 2
  fichiers, rebase e3afaef6, 4 checks du stockage, puis étapes 2-5 O-U3w-9).
- Ensuite : si r3 SHIPS → codeur Haiku tags common (A-U3w-9) dans le worktree principal + ancres PROOF .71-.76 ;
  puis Terra neuf sur les tags. Compteurs de refus : W2 = 1, W3 = 0 (Sonnet par escalade de l'Haiku bloqué).
- W2 r3 Terra 30b20060 (archivé) = DO NOT SHIP : P1 Post de Split (splitting.ads:112) ne garantit que Is_Bounded mais
  porte `--@covers llr_8_parse.87` (contenu/ordre/apostrophes non contractualisés) ; P2 Post de Trim_Argument
  (bounds.ads:60-74) bornes seules vs commentaire. Aucun P0 ; grammaire, apostrophes, tests jugés conformes.
  Compteur de refus W2 = 2 → correction par Opus 5.5 NEUF (dernier niveau avant le parent).
- Arbitrage de remédiation (renforcer le Post vs restreindre .87 / déplacer l'ancre) : avis aveugle Astra high
  `8c557cae-8a32-4c1b-890f-d21d0e2c41e0` en vol. Agents en vol : Sonnet f28b4b12 (W3) + Astra 8c557cae.
- Opus d46a1729 (archivé) : O-U3w-10 appliquée, 345761c4..7c4d3825 (.87 test / .88 preuve, Post exact Trim_Argument,
  Test_Trimmed_Neighbours) ; 165 tests, prove common 8 non prouvés (baseline conversion), 0 os_ingress ; prove-diff,
  validate-reqs, pre-review RC 0 (vérifié : git log/status propre). Écart : Test_Bounds_Predicates garde `.87` (pre-review
  exige un tag ; .88 preuve seule) — à arbitrer après Terra r4 (piste : `none:` motivé, forme admise par A-U3w-9).
- Terra r4 `59cf6c40-6f99-4df2-8292-d593744f1b4a` en vol (aveugle, d191a551..7c4d3825, fait du tag inclus).
- W2 r4 Terra 59cf6c40 (archivé) = DO NOT SHIP : P1 texte .88 (llr_8_parse.yaml:1760) contient « exactly one entry per
  argument », non établi par le Post Is_Bounded (cardinalité imposée par la Pre) — origine : ma formulation
  d'O-U3w-10 §1 ; P1 tag `.87` de Test_Bounds_Predicates (tests.adb:341) → `--@covers none: <raison>` (Terra le propose
  à l'aveugle = consensus avec ma piste) ; P2 coût -gnata du Post exact de Trim_Argument ('Old de tableaux complets,
  bounds.ads:80), non bloquant → backlog.
- Échelle W2 épuisée (Haiku 2 → Sonnet 2 → Opus 1 refus) : RETOUR AU PARENT, W2 en pause. Proposition : correctif
  mécanique (texte .88 réduit au bornage + clause cardinalité dans .87 test ; tag none:), codeur neuf, Terra r5.
- W3 Sonnet f28b4b12 (archivé) : utf8-u3w-w3 HEAD 027af08a (rebasé e3afaef6, statut propre, vérifié) : étapes 0-4
  faites (4 checks levés via unité privée Aclida.OS_Ingress_Octets sur SPARK.Containers.Formal.Unbounded_Vectors ;
  Iterate_Environment + test Linux ; corps Windows 6 bindings, compilé ALIRE_HOST_OS=windows ; B-OS-2/B-OS-3) ;
  prove common 0 os_ingress (8 baseline), 165 tests. Étape 5 non faite. QUESTION : renforcer le Post PUBLIC de
  WTF_8.From_UTF_16 (longueur) pour la provenance du snapshot env (sinon 3 U+FFFD par surrogate isolée au lieu d'1).
  Écarts : Program_Error sur erreur Win32 inattendue (exception !), Is_Accepted_Name dans le corps Off non testé.
- Avis aveugle Astra high `3e024246-f1b4-42ac-9175-97738c10e9df` en vol sur F1 (provenance), F2 (canal d'échec),
  F3 (noms). Puis arbitrage O-U3w-11 ; question humaine seulement si API publique.
- Astra 3e024246 (archivé) → O-U3w-11 (F1 preuve privée, F3 unité SPARK) + Q-U3w-10 (F2, divergence) : af43cfbd.
- Sonnet `a9cd09b8-34b1-4fdd-ab1f-2f8292f414be` en vol dans utf8-u3w-w3 : F1 + F3 (Program_Error intouché).
- En attente parent : décision W2 (échelle épuisée) et Q-U3w-10.
- Sonnet a9cd09b8 (archivé) : F1 (repli : noyau privé WTF-8 à longueur exacte, snapshot Windows stocké en unités
  UTF-16, Lemma_Raw_Length) + F3 (aclida-os_ingress_names) : 0ab758c6..60887714, propre (vérifié) ; 168 tests ;
  prove common Linux et Windows 8 baseline ; validate-reqs 0 ; pre-review RC 2 : COMMITS (wip 6e26dc24 à reformuler
  avant merge) et MASKING (Off windows/aclida-os_ingress.adb:34 → PRE_REVIEW_ALLOW=MASKING, soumis à la revue).
- Terra W3 r1 `016a1907-8e97-4862-83f8-62cb64c33671` en vol (aveugle, e3afaef6..60887714).
- W3 r1 Terra 016a1907 (archivé) = DO NOT SHIP : P1 analyse des entrées d'env (ignorer `=…`, premier `=`, tranches)
  dans le corps Off windows/aclida-os_ingress.adb:219-232 au lieu d'une unité prouvée ; P2 B-OS-3 prémisses
  incomplètes (nom + valeur, double NUL). MASKING jugé légitime (B-OS-3) à l'aveugle → dérogation
  PRE_REVIEW_ALLOW=MASKING accordée pour cette seule frontière (consensus). Refus W3 = 1 (niveau Sonnet).
- Sonnet `4a615f52-9b84-4296-871e-f2ed07e9ba72` en vol : P1 + P2 + reformulation du commit wip 6e26dc24.
- Sonnet 4a615f52 (archivé) : P1/P2 CONFIRMED et corrigés (Aclida.OS_Ingress_Entries.Cut prouvée, B-OS-3 complétée) ;
  wip reformulé ; W3 HEAD 30a5b6c5, 24 commits Conventional signés, arbre propre (vérifié) ; 169 tests ; prove
  Linux/Windows 8 baseline ; prove-diff, validate-reqs, pre-review (MASKING) RC 0.
- Terra W3 r2 `593b1074-abe6-4c28-a4b7-6b1bd2b652c9` en vol (aveugle, e3afaef6..30a5b6c5).
- W3 r2 Terra 593b1074 (archivé) = SHIPS (30a5b6c5). P2 non bloquant : prémisse ABI (unité UTF-16LE 16 bits,
  Wide_String adressable/aligné, windows/aclida-os_ingress.adb:61) à ajouter à B-OS-3 avec le correctif Q-U3w-10.
  W3 reste ouvert : Program_Error (Q-U3w-10), puis fusion dans la branche principale.
- Tâche tags common (A-U3w-9) lancée dans le worktree principal (aucun autre écrivain).
- Haiku dd24511a (archivé) : A-U3w-9 e78410bf..7dfe84af (TEST_CRATES + 52 tags : 51 none:, 1 llr_9_val.29 ; .68/.69
  → none:) ; 165 tests, validate-reqs 0, pre-review 0 ; trace-check RC 2 : 6 E-TRACE-UNCOVERED .71-.76 (ancres
  PROOF, tâche suivante) + 1 E-TRACE-METHOD Test_Bounds_Predicates:342 (le parseur lit `.88` dans la ligne de
  commentaire qui suit le tag `.87` → réglé par le correctif W2 r4 : tag none: + commentaire). Points : tags
  préexistants `none: backlog llr_39_nfr_backlog.13` ; llr_9_val.18 écartée (jugement) → soumis à la revue.
- Terra tags `07069466-7973-4b28-ae9d-380722c0175d` en vol (aveugle).
- Tags r1 Terra 07069466 (archivé) = DO NOT SHIP (12 none: masquaient llr_9_val.18/.20/.27/.28/.29 ; raisons backlog
  et inexactes). Refus tags = 1 (Haiku). Haiku 0b539a19 (archivé) : tout CONFIRMED, 950d5d8f..fd0bee87 (+ hors liste
  conversion 85, 403-459, containers 63) ; 165 tests, trace-check = 7 erreurs connues seulement, validate-reqs 0,
  pre-review 0. Restes signalés : ingress_tests:230 nomme .69 dans un none:, ids backlog dans utf_8 case_mapping (4)
  et validation:171, Test_Long_Float_Precision (conversion:261) candidat .29.
- Terra tags r2 en vol (aveugle, 7e7eaeea..fd0bee87 + restes).
- Tags r2 Terra f9cc3b5a (archivé) = DO NOT SHIP (raison :230 nommant .69 ; 39 raisons avec ids backlog ;
  Test_Surrounding_Spaces mêlant .18 et un hors-clause). Refus tags = 2 → Sonnet. Sonnet 7932e8d1 (archivé) : tout
  CONFIRMED, 6fa29ed9..5155df4c (7 commits ; scission Test_Inner_Space_Rejected) ; 166 tests ; trace-check = 7 erreurs
  connues ; validate-reqs 0, pre-review 0. Fait outil : ada_tests.py NONE_RE jette le reste d'une ligne `none:` (les ids
  backlog étaient inertes) ; un tag LLR lit en revanche les lignes de commentaire contiguës (cas .88 de :342).

## HANDOFF (session 3 → session 4, 2026-12-13) — repartir d'ici
Session 3 = orchestrateur Opus 5.5 n°3. Lire d'abord § Règles permanentes, puis cette section, plan.md, questions.md
(O-U3w-10, O-U3w-11, Q-U3w-10, A-U3w-9).
### État
- Branche principale feat/utf8-u3w-windows-ingress (worktree utf8-u3w, wks_2b8471052c99fbe9) : HEAD = commit de ce
  handoff ; W2 corrections r3 345761c4..7c4d3825 ; tags common e78410bf..5155df4c. Rien poussé.
- Branche W3 feat/utf8-u3w-w3-windows-body (worktree utf8-u3w-w3, wks_f6795512bbbb0abb) : HEAD 30a5b6c5, base
  e3afaef6, Terra r2 SHIPS. Reste : correctif Q-U3w-10 (Program_Error) + P2 prémisse ABI UTF-16LE dans B-OS-3, revue,
  puis fusion dans la branche principale (merge local ; pas de push).
- AUCUN agent en vol.
### Compteurs de refus
- W2 : échelle épuisée (Haiku 2, Sonnet 2, Opus 1) → décision du parent demandée (proposition : codeur neuf, correctif
  mécanique r4 : texte .88 réduit au bornage + cardinalité dans .87 ; Test_Bounds_Predicates → `none:` sans id ; Terra r5).
- W3 : 1 (Sonnet). Tags common : 2 (prochain refus → Opus neuf).
### En attente du parent
1. Suite W2 : DÉCIDÉE (questions.md § Décision humaine sur W2) → Haiku neuf puis Terra r5 ; à lancer en premier. 2. Q-U3w-10 (A Result / B « absent » recommandée ; Astra → A, divergence).
### Prochaines actions (2 agents max)
1. Revue Terra NEUVE r3 des tags common, aveugle, 7e7eaeea..5155df4c -- Makefile libs/common/tests (hors
   splitting_tests et .71-.76).
2. Ancres PROOF llr_8_parse.71-.76 (Post réels, modèle aclida-os_ingress_decoding.ads:105, trace_chain.yaml:41-50) :
   codeur Sonnet dans le worktree principal APRÈS la revue tags (un écrivain) ; question seulement si API publique.
   Attention : W3 a déplacé les conversions WTF-8 dans un noyau privé (0ab758c6) → poser les ancres après la fusion de
   W3, ou sur les Post publics de Aclida.UTF_8.WTF_8 (inchangés).
3. Selon les réponses du parent : correctif W2 r4, correctif W3 Q-U3w-10, fusion W3, clôture W2/W3 (runner neuf :
   build, tests, prove --clean, prove-diff, validate-reqs, trace-check vert, pre-review), puis W3b.
### Leçons
- Ne pas affirmer dans un prompt de revue une règle d'outil non vérifiée (cas « parseur lit les ids des raisons none: »).
- La formulation d'une décision (O-U3w-10 « une entrée par argument ») a créé le P1 r4 : relire le texte d'exigence
  proposé contre le Post exact avant d'émettre.
- (parent, 2026-12-13) U5a MERGÉ et poussé : main = origin/main = 9525732d (dépôts nus tour et VPS compris),
  .proof-cache principal resynchronisé (re-seeder les worktrees U3w : cp -a). Rebase des DEUX branches U3w sur
  9525732d APRÈS W2 r5 et AVANT tout gate VPS/tour. U5a a touché libs/cli (types-*, arguments, tests, exemples,
  docgen), Makefile (pas TEST_CRATES), LLR llr_8/9/17/40, CHANGELOG : conflits possibles dans
  requirements/llr/llr_8_parse.yaml (U5a : tags de tests seulement, à vérifier), docs/requirements-migration-map.md
  (à régénérer), CHANGELOG. Rebase confié à un codeur (un écrivain par worktree), gate après rebase : build, tests,
  validate-reqs, migration-check, pre-review. La tour est libre (créneau toujours à demander au parent).

## Session 4 (orchestrateur Opus 5.5 n°4, 2026-12-14)
- A-U3w-10 consignée (34de3743) : Read_Environment → Result ; 6 sites cli ; question si API publique ou .pot.
- W2 : correctif r4 Haiku f11c7e55 (462105f2, b630f224, 673c7329 ; tests 166/0, validate-reqs, migration-check,
  pre-review rc 0) ; Terra r5 90f8bb24 **SHIPS** (0 finding ; .88 = Is_Bounded exact, départs base 0). W2 CLOS.
- Tags common : Terra r3 a411e7ab DO NOT SHIP (F1 P1 llr_9_val.20 sur fixed/Float ; F2 P1 « .68 » dans un none: ;
  F3 P2 Makefile doublon) → escalade Opus 72ad191c : 3030dc45, 4f5041c7, 960d729f (3 CONFIRMED ; tests 166/0,
  validate-reqs, pre-review rc 0 ; trace-check rc 2 = 6 E-TRACE-UNCOVERED llr_8_parse.71-.76 seulement, attendu :
  ancres PROOF à poser). Revue Terra r4 26d3fc73 en vol. Refus : 3 (prochain → parent).
- W3 : correctif A-U3w-10 + prémisse ABI B-OS-3 + vérif F1/F3, Sonnet 028ec635 en vol dans utf8-u3w-w3
  (wks_f6795512bbbb0abb). (Agent 5519be90 créé par erreur dans le workspace principal, archivé aussitôt.)
- Ordre ensuite : tags SHIPS → rebase principale sur 9525732d (codeur, gate build/tests/validate-reqs/
  migration-check/pre-review ; re-seed .proof-cache) → ancres .71-.76 → W3 rebase sur la principale + revue → fusion.
- Tags common : Terra r4 26d3fc73 DO NOT SHIP, 1 P1 : aclida_conversion_tests.adb:1265 cite llr_9_val.18 alors que
  le test n'exerce que To_Integer/To_Long_Integer/To_Long_Long_Integer non génériques (antécédent .18 = types
  contraints instanciés par Signed_/Modular_Conversion) ; correction proposée : `none:` motivé. Makefile et none:
  jugés conformes. 4e refus → échelle épuisée → retour au parent (proposition : correctif mécanique d'une ligne,
  puis revue Terra r5). Rebase de la principale suspendu jusqu'à la décision.
- W3 correctif A-U3w-10, Sonnet 028ec635 (archivé) : 1847321b, e8eb4a0c, 93ca74f8 ; common 169/169, cli 3142/3142,
  scénario windows compile, prove common 8 = baseline, validate-reqs 0 ; pre-review rc 1 = MASKING seul (Off du corps
  Windows, dérogation PRE_REVIEW_ALLOW=MASKING déjà accordée en session 3). F1 DONE (cf4a77c3, 87c59016), F3 DONE
  (97245b2e), tests 16cee30f. QUESTION : Env_Source public (Unset/Empty/Present/Oversized) sans canal d'échec ;
  provisoire : échec → Unset. Avis aveugle Astra high da13c83a en vol (règle : revue avant question) ; revue Terra W3
  r3 8b1aad91 en vol (env_reader exclu des findings).
- Q-U3w-11 posée (5e619bf3 ; A recommandée, consensus Astra da13c83a). W3 r3 Terra 8b1aad91 **SHIPS** à 93ca74f8,
  1 P2 : B-OS-3 doit dire System.Storage_Unit = 8 (Wide_Character/WCHAR = 2 unités de stockage ; Unit_At,
  windows/aclida-os_ingress.adb:72) → à joindre au correctif Q-U3w-11.
- AUCUN agent en vol. Bloqué sur le parent : (1) tags common (4 refus) ; (2) Q-U3w-11. Suite : correctif tags →
  Terra r5 → rebase principale sur 9525732d → correctif W3 Q-U3w-11 + P2 → revue → rebase W3 sur la principale →
  fusion → ancres .71-.76 → clôture.
- Tags common : décision humaine (90f1fec6) → Haiku 1335fda5 263e0a17 (none: ligne 1265 ; tests 166/0, validate-reqs,
  pre-review 0) → revue bornée Terra 8c0d22e8 **SHIPS**. Tags common CLOS.
- Suite : rebase de la principale sur 9525732d (codeur Haiku neuf), puis ancres .71-.76 (après fusion W3, ou sur Post
  publics de WTF_8), W3 attend Q-U3w-11.
- Rebase principale (Haiku 4fde1144) : c511602f → 32b8e0f1 sur 9525732d, 104 commits, 0 conflit ; backup
  backup/u3w-pre-rebase-c511602f ; e3afaef6 ≙ a87768a0 ; .proof-cache copié ; common 166/0, cli tests 3157/0,
  validate-reqs, migration-check, pre-review BASE=main rc 0 (MASKING PASS). Vérifié : merge-base = 9525732d, arbre propre.
- Ancres .71-.76 différées après la fusion de W3 : W3 déplace le corps de aclida-utf_8-wtf_8.adb (lemme .75) dans
  aclida-utf_8_wtf8_kernel ; le .ads public n'est pas touché par W3.
- W3 rebase sur 32b8e0f1 (rebase --onto, e3afaef6) : Haiku aa52b0f4 en vol (worktree utf8-u3w-w3).
- Processus local orphelin 3064159 (boucle `pgrep -f "gprbuild|alr build"` qui se trouve elle-même, ~8 h, sleep 5) :
  inoffensif, non tué (pas à moi) → signalé au parent.
- W3 rebasé (Haiku aa52b0f4) : 93ca74f8 → bdb502ba sur 32b8e0f1, 27 commits, 0 conflit ; backup
  backup/u3w-w3-pre-rebase-93ca74f8 ; common 171/0, cli 3162/0, scénario windows compile
  (`env ALIRE_HOST_OS=windows alr exec -- gprbuild -P aclida_common.gpr -c -j2`, w3-design.md:167), validate-reqs,
  migration-check, pre-review BASE=32b8e0f1 (MASKING dérogé, windows/aclida-os_ingress.adb:36 seul) rc 0.
- AUCUN agent en vol. Attente parent : Q-U3w-11. Puis : correctif W3 (Q-U3w-11 + P2 Storage_Unit=8) → revue Terra →
  fusion locale W3 dans la principale → ancres .71-.76 → clôture (liste VPS complète, créneau tour).
- Orphelin 3064159 tué par le parent (10 h 51). Leçon (parent) : jamais `pgrep -f` sur un motif présent dans sa
  propre commande ; attendre un PID ou un .rc. Action locale sur un processus lancé par le lot (tuer un orphelin) :
  agir sans question, puis noter. Tout packet codeur/runner porte cette interdiction.
- W3 correctif A-U3w-11, Sonnet 626fbf2a (archivé) : f19cbf8f..af02a258 (LLR llr_17_env.46-.50, Read_Raw à 2 issues,
  rejet des liaisons dont présence autonome, env-read-failed, 1 entrée .pot exacte (vérifié), 13 tests, B-OS-3
  Storage_Unit). cli 3174/0, common 171/0, windows compile, validate-reqs, migration-check, regen_pot --check,
  pre-review (MASKING windows seul) rc 0 ; prove --unit des 3 unités : 0 non prouvé. .ads modifiés tous `private
  package` (vérifié). Point de conception : couture d'injection Aclida.CLI.Env_Read_Seam, état dans un corps hors
  SPARK. Revue Terra r4 9890af9c en vol (W3 refus = 1).
- (parent, 2026-12-14) « merge = question » vise main/origin seulement ; intégrer une sous-branche (W3) dans
  feat/utf8-u3w-windows-ingress est interne au lot : sans question, dès SHIPS.
- W3 r4 Terra 9890af9c DO NOT SHIP (refus W3 = 2, niveau Sonnet → prochain codeur Opus neuf) : P1 couture
  Env_Read_Seam : spec SPARK avec Global => null / Input OS_State, mais corps sans aspect qui lit/écrit un état
  d'injection → contrats faux ou frontière non déclarée. Reste jugé conforme (consommateurs, priorité CLI, Unset,
  pas de fuite, .pot, LLR .46-.50, Storage_Unit).
- Avis orchestrateur AVANT l'avis Astra (pour comparaison honnête) : supprimer tout état d'injection en production ;
  logique de décision pure (Result → issue de liaison) testée avec un Result synthétique ; le chemin de production
  n'appelle que la seam OS. Repli : modéliser l'injection dans OS_State de common (Global honnêtes). Pas d'Off.
  Avis aveugle Astra high 3c8842f8 en vol.
- W3 correctif O-U3w-12, Opus b8e751b8 (archivé) : a43b44c8, fa8916eb, b4e3f7f0. Bibliothèque sans état
  d'injection (vérifié : grep 0) ; crate de test libs/cli/tests/env_read_failure (extends aclida_cli, corps substitué,
  generate_gpr=false) ; TEST_CRATES et COVERAGE_CRATES. gmake test rc 0 (cli 3161, env_read_failure 13, docgen 312,
  style 208, reflow 111, terminal 55, common 171) ; preuve unitaire seam/reader 0 non prouvé ; validate-reqs,
  migration-check, .pot inchangé, pre-review rc 0. À vérifier au VPS : check-coverage complet, trace-check.
  Ligne `decision` de llr_17_env.46 à 757 car. (convention du fichier). Revue Terra r5 687f5a31 en vol.
- Ancres (Sonnet 94b430e0) : eb0442fd, 3fa8bd27, bc1ac965 → .71 .73 .74 .75 couvertes ; .72/.76 → Q-U3w-13 (B) + O-U3w-13.
- Gate VPS closing @bc1ac965 (runner 06da0441) : 15/20 RC 0. prove-diff-common 0 (les 7 step-limit locaux = écart
  machine). Échecs : build-style-dev (aclida-os_ingress_bounds.adb:50 formel Limit non référencé, -gnatwf en erreur) ;
  prove-diff-style +2 step-limit aclida-utf_8_wtf8_predicate .adb/.ads ; coverage ratchet 0→n : env_text.adb 1,
  os_ingress.adb 1, os_ingress_value.ads 1, utf_16_walk.adb 1, utf_8-wtf_8.ads 7, utf_8_wtf8_model.ads 2,
  utf_8_wtf8_steps.ads 5 ; reqs = .72/.76 ; pre-review = MASKING (exemption à valider par l'humain, report.md).

## HANDOFF (session 4 → session 5, 2026-12-14) — repartir d'ici
Lire § Règles permanentes (dont la règle humaine 2026-12-14 « décider sans question si consensus Codex »), puis cette
section, plan.md, questions.md (A-U3w-10/11, O-U3w-12/13, Q-U3w-13), report.md.
### État
- Branche du lot feat/utf8-u3w-windows-ingress (worktree utf8-u3w, wks_2b8471052c99fbe9), HEAD = commit de ce handoff,
  base main = origin/main = 9525732d (rebase fait : 32b8e0f1 ; backup backup/u3w-pre-rebase-c511602f). W2 CLOS (r5
  SHIPS). Tags common CLOS. W3 FUSIONNÉ (e75205fc ; branche W3 bdb502ba..b4e3f7f0, r5 SHIPS ; backup
  backup/u3w-w3-pre-rebase-93ca74f8). Ancres .71 .73 .74 .75 posées (eb0442fd, 3fa8bd27, bc1ac965). Correctifs
  Sonnet d9c5a503 : fcb34b7d (.76 → test, implemented_by UTF_16_Walk.Text, cas surrogate basse), e67fc905
  (Limit : pragma Assert Within, build-style-dev OK), 8cf71aaf (style gpr : Proof_Switches de common recopiés pour
  aclida-utf_8_wtf8_predicate, --steps=100000). Rien poussé. AUCUN agent en vol.
- Gate VPS closing @bc1ac965 : 15/20 verts ; prove-diff-common VERT sur VPS (7 step-limit locaux = écart machine,
  ne pas traiter).
### Points ouverts (dans l'ordre)
1. .72 : Post complet sur Is_WTF_8 NON prouvé (4 formulations : step-limit ou overflow sur Offset±k ; fichier
   restauré). O-U3w-13 (coût faible) est démenti par les faits → revue aveugle (Astra conception) : lemme dans une
   unité privée (Aclida.UTF_8_WTF8_Predicate dépend de WTF_8 : cycle à éviter), Post identique au corps, ou retour à
   `test` ; puis décider (consensus) ou question (divergence ; « fait démenti après décision » ne s'applique qu'aux
   décisions humaines, O-U3w-13 est orchestrateur).
2. 8cf71aaf : --steps=100000 recopié de common dans libs/style/aclida_style.gpr pour l'unité predicate. Alignement
   de configuration ou hausse de budget ? Revue aveugle Terra puis décision ; si c'est une hausse → question humaine
   (règle 2026-12-08 : pas de modification de budget sans accord).
3. Couverture : 18 violations VPS (tableau dans le message parent de la session 4 ; source : XML
   ~/workspaces/aclida-feat-utf8-u3w-windows-ingress/reports/coverage/xml/ sur paseo-agents). Groupes : fonctions
   jamais exécutées (env_text.adb:54 Classify_Outcome sans appelant ; os_ingress_value.ads:112 ; wtf8_model.ads:176,
   182 ; wtf8_steps.ads:90, 95), gardes défensives (posix/os_ingress.adb:75 ; wtf8_steps.ads:58 → Pre/sous-type),
   cas négatifs (wtf8_steps.ads:39, 47), MC/DC (utf_8-wtf_8.ads:41-51 ×7 ; utf_16_walk.adb:125). Coverage agent
   neuf (Haiku) ; aucune exemption hors frontière Off.
4. Gate VPS closing complet sur le HEAD final (runner neuf), tout vert sauf pre-review MASKING (exemption à valider
   par l'humain, report.md) ; puis demander au parent un créneau tour (W4).
### Compteurs de refus
- W3 : 2 Sonnet, puis Opus r5 SHIPS (clos). Ancres/correctifs : pas encore revus → revue Terra aveugle du lot
  bc1ac965..HEAD avant le gate final.
### Leçons
- Ne pas commiter pendant un gate (HEAD testé) ni pendant qu'un codeur écrit dans le même worktree.
- Un avis orchestrateur posé avant l'avis Codex (dans le message au parent) rend la comparaison vérifiable.
- create_agent sans workspaceId = workspace de l'orchestrateur : toujours passer le workspaceId du worktree cible.

## Session 5 (orchestrateur Opus 5.5 n°5, 2026-12-14)
- A-U3w-12 (humain) : MASKING validée, corps Windows B-OS-3 seul → questions.md + report.md (362169c2).
- Avis orchestrateur POSÉS AVANT les revues aveugles :
  - .72 : retour à `verification: test` (même schéma que .76/Q-U3w-13 B), tests assertant chaque clause, O-U3w-13
    révoquée ; un Post identique au corps est une tautologie, l'unité-lemme a un coût démenti par 4 essais.
  - 8cf71aaf : alignement de configuration (switches identiques à ceux déjà en vigueur pour la même unité dans
    aclida_common.gpr ; même précédent que l'unité SPARKlib vendorée recopiée dans style), pas une hausse de budget.
- Coverage agent 2072bff1 : 38f42561..90798cde (Classify_Outcome supprimée ; invariant os_ingress_value ; tests
  posix =NAME=, Octets_Before, décisions Is_WTF_8). 3 groupes ouverts → avis orchestrateur POSÉ AVANT Terra :
  (1) wtf_8.ads:48,51 conjoints impliqués par la 1re clause → les retirer (sémantique inchangée, preuves à refaire) ;
  (2) wtf8_steps Width/Step_Width branches non-WTF-8 → précondition (Is_WTF_8 ou équivalent local), appelants prouvent ;
  (3) helpers utilisés seulement en Post/Assert → `with Ghost`.
- .72 : lemme prouvé (9d4aba14, codeur e74228f4). Couverture : 38f42561..90798cde (2072bff1) puis O-U3w-16 appliquée
  391fb683, a085a07b, 5a596516 (da79dbf7) ; coverage VPS @5a596516 rc 0, 0 violation dans les fichiers touchés.
- Revue Terra aveugle 71b94ad2 de bc1ac965..5a596516 : SHIPS, 0 finding. Refus ancres/correctifs : 0.
- Suivant : runner neuf, closing VPS sur le HEAD de ce commit ; pre-review hors MASKING rejouée localement avec
  PRE_REVIEW_ALLOW=MASKING (remote-gate ne transmet que BASE).
- Closing VPS @67af59b6 (runner a932c6cf, archivé) : 17/20 RC 0 (build ×4, test-cli, e2e, prove, prove-diff reflow/
  layout/terminal/cli/docgen, flow, coverage, reqs, pot, dco). ROUGES : prove-diff-common 32 nouveaux (40 vs 8 ;
  os_ingress_value invariant Count<=MAX_UNITS, wtf8_predicate.adb Offset<S'Length, wtf8_unique loop invariant…),
  prove-diff-style 25 nouveaux (mêmes familles, os_ingress_bounds Post Starts=Starts'Old) ; pre-review : MASKING
  (attendu, PASS local avec PRE_REVIEW_ALLOW) + FORMAT (5 fichiers non gnatformat). Logs VPS ~/remote-gate/<slug>/.
  Cause probable : preuves des codeurs par --unit seulement (dépendants non reprouvés). Refus gate n°1 sur le
  sous-lot couverture/ancres. → codeur réparation neuf.
- Réparation 998d4b23 (archivé) : rien commité. VPS @67af59b6 : groupes os_ingress_value.ads:61-103 (invariant,
  43355879/90798cde), predicate.adb:36-51 (391fb683), predicate.ads:108 (9d4aba14), unique.adb:207 (loop inv.).
  LOCAL (même toolchain 16.1.0, crate entière, --clean, cache écarté) : 9 = 8 baseline + 1 (unique.adb:207) ; les 32
  autres NON reproduits → divergence local/VPS à expliquer. Captures /tmp/u3w-logs/ ; cache local écarté dans
  /tmp/u3w-logs/cache-aside/ (.proof-cache régénéré).
- Diagnostic Terra 4e0fbff1 : ARTIFACT (VPS : prove.sh -- -k sans --clean, cache VC antérieur indexé par prouveurs,
  obj/gnatprove retenu ; sources/deps/toolchain identiques). Codeur e98ff93f : 916a89c0 (Lemma_Equal_Octets,
  unique.adb:207) + c12d907a (format 5 fichiers) ; local common 8 = baseline, pre-review (MASKING waived) rc 0.
- Runner tour 89dbb0ae : preuve sans cache common+style @c12d907a (en vol).
- Tour sans cache @c12d907a (89dbb0ae) : common 8/8, style 8/8 → VPS @67af59b6 = artefact confirmé.
- CLOSING VPS PROPRE @45dda259 (74f2e3d1) : 19/20 RC 0, pre-review rouge sur MASKING seul ; pre-review locale avec
  exemption RC 0 (tableau dans report.md). Suivant : demander au parent le créneau tour (W4).

## HANDOFF (session 5 → session 6, 2026-12-14) — repartir d'ici
Lire § Règles permanentes (dont les 3 règles parent session 5 : prove-diff common+style VPS crate entière, revue
lecture seule ≠ preuve, autorisation mv du cache/obj du worktree de SLUG), puis cette section, plan.md, questions.md
(A-U3w-12, O-U3w-14/15/16), report.md (gate de clôture @45dda259, backlog outillage).
### État
- Branche feat/utf8-u3w-windows-ingress (worktree utf8-u3w, wks_2b8471052c99fbe9), HEAD = commit de ce handoff ;
  base main 9525732d. Rien poussé, rien fusionné. AUCUN agent en vol, aucun heartbeat.
- Session 5 : MASKING validée (A-U3w-12, corps Windows seul) ; .72 prouvé par lemme (O-U3w-15, 9d4aba14) ; 8cf71aaf =
  alignement (O-U3w-14) ; couverture sans exemption (O-U3w-16 : 38f42561..5a596516) ; revue Terra 71b94ad2 SHIPS ;
  réparation preuve 916a89c0 + format c12d907a ; findings VPS @67af59b6 = artefact de cache (Terra 4e0fbff1, tour
  sans cache 89dbb0ae) ; CLOSING VPS PROPRE @45dda259 : 19/20 RC 0, pre-review rouge sur MASKING seul (exempté),
  pre-review locale avec PRE_REVIEW_ALLOW=MASKING RC 0.
- Backups preuve (mv, à ne pas supprimer sans accord) : VPS ~/remote-gate/u3w-proof-cache-backup/20261214-174259
  (2.6G) ; tour ~/remote-gate/u3w-proof-cache-backup/20261214-173000 (vide). Local : /tmp/u3w-logs/cache-aside/.
### ATTENTION — W3b NON FAIT (omis du handoff session 4)
- plan.md : W3b (NO_COLOR par la seam) est `todo`. Vérifié 2026-12-14 : libs/style/src/aclida-style.adb:18,109-115 et
  libs/aclida_terminal/src/aclida-terminal.adb:20,114-120 lisent encore Ada.Environment_Variables. Ordre du plan :
  W3 → W3b → W4. Décision à prendre par la session 6 en premier (avec le parent) : faire W3b avant W4 (recommandé :
  W4 vérifierait alors NO_COLOR via la seam sous Windows) ou W4 d'abord sur le code actuel puis W3b + nouvelle
  clôture. Tout W3b touche style/terminal → règle (1) : prove-diff style (et common si touché) sur le VPS.
### Créneau tour ACCORDÉ pour W4 (parent, 2026-12-14)
- Windows natif de la tour (pc-amd@pc-amd-wsl), procédure CI-W, contenu W4 de plan.md.
- AUCUNE modification persistante du Windows : ni PATH, ni registre, ni installation ; CURL_INSECURE non touché.
  Tout dans C:\aclida-ci\ ; nettoyer les dossiers de travail à la fin.
### Points ouverts
1. W3b (ci-dessus). 2. W4 (créneau accordé). 3. W5 CI (push = question humaine). 4. W6 clôture : nouvelle ligne
   closing (état de preuve propre, mv autorisé) sur le HEAD final + report « prêt à merger ».
### Compteurs de refus
- Ancres/couverture s5 : 1 gate rouge (preuve, artefact + unique.adb:207 réel, corrigé) ; Terra SHIPS r1. W3b : 0.
### Leçons s5
- Un codeur qui prouve par --unit ne voit pas les dépendants ; la clôture doit partir d'un état de preuve propre.
- Toujours passer un commit (pas la branche) à remote-gate quand un autre agent écrit dans le worktree.
- Runners Haiku : tendance à rendre la main avec un moniteur en fond ; heartbeat filet 45 min utile.

## Session 6 (orchestrateur Opus 5.5 n°6, 2026-12-14)
- Décision PARENT : W3b avant W4 (W4 vérifiera NO_COLOR par la seam sous Windows). Puis W4 (créneau tour accordé,
  tout dans C:\aclida-ci\, aucune modif PATH/registre/installation, CURL_INSECURE intouché, nettoyage final), W5 (push =
  question humaine), W6 (clôture depuis état de preuve propre, mv autorisé, rapport « prêt à merger » listant les O-U3w
  et les sauvegardes de cache à trancher).
- Fait : le site style (aclida-style.adb:107-116, Env_Or_Empty) lit COLORFGBG/TERM, pas NO_COLOR ; le site NO_COLOR
  est aclida-terminal.adb:111-120. W3b couvre les deux (A-U3w-4).
- W3b codeur Haiku 5.5 `7987554e-8721-43b5-bba1-3034f501744a` (gate local flock -j2 + remote-gate VPS sur hash :
  build-style-dev/release, prove, prove-diff common/style/aclida-terminal). Refus W3b : 0.
- W3b codeur 7987554e (archivé) : e1ec2e85 (style), ffb9811f (terminal). Local : builds dev/release 0, tests style
  208 / terminal 56 dev+release 0, validate-reqs 0, trace-check 0, pre-review MASKING 0 ; build windows style/terminal
  RC 1 (termicap win32.ads absent, hors diff) ; test ajouté en `--@covers none` (llr_17_env_backlog.7 hors chaîne).
  VPS : build-style-dev/release 0 ; prove ÉCHEC disque plein (`/` 77G 100 %) ; prove-diff non atteint.
- VPS disque : remote-gate sur un HASH crée un nouveau worktree de slug (~/workspaces/aclida-remote-gate-<hash>,
  2.7G pour ffb9811f) ; ~20 worktrees de hash accumulés (autres lots). Leçon : passer la BRANCHE quand aucun autre
  écrivain (slug existant aclida-feat-utf8-u3w-windows-ingress, obj réutilisés). Contrôleur arrêté, réservation
  restante sur slug ffb9811f4b0c. Suppression = accord parent (question posée).
- Revue Terra r1 aveugle W3b : `9e5424f1-8a84-429f-bc8d-6ba66ca53eb2`.
- Terra r1 9e5424f1 (archivé) : DO NOT SHIP. P1 llr_17_env_backlog.7 implémentée mais hors chaîne tracée (test en
  `--@covers none`) ; P2 test NO_COLOR ne prouve pas absent→ANSI, ne restaure pas NO_COLOR. Code jugé correct
  (seam, cache, sélection POSIX/Windows de style = common). Refus W3b : 1.
- O-U3w-17 (consensus orchestrateur + Terra 9e5424f1) : promouvoir llr_17_env_backlog.7 dans la chaîne tracée
  (meta.decision U3w W3b / A-U3w-4), citer l'ID dans code et test. → report.md à la clôture.
- Correctif r1 Haiku `b842697e-b558-4cb1-bb03-b1705c53d7ff` (local seul, pas de remote-gate : disque VPS plein,
  question au parent en attente).
- Correctif b842697e : 62417cce promeut hlr_6_cli_env_config.8 + llr_17_env.51. Faits : style ne lit PAS NO_COLOR
  (couleur via termicap) ; termicap traite NO_COLOR="" comme présent (Contains) en Auto → contraire à ADR-0019
  « non vide », préexistant, lib sœur (humain) → report.md backlog. Cas « absent → ANSI » inobservable sans TTY
  (Terminal limited private, cache termicap par processus).
- O-U3w-18 (à confirmer par la revue r2 aveugle) : PAS d'accesseur public Color_Enabled (API publique pour un P2) ;
  test réduit à vide=absent, non vide → sans ESC, restauration NO_COLOR ; « absent → couleur » renvoyé à W4.
- Correctif r1 b842697e (archivé) : 62417cce, 42066632, 6e6ea353, c145b932 ; gates locaux 0.
- Terra r2 d75c016d (archivé) : SHIPS ; P2 citation --@covers vide de sens sans TTY. O-U3w-18 (consensus Terra r2) :
  `--@covers none` + llr_17_env.51 vérifiée par `review` TEST-GAP (remplace la note O-U3w-18 provisoire ci-dessus).
- Correctif r2 fab557c5 (archivé) : 3b5a1e45, 47300363 (diff vérifié par l'orchestrateur, = recommandation Terra) ;
  tests terminal dev/release 56/56, validate-reqs, trace-check, pre-review MASKING : 0. Pas de signoff requis.
- RESTE W3b : gate preuve VPS (build-style-dev/release, prove, prove-diff common/style/aclida-terminal) sur la
  BRANCHE ; bloqué par disque VPS plein, question au parent (options a/b/c/d). W4 après.
- Disque VPS libéré par le parent (accord humain) : 20 worktrees de hash + backup u3w-proof-cache-backup SUPPRIMÉS
  (62 %, 30G libres). ~/workspaces/aclida-remote-gate-ffb9811f4b0c GARDÉ (retrait à demander par le parent).
  Leçon VALIDÉE parent : hôte partagé → remote-gate sur la BRANCHE, jamais le hash.
- Runner d33ea731 (archivé) : remote-gate VPS branche @18402eee : build-style-dev/release, prove (290 s, obj du slug
  réutilisés), prove-diff common 8/8, style 8/8, aclida-terminal 0/0 : tous RC 0, aucun nouveau ; .rc et tested HEAD
  vérifiés par l'orchestrateur sur l'hôte. W3b = oracle-passed. Heartbeat 2636549f supprimé.
- W4 découpé (planification orchestrateur) : W4a (Linux) harnais Aclida.Ingress_Probe + lanceur CreateProcessW +
  run-w4/clean-w4 sous C:\aclida-ci\u3w-w4\ + expected ; W4b (tour Windows, créneau accordé) exécution par runner ;
  W4c note de guide. W4a codeur Haiku `138be78a-45dd-42f0-aec8-4614176db324`.
- W4a 138be78a (archivé) : 3b1315ba..12884ee6 (sonde libs/common/tests/ingress_probe, tools/ci/windows_w4/ : lanceur,
  attendus, run-w4.bat, clean-w4.bat, compare_w4.ps1, siblings_w4.ps1). Local : common 177/177, sonde POSIX + compile
  windows, validate-reqs, trace-check 0 ; pre-review TREE seul (notes.md orchestrateur). Scripts .bat/.ps1 jamais
  exécutés ; colonne Aclida des attendus = prédiction. Cache Alire partagé C:\aclida-ci (infra CI-W) conservé.
- W4b : runner-correcteur Haiku sur la tour (édition limitée à tools/ci/windows_w4 + sonde, 3 corrections max).
- W4b runner 1e6c08d5 (archivé, heartbeat 81761d42 supprimé) @d0a1f00d, Windows natif : build common 0, build cli 0,
  sonde/lanceur 0, vecteurs (263 lignes) + no-color-set/empty + fname-absent/utf8 : cmp 0. build-common-tests RC 1
  (aclida_conversion_tests.adb:257/418 littéraux 64 bits en Long_Integer 32 bits Windows). Diag scratch (non commité) :
  170/177 ; KO = parse 3e9/DEAD_BEEF en Long_Integer, Set(name,"") invisible (3 tests env), octets invalides via
  Set, putenv("=…"). Natif : aclida_terminal 0 (termicap OK ; win32.ads manquant = artefact émulation Linux) ; style
  RC 1 : windows/aclida-os_ingress.adb:198 Finalize sans `overriding` (-gnatyO). Nettoyage C:\aclida-ci\u3w-w4 fait ;
  PATH/registre intacts (HKCU\Environment : seul CURL_INSECURE=1). Résultats : /tmp/u3w-w4-results/.
- Classification aveugle Terra `1e88f8b6-b0dd-46a0-982d-b2860ac0cedd` (produit vs test) avant décision O-U3w-19.
- Terra 1e88f8b6 (archivé) : F1/F2a/F2b/F2c/F2d = défauts de TEST, F4 = source (overriding) ; recommande -gnatyO
  dans aclida_common.gpr ; tests Windows en complément (launcher), llr_17_env.35 POSIX non affaiblie. (Son « F4 déjà
  corrigé à 294a0615 » est FAUX, vérifié : l.196/198 sans overriding.) → O-U3w-19 (consensus).
- W4c codeur Haiku `402e8154-ce9e-4332-a5a7-35e333b5cfde` : overriding (+ -gnatyO common si sans autre retouche),
  tests conversion indépendants de Long_Integer'Size, tests env in-process POSIX-only par scénario, couverture
  Windows par nouveaux modes du lanceur. Puis W4b-bis sur la tour.
- W4c 402e8154 (archivé) : 47afc1a6..7853080e (overriding + -gnatyO common, conversion indépendante de
  Long_Integer'Size, tests env in-process POSIX-only par Source_Dirs, mode env-block). Local vert.
- W4b-bis d5fba2de (archivé, heartbeat 97413f38 supprimé) @7853080e Windows natif : 23 étapes run-w4 RC 0 (summary
  vérifié par l'orchestrateur), suite common 172/172, env-block PASS (F09F9880, EDA080, présent-vide, témoin, entrée
  cachée ignorée) ; build natif style 0, aclida_terminal 0. Nettoyage fait ; résultats /tmp/u3w-w4bis-results/.
- Terra W4 r1 8d7e2dc3 (archivé) : DO NOT SHIP. P1 run-w4.bat:53-66 `alr settings --global`/`toolchain --select`
  écrivent C:\aclida-ci\alr-settings (hors u3w-w4). P2 sonde cite llr_8_parse.87/.88 et llr_17_env.51 sans
  assertion exacte. Refus W4 : 1.
- Parent : settings.toml partagé lu = config CI-W exacte, effet net nul, rien à rétablir ; `indexes` (re)téléchargé
  le 2026-12-14 21:56 dans la config partagée → report.md, écart constaté sans conséquence. Correctif validé :
  config Alire privée passée par -s.
- W4d 1350585e (archivé, heartbeat 245ed0fe supprimé) : 8c8170f6 (citations sonde), 1fb945d6 (config Alire privée
  -s). Local 0. Tour @1fb945d6 : summary 24/24 RC 0 et common 172/172 vérifiés par l'orchestrateur ;
  settings.toml sha256 + mtimes alr-settings/indexes INCHANGÉS ; mtime de C:\aclida-ci changé (entrée temporaire
  probable, dont le nettoyage) ; nettoyage fait ; résultats /tmp/u3w-w4d-results/.
- Revue Terra W4 r2 aveugle : `108aa6ec-4fa7-43ee-901f-a2b84d3cf910`.
- Terra W4 r2 108aa6ec (archivé) : DO NOT SHIP. P1 CONFIRMÉ launch_w4.c bloc d'env enfant non trié (contrat Win32
  CreateProcessW) + doublons possibles. P1 `-gnata` dans aclida_common.gpr RÉFUTÉ : préexistant, hors diff ; ADR-0046
  vise les projets dont le binaire embarque common/src (mon brief l'avait mal paraphrasé) ; contre-vérif en r3.
  Refus W4 : 2 → ESCALADE Sonnet 5.5.
- W4e Sonnet 9b65989b (archivé, heartbeat 0ae4c441 supprimé) : 6b451df3 (alignement -gnatQ), 3e7ba946 (bloc trié
  CompareStringOrdinal insensible casse, noms gérés retirés, borne 4096). Local validate-reqs/trace-check/pre-review
  0. Tour @3e7ba946 : summary 24/24 RC 0 et common 172/172 vérifiés par l'orchestrateur ; alr-settings inchangé
  (sha256 + mtimes) ; nettoyage fait ; /tmp/u3w-w4e-results/.
- Terra W4 r3 b21ef2a2 (archivé) : DO NOT SHIP. P1 CONFIRMÉ : aclida-ingress_probe.adb:95-105 `Run` porte
  `--@covers llr_8_parse.77`…`.86` sans assertion Ada (README:35-39 : `--@covers` dans les routines de TEST) ; ces LLR
  sont déjà citées par libs/common/tests/src/aclida-os_ingress_splitting_tests.adb. P2 launch_w4.c:274-284 (+
  PATH_FNAME) wcscpy/wcscat sans borne ; P2 launch_w4.c:73-87 decode_line lit hors ligne sur évasion/UTF-8 tronqués.
  Positif : bloc env conforme, scripts confinés, -gnata de common confirmé permis par ADR-0046 (réfutation r2 validée).
  Refus W4 : 3 (1 depuis l'escalade Sonnet).

## HANDOFF (session 6 → session 7, 2026-12-14) — repartir d'ici
Lire § Règles permanentes, puis cette section, plan.md, questions.md, report.md.
### État
- Branche feat/utf8-u3w-windows-ingress, HEAD = commit de ce handoff ; rien poussé ni fusionné. AUCUN agent en vol,
  AUCUN heartbeat.
- W3b = oracle-passed (e1ec2e85..47300363 ; Terra r2 SHIPS ; VPS @18402eee prove-diff common 8/8, style 8/8,
  terminal 0/0). O-U3w-17/18/19 dans report.md.
- W4 = in-progress. Harnais W4 (sonde libs/common/tests/ingress_probe, tools/ci/windows_w4) vert sur la tour
  @3e7ba946 (24/24, common 172/172, alr-settings intact). Reste le correctif r3.
### Prochaine action (décidée : consensus orchestrateur + Terra r3 = O-U3w-20, à écrire dans report.md)
1. Codeur Sonnet 5.5 NEUF (échelle : Sonnet a 1 refus ; encore 1 → Opus 5.5) : (a) retirer les 10 `--@covers
   llr_8_parse.77..86` de `Run` de la sonde (harnais, pas une routine de test ; trace-check doit rester vert grâce aux
   splitting_tests — sinon STOP) ; (b) borner toutes les copies de chemins de launch_w4.c (refus propre si trop long) ;
   (c) decode_line : vérifier la longueur restante avant toute lecture (évasion \uXXXX, séquences UTF-8), rejeter les
   troncatures. Local : validate-reqs, trace-check, pre-review MASKING. Puis passe tour (même procédure que W4e :
   relevé sha256/mtimes alr-settings avant/après, git archive → C:\aclida-ci\u3w-w4\src, run-w4.bat sous flock,
   cmd.exe par /mnt/c/Windows/System32/cmd.exe avec `set W4_ALR=C:\aclida-ci\alire\bin\alr.exe` dans la même
   commande, rapatriement /tmp/u3w-w4f-results, clean-w4.bat depuis copie hors arbre). Heartbeat filet 45 min.
2. Revue Terra r4 neuve, aveugle, plage 316df21d..<HEAD> hors workflow. SHIPS → W4 oracle-passed.
3. W4 note de guide (plan.md ligne W4 : « note de guide ») : PAS ENCORE FAITE — sous-lot docs à déléguer (Diátaxis,
   Mermaid seulement) ; puis W5 (CI windows.yml ; push = question humaine ; ajouter build natif style au job Windows
   pour attraper -gnatyO), W6 (clôture tour+VPS depuis état de preuve propre, mv autorisé ; remote-gate sur la BRANCHE).
### Pour report.md (W6)
- Écart constaté sans conséquence : `C:\aclida-ci\alr-settings\indexes` (re)téléchargé le 2026-12-14 21:56 par
  run-w4 (config partagée = config CI-W, lue par le parent, effet net nul) ; mtime de C:\aclida-ci modifié (temp).
- Backlog : termicap traite NO_COLOR="" comme présent (Contains) en Auto, contraire à ADR-0019 « non vide »
  (lib sœur, humain). docgen SOURCE_DATE_EPOCH hors seam (A-U3w-4). llr_17_env.51 TEST-GAP (pas de TTY).
- ~/workspaces/aclida-remote-gate-ffb9811f4b0c sur le VPS : retrait à demander par le parent.
### Leçons s6
- Hôte partagé : remote-gate sur la BRANCHE (validé parent). Ne pas paraphraser une ADR dans un brief de revue :
  citer son titre exact (r2 a produit un faux P1 sur -gnata). Scripts d'une machine partagée : toute commande
  `--global` d'un outil = écriture hors bac à sable → config privée (-s).

## Session 7 (orchestrateur Opus 5.5 n°7, 2026-12-14)
- O-U3w-20 écrite dans report.md (consensus orchestrateur + Terra r3 b21ef2a2). Correctif r3 : codeur Sonnet 5.5 neuf (refus W4 : 3 ; prochain refus → Opus 5.5).
- W4f codeur Sonnet 5.5 `372e8dbd-c599-4ecf-aa57-c035c9345640` (local + passe tour, résultats /tmp/u3w-w4f-results/) ; heartbeat filet 9e6e7bf7 (45 min).
- W4f 372e8dbd : 4f8e091e (citations sonde retirées), 76c6dc64 (join3 borné, decode_line rejette les troncatures). Local validate-reqs/trace-check 0. Tour @76c6dc64 : summary 24/24 RC 0 vérifié par l orchestrateur (/tmp/u3w-w4f-results/results/summary.txt), common 172/172, alr-settings inchangé (sha256 + mtimes). Nettoyage fait.
- Terra r4 5470a628 (archivé) : SHIPS. P2 launch_w4.c:93/109 decode_line accepte UTF-8 surlong / surrogates encodés / U+0000 (C0 80 → NUL tronque la ligne CreateProcessW) ; vecteurs versionnés non concernés → backlog report.md. W4 code oracle-passed ; reste la note de guide (sous-lot W4g, Sonnet directement : lot docs).
- W4g Sonnet 5f266dde (archivé) : c6968445 docs/guide/reference/windows-arguments-environment.md (reference). Terra d7a4b952 (archivé) SHIPS ; P2 défaut GNAT_CODE_PAGE non sourcé corrigé inline 72e01abd. W4 = oracle-passed. Suite : W5.
- W5 Haiku c463af44 (archivé) : 2ae6c498 (ci.yml alr-version x36 + commentaire), f6dc1f53 (O-CIW-8 attente bornée 120 s + TerminateProcess), ad444edf (étapes W4 dans windows.yml), a8f6680d (CACHE_HIT miss), 3d47b4ab. actionlint 0, act -l 0, validate-reqs 0, pre-review MASKING 0. Question codeur : ReadFile bloquant si l enfant garde le pipe ouvert. Position orchestrateur AVANT revue aveugle : pas de code Ada en plus ; `timeout-minutes` par étape harnais dans windows.yml. Revue Terra r1 aveugle a3b39854 (inclut la classification du fait).
- Terra W5 r1 a3b39854 (archivé) : DO NOT SHIP. P1 harness_launch.adb:227/262 ReadFile synchrone non borné (budget démarre après la lecture ; commentaire l.19-20 faux). P2 l.265 TerminateProcess non attendu. Reste conforme (étapes, quoting, RC, miss, ci.yml, permissions). Refus W5 : 1. O-U3w-21 (report.md) : borne dès CreateProcessW, lecture comprise. Correctif : Haiku neuf + passe tour du harnais.
- W5a Haiku 3f11e9ea (archivé) : 47982865 (échéance unique dès CreateProcessW, PeekNamedPipe, TerminateProcess + attente 5 s). Local gprbuild -c, actionlint, validate-reqs, pre-review MASKING : 0. Tour : normal 9/9 RC 0, échéance (budget 0, copie non livrée) 9 KO RC 1 — summary et run.log vérifiés par l orchestrateur (/tmp/u3w-w5a-results). alr-settings inchangé. Revue Terra W5 r2 aveugle f24a8064.
- Terra W5 r2 f24a8064 (archivé) : SHIPS ; P3 diagnostic terminaison → backlog report.md. W5 local oracle-passed. Fait : windows.yml push = main et ci/windows-* seulement → Q-U3w-14 (push ci/windows-u3w recommandé) via parent. Suite : W6 en parallèle de la réponse.
- W6 runner 117d1fbd (archivé) : tour closing @2ab5323b tout 0 sauf pre-review 2 (MASKING seul) ; VPS ci-local-fast 0 ; pre-review local MASKING 0 ; .rc + tested HEAD vérifiés par l orchestrateur ; worktree de slug tour neuf, pas de cache. report.md § Prêt à merger écrit. Reste : Q-U3w-14 (push CI Windows). Leçon : mon contrôle tour a utilisé pgrep -f sur un motif de sa propre commande (lecture seule) — ne pas refaire.
- A-U3w-14 écrite (c3b8687f). Push 1/3 : `git push origin HEAD:ci/windows-u3w` @c3b8687f (diff avec le gate W6 2ab5323b : workflow/*.md seulement). Runner suivi CI Haiku 889dfc9b (lecture seule) ; heartbeat 5efe87ea.
- Run CI 1 Windows 49498514018 : ÉCHEC test-common 174/178 (4 tests env POSIX : .adb:120/187/204/219). Cause probable : windows.yml ne définit pas ALIRE_HOST_OS (run-w4.bat:33 le fait) ; les .gpr de common et tests choisissent src/windows par cet external (défaut linux) → risque produit : corps POSIX pour un utilisateur Windows. Diagnostic Haiku 0a085cbe (tour, sans édition). Correctif = après diagnostic ; si le correctif touche le build produit → parent.
- Diag 0a085cbe (archivé) : Alire 2.1.1 n exporte PAS ALIRE_HOST_OS ; sans la variable, Windows compile src/posix (178 tests, 4 KO, = CI) ; avec gpr-set-externals case(os) dans common + tests alire.toml : src/windows 172/172 ; propagation aux consommateurs non confirmée (pas de -X sur la ligne gprbuild). DÉFAUT PRODUIT (build) : un utilisateur Windows obtient le corps POSIX. Position orchestrateur AVANT avis aveugle : gpr-set-externals case(os) dans libs/common/alire.toml (Alire les pose en variables d environnement pour toute la solution, donc consommateurs compris) + vérif consommateur (libs/cli) sur la tour. Avis aveugle Astra high d3f83e9b. Correctif hors CI → parent.
- Parent (2026-12-15) : correctif de config de build (alire.toml/.gpr de libs/common, sans API ni baseline) = décision orchestrateur si consensus Astra ; condition : vérif tour d un vrai consommateur (libs/cli, alr build, Windows natif, src/windows compilé, preuve objets/sources). Push 2 couvert. Variable à poser par l utilisateur ou divergence → question humaine. -gnatW8 non transitif → backlog report.md hors lot.
- Runner CI 889dfc9b (archivé) : run 1 Windows 49498514018 failure (test-common 174/178 ; probe et 6 comparaisons non exécutées) ; CI 49498513956 success (sous-ensemble push : reqs, Text_IO gates, build, gmake test, flow ; e2e/pot/format/trace/coverage skipped). Vérifié par l orchestrateur (gh run view). Heartbeat 5efe87ea supprimé.
- Astra d3f83e9b (archivé) : gpr-set-externals case(os) dans common ET style (style compile common/src pour cli ; Alire 2.1.1 Environment.Loading parcourt toute la solution, env de gprbuild). Consensus → O-U3w-22 (report.md). Codeur W5b Haiku neuf.
- W5b Haiku dc2a01a6 (archivé) : 54d9e99c (common), 0a6a728f (style), be911722 (run-w4 sans ALIRE_HOST_OS), 2cefacd7 (common/tests). Linux builds common/tests/style/cli 0, src/posix ; validate-reqs, actionlint, act -l, pre-review MASKING 0. Tour (variable non définie) : printenv ALIRE_HOST_OS=windows dans common/style/cli/tests ; build verbeux cli compile src\windows\aclida-os_ingress.adb (1), src\posix 0 ; common 172/172 ; run-w4 24/24 RC 0 — vérifié par l orchestrateur (/tmp/u3w-w5b-results). alr-settings inchangé. Revue Terra aveugle W5b suivante.
- Terra W5b 302bfb8b (archivé) : SHIPS ; P3 commentaire périmé aclida_common.gpr:8 corrigé inline 3eff5ffa. actionlint 0, act -l 0.
- Push 2/3 @bd5807d5 (avance rapide depuis c3b8687f ; pre-review MASKING 0, actionlint 0, act -l 0). Runner suivi CI 2 Haiku a4364f01.
- Run CI 2 Windows 49506747698 @bd5807d5 : SUCCESS (toutes étapes ; common 172/172 ; 6 comparaisons PASS : 263, 9, 9, 11, 11, 13 lignes) — vérifié par l orchestrateur (gh run view + log). CI 49506747636 en cours.
- CI 49506747636 @bd5807d5 SUCCESS (vérifié). Runner a4364f01 archivé, heartbeat 6dc88eed supprimé. report.md § Prêt à merger et plan.md à jour. Lot prêt à merger ; reste humain : merge, required check, suppression origin/ci/windows-u3w, worktree VPS ffb9811f4b0c, sauvegardes de cache.
