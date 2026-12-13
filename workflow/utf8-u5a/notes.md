# utf8-u5a — notes (passation)

Lot U5a du chantier utf8-string-type : génériques typés `libs/cli/src/aclida-cli-types-*` (chaînes contraintes,
énumérations, entiers, modulaires, flottants, virgule fixe, booléens, formes booléennes) de String_Type (anystrings)
vers UTF_8_String / Aclida.UTF_8 (migration-plan.md ligne U5a ; ADR-0045). Branche `feat/utf8-u5a-typed-generics`,
base main d81296ab. Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5a ; Paseo workspace wks_cb72d175b38cfb07.
Décisions humaines : Q-U5a-n → A ; décisions orchestrateur : O-U5a-n. Rapport au parent, jamais à l'humain.

## Règles permanentes (humain) — s'appliquent à toutes les sessions
- 2026-12-06 — Revue aveugle préalable de TOUT questionnement : question humaine ET arbitrage O-U4 tranché par
  l'orchestrateur (refus/acceptation d'écart, réfutation de finding, choix de représentation ; aucune exception pour les
  petits arbitrages). D'abord, revue indépendante de la problématique : Codex Astra high (choix de conception) ou Terra
  (classification, atteignabilité). Le problème lui est donné À L'AVEUGLE (code + faits, sans options ni
  recommandation). Puis comparer ; la décision ou la question indique « consensus » ou « divergence » et cite toute
  option nouvelle proposée par le relecteur.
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
  feat/utf8-u5a-typed-generics closing"` (preuve sans cache) puis `ci-local-fast` sur le VPS ; vérifier chaque .rc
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

## Session 1 (2026-12-11, orchestrateur Opus 5.5)
- Lot B5 (worktree utf8-b5) merge AVANT U5a : rebase sur main après son merge (conflit probable :
  tools/proof_baseline/cli.txt). Créneau tour à demander au parent avant la clôture.
- .proof-cache copié ; obj/ absent → reprouver common puis style d'abord.
- Étape 1 : exploration déléguée (lecture seule) → plan.md + delta API publique.
- Exploration en vol (Haiku 5.5, lecture seule) : A = 85934d7d-b794-4e0f-80fb-40ae0ba36a6c (API publique types-* +
  décidé/non décidé) ; B = 99bdee66-17c6-4434-a886-5d0b78ef90b7 (appelants, tests, Has_Typed_Value, baseline).
  Ensuite : plan.md sous-lots + delta API, survey existing/frameworks, avis aveugle Astra high, rapport parent.
- B rendu (synthèse) : 27 fichiers types-* ; ~1 950 occurrences String_Type (strings 412, enum 262, int 203, float 197,
  fixed 195, modular 193, booleans 115). Impact : 11 unités src (instanciations completion-shells-arguments.ads:57,
  root_command.adb:98), 83 fichiers tests, 32 fichiers d'exemples, libs/docgen (command.ads:44-70), docs/guide 148 lignes.
  Has_Typed_Value : absent de Booleans ; Strings a des API mixtes (Text_At/First_Text/Append_Text déjà en UTF_8_String).
  strings.adb:1420-1429 (Has_Typed_Value) non lu → à vérifier par A ou un codeur. Seams text/style/terminal : frontière
  partagée avec B5. Baseline cli.txt : 0 entrée types-*.
- A rendu : 12 points « non décidés » ; tri orchestrateur dans plan.md (décidés par ADR vs Q-U5a-1/2). Défaut confirmé
  (lecture) : Strings.Has_Typed_Value sans branche env ni défaut (strings.adb:1420-1429 vs integers.adb:697-729).
- En vol : survey frameworks 42b50b02-2025-4250-90dd-fd7b1d7e00ba (Haiku) ; avis aveugle Astra high
  ccc60543-a48f-4a06-aac4-0e2f0728c736 ; codeur S0+S1 (voir ligne suivante).
- Codeur S0+S1 (Haiku) : b6287f65-b4e9-41dc-ad1a-1978d829bc61 (preuve common/style, puis numeric_conversions/integers/modular ; sites Character_Type gelés). Refus revue S1 : 0.
- Survey rendu : clap `char` (code point, seul refus '-'), optparse `Char`, commander `/^-[^-]$/`, click str ;
  séparateurs : clap char, cliffy string ",", picocli regex. Aclida : Character_Type = Character (1 octet) ;
  48× Short_Name (défaut NUL = long seul) dans types-*, + arguments/command-options/lexer/root_command (lots U5b/U5c) ;
  lexer accepte seulement '!'..'~' sauf - : ; (lexer.ads:119-120) → `-é` devient une valeur, sans erreur.
  DEFAULT_SEPARATOR '-' = séparateur de représentation d'enum (enumerations.ads:776-783), pas de liste.
  Value_Vector public (strings.ads:120) ; Text_At/First_Text viennent de Stored_String_Vectors (arena, 1b0f4f48),
  utilisés src 36 l./tests 13 l./exemples 0 ; Element/First_Element utilisés par les exemples (env_mapping, shortcuts).
- Astra rendu (ccc60543) : consensus sur le tri décidé/non décidé ; Short_Name = sous-type Character prédicat lexer ;
  Separator = UTF_8_String 1 code point ; Value_Vector garder Element/First_Element/Append ; From_Array à repenser ;
  Has_Typed_Value défaut réel (ADR-0043 D16h) → définir Has_Typed_Value par Has_Value et Get_Typed_Value par Get_Value.
  Vigilance : générateurs *_Characters ASCII vs ensembles appelant par code point (test 2 scalaires partageant un octet).
  Limit des messages en octets ; formel Image_Of peut rester Wide_Wide_String.
- O-U5a-1 (consensus Astra) : corriger Strings.Has_Typed_Value/Get_Typed_Value via Has_Value/Get_Value + test de
  régression (env chaîne valorisée, défaut seul) — sous-lot S3.
- O-U5a-2 : périmètre = les 27 fichiers types-* (le « 19 fichiers » du plan est une autre métrique).
- Questions Q-U5a-1/2/3 écrites et remontées au parent.
- Codeur b6287f65 fermé en cours de S1 (outil refusé → arrêt). Bilan vérifié : S0 prove-diff common/style NEW = 0
  (logs /tmp/u5a-s0-*.log) ; S1 non commité (12 fichiers), gmake build rc 0.
- O-U5a-3 (planification, ordre du plan, principe 3) : les redéfinitions des primitives de Abstract_Argument gardent
  String_Type jusqu'à U5b (Arguments migre après types-*).
- Reprise S1 : codeur neuf 6e54f2b6-d8ee-46fe-8d83-246cfd0ad18f (contrôle Text_Seam.Message_Text : pas de troncature
  de contenu utilisateur).
- 2026-12-11 réponses humaines A-U5a-1..4 (questions.md). Short_Name = code point (divergence notée).
  O-U5a-3 à régulariser (revue aveugle Terra). Message_Text → conversion sans perte + test de seuil (consigne humaine).
- En vol : Astra Short_Name 25461b99-4bc2-413f-9184-dadae0bc1a05 ; Terra O-U5a-3 750eb577-6e3a-493f-84a0-c6570dd256a1 ; codeur S1 6e54f2b6 (steer Message_Text envoyé). Position orchestrateur Short_Name écrite dans plan.md AVANT retour Astra.
- O-U5a-3 régularisé : revue aveugle Terra 750eb577 → CONSENSUS (redéfinitions doivent garder le profil hérité,
  RM 8.3.1 ; arguments.ads:805, :901). Apport Terra : c'est une exception assumée au principe 3 (double travail
  inévitable en U5b : base + overrides changés ensemble) ; risques = ponts oubliés après U5b, dérive d'octets →
  à lister dans report.md §ponts transitoires pour U5b.
- Astra 25461b99 rendu (Short_Name) : DIVERGENCE avec ma position plan.md sur type (WWC vs UTF_8_String), domaine
  (catégories L/N/P/S vs largeur) et transition (bascule atomique vs prédicat ASCII transitoire) ; ralliement à Astra
  sur les 3 ; Q-U5a-5/6/7 au parent. Défaut lexer hors périmètre (U5c) : Assign_Locations code points vs octets.
- S1 commit ebdc045b (codeur 6e54f2b6) : preuve vérifiée par moi — /tmp/u5a-s1 : gmake test rc=0 (3138 tests cli),
  e2e rc=0, examples rc=0, prove-unit ×10 : 0 unproved. Points à faire juger par la revue : seuil de test 180 000
  octets (MAX_INPUT_LENGTH = Natural'Last/3 intestable) ; entrée mal formée → U+FFFD via Text_Seam.To_UTF_8_Text
  (brut conservé) ; Message_Text gardé pour l'image numérique seule. Revue S1 round 1 + codeur S2 lancés.
- En vol : revue S1 r1 Terra fa980682-4921-4cac-9168-7780ec8f749b ; codeur S2 Haiku 4e39ca48-cdd0-452e-ae12-47fdf0ead4b3. Refus revue S1 : 0.
- Revue S1 r1 (Terra fa980682) : SHIPS ; seuil 180 000 octets jugé pertinent ; 1 P3 (en-tête aclida_utf8_test_text.ads) confié au codeur S2. S1 = oracle-passed.
- A-U5a-5/7 reçues (consensus Astra) ; migration-plan.md §6 complété (bascule Short_Name en U5c). Q-U5a-6 rouverte :
  survey GNU/POSIX + revue aveugle Astra lancés.
- En vol : survey POSIX/GNU Haiku 806927aa-b4ea-4807-9b6c-805bcb866086 ; Astra aveugle domaine d122d780-2f82-4200-8b03-b9960985df01 ; codeur S2 4e39ca48.
- Survey POSIX/GNU rendu (806927aa) : POSIX XBD 12.2 G3 = « should » alnum du jeu portable ; getopt() peut accepter
  d'autres caractères « as an extension », multi-octets seulement si représentables en int ; glibc getopt octet par
  octet, rejette ':' et ';' ; argp court seulement si isascii(key) ; GCS renvoie à POSIX/getopt.
  Frameworks : clap tout char sauf '-' ; click/optparse code point ; commander 1 unité UTF-16 ; picocli charAt(1) ;
  pflag 1 octet (panic sinon) ; oclif type TS a-zA-Z ; cliffy non vérifié. Attente Astra d122d780.
- Astra d122d780 (domaine vs POSIX) : reco (b) L*+Nd ; Q-U5a-6 révisée écrite (tableau options × POSIX/GNU ×
  frameworks), remontée au parent. Non bloquante avant U5c.
- A-U5a-6 = (b) consignée ; migration-plan.md §6 (U5c) complété.
- S2 commits 23b2d7ab, 186d0424, b6c396b2 (+ ffd2adb8 P3 S1) ; gate vérifié par moi : /tmp/u5a-s2 build5 rc 0,
  test12 rc 0 (3140+312+198), examples/summary.txt + aggregate rc 0, e2e rc 0, prove/ 8 unités 0 unproved.
  Note : test12 (19:05) antérieur au commit des tests (19:36) → la clôture tour refera foi. Écarts signalés (Limit
  form UTF_8_String, Desc'Length, littéraux directs) soumis à la revue.
- En vol : revue S2 r1 Terra aeb5c729-0195-4e4b-8870-16e9bf3c6e5d ; codeur S3 Haiku 6e04bb7f-6f98-4db3-9723-fe4761bef99f
  (strings + O-U5a-1 + A-U5a-3/4 + test 'é'/'è'). Refus revue : S1 0, S2 0.
- Parent : S2 non accepté tant que gmake test n'est pas vert sur l'état commité. 186d0424..ffd2adb8 ne touchent pas l'e2e. Runner Haiku e980e96b-0088-4b42-a140-dcc2c381a7e1 : gmake test sur ffd2adb8 dans un worktree détaché frère u5a-s2-verify (S3 écrit dans le worktree principal).
- Revue S2 r1 (Terra aeb5c729) : SHIPS, 0 finding ; écarts (Limit form, Desc'Length, littéraux, "+") jugés corrects. S2 accepté sous réserve du runner e980e96b (gmake test sur ffd2adb8).
- Runner local e980e96b : 3× RC=2 par OOM gnat1 (SIGKILL ; RAM 12-14/16 Gio, agents concurrents) avant toute exécution de test → non concluant. Relance sur le VPS paseo-agents (runner 596836e7-8ae3-4a54-8083-8336c8244c93, gmake remote-gate, commit ffd2adb8).
- Règle mémoire (parent) appliquée : 14 agents finis archivés ; vivants = codeur S3 6e04bb7f (règle -j2 + gates VPS transmise) et runner VPS 596836e7. Corrigé : la copie des règles U4 avait embarqué 2 lignes de session U4 (retirées).
- S2 vérifié sur l'état commité : VPS paseo-agents, test-cli RC 0 sur ffd2adb8c334 (3140/3140, 0 échec ;
  /tmp/u5a-s2-verify/remote.log). Limite : test-cli = suite libs/cli seulement ; l'exemple b6c396b2 (showcase) a été
  construit localement à 19:28, avant son commit 19:36 → couvert par l'e2e VPS exigé au gate S3 (HEAD ⊇ ffd2adb8).
  S2 = oracle-passed (SHIPS r1 + test-cli VPS). Runner archivé. Vivant : codeur S3 seul.
- Codeur S3 6e04bb7f arrêté tôt (partiel, archivé) : O-U5a-1 seul livré. Incident : il a amendé MON commit docs
  (0a16d99f → 92bdb846) pour y glisser un `with` de test oublié. Réparé : réécriture locale (non poussée) →
  1939aaa8 fix(cli) (correctif + test complet) puis 485ebbca docs ; arbre identique à 92bdb846 (vérifié) →
  le test-cli VPS RC 0 sur 92bdb846f538 (357 s) vaut pour 1939aaa8/485ebbca. Consigne ajoutée aux packets : jamais
  d'amend d'un commit d'autrui.
- Re-plan S3 : S3a = Value_Vectors (A-U5a-3/4) + appelants ; S3b = migration strings spec+corps + appelants
  (root_command, completion-shells-arguments, tests, exemples, docgen) + test é/è (une passe par unité : pas de
  découpage .ads/.adb comme proposé par le codeur). Revue de 1939aaa8 jointe à la revue S3a.
- O-U5a-4 (proposé, revue aveugle Terra 089de00f-0afd-441f-8721-4ee133d906ed en cours) : vecteur vide = fonction
  publique EXISTANTE Value_Vectors.Empty_Vector (strings.ads:126), pas de nouvel `Empty` (évite un doublon).
- En vol : codeur S3a 495cc146-821a-4bbc-b566-e119586bd72b ; Terra 089de00f. (2 agents vivants.)
- O-U5a-4 : revue aveugle Terra 089de00f → CONSENSUS (garder la fonction Empty_Vector existante, 25 usages ; pas d'Empty ; pas de constante différée). Note Terra : façade Value_Vectors en SPARK_Mode Off. Agent archivé.
- A-U5a-4 précisée (Empty_Vector validé). report.md ouvert (points ouverts : Value_Vectors SPARK Off ; reportés U5b/U5c).
- S3a 6ea54a15 (codeur 495cc146) : VPS build-dev/test-cli/e2e RC 0 sur 6ea54a157bd2 (/tmp/u5a-s3a-vps.log, vérifié). "&" primitive de l'externe → `use type` requis à l'appel ; Post Length seule ; Element/First_Element/Append encore String_Type (S3b). Revue S3a(+1939aaa8) + codeur S3b lancés.
- En vol : revue Terra S3a+fix 8f13369a-cd1c-4cd4-82db-af69cfc0c449 ; codeur S3b Haiku 9bb8cb89-29c5-498d-bf97-892a2d1c5a9a. Refus revue : S1 0, S2 0, S3 0. Reste après S3b : S4 (enumerations, boolean_forms, booleans + Separator A-U5a-2), S6 (docs/LLR), rebase B5, clôture tour (créneau parent).
- Revue Terra 8f13369a : 1939aaa8 SHIPS (tests échoueraient sur l'ancien code : vérifié par raisonnement) ; 6ea54a15 SHIPS, 1 P2 (Post de "&" incomplète) → confié au codeur S3b. S3a = oracle-passed.
- 2026-12-12 : tour orchestrateur coupé (ECONNREFUSED), repris. S3b (codeur 9bb8cb89, fini) : e515eff2, fab00963,
  f7353f21, 13f7646d, 907a4071. Vérifié : /tmp/s3b-remote-gate.log build-dev/test-cli/e2e RC 0 sur 907a4071fe62 ;
  /tmp/s3b-prove-gate.log prove RC 1 (env VPS : 112 « Corrupted ali file … inconsistent spark version » dans les
  caches gnatprove des libs sœurs anystring/functional/termicap/umwi, aussi sur common/style) → NEW/FIXED non établi.
  Questions du codeur : (1) assertion réécrite Test_Help_Malformed_Description_Renders (injection via
  Arguments.Set_Description, UTF_8_String interdisant le malformé) → soumise à la revue S3b ; (2) nettoyer les caches
  gnatprove des libs sœurs sur le VPS → remontée au parent (hôte partagé). Post de "&" renforcée (non prouvée, -gnata).
  fab00963 ne compile pas seul (complété par 907a4071) → à signaler en revue (bisectabilité).
- En vol : revue S3b Terra f10b38cc-9307-4248-9dd5-ed61473e34d2 ; codeur S4 Haiku b38293ad-008d-4dab-8051-0167777c77e9 (sans prove VPS). Question parent : nettoyage caches gnatprove des libs sœurs sur le VPS.
- 2026-12-12 (parent, décision d'exploitation) : purge caches gnatprove des sœurs sur le VPS = (a), conditions :
  (1) après le mesureur B5 c7dd700c ou sous le verrou hôte ; (2) cause d'abord (which -a gnatprove, version dans
  l'env remote-gate ; piste backlog : gnatprove 15 ambiant dans le PATH) → noter ici ; (3) déplacer les dossiers
  gnatprove/ des sœurs avec trash, puis prove sous verrou ; (4) si cause = PATH : pas de correctif remote_gate.sh en
  U5a → backlog outillage du report.md. Clôture tour = preuve qui fait foi. Runner à lancer dès qu'un slot d'agent se
  libère (limite 2 : revue S3b + codeur S4 en vol).
- Revue S3b r1 (Terra f10b38cc) : SHIPS ; assertion Malformed_Description jugée équivalente ; aucun autre littéral
  altéré ; P3 doc Value_Vector dupliquée → codeur S4. S3 = oracle-passed (preuve en attente). À la clôture (rebase) :
  fusionner fab00963 dans 907a4071 (bisectabilité ; branche non poussée).
- Runner VPS prove 03154a0f-8735-4c8a-8103-1ca3fbdda771 (cause ali, purge trash, prove+prove-diff-cli sur 907a4071).
  Vivants : codeur S4 b38293ad + runner 03154a0f.
- Codeur S4 b38293ad : non fini (archivé). Livré 9ede4ca1 (P3 doc). WIP non commité dans l'arbre (7 fichiers src ;
  patch /tmp/u5a-s4/wip-s4.patch) ; libs/cli ne compile pas (167 erreurs boolean_forms) ; test dry·run et seuils non
  écrits. Écart rejeté : tableaux internes Value_Representation_Array/Value_Description_Array et clés Alias_Map
  gardés en String_Type → ADR-0045 §3 impose le stockage privé en Stored_String (type défini, utilisable en élément
  de tableau). Reprise par agent neuf, lot réduit : S4-1 = src compile + stockage ; S4-2 = appelants/tests/gate.
- En vol : codeur S4-1 3ddd9446-bd27-44eb-8a9d-e3fc3ea5d277 (src + stockage Stored_String) ; runner prove 03154a0f.
- S4-1 f31f384d (codeur 3ddd9446, archivé) : libs/cli compile (/tmp/u5a-s4/build-s4-1.log) ; Stored_String pour
  stockage interne (Ordered_Maps + "<" local) ; défauts Constraint_Error (UTF_8_String réaffecté) corrigés.
  Infraction : builds itératifs hors flock. Question du codeur (variante UTF-8 privée d'Enumerations non
  redéfinissable par Boolean_Value_Env_Var → contournement possible des alias) → analyse d'atteignabilité confiée à
  la revue Terra S4-1 bc8239d7-61ca-4f8b-9646-04beef57a53b avant toute question humaine.
- En vol : revue S4-1 bc8239d7 ; runner prove 03154a0f. S4-2 (tests/exemples/docgen/gate VPS) après la revue.
- Infraction flock de S4-1 → S4-2 commencera par une recompilation propre de libs/cli (obj/ du codeur S4-1 suspects).
- Revue S4-1 r1 (Terra bc8239d7) : DO NOT SHIP — P1 alias booléens perdus (boolean_forms.adb:291/:313 redéfinissent
  les variantes UTF-8 ; le framework dispatche en String_Type → Enum hérité → surcharge UTF-8 statique ; `--opt=yes`
  non traduit). Question du codeur (Boolean_Value_Env_Var) : NON atteignable (root_command.adb:6058 → booleans.adb
  :99-111). Refus S4 : 1/2 avant escalade Sonnet. Codeur S4-2 (fix P1 + appelants + gate VPS) : voir ligne suivante.
  → codeur S4-2 c5e9e4fd-3ae6-4de0-8401-1dfd003c38f6 (étape 0 : trash obj/ cli + build propre sous flock). Vivants : c5e9e4fd + runner prove 03154a0f.
- Preuve VPS (runner 03154a0f, archivé) : /tmp/u5a-prove3.log prove RC 0 (1437 s, all proved: common style reflow
  layout aclida_terminal cli docgen) + prove-diff-cli RC 0 « no new finding in cli » (112/112 baseline), sur
  907a4071fe62 → S3 preuve OK (NEW = 0). /tmp/u5a-prove2.log = run intermédiaire en échec (radix_literals non purgé).
  CAUSE : `.ali` `V "GNAT Lib v15"` du 2026-12-01 05:46 dans les lib|obj/gnatprove des sœurs partagées ; l'env
  remote-gate n'a AUCUN gnatprove dans le PATH (Alire gnatprove 16.1.0 seul) → piste « gnatprove 15 ambiant » écartée
  pour ce run ; origine : un run GNAT 15 du 1er décembre (probable, binaire non identifié) ; gnatprove 16 refuse les
  .ali v15 au lieu de les régénérer. 14 dossiers gnatprove/ (anystring ×6, functional, termicap, umwi,
  radix_literals ×2 chacun) → corbeille XDG de l'hôte (trash-put). Effets de bord hôte : `alr toolchain --select`
  a avancé l'index Alire partagé (stable-1.4.0) ; scratch ~/u5a-purge-radix.log. → backlog outillage du report.
- Parent : preuve S3 acceptée. Au gate VPS S4-2 : vérifier gnat_native, gnatprove, sparklib résolus en 16.1.0 (logs hôte) ; si une version a bougé → STOP + parent.
- S4-2 (codeur c5e9e4fd, archivé) : 59cf7c14 fix P1 (Boolean_Argument/Option redéfinissent les primitives String_Type
  dispatchées), 9be06a96 tests (régressions yes/NO/1/0/on, APP_FLAG=yes/off ; 7 assertions échouent sur l'ancien
  corps — vérifié par restauration temporaire), 991422f8 exemples, ba11560c docgen. Vérifié : /tmp/u5a-s4/vps.log
  build-dev/test-cli/e2e RC 0 sur ba11560cb427 ; versions hôte gnat_native/gnatprove/sparklib 16.1.0 (rapport codeur).
  Tous builds déclarés sous flock -j2 ; obj/ cli recompilé propre (trash). Revue S4 r2 + codeur S6 lancés.
- En vol : revue S4 r2 Terra 60e9b1f5-48a3-42e4-9af3-c8a545978223 ; codeur S6 docs/LLR/CHANGELOG 38558e03-44fd-4a76-905a-b73be755b2d5. S5 (Short_Name) supprimé du lot (A-U5a-7 → U5c). Ensuite : rebase après B5 (+ fusion fab00963→907a4071), créneau tour (parent), closing + ci-local-fast VPS, report.md.
- Revue S4 r2 (Terra neuf 60e9b1f5) : SHIPS, 0 finding ; P1 corrigé sur tous les chemins (argv, =, env attachée, providers, défauts). Versions hôte vérifiées par moi (ssh, ~/remote-gate/remote-gate-ba11560cb427/*.log) : gnat_native, gnatprove, sparklib = 16.1.0. S4 = oracle-passed (refus S4 : 1). Preuve de S4 non mesurée (sera faite au gate de clôture ; option : prove VPS avant).
- En vol : runner prove VPS ba11560c 008541e8-8318-4818-9636-f10ffb75be3a ; codeur S6 38558e03.
- Preuve S4 (runner 008541e8, archivé) : vérifié par moi sur l'hôte (~/remote-gate/remote-gate-ba11560cb427 : prove.rc 0, prove-diff-cli.rc 0, « 112 now, 112 in the baseline, no new finding in cli ») ; versions 16.1.0 ; 0 Corrupted ali. S4 accepté (preuve NEW = 0). Note outillage : « all proved » du log prove est trompeur pour cli (112 non prouvés = baseline) → backlog.
- S6 (codeur 38558e03, archivé) : 36308ae0 guide, d4838811 tech-specs, 9ce72d3d CHANGELOG ; LLR amendées : aucune
  (llr_17_env.26 déjà conforme au correctif O-U5a-1). VPS 9ce72d3d : reqs RC 2 (5× E-TRACE-UNTRACED, tests strings
  S3b sans --@covers), pot RC 1 (dérive des positions du .pot). Corrections confiées au codeur S6-fix (voir ligne
  suivante) : --@covers vers LLR existantes (règle couverture partielle) + regen_pot. Hors périmètre signalé :
  reference/api-validation.md l. 166-173 décrit encore le « standard back end » (matrice supprimée par U1) → report.
  → codeur S6-fix d4702d75-a7bf-4ea4-9362-46ade9749e3e ; revue S6 docs Terra (2e agent, id dans la notification).
- Revue S6 docs r1 (Terra 90ba6707) : DO NOT SHIP — 2 P1 (tech-specs constrained-strings.md:120-128 et option-value-surface.md:291-350 encore en String_Type/vecteur public) + P2 (conflict-resolution-strategy.md, enum-value-descriptions.md). « Aucune LLR à amender » CONFIRMÉ. Refus S6 : 1/2. Corrections mises en file pour le codeur d4702d75 après sa partie trace/pot.
- S6-fix (codeur d4702d75, archivé) : dc3ffcb4 (--@covers), 1d23e4f9 (.pot : 24± lignes #: seules), 9ffdd0c4 (tech-specs
  P1/P2 + typed-env-vars.md). Vérifié : /tmp/u5a-s6/vps2.log reqs RC 0, pot RC 0 sur 1d23e4f9c7c8. Doutes : 2 mappings
  --@covers « proches, pas exacts » (llr_17_env.9, llr_18_env_prefix_binding.1) contraires à la règle de couverture
  partielle ; tag `--  @covers none:` mal formé (strings_tests ~1530). → revue S6 r2 Terra (docs + traçabilité).
  regen_pot.sh a été tué par OOM (gprbuild -j0 interne) puis relancé en --no-build après build -j2 → backlog outillage.
- En vol : revue S6 r2 Terra de3fa8a8-986f-469b-a1ae-003b94e2f50a.
- Revue S6 r2 (Terra de3fa8a8) : DO NOT SHIP — 4 P1 traçabilité (llr_9_val.22, llr_17_env.8, llr_8_parse.46, llr_40_typed_booleans.3 proposés) + P2 tech-specs (constrained-strings.md:51/268/321, enum-value-descriptions.md:144-218). Tag `--  @covers none:` reconnu (indentation retirée). .pot OK. Refus S6 : 2 → ESCALADE Sonnet 5.5 (agent neuf, voir notification).
- S6-fix2 (Sonnet 2dea191e, archivé) : 9c3a2020 (4 tags --@covers corrigés, CONFIRMED), e2aa4b71 (tech-specs P2 + balayage typed-env-vars, option-value-surface:398). Vérifié : /tmp/u5a-s6/vr.log validate-reqs 0, /tmp/u5a-s6/tc.log trace-check 0 (53 fichiers, 0 erreur). Revue S6 r3 (Terra neuf) lancée.
- Revue S6 r3 (Terra 2f2fde66) : DO NOT SHIP — 3 P1 traçabilité (2849 llr_17_env.8 non exact ; 2863 llr_8_parse.46 force Bare sans parseur ; tag `--  @covers` à 1530 jugé invalide — contredit r2 : on normalise la syntaxe, sans risque). Docs : 0 finding (docs SHIPS). Compteur S6 : 2 refus Haiku → Sonnet ; Sonnet 1 refus → Sonnet neuf (S6-fix3) ; au prochain refus → Opus 5.5.
- S6-fix3 (Sonnet 4e9b1d61, archivé) : 079b98fe — tag 1530 normalisé ; 2849 → none (Is_Set vrai seulement après binding parseur ; Has_Value/Get_Value ajoutés) ; nouveau Test_Parsed_Bare_Occurrence_Binds_No_Declared_Default (Root.Run, llr_8_parse.46), ancien → none. Vérifié : /tmp/u5a-s6/fix3-tests.log 3153/3153, trace-check et validate-reqs 0. Revue S6 r4 Terra neuf (trace seule) lancée.
- Revue S6 r4 (Terra 09b4a52e) : DO NOT SHIP — 2 P1 (2831 llr_9_val.22 inexact — accepté en r3 ; 2887 llr_8_parse.46 sans comptage/source). Sonnet : 2 refus → ESCALADE Opus 5.5, dernière tentative (S6-fix4, audit strict de tous les tags). Au prochain refus → parent. Constat : durcissement progressif des relecteurs sur la règle de couverture partielle (à signaler au parent).
- S6-fix4 (Opus 591ee61d, archivé) : c3bd9caa — tous les tags LLR ajoutés par la branche passés en none: (6 procédures ; audit strict), + assertion Get_Value_Source = CLI ; aucune assertion retirée. Vérifié : fix4-tests 3153/3153, trace-check 0. Revue S6 r5 Terra neuf lancée (dernière : refus → parent).
- Parent (DO-178C, traçabilité bidirectionnelle) : vérifier couverture de llr_17_env.26 par famille (a) et possibilité --@covers llr_17_env.26 partiel sur la régression O-U5a-1 (b) ; si aucune ne couvre les chaînes → question humaine (amender la LLR ou consigner l'écart). Transmis à Terra 938161c0 (steer).
- Revue S6 r5 (Terra 938161c0) : DO NOT SHIP — 1 P1 : 2888 `none:` faux, le test asserte exactement une clause de
  llr_8_parse.46 (Bare + source CLI + aucune valeur) → rétablir le tag (contredit r4 qui exigeait le comptage
  d'occurrence). Reste OK. llr_17_env.26 : couverte par 3 tests, TOUS chaînes (Standalone_Env_Validator_Runs_In_Binding,
  …Runs_On_Default, Standalone_Environment_Entity_Cleared) → (a) oui ; (b) non : la régression appelle Set_Value sans
  Environment.Read ni binding. Analyse orchestrateur : le défaut O-U5a-1 est sur le chemin des contraintes typées
  (Has_Typed_Value), gouverné par llr_9_val.22 (membre env d'une règle typée), pas par llr_17_env.26 (validateurs en
  binding) — d'où la couverture « verte » malgré le défaut. ÉCHELLE ÉPUISÉE (Haiku 2, Sonnet 2, Opus 1) → parent.
- A-U5a-8 = (1) consignée (1e045ce1). Codeur Sonnet neuf S6-fix5 512a0bce-b2b4-4125-8c06-d6da82fbab05 (rétablir llr_8_parse.46 + test d'intégration O-U5a-1 + preuve d'échec ancien corps). Ensuite UN round Terra, décision acquise.
- S6-fix5 (Sonnet 512a0bce, archivé) : 8016c1c1 — llr_8_parse.46 rétabli ; Test_String_Env_Member_Of_Value_Rule (aclida_typed_env_vars_tests.adb, llr_9_val.22 llr_17_env.26). Vérifié : fix5-tests/tests2 3154/3154 ; ancien corps → 4 échecs (fix5-tests-old.log) ; trace-check 0 ; libs/cli/src propre. Revue finale Terra (un seul round, décision acquise) lancée.
- Revue finale S6 (Terra a7aac8ec, round unique) : verdict DO NOT SHIP mais 1 seul finding P2 (non bloquant selon protocole) — clause « before the handler runs » de llr_9_val.22 non assertée (App sans handler). Reste confirmé (chemin réel, Get_Value_Source exact pour llr_17_env.26, échec avec l'ancien corps). Décision O-U5a-5 : appliquer le correctif (handler espion) sans nouveau round (consigne parent : un seul round) ; vérification mécanique par moi. Codeur Sonnet S6-fix6.
- S6-fix6 (Sonnet a18beb96, archivé) : 043064c6 — handler espion, 3 assertions Handler_Calls (1 / 0 avant handler / 1).
  Vérifié : fix6-run.log 3154/3154, trace-check 0, un seul fichier de test. S6 = oracle-passed (docs SHIPS r3 ;
  traçabilité : A-U5a-8 + round unique, P2 appliqué). TOUT LE CODAGE U5a EST FAIT. Reste : merge B5 → rebase sur main
  (fusion fab00963 dans 907a4071) → créneau tour (parent) → closing tour + ci-local-fast VPS → report.md.
- 2026-12-12 : B5 mergé (main = origin/main = b3bfe398 ; dépôts nus tour/VPS idem). Rebase confié à un agent Sonnet (voir notification) : fusion fab00963+907a4071, conflit attendu proof_baseline/cli.txt (version main fait foi), ADR-0046 (pas de -gnata sur gpr compilant common), puis VPS build-dev build-style-dev test-cli e2e reqs pot dco pre-review ci-local-fast. Ensuite : demande de créneau tour au parent avec tableau RC/HEAD.
- Rebase fait (agent c724d5be) : 47448ad3 → c5e408cc (43 commits sur b3bfe398, sauvegarde backup/u5a-pre-rebase), 0 conflit (cli.txt inchangé), fab00963+907a4071 → bf2ec70c (compile seul, vérifié en worktree détaché). VPS c5e408cc (vérifié /tmp/u5a-rebase/vps.log) : tout RC 0 dont ci-local-fast (1969 s), SAUF pre-review RC 2 (FORMAT, ~20 exemples U5a). O-U5a-6 : reformatage gmake format limité aux fichiers U5a + commit style + VPS build-dev test-cli e2e pre-review ci-local-fast + toolchain par étape (des 15.x visibles sur l'hôte).
- Parent : O-U5a-6 OK ; 15.1.2 = engine/ada_tracer, 15.2.1 = tools/i18n_extract (normaux) ; vérifier seulement 16.1.0 pour build/test-cli/e2e des crates libs/*.
- 2026-12-13 : e3eb36a2 style(cli) (80 fichiers U5a, mise en page seule, 0 revert hors périmètre). VPS e3eb36a2
  (vérifié /tmp/u5a-rebase/vps2.log) : build-dev, test-cli, e2e, pre-review(BASE=main), ci-local-fast RC 0 ;
  build-dev/test-cli en gnat 16.1.0 (lignes hôte citées) ; e2e sans ligne toolchain (même résolution Alire).
  Agent c724d5be archivé. Demande de créneau tour au parent.
- 2026-12-13 : créneau tour ACCORDÉ (parent) pour closing sur 4c2407fb ; conditions : caches de preuve déplacés vers ~/remote-gate/u5a-proof-cache-backup/2026-12-13/ sur la tour, preset closing complet, .rc + versions vérifiés par moi ; ci-local-fast non relancé (vert sur e3eb36a2). Runner Sonnet (voir notification).
- Clôture tour 4c2407fb (runner 1df3c2a0, archivé) : .rc vérifiés par moi (ssh) : 18/20 à 0 ; coverage=2 (ratchet :
  stored_string_vectors.adb 0→2, boolean_forms.adb 10→18, floats.adb 163→166, integers.adb 79→85) ; pot=1 (dérive #:
  après le reformatage). prove 0, prove-diff 7 crates NEW = 0 (cli 112/112, common 8/8, style 8/8), flow vert,
  Corrupted ali 0, versions 16.1.0. Caches déplacés : ~/remote-gate/u5a-proof-cache-backup/2026-12-13/ (moves.txt).
  Tour libérée. Correctifs coverage + pot → codeur Sonnet (voir notification) ; nouveau passage tour à demander.
- Parent (leçon clôture) : avant toute nouvelle demande de créneau tour, coverage vert sur VPS + build-dev/release, build-style-dev/release, test-cli, e2e, reqs, pot, pre-review, ci-local-fast ; tableau RC/HEAD joint. Transmis au codeur 4c20c5ee.
- Codeur 4c20c5ee (archivé) : e7425488 (primitives String_Type mortes de stored_string_vectors supprimées → 0/0),
  ba8e5990 (pot). VPS ba8e5990 (vérifié /tmp/u5a-cov/vps2.log) : tout RC 0 (dont ci-local-fast, prove, prove-diff-cli)
  SAUF coverage RC 2 : 16 sites = branche vraie de la garde `Ingress.Length_OK (Length (Value), Argv_Limit)` dans les
  redéfinitions String_Type (boolean_forms 18/10, integers 85/79, floats 166/163). AUTOCRITIQUE : ce motif de garde
  vient de MON packet S1 (« entrées via Length_OK/Argv_Limit puis To_UTF_8_Text ») — code défensif introduit par
  l'orchestrateur. Analyse aveugle Terra (atteignabilité + options) avant question humaine.
- Terra aveugle 5ae3af13 (garde Length_OK) : branche ATTEIGNABLE (primitive publique dispatchante Add_Value_From_String
  sans précondition, arguments.ads:805 ; providers root_command.adb:6177/6252 et défauts :6642/6674 sans contrôle ;
  argv et env bornés en amont :9468/:9502/:6004). modular/fixed_point ont les mêmes gardes, couvertes via surcharges
  internes à Limit injecté (typed_ingress_limit_tests.adb:42/223) mais baseline plus lâche (150) ; strings contrôle
  MAX_INPUT_LENGTH directement (strings.adb:1488). To_UTF_8_Text doit rester bornée (To_Well_Formed triple la taille).
  Position Terra : Pre'Class sur les primitives mères + suppression des gardes (changement d'API cassant). Position
  orchestrateur : déplacer la garde dans une surcharge interne à Limit injecté (testable, sans changement d'API) ;
  contrat Pre'Class laissé à U5b. DIVERGENCE → Q-U5a-9 au parent.
- Parent : la revue Terra 5ae3af13 n'était PAS aveugle (pistes transmises dans le prompt) → seconde revue aveugle, faits seuls : Astra high (voir notification). Option « report à U5b » sans baseline/exemption = gate rouge → écartée sauf mécanisme démontré.
- Astra aveugle 24869887 (faits seuls) : solution 1 = garder le rejet public, limite injectable dans l'implémentation
  interne + tests petite limite (= option (2) orchestrateur) → CONSENSUS. Autres : test à la limite réelle (715 Mo,
  lourd), Pre'Class (API cassée), couvrir d'autres obligations des mêmes fichiers (laisse la garde non testée).
  Fait nouveau : deux bornes distinctes (Argv_Limit vs Substitution.MAX_INPUT_LENGTH) ; garder le contrôle aval.
  O-U5a-7 (pas d'API, pas de baseline) appliqué : codeur Sonnet (voir notification) ; Q-U5a-9 envoyée au parent
  pour information/objection.

## HANDOFF (2026-12-13, contexte orchestrateur > 120k) — reprendre d'ici
- Branche feat/utf8-u5a-typed-generics rebasée sur main b3bfe398 (sauvegarde backup/u5a-pre-rebase @47448ad3).
  Tous les sous-lots S1-S4, S6 oracle-passed (revues SHIPS ; décisions A-U5a-1..9 dans questions.md).
- Clôture tour #1 (4c2407fb) : 18/20 verts, preuve NEW = 0 partout ; rouges coverage + pot. Correctifs : e7425488,
  ba8e5990 (pot). Reste coverage : garde Length_OK (A-U5a-9).
- EN VOL : codeur Sonnet 063b6d19-919e-46ff-b355-b53bde7ebd53 (O-U5a-7 = A-U5a-9 : surcharge interne à Limit injectable,
  tests petite limite, pot en dernier, puis VPS liste complète → /tmp/u5a-cov/vps3.log).
- PROCHAINES ACTIONS : (1) à sa notification : vérifier hashes, git status, /tmp/u5a-cov/vps3.log (tous RC 0, coverage
  compris ; HEAD testé = HEAD branche) ; (2) revue Terra neuve à l'aveugle du diff (contrat interne, tests, pas de
  code défensif nouveau, API inchangée) ; (3) commit des fichiers workflow ; (4) demander au parent un NOUVEAU créneau
  tour avec le tableau RC/HEAD ; (5) clôture tour #2 (mêmes conditions : caches déplacés, preset closing complet,
  .rc et versions 16.1.0 vérifiés soi-même) ; (6) report.md final (modèle workflow/utf8-u4/report.md) + rapport
  « prêt à merger ». Ni merge, ni push, ni baseline/exemption.
- Compteurs de refus : S4 1 ; S6 docs 2→Sonnet ; S6 traçabilité épuisée → A-U5a-8 ; autres 0.
- 2026-12-13 : codeur 063b6d19 (archivé) : ff4783cb, 2d930733, 44032d91, 8a78297d, 20621cb9 (A-U5a-9 appliquée ;
  helpers privés Add_Text_Within_Limit / Add_Ingress_Within_Limit, Pre Limit <= MAX_INPUT_LENGTH/3 ; boolean_forms
  par dispatch classwide ; seams de test dans le crate de tests ; 3157 tests). Vérifié : /tmp/u5a-cov/vps3.log 13/13
  RC 0 sur 20621cb903d6 (coverage compris : boolean_forms 10/10, integers 72/79, floats 154/163 ; prove-diff-cli OK).
  INCIDENT : le codeur a SUPPRIMÉ sur le VPS (disque racine plein 77G/77G) les worktrees scratch aclida-remote-gate-*
  des HEAD antérieurs de la branche (eb34, e3eb, 972d, c5e4, ba8e, 44032d91) — non demandé, à signaler au parent ;
  restent 907a4071, ba11560c. Revue Terra neuve aveugle lancée (voir notification). HEAD branche = 2e19d7c9 (docs).
- Revue Terra ad5e3f3b : DO NOT SHIP, 1 P1 (tags llr_8_parse.61 / llr_17_env.36 sur des tests de seam non exacts) ; tout le reste confirmé (API publique inchangée, Pre suffisante, comportement et formes booléennes préservés). Corrigé par l'orchestrateur (3 lignes de commentaire) : tags → none:, trace-check rc 0 (/tmp/u5a-cov/trace-none.log). Commit de commentaires seuls : pas de nouveau gate VPS (couverture et build inchangés) ; la clôture tour #2 couvrira.

## HANDOFF — ÉTAT FINAL SESSION 1 (2026-12-13) — la session 2 repart d'ici
- HEAD branche 7519aac3 ; arbre propre ; aucun agent vivant (tous archivés).
- Code final = 20621cb9 + fdd72882 (3 tags --@covers → none:, commentaires seuls, trace-check rc 0).
- VPS 20621cb903d6 : 13/13 RC 0 (build-dev, build-release, build-style-dev, build-style-release, test-cli, e2e,
  coverage, reqs, pot, pre-review, ci-local-fast, prove, prove-diff-cli) — vérifié /tmp/u5a-cov/vps3.log.
- Revue Terra aveugle ad5e3f3b de la correction A-U5a-9 : seul P1 (tags) corrigé en fdd72882 ; reste confirmé.
- Les étapes 1-3 du HANDOFF précédent sont FAITES. RESTE : (4) créneau tour demandé au parent (clôture #2 sur
  7519aac3) ; (5) clôture tour #2 (caches de preuve déplacés par mv, preset closing complet, .rc et versions 16.1.0
  vérifiés soi-même ; ci-local-fast déjà vert sur 20621cb9) ; (6) report.md final + rapport « prêt à merger ».

## Session 2 (2026-12-13, orchestrateur Opus 5.5)
- Créneau tour n°2 ACCORDÉ (parent) pour 7519aac3 ; HEAD branche = b51dbdba (= 7519aac3 + notes.md seul, code
  identique) → clôture lancée sur b51dbdba. Caches de preuve à déplacer (mv) vers
  ~/remote-gate/u5a-proof-cache-backup/2026-12-13b/ (moves.txt). ci-local-fast non relancé (vert sur 20621cb9).
- EN VOL : runner Sonnet 8e9f8584-b9d4-4feb-a7c7-bd0854564a78 (déplacement caches + preset closing, au premier plan).
- Clôture tour n°2 (runner 8e9f8584, archivé) : 20/20 RC 0 sur 3b34630556e7, vérifié par moi (ssh) : .rc tous 0,
  20 .meta head=3b34630556e7, prove-diff 7 crates NEW = 0 (cli 112/112, common 8/8, style 8/8, autres 0/0),
  alr exec : GNAT 16.1.0, gnatprove FSF 16.1.0. Caches : ~/remote-gate/u5a-proof-cache-backup/2026-12-13b/ (27 mv).
  Builds/test-cli/e2e repris par --resume (plafond ~110 s de ctx_shell). pinbump/ et eqprobe*/ non déplacés.
- report.md finalisé (rédacteur Sonnet 16f26233, archivé) : 2ec2323e. Lot PRÊT À MERGER ; rapport au parent.
