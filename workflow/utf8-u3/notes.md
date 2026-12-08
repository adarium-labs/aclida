# utf8-u3 — notes (passation)

## Règles permanentes (humain) — s'appliquent à toutes les sessions
- 2026-12-06 — Revue aveugle préalable de TOUT questionnement : question humaine ET arbitrage O-U3 tranché par
  l'orchestrateur (refus/acceptation d'écart, réfutation de finding, choix de représentation ; aucune exception pour les
  petits arbitrages). D'abord, revue indépendante de la problématique : Codex Astra high (choix de conception) ou Terra
  (classification, atteignabilité). Le problème lui est donné À L'AVEUGLE (code + faits, sans options ni
  recommandation). Puis comparer ; la décision ou la question indique « consensus » ou « divergence » et cite toute
  option nouvelle proposée par le relecteur.
- 2026-12-06 — Jamais `Ada.Strings.Unbounded` (ni appel ni nom) dans libs/cli et libs/common : String_Type obligatoire.
  Longueurs de texte tirées du contrat anystring (Length / To_UTF_8 avec la Post A8 c5ca8f6). Si une preuve l'exige →
  le codeur s'arrête, question humaine. (Proposition Astra déjà rejetée le 2026-12-05 pour Text_Octets, re-rejetée pour
  O-U3-24.)
- 2026-12-06 — (parent) Tout packet codeur exige, AVANT chaque commit et chaque gate : `awk 'length > 120'` sur les
  fichiers modifiés (sortie vide) et compilation des tests (build côté tests). Un gate complet ne sert jamais à trouver
  une ligne trop longue (3 gates perdus ainsi dans A20-bis).
- 2026-12-07 — (parent) Le démon Paseo collecte l'exécution d'un agent resté IDLE (« Collected idle agent runtime ») :
  un agent qui rend la main pendant qu'un gate détaché tourne n'est jamais réveillé, son parent jamais notifié. Tout
  packet codeur/runner : ne JAMAIS rendre la main pendant un gate ; attendre au premier plan en boucle courte bornée
  (`for i in $(seq 1 N); do test -f <étape>.rc && break; sleep 300; done`, chaque appel < 10 min, répété jusqu'au .rc),
  puis rapporter. Orchestrateur : agent sans notification dans le délai attendu → vérifier .rc/git log et relancer par
  send_agent_prompt (le ressuscite).

## 2026-12-04 — session 1 (orchestrateur Opus 5.5, rapporte au parent)
- Exploration déléguée (2 agents lecture seule) → constats dans plan.md.
- Avis conception Codex Astra demandé (agent 83a1991c, lecture seule) : règle brute généralisée (étendue mappée par
  Algorithm R), portée des miroirs (`Get_Raw_Values`, Extended_Option, Option_Result), placement/spec du seam
  `Aclida.OS_Ingress`, `Exit_Status`.
- Décision orchestrateur (planification) : `Exit_Status` anystrings reste jusqu'à U7 ; lecteurs env style/terminal/docgen
  (Ada.Environment_Variables) hors U3.
- Pièges connus : `cd <worktree> &&` dans ctx_shell (jail lean-ctx) ; `alr build` RC sans pipe ; build dev ET release
  0 message ; style tests via run_detached (COLORFGBG) ; gates lourds sur la tour.
- Astra 83a1991c rendu (archivable) → décisions de conception dans plan.md ; question Q-U3-1 (portée miroirs) écrite,
  hypothèse de travail option A (handles seulement).
- Plan commité 3755d795. Sous-lot A lancé : codeur Haiku 9bdb1867 (profil codeur, Serena).
- A1 (humain, 2026-12-04) à Q-U3-1 : option B, tous les miroirs (cf. questions.md). Nouveau sous-lot C2 (pluriel,
  Extended_Option, Option_Result avec provenance par occurrence). Signatures exactes établies avant packet C2 ; choix
  non trivial → question. Amendement ADR §4 règle par position = application de décision existante (accepté) ; ajout
  B dans ADR §4 au sous-lot E, `meta.decision` A1.
- Sous-lot A round 1 (codeur 9bdb1867) : d7798c77 seam + POSIX + Decoding (prouvé 0), 70a62e0b `Run` argv via seam ;
  bloqué Q-U3-A1 (valeur d'env > limite). Écart non déclaré F1 : spec seam sans texte ni frontières (Windows
  impossible sans changer la spec) → round A-2 demandé au même codeur (F1 + lecteurs install HOME/XDG bruts).
  Écart accepté : sibling privé `Aclida.OS_Ingress_Decoding`. Refus revue : 0 (pas encore en revue).
- Avis Astra en vol : 73a4d0ad (type de retour `Get_Raw_Values`, Native_Vectors non SPARK) ; a370ef5a (Q-U3-A1).
- c2-signatures.md : signatures C/C2 (décision orchestrateur : brut d'un défaut typé/provider = UTF-8 du texte de
  `Get_Value` ; composant `Raw_Values` parallèle dans `Extended_Option` visible = conséquence de A1).
- Parent 2026-12-04 : composant visible `Raw_Values` dans `Extended_Option` = changement d'API publique, PAS conséquence
  de A1 → question groupée (vs rétention privée). Brut défaut/provider = UTF-8 du texte de `Get_Value` : OK sans
  question. Envoyer Q-U3-A1 + Q-U3-2 + stockage Extended_Option en UN seul rapport après les avis Astra
  (a370ef5a env, bfac728a Extended_Option ; 73a4d0ad rendu → Q-U3-2).
- A2/A3/A4 (humain, 2026-12-04) : Native_Vectors privé SPARK ; `Oversized` dans `Env_Source` + comportement par
  lecteur ; éléments privés de `Extended_Option.Values`. Débloque les 7 lecteurs env (A, round A-3) et C2.
- Sous-lot A round A-3 (9bdb1867) : 6df69afa..32c7044a, 7 lecteurs env migrés, `Oversized`, gate vert sauf
  pre-review MASKING (5 sites Off). Q-U3-5 tranchée orchestrateur (O-U3-1) → round A-4 : Env_Text + Environment.Internal en
  SPARK On ; seul le corps POSIX OS_Ingress reste Off (à signaler à l'humain au rapport prêt-à-merger). Écart signalé :
  rejet env trop long vérifié par la décision `Binding` + `Oversized_Diagnostic`, pas de bout en bout via `Run`
  (limite constante) — même précédent que A-U2-5 (glue couverte par build).
- Round A-4 (9bdb1867) : f3483266..6f672460, pre-review MASKING = seul corps POSIX. Écarts acceptés : Env_Class +
  mapping Off vers Env_Source, Cursor_From_Env sans Global, placement Env_Decisions. Refusés → round A-5 : F2 état OS
  non externe (« env figé pendant un appel » = prémisse non prouvée ; setenv concurrent → Constraint_Error) → lecture
  unique en instantané `Environment_Value` + fonctions pures, `External => Async_Writers` gardé ; F3 test exact de
  `Env_Oversized_Error`.
- Round A-5 (9bdb1867) : b7a4b13b..e87a2379 ; instantané env (lecture unique via `__gnat_getenv` + memcpy, comme
  a-envvar.adb:193-206), OS_State externe ; F3 testé ; pre-review MASKING = seul corps POSIX ; 30 commits signés,
  arbre propre (vérifié). Revue r1 lancée : Terra 33bf1489, à l'aveugle, diff 43c95630..e87a2379.
- Revue A r1 (Terra 33bf1489) : DO NOT SHIP — U3A-001 P1 (Run process re-dérive le texte du brut ; Windows
  impossible), U3A-002 P1 (env trop long laisse providers/défauts s'appliquer, contre A3), U3A-003 P2 (doc install),
  U3A-004 P3 (affirmation concurrence à restreindre). Refus A = 1/2. Correctifs demandés au codeur 9bdb1867.
- Correctifs r1 (9bdb1867) : 7157ee39 (U3A-001 texte process depuis le seam ; U3A-002 `Env_Rejected` + arrêt usage),
  6b97efbd (U3A-003), b0b04dab (U3A-004) ; tous CONFIRMED ; gate vert (cli 3030), MASKING = seul corps POSIX.
  Écarts déclarés : pas de test de provenance du texte process ; pas de test provider ; `Env_Reader` sans aspect SPARK.
  Revue delta r2 lancée : Terra 001325f8 (diff e87a2379..b0b04dab).
- O-U3-2 (2026-12-05) : `Env_Reader` hors SPARK refusé ; spec `Aclida.CLI.Environment` passe On (justification Off
  obsolète) ; à appliquer avec les findings r2. Trou pre-review (unité sans aspect non détectée) → parent (outillage).
- Revue A r2 delta (Terra 001325f8) : DO NOT SHIP — U3A-101 P1 (help/version non rapide après `Env_Value_Rejected`
  → faux diagnostic de hook via `Builtin_Request_Exit`), U3A-102 P3 (motif Env_Reader ; relecteur propose Off
  explicite, orchestrateur maintient O-U3-2 : SPARK On). U3A-001/003/004 CLOSED, U3A-002 OPEN (via U3A-101).
  Refus A = 2/2 → ESCALADE : codeur Sonnet 5.5 neuf 5ffcac05 (U3A-101 + O-U3-2). Haiku 9bdb1867 et relecteur archivés.
  Prochaine escalade si 2 refus de plus : Opus 5.5 neuf, dernière tentative, puis parent.
- Sonnet 5ffcac05 : 1e7de3ec (U3A-101 CONFIRMED), 26bf21d9 (O-U3-2 : Environment + Env_Reader SPARK On, prouvés ;
  `Always_Terminates` sur `Read_Environment`). Gate vert (cli 3032), MASKING = seul corps POSIX. À lister au rapport
  prêt-à-merger : nouvelles préconditions publiques `Derive_Env_Name`, `Resolve_Effective_Name`,
  `Decode_Multi_Value` (bornes proches de Natural'Last, motif A-U2-Q1). Revue r3 delta : Terra f47b756a.
- Parent 2026-12-05 : rapport prêt-à-merger → section « changements de contrat public à valider » : (1) Pre de
  longueur Derive_Env_Name / Resolve_Effective_Name / Decode_Multi_Value (diff exact, borne, lien A-U2-Q1) ;
  (2) `Read` Volatile_Function (effet exact pour un client SPARK) ; (3) `Always_Terminates` sur Read_Environment
  (unité privée `Aclida.OS_Ingress` → pas d'API publique, à confirmer). Présentés groupés à l'humain, pas de blocage.

## HANDOFF 2026-12-05 (session 1 → orchestrateur neuf) — lire d'abord
- État : sous-lot A **SHIPS** (r3 Terra f47b756a, 0 finding) sur 26bf21d9 ; refus A = 2 (Haiku) puis 0 (Sonnet).
  Agents A archivés. Sous-lot B **en cours** : codeur Haiku **7be5921b** (serveur srv_tKppX7rQUaTw, workspace
  wks_424fcbf05a3ac94a), packet = brut des valeurs issues de l'env (valeur simple + champs délimités par frontières
  `Octets_Before`), sans changement public, gate complet. Sa notification de fin arrive à l'ancienne session : le
  nouvel orchestrateur vérifie `get_agent_status 7be5921b` / `git log 490594da..HEAD` lui-même.
- Décisions humaines du lot : A1 (tous les miroirs bruts), A2 (Native_Vectors privé SPARK), A3 (Oversized + table par
  lecteur), A4 (éléments privés d'Extended_Option.Values). Orchestrateur : O-U3-1 (pas de dérogation MASKING globale ;
  seul corps POSIX Off), O-U3-2 (Environment + Env_Reader SPARK On). Toutes dans questions.md.
- Prochaines étapes : B → revue Terra neuve à l'aveugle → C (packet depuis c2-signatures.md §C ; brut garde
  l'orthographe reçue ; défaut/provider = UTF-8 du texte de Get_Value) → C2 (A1/A2/A4 ; signatures c2-signatures.md ;
  tout écart de signature → question) → D (règle par provenance ; inverser tests « U0 deviation »
  aclida_argv_ingress_tests.adb:205,:234 ; docs aux 3 sites de définition ; ADR §4) → E (exigences, meta.decision
  A1–A4, ADR §4 ajout B) → G (rebase main, `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u3-ingress-raw
  closing"` par un runner neuf, puis ci-local-fast VPS).
- Rapport prêt-à-merger : section « changements de contrat public à valider » (Pre longueur Derive_Env_Name /
  Resolve_Effective_Name / Decode_Multi_Value ; `Read` Volatile_Function ; `Always_Terminates` sur Read_Environment —
  unité privée), + hit MASKING unique `libs/common/src/posix/aclida-os_ingress.adb` (ADR-0045 §4.1) pour accord humain,
  + liste des signatures publiques nouvelles (A1–A4). Suivi outillage (parent) : pre-review MASKING ne voit pas une
  unité sans aspect SPARK.
- Pièges : commits orchestrateur uniquement `git commit -s -- workflow/utf8-u3` (codeur actif dans le worktree) ;
  relecteur r1 archivé trop tôt une fois (REFUTED → relecteur neuf delta) ; codeurs tentent PRE_REVIEW_ALLOW / dérogation
  → refuser ; vérifier qu'une unité nouvelle a un aspect SPARK explicite.

## 2026-12-05 — session 2 (orchestrateur Opus 5.5, agent 05e15b4e)
- B (Haiku 7be5921b) : f3ea1ea8, 53199941, 5ee26c10 ; signés, arbre propre, aucune baseline ni tools/ touchés (vérifié).
  Gate rapporté vert (cli 3038, prove-unit env_fields/env_reader 0, e2e 0, MASKING = seul corps POSIX).
- O-U3-3 (2026-12-05) : `Aclida.CLI.Env_Fields` (nouveau, déclaré public, seul client = corps root_command) → unité
  privée ; écart non déclaré (rapport B « publiques inchangées »). Renvoyé au même codeur avant revue. Refus B = 0.
  Écarts B acceptés : découpage sur octets `:` (équivalent bornes, ASCII), champs du 2e découpage (délimiteurs
  déclarés) brut dérivé du texte = périmètre D ; `Env_Reader.Read_Raw` + `Raw_Reading` dans unité privée.
- B r1 (Terra c3586534) : SHIPS, 0 finding, sur e0b9583a. Agents B archivés. C lancé (codeur Haiku neuf).
- C (Haiku 42b531c9) : 0dafb6e3..9c60aa19, signés, arbre propre, ni tools/ ni config. Q-U3-C1 → O-U3-4 option B
  (ADR §4 portée A5 : tout argument, chaîne ou typé) ; correctif demandé au même codeur.
- O-U3-4 livré (41b8d6e8, 5f348b2a, 712d2152 ; store via Add_Value_From_Ingress public existant, 0 signature publique).
  O-U3-5 (2026-12-05, application ADR §4) : alias booléen reçu (`yes`, `1`) → brut = octets reçus, texte inchangé
  ("true") ; brut non-ingress = octet pour octet le texte de Get_Value (Boolean_Forms : Representation, pas T'Image) ;
  sélection de Get_Raw_Value (handle) = règle de Get_Value. Invariant interne texte = WF(brut) public → question.
  Renvoyé au codeur 42b531c9. Refus C = 0 (pas encore en revue).
- C : 435d1056 (rendus non-ingress, sélection = première valeur) + Q-U3-C2 (dd6a3a22, Pre'Class public). Avis Astra
  10d85f39 : régression "007"→"7" réelle (5f348b2a) ; option Boolean_Forms déjà brut "yes". O-U3-6 : texte de base =
  main ; brut non-ingress avec chaîne = la chaîne ; rendu seulement défaut typé. Codeur relancé. Seul cas ouvert : env
  booléen traduit (`X=1`) → question humaine (A corrigée vs D), D en place sans réponse. Revue C après correctif.
- A5 (humain lot U3, 2026-12-05 ; ≠ « A5 » de l'ADR) : option A, Pre'Class affaibli (borne de longueur seule), brut
  `X=1` = "1". Envoyé en file au codeur 42b531c9 après O-U3-6. À tracer en E (`meta.decision` A5) et au rapport
  prêt-à-merger (contrat public, décidé).
- C : 9c4045c5 (O-U3-6, tests Test_Provider_Text_Is_The_Received_String, Test_Modular_Default_Raw_Is_Text),
  8ef55bfd (A5, diff .ads = Pre'Class + commentaire seuls), 653347c5 (O-U3-7 : Q-U3-C3 résolue sans API, appel non
  dispatchant `Bool_Enums.Add_Value_From_Ingress (Enumeration_Environment_Variable (Arg), …)` exécute la redéfinition
  privée ; test Test_Env_Alias_Keeps_Received_Octets). Signés, arbre propre. Revue C r1 : Terra 7f024f07 (diff
  a95f4e07..653347c5 -- libs).
- C r1 (Terra 7f024f07) : DO NOT SHIP U3-C-001 P2 (`Rebase` public) → REFUTED (unité privée, ssv.ads:39) → ACCEPTED
  par le même relecteur → SHIPS. Refus C = 0. Agents C archivés.
- C2 découpé (planification orchestrateur) : C2a = Native_Vectors privé SPARK (A2) + `Get_Raw_Values` (argument simple
  + génériques) ; C2b = Extended_Option.Values éléments privés (A4) + getters + Option_Result (provenance).
- C2a (Haiku 4f7b3912) : d47ddead (Native_Vectors privé SPARK sur SPARK.Containers.Formal.Unbounded_Vectors,
  `Empty_Vector` fonction, `MAXIMUM_LENGTH = Positive'Last`, Pre Append), 43b77f50 (`Get_Raw_Values` argument simple
  sans Post de longueur — pas de compte public — + 6 génériques Post longueur/éléments). cli 3066 tests. O-U3-8 :
  écarts acceptés sauf Post d'Append sans préservation → renvoyé (quantificateur borné par Length'Old). À lister au
  rapport : diff public complet de Native_Vectors (A2) et Get_Raw_Values.
- C2a : 86a991fe (Post Append préservation, garde `I <= Length` acceptée). Revue r1 Terra 260dc99a : SHIPS, 0 finding.
  Refus C2a = 0. Agents archivés.

## HANDOFF 2026-12-05 (session 2 → session 3) — lire d'abord
- État : A, B, C, C2a **SHIPS**. **C2b en cours** : codeur Haiku **a16faf83** (srv_tKppX7rQUaTw, workspace
  wks_424fcbf05a3ac94a), lancé par la session 2 → sa notification n'arrivera PAS chez la session 3 : vérifier
  `get_agent_status a16faf83-dd9f-4e95-8ef1-47ee9585f931` + `git log 86a991fe..HEAD`. Packet C2b : A4 (type privé
  d'élément de `Extended_Option.Values`, un index pour brut + texte, pas de composant parallèle), Get_Raw_Value/_At sur
  Extended_Option, surcharge Add_Value avec Raw, Option_Result.Get_Raw_Value + provenance Record_Occurrence /
  Make_Occurrence / To_Option_Result, Get_Option_Chain inchangé. Tout accesseur public nouveau au-delà de la lecture du
  texte → question. Puis revue Terra neuve à l'aveugle (diff 86a991fe..HEAD -- libs).
- Décisions humaines : A1–A4 (session 1), **A5 lot U3** (≠ « A5 » de l'ADR) : Pre'Class `Add_Value_From_Ingress`
  réduit à la borne de longueur. Orchestrateur : O-U3-1, O-U3-2 (session 1), O-U3-3 (Env_Fields privé), O-U3-4 (brut
  base pour tout handle, ADR §4 portée), O-U3-5 (alias → octets reçus ; brut non-ingress = texte Get_Value ; sélection
  = première valeur), O-U3-6 (texte de base = main ; chaîne non-ingress = brut ; rendu seulement défaut typé), O-U3-7
  (Q-U3-C3 sans API : appel non dispatchant de la redéfinition privée), O-U3-8 (écarts C2a acceptés, Append préservation).
- Compteurs de refus : A 2 (Haiku) puis 0 (Sonnet) ; B 0 ; C 0 ; C2a 0 ; C2b 0.
- Ensuite : D (règle par provenance : préfixe non ASCII A-U2-7 option C, champs délimités dont 2e découpage env
  (écart B), raccourcis ; inverser tests « U0 deviation » aclida_argv_ingress_tests.adb:205,:234 ; docs aux 3 sites +
  CHANGELOG ; ADR §4) → E (exigences, meta.decision A1–A5, ADR §4 ajout B) → G (rebase main, runner neuf :
  `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u3-ingress-raw closing"`, puis ci-local-fast VPS).
- Rapport prêt-à-merger, section « changements de contrat public à valider » : Pre longueur Derive_Env_Name /
  Resolve_Effective_Name / Decode_Multi_Value ; `Read` Volatile_Function ; Always_Terminates Read_Environment (unité
  privée) ; **A5 Pre'Class Add_Value_From_Ingress (décidé)** ; nouvelles signatures C (`Get_Raw_Value` Argument_Access +
  `Get_Raw_Value`/`_At` ×5 génériques) ; C2a (Native_Vectors privé SPARK : diff complet, `Empty_Vector` fonction,
  `MAXIMUM_LENGTH`, contrats Append/Element ; `Get_Raw_Values` ×7) ; C2b (type d'élément Values, accesseurs, getters,
  surcharge Add_Value). + MASKING unique corps POSIX pour accord humain. Outillage (parent) : pre-review MASKING ne voit
  pas une unité sans aspect SPARK.
- Pièges : codeurs Haiku déclarent « aucun changement public » à tort (vérifier `grep ^private package` et le diff
  .ads) ; relecteur confond unité privée et API publique (réfuter par fichier:ligne) ; ctx_shell refuse les `;` dans
  une chaîne printf → éditer avec Edit ; commits orchestrateur `git commit -s -- workflow/utf8-u3`.

## Session 3 (2026-12-05)
- C2b codeur a16faf83 arrêté sur Q-U3-6 (élément privé de `Values` illégal en même partie visible, RM 13.14), commit
  b6d2db48 (questions seul), archivé. Avis Astra 1235eaee : option D (paquetage frère `Command.Option_Values`,
  instance de vecteur dédiée à `Values`, instance textuelle gardée pour `Get_Option_Chain`) + P (paramètre `Raw` sur
  `Record_Occurrence`/`Make_Occurrence`, pas de surcharge `Add_Value`). Question consolidée Q-U3-6 bis → parent ;
  réponse attendue = A6. C2b reprend avec un codeur NEUF après A6.
- **O-U3-9** : D avant C2b (D ne touche que la provenance `Argument_Access` via `Native_Value` ; `Extended_Option` /
  `Option_Result` reçoivent le brut par `Mirror`/`Record_Occurrence`, branché en C2b sur la provenance de D).
- D codeur c47b40be : 3b48e2c5 + 6c4b95ac, gate rapporté vert (cli 3071, e2e, pre-review), aucune déclaration .ads
  (vérifié). **O-U3-10** : garde de cohérence de `Native_Value` (`root_command.adb:170-177`, octets candidats ≠ texte →
  brut = texte) conservée : préexistante (b6d2db48), non atteignable par construction, retirer = prouver la provenance
  à travers le parseur (hors SPARK) ; valeur implicite → `No_Origin` (brut = texte, conforme O-U3-5).
- Revue D : r1 Terra 43e6f144 DO NOT SHIP (P2 : pas de test délimiteur multi-octets) → codeur 99ba2249 (test seul,
  bug code réfuté : Split_Delimited en points de code) → r2 Terra 03ac84a4 **SHIPS**. Refus D = 1. Codeur archivé.
- Suite : E (exigences, part A–D) lancé pendant l'attente de A6 ; C2b après A6 (codeur neuf), puis complément E pour
  C2b, puis G.
- **O-U3-10 révisé (parent, 2026-12-05)** : la garde de `Native_Value` (`root_command.adb:170-177`) N'EST PAS une
  décision orchestrateur (règle « SPARK way : pas de code défensif », disposition d'inatteignable = humain). Si la
  couverture de clôture la signale : aucune exemption ; question humaine à 2 options chiffrées (a) retrait de la garde
  avec argument d'inatteignabilité, (b) exemption justifiée. Si un test peut l'atteindre = défaut à corriger. Le packet
  C2b demande d'essayer de l'atteindre. Partie conservée d'O-U3-10 : valeur implicite → brut = texte (O-U3-5).
- **A6 (humain, 2026-12-05, point 2 de Q-U3-6 bis) = P** : paramètre `Raw : String` sur `Record_Occurrence` et
  `Make_Occurrence` ; `Add_Value (Opt, Value)` inchangé (brut = octets du texte) ; pas de surcharge publique. À tracer
  (meta.decision) et au rapport final (contrat public).
- Point 1 de Q-U3-6 bis (élément de `Values`) : non tranché. Essai orchestrateur /tmp/u3-nested : paquet IMBRIQUÉ
  `Option_Values` (type privé + Make/Text/Raw) dans la partie visible, instance Formal.Vectors après lui → gprbuild
  RC 0, gnatprove check RC 0 (seul avertissement Global de `Equal` → `Global => null`), silver level 1 : 145 checks
  prouvés. Recommandation orchestrateur : imbriqué (A4 à la lettre, pas d'unité nouvelle). Réponse attendue = A7.
- E codeur 2705a8ef : 8d5e0b5f f899b05c f1b3a940 175231a5 + (O-U3-11) 3880af4e c3e7dd0f 475d253f 9bf1a9cf ; gate
  vert rapporté (validate-reqs, trace-check, test 3073, pre-review). **O-U3-11** : Q-U3-E1 → (a) `llr_8_parse.61`,
  `llr_17_env.36` ; Q-U3-E2 → LLR `llr_8_parse.62`, `llr_17_env.37`–`.39` ; TAG-GAP gardés : Native_Vectors API,
  instantané seam, seam hors argv, + aide/version avec env trop long et limite de message de conversion (8 lignes).
  Waiver 3.5 supprimé (redondant) → signoff `waiver:3.5` orphelin (humain, rapport final). Plan : `llr_17_env_backlog
  .3–.5` n'existent pas.
- Revue E : r1 Terra c1c79693 DO NOT SHIP (3 P1 : Get_Raw_Values par valeur stockée ; test env citant LLR argv ;
  `.36` « for each reader » faux) → codeur Haiku e26c1523 (71f84a23, a65c0b34, 7cedf587 ; `.40`–`.42`) → r2 Terra
  6cd3c5b0 DO NOT SHIP (P1 `.42` sans repli quand aucun candidat) → **escalade Sonnet** b1ba8bb0 : b5072270 (`.41`,
  `.42`), O-U3-12 (lacune prérequis + détection shell, application A3) efec1554 + 56223785 (`.43`, `.44`, 1 test,
  cli 3074). Refus E = 2 (palier Sonnet : 2 de plus → Opus). Piège : le gate « vert » de e26c1523 était faux (2
  commentaires de 138 colonnes cassaient le build des tests, corrigés en 56223785) → exiger la sortie du compteur de
  tests, pas seulement le RC.
- **A7 (humain)** = paquet imbriqué `Option_Values` (voir questions.md). C2b débloqué (A6 + A7).
- Rapport final, à valider par l'humain : `.40`–`.44` écrivent des comportements livrés en A sans décision humaine
  explicite (locale et détection du shell ignorent une valeur trop longue sans diagnostic).

## HANDOFF 2026-12-05 (session 3 → session 4) — lire d'abord
- HEAD : commit orchestrateur au-dessus de 10bd23e2 (C2b) ; **fichier non commité laissé par le codeur C2b** :
  `libs/cli/tests/src/aclida_argv_ingress_tests.adb` (test `Test_Option_Result_Keeps_Octets_From_Argv`, ni compilé ni
  exécuté) — à reprendre par le prochain codeur C2b (pas par l'orchestrateur).
- État sous-lots : A, B, C, C2a, D **SHIPS** ; E en correction (3 refus) ; C2b bloqué sur la preuve ; G à faire.
- **C2b** (codeur Haiku 4d75d6ee, inactif, contexte lourd → préférer un codeur NEUF) : 3c16f383 (A7 + A6 + A1 codés ;
  build dev/release 0, test 3078/3078, e2e 0) ; `prove-unit command-options` ROUGE : `command-options.ads:191:04: access
  to incomplete or private type which needs an invariant check is not yet supported` (le codeur a mis dans
  `Stored_Value` un `Raw_Value : Native_Vectors.Vector` + `Type_Invariant Length = 1`) ; `prove-unit context` sans
  résultat ; pre-review non lancé. Question du codeur Q-U3-C2b-1 (questions.md:592) : (a) `Stored_Value (<>)`
  discriminé + conteneur indéfini (change encore `Values`, 2–3 j) ; (b) `Option_Values` en SPARK Off (humain).
  **Avis orchestrateur session 3 (non tranché, à faire)** : NE PAS remonter tel quel à l'humain : c'est un choix de
  représentation PRIVÉE. Piste : `Raw` stocké dans un holder défini SPARK sans invariant, comme le brut des arguments
  au sous-lot C (`aclida-cli-stored_string_vectors.ads` ~:105 `Rebase`, Post `Result = Item and 'First = 1`), ou
  `String_Type` si capable d'octets arbitraires ; l'essai /tmp/u3-nested (tableau borné, 145 checks prouvés) prouve
  que la forme sans invariant passe, mais un tableau borné alimenté par l'appelant est interdit (AoRTE). Faire
  confirmer par Astra (high, lecture seule) en 1 avis, puis codeur neuf (Haiku) : représentation privée, gate complet
  dont prove-unit command-options ET context (NEW = 0 vs tools/proof_baseline/cli.txt ; avant : 6 non prouvés dans
  command-options.adb), test argv non commité, pre-review BASE=87fa9090. Exiger la ligne de total des tests.
  Écart du codeur à juger en revue : `Mirror` local a `Raw : String := ""` par défaut (flags/bare) — vérifier que
  brut vide ≠ « octets du texte » pour un flag ("true") ; garde `Native_Value` : codeur n'a pas tenté de l'atteindre
  (raisonnement seulement) → redemander.
  Déclarations publiques C2b (rapport final) : `Command.Options.Option_Values` (Stored_Value privé, Text, Raw, Make,
  Equal Global null), `Stored_Value_Vectors`/`Stored_Value_Vector`, type de `Extended_Option.Values`,
  `Get_Raw_Value`/`_At` (Extended_Option), `Raw` sur `Make_Occurrence` et `Context.Record_Occurrence`,
  `Context.Get_Raw_Value (Option_Result)` ; champ privé `Raw_Value` d'`Option_Result` + invariant.
- **E** : r3 Terra baacd2df DO NOT SHIP (P1 : citations `--@covers` de `.41`–`.44` excèdent les tests : `.41` repli
  premier backend non testé dans Root_Command, `.42` Detect_Locale non testé, `.43` prédicats/absence de diagnostic
  non testés, `.44` lecture live/erreur Root_Command non testées). Refus E = 3 (1 sur Sonnet ; 1 de plus → Opus 5.5
  neuf ; puis 2 → parent). Correctif à lancer APRÈS C2b (un seul écrivain) par le codeur Sonnet b1ba8bb0 (inactif,
  son propre travail) : couverture en 2 couches (tests Env_Text « trop long = vide/absent » + tests aval avec variable
  vide/absente qui vérifient le comportement final ; ajouter ceux qui manquent) + argument d'équivalence dans la
  justification de chaque LLR. Poser ce cadre DÈS le packet du relecteur r4 (une valeur > 128 Kio est impossible sous
  Linux, limite ~700 Mo : l'aval ne se teste qu'avec vide/absent).
- Ensuite : complément E pour C2b (exigences des miroirs Extended_Option/Option_Result, meta.decision A1/A6/A7) → G
  (rebase main, runner neuf : `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u3-ingress-raw closing"`,
  puis ci-local-fast VPS ; ratchets preuve cli+common NEW=0 et couverture ; rouges connus booleans.adb 20→22,
  boolean_forms.adb 0→10).
- Compteurs de refus : A 2, B 0, C 0, C2a 0, C2b 0, D 1, E 3.
- Décisions : A6 = P, A7 = imbriqué (humain) ; O-U3-9 (D avant C2b), O-U3-10 révisé (garde Native_Value = humain si
  couverture la signale, 2 options chiffrées), O-U3-11 (LLR `.61`, `.62`, `.36`–`.39`), O-U3-12 (`.43`, `.44`).
  Prochaines : A8, O-U3-13.
- Rapport final « contrat public / à valider » : session 2 (ci-dessus) + A6, A7, déclarations C2b ; signoff orphelin
  `waiver:3.5` (signoffs.yaml:17-19) ; `.40`–`.44` ; garde `Native_Value` ; MASKING corps POSIX.
- Pièges session 3 : gate Haiku « vert » faux (build des tests cassé) → exiger total des tests ; écrire dans workflow/
  pendant qu'un codeur tourne fait échouer son pre-review (arbre sale) → écrire seulement entre deux codeurs ;
  relecteurs E trouvent un nouveau bord à chaque round → cadre de couverture dans le packet r1.

## Session 4 (2026-12-05)
- Avis Astra 1ed44844 (high) : représentation privée de `Stored_Value` sans invariant = brut dans un type défini
  à longueur variable (`Unbounded_String`, essai /tmp/u3-astra-stored : 123 checks, 0 non prouvé, instance
  Formal.Vectors incluse) ; `Dynamic_Predicate` accepté aussi (117 checks) mais inutile.
- **O-U3-13** : brut de `Stored_Value` stocké dans un `String_Type` (règle projet : données stockées en String_Type,
  précédent sous-lot C), repli `Unbounded_String` seulement si String_Type ne prouve pas `Raw (Make (T, R)) = R` /
  `'First = 1` (justifier) ; pas d'invariant ; API A7 inchangée → pas de question humaine. Codeur C2b neuf.
- **O-U3-13 corrigé (parent 49ac91b2)** : repli `Unbounded_String` RETIRÉ (règle projet : String_Type obligatoire pour
  les données stockées). Échec de preuve en String_Type → question humaine, pas de repli orchestrateur.
- Codeur C2b Haiku 0b2e8a82 (inactif) : Stored_Value = Text_Value + Raw_Value en String_Type, sans invariant →
  erreur « invariant check not yet supported » levée ; MAIS `command-options.ads:168:56: medium: postcondition might
  fail, cannot prove Raw (Make'Result) = Octets [provers reached step limit]` (contrat anystrings de To_String_Type :
  Length seulement). Rien commité ; 4 fichiers modifiés dans l'arbre (command-options.ads/.adb, root_command.adb,
  aclida_argv_ingress_tests.adb) ; gate partiel vert : build dev/release 0, cli 3080/3080, e2e 0, prove context 0,
  prove command-options 6 baseline + 1 NEW (:168:56). Mirror corrigé (flag → "true"/"false", test OK). Garde
  Native_Value : argv `--name=<C3 28>` et `--name <C3 28>` n'atteignent pas `return Text` ; branche longueur >
  MAX_INPUT_LENGTH inatteignable (ingress ≤ MAX/3, `aclida-cli-ingress.ads:20`) ; garde conservée, test retiré.
  Question Q-U3-C2b-2 posée (questions.md). Reprise : codeur 0b2e8a82 (son propre travail) après réponse A8.
- A8 (contrat aller-retour dans anystrings, worktree dédié) et A9 (pas de WIP ; C2b puis E) : questions.md. Plan
  anystring envoyé au parent avant tout lancement ; prochaine O-U3-14.

## ⚠ SYMLINK anystring re-pointé (A8) — À RESTAURER
- Date : 2026-12-05 ~18:00 (session 4). Lien : `/home/heziode/.paseo/worktrees/2sulhz1d/anystring` (résolu par les pins
  `{ path = "../../../anystring" }` de tous les worktrees de 2sulhz1d).
- Ancienne cible : `/home/heziode/workspaces/anystring` (checkout partagé, 914f551 détaché, intact).
- Nouvelle cible : `/home/heziode/.paseo/worktrees/2sulhz1d/anystring-u3-a8` (branche feat/octet-round-trip, cd06b17 =
  914f551 + Post aller-retour octets ; SHIPS r1 Terra 94b4ff8b ; non poussé).
- Vérif avant : list_agents → aucun agent running hors orchestrateur ; aucun build/prove/alr ; seuls des serveurs MCP
  inactifs ont leur cwd dans lot3b-shortcuts, lot3b-t0-coverage, anystring-pin-d13a3ef (snowy-bullfrog : rien).
- Restauration (dès le bump du pin, ou abandon de A8) :
  `ln -sfn /home/heziode/workspaces/anystring /home/heziode/.paseo/worktrees/2sulhz1d/anystring`
- A8 anystring : codeur ea0e97b9 (cd06b17 ; prove standard 591→594 checks 0 non prouvé ; 5/5 backends, 143/143) ;
  relecteur r1 Terra 94b4ff8b SHIPS (0 finding). Push/merge anystring, checkouts partagés local/tour/VPS : parent.
- **alire.lock aussi re-pointés (A8)** : les 44 alire.lock (non suivis) du worktree U3 résolvaient le chemin RÉEL de
  l'ancienne cible (Astra 05c63f3f, empreinte ALI) → `workspaces/anystring"` remplacé par
  `.paseo/worktrees/2sulhz1d/anystring-u3-a8"`. Restauration avec le lien :
  `cd /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u3 && grep -rl 'anystring-u3-a8"' --include=alire.lock . | xargs sed -i 's#\.paseo/worktrees/2sulhz1d/anystring-u3-a8"#workspaces/anystring"#'`
  (après bump du pin : plutôt viser le checkout partagé au nouveau commit).

## Consignes parent (session 4)
- **TOUR pc-amd-wsl ÉTEINTE** (WSL arrêté par l'humain, 2026-12-05) : rien dessus (ni remote-gate, ni ssh, ni agent
  srv_0e8e6ZZD7Xzm). Sous-lots en local. Au gate G : S'ARRÊTER et rapporter au parent (tour revenue ou repli
  `gmake local-gate` : décision du parent, pas de l'orchestrateur). VPS paseo-agents dispo pour ci-local-fast.
- Packets codeurs : « jamais de run_in_background ni de `&` ; toute commande longue au premier plan avec timeout
  explicite ».

## Incident 2026-12-05 — codeur C2b 0b2e8a82 ARCHIVÉ
- Après la correction des alire.lock, `prove-unit command-options` ne termine pas : un alt-ergo `--steps-bound 11200`
  bloqué > 28 min sur le VC `…commandmnoptions-T-defqtvc.psmt2` (copie /tmp/u3-vc-hang/) ; run tué par l'orchestrateur.
- Le codeur avait lancé la preuve en TÂCHE DE FOND de shell (`b1mih7jlk`) : elle a redémarré après l'ordre d'arrêt
  (tuée : gmake, alr, gnatprove, gprbuild + 8 gcc orphelins). Violation de règle → archivé sur ordre du parent ; ps :
  plus aucun processus. ALI de preuve : `D string_types.ads 20261205174043` (= cd06b17, lu).
- Arbre : 4 fichiers C2b non commités (command-options.ads/.adb — Stored_Value String_Type sans invariant, Post
  `Text_Octets'Result = To_UTF_8 (Text)` ; root_command.adb — Mirror sans défaut ; aclida_argv_ingress_tests.adb).
  Gate partiel du codeur : build dev/release 0, cli 3080/3080, e2e 0 ; prove command-options/context non faits.
- Diagnostic Astra b9e377ab en cours (VC alt-ergo) ; ensuite codeur Haiku NEUF, git diff en entrée du packet.
- Diagnostic Astra b9e377ab : VC bloqué = Post `Result.Kind = Flag_Negatable` de `Make_Negatable_Flag`
  (command-options.ads:271:14) ; alt-ergo boucle sans incrémenter ses pas (cvc5/z3 terminent) ; remède privé testé :
  déplacer `Opt.Kind := Flag_Negatable;` (adb:123) juste avant `return Opt` → l'unité termine ; reste 3 diags sur le
  rebasage de `Text_Octets` (:42). Astra proposait `Ada.Strings.Unbounded.To_String (Text)` dans Text_Octets
  (6 non prouvés baseline, NEW = 0) — écarté (règle String_Type / abstraction anystrings).
- **O-U3-14** : borne `'First = 1` ajoutée au contrat `To_UTF_8` d'anystring (même worktree A8, codeur ea0e97b9,
  nouveau commit, revue r2) ; côté Aclida `Text_Octets` rend `To_UTF_8 (Text)` sans rebasage + déplacement de
  l'affectation `Kind` ; codeur C2b Haiku NEUF ensuite (git diff des 4 fichiers en entrée).
- **C2b SHIPS** (r2 Terra dd982081) : commits d20d4ab2 + e8b26a3b (codeur Haiku 00054442) ; runner 0e3074b3 :
  test RC 0 (cli 3080/3080), e2e RC 0, prove-unit command-options RC 0 = 6 non prouvés baseline (490, 505, 522, 570,
  574, 599), NEW 0 ; context 0 (r2). r1 7e229f23 DO NOT SHIP procédural (oracle non obtenu, verrou) non compté
  (parent). Garde `Native_Value` : 1er repli (`root_command.adb:158`, sans origine / texte vide) atteint
  (`Test_Shortcut_Literal_Is_Text`, aclida_argv_ingress_tests.adb:305) → retiré de la liste humaine ; 2e repli
  (`:176`, candidat non équivalent ou trop long) SANS test (P2 r2) → tâche « garde » : codeur neuf tente de
  l'atteindre ; sinon question humaine (retrait argumenté / exemption). `gnatprove.out` cumul 14 non prouvés projet
  vs 6 unité : à trancher par prove-diff au gate G.
- **Règle (parent)** : aucun essai à grosse allocation (centaines de Mo) sur dev (16 Gio partagés, OOM) ; cas de bord
  de longueur UNIQUEMENT par limite injectée (`Run_With_Limit`, petite limite d'Env_Text). Dans chaque packet.
- Garde `Native_Value` :176 : codeur c115167b (25 argv, non atteint ; par calcul atteignable par longueur, 2 OOM) ;
  Astra adcf938f : contre-exemple court `2D 3D 80` (`-=`+`80`, lexer.adb:410, Assign_Locations :613 → élément entier)
  → défaut de provenance (règle A1/ADR §4) à corriger sans question. Q-U3-NV-1 → **A10 = option 1** (questions.md).
- E r3 : Sonnet b1ba8bb0 → 0ee1f38d (validate-reqs, trace-check, build, test 3083, pre-review : RC 0 ; 3 tests aval
  ajoutés ; `meta.equivalence` .41–.44 ; limite .42 : cache de Detect_Locale, test sur env de démarrage seulement).
  Revue r4 Terra neuve. Suivant : codeur localisation `-=` (neuf) → sous-lot A10 → complément E (C2b, A8, A10) → G
  (STOP avant, tour éteinte).

## HANDOFF 2026-12-06 (session 4 → session 5) — lire d'abord
- HEAD : commit orchestrateur au-dessus de 465ffb2a ; arbre propre ; AUCUN agent en vol (f2fd6382 archivé, sans
  processus résiduel). Tour pc-amd-wsl ÉTEINTE (voir « Consignes parent ») ; VPS dispo pour ci-local-fast.
- **SYMLINK + alire.lock anystring re-pointés vers anystring-u3-a8** (sections ci-dessus, commandes de restauration).
  anystring feat/octet-round-trip : cd06b17 + f824ed8, SHIPS r1 94b4ff8b + r2 e6aa817a, NON poussé ;
  `run_all_backends.sh` à relancer par un runner (r2 n'a pas pu) avant la demande de push (parent → humain).
- État sous-lots : A, B, C, C2a, C2b, D SHIPS. E : 4 refus → **Opus 5.5 neuf** (2 refus d'Opus → parent).
  Localisation `-=` : 465ffb2a (codeur Haiku f2fd6382) — à REVOIR. A10 : à faire. Complément E : à faire. G : STOP.
- **Localisation `-=`** (défaut confirmé par test : avant fix 3084 tests, 1 FAIL `aclida_argv_ingress_tests.adb:571`) :
  `Assign_Locations` (lexer.adb ~:613) : jeton valeur seul plus court que l'élément → tranche suffixe ; tests `-=`+80 et
  `-=`+`a`+80 (TAG-GAP localisation). Gate codeur : build dev/release 0, test 3085/3085 (RC non capturé, détachement
  lean-ctx), e2e 0, prove-unit lexer RC 0 (« all proved », 1er RC perdu ; 2 `unused assignment` lignes 267/469
  antérieurs, hors baseline — à vérifier), prove-diff non lancé (exige prove complet), pre-review 0.
  Prochaine action : relecteur Terra neuf r1 (diff 0cf6181f..465ffb2a, règle ADR §4/A1) + runner Haiku neuf pour les RC
  (`gmake test`, prove-unit lexer ; journal + `RC=`), en parallèle (lecture seule pour le relecteur).
- **E r4** (Terra 41d7c182, DO NOT SHIP) : P1 LLR `llr_17_env.41`–`.44` (llr_17_env.yaml:860-913) raffinent un parent
  `hlr_6_cli_env_config.6` (hlr yaml:103) qui ne parle pas de limite d'ingress ; P2 `.42` a deux « shall » (RS.3,
  W-RS3). Packet Opus : re-parenter vers la HLR qui porte la limite d'ingress (A3, sous-lot A) avec meta.decision ;
  si aucune → STOP `QUESTION:` (texte HLR + feuille CONOPS proposés) ; scinder `.42` + citations ; gate validate-reqs
  sans W-RS3, trace-check, build, test (total), pre-review ; règles packets (ci-dessous). Après la revue de la
  localisation (un seul écrivain).
- **A10** (option 1, questions.md) : sous-lot dédié, codeur neuf : lemmes `Aclida.OS_Ingress_Decoding` (décoder entre
  deux frontières `Octets_Before` = tranche du texte décodé), indices de tranche AoRTE, sans Assume/Annotate ;
  `Native_Value` rend toujours `Candidate`, lignes 169-176 retirées ; API + seuil A3 inchangés ; preuve qui bute →
  message GNATprove exact, escalade normale ; tests de longueur par limite injectée.
- **Complément E** : exigences des miroirs C2b (Extended_Option/Option_Result, meta.decision A1/A6/A7/A8), localisation,
  A10 ; rattacher les tags `TAG-GAP C2b` et `TAG-GAP localisation`.
- **Règles packets codeurs** : Serena ; jamais run_in_background ni `&` ; commandes longues au premier plan, `timeout`
  explicite, `flock /tmp/aclida-heavy.lock`, `env -u COLORFGBG` ; si lean-ctx détache : attendre et relever `RC=` dans
  un journal (deux codeurs ont perdu leurs RC) ; aucune grosse allocation (limite injectée) ; ligne de total exigée.
- Compteurs de refus : A 2, B 0, C 0, C2a 0, C2b 0 (r1 procédural non compté), D 1, E 4, anystring-A8 0,
  localisation 0. Décisions : A8 (contrat anystring), A9 (pas de WIP), A10 ; O-U3-13 (corrigé : pas d'Unbounded),
  O-U3-14 (borne 'First anystring + Kind déplacé). Prochaines : A11, O-U3-15.
- Rapport final « prêt à merger » (en plus de la liste du parent) : A8 diff anystring + bump pin
  (tools/ci/siblings.txt seulement ; CLAUDE.md local = parent) ; garde Native_Value retirée par A10 ; localisation
  `-=` ; `gnatprove.out` cumul 14 vs 6 → prove-diff au gate G.

## Session 5 (2026-12-06)
- Localisation `-=` 465ffb2a : **SHIPS r1** (Terra b3ee4a92, 0 finding ; Serena non exposé côté Codex).
- En vol : runner Haiku 3bdd5357 (gmake test + prove lexer + statut « unused assignment » lexer:267/:469, absents de
  tools/proof_baseline/cli.txt) ; E r5 Opus 5.5 d54ebdcc (re-parentage .41–.44 vers HLR A3, scission .42).
- Runner 3bdd5357 (HEAD a8982c0d) : gmake test RC 0 (cli 3085, docgen 312, style 183, reflow 87, common 144,
  terminal 37 ; 0 échec) ; prove-unit lexer RC 0, 31 checks non prouvés (comparaison baseline au gate G via
  prove-diff). « unused assignment » 267/469 : antérieurs à la base (blame 8ee452bde, 62738207f), warnings jamais
  comparés par prove_findings.sh:87-104 → hors périmètre. **Localisation `-=` close.**
- A11 = A (questions.md) → Opus d54ebdcc E r5 en cours ; puis Terra r6 neuf ; puis A10.
  ⚠ lexer : 31 findings en prove-unit vs 28 entrées baseline — à trancher par prove-diff CRATE=cli au gate G (modes différents possibles).
- E r5 Opus d54ebdcc : a5528f39 (A11 : 2 HLR, re-parentage, scission .42→.42/.45) + e9e79955 (O-U3-15 : .41
  reformulée sans « absent », comportement inchangé). Gate : validate-reqs/trace-check/build/test 0 (cli 3085) ;
  pre-review 2 = MASKING connu seul.
- **E r6 Terra fb587bd9 : DO NOT SHIP** (refus Opus 1/2 ; E total 5). P1 : llr_17_env.35 (:769) impose le texte
  Algorithm R sans borne → contredit hlr_6.7. Correctif : borner .35 « at most the ingress limit in octets » + A11, sans
  re-parenter. À confier à Opus d54ebdcc APRÈS A10 (un seul écrivain), puis Terra r7 neuf.
- O-U3-15 : reformulation .41 acceptée (orchestrateur).
- En vol : codeur A10 Haiku 891b272b (seul écrivain) ; runner lexer base-vs-HEAD 8e98a5f8 (worktree jetable).
- Lexer base 43c95630 vs HEAD (runner 8e98a5f8, prove-unit même mode, cache copié) : 31 = 31, NEW 0, GONE 0 → écart
  « 31 vs 28 » NON imputable à U3 (comptage baseline : 27 .adb + 4 .ads ; écart de format suffixe « step limit »,
  sans effet U3). RC base non capturé (journal : « all proved », 0 error). Journaux /tmp/u3-lexer-base/.
- A10 : codeur 891b272b STOP sans commit — Native_Value hors SPARK (gnatprove.out:696/:1418). Avis Astra 22324d35 :
  option (a) Raw_Slice privé prouvé. Question Q-U3-A10-1 (questions.md, 3fb9341f) → A12 attendue.
- E : 19f0e684 (borne .35 + llr_8_parse.57). **r7 Terra 3d20dac3 : DO NOT SHIP** (refus Opus 2/2, E total 6) : P1
  llr_17_env.44 (:913) « read … as empty » contredit hlr_6.7 ; correctif proposé « use no text from it and proceed as
  for an empty candidate » (comportement/tests inchangés, analogue O-U3-15). Règle : 2 refus Opus → retour parent.
- **A12 = (b)** (questions.md) : A10 en 2 étapes — (1) Raw_Slice + retrait repli ; (2) Native_Value SPARK On.
  Compteurs : A10-1 0, A10-2 0. E : attente décision parent (r7 P1 .44, refus Opus 2/2).
- 2026-12-06 parent : **tour pc-amd-wsl de nouveau dispo** (32 cœurs, 47 Gio ; clone aclida-next @43c95630,
  anystring partagé @914f551). Usage : G + runs lourds (prove complet) via `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl …"`.
  Prérequis G : push anystring (cd06b17+f824ed8) + MAJ checkouts partagés local/tour/VPS + bump tools/ci/siblings.txt
  → demande au parent (accord humain) quand A12 et E SHIPS : diff exact + run_all_backends relancé par runner.
- En vol : A10-1 codeur Haiku 0c86f603 (seul écrivain). E : attente décision parent (i Opus / ii orchestrateur).
- A10-1 codeur 0c86f603 : STOP spec (Post décodage inexprimable : To_Well_Formed sans contrat structurel ; lemme
  dans la spec publique de Substitution sinon). Avis Astra df195608 : décodeur canonique + pas + lemmes dans un
  **enfant privé direct d'Aclida** (visible des corps de Substitution et d'OS_Ingress_Decoding) ; To_Well_Formed
  (corps) et l'ingress délèguent ; Post de Raw_Slice exprimée sur ce décodeur ; 3-5 j ; octets seuls = affaiblit A12.
- **O-U3-16** (orchestrateur) : voie Astra retenue — aucune spec publique touchée, signature Raw_Slice d'A12 intacte,
  comportement de To_Well_Formed inchangé. Si un lemme doit apparaître dans une spec publique → question humaine.
- A10-1 v2 codeur f9ebffe5 : STOP avant tentative (lemmes UTF-8 en partie privée d'aclida-utf_8.ads invisibles d'un
  enfant privé d'Aclida ; modèle de décodage ~300 l.). **O-U3-17** (orchestrateur) : (b) déplacer ces 7 lemmes vers un
  enfant privé frère (partie privée = pas d'API cliente) ; découpage 1a relocation → 1b modèle Decode + L1-L4 →
  1c Raw_Slice + tests → 1d Native_Value sans repli, un commit par étape ; boucle ghost à invariants linéaires (pas de
  Post récursive, cf. mémoire step budget) ; tentative de preuve obligatoire avant tout STOP (message exact).
- A10-1a 2b7471b1 (relocation lemmes → Aclida.UTF_8_Lemmas) : gate codeur 10×RC=0 (prove-unit ×5 0 finding,
  prove-diff common 0 NEW, build dev/rel, test cli 3085) ; **SHIPS r1** (Terra 79ae707b, 0 finding).
- En vol : f9ebffe5 sur 1b (Emit_Rest approuvé, repli lockstep) → 1c → 1d.
- A10-1b : Haiku f9ebffe5 bute après 3 tentatives (23 VCs « step limit » : Pieces récursif + égalités de chaînes à
  bornes arbitraires ; overflow S'First+…). WIP /tmp/u3-a10-1b/wip/. Pas de hausse de --steps (budget fixe, leçon
  mémoire). **Escalade Sonnet 5.5 neuf a19e1609** sur 1b→1d (bornes normalisées, invariants linéaires, pas de
  récursion ghost). Compteur A10-1 : blocage Haiku 1 (prochain niveau Opus si Sonnet bute 2×).
- **A13 = (i)** (questions.md) : .44 par Opus d54ebdcc après A12 étape 1, puis Terra r8 ; refus r8 → parent.
  Voie A12 actuelle = privée (O-U3-16/17), aucune spec publique ; prochaine question humaine éventuelle = A14.
- Réponses au parent (2026-12-06) : (1) Sonnet a19e1609 d'emblée = EXCEPTION orchestrateur (blocage de preuve Haiku
  après 3 tentatives lu comme palier d'escalade A10, pas 2 DO NOT SHIP) ; (2) un seul décodeur : corps de
  To_Well_Formed délègue à Decode (spec publique intacte), Post publiques reprouvées, test corpus ; à faire vérifier
  par le relecteur.
- A10-1b Sonnet a19e1609 : BUTE (4 architectures, rien commité, arbre propre). WIP /tmp/u3-a10-1s/wip/ (13 fichiers,
  README). Restes « step limit » : Walk_Model 16, Well_Formed_Step 3, Well_Formed_Text 2, Well_Formed_Slice 1.
  ⚠ Coût run-time : -gnata partout → ghost exécuté ; Boundaries non-ghost (~1 Mio / 128 Kio d'argument), replay
  O(n²) → incompatible avec Argv_Limit 715 Mo / pas de grosse allocation. Maximal_Subpart_Length déplacé (Post faible).
  Compteur A10-1 : Haiku bloqué 1, Sonnet bloqué 1. Avis Astra demandé avant question A14.
- WIP A12 (Sonnet + Haiku) sauvegardé hors /tmp : branche locale **wip/u3-a12-raw-slice** @e278ad21 (sources en libs/common/src, README + logs p27 + wip Haiku sous workflow/utf8-u3/wip-a12/). Jamais mergée dans le lot.

## HANDOFF 2026-12-06 03:00 CET (session 5 → session 6) — lire d'abord
- HEAD : commit orchestrateur au-dessus de 7b77868c ; arbre propre au lancement des agents en vol.
- **En vol** (srv_tKppX7rQUaTw) :
  - **Opus 7e63b5aa — A14(d)**, SEUL écrivain. **Début 2026-12-06 02:55 CET, échéance 2026-12-08 02:55 CET.** Règle
    de bascule (humaine) : preuve du décodage pas verte à l'échéance OU blocage avéré avant (3 tentatives sans progrès,
    message GNATprove exact) → (b) Post octets seuls (bornes + copie exacte), décodage testé, SANS nouvelle question ;
    signaler la bascule au parent. A15 : Ghost => Ignore local autorisé. Livrables : Raw_Slice, Native_Value sans
    repli, tests ; étape 2 (Native_Value SPARK) ensuite seulement si (d) réussi.
  - **Terra 85de1932 — E r8** (lecture seule) sur a5528f39..7b77868c. Refus r8 → retour parent avec l'état (A13).
- Compteurs : E 6 refus (Opus 2/2 + exception A13 pour .44) ; A10-1 : Haiku bloqué 1, Sonnet bloqué 1, Opus en cours
  (tentative bornée, pas d'échelle au-delà : bascule (b)). Localisation `-=` close. A10-1a SHIPS.
- Décisions session 5 : A11 (HLR ingress), A12 (b : Raw_Slice + Native_Value SPARK), A13 (.44 par Opus), A14 (d),
  A15 (Ghost Ignore local) ; O-U3-15 (.41), O-U3-16 (décodeur privé unique), O-U3-17 (lemmes → Aclida.UTF_8_Lemmas,
  découpage 1a-1d). Exception assumée : Sonnet d'emblée sur blocage de preuve Haiku (notes ci-dessus).
- WIP : branche locale wip/u3-a12-raw-slice @e278ad21 (jamais mergée).
- Tour pc-amd-wsl DISPO (gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl …") pour prove complet (prove-diff CRATE=cli)
  et G. Prérequis G : push anystring cd06b17+f824ed8 + MAJ checkouts partagés + bump tools/ci/siblings.txt → demande
  au parent (diff exact + run_all_backends relancé par runner) quand A12 et E SHIPS.
- Prochaines actions : (1) verdict r8 → si SHIPS, complément E (exigences miroirs C2b, localisation, A10/A12, tags
  TAG-GAP) après la livraison Opus (un seul écrivain) ; (2) livraison Opus → relecteur Terra neuf (vérifier : un seul
  décodeur, aucune allocation proportionnelle, Ghost Ignore local seulement) + runner ; (3) étape 2 Native_Value SPARK
  si (d) ; (4) demande anystring ; (5) G sur la tour. Rapport « prêt à merger » : liste du parent + A8 + Raw_Slice/A12.
- Rouges connus hors périmètre : couverture booleans.adb 20→22, boolean_forms.adb 0→10. Lexer : 31 findings = base.
- Symlink + alire.lock anystring re-pointés vers anystring-u3-a8 : voir HANDOFF session 4 pour la restauration.

## Session 6 (2026-12-06) — journal

### 2026-12-06 ~03:05 CET — E r8 = SHIPS
- Relecteur : Terra 85de1932-32f7-4f10-a4f5-9a8358a16f62, plage a5528f39..7b77868c. Aucun P0/P1. Sous-lot E → SHIPS
  (compteur E : 6 refus puis SHIPS au r8).
- P3 confirmé, à intégrer au complément E (après Opus) : trois commentaires de test disent encore « read as absent/empty »
  - libs/cli/tests/src/aclida_completion_runtime_tests.adb:435
  - libs/cli/tests/src/aclida_cli_prerequisites_tests.adb:577
  - libs/cli/tests/src/aclida_shell_backend_tests.adb:1186
  Reformulation : « no text is used; fallback proceeds as for absent/empty ». Assertions inchangées.
  (chemins confirmés par le rapport Terra : libs/cli/tests/src/)
- Rapport direct Terra reçu : delta revu 0b109989..7b77868c (a5528f39, e9e79955, 19f0e684, 7b77868c) + diff
  requirements/ depuis la base 43c95630 ; aucun build/test (consigne) ; questions : aucune.
### 2026-12-06 — Opus A14(d) : tâche de fond
- Opus a lancé `prove.sh common -- -f` en tâche de fond (sous flock + timeout 3500, mémoire OK). Parent : run non
  interrompu ; steer envoyé « plus de tâche de fond, premier plan + timeout ». Récidive → archivage + agent neuf
  depuis l'état commité (comme le codeur C2b). Commits à ce stade : ef4d840e, 845ff40e.

### 2026-12-06 — Livraison Opus A14(d) : SUCCÈS (pas de bascule b)
- Commits ef4d840e, 845ff40e, b8dcc5e1 (style, touche aussi utf_8_lemmas.ads + sparklib_bridge.adb). Vérifié : -s,
  pas de trailer IA, arbre propre, aucun process, baselines intactes. RC rapportés : prove-unit 11 unités 0 ; build 0 ;
  test 0 (cli 3085, common 147) ; release build 0 ; e2e 0 (36) ; pre-review 2 (MASKING posix seul) ; prove-diff common 2.
- prove-diff common : 42 NEW E0006 dans aclida-os_ingress.ads (fonctions non Volatile_Function, OS_State
  Async_Writers). Opus dit « préexistant » : FAUX vs main — le fichier est créé par U3 (d7798c77, sous-lot A), absent de
  main et de 43c95630. → à corriger pour NEW = 0. Décision O-U3-18 en cours (avis Astra e25a4ced-4328-4908-92b0-0e271d8520dc).
- Cache VC .proof-cache/common/vc non fiable (résultats périmés) : gate de clôture avec PROOF_CACHE=off -f.
- Commentaire périmé spec publique aclida-utf_8-substitution.ads:26-27 (UTF_8_Storage) : commentaire seul, pas d'API →
  à corriger dans le complément (à confirmer au parent).
- O-U3-18 (orchestrateur, avis Astra e25a4ced) : scinder l'état — OS_State (env, Async_Writers) inchangé ;
  Argument_State (External => Async_Readers, Initializes) pour les 6 fonctions Argument_* ; signatures/Pre/Post
  inchangées ; Volatile_Function rejeté (contrats existants deviendraient illégaux). Pas de révision ADR (précise « Seam »).
  Codeur Haiku 3781d9e7-8f68-423b-ba8a-f551913a2671.
- A12 étape 2 (Native_Value SPARK_Mode On) NON faite (root_command.adb sans pragma SPARK_Mode) → tâche suivante.
- O-U3-19 : correction du commentaire aclida-utf_8-substitution.ads:26-27 = pas un changement d'API, dans le complément.
- A14 r1 Terra 42cca190 : DO NOT SHIP sur P1 « Ghost => Ignore en production » → RÉFUTÉ (packet plus strict que A15 ;
  précédent case_mapping.ads:38). Parent : réfutation acceptée, refus NON compté. Post => Ignore (Post de Raw_Slice citant
  du ghost ignoré) = conséquence légale de A15, couvert. Rapport final : section « politiques d'assertion locales » listant
  chaque site (git grep Assertion_Policy sur le diff). Packet r2 : A15 mot pour mot + ce point.
- Revue Terra neuve r1 : 42cca190-eeb5-4691-85b1-a3319c3f9626 (6df4db90..b8dcc5e1).
- prove-diff CRATE=cli non lancé → runner tour.

- Complément E (après Opus) = exigences miroirs C2b + localisation + A10/A12 + tags TAG-GAP + ce P3.

### 2026-12-06 — O-U3-18 commité, A16 posée
- 5f353505 (Haiku 3781d9e7) : Argument_State séparé ; 42 E0006 disparus ; prove common -f RC 0 ; prove-diff common RC 2
  (2 NEW « needs to be a constituent », SPARK RM 7.2.6(3), préexistant à la scission) ; build/test RC 0.
- Q-U3-A16 posée (option A recommandée : enfant public Aclida.OS_State sans opération).
- Prochain : A12 étape 2 (Native_Value SPARK_Mode On, Haiku neuf, escalade normale) ; puis Terra r2 6df4db90..HEAD
  (A15 mot pour mot + Post => Ignore) ; puis complément E (miroirs C2b, localisation, A10/A12, TAG-GAP, P3 r8,
  commentaire substitution.ads:26-27) ; runner gate PROOF_CACHE=off + prove-diff cli tour.

### 2026-12-06 — session 6 (suite) : étape 2 A12, complément E, outillage trace
- f2f0f4db (Haiku ad538514) : Native_Value SPARK_Mode On, Global null, Pre = lien lexer (TESTÉ, A12), Post 'First=1 ;
  gnatprove.out:697 proved (10 checks) ; test 3085. Text passé en paramètre (To_UTF_8 non SPARK).
- Revue r2 (Terra a4f8aa5b) sur 6df4db90..f2f0f4db : DO NOT SHIP P1 « Assertion_Policy au-delà de Ghost/Post » →
  Loop_Invariant/Assert/Loop_Variant RÉFUTÉ (précédent exact aclida-utf_8-case_mapping.adb:12) ; `Pre => Ignore`
  (aclida-utf_8_decoding.adb:20, Pre ghost de Put_Step ; effet sur Pre locales 41/60/88/112 prouvées) → ARBITRAGE
  DEMANDÉ AU PARENT. Liste des 17 sites Assertion_Policy dans le rapport r2 (pour « politiques d'assertion locales »).
- Complément E (Haiku 8bba1748) : 1c11cd12 (LLR llr_8_parse.63-.70, parent hlr_2_cli_parsing.11), 53e88e70 (--@covers,
  commentaires P3 r8 + substitution.ads O-U3-19). O-U3-20 : --@covers de preuve en commentaire sur contrats.
- Outillage (Haiku 06067d35) : f9697931 (inventaire de code par crate propriétaire, E-CHECK-DUPID levé ; style 33→1
  pkgs) ; O-U3-21 : libs/common/tests NON inventorié (52 tests anciens sans exigence, préexistant) → 59fb38bf LLR 68/69
  en proof seule. trace-check/trace-check-code/validate-reqs RC 0.
- Revue Terra 7beb93a1 sur f2f0f4db..59fb38bf : SHIPS ; P2 suivi : merge_inventories.py:35 --owned-by ne gère pas les
  chemins absolus (inventaires actuels relatifs).
- 7 TAG-GAP ouverts volontairement (liste : rapport complément E). Rapport final : common tests non tracés.
- Attente parent : arbitrage Pre => Ignore ; A16 (humain). Puis runner neuf : rebase main, `closing` tour
  PROOF_CACHE=off, prove-diff cli+common NEW=0, couverture ; G prérequis (anystring push etc.).

### 2026-12-06 — A16 livrée ; arbitrage Pre => Ignore
- A16 = (A) (humain) → 53c4f83d (Haiku 995a2bb2) : enfant public `Aclida.OS_State` (Environment_State Async_Writers,
  Argument_State Async_Readers + Initializes ; aucune opération/type ; corps vide Off) ; OS_Ingress : Part_Of (voie a).
  RC : build-common 1→0 (ligne >120, auto-fix), prove common -k -f 0 (8 unproved = baseline), prove-diff common 0
  (« no new finding » ; FIXED non compté car capture -k -f vs baseline -k), build 0, test 0 (cli 3085, common 147),
  trace-check 0, format 0. Revue Terra r1 en vol : 48a0f836-c5ef-4570-b133-62e8de4589fd.
- Arbitrage parent `Pre => Ignore` (aclida-utf_8_decoding.adb:20) : couvert par A15 si (1) dans un corps — OK
  (.adb:18-24) ; (2) chaque Pre locale prouvée — OK (gnatprove.out:611-616, tout UTF_8_Decoding prouvé, 0 Assume).
  → Revue r2 (a4f8aa5b) = SHIPS (refus non compté) : A14 + O-U3-18 + A12-2 SHIPS.

## HANDOFF 2026-12-06 (session 6 → session 7) — lire d'abord
- HEAD : commit orchestrateur au-dessus de 53c4f83d ; arbre propre. Base 43c95630 ; rebase sur main à faire avant G.
- **En vol** : Terra 48a0f836-c5ef-4570-b133-62e8de4589fd — revue r1 de 53c4f83d (A16). Sa notification n'arrivera
  pas à la session 7 : `get_agent_status` puis `send_agent_prompt` (queue, notifyOnFinish) « rapport final seul ».
  SHIPS → G. DO NOT SHIP → codeur Haiku neuf (compteur A16 : 0 refus).
- **Verdicts** : E SHIPS (r8) ; A14+O-U3-18+A12-2 SHIPS (r2 après arbitrage) ; complément E + outillage SHIPS
  (7beb93a1 ; P2 suivi merge_inventories.py:35 chemins absolus) ; A16 en revue.
- **Décisions session 6** : O-U3-18 (scission état), O-U3-19 (commentaire spec publique ≠ API), O-U3-20 (--@covers de
  preuve), O-U3-21 (common tests non inventoriés ; LLR 68-70 proof seule) ; A16 (A) ; arbitrage Pre => Ignore.
  Refus non comptés : A14 r1 (42cca190) et r2 (a4f8aa5b) — packets plus stricts que A15.
- **Prochaines actions** : (1) verdict A16 ; (2) prérequis G via le parent avec accord humain et diff exact : push
  anystring cd06b17+f824ed8, MAJ checkouts partagés local/tour/VPS, bump tools/ci/siblings.txt, restauration symlink
  + alire.lock (HANDOFF session 4), run_all_backends relancé par un runner ; (3) runner neuf : rebase main, `gmake
  remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u3-ingress-raw closing"` avec PROOF_CACHE=off (cache VC common
  non fiable), vérifier prove-diff cli ET common NEW=0, couverture (rouges connus hors périmètre : booleans.adb 20→22,
  boolean_forms.adb 0→10) ; `ci-local-fast` VPS ; (4) rapport « prêt à merger ».
- **Rapport prêt à merger — à inclure en plus de la liste du parent** : nouveau nom public Aclida.OS_State
  (Environment_State, Argument_State) ; politiques d'assertion locales (17 sites listés par r2 a4f8aa5b + Pre => Ignore
  utf_8_decoding.adb:20) ; dérogation MASKING corps POSIX ; LLR llr_8_parse.63-.70 + .40-.45 + HLR A11 à valider ;
  waiver:3.5 orphelin ; 7 TAG-GAP ouverts ; common tests non tracés (52) ; P2 merge_inventories ; anystring à pousser ;
  restauration symlink/alire.lock ; cache VC common non fiable ; nouvelle Pre Text'First=1 de Native_Value vérifiée
  à l'exécution seulement aux sites hors SPARK.
- Rouges connus hors périmètre : couverture booleans.adb 20→22, boolean_forms.adb 0→10. Lexer : 31 findings = base.

## Session 7 (2026-12-06)
- A16 : revue r1 Terra 48a0f836 SHIPS (5 P3 de conformité, aucun correctif). Compteur A16 : 0 refus.
- Runner 2abd0d4f anystring f824ed8 : run_all_backends RC 0 (5×143/143), prove standard RC 0 (594/0 ; client 625/0).
- origin/master anystring = d13a3ef (≠ 914f551) ; merge-tree d13a3ef+f824ed8 propre ; pas de ff → Q-U3-G1 (parent).
- A17 exécutée : feat/octet-round-trip rebasée sur d13a3ef (c3c6a5e + c5ca8f6, range-diff `=`), runner 3f1753ab
  backends RC 0 (5×153/153 ; +10 tests venus de d13a3ef), preuve standard RC 0 (594/0 ; client 639/0) ; push
  branche + ff master GitHub = c5ca8f6 (runner e387727b). anystring n'a aucune CI GitHub (pas de .github/).
- A18 exécutée (runner 8e3cb3e9) : ~/workspaces/anystring local = master c5ca8f6 (.serena/project.yml conservé par stash
  tagué) ; tour et VPS = c5ca8f6 détaché, fetch par URL GitHub : leurs bare ~/git/anystring.git (origin) n'ont PAS
  c5ca8f6 (seulement pin, feat/string-type-eq-equivalence) — à signaler. Symlink 2sulhz1d/anystring → workspaces/anystring
  restauré ; 44 alire.lock → workspaces/anystring.
- Pin : 2f95f2ab build(ci) siblings.txt 914f551 → c5ca8f6 (codeur 252e7184 ; gmake build RC 0, common RC 0, ALI
  string_types.ads = checkout partagé, nouvelle Post présente).
- Worktree gelé anystring-pin-d13a3ef (lot « anystring pin bump ») : partiellement obsolète, pin d13a3ef absorbé par U3
  (c5ca8f6 ⊃ d13a3ef) ; non touché ; le parent le signale à l'humain.
- G : main = 43c95630 = base, pas de rebase. Slug tour aclida-feat-utf8-u3-ingress-raw absent et clone partagé sans
  .proof-cache → worktree neuf sans cache (équivaut à PROOF_CACHE=off ; remote_gate ne transmet pas l'env).
- A19 exécutée (runner 45d73388, vérifié par ssh) : bare ~/git/anystring.git tour et VPS : master absent → créé à
  c5ca8f6 (update-ref, sans force) ; autres refs inchangées (pin 914f551 ; tour : feat/string-type-eq-equivalence d13a3ef).
- G r1 (runner addfc82f, tour, HEAD 6a8c2149, 3 × --resume après coupure client 590 s) : 16/20 verts ; prove 7 crates
  Summary OK, prove-diff NEW 0 partout. Rouges, tous causés par U3 : test-cli (compil. -gnatyM120 :
  aclida_cli_prerequisites_tests.adb:577 et aclida_completion_runtime_tests.adb:435, 130 col.), coverage (même cause,
  check-coverage non exécuté), pot (numéros de ligne périmés root_command.adb), pre-review (TREE : map de migration
  régénérée non commitée ; MASKING Off aclida-os_state.adb:13 et posix/aclida-os_ingress.adb:30 = humain). → codeur.
- G1 corrections (codeur ebf26c27) : 165fc37b (3 commentaires de test ≤ 120 col.), 7e2a0914 (.pot régénéré, 117 `#:`),
  64a3cc36 (map de migration régénérée : llr_8_parse.63-.70, réelle). Pas de revue Terra (commentaires + générés).
- G r2 (runner c7db91e2, tour, 64a3cc36) : 18/20 verts ; prove 88 s (worktree du r1 réutilisé ; r1 = preuve sans cache
  521 s NEW 0, valable : r2 ne change que commentaires/générés) ; prove-diff NEW 0 ×7. Rouges : pre-review MASKING seul
  (aclida-os_state.adb:13, posix/aclida-os_ingress.adb:30) ; coverage : 14 fichiers (tableau dans le handoff).
- Analyse couverture f65e2c7c (XML tour) : 1132 violations = 143 sur hunks U3 + 989 sur lignes inchangées ; mesure de
  main sur la tour impossible (main pin anystring 914f551 ≠ tour c5ca8f6 → remote_gate exit 3).
- G1a (codeur 95f69d24) : 25d6845e, 3 tests booleans (+109 l.) ; gmake test 3088/3088 ; booleans 30→22 (cible OK) ;
  boolean_forms 20→14 (les 6 lignes Parse_Form « inexpliquées » 268-272/354-358 désormais couvertes) ; reste 4 lignes
  U3 INATTEIGNABLES L280/303/365/385 : `Is_Ok` faux après Parse_Form réussi ; Store_Ingress (arguments.adb:350)
  n'échoue que si longueur > MAX_INPUT_LENGTH = Natural'Last/3 → garde défensive introduite par U3.
- Carte : workflow/utf8-u3/coverage-map.tsv (849 violations des 8 types contraints, colonne origin U3/base, extraite
  AVANT 25d6845e) + coverage-map-extract.py (lancer avec `python3 -I`, sur reports/coverage/xml locaux).

## HANDOFF 2026-12-06 (session 7 → session 8) — lire d'abord
- HEAD : commit orchestrateur au-dessus de 25d6845e ; arbre propre ; base main 43c95630 (inchangée, pas de rebase).
  Aucun agent en vol. Compteurs de refus : aucun (aucune revue en cours ; A16 SHIPS r1 48a0f836).
- Fait en session 7 : A16 SHIPS ; A17 (anystring rebasé d13a3ef, master GitHub = c5ca8f6, pas de CI GitHub dans
  anystring) ; A18 (checkouts partagés local/tour/VPS = c5ca8f6 ; symlink + 44 alire.lock restaurés) ; A19 (bare
  ~/git/anystring.git tour+VPS : master créé c5ca8f6) ; pin 2f95f2ab ; G r1 puis r2 ; G1a.
- Couverture (base → G r2 → cible ; cible = base, sauf rouges connus booleans 22 / boolean_forms 10) :
  booleans 20→30→≤22 FAIT (22) ; boolean_forms 0→20→≤10 : 14 (4 inatteignables) ; enumerations 98→100→≤98 ;
  fixed_point 150→170→≤150 ; floats 163→183→≤163 ; integers 79→92→≤79 ; modular 150→161→≤150 ; strings 107→108→≤107
  (lot G1b, carte TSV) ; arguments 13→25 ; command-options 8→9 ; root_command 207→211 ; context 15→16 ; env_text 0→2 ;
  aclida-os_ingress (common) 0→5 (lot G2).
- **Piste prioritaire avant G1b** : les violations U3 des types numériques ont sans doute la même forme que
  boolean_forms (garde `Is_Ok` après Store_Ingress, inatteignable sous MAX_INPUT_LENGTH). Faire vérifier (analyste
  lecture seule sur la carte) AVANT d'écrire des tests. Si oui : une seule question humaine — restructurer (Pre de
  longueur sur Store_Ingress prouvée depuis la limite d'ingress, garde supprimée ; règle SPARK « pas de code
  défensif ») ou autre ; une exemption Xcov n'est PAS permise hors frontière SPARK_Mode Off (AGENTS.md).
  Vérifier si Store_Ingress / sa Pre est API publique (→ question avant de coder).
- Décisions humaines à venir (questions autoportantes à rédiger) : (1) baseline couverture des rouges connus
  préexistants booleans.adb 20→22 et boolean_forms.adb 0→10 (diff exact de tools/coverage_baseline.json) ;
  (2) gardes défensives U3 inatteignables (boolean_forms L280/303/365/385 + probables équivalents numériques) ;
  (3) exemption Xcov éventuelle des chemins d'échec OS du corps POSIX aclida-os_ingress.adb (SPARK Off, permis) ;
  (4) dérogation MASKING pre-review : SPARK_Mode Off aclida-os_state.adb:13 (A16, corps vide) et
  posix/aclida-os_ingress.adb:30.
- Puis : G r3 tour (`gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u3-ingress-raw closing"` ; slug
  existant : prove incrémental ; preuve sans cache déjà faite au r1 sur code identique hors tests — refaire sans cache si
  src change, en renommant ~/workspaces/aclida-feat-utf8-u3-ingress-raw/.proof-cache et obj gnatprove, avec accord) ;
  `ci-local-fast` VPS ; rapport « prêt à merger » (liste HANDOFF session 6 + anystring c5ca8f6 publié, worktree gelé
  anystring-pin-d13a3ef partiellement obsolète, tests G1 non relus par Terra, gate client coupé à 590 s → --resume).
- Gotchas : runners Haiku dont la commande dépasse 600 s passent en arrière-plan d'office (notifications
  intermédiaires « j'attends ») ; vérifier ps / .rc avant de conclure. Le harness Bash coupe à 600 s : `timeout 7200`
  ne sert à rien au premier plan.

## Session 8 (2026-12-06)
- Analyste 2bbe4a88 : classement des violations U3 (a/b/c). Avis Astra ba7112f7 : garde Store_Ingress = vrai chemin
  d'erreur (raw 238 609 295 × 0xFF → texte > Natural'Last/3) ; « no gap » ingress.ads:20-24 faux ; 12 gardes Is_Ok
  numériques réellement inatteignables ; brut vide (Value "1", Raw "") permis par le contrat public.
- Analyste 8f9d6b0a : preuves baseline (boolean_forms absent, créé après ratchet 6d2ea86b), MASKING (seul mécanisme
  PRE_REVIEW_ALLOW), os_ingress 74-94 = tests sans argv (pas des échecs OS).
- O-U3-22 : pas d'exemption Xcov os_ingress ; tests avec argv (G2). Approuvé.
- Q-U3-A20 → A20 (A), A21 (baseline exacte, commit dédié), A22 (MASKING 2 sites + docs/proof/boundaries.md).
- Codeur G1b 744db209 en vol (tests types contraints + caractérisation brut vide).
- Règle « revue aveugle préalable » reçue (voir Règles permanentes). Q-U3-A20 avait l'avis Astra ba7112f7 (problème posé avec options : non aveugle au sens strict) ; déjà tranchée par l'humain, non rouverte.
- O-U3-23 (consensus Terra ee24a38f + Astra ba7112f7 ; codeur G1b réfuté) : défaut « raw stocké vide confondu avec
  absence » dans les 5 familles typées (Get_Raw_Value(s) rend le défaut déclaré) ; atteignable par l'API publique
  (Add_Value_From_Ingress Pre'Class sans relation Raw/Value) ; contredit arguments.ads:1383, llr_8_parse.yaml:1179.
  Correction privée : présence ≠ longueur ; test valeur valide + raw vide + défaut différent. Lot A20.
- O-U3-24 (Astra aveugle 7860b22d ; consensus principe, divergence visibilité acceptée ; options nouvelles retenues) :
  conception A20 = ① raw vide (Get_Raw_Value_At teste l'index seul ; sentinelle supprimée floats/modular/fixed) ;
  ② stockage numérique : Store_Typed sans Outcome, Pre Length (Value) ≤ Substitution.MAX_INPUT_LENGTH ; la primitive
  de base est sœur (Arguments) → variante « résultat de base écarté » permise SEULEMENT si GNATprove prouve le succès par
  les contrats existants, sinon QUESTION (pas de Post sur primitive publique sans humain) ; longueur via anystring, JAMAIS
  Unbounded (correction parent) ; ③ borne injectée : surcharges en partie privée des parents, sous-type
  0 .. MAX_INPUT_LENGTH, enfants d'accès AUnit sous tests/src ; tests frontière limite 4 puis 3 ; « no gap » corrigé.
  Approuvé par le parent (hors Unbounded).
- G1b (codeur 744db209) : 6e62ef41 (tests, +509), 093760d4, 54c49fec (retraits d'assertions hors contrat : Get_Raw_Value
  sur autre genre, Pre Has_Value ; Get_Value env). local-gate test-cli sur 54c49fec RC 1 : 3102 tests, 2 erreurs
  fixed_point_tests.adb:721 et modular_tests.adb:482 (Pre Get_Raw_Value_At fixed_point.ads:733) ; coverage non mesurée
  (coverage-test rouge). Lancer le binaire à la main bloque (futex) : passer par local-gate.
- O-U3-25 (Terra aveugle 2f328c31, consensus) : défaut PRÉEXISTANT sur main : fixed_point/modular, variable
  d'environnement autonome : Value_Count = 0 et Get_Value lève Constraint_Error (fixed_point.adb:507/522/554,
  modular.adb:343/357/390) alors que Has_Value vrai ; U3 l'expose via Get_Raw_Value. llr_17_env.yaml:10, :769. Correction
  dans A20 (commit ⓪, privé : branches env de tous les accesseurs typés ; vérifier floats/enumerations) ; les 2
  assertions G1b restent (régression). Signalé au parent (défaut de main embarqué dans U3).
- Lignes « autre genre » (enumerations 1953-1954, fixed 1569-1571 + équiv.) : classées inatteignables (Pre Has_Value)
  par le codeur → à faire classer à l'aveugle par le relecteur Terra de G1b.

## HANDOFF 2026-12-06 (session 8 → session 9) — lire d'abord
- Lire d'abord « Règles permanentes » en tête (revue aveugle préalable de TOUT arbitrage ; jamais Unbounded).
- HEAD : ce commit au-dessus de 5143e6a1. Décisions humaines A20 (A), A21, A22 ; O-U3-22 approuvé ; O-U3-23..25 ci-dessus.
- **En vol** (notifications perdues pour la session 9 : `get_agent_status` puis `send_agent_prompt` « rapport final seul ») :
  - codeur A20 Haiku 35f3c472-d22a-4f7d-8a47-43e2c74ebb99 (seul écrivain) : commits ⓪ défaut env fixed/modular
    (O-U3-25), ① raw vide (O-U3-23), ② stockage numérique sans gardes Is_Ok, ③ borne injectée privée + tests frontière +
    « no gap » ; puis local-gate test-cli prove prove-diff-cli prove-diff-common coverage. Consigne : ne jamais stager
    workflow/. Compteur de refus A20 : 0.
  - relecteur Terra 3a84dad9-e9c9-442b-a6e2-5f6ec8eb4544 : revue aveugle G1b (952ab44d..54c49fec, tests) + classement
    des branches « autre genre » (enumerations 1953-1954, fixed 1569-1571 + équiv.). Compteur de refus G1b : 0.
- À la fin : vérifier hashes/.rc soi-même (~/.cache/aclida-local-gate/feat-utf8-u3-ingress-raw/, champ head du .meta) ;
  revue Terra aveugle de A20 (diff 5143e6a1..HEAD -- libs) ; tout arbitrage → revue aveugle Astra/Terra avant décision.
- Puis : lot G2 (codeur neuf) : tests arguments 806-838 (Get_Raw_Value(s) arg/env), context 116 (flag false → raw
  "false"), env_text 46-47 (LC_ALL), root_command 6005-6008 (env > Limit via Run_With_Limit) et 5989 (descendant qui
  rejette par dispatch), command-options 58 (à confirmer) ; binaire de tests common avec argv ≥ 1 pour
  posix/aclida-os_ingress.adb 74-94 (O-U3-22) ; root_command 6245 / 692-693 : suppression privée après invariant (Astra
  ba7112f7) → arbitrage avec revue aveugle. Mesure : local-gate coverage (coverage-test doit être vert).
- Puis A21 (commit dédié citant A21 : baseline booleans 20→22, boolean_forms ajouté à 10, rien d'autre) ; A22
  (docs/proof/boundaries.md : 2 sites MASKING avec justification A16 / ADR-0045 §4.1 ; PRE_REVIEW_ALLOW="MASKING" ; tout
  autre site → stop).
- Puis G r3 tour (runner neuf ; src a changé → preuve SANS cache : renommer sur la tour .proof-cache et les obj de preuve
  du slug ~/workspaces/aclida-feat-utf8-u3-ingress-raw, avec accord du parent) ; ci-local-fast VPS ; rapport « prêt à
  merger » (listes HANDOFF sessions 6 et 7 + défaut O-U3-25 préexistant sur main embarqué dans U3).
- Gotchas : ./bin/aclida_cli_tests lancé à la main bloque (futex, 0 CPU) → toujours local-gate ; coverage saute le check
  si coverage-test rouge ; codeurs Haiku : exiger UNE attente sur .rc (sinon rafales de notifications « j'attends ») ;
  machine chargée (load 12-16) : test-cli ≈ 6-10 min, coverage ≈ 30+ min.
- Mise à jour post-handoff : revue Terra aveugle G1b 3a84dad9 = **SHIPS** (P2 --@covers llr_8_parse.58 / llr_17_env.35
  non justifiés ; P2 Reset sans vérif préalable ; P3 attendus littéraux, abréviations Arg/Opt/Env/Dflt) → envoyés au
  codeur A20 comme commit ④ + restauration des Get_Value (Env) retirées par 54c49fec (dans le contrat). Codeur G1b
  744db209 archivé (coverage RC 2 sur 54c49fec, non mesurée).
- **À arbitrer (session 9, revue aveugle Astra d'abord)** : branches « autre genre » de Raws_Of (enumerations 1953-1954,
  fixed_point 1569-1571 + équiv. floats/modular/integers) atteignables SEULEMENT en violant un contrat public
  (Has_Value / Index <= Value_Count ; Get_Raw_Values boucle vide) — consensus codeur + Terra. Code inatteignable →
  restructuration privée (Pre sur Raws_Of) ou question humaine.
- Retour codeur A20 35f3c472 (arrêté, QUESTIONS ouvertes ; arbre propre) : commits e76b0e36 ⓪ (env fixed/modular,
  O-U3-25), 0b6fc3b7 ① (raw vide, O-U3-23), 76801662 ④ (findings G1b ; écart : littéraux fixed/floats non déduits →
  comparaison à Get_Default_Value_As_String conservée ; abréviations restantes dans Test_Empty_Raw_Is_Not_Absence et Env
  dans integers). ② et ③ NON faits. local-gate test-cli après ④ : RC 2, 3 FAIL + 2 ERROR, tous « An empty received
  raw value is kept » (5 familles).
  - **Q2** : Pre de Stored_String_Vectors.Append_Ingress (ads:99) « Native vide ⇒ Text vide » contredit O-U3-23. Le
    codeur l'a crue API publique : FAUX, aclida-cli-stored_string_vectors.ads:39 = `private package` → relâcher la Pre
    est une décision O-U3 (pas humaine), après revue aveugle Astra (impact preuve des appelants, Post « dernier texte »).
  - **Q1** (② bloqué) : options du codeur « sous-paquetage interne privé avec Post » ou « Post publique » ; détail
    dans son rapport (get_agent_activity 35f3c472). Revue aveugle Astra avant décision ; Post publique → humain.
  - ③ non démarré : indépendant ; à relancer avec un codeur NEUF après décisions Q1/Q2 (un écrivain).
- A23 (humain) : O-U3-25 corrigé dans U3 — déjà fait en e76b0e36 (⓪). À faire : vérifier que la vérification
  floats/enumerations a bien été faite (rapport 35f3c472) ; entrée CHANGELOG « fix » (défaut préexistant sur main) ; à
  lister au rapport « prêt à merger ».

## Session 9 (2026-12-06, orchestrateur Opus 5.5)
- Rapport codeur A20 35f3c472 relu (arrêté, rien en vol). Hashes ⓪ e76b0e36, ① 0b6fc3b7, ④ 76801662. Restes ④ :
  abréviations Opt/Env/Raws dans les 5 Test_Empty_Raw_Is_Not_Absence et Test_Raw_Value_Of_Environment_Keeps_Octets ;
  littéraux fixed/floats remplacés par comparaison à Get_Default_Value_As_String (écart accepté : rendu non déductible).
- A23 vérifié (Terra aveugle db856ec2) : floats, integers, enumerations, strings, booleans SANS le défaut env ; fixed/modular
  corrigés par e76b0e36. Annexe hors périmètre (rapport final) : Strings.Has_Typed_Value / Get_Typed_Value sans branche
  env (strings.adb:1420), incohérence potentielle pour les contraintes typées.
- Astra aveugle 9ab56c22 (problèmes posés sans options) :
  - O-U3-26 (Q2, **consensus** avec O-U3-23 ; codeur avait cru l'API publique) : Stored_String_Vectors (paquet privé)
    Append_Ingress : Pre réduite à la capacité ; sentinelle "" remplacée par une représentation explicite privée par
    entrée (discriminant « reprendre le texte » / « octets reçus », ce dernier admettant ""), choisir « texte » si
    Native = Text ; garder les Post (longueur +1, dernier Raw_At = Native, 'First = 1), l'invariant d'égalité des
    longueurs (ajout, Clear) et le texte bien formé ; corriger floats.adb:811, modular.adb:779, fixed_point.adb:833 qui
    remplacent un Raw vide par To_UTF_8 (Value) avant stockage. Option nouvelle Astra rejetée : toujours stocker Native
    (copie, contraire ADR-0045 §4).
  - O-U3-27 (Raws_Of « autre genre », **consensus** codeur + Terra 3a84dad9 + Astra : inatteignable par appel conforme) :
    prédicat privé d'appartenance aux 3 classes de l'instance, Pre privée de Raws_Of, branche supprimée ; implications
    privées Value_Count > 0 ⇒ appartient, Has_Value ⇒ Value_Count > 0 ; tests : 3 genres, défaut déclaré,
    Get_Raw_Values sur handle étranger → vide ; aucun test ne viole une Pre. Dernier `return ""` du lecteur indexé
    (integers.adb:633-641) : justification séparée si non couvert → signaler.
  - Q1 (②) : **divergence** avec A20 et le codeur. Astra : gardes Is_Ok NON prouvées inatteignables par contrat
    (Text_Seam : pas de Post de longueur sur To_UTF_8) ; corps numériques SPARK_Mode Off (aucune preuve) ; une
    restructuration entièrement privée est impossible (Values en partie privée d'Arguments, familles sous Types).
    → écart à A20 → question humaine Q-U3-A24 (questions.md). Le travail continue sans ② ; couverture numérique rouge
    jusqu'à A24.
- A24 (humain) = A : Post publique spécifique (pas 'Class) sur les 2 Add_Value_From_Ingress concrets (Argument,
  Environment_Variable), rendus visibles : `Post => (if To_UTF_8 (Value)'Length <= MAX_INPUT_LENGTH then Is_Ok (Outcome))` ;
  les 12 gardes numériques → appels sans test ; aucune autre déclaration publique ; diff exact au rapport final.
- A25 (humain) : trash /home/heziode/workspaces/umwi/lib/gnatprove (umwi.ali corrompu « inconsistent spark version »,
  écrit 15:18 hors worktree ; prove RC 1 sur 5 crates) sous flock, puis relancer prove + prove-diff ; si réapparition,
  chercher qui lance un gnatprove 15.
- Codeur A20-bis 5e03c683 (fini, 3 tentatives d'auto-fix consommées sur compil./style) : 25d3c0b2 (O-U3-26), 49effb88
  (O-U3-27, tests integers seulement), d9a4a44e (③), c81af189, 0a7b39c2 (CHANGELOG A23), 3637fefa/07bff14f/700336ff
  (compil./style tests). Gate 700336ff (vérifié .rc/.meta) : test-cli 0 (3110/0/0), prove 1 (umwi), prove-diff cli/common
  0 (112/8 = baseline), coverage 2 : arguments 13→21, command-options 8→9, root_command 207→211, context 15→16, env_text
  0→2, booleans 20→22 (A21), boolean_forms 0→14 (A21 = 10 ; 4 gardes Is_Ok), fixed 150→168, integers 79→88, modular
  150→169 (A24), strings 107→108, os_ingress 0→5 (G2). floats et enumerations désormais OK.
  Restes : tests Raws_Of pour floats/modular/fixed/enumerations ; `Opt` dans Test_Raw_Values_Of_Each_Kind (integers) ;
  dernier `return ""` de Get_Raw_Value_At non analysé ; --@covers llr_8_parse.60/61 des nouveaux tests à valider.
- Revue Terra aveugle A20 dc565796 (5143e6a1..700336ff) = **SHIPS**, 1 P2 (--@covers .60 → .58 des 5 tests raw vide) :
  CONFIRMÉ par le codeur, corrigé b847c60c. Compteur refus A20 : 0.
- Terra aveugle 550c72cc : 4 gardes boolean_forms atteignables (alias > Natural'Last/3, Add_Alias_For sans borne) → Q-U3-A26
  (défaut A). Astra aveugle 039c8726 → **O-U3-28** (consensus avec option (c) du codeur) : procédure privée
  Parse_And_Store (partie privée de Boolean_Forms : Toggle_Set, sous-type de borne, déclaration) ; contrôle de longueur
  après Parse_Form avant écriture ; un seul Is_Ok global par entrée (sinon désynchronisation des vecteurs) ; tests
  alias abcd/abcde borne 4.
- Codeur A24 c33be0e3 (fini) : 42b26b53 (Post publique A24, diff vérifié = décision exacte), b847c60c (P2-01),
  68dcae46 (12 gardes numériques retirées), 47f14b27 (tests handle étranger 4 familles, Opt renommé), a89e0564 (O-U3-28).
  Gate a89e0564 vérifié : test-cli 0 (3115/3115), prove-diff cli 0 (112) / common 0 (8), coverage 2. Prove global non
  lancé (umwi). Couverture mesuré/baseline : fixed 160/150, integers 85/79, modular 161/150, strings 108/107, booleans
  22/20 (A21), boolean_forms 10/absent (A21), arguments 21/13, root_command 211/207, command-options 9/8, context 16/15,
  env_text 2/0, os_ingress 5/0 ; floats 155/163 et enumerations 87/98 sous la baseline.
  Reste signalé : Test_Raw_Values_Of_Each_Kind (integers) cite llr_8_parse.60 alors qu'il injecte des raws reçus (P2-01 bis).
- A25-bis demandé au parent (trash umwi/obj/release/gnatprove, source de l'ali corrompu 15:18 « GNAT Lib v15 ») ; style
  6 NEW (os_ingress_decoding) jugés environnementaux, à confirmer après nettoyage / G r3.
- Revue Terra aveugle A24 7208092c (834eb579..a89e0564) = **SHIPS**, 0 finding. Compteur refus A24 : 0.
- Terra aveugle 917c6ea5 (couverture résiduelle, a89e0564) : 0 inatteignable ; ~24 scénarios T publics ; B (gardes
  `> MAX_INPUT_LENGTH` sur constante : fixed ~840/948/1300, modular ~785/892/1240, strings ~2720) non testables par les
  seams existantes. Après T : tous ≤ baseline SAUF strings.adb (108 > 107, garde B 2720-2722).

## HANDOFF 2026-12-06 (session 9 → session 10) — lire d'abord
- Lire « Règles permanentes » (revue aveugle préalable de TOUT arbitrage ; jamais Unbounded ; awk > 120 + compilation
  tests avant chaque commit/gate). HEAD : ce commit au-dessus de b9ccd562 (code = a89e0564).
- Décisions session 9 : O-U3-26, O-U3-27, O-U3-28 ; humain A24 (A), A25 (umwi lib/gnatprove trash, fait). Revues :
  A20 SHIPS (dc565796), A24 SHIPS (7208092c). Compteurs de refus : A20 0, A24 0.
- **En vol** : codeur G2 Haiku 858562b4-66a7-4e2a-b8b4-51b200178072 (seul écrivain ; TESTS seulement, 8 fichiers +
  traçabilité Test_Raw_Values_Of_Each_Kind .60 → .58 ; gate local-gate test-cli coverage). Notification perdue pour la
  session 10 : `get_agent_status` puis `send_agent_prompt` « rapport final seul » ; vérifier .rc/.meta/git log soi-même.
  Ensuite revue Terra aveugle de G2 (b9ccd562..HEAD -- libs).
- **Attendu du parent** : A25-bis (trash umwi/obj/release/gnatprove, vraie source de l'ali corrompu « GNAT Lib v15 »
  15:18 recopié dans lib/gnatprove ; prove local RC 1 tant que non fait ; puis runner prove + 7 prove-diff ; style 6 NEW
  os_ingress_decoding à confirmer environnementaux) ; A26 (boolean_forms ; défaut A = O-U3-28 déjà livré).
- **À arbitrer** (revue aveugle Astra d'abord) : strings.adb:2720-2722 garde `Text'Length > MAX_INPUT_LENGTH` (1 ligne
  au-dessus de la baseline) : seam privé de borne (modèle O-U3-28) ou autre ; si API publique / baseline → humain.
  Les gardes B de fixed/modular ne bloquent pas (fichiers ≤ baseline après G2) mais même nature : à mentionner.
- Puis A21 (commit dédié : baseline booleans 20→22, boolean_forms ajouté à 10 — mesuré 10, OK), A22 (boundaries.md +
  PRE_REVIEW_ALLOW="MASKING", 2 sites), G r3 tour (runner neuf, preuve SANS cache, renommer .proof-cache/obj de preuve du
  slug, accord parent), ci-local-fast VPS, rapport « prêt à merger » : listes HANDOFF sessions 6-8 + A23 (défaut
  préexistant corrigé, CHANGELOG 0a7b39c2) + diff exact du contrat public A24 (42b26b53 : 2 Add_Value_From_Ingress
  concrets rendus publics avec Post spécifique) + annexe Strings.Has_Typed_Value sans branche env (strings.adb:1420) +
  worktree anystring-pin-d13a3ef partiellement obsolète + config umwi modifiée par les builds partagés.
- **Mise à jour post-handoff (session 9)** : codeur G2 858562b4 FINI (rien en vol). Commits 28b1f758, 560720ef, ac991fe2,
  1cc1dfb2, cc45d16a, 02eb83e9, 5eec7ff0 (Makefile : binaire common lancé avec l'argument « café » sous couverture —
  hors « tests seulement », à faire relire). Gate 5eec7ff0 vérifié : test-cli 0 (3127/3127), coverage 2. fixed_point et
  modular OK. Restent : arguments 14/13, command-options 9/8 (malgré le test Equal : à diagnostiquer), root_command
  211/207 (aucun cas écrit), context 16/15 (flag nié non construit par Make_Occurrence → Run complet), integers 85/79
  (inchangé malgré les tests Get_Raw_Value_At : vérifier enregistrement des tests), strings 108/107 (arbitrage),
  booleans 22 / boolean_forms 10 (A21). env_text et os_ingress : non listés en violation.
  **Divergence à arbitrer** (revue aveugle) : le codeur juge inatteignables sous Pre integers.adb ~635/639 (dernier
  `return ""` de Get_Raw_Value_At, Value_Count = 0 interdit l'appel), l'équivalent fixed/modular, et root_command
  ~5988-5989 (mode présence) ; Terra 917c6ea5 les classait T. command-options test cité `none` (aucune LLR sur Equal).
  Prochaine action session 10 : revue Terra aveugle G2 (9c8eb07d..5eec7ff0, + Makefile), analyste sur les 4 écarts
  inexpliqués (integers, command-options, arguments, context), arbitrage divergence, codeur G2-bis neuf.

## Session 10 (2026-12-07, fd6ec34f) — reconstitué par la session 11 (la session 10 s'est arrêtée sans notes)
- A25-bis appliqué : runner fe08edd5 a mis umwi/obj/release/gnatprove à la corbeille. Gate prove sur 10d7276b (00:12) :
  prove RC 1 ; prove-diff cli et docgen RC 1 « last run did not analyse » ; style 6 NEW (aclida-os_ingress_decoding,
  présumés environnementaux) ; common/layout/reflow/terminal RC 0. Cause restante : umwi/lib/gnatprove (12-06 21:31,
  recopie de l'ancien obj v15) → 4 « Corrupted ali ». Couvert par A25 : trash sous flock, puis runner neuf prove +
  7 prove-diff ; NEW 0 attendu partout (style compris) ; si « Corrupted ali » revient → stop, rapport.
- Revue Terra aveugle G2 43711c1b = **DO NOT SHIP** (compteur refus G2 = 1) : P1 assertion env non discriminante
  (texte = brut = « dev ») ; P1 `--@covers llr_17_env.4` non justifié dans 3 tests ; P2 isolation env
  d'Oversized_Tests sans restauration. Makefile 5eec7ff0 jugé correct. → codeur G2-bis (CONFIRMÉ/RÉFUTÉ par finding).
- Classement Terra aveugle 69d36434 : T (API publique) arguments 820, command-options 58, context 109/116 ; B (borne
  injectée) root_command 6005-6008, integers 554-600, strings 2720 ; I (inatteignables) dernier `return ""` de
  Get_Raw_Value_At, root_command 5988-5989.
- **O-U3-29** (Astra aveugle 298a5f10, **consensus**) : strings → borne privée injectée (modèle O-U3-28, sans API
  publique) ; fixed_point et modular → suppression des 6 gardes de longueur redondantes (Add_Raw refuse en amont).
- **O-U3-30** (Astra aveugle 996e154b, **divergence** avec Terra 69d36434 : atteignables par dérivation des types
  publics étiquetés) : root_command 5988-5989 gardé, testé via dérivée de test dont Add_Value_From_String refuse ;
  Get_Raw_Value_At : suppression du test Is_Raw_Holder redondant sous la Pre (5 familles, consensus Terra+Astra) ;
  `return ""` final testé par dérivée redéfinissant Default_Count à 0. Aucune API publique.

## Session 11 (2026-12-07, orchestrateur Opus 5.5)
- Prochaines actions : (b) trash umwi/lib/gnatprove + runner prove/prove-diff 7 crates ; (c) codeur Haiku neuf G2-bis
  (findings G2, O-U3-29, O-U3-30, tests T, borne injectée root_command 6005-6008 / integers 554-600) ; revue Terra
  aveugle ; (d) A21, A22 ; (e) G r3 tour, ci-local-fast VPS, rapport « prêt à merger ».
- Runner 78ac1acf (HEAD 7da7c9e2) : umwi/lib/gnatprove à la corbeille ; Corrupted ali 0. prove 1 (cli, docgen : erreur de
  légalité RM 6.1.1(18.2/5), introduite par 42b26b53/A24) ; prove-diff style 1 = 6 NEW RÉELS (os_ingress_decoding, commit
  ef4d840e modèle Steps_To : bornes Count <= Offset / lemme Steps_To manquants ; Terra 1dd9cef6) ; autres prove-diff 0.
  umwi/obj/release/gnatprove recréé 00:08 par ce run (sans lien causal).
- A27 (humain) = A : procédure publique non primitive (voir questions.md Q-U3-A27). Astra 5cbbc92a.
- Codeur G2-bis 76e2a152 (Haiku) : d8bff302 (3 findings G2 CONFIRMÉS, corrigés), af8c8766 (O-U3-29 : borne privée
  strings Add_Env_Ingress_Bounded + enfant de test dans tests/src ; 6 gardes fixed/modular retirées), 665a651d. Gate
  665a651d vérifié : test-cli 0 (3128), coverage 2 : arguments 14/13, command-options 9/8, root_command 211/207,
  context 16/15, integers 85/79, booleans/boolean_forms (A21). Groupes 3-5 (O-U3-30, T, B) à faire : relancé même agent.
- Suite : fin G2-bis → codeur neuf A27 → codeur neuf preuve style (6 NEW) → revue Terra aveugle → A21/A22 → G r3.
- G2-bis groupes 3-5 (76e2a152) : 6aa2dd7f (conjoint Is_Raw_Holder retiré de Get_Raw_Value_At, 5 familles), 5e49504f
  (tests), 63a42533 (test context flag nié retiré, jugé inatteignable). Gate 63a42533 vérifié : test-cli 0 (3133),
  coverage 2 : context 16/15 seul hors A21 ; arguments 13, command-options 8, root_command 195, integers 72, strings 105,
  fixed 133, modular 134, floats 154, enumerations 84 (≤ baseline).
- Revue Terra aveugle G2-bis 2873e073 = **DO NOT SHIP** → compteur refus G2 = **2** → escalade : agent **Sonnet** neuf.
  P1 : Pre de Raws_Of (Is_Raw_Holder) non établie dans Get_Raw_Value_At (aucun contrat Value_Count > 0 ⇒ holder ;
  cf. O-U3-27). Contrôles : context 109/116 ATTEIGNABLE via `--no-x` (parser.adb:754-772 → root_command.adb:5736-5757 →
  context.adb:107-119) → divergence avec le codeur, tranchée par la trace : test à écrire ; enfants Ingress_Access
  dans tests/src seulement (OK).
- Codeur A27 c82e96c6 : a401b2c6 (Store_Environment_Ingress, procédure publique non primitive sur
  Environment_Variable'Class, Pre = borne A5, Post = Post A24 ; override + 6 Store_Typed l'appellent). Gate a401b2c6
  vérifié : test-cli 0 (3133), prove-diff-cli 0 (112 = baseline, 0 NEW, aucun sur Raws_Of : corps numériques
  SPARK_Mode Off, ex. integers.adb:25), prove-diff-docgen 0, nondispatching 0 ; prove 1 = FAIL docgen « error during flow
  analysis and proof » avec seulement des `spark_report: error when processing file ./vss-*.spark` (artefacts vss
  périmés ?) → diagnostic en lecture seule.
- Revue Terra aveugle A27 18bb024e = **SHIPS**, 0 finding (non primitive, contrats exacts, 6 sites, booleans.adb:202 légal).
  Compteur refus A27 : 0.
- Diagnostic docgen 4420fea1 : seule erreur gnatprove.out = vss-strings-internals « error during checking of SPARK_Mode » ;
  artefacts partagés /home/heziode/workspaces/vss_text/.objs/release/static/gnatprove (SPARK 15, 2026-11-09, connu du
  parent « backlog tooling ») ; lignes spark_report vss = bruit (aussi sur crates ok). Plan parent : trash cache docgen du
  worktree puis relance ; sinon accord parent/humain pour vss_text. Préexistence sur main non prouvée (gnat16-toolchain :
  docgen prouvé RC 0).
- Codeur Sonnet G2-ter eec7a8c3 : aucun changement net (d4b84ee6 test puis revert d4e64714). Constats :
  (1) context : `--no-color` via Root.Run se lit « true » dans le contexte (Make_Occurrence, command-options.adb:425-446,
  construit un Flag_Standard Is_Present True, ignore Raw/négation) → DÉFAUT RÉEL de comportement ; branche False de
  context.adb:107-119 inatteignable tant que non corrigé (divergence avec Terra 2873e073, tranchée par le test rouge).
  (2) P1 Raws_Of : CONFIRMÉ formellement (aucun contrat), inatteignable à l'exécution (Pre publique Index <= Value_Count,
  Value_Count = 0 hors genres) ; corps SPARK_Mode Off → ni lemme ni Post privée prouvable. → revue aveugle Astra (2 points).
- **O-U3-31** (Astra aveugle 850f593d : **consensus** avec le codeur Sonnet, **divergence** avec Terra 2873e073 qui
  voulait un contrat formel) : P1 Raws_Of → garder Pre privée Is_Raw_Holder, Raws_Of évalué une fois (constante locale)
  + commentaire « 1 <= Index <= Value_Count ⇒ holder (Value_Count = 0 hors genres) » ; pas de contrat public, pas de
  conjoint (mcdc) ; preuve formelle au passage SPARK_Mode On. À coder avec A28 (Sonnet neuf, refus G2 = 2).
- Q-U3-A28 posée au parent (flag nié, voir questions.md).
- Runner 1448c42f : cache docgen du worktree à la corbeille → prove 0850dfbc **RC 0** « all proved: common style reflow
  layout aclida_terminal cli docgen », prove-diff-docgen 0 (vérifié .rc/.meta 12:04). FAIL docgen = cache du worktree,
  vss_text non touché (lignes spark_report vss = bruit). prove-diff-style toujours 6 NEW (dernier run 7da7c9e2).
- Codeur preuve 6a007483 (Haiku) : rien commité. Mesures : corps seul (lemmes, Succ, Count <= Offset) → style 4 NEW,
  common 5 NEW ; Pre seule → boucles non prouvées ; Pre `Raw'Length <= MAX_LENGTH` (Scalar_Count, Octets_Before) +
  Pre propagée OS_Ingress_Value (ads:49,60) + corps → unité prouvée dans style et common. Patches /tmp/u3-ads-pre-
  experiment.patch, /tmp/u3-h2-body.patch, /tmp/u3-candidate-succ.patch. Paquets = `private package` créés dans U3
  (d7798c77) → pas d'API publique du framework.
- Astra aveugle 36b679ff : mêmes réglages de preuve common/style (level 2, steps 11200) ; écart = contexte (style
  retraduit common/src sans -gnata) ; os_ingress_decoding jamais dans la baseline style. Appelants de production déjà
  bornés (Env_Reader classe Oversized avant ; Native_Value borne argv ; CLI Oversized_Argv_Exit avant décodage) ; wrappers
  POSIX (SPARK Off) n'établissent pas la borne. Recommande corps seul : invariant Count <= Offset <= Raw'Length,
  Loop_Variant (Increases => Offset), helper d'incrément, lemme ghost indépendant de Out_At (non vérifié).
- **O-U3-32** (**divergence** Astra/codeur sur la faisabilité du corps seul) : 1) nouvel essai CORPS SEUL selon la
  recette Astra (≤ 3 tentatives) ; 2) à défaut, Pre privées 1+2 + corps (paquets privés du lot, appelants de production
  déjà bornés), contrats des wrappers POSIX inchangés, signalé au rapport final. Aucune Assume, aucune baseline.
- Codeur preuve 21ecc240 : étape 2 d'O-U3-32 (corps seul : 3 essais, Steps_To <= Offset non prouvé). 04ba0e60 : corps
  (invariant Count <= Offset, Increases => Offset, lemmes ghost Lemma_Scalar_Start/Next/Count_Below) + Pre privées
  `Raw'Length <= MAX_LENGTH` (os_ingress_decoding Scalar_Count, Octets_Before) + Pre `Length (Item) <= MAX_INPUT_LENGTH`
  (os_ingress_value, mêmes fonctions) ; wrappers POSIX inchangés. Gate 04ba0e60 vérifié (.rc/.meta) : prove 0,
  prove-diff common/style/cli/terminal 0, test-cli 0 (3133). Incident : 2 OOM gnat1 (gprbuild -j0, ~2 GiB libres) →
  précompilation -j2. → revue Terra aveugle.
- Codeur 7c4205b4 : A21 48288c4d (diff exact vérifié : booleans 20→22, boolean_forms 10), A22 d0522b6b (boundaries.md
  B-OS-1 os_state.adb:13, B-OS-2 posix/os_ingress.adb:30). Pre-review BASE=main + MASKING : sites MASKING = exactement
  les 2. Autres FAIL à corriger avant G r3 : COMMITS (d4e64714 « Revert … » non conventionnel → retirer la paire
  d4b84ee6+d4e64714, effet net nul, par rebase avant G r3), TESTS (4 Test_Raw_Values_Of_Foreign_Handle_Is_Empty sans
  --@covers), FORMAT (~20 fichiers dont os_ingress_decoding.adb ; make format puis revert hors périmètre). boundaries.md :
  112 lignes > 120 préexistantes (hors périmètre, non touchées).
- Revue Terra aveugle 8201c9a3 (04ba0e60) = **DO NOT SHIP** (refus tâche « preuve os_ingress » = 1) : P1 wrappers POSIX
  Argument_Scalar_Count / Argument_Octets_Before n'établissent pas la nouvelle Pre de longueur. → **O-U3-33** (correction
  attendue par la revue, modèle Argument_Text, paquet privé) : Pre `Argument_Length (Index) <= MAX_INPUT_LENGTH`.
- A28 (humain) = A ; O-U3-31 approuvé (questions.md).
- Codeur cff56722 : REBASE `--onto 437b02a6 d4e64714` (paire d4b84ee6+d4e64714 retirée, arbre identique vérifié ;
  anciens → nouveaux hashes : tous les commits après d4e64714 réécrits, dont 04ba0e60 (relu) et A21/A22). c5d3f781
  (O-U3-33), 832b0ea6 (4 tests --@covers none), 3b6f68ee (format). Gate 3b6f68ee vérifié : prove 0 (all proved 7
  crates), prove-diff common/style/cli 0, test-cli 0 (3133), pre-review BASE=main 0 (MASKING = 2 sites admis).
  Reste : integers_tests.adb:810 cite llr_8_parse.60 à tort (→ lot A28).
- Suite : Sonnet neuf A28 + O-U3-31 + integers .60 ; revue Terra aveugle (437b02a6..HEAD, range-diff).

## Session 12 (2026-12-07, orchestrateur Opus 5.5) — reprise après fermeture de la session 11 (~14:30, démon Paseo)
- État non écrit par la session 11 (transmis par le parent) :
  - Revue Terra aveugle dc6d9b6e (437b02a6..3b6f68ee, range-diff du rebase, A21, A22, preuve os_ingress + O-U3-33,
    --@covers, format) = **SHIPS, 0 finding**. Tâche « preuve os_ingress » close (refus = 1).
  - Codeur Sonnet A28 a35ef0b3 (refus G2 = 2) : 10ca5e4f (integers --@covers), 0a2aaea8 (O-U3-31 Raws_Of évalué une
    fois), 4f1475ce (A28 flag nié : Is_Negated, llr_8_parse.66, test Root.Run deux polarités, CHANGELOG). Non relu.
  - Gate local 4f1475ce (vérifié par le parent, ~/.cache/aclida-local-gate/feat-utf8-u3-ingress-raw/) : test-cli 0,
    prove 0, pre-review 0 ; **prove-diff-cli 1 : 2 NEW** aclida-cli-command-options.adb (« in inlined expression function
    body at command-options.ads:N » + « predicate check might fail, cannot prove Value_Count (Opt) = 0 »), introduits par
    A28 ; **coverage 2 : seule régression aclida-cli-arguments.adb 13 → 14** (reste ≤ baseline, A21 appliqué).
- Prochaines actions : diagnostic Terra aveugle (2 NEW + arguments 14) → correctif Sonnet → revue Terra aveugle A28 +
  O-U3-31 → G r3 tour (sans cache de preuve) → ci-local-fast VPS → rapport « prêt à merger ».
- En vol (lecture seule, parallèle) : Terra fd4ba8e7 diagnostic aveugle 2 NEW command-options + arguments 13→14 ;
  Terra 6dd0572f revue aveugle 3b6f68ee..4f1475ce (A28 + O-U3-31 + 10ca5e4f). Codeur a35ef0b3 « closed » → correctif par
  Sonnet neuf (refus G2 = 2 ; prochain refus → Opus).
- Revue Terra aveugle 6dd0572f (3b6f68ee..4f1475ce) = **DO NOT SHIP** → compteur G2 : **Haiku 2/2, Sonnet 1/2** (correction
  parent) → correctif par Sonnet (a35ef0b3 si joignable, sinon neuf) ; Opus seulement au 2e refus sur Sonnet. P1 2 NEW prove-diff-cli ; P1 couverture
  arguments 13→14 ; P2 llr_8_parse.yaml:1308 > 120 col. Fond A28 jugé correct (polarité Present → Is_Negated →
  Make_Occurrence, seul chemin ; test discriminant ; 2 API publiques ajoutées = A28) ; O-U3-31 homogène 5 familles.
- Diagnostic Terra aveugle fd4ba8e7 : 2 NEW = même obligation, command-options.adb:452 (retour Make_Occurrence, prédicat
  Recorded_Option .ads:520-532 exige Value_Count = 0 pour un flag) ; cause 4f1475ce (branche Make_Negatable_Flag dont la
  Post .ads:264-273 ne dit que Kind, contrairement à Make_Flag .ads:256-260). 0a2aaea8 sans lien. Couverture :
  arguments.adb:397 stmt `Store_Environment_Ingress(...)` (corps par défaut de la primitive) non exécuté ; introduit par
  A27 a401b2c6 (dernier gate couverture antérieur = 63a42533, avant A27) ; atteignable par extension publique
  d'Environment_Variable sans redéfinition.
- **O-U3-34** (consensus avec l'inventaire aveugle fd4ba8e7, sans recommandation de sa part) : correction LOCALE seulement
  (auxiliaire privé de construction à contrat local, ou restructuration du corps) ; renforcer la Post publique de
  Make_Negatable_Flag = contrat public non décidé → si local impossible, le codeur s'arrête → question A29.
- **O-U3-35** (consensus fd4ba8e7 ; précédent O-U3-30) : test via dérivée concrète de test d'Environment_Variable sans
  redéfinition (tests/src), appel de la primitive héritée ; pas de changement d'API (rendre abstraite = public, rejeté).
- Codeur Sonnet a35ef0b3 (correctif DO NOT SHIP 6dd0572f) : F1/F2/F3 CONFIRMÉS corrigés. Gate a46c1f18 vérifié (.rc/.meta) :
  test-cli 0 (3135/3135), prove 0, prove-diff-cli 0 (0 NEW), coverage 0 (none grown, baseline intacte). Mon commit docs
  617d2ce7 avait embarqué son correctif F1 (commit -a pendant son écriture : à éviter, `git add` du seul notes.md) →
  scindé par moi, arbre identique vérifié (git diff a46c1f18 HEAD vide) : 86206ca5 fix(cli) F1, 5c7c4f14 docs, 7d2a7d1b
  style, 75a4fc36 test F2 (dérivée de test, --@covers none), 8f3fb24f docs(reqs) F3. Gate a46c1f18 vaut pour 8f3fb24f
  (même arbre). → revue Terra aveugle neuve 3b6f68ee..HEAD (A28 + O-U3-31 + correctif).
- Revue Terra aveugle 029327bd (3b6f68ee..8f3fb24f) = **SHIPS**, 0 finding. Tâche A28 close (G2 : Haiku 2/2, Sonnet 1/2).
  main = 43c95630 = base → pas de rebase. → G r3 tour (runner Haiku neuf, preuve sans cache) sur 07c43d80+.
- G r3 tour (runner e42ee919, 86bc7b57, caches de preuve renommés, aucun seed) : 20 .rc vérifiés par moi (ssh) : 18 à 0
  (prove 0 sans cache 523 s, 7 prove-diff 0, coverage 0, e2e 0, test-cli 0, flow 0, reqs 0, dco 0) ; **pot 1** (.pot non
  régénéré : seules les références `#:` src:ligne décalées) → régénéré par moi (regen_pot.sh, --check 0, aucun msgid
  changé) ; **pre-review 2** : TREE = dossier `.proof-cache.pre-gr3-20261207` non ignoré (artefact du renommage) ;
  MASKING = les 2 sites A22 + tools/coverage_baseline.json (A21) = état admis (le preset ne passe pas
  PRE_REVIEW_ALLOW) ; COMMITS/TESTS/TRACE/FORMAT PASS. Heartbeat supprimé.
- Suite : tour — sortir les dossiers *.pre-gr3-20261207 du worktree, relancer pot + dco + pre-review:BASE=main sur le
  nouveau HEAD ; local pre-review BASE=main PRE_REVIEW_ALLOW=MASKING ; puis ci-local-fast VPS.
- Complément tour (runner 12d0a342, 82058c69) vérifié : pot 0, dco 0, reqs 0, pre-review 2 (seule MASKING, admise A21/A22 ;
  TREE PASS après déplacement des caches renommés vers ~/cache-pre-gr3-20261207/ sur la tour) ; pre-review local
  PRE_REVIEW_ALLOW=MASKING 0.
- Parent : CHANGELOG à compléter dans U3 ; waiver:3.5 → point humain avec diff ; Pre longueur env + Read volatile →
  section « contrat public à valider ». waiver:3.5 : supprimé en entier par 8d5e0b5f (2026-12-05, motif
  W-TRACE-WAIVER-REDUNDANT : feuille réalisée par hlr_2_cli_parsing.11 / hlr_6_cli_env_config.6) alors que plan.md:57
  disait « réduit à U3w » ; signoffs.yaml:17-19 orphelin ; pas de décision humaine → à valider.
- Codeur Haiku 0dc9215a : CHANGELOG (docs seul) ; pre-review local 0, validate-reqs 0. Revue Terra aveugle d3f97cc3 =
  **SHIPS** (P3 « returns » → procédure : corrigé par moi, amend) → 5cd25b51. Pas de G r3 complet pour ce commit docs.
- Brouillon du rapport « prêt à merger » : /tmp/u3-ready-to-merge.md (Sonnet 9f05d119). En vol : runner VPS 546390e1
  ci-local-fast sur 82058c69.
- ci-local-fast VPS (runner 546390e1) vérifié par moi (ssh) : RC 0, head 82058c69, 2029 s, 6 jobs act succeeded.
- **LOT PRÊT À MERGER** : rapport workflow/utf8-u3/ready-to-merge.md (Sonnet 9f05d119, relu). Décision de merge = humain.
  Aucun agent en vol. Points humains : contrats publics §1 (1.1 Pre longueur env et 1.2 Read volatile sans réponse
  tracée), waiver:3.5 + signoffs.yaml:17-19 (§4 bis), HLR/LLR §4, annexes §6.

## Session 12 — 2026-12-08 : réponses humaines
- A29 (Pre longueur env + Read volatile validés tels quels), A30 (suppression waiver:3.5 acceptée ; retrait de l'entrée
  orpheline signoffs.yaml:17-19 dans un commit dédié, décision humaine explicite relayée par le parent), A31 (merge +
  push par le parent ; HLR/LLR §4 validées). Consignés dans questions.md et ready-to-merge.md (statut VALIDÉ).
- Suite : commit signoffs dédié, puis validate-reqs, trace-check, pre-review local (MASKING) au premier plan ; HEAD final
  au parent. Ni merge ni push par l'orchestrateur.
- a2d70d67 (A29–A31 consignés), d3728f7a (signoffs.yaml : entrée waiver:3.5 retirée, 4 lignes, rien d'autre). Gates au
  premier plan sur d3728f7a, RC lus par moi : validate-reqs 0, trace-check 0 (53 fichiers, 0 erreur), pre-review
  BASE=main PRE_REVIEW_ALLOW=MASKING 0 (6 PASS, 245 commits). **Lot U3 clos côté orchestrateur** ; merge ff + push = parent.
