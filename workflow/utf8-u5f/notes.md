# utf8-u5f — notes de passation

Lot U5f (ADR-0045 ; `workflow/utf8-string-type/migration-plan.md` ligne U5f ; décision humaine A-U5e-1 = A,
`workflow/utf8-u5e/questions.md`) : retirer tout import/usage d'anystrings des suites de test, pour qu'U7 retire
anystrings des manifestes.

Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5f`, branche `feat/utf8-u5f-tests`, base main = origin/main =
`c95effdc`. Orchestrateur : Opus 5.5 (cette session). Parent : agent `2ccd117a-0b0c-4bbe-9d4a-63a877b453f6`
(serverId `srv_tKppX7rQUaTw`). `.proof-cache` copié. Lot U6 (exemples + docgen) en parallèle, autre worktree.

## Périmètre (humain, ne se rouvre pas)
- Possédé : arbres de tests de toutes les bibliothèques (`libs/*/tests/**`) SAUF `libs/docgen/tests` (U6).
- INTERDIT : `libs/*/src`, `libs/cli/examples`, `libs/docgen`, `docs/` guide (U6). Test exigeant un changement de
  `libs/*/src` (seam, API) → STOP, question au parent.
- Manifestes `alire.toml` des crates de test : anystrings NON retiré (U7) sauf accord parent.
- Texte fixe en `String`/`UTF_8_String` ; fixtures variables : `Aclida.Containers` / `Stored_String` via seams
  existantes ; JAMAIS `Ada.Strings.Unbounded` (même en test) ; assertions sur octets bruts conservées ; écrivain
  Text_IO et adaptateur d'environnement remplacés à comportement égal ; enveloppes restantes →
  `Aclida_UTF8_Test_Text.To_String_Type` (supprimées par KI-051 K6).
- GATE DU LOT : 0 référence anystrings dans les tests (grep scripté) + `gmake test` vert + aucune régression
  couverture/preuve. Clôture : preset `closing` + `ci-local-fast` au VPS. U6 mergé avant moi → rebase avant clôture.

## Règles permanentes
Règles 1-50 de `workflow/utf8-u5e/notes.md` § Règles permanentes, U5e → U5f, s'appliquent. Rappels du brief U5f :
- avis Codex aveugle (Astra `codex/gpt-6.2-astra` high ; relecteur Terra profil Reviewer, repli Astra si revue
  incomplète) AVANT toute décision non purement de planification, ma position écrite ici avant ;
- seuls P0/P1 = refus ; codeur Haiku 5.5 neuf par tâche (Serena), Sonnet si difficile ; escalade 2 refus → Sonnet →
  2 refus → Opus → parent ; ≤ 2 sous-agents vivants ; je ne code jamais ; git push INTERDIT aux codeurs ;
  un seul écrivain dans le worktree ;
- builds locaux `flock /tmp/aclida-heavy.lock` -j2 (U6 partage la machine) ; `gmake test` via ctx_shell
  timeout_ms 3600000 au premier plan, RC daté ; preuve seulement au VPS (remote-gate DETACH=1 sur la BRANCHE) ;
- tout type/sous-programme public nouveau → question avant commit ; hôtes partagés : aucune suppression sans
  accord humain ; disque VPS > 85 % → prévenir ;
- messages au parent : send_agent_prompt notifyOnFinish=false ; agent muet → .rc, git log, ps, relance ;
- HANDOFF dans ce fichier vers ~800k de contexte.

- (parent 2026-12-30) Relecteur = `codex/gpt-6.1-terra`, mode `auto-review`, thinking `medium` (le profil Reviewer
  `codex/gpt-5.6-terra` est indisponible avec le compte ChatGPT) ; revue commit par commit si le diff est gros ;
  repli `codex/gpt-6.2-astra` high si la revue revient incomplète.

- (orchestrateur, mesuré U5f-1) Builds locaux : `ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2"` sous flock (le Makefile
  fixe gprbuild `-j0` ; OOM gnat1 sinon, machine partagée avec U6). `check-client` peut encore OOM : relancer seul.
- (parent 2026-12-30) Gates distants (preuve, couverture, closing) : préférer la tour
  `REMOTE_ARGS="pc-amd@pc-amd-wsl <branche> <étapes>"` (même flux DETACH=1 / remote-gate-wait) ; U6 l'utilise aussi ;
  un job lourd par machine ; collision → l'un prend le VPS, prévenir le parent.

## Décisions
- O-U5f-P1 (planification) : cascade des helpers (70 suites) → U5f-1 migre les helpers + adaptateurs anystrings
  TEMPORAIRES aux seuls points d'appel des dépendantes ; un commit par helper, vert ; familles U5f-2…8 retirent les
  adaptateurs. (Fait : backend standard `String_Type` = sous-type d'Unbounded_String, incompatible.)
- Correction inventaire : `Aclida.Containers.String_Vectors` est BORNÉ (discriminant Capacity) ; plan.md corrigé.

## Position Q-U5f-1 (stockage de texte variable dans les tests, écrite AVANT l'avis Astra)
Le codeur U5f-1 a utilisé `Ada.Containers.Indefinite_Vectors (Positive, UTF_8_String)` comme « holder » (Clear +
Append, First_Element) dans 2 fichiers, et 14 fonctions publiques d'espion dans `aclida_occurrence_test_support`.
Ma position : stdlib non bornée, déjà utilisée par libs/cli/src, acceptable en test (l'interdit vise
Ada.Strings.Unbounded et les bornes physiques). Pour une valeur unique, `Ada.Containers.Indefinite_Holders`
(intention exacte) plutôt qu'un vecteur détourné ; pour des listes, `Indefinite_Vectors`. Une seule unité de test
partagée (instanciations + Save/Load) au lieu de copies par fichier. Espions : fonctions de lecture acceptables
(helper de test, pas libs/*/src). Pas de question humaine (code de test, aucune API de libs/*/src).

## Avis Astra 7da418f2 (Q-U5f-1, aveugle, lu APRÈS ma position) — archivé
Cellule unique → `Ada.Containers.Indefinite_Holders (UTF_8_String)` (Replace_Element / Element ; déjà utilisé,
aclida-cli-command-serialization.ads:927) ; liste → `Ada.Containers.Indefinite_Vectors (Positive, UTF_8_String)`
(déjà utilisé, root_command.adb:4684), instance partagée seulement si des suites échangent des vecteurs ;
String_Vectors (borné), Stored_String_Vectors, Native_Vectors réservés aux tests des API qui les demandent.
Instantanés « Before » : constante locale `Before : constant UTF_8_String := …` (supprime Save/Saved). Accesseurs
publics d'espions : OK ; valeur initiale `""` (To_Holder ("")) dès l'élaboration et après Reset_Spies.

## O-U5f-1 (consensus, décidé sans l'humain ; au rapport)
Accord avec l'avis (seul écart : je proposais une unité partagée ; retenu : instanciation locale, partagée seulement
si des vecteurs sont échangés entre suites). Règle pour U5f-1 fix et U5f-2…8 : cellule → Indefinite_Holders ;
liste → Indefinite_Vectors ; instantané → constante locale ; jamais Unbounded, jamais de conteneur borné nouveau.

## Journal
- 2026-12-30 : session ouverte, lectures faites, fichiers d'état créés, inventaire délégué (lecture seule).
- 2026-12-30 : U5f-1 (Haiku d7c51a8f, archivé) : 2cad8dd1, d8bb2a8f, 413121ea, cb723b87, 7d2c9ae9, a781aca5,
  57d3c947 ; binaire cli 3 471 / 0 échec par commit ; gmake test 4 355 / 0 échec (check-client OOM puis vert seul) ;
  script : 694 lignes / 87 fichiers (827 / 108 à la base). Revue Terra r1 + avis Astra Q-U5f-1 lancés.

## Agents en vol
- 7da418f2 (Astra high, lecture seule) : avis aveugle Q-U5f-1.
- 5cf81610 (Terra 6.1, archivé) : revue U5f-1 r1 = DO NOT SHIP, P1 unique : check_no_anystrings.sh:38 retire tout
  après le premier `--` même dans un littéral (`Put_Line ("--"); String_Types.Foo;` non signalé). Couverture
  incomplète des substitutions déclarée → repli Astra. Refus U5f-1 : 1.
- 8eae7a45 (Astra, archivé) : revue complémentaire SHIPS, 339/339 hunks des suites dépendantes, 0 finding.
- 7c68fe5d (Haiku, archivé) : fix r1 → e7a66ed5 (script : littéraux, --self-test 7 cas), 2aabca09 (O-U5f-1 :
  Indefinite_Holders, constantes Before). Vérifié par moi : self-test RC 0, arbre 700 findings (+6 révélés par le
  correctif), status propre hors notes/plan. gmake test : 4 355 / 0 échec au journal, RC non capturé (job
  auto-détaché) → couvert par le gate de clôture (runner neuf).
- 0fc1a1a8 (Terra 6.1, archivé) : revue U5f-1 r2 = DO NOT SHIP. P1 : check_no_anystrings.sh:113 parcours via
  `git ls-files --others --exclude-standard` → fichiers ignorés sautés. P2 : noms cités/échappés par git → sautés.
  Arbitrage : P2 fondé ; P1 en partie (fichiers ignorés = surtout sorties de build, binder files `with String_Types`
  → faux positifs) → parcours système de fichiers NUL, extensions sources, exclusion explicite et listée de
  obj/bin/lib/alire/.alire/config, témoins self-test. Refus U5f-1 : 2 → escalade Sonnet 5.5 neuf (règle 3).
- 8f4ec94e (Haiku, archivé) : U5f-2 → 03c53d52 (lexer_tests, parser_tests ; 3 autres unités déjà à 0). Vérifié :
  script famille RC 0, arbre 671 (−29), status propre. gmake test RC 0 daté, 4 355 / 0. Écart : longueur en points
  de code remplacée par `'Length` sur entrée ASCII (aclida_cli_parsing_parser_tests ~l. 1305).
- O-U5f-2 (application du précédent U5e report § 8 : `Code_Point_Length` privé → `Wide_Wide_Strings.Decode'Length`,
  stdlib, déjà employé, ex. help_demo_scenarios.adb:302) : la longueur en points de code d'un test se mesure par
  `Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (X)'Length`, jamais `'Length` octets. Vérifié par la revue.
  (parent) Écart à la règle 1 accepté (une expression de test, précédent écrit) : à lister au rapport comme ÉCART.
  Vérifié : pas de compteur public dans libs/common (seul `Code_Point_Length`, aclida-utf_8-vendored_sparklib-
  unicode-utf_8.ads:264, sous `private package Aclida.UTF_8.Vendored_SPARKlib`) → Decode'Length.
- 81d7a535 (Sonnet, archivé ; escalade U5f-1) : fa7ec9df (script : find -print0, exclusions obj/obj-negative/bin/
  bin-negative/lib/alire/.alire/config listées sur stderr, arg absent RC 2, self-test 20 cas, shellcheck 0,
  CHECK_NO_ANYSTRINGS_ROOT pour l'auto-test), e725aebc (O-U5f-2). Vérifié : self-test 0, arbre 667 (−4 :
  libs/cli/examples/help_demo/tests/help_demo.md attrapé à tort par l'ancien filtre), status propre. gmake test :
  4 355 / 0 au journal, RC non capturé (détaché) → gate de clôture.
- d4256407 (Terra r3, archivé) : SHIPS (U5f-1 script + U5f-2 + O-U5f-2), couverture A 17/30 → repli Astra. P2 :
  check_no_anystrings.sh:48 `grep -qI` saute un fichier source contenant un NUL (RC 0 possible) → à corriger.
- 05e109f3 (Astra, archivé) : U5f-2 SHIPS, 32/32 hunks. P3 : commentaires lexer_tests.adb:559 et :1320 décrivent
  encore un décodage. FAIT : l'ancien `String_Types.Length` (backend standard) comptait des OCTETS ; O-U5f-2
  (Decode'Length) n'est égal que sur l'ASCII du test → vérifier l'unité de la borne de `Bounded_Token` dans
  libs/cli/src et aligner la mesure (octets → 'Length ; points de code → Decode'Length) + commentaire.
- U5f-1 : SHIPS au r3 (2 refus, escalade Sonnet). U5f-2 : SHIPS.
- 2a0efeb6 (Haiku, archivé) : U5f-3 → 34b54eaf (9 suites : arity, command_options, delimited_boundary,
  delimiter_dispatch, option_arity, option_delimiter, optional_value, static_default_value, value_providers).
  Vérifié : /tmp/u5f3-test.rc = `RC=0 2026-12-30T23:01:55Z`, 4 355 / 0 ; arbre 596 ; status propre. Écarts annoncés :
  `Decoded` (option_delimiter) devenu identité et un `with Pre` retiré (gnatformat) ; `Length (X) = 0` →
  `X.Element = ""` ; To_Latin_1 supprimé ; 5 cycles de fix de compilation (> plafond 3). À la revue.
- 0e57eff8 (Terra r1 U5f-3, archivé) : revue INCOMPLÈTE (troncature ; 3/9 fichiers complets), 0 finding → pas un
  refus ; repli Astra 67ff3e52 (archivé) : SHIPS 123/123 hunks des 6 autres fichiers. `Decoded` : contrôle conservé
  (prédicat Is_Well_Formed du sous-type UTF_8_String, -gnata). P3 : branche morte multi-backend
  aclida_option_delimiter_tests.adb:464 (`Character'Pos (Character'Last) >= 16#100#` + pragmas Warnings) → garder
  `Assert (Canonical = '?', …)` seul. U5f-3 : SHIPS.
- f73842d0 (Haiku, archivé) : 6a47086a (script : NUL détecté par cmp, analysé + signalé ; self-test 21 cas),
  2f56eabc (P3 commentaires lexer), a103a6cd (borne = points de code : aclida-cli-parsing.ads:82-85,
  aclida-cli-diagnostic_token_cuts.ads:141-143 → Decode'Length gardé, commentaire précisé). Vérifié : .rc
  `RC=0 2026-12-30T23:14:39Z`, 4 355 / 0, arbre 596, status propre. Écart : commentaires édités par Edit natif, pas
  Serena (accepté : commentaires seulement). Petit delta (3 fichiers, +18/−8) → Terra.

- 63a8f2dd (Terra, archivé) : fix groupé SHIPS (self-test 21 cas, arbre 596 ; témoin NUL indépendant non exécuté :
  mktemp bloqué par lean-ctx). P3 : lexer_tests.adb:559 attribue la validation à Tokenize_Args ; c'est le test qui
  valide Cafe_UTF_8 avant l'appel.
- 4f75da9f (Haiku, archivé) : U5f-4 → 97aaf807 (6 suites : constrained_enum_alias, constrained_enum_description,
  conversion_golden, type_info, types_constrained_enumerations, types_constrained_strings), 7cb0da36 (P3 branche
  morte option_delimiter). Vérifié : .rc `RC=0 2026-12-30T23:48:54Z`, 4 355 / 0 ; arbre 528 ; status propre.
  Écarts à la revue : `To_Wide_Wide_String (To_String_Type X)` encodé → `Aclida.UTF_8.Substitution.To_Well_Formed`;
  2 gardes `if Octets = Bad then` retirées (avertissement « toujours vrai ») ; 3 fixtures mal formées restent
  String ; identité `Img` (type_info) gardée ; commentaire wide_string résiduel golden ~l. 407 ; 5 cycles de fix.
- 67f1d490 (Astra, archivé) : U5f-4 SHIPS, 92/92 hunks. To_Well_Formed = ancien Decode_Replacing (préfixe maximal,
  U+FFFD) ; gardes `Octets = Bad` toujours vraies, assertions désormais inconditionnelles. P2 golden :84/:178
  (Enc.Encode ≠ From_Wide_Wide_String hors fixtures : U+FFFE/U+FFFF, substituts, > U+10FFFF) → commenter le
  domaine des helpers. P3 type_info:79 `Img` identité → retirer. P3 golden:416 (Largest_Code = 255 : test U+2192 /
  U+1F600 vide sur standard, comme avant) → BACKLOG rapport (ajouter des assertions sort du « comportement
  inchangé »). U5f-4 : SHIPS.
- dbab299e (Haiku, archivé) : U5f-5 → a83d257c (5 suites env, dont env_read_failure), 649e72e8 (i18n + adaptateur).
  Vérifié : .rc `RC=0 2026-12-31T00:33:37Z`, 4 355 / 0 ; arbre 330 ; status propre. Adaptateur : ancien
  standard_environment.adb:14-25 (existe → Replace_Ill_Formed ; absent → "" ; exception → "") → Env_Value local =
  Exists ? To_Well_Formed (Value) : "". Écart : `To_Latin_1` (translittération ≤ U+FF, sinon `?`) réduit à
  l'identité ; règle orchestrateur (planification, cohérente avec U5f-3/4) : identité acceptée SEULEMENT si toutes
  les entrées sont ASCII (alors retirer le helper) ; sinon reproduire → à vérifier par la revue.
- c5553c60 (Astra, archivé) : U5f-5 DO NOT SHIP, 169/169 hunks. P1 aclida_i18n_tests.adb:74/:906 : To_Latin_1
  identité change l'oracle sur 6 entrées non ASCII de Locale_Table (`fr_FR@é`, `é_FR.UTF-8`, `Ä`, `POSİX`, `POSKX`,
  `POSİX.UTF-8` ; ex. POSKX → ancien `POS?X`) → reproduire la projection (ailleurs : env et i18n_failure, entrées
  ASCII → identité retirée). P1 :449/:462 : Env_Value propage les exceptions (ancien Get_Env → "" et Env_Exists →
  False sur exception) → repli "" et retrait des Exists extérieurs. P2 :762 : longueur du vecteur vs
  Max_Translation_Params avant les boucles. P3 i18n_failure:1025 : branche Dotted_I'Length = 1 jamais prise → garder
  le else. Refus U5f-5 : 1.
- 6d31b353 (Haiku, archivé) : U5f-6 → 45e9a9e2, 6bd47735, 3a993221, 7341f6b3 (20 suites ; nouveau
  aclida_utf8_test_text.adb : `To_Latin_1` translittération fidèle, partagée). Vérifié : .rc
  `RC=0 2026-12-31T01:13:16Z`, 4 355 / 0 ; arbre 186 ; status propre ; Assert 3 430 / Test_ 1 078 identiques.
  Écarts à la revue : Simple_To_Lower → Aclida.UTF_8.Case_Mapping.Simple_Lower (équivalence non prouvée) ; holders
  sans valeur initiale (Out_Text/Err_Text, Shown, Text : Element avant affectation lève, l'ancien rendait "") ;
  commits intermédiaires non compilés isolément ; relecture partielle hunk par hunk ; root_command_tests utilise
  Aclida.Containers.String_Vectors (borné, préexistant, hors anystrings).
- 46140dc0 (Astra, archivé) : U5f-6 partie A DO NOT SHIP, 123/123. P1 execution_tests.adb:695/699/716/806 : oracle
  appelle le même Simple_Lower que la production (metadata_table.adb:24) → attendus en dur. P1
  aclida_utf8_test_text.adb:13 : To_Latin_1 (Wide_Wide_Strings.Decode) absorbe le BOM `EF BB BF` (anystrings :
  `"?a"`, nouveau `"a"`) et rejette `FF` isolé (prédicat) → paramètre String, décodage depuis le premier octet,
  U+FEFF gardé, sous-parties mal formées remplacées avant projection (sources anystrings pin c5ca8f6 :
  standard_string_operations.adb:155, anystrings_utf_8_replace.adb:161). P2 command_serialization:275
  Comp_Has_Item translittère → comparer les octets. P3 holders sans initiale (command_serialization:2061,
  exit_code:747/:768) → constantes locales. Simple_Lower ≡ ancien sur les entrées (préserve les largeurs).
- 563cd8c3 (Astra, archivé) : U5f-6 partie B DO NOT SHIP, 142/142. P1 = même BOM : handler_captured_arg_access:281/
  :285, prerequisites:1273 → comparer directement aux littéraux ASCII. P3 captured_run:4073 commentaire →
  `Spy_Reset (Fail_Msgid => Probe_Msgid)`. Pas de masquage de nom. Refus U5f-6 : 1 (A+B comptés ensemble).
- 47c006e1 (Haiku, archivé) : U5f-5 fix r1 → 42bc0e89 (To_Latin_1 → renames du helper partagé ; Env_Value avec
  repli "" sur exception, Exists extérieurs retirés ; Assert longueur = Max_Translation_Params = 8,
  aclida-cli-i18n.ads:135), 8383f414 (branche Dotted_I morte retirée : ses 3 checks n'étaient jamais exécutés,
  conforme à la proposition Astra → pas de question). 4/4 CONFIRMÉS. Vérifié : .rc `RC=0 2026-12-31T01:29:25Z`,
  4 355 / 0 ; status propre. Delta +18/−17 → Terra.
- 597b3ee8 (Terra, archivé) : U5f-5 r2 SHIPS, 5/5 hunks (helper supposé conforme). U5f-5 : SHIPS (1 refus).
- edcf6777 (Haiku, archivé) : U5f-6 fix r1 → 12dc8d37 (helper To_Latin_1 : param String, To_Well_Formed puis
  projection octet par code point ≤ FF sinon `?`, BOM conservé), db4f0cd8 (comparaisons directes handler /
  prerequisites), 598cb12c (attendus de pli en dur), 7b3030dd (Comp_Has_Item octets ; constantes de rendu),
  e096b5c6 (commentaire captured_run). 6/6 CONFIRMÉS. Vérifié : .rc `RC=0 2026-12-31T01:46:53Z`, 4 355 / 0 ;
  status propre ; delta 8 fichiers +93/−74 → Terra.
- FAIT IMPORTANT (codeur edcf6777) : la SOURCE PINNÉE d'anystrings (tools/ci/siblings.txt:32, c5ca8f6) est
  `/home/heziode/.paseo/worktrees/2sulhz1d/anystring` (c5ca8f6 vérifié) ; `/home/heziode/workspaces/anystring-ki046`
  (7413335, ancêtre) a un autre algorithme de remplacement (résync. un octet). Les revues U5f-3…U5f-6 ont cité
  ki046 → les équivalences de substitution (U5f-4 To_Well_Formed, U5f-5 Env_Value/Replace_Ill_Formed, helper
  To_Latin_1) sont re-vérifiées contre le pin par la revue du fix U5f-6. Tous les packets suivants citent le pin.
- 930bc4d9 (Astra, archivé) : U5f-6 r2 DO NOT SHIP, 23/23 hunks. P1 aclida_utf8_test_text.adb:16 : helper accepte
  tout String mais appelle To_Well_Formed (Pre S'Length <= Natural'Last / 3, aclida-utf_8-substitution.ads:55) →
  Assertion_Error au-delà (le pin projetait) → parcours direct de l'entrée dans le helper (oracle indépendant du
  décodeur de production). Projections au pin vérifiées identiques sur BOM, FF/80 isolés, tronqués, surrogates,
  > U+10FFFF, U+00FF. Re-vérification au pin : (i) golden To_Well_Formed DIFFÉRENT sur U+FFFE/U+FFFF (ancien
  Encode lève Encoding_Error) → P2 golden:177 : documenter/garder le rejet ; (ii) Env_Value ÉQUIVALENT sous la
  borne Natural'Last / 3 (au-delà rend "") → limite connue d'un adaptateur de test, notée au rapport, pas un
  finding ; (iii) Is_Well_Formed ≡ From_UTF_8_Standard ÉQUIVALENT. P3 execution_tests:700 commentaire
  String_Types. Refus U5f-6 : 2 → escalade Sonnet 5.5 neuf (règle 3).
- 17bb5842 (Haiku, archivé) : U5f-7 → 7d2550c7 (completion, shell_backend, suggestions, unicode_completion).
  Vérifié : .rc `RC=0 2026-12-31T02:19:49Z`, 4 355 / 0 ; arbre 140 ; status propre ; Assert/Test_ identiques.
  Question du codeur (octets bruts en `Indefinite_Holders (String)` plutôt qu'UTF_8_String) → réponse
  orchestrateur (application de la règle existante « fixture mal formée reste String ») : OUI, String.
  Écarts à la revue : `Utf8` retiré dans suggestions (contrôle par prédicat au lieu de To_Well_Formed) ;
  completion To_Latin_1 identité → renames du helper ; commentaire unicode_completion:11 « String_Type ».
- facea29e (Astra, archivé) : U5f-7 DO NOT SHIP, 64/64. P1 completion_tests.adb:174 `Has_Item` projette la valeur
  produite en Latin-1 puis compare à l'attendu brut → `Assert (not Has_Item (..., "-é"))` (:4490) passe même si
  `-é` est reproposé → comparer `Value_Of (...) = Value` directement ; helper réservé aux anciens appels de
  projection. P3 shell_backend:1524 `Doc` instantané en holder → constante dans un declare au point de capture.
  Utf8 (suggestions) OK : toutes les fixtures valides. Refus U5f-7 : 1.
- ad82eb1b (Sonnet, archivé) : U5f-6 fix r2 → 6e1004ad (helper To_Latin_1 en parcours direct, sous-parties
  maximales comme `Next` anystrings_utf_8_replace.adb:31-123 au pin ; nouvelle unité aclida_utf8_test_text_tests,
  5 routines, `--@covers none`), edaac2bc (domaine golden :84/:177 ; commentaires golden Test_Unicode_Delimiters,
  lexer :559 et :1315, execution :700 ; `Img` retiré, 36 appels). 6/6 CONFIRMÉS. Vérifié : .rc
  `RC=0 2026-12-31T02:33:56Z` ; 4 360 tests (cli 3 476 = +5), 0 échec ; status propre ; delta 9 fichiers
  +293/−99 → Astra (algorithme). Les P2/P3 en attente ci-dessous sont TRAITÉS par edaac2bc (sauf golden:416 :
  backlog).
- a550c38e (Astra, archivé) : U5f-6 r3 SHIPS, 20/20 ; helper = projection du pin sur 13 entrées ; AoRTE OK.
  P2 golden:86/:176 : commentaire FAUX (au pin, From_Wide_Wide_String encode U+FFFE/U+FFFF en EF BF BE/EF BF BF,
  standard_string_operations.adb:220/:236 ; pas d'Encoding_Error — l'avis 930bc4d9 se trompait) → retirer les
  mentions Encoding_Error / décodage-réencodage. P3 execution:701 « case folding » → « lowercase mapping ».
  U5f-6 : SHIPS (2 refus, escalade Sonnet).
- b225386e (Haiku, archivé) : U5f-7 fix r1 → 14945214 (Has_Item octet par octet ; 19 appels To_Latin_1 retirés :
  l'identité locale existait déjà sur main c95effdc, bdb18d9e, donc aucune projection réelle à garder),
  9270aa17 (Doc constante). Vérifié : .rc `RC=0 2026-12-31T02:48:58Z`, 4 360 / 0 ; status propre ; delta +65/−68.
- 5c3c18ac (Terra, archivé) : U5f-7 r2 SHIPS, 18/18. U5f-7 : SHIPS (1 refus).
- Parent informé (jalon) : docgen/tests a Ada.Strings.Unbounded (~12 fichiers, U6) ; défaut sans réponse : gate
  0 anystrings partout, 0 Unbounded partout sauf libs/docgen/tests (exclusion listée au rapport).
- c96faa33 (Haiku, archivé) : U5f-8a → 122e0256 (help + seam), 4a3684e7 (diagnostics, constraint, error_styles),
  4b251fcf (petites suites + probe_help_surface), 51958426 (2 commentaires P2/P3). Vérifié : .rc
  `RC=0 2026-12-31T03:27:31Z`, 4 360 / 0 ; probe check_help_surface.sh RC 0 ; arbre 51 ; status propre ;
  Assert/Test_ identiques. Écarts à la revue : gardes A89 `Has_Non_Latin1` (constraint_diagnostics) et 4 gardes
  `Survives_Round_Trip` (unicode_error) retirées → cas jamais exécutés sur standard désormais exécutés et verts
  (assertions exécutées AUGMENTÉES, aucune affaiblie) ; Make_Unicode_Error construit le message depuis les octets.
  Restent sous libs/cli/tests : error_styles et help_configuration construisent un `Termicap.Terminal_Identity`
  (champs Unbounded_String de la lib sœur termicap, pin a5401a2) avec Null_Unbounded_String → Q-U5f-2.

## Position Q-U5f-2 (Unbounded imposé par un type de la lib sœur termicap, écrite AVANT l'avis Astra)
Faits : `Termicap.Terminal_Identity` a des composants `Ada.Strings.Unbounded.Unbounded_String` sans défaut ; deux
tests le construisent par agrégat avec `Null_Unbounded_String`. Options : (a) `Detect_Terminal_Identity` sur un
environnement vide (rend la même valeur ; mais l'attendu dépend alors de la logique de détection de termicap,
et il faut un constructeur d'environnement vide) ; (b) constante `Unknown_Identity` dans termicap (lib sœur :
humain) ; (c) exception nommée dans le script : `Ada.Strings.Unbounded` permis SEULEMENT pour remplir un type
étranger qui l'impose, ces 2 fichiers, listés au rapport (U7/termicap).
Ma position : (c). L'interdit vise le STOCKAGE de texte d'Aclida ; ici l'Unbounded est imposé par l'API d'une
dépendance et aucun texte n'est stocké (valeurs nulles). (a) fait dépendre un fixture d'une logique de production
étrangère ; (b) touche une lib sœur (humain) pour un gain nul. Mais le brief dit « JAMAIS Unbounded, même en test »
→ exception = question au parent même si Astra est d'accord.

## Avis Astra 3613144e (Q-U5f-2, aveugle, lu APRÈS ma position) — archivé
Option nouvelle : garder l'agrégat avec `Program_Name => <>, Program_Version => <>, Term_Value => <>` (RM 4.3.1 :
`<>` = initialisation par défaut ; RM A.4.5 : Unbounded_String vide) et retirer `with Ada.Strings.Unbounded` ;
même identité, champs nommés. Detect_Terminal_Identity (EMPTY_ENVIRONMENT) possible mais fait dépendre le fixture
des règles de détection. Pas de constante côté termicap (pin a5401a2, termicap-terminal_id.ads:93).

## O-U5f-3 (consensus, sans l'humain ; au rapport)
J'adopte l'option `<>` d'Astra (meilleure que ma (c) : aucune dérogation au contrôle, aucune lib sœur touchée, la
règle « jamais Unbounded en test » est respectée à la lettre). Pas de question au parent (aucune exception).

- cde5010f (Astra, archivé) : U5f-8a SHIPS, 91/91. FAIT : les cas A89 n'étaient PAS sautés (au pin,
  Has_Non_Latin1 voyait CJK / accent combinant) → aucune exécution ajoutée ; gardes unicode_error toujours vraies.
  P3 : diagnostics_rendering:47/:51 (tranches gardent leur borne basse → copie String (1 .. n)) ;
  constraint_diagnostics:2580/:2636 (commentaires « gardes par backend ») ; help_surface_negative_v1_renderer:9
  (commentaire String_Type) ; golden:84 (fragment « It matches the former »).
- e08e87ca (Haiku, archivé) : U5f-8b → a764ffae (`<>` Terminal_Identity cli), 122944d1 (common : Indefinite_Vectors
  (Positive, String)), 5291dcc1 (style test_support `<>`), b1356174 (terminal test_support `<>`), a2537e15 (script :
  Unbounded ignoré sous libs/docgen/tests, stderr explicite, self-test 23 cas). Vérifié : .rc
  `RC=0 2026-12-31T03:55:29Z`, 4 360 / 0 ; status propre. RESTE : 5 lignes dans
  libs/style/tests/src/aclida_style_hyperlink_tests.adb (préexistantes sur main, l. 14, 120-130) : agrégat
  `Termicap.XTVERSION.XTVERSION_Result` avec `To_Unbounded_String ("xterm"/"400"/"NotAKnownTerminal"/"1")` —
  valeurs NON vides, `<>` impossible → Q-U5f-3.

## Position Q-U5f-3 (XTVERSION_Result, écrite AVANT l'avis Astra)
Options : (a) construire via `Termicap.XTVERSION.Parse_XTVERSION_Response` depuis des octets DCS (pas d'Unbounded ;
le fixture dépend du parseur de termicap, autre chemin) ; (b) exception explicite du contrôle pour ce seul fichier,
au rapport (U7/termicap) ; (c) constructeur sans Unbounded dans termicap (lib sœur, humain).
Ma position : (b). L'interdit du brief vise le stockage de texte choisi par Aclida ; ici l'Unbounded est le type
imposé d'une valeur publique d'une lib sœur, préexistant sur main, et le gate humain du lot (A-U5e-1) porte sur
anystrings. (a) remplace une valeur fixée par un résultat de parseur étranger (oracle moins direct). Exception à
« jamais Unbounded » → question au parent dans tous les cas.

## Avis Astra 4a31e254 (Q-U5f-3, aveugle, lu APRÈS ma position) — archivé
(a) parseur public pur `Termicap.XTVERSION.Parse_XTVERSION_Response` (termicap-xtversion.ads:199, format :166)
sur `ESC P > | xterm(400) ESC \` et `… NotAKnownTerminal(1) …`, auxiliaire local qui asserte `Status = Success`
(Parse_Error garde aussi le support passif, hyperlinks.adb:203) ; aucun accord humain nécessaire. DIVERGENCE avec
ma (b) → question au parent envoyée (Q-U5f-3, questions.md) ; défaut sans réponse : (a).
- 1f4742f7 (Terra, archivé) : U5f-8b DO NOT SHIP, 19/19. P1 check_no_anystrings.sh:67 : motif
  `*/libs/docgen/tests/*` exempte aussi `libs/docgen/tests/../../cli/...` et un arbre homonyme extérieur →
  normaliser le chemin et comparer au chemin absolu de libs/docgen/tests sous la racine (frontière de répertoire),
  témoins `..` / absolu / homonyme. Reste du diff conforme (12 `<>` = Null_Unbounded_String ; common identique).
  Refus U5f-8b : 1.
- 906d5aa2 (Haiku, archivé) : 894664d2 (script : exclusion docgen ancrée au chemin absolu normalisé, self-test
  27 cas), 9fbb59a2 (XTVERSION via Parse_XTVERSION_Response, auxiliaire Parse_XTV_Frame + Assert Status =
  Success ; Unbounded retiré), 002b4590 (4 P3). Vérifié : .rc `RC=0 2026-12-31T04:18:36Z`, 4 360 / 0 ;
  check_help_surface RC 0 ; SCRIPT SANS ARGUMENT : 0 finding (OBJECTIF DU LOT ATTEINT) ; status propre ; delta
  +92/−25. Question du codeur (valeurs xterm/400 non assertées faute de `=` Unbounded) → réponse orchestrateur :
  contrôle Status seul accepté (conforme à l'avis Astra 4a31e254 ; les assertions de comportement existantes —
  OSC 8 actif pour xterm, absent pour l'inconnu — vérifient l'effet des valeurs).
- 69c58fb6 (Terra, archivé) : U5f-8b r2 SHIPS, 11/11 (XTVERSION au pin : Success + valeurs attendues). P2
  check_no_anystrings.sh:61 lien symbolique de fichier → corrigé par ab2e4230 (Haiku, archivé) : b20215ce
  (resolve_abs, chaîne ≤ 40, échec → contrôlé ; self-test 29 cas) ; diff relu par moi, self-test RC 0.
  U5f-8 : SHIPS (8b : 1 refus).
- 934efaf4 (Haiku, archivé) : U5f-9 → 54c1c14c (lignes U5f et U7 de migration-plan.md).
- main = origin/main = c95effdc (U6 non mergé) : pas de rebase. Clôture : runner neuf, `closing` à la tour
  pc-amd-wsl + `ci-local-fast` au VPS, sur la branche (HEAD = commit docs qui suit b20215ce).
- 34ca0b6d (runner, archivé) : clôture @ d40bfef9. Tour `closing` run e152dd48… : 25/26 RC 0 (build*, test-cli,
  test, check-client, probes, e2e, prove, prove-diff ×7, flow, reqs, pot, dco, pre-review) ; `coverage` RC 2 :
  ratchet « aclida_docgen-errors.adb: non-exempted violations grew 20 -> 21 ». VPS `ci-local-fast` run 03799522…
  state=ok RC 0 (3 880 s). Script U5f : self-test 0, arbre 0 finding. Disques tour 14 %, VPS 51 %.
  FAIT : `git diff c95effdc..HEAD -- libs/docgen tools Makefile` VIDE → régression a priori environnementale
  (tour vs hôte de la baseline) ou non déterministe. Diagnostic : runner 2affea99 (coverage au VPS + lecture des
  XML gnatcov tour/VPS). Aucune baseline touchée (humain).
- 2affea99 (runner, archivé) : gate VPS NON lancé (arbre sale au départ, ma note : écart de ma part, corrigé).
  Diagnostic lecture seule : source de aclida_docgen-errors.adb identique partout (md5 69bb3513) ; worktrees tour
  d'autres lots (chore-tooling-gates, u3w, u4, u5b) → 20 violations, u5f → 21 ; l'unique écart : L112 décision
  `E.Length > Max_Message or else …` « outcome TRUE never exercised » et L113 `return "";` non exécuté. CAUSE :
  commits de MAIN b77c6e5d et 76f29159 (clôture U5e, 2026-12-30, tests docgen : Message_Image appelé seulement en
  échec) ; baseline 51707a35 (2026-12-07) antérieure. → régression PRÉEXISTANTE SUR MAIN, pas de U5f ; correctif
  = un test dans libs/docgen/tests (périmètre U6, interdit à U5f) ou baseline (humain) → Q-U5f-4 au parent.
- (parent 2026-12-31) U6 mergé et poussé : main = origin/main = bares = 9c3d355b. Rebase fait par moi (git seul) :
  71 commits rejoués sans conflit, patches identiques (range-diff), branche locale de sauvegarde
  `backup/u5f-pre-rebase` (= 3df6f967, à supprimer après merge). Script : 0 finding ; libs/docgen/tests a encore
  Ada.Strings.Unbounded dans 13 fichiers → exclusion docgen conservée. Clôture complète relancée sur le HEAD
  rebasé (closing tour + ci-local-fast VPS) ; Q-U5f-4 re-mesurée par ce run (U6 a pu changer les tests docgen).
- P2/P3 en attente (packet de nettoyage) : lexer_tests.adb:559 (attribution) ; golden ~l. 407 (commentaire
  wide_string) ; golden :84/:178 (domaine) ; type_info `Img` ; + verdict revue U5f-5 sur To_Latin_1.

## Changement de profil de relecteur (parent 2026-12-31 ; repli, PAS une escalade de codeur)
Trois revues Terra tronquées sur gros diffs → pour le reste d'U5f, revues de sous-lot directement sur
`codex/gpt-6.2-astra` thinking high, packet découpé PAR FICHIER dès le départ ; Terra 6.1 seulement pour les petits
deltas (< ~300 lignes).

## Prochaine action
Avis Astra Q-U5f-1 + revue Terra U5f-1 → fix éventuel (Haiku neuf) → U5f-2.
- Clôture r2 (runner 116359d4, archivé) @ 1f469479 : tour closing run 48f0f5ec… state=ok 26/26 RC 0 (coverage RC 0 ;
  .rc et head= des .meta vérifiés par moi par ssh lecture seule) ; VPS ci-local-fast run 9bd94094… state=ok.
  Script U5f self-test 29 / 0 finding. A-U5f-3 et A-U5f-4 écrites (questions.md). → « prêt à merger » au parent.

## Agents en vol (fin de lot)
Aucun.

## Prochaine action
Attendre la décision de merge du parent ; après merge : supprimer la branche locale backup/u5f-pre-rebase et
resynchroniser .proof-cache (parent).
