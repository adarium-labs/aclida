# utf8-u5d — notes de passation

Lot U5d (ADR-0045, `workflow/utf8-string-type/migration-plan.md` l. 49) : migration UTF-8 des unités `help*` (10),
`completion*` (26), `command-serialization*` (2), `shortcuts*` (5) de `libs/cli`, avec tests et traces
`requirements/` ; sites `Conversion_Boundary.To_Wide` (22) remplacés par le décodage `Aclida.UTF_8` ; simplification
du dump IR `llr_21_command_ir_json_dump.12` ; adaptations mécaniques laissées par U5b (report U5b § Hors périmètre).
Gate de merge : lot gate (migration-plan l. 66-69) + `prove-diff CRATE=cli` NEW = 0 au VPS + ligne de clôture du brief.

Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5d`, branche `feat/utf8-u5d-help-completion`, base main =
origin/main = `14a155d4`. Orchestrateur : agent dc97e891 (wks_2ab60b295c7358b5). Parent : agent
`0f56a99f-5c28-4a44-9d69-e8b886667807` (serverId `srv_tKppX7rQUaTw`). Lot frère U5c : orch 2795e16b, worktree
`2sulhz1d/utf8-u5c` (lecture seule ; coordination par le parent). FORMAT : orch caf75d16, branche style/format-drift.

## Périmètre (humain, ne se rouvre pas)
- Possédé : unités ci-dessus, leurs tests Ada, traces `requirements/`.
- O-P-1 (parent + Astra b99effa8) : fichiers des sites Short_Name RÉSERVÉS à U5c jusqu'à son merge : help builder
  (~:398), completion engine (~:337), command-serialization .ads (~:372), tests completion (~:524), plus
  `aclida_completion_tests.adb:4123,4133` (backlog O-U5b-19 attribué à U5c). Liste exacte : relayée par le parent.
  D'ici là, fichiers INTERDITS. Après merge U5c : rebase sur main, partie dépendante.
- API errors/i18n/diagnostics/parsing migrée par U5c : ce qui en dépend attend U5c (ou pont local temporaire si Codex
  le confirme) ; ne pas modifier ces unités.
- Interdit : `tools/`, `Makefile`, `.github/`, tout `.gpr`, tout `alire.toml` (besoin → question au parent).

## Séquencement
- FORMAT (gnatformat de tout le dépôt) merge d'abord. AUCUN commit de code avant annonce du merge FORMAT par le parent
  et rebase sur main. D'ici là : planification, exploration déléguée, avis Codex, plan.md, questions.
- Ordre de merge FORMAT → U5c → U5d. Tour hors ligne ; VPS paseo-agents (srv_o6Z0bY7MONr7) pour tout ; créneau de
  clôture demandé au parent.
- Clôture (après rebase sur U5c mergé), chaque ligne un RC vérifié par moi sur le SHA final : prove-diff CRATE=cli
  (crate entière) NEW = 0 au VPS + ligne du plan + check-coverage, check-client, sondes CI (check_help_surface.sh,
  check_framework_only.sh, check_execution_context.sh), test-cli, e2e, pre-review BASE=main, dco, ci-local-fast.

## Règles permanentes (recopiées de workflow/utf8-u5b/notes.md l. 19-108, précisions du brief U5d 2026-12-22)
1. Délégation : avis Codex À L'AVEUGLE AVANT toute décision non purement de planification (forme d'API, contrat,
   interdit, test, classification), même « application d'un précédent » (Astra `codex/gpt-6.2-astra` thinking high
   pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification/atteignabilité), problème
   donné sans options ni recommandation. Avis identique au mien → je décide sans question, en O-U5d-n (verdict + faits),
   listée dans report.md § « Décisions prises sans l'humain ». Question OBLIGATOIRE (via le parent, dès qu'elle se
   pose) : merge ou push ; baseline ou exemption (PRE_REVIEW_ALLOW compris) ; API publique non prévue par le plan ou
   une ADR ; CONOPS ou nouvelle ADR ; fait démenti après une décision humaine ; toute DIVERGENCE moi/Codex. Échelle
   d'escalade épuisée : si une revue Codex bornée confirme la correction, elle s'applique.
2. Questions : en français, autoportantes (projet, lot et ce qu'il fait, comportement actuel avec exemple, ce qui est
   décidé, options avec coût/réversibilité/impact, recommandation, ce qui se passe sans réponse ; aucun sigle seul).
3. Rôles : codeur Haiku 5.5 neuf par tâche (profil Codeur) ; relecteur Terra neuf par round, à l'aveugle (diff + spec
   + décisions, jamais ma conclusion) ; seuls P0/P1 comptent comme refus ; escalade 2 refus → Sonnet 5.5 neuf → 2 refus
   → Opus 5.5 → parent. Au plus 2 sous-agents vivants ; archiver tout agent fini. Chaque prompt codeur exige Serena MCP
   (symbols overview, find_symbol, références, éditions par symbole, diagnostics). Je ne code jamais moi-même.
4. Builds : tout build/test local sous `flock /tmp/aclida-heavy.lock` et `-j2` ; packet codeur commence par cette
   commande imposée ; build sans flock = refus du livrable. Versions vérifiées DANS `alr exec -- bash -c` depuis le
   crate. En local : compilation et tests ciblés seulement ; gates complets sur le VPS par `gmake remote-gate`. Avant
   chaque commit et gate : `awk 'length > 120'` sur les fichiers modifiés (vide) + compilation des tests.
5. Preuve : tout codeur qui touche une spec, un contrat ou du code fantôme passe `prove-diff` de la CRATE ENTIÈRE (cli ;
   common et style si common touché) AU VPS = seul verdict ; le local n'est pas un verdict ; une revue ne remplace pas
   la preuve. Interdits : budget (--steps/Proof_Switches), Assume/Annotate, code défensif (Pre/sous-types/not null à la
   place des gardes), baseline ou exemption sans accord humain (diff exact). Rendre opaque ou isoler un lemme dans une
   petite unité privée est permis. Code inatteignable → humain. Jamais Ada.Strings.Unbounded pour stocker (si la preuve
   l'exige → question). Verdicts de preuve après `--clean`. AoRTE.
6. Gates distants : `gmake remote-gate DETACH=1 REMOTE_ARGS="heziode@paseo-agents <BRANCHE> <étapes>"` — toujours sur
   la BRANCHE poussée, jamais sur un hash ; puis `gmake remote-gate-wait RUN=<id>` répété (runner Haiku,
   engine/workflow/runner.md) ; `env -u COLORFGBG`. check-coverage, check-client et sondes CI AVANT la clôture (leçon
   U5b : couverture vue trop tard). Vérifier moi-même chaque .rc et le SHA testé.
7. Attente : codeurs/runners attendent au premier plan en boucles bornées (< 10 min par appel), jamais de moniteur en
   arrière-plan ; jamais `pgrep -f` sur un motif de leur propre commande. Moi : pas de polling ; agent muet → vérifier
   .rc, git log, ps, puis relancer par send_agent_prompt.
8. Hôtes partagés (VPS paseo-agents, tour pc-amd-wsl) : rien ne se supprime sans accord humain (via parent) ; pas de
   `alr toolchain --select` ; pas de modif persistante.
9. Commits Conventional Commits, `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par
   fichier. Ni merge ni push vers main/origin. Pousser la branche vers les bares VPS pour les gates : permis.
10. Pas de handoff à 120k ; notes.md à jour (décisions, agents en vol, verdicts, refus, prochaine action). Vers ~800k
    de contexte : HANDOFF complet ici et prévenir le parent, qui me remplacera.
11. `prove-unit` = diagnostic seulement (RC 1/2 dès qu'un finding reste, même en baseline) ; verdict = `prove-diff`
    de la crate entière au VPS.
12. Toute unité AJOUTÉE sous libs/<crate>/src/ déclare son SPARK_Mode, spec ET corps (instanciation : `pragma
    SPARK_Mode (On);` de configuration). Ne PAS ajouter de SPARK_Mode aux corps existants qui n'en ont pas (ex.
    completion-shells-registry.adb) : sujet porté par le parent.
13. Étape `prove` de remote-gate FROIDE par construction ; dérogation pre-review seulement
    `pre-review:BASE=main:PRE_REVIEW_ALLOW=<CAT>` sur décision humaine ; `--resume` = même commit ET même commande.
14. Flux runner : `DETACH=1` → `state=accepted run=<id>` → `remote-gate-wait RUN=<id>` répété (≤ 90 s par appel) ;
    décider sur la ligne `state=` ; plafond d'appels → rapport HANDOFF, attente confiée à un runner neuf ; pilote mort
    → commande `--resume` du message.
15. L'orchestrateur ne code jamais lui-même, même un reformatage. Packets : `gmake format` APRÈS le dernier edit et
    AVANT le commit, puis `git status` vide (revert des fichiers hors périmètre reformatés).
16. Changement visible dans une spec PUBLIQUE non décidé → question humaine même si la revue le juge justifié ;
    privé/interne → consensus. AoRTE : pas de « inatteignable en pratique » ; borne prouvée en amont (Pre/sous-type
    ou diagnostic ordinaire au point d'entrée), jamais une garde défensive.
17. Aucune unité ne prend de pragma `Assertion_Policy … Ignore` sans nouvelle question humaine.
18. Toute décision non purement de planification passe par un avis Codex aveugle AVANT d'être prise ; toute question
    humaine est ENVOYÉE au parent dès qu'elle est posée.
19. Messages au parent TOUJOURS par send_agent_prompt avec `notifyOnFinish: false` (jalons, questions, blocages, prêt
    à merger). Ne pas répondre aux simples résumés du parent (sans « Parent — »).
20. Avant de lire un avis Codex, écrire MA position ici (comparaison aveugle).
21. (parent 2026-12-23) Une revue sans P0/P1 n'est pas un refus ; les P2 se corrigent SANS BLOQUER : le sous-lot
    suivant peut démarrer, la correction des P2 est vérifiée au round suivant ou à la revue du sous-lot suivant.
23. (parent 2026-12-23, RÉÉCRITE le même jour) PAS de `gmake prove-unit` local dans les packets : il lance une
    preuve à froid de style, aclida_terminal et toute libs/cli (~1 h 30, verrou heavy tenu, mesuré par U5c).
    Diagnostic de preuve = `prove` + `prove-diff-cli` au VPS (DETACH=1) après CHAQUE sous-lot qui touche du SPARK.
    Réparation de preuve P3 (8 NEW) : Sonnet 5.5 d'emblée (décision orchestrateur, annoncée au parent).
24. (HUMAIN, accord permanent A-P-Repr, 2026-12-23, lots U5c/U5d) Une précondition publique de REPRÉSENTABILITÉ
    (borne de longueur qui exclut un débordement à l'exécution) se décide par consensus orchestrateur + Codex
    aveugle, SANS question humaine, à trois conditions : aucun appelant réel touché, un test, cas listé au rapport
    de merge (§ décisions sans l'humain). Tout autre changement de contrat public reste une question humaine.
    (Q-U5d-P4-2 n'en relève pas : c'est une exception à l'AoRTE / un contrat de capacité, pas une Pre locale.)
25. (parent 2026-12-26) Tout NOUVEAU type ou sous-programme PUBLIC non prévu par le plan/ADR → question humaine
    AVANT le commit, même avec consensus Codex.
26. (parent 2026-12-26) `gmake test` complet dans les packets via ctx_shell avec timeout_ms 3600000, au premier
    plan, sous flock, -j2 (setsid refusé ; RAM locale 16 Go).
27. (parent 2026-12-26) check-coverage au VPS dès la fin de D4, AVANT la clôture ; ci-local-fast toujours au VPS,
    jamais en local ; aucune branche-repère avec worktree VPS sans la signaler au parent ; disque VPS > 85 % → le
    prévenir.
28. (parent 2026-12-27, précédent U5c O-U5c-7 : llr_1_cmd.66) Ajouter une LLR ou une clause SOUS une HLR existante
    pour tracer des lecteurs/constructeurs publics UTF-8 se décide par consensus moi + Codex aveugle, sans question
    humaine (pas de signature formelle pour une LLR rattachée à un parent). Question humaine seulement si une HLR
    nouvelle, une HLR `derived: true` ou la CONOPS doivent changer. LLR ajoutées listées au rapport.
22. (leçon P2 fix r1) Chaque packet codeur exige build/test au PREMIER PLAN dans le tour, jamais de fin de tour
    pendant qu'une commande tourne (un codeur a fini sur un test en arrière-plan au log vide).

## Journal
- 2026-12-22 : lancement. Lecture CLAUDE.md/AGENTS.md, migration-plan, report U5b, notes U5b, handoff parent O-P-1.
  Exploration déléguée (Explore, inventaire 43 unités, To_Wide, Short_Name, dépendances U5c, IR dump).

- Inventaire (Explore, HEAD 14a155d4) — faits clés :
  - 43 fichiers, 804 refs String_Type. Corps Off porteurs : help-renderer.adb (101), command-serialization.adb (74),
    help-builder.adb (71). Corps analysés : help-list_layout.adb, completion-shells-backend, registry (local On), help.adb.
  - `Conversion_Boundary.To_Wide` : 23 sites au total, 6 seulement dans U5d (serialization.adb:159, :1320 ;
    completion-engine.adb:574, :578 ; help-list_layout.adb:262 ; help-renderer.adb:191). 17 hors périmètre (arguments
    ×2, root_command ×1, arity ×5, code_point_slice ×1, diagnostics-rendering ×8). Le « 22 » du brief/plan = total.
  - Dépendance U5c : `I18n.Call_Sites.Tr/Tr_Template/Tr_Template_ST` (String_Type) appelés dans 8 fichiers :
    builder 41, renderer 19, help 16, list_layout 8, shortcuts 6, install 4, engine 2, registry 1. Parser :
    completion-engine (`Option_Def`, `No_Short_Option`). errors/diagnostics : aucun `with` direct.
  - Plan U5c (lecture seule, workflow/utf8-u5c/plan.md) : S3 « i18n + appelants » ⇒ U5c touchera les 8 fichiers Tr ;
    réservations Short_Name (S4b) : help-builder.adb 399-461/720-783/824 ; completion-engine.adb 68-92/371-417 ;
    serialization.ads 374/881 ; serialization.adb 220/548-550/618/693/1370-1410/1514-1534 ;
    aclida_completion_tests.adb 585/931/963/2595 (+4148/4158, ex-4123/4133, S5c). S4b touche aussi types-constrained-*
    (qui `with Aclida.CLI.Completion`), arguments, context, root_command.
  - Lignes réservées dérivées : tests completion ~:524 → :585 ; 4123/4133 → 4148/4158.

- 2026-12-22 (parent, relais U5c, O-P-1 affiné) : réservation au niveau SITE (num. à 14a155d4) : help-builder.adb
  399-461, 720-783, 824 ; completion-engine.adb 68-92, 371-417 ; serialization.ads 374, 881 ; serialization.adb 220,
  548-550, 618, 693, 1370-1410, 1514-1534 ; aclida_completion_tests.adb 585, 931, 963, 2595, 4123, 4133. Le reste de
  ces 4 fichiers est migrable avant U5c en GARDANT le type du nom court et en migrant autour (rebase mécanique) ; une
  migration qui forcerait un site réservé attend U5c (ou question parent). Commit U5c touche aussi arguments,
  command-options, parsing-*, root_command, context, types-constrained-*, ~50 tests, ~22 exemples, guide, llr_8.
  Écart à signaler au parent dans le message de plan : à 14a155d4, les `To_UTF_8 (From_Env.Path)` (O-U5b-19) sont
  aux l. 4148/4158 (4123 = Register_Routine, 4133 = littéral Raw_Home) d'après l'inventaire Explore.
  Transmis à Astra 252abe29 (steer, fait seul). Position ci-dessous à réviser après l'avis (règle 20 : la position
  initiale reste telle quelle, écrite avant).

## Position (écrite AVANT l'avis Astra sur le découpage, règle 20)
- Indépendant de U5c = ce qui ne touche ni fichier réservé, ni fichier appelant Tr (U5c S3 les modifie), ni API
  parser. Seul candidat substantiel : la pile shells de completion (completion racine, shells-arguments, backend,
  4 backends, shells, builtins, detect) ; install (4 Tr) et registry (1 Tr) l'y rejoignent seulement avec un pont
  local temporaire sur les 5 résultats `Tr` (à confirmer Codex) — sinon dépendants. Condition : le fichier réservé
  aclida_completion_tests.adb doit compiler sans modification (enveloppes identité `To_String_Type`) ; sinon I1 passe
  en dépendant. Appelants hors périmètre (types-constrained-*, arguments, root_command, exemples) : adaptations
  mécaniques (précédent O-U5b-1, à reconfirmer), conflits textuels avec U5c S4b résolus par U5d au rebase.
- Dépendant de U5c : famille help (5 unités, un seul passage par unité, renderer/list_layout dépendent de layout),
  completion-engine (+ tests completion), shortcuts (serialization.ads réservée `with Shortcuts` ; shortcuts.adb Tr),
  command-serialization (+ To_Json_String par décodage `Aclida.UTF_8`, llr_21.12, 2 To_Wide), retrait des ponts I1,
  traces requirements, clôture.
- Les 17 To_Wide hors périmètre restent à leurs lots propriétaires (diagnostics = U5c ; arity, code_point_slice,
  root_command = U5e ; arguments = reliquat U5b → à attribuer par le parent) ; retrait de Conversion_Boundary au
  dernier consommateur (pas U5d).
- Avant le merge FORMAT : seulement planification et vérifications en lecture (compilation de la condition I1 par
  un explorateur, sans commit).

## Avis Astra 252abe29 (aveugle, lu APRÈS la position ci-dessus)
- Pré-lot avant U5c limité aux sites dont les deux côtés ont déjà leur type final : seul `completion-engine.adb:578`
  (`Get_Delimiters` déjà UTF-8 → `To_String_Type` → `To_Wide`) remplacé par `Aclida.UTF_8.Case_Mapping.Decode_Run`,
  résultat local `Wide_Wide_String` gardé ; test délimiteur multi-octet. :574 (`Partial` en String_Type) reste au moteur.
- PAS de pont `Tr` : 97 appels ; convertir le résultat laisse `Msgid`, `Default`, `Param_Array` ; travail refait au
  rebase sur les mêmes expressions.
- Après U5c, ordre : (2) Shortcuts + Handle.Callbacks (+ tests shortcuts) ; (3) Completion, Engine, Shells et enfants,
  Install, au même point compilable (profils fournisseurs passés par 'Access, 4 formateurs ; octets bruts HOME/XDG_*
  préservés) ; (4) Help.Layout, Help + IR, Builder, List_Layout, Renderer en un groupe (Hanging_Wrap force les
  appelants ; distinguer octets / points de code de Pad_Right / colonnes) ; To_Wide 262/191 avec leur champ ;
  (5) Command.Serialization spec+corps, To_Json_String (.12), To_Wide 159/1320, tests ASCII/contrôles/BMP/astral.
- Corrections d'inventaire : 8 specs types-constrained-* `with Completion` ; To_Wide 6 + 17 = 23 ; 4123/4133 =
  Register_Tests et un pragma, conversions visées à 4148/4158. Chaque merge : toute la suite cli compilée, traces,
  prove-diff cli NEW = 0.

## Décisions
- O-U5d-1 (planification, 2026-12-22) : découpage = avis Astra. Pont `Tr` : convergence (ma position le
  conditionnait à Codex ; refusé). Pré-lot : DIVERGENCE initiale (ma position : pile shells indépendante) levée en me
  ralliant à Astra (les profils de fournisseurs par 'Access lient Completion/Shells au moteur, qui dépend du parser et de
  Tr ; mon S0b aurait seulement retardé ce constat). Écart à lister au rapport. Conséquence : la partie indépendante se
  réduit au site engine:578 ; U5d est de fait sériel après U5c → signalé au parent.

- 2026-12-22 (parent, après envoi de mon plan, messages croisés) : réservation U5c CORRIGÉE par SOUS-PROGRAMME
  (remplace les lignes ; détail utf8-u5c notes.md § Liste réservée, commit 5e8f276f ; mes 585/4148/4158 confirmés) :
  help-builder Build_Left_Column, Fill_Options_Section, Fill_Inherited_Options_Section/Same_Name ; engine
  Find_Chain_Option, Classify_Option_Word, Get_Option_Completions (+Append_Command_Options), Generate_Normalised
  (+Collect_Already_Used) ; serialization.ads composant Version_Short_Name (Dump_Options, Dump_Input) ;
  serialization.adb Make_Dump_Input et, dans Serialize_To_JSON, Short_Spelling, Display_Name, Same_Option_Key,
  Emit_Short_Alias, Emit_Feed_Option, Emit_Def_Option ; 24 procédures de aclida_completion_tests.adb (liste parent).
  U5c S3a change le profil de Tr et n'adapte QUE l'expression d'appel (builder 39, renderer 12, help 9, list_layout 5,
  shortcuts 6, install 3, engine 2, registry 0). RÈGLE PARENT (planification) : les fonctions appelant Tr sont
  migrables avant U5c en gardant intacte la forme `Tr (...)` (conversion autour, résolue au rebase) ; sous-programmes
  Short_Name intouchables. → lève les raisons (a) de O-U5d-1 ; le parent l'a décidé contre l'avis Astra « pas de
  pont » (à lui signaler). Faisabilité par groupe confiée à un Explore (réservé touché ou non).

- Faisabilité (Explore, 14a155d4, lecture seule) : G1 Shortcuts LIBRE (appelants serialization 480-530, 2381-2389 non
  réservés ; `out` String non contraint inutilisable → autre forme) ; G4 Help.Layout LIBRE ; G2 shells LIBRE sauf
  `Completion.Append` (engine:355), `Completion_Item.Value/Description` (engine:303, 787-791), App_Name d'Install et
  `Resolved_Install_Path.Path` (Test_Home_Raw_Octets 4143-4157) ; G3 Engine quasi tout BLOQUÉ (lookups, Word_Array,
  Name_Vectors, Filter_By_Prefix…) ; G5 bloqué sur `Definition_Entry` Left/Right_Column, `Help_Section.Title`,
  `Append_Group_Entry`, `Build_Annotations` Env_Prefix (builder 751-904) ; List_Layout, Renderer libres ; G6
  `To_Json_String` + Emit_Quoted + Add_Dump_* + Document + composants Dump_Options/Dump_Input (même type des deux côtés)
  LIBRES ; helpers imbriqués Emit_Str, Emit_Element, Emit_Value_Holder, Dashed_Long_Name… BLOQUÉS.
- O-U5d-2 (planification, révise O-U5d-1) : plan v2 = P1 Layout+List_Layout+Renderer, P2 Shortcuts, P3 shells libres,
  P4 serialization libre (To_Json_String .12), P5 engine:578 avant U5c ; D1..D6 après. Écart « one pass per unit »
  assumé (Backend, Serialization, Engine touchés 2 fois) ; ponts autour de Tr par règle parent. Formes d'API non
  mécaniques (ex. `out` de Try_*) → avis Codex aveugle avant chaque packet.

## Position P2 (forme d'API Shortcuts/Callbacks, écrite AVANT l'avis Astra)
- `Try_Lookup/Try_Name/Try_List` restent des procédures (Global In_Out World, pas de fonction SPARK). Les `out`
  texte (`Result` de Try_Name, `Exception_Name`, `Exception_Message`) ne peuvent pas être `UTF_8_String` non
  contraint : regroupés dans un paramètre `out` d'un type PRIVÉ (texte stocké `Stored_String`/`Aclida.UTF_8_Storage`
  en partie privée) + accesseurs fonctions `UTF_8_String` (`Raised`, `Exception_Name_Of`, `Exception_Message_Of`,
  `Name_Of`) ; `Raised : out Boolean` peut rester à part. Précédent ADR-0045 A9 / O-U5b-2 (records texte → privés +
  accesseurs) : conséquence d'A9, pas une API nouvelle non décidée. `Token` en `UTF_8_String` (mode in).
- Types publics de Shortcuts porteurs de texte (Lookup_Result, Entries, …) : même patron (privés ou composant privé
  + accesseurs `*_Of`), collections → type privé à éléments UTF-8 (O-U5b-3). Profils des fournisseurs utilisateur
  (Dispatch_*) en `UTF_8_String`. Exemples utilisateurs adaptés mécaniquement.

## Avis Astra 7b9162e7 (P2, aveugle, lu APRÈS ma position)
- Mécanique : entrées texte, résultats de fonctions, stockage privé (`Stored_String` pour éléments du vecteur,
  Pair_Token, Provider_Name, File_Path ; To_Stored/Value) ; `Token_Vector`, `Entries`, `Lookup_Result`,
  `Result_Type` DÉJÀ privés ; garder la borne `T'Length <= MAX_INPUT_LENGTH` d'`Append (Token_Vector, …)` ; vérifier
  `"file:" & chemin` ; `List` profil inchangé ; Handle sans texte.
- Sorties `Try_*` : type privé `Callback_Text` (Stored_String) + `Value return UTF_8_String`, remplaçant UN PAR UN
  Exception_Name, Exception_Message, Result de Try_Name ; pas de regroupement (= décision d'API) ; profil à valider
  par l'humain. Messages d'exception via `Text_Seam.Message_Text` + MAX_INPUT_LENGTH avant stockage (une conversion
  directe au sous-type pourrait lever dans le gestionnaire). Sorties d'exception vidées à chaque appel réussi.
- Appelants : lire `Value` après dispatch (sérialisation 491, root_command 724) ; garder les ponts aux frontières
  encore anciennes (`Bind_Shortcuts` 2 `out String_Type` root_command.ads:574, `Callback_Outcome`, Tr) ; migrer
  doubles de fournisseurs, Test_Load/Test_Save ; retirer les conversions de littéraux dans command-shortcuts et
  showcase_app. Commentaire de Handle faux (le sérialiseur utilise Try_Name/Try_List).
- Comparaison : DIVERGENCE (moi : regroupement B, conséquence d'A9 ; Astra : un porteur par sortie A, validation
  humaine). Je me rallie à A → Q-U5d-1 (questions.md) envoyée au parent. P2 en attente ; P1, P3-P5 non affectés.

- 2026-12-23 (parent) : FORMAT mergé + poussé, main = origin/main = c60a125f ; branche rebasée (tête 1e1dac3a ;
  .serena/project.yml local mis de côté par copie /tmp, restauré). A-U5d-1 = A (questions.md). To_Wide
  arguments.adb:627, :703 attribués à U5c (S2b). Écarts plan v2 (2 passages Backend/Serialization/Engine ; conversions
  autour de Tr contre Astra 252abe29) ACCEPTÉS par le parent, à lister au rapport.

## Avis Astra 26fa0ebb (Q-U5d-P1-1, aveugle, lu APRÈS ma position)
- Utiliser la surcharge publique existante `Aclida.Terminal.Display_Width (UTF_8_String)` (points de code, boucle
  Scalar_Count à pile constante ; spec On, corps Off, pas de Post numérique → justification par inspection, comme
  aujourd'hui avec anystrings). Seul Pad_Right appelle Code_Point_Length ; Visible_Width gardé ailleurs ; découpes
  sur espace/LF en indices d'octets ; Hanging_Wrap recopie des tranches UTF-8 complètes. Decode_Run écarté (tampon
  Run'Length larges). Contrat actuel trop faible (débordement à Width = Positive'Last) → renforcement à valider.
- Comparaison : divergence sur le moyen (moi : compteur local d'octets non-continuation) levée en me ralliant
  (réutilisation, aucune API nouvelle ; dépendance aclida_terminal déjà dans libs/cli/alire.toml:49). O-U5d-3.
  Réserve : « v1 approximation of columns » — si Display_Width passe un jour aux colonnes réelles, Pad_Right
  changera d'unité (à noter au rapport). Renforcement de la Pre → Q-U5d-P1-2 (humain, contrat public).

## P1 livré (codeur 4588a510, archivé) — 2026-12-23
- Commits : 0f62b2f0 (Layout), 19e47f74 (List_Layout), 3bdaf073 (Renderer, partiel), d2033046 (format),
  b870ebac (retrait des îlots SPARK_Mode Off ajoutés, refusés par MASKING). Tests locaux 3277/3277 ; help_demo et
  probe_help_surface compilent ; pre-review : TREE FAIL seul (mes notes non commitées), MASKING 5 NEEDS-EVIDENCE sur
  des îlots Off PRÉEXISTANTS dans des instructions modifiées (list_layout.adb 76, 89, 209, 320, 433).
- To_Wide 262 et 191 → `Decode_Run (Text_Seam.Message_Text_Of (Delimiters))` ; Conversion_Boundary plus importé par
  Renderer ni List_Layout. Quotage des délimiteurs encore via `From_Wide_Wide_String` (anystrings) → D3.
- Écarts : (1) Renderer partiel : accumulateurs et sortie de Render restent String_Type → reste de Renderer reporté
  à D3 (décision de planification, O-U5d-4) ; (2) `Pad_Right` rend un résultat à 'First = 1 (avant : Text'First),
  pour éviter un débordement d'index → à juger en revue ; (3) valeur limite exacte de la Pre non testée (allocation).
- Refus P1 : 0. Prochain : revue Terra r1 aveugle + runner VPS (build-dev test-cli e2e prove prove-diff-cli).

## Agents en vol
- (archivé) Terra r1 P1 3753dd0c (diff 08574204..b870ebac) : SHIPS ; F1 P2 (test multi-octet manquant pour
  Measure_Definition_Width, aclida_help_pipeline_tests.adb:619) → ajouté en étape 0 du packet P2. Refus P1 : 0.
- (archivé) Codeur P2 v2 1134e3f8 : commits 25e71107 (test F1 P1), 1397919d (Callback_Text), 4f134815 (API
  Shortcuts UTF-8 + exemples), 57da5ee9 (format), 0f5035b7 (covers). Tests locaux 3284/3284 ; exemples OK ;
  pre-review : TREE (mes notes) + 5 NEEDS-EVIDENCE P1 (îlots Off préexistants) ; sites U5c et expressions Tr_*
  intacts (auto-revue 6-7). Écart : Pre publique `Shortcuts.Create` `Path'Length <= Natural'Last - 5` → Q-U5d-P2-2
  (humain ; non bloquante, défaut A). root_command garde String_Type en interne (conversions aux appels).
- (archivé) Terra r1 P2 5d138e11 : DO NOT SHIP, P2 seuls (refus P0/P1 : 0) : F1 callbacks.ads:12 commentaire
  B-CB-1 faux (le sérialiseur passe par Callbacks) ; F2 handle.ads:23 « every provider call » faux (Add/Remove
  directs root_command ~3160/3209) ; F3 test du placeholder de message malformé > MAX_INPUT_LENGTH absent.
  Avis aveugle Pre de Create : « nécessaire, correcte et minimale » = concordant → Q-U5d-P2-2 envoyée au parent.
- (archivé) Codeur fix r1 P2 c3553b8a : F1 CONFIRMED 26c87133, F2 CONFIRMED 5416d16f, F3 REFUTED
  (MAX_INPUT_LENGTH = Natural'Last / 3 ≈ 715 Mo ; placeholder testé au seam, ingress_tests.adb:178-182) ; tests
  3284/3284. Signale docs/proof/boundaries.md:36 (« only calls of provider user code ») contredit par Add/Remove
  directs. 1er tour fini sur un test en arrière-plan au log vide → relancé au premier plan (leçon : à rappeler
  dans les packets).
- (archivé) Terra r2 P2 2f6f767a : DO NOT SHIP, P2 seul (refus P0/P1 : 0) ; F1/F2 vérifiés corrigés ; F3 ACCEPTED ;
  F4 (P2) boundaries.md:36 faux depuis avant le lot (Add/Remove directs déjà à c60a125f :3145/:3194).
- (archivé) Codeur fix r2 P2 ada287c3 : F4 CONFIRMED 3edde737 ; fait : Add/Remove sans bloc exception dans les
  handlers, exception capturée par Run_Handler (middleware_chain-callbacks.adb:270-273, callback-error, sortie 3)
  → pas d'item backlog.
- (archivé) Terra r3 P2 d9be2452 : SHIPS, F4 ACCEPTED, aucun finding. P2 revue close (3 rounds, refus P0/P1 : 0).
  P2 attend seulement son gate VPS (runner 4bd218c5 @427dc1fb ; delta ultérieur = commentaires/docs).
- (archivé) Runner P2 4bd218c5 : VPS run 71795734 @427dc1fb, state=ok gate_rc=0 ; build-dev 0, test-cli 0
  (3284/3284), e2e 0, prove 0, prove-diff-cli 0 (111 = 111, NEW 0). Vérifié par moi (final.rc 0, report).
  P2 = oracle-passed ; commits postérieurs 26c87133, 5416d16f, 3edde737 = commentaires/docs, couverts au gate P3.
- (archivé) Codeur P3 d81b1da7 : commit e6177a2b (40 fichiers ; pile shells UTF-8) ; tests 3287/3287 ; exemples
  custom_shell, completion_demo OK ; pre-review : TREE + 5 NEEDS-EVIDENCE P1 ; réservés intacts (23 corps de tests
  comparés à c60a125f). Choix : octets d'environnement restent String_Type (Stored_String exige UTF-8) ;
  accumulateurs via Aclida.UTF_8_Storage ; Shell_Name_Array → String_Vectors.Vector (O-U5b-3) ; unité privée
  nouvelle Ascii_Text (Lower/Upper/Trim ASCII, SPARK On) ; To_Upper anystrings → Ascii_Text.Upper ; bogue zsh
  Escape_Colon (ajout octet par octet) corrigé. ÉCART : primitif public `Generate_Install_Instructions` procédure
  → fonction SANS avis Codex → Q-U5d-P3-1 (texte du codeur, à réécrire : il signe « Orchestrateur : A »).

- (archivé) Astra 818c028b (Q-U5d-P3-1, lu APRÈS ma position) : procédure + porteur privé `Install_Instructions_Text`
  avec `Value` ET un constructeur public (backends utilisateurs) ; la fonction risque un nouvel échec de preuve
  (dispatch Display_Name/Usage_Example dans une fonction, ADR-0038) ; commentaire de backend.ads:62 périmé ; une
  seule redéfinition intégrée (Builtin_Backend, builtins.adb:71) ; custom_shell hérite du défaut. CONCORDANT avec ma
  position (+ constructeur) → Q-U5d-P3-1 bis envoyée au parent (API publique).
- (archivé) Runner P3 6d156227 : VPS run 7d043f81 @9a3988cc (forme A), state=failed gate_rc=1 (vérifié : final.rc
  1) ; build-dev 0, test-cli 0 (3287/3287), e2e 0, prove 0, prove-diff-cli 1 : 121 vs 111, 10 NEW :
  ascii_text.adb overflow `First + 1` ; backend.adb range `Left & Right` (résultat), predicate (Left/Right),
  2 × Always_Terminates implicite de Generate_Install_Instructions (dispatch Display_Name, Usage_Example → B' les
  supprime) ; backend.ads Post `String_Vectors.Element (Aliases'Result, Index)'Length <= Max_Name_Length` ;
  registry.adb Post `Storage.Length (Colliding) <= Max_Name_Length` (invariant de boucle), Pre
  `Within_Name_Bound (Value_Vectors.Element (Candidate_Aliases, Index))`, 2 predicate (Source, Value).
  → tâche P3-proof (codeur neuf) APRÈS le codeur B' ; puis gate VPS ; NEW = 0 exigé, sans baseline.
- (archivé) Codeur P3-fix B' b166780e : 7d25dbd7 (procédure + Install_Instructions_Text, Value, constructeur
  To_Install_Instructions_Text avec Post Value = Text ; Pre'Class App_Name'Length <= Max_Text_Length) ; tests
  3288/3288 ; custom_shell et completion_demo OK ; prove-unit (diag) : 2 Always_Terminates disparus ; restent
  backend.ads:243 (Post Aliases) et backend.adb:193 (Join Left & Right), hors de ses lignes. Écarts : > 3 auto-fix
  (compilation) ; test --@covers llr_20_shell.32 (à confirmer en revue) ; sign-off vérifié par moi (une seule
  ligne, identité git configurée).
- (archivé) Terra r1 P4 338b3a90 : DO NOT SHIP, F1 P1 (refus P4 : 1/2) : To_Json_String lève au-delà de
  Natural'Last / 6 (U+0000 → 6 octets ; Append Pre) ; fix = Pre publique → Q-U5d-P4-1 (humain). Avis : suppression de
  Test_Non_Scalar_Ingress_Replaced justifiée ; décodage 1-4 octets, échappements, minuscules, paires conformes ;
  aucun réservé touché.
- (archivé) Codeur Sonnet P3-proof bfe4c95d : 9e547c70 ; les 8 FIXÉS (Trim réécrit ; Join rebasé + Lemma_Join ;
  Aliases Clear ; Find_Collision invariants ; Within_Name_Bound opaque supprimée → Pre explicite ; Lemma_Lower_Well_Formed
  dans Ascii_Text ; Collision_Error lemmes de concaténation) ; lemmes `Ghost => Static` (convention failure_cut ;
  Ghost simple → erreur d'édition de liens) ; prove-unit 0 sur ascii_text, backend, registry (= base) ; tests
  3288/3288 ; backend.ads public inchangé ; Ascii_Text.ads (enfant privé) modifiée.
- (ancien) Codeur Sonnet 5.5 P3-proof (8 NEW, depuis e59819b5), 2026-12-23. Ensuite :
  gate VPS (prove-diff cli NEW = 0) + Terra r1 P3 sur c60a125f-relatif e6177a2b..fin (une seule revue).
- (archivé) Runner P3 v2 e48d4f8e : VPS run ab3995e7 @12905fba, state=ok gate_rc=0 (vérifié) ; build-dev 0,
  test-cli 0 (3288), e2e 0, prove 0, prove-diff-cli 0 (111 = 111, NEW 0). P3 = oracle-passed. Terra r1 P3
  65db4c52-0b80-4cce-a04e-9f2895df2a09 (e6177a2b + 7d25dbd7 + 9e547c70), 2026-12-23.
- Terra r1 P3 : DO NOT SHIP ; F1 P1 install.ads:145 surcharge Backend de Resolve_Install_Path_From_Environment migrée
  en UTF-8 « contre la décision » → REFUTED par moi (la contrainte ne visait que la surcharge Shell appelée par le
  test réservé Test_Home_Raw_Octets) envoyé au même relecteur pour ACCEPTED/MAINTAINED ; F2 P2 backend.ads:35
  commentaire String_Type/ADR-0006 périmé → CONFIRMED, au prochain codeur. Arbitrage du même relecteur : F1
  ACCEPTED (le test réservé passe Shells.Bash → surcharge Shell inchangée), VERDICT SHIPS. Refus P3 : 0. F2 en
  attente (prochain codeur, non bloquant, règle 21).
- (archivé) Codeur P5 92c82f73 : c4d0c2cf (engine:577-578 Decode_Run direct ; with Conversion_Boundary gardé pour
  Partial :575), 0a422216 (Test_Bash_Multibyte_Delimiter, U+2192, llr_20_shell.29, runtime_tests — non discriminant,
  garde-fou), a02a9617 (F2 P3 : note UTF-8 de backend.ads). Tests 3289/3289. Écarts mineurs : ctx_patch au lieu de
  Serena ; attente de verrou > 600 s (gate U5c) passée en arrière-plan par l'outil puis attendue ; binaire de tests
  non reconstruit après format (forme seule). Revue P5 : groupée avec le correctif P4 après Q-U5d-P4-1.
- (archivé) Codeur fix r1 P4 f776d9cc : F1 CONFIRMED c05d4aaa (Pre `Value'Length <= Natural'Last / 6`, doc), 46ad251f
  (LLR .12 + meta.decision A-U5d-P4-1) ; tests 3289 ; validate-reqs 0, trace-check 0 ; prove-unit 0 (unité Off). Écart :
  gmake format avait régénéré docs/requirements-migration-map.md (miroir de la meta.decision) → revert ; à régénérer
  dans un commit docs (D5 ou correctif suivant). Q-U5d-P4-2 : Emit_Quoted (adb:928) ne peut pas établir la Pre
  (Message_Text_Of sans borne de longueur, text_seam.ads:117-118).
- (archivé) Terra 5850852d : P5 r1 SHIPS (Decode_Run équivalent, tampon proportionné, test pertinent, réservés
  intacts) → P5 revue close. P4 r2 DO NOT SHIP : F1 MAINTAINED P1 (adb:200 `Position := Position + Point.Step`
  déborde pour une chaîne d'un octet indexée à Natural'Last) → REFUS P4 = 2/2 → ESCALADE Sonnet 5.5 neuf (règle 3).
  Avis Emit_Quoted : concordant avec ma position (dump sans borne globale, préexistant, hors U5d) → Q-U5d-P4-2 bis.
- (archivé) Runner P4+P5 4f4e62ca : VPS run 6f739933 @a54ac2c5, state=ok gate_rc=0 (vérifié : final.rc 0) ;
  build-dev 0, test-cli 0 (3289), e2e 0, prove 0, prove-diff-cli 0 (111 = 111). P5 = oracle-passed (code P5 inclus).
- (archivé) Runner P4 final ef3e5813 : VPS run 85122430 @24ecc490, state=ok gate_rc=0 (vérifié) ; build-dev 0,
  test-cli 0 (3290), e2e 0, prove 0, prove-diff-cli 0 (111 = 111), reqs 0. P4 = oracle-passed.
  PARTIE PRÉ-U5c DU PLAN v2 TERMINÉE (P1-P5). Attente : merge U5c → rebase → D1..D6.
- (archivé) Terra r3 P4 cad6e916 : SHIPS, F1 ACCEPTED, aucun finding (doc A-U5d-P4-2 conforme). P4 revue close
  (3 rounds, refus P0/P1 : 2, escalade Sonnet). Ensuite : gate VPS final
  P4+P5 sur la tête (si le runner 4f4e62ca @a54ac2c5 est vert, seul le delta est à re-gater).
- (archivé) Codeur Sonnet P4 fix r2 b8b41dbe : d23c479f (`exit when Point.Step > Value'Last - Position` avant
  l'incrément), 780bad77 (Test_Text_Ending_At_Natural_Last : 1-4 octets finissant à Natural'Last), docs(cli) spec
  Serialize_To_JSON, b5d696dd (LLR .12 + meta.decision A-U5d-P4-2 + miroir migration-map) ; tableau de toutes les
  expressions d'index/longueur ; tests 3290 ; validate-reqs 0, trace-check 0. (ancien :) escalade après 2 refus P4 ;
  + (steer) A-U5d-P4-2 = A (humain) : doc Serialize_To_JSON + LLR .12 meta.decision + miroir migration-map commité ;
  prove-unit retiré de son GATE (règle 23 réécrite).
## Position Q-U5d-P4-2 (écrite AVANT l'avis Terra r2)
- B du codeur (« 358 Mio hors de portée réaliste ») est contraire à la règle 16 (AoRTE : pas d'« inatteignable en
  pratique »). Fond : le dump IR entier n'a aucune borne globale de taille (Document lui-même peut déborder) ;
  défaut PRÉEXISTANT, hors périmètre U5d (borne globale = décision d'API/capacité, piste KI-045 « capacités »).
  Préférence : garder la Pre locale (A-U5d-P4-1), documenter l'obligation non établie de Emit_Quoted comme défaut
  préexistant, l'inscrire au backlog avec destinataire KI-045 / Track 3 → décision HUMAINE (exception à la règle 16).
  C (Post de longueur sur Message_Text_Of) ne résout rien (aucune borne en amont non plus).
- P4 : A-U5d-P4-1 = A (humain) → codeur fix r1 P4 Haiku f776d9cc-db28-4f28-8d07-b90d445dec49 (Pre Natural'Last / 6,
  doc, LLR .12 + meta.decision, Emit_Quoted), 2026-12-23. Ensuite : Terra r2 P4 (delta) + revue P5 (c4d0c2cf,
  0a422216) dans le même relecteur, puis gate VPS commun.
- A-U5d-P3-1 = B' (humain) → codeur P3-fix neuf APRÈS le codeur P4 (un seul écrivain ; 2 agents max), puis
  gate VPS + revue Terra P3 r1 sur e6177a2b..fix. Runner 6d156227 (forme A) : mesure informative.
- (archivé) Codeur P4 99b7fae6 : c6ab9be4 (To_Json_String UTF-8, Emit_Quoted, tests .12), 466f5f06 (format) ; tests
  3287/3287 ; décodeur `Aclida.UTF_8.Case_Mapping.Decode` (case_mapping.ads:51, sans allocation, appel
  serialization.adb:165) ; accumulateur Stored_String. Écarts : Test_Non_Scalar_Ingress_Replaced supprimé (entrée
  impossible sous prédicat) → remplacé par Test_Empty_Text_Unchanged ; borne AoRTE théorique : sortie ≤ 6 × entrée,
  Append déborde pour une entrée ≈ 357 Mo (corps Off) → à juger en revue (Pre publique ? → humain) ; `Document : out
  String_Type` de Serialize_To_JSON inchangé → D4. Revue P4 : après le codeur B' (2 agents max).
  Dump_Options/Dump_Input textes et To_Wide adb:1320 → D4 (agrégat réservé de Make_Dump_Input).

## Position Q-U5d-P3-1 (écrite AVANT l'avis Astra)
- Préférence B' (option non listée par le codeur) : garder la PROCÉDURE avec un `out` d'un type porteur privé
  (même patron que Callback_Text, A-U5d-1 humain), pour conserver la justification SPARK documentée (dispatch +
  Always_Terminates) et la forme du primitif redéfini par les utilisateurs (backends tiers) ; la fonction (A)
  change la forme de redéfinition pour tout backend utilisateur. B (String_Type) rejetée. À trancher par l'humain
  (API publique), après avis Astra.
- (archivé) Runner P1 0e36375d : VPS run 8fe5f673 @364276a8, state=ok gate_rc=0 ; build-dev 0, test-cli 0
  (3277/3277), e2e 0, prove 0, prove-diff-cli 0 (111 = 111, NEW 0). Vérifié par moi (final.rc 0, report local).
  P1 = oracle-passed.

## Journal post-U5c (2026-12-26)
- U5c mergé + poussé : main = origin/main = 4bb38d09. Divergence merge-base c60a125f : 217 fichiers.
- Nouveaux publics U5c (report U5c § f) : `Aclida.CLI.Short_Names` (Short_Name code point, Is_Valid_Short_Name,
  Optional_Short_Name) ; i18n en UTF-8 (`Tr`, `Tr_Template` (Tr_Template_ST fusionnée), `Tr_Text*`, `Param_Value`,
  `To_Param`, `Param_Array`, Message_Param_Array retiré) ; CLI_Error privé + Get_Suggestion ; Parse_Diagnostic_Text ;
  Highlight privé ; Implicit_Count/Has_Delimiters (Option'Class) ; Create_Help_Flag_Fallback RETIRÉE (`-?` invalide) ;
  Is_Option_Char retirée. Dump_Options.Version_Short_Name et sites Short_Name help/engine/serialization migrés par U5c.
- Backlog U5c → U5d (report U5c § j) : (a) 4 copies de la conversion code point → texte (`Short_Text`, `Is_Prefix`,
  2 en ligne) à factoriser ; (b) `Message_Text (…, MAX_INPUT_LENGTH)` dans la complétion : un mot au-delà de la borne
  est tronqué — à classer ; (c) 5 `Message_Text_Of` dont la source reste String_Type : `Ann.Text` ×2, `Raw_Label`,
  `Ex.Description`, `Root.Get_Epilogue` (U5d / U5e).

- Sauvegarde locale backup/u5d-pre-rebase-ab22f416 (pas de worktree VPS ; à supprimer après merge, accord parent).
- (archivé) Codeur Sonnet rebase + D1 489618be : tête 61a57d7b, 57 commits sur 4bb38d09 (54 rebasés + adaptation
  i18n/Short_Name, completion_demo, format) ; conflits : help-list_layout (4 commits), help-renderer, root_command,
  completion-install, shells-registry, serialization (imports), engine (import) ; règles 1-3 appliquées ; aucune
  conversion « frontière U5c » à retirer (résolutions directes sur le Tr UTF-8) ; restent 7 commentaires « Frontière
  U5c » hors Tr (renderer 761/1042/1240/1289, engine 576, root_command 3199, install 172) et des
  `To_String_Type (Tr (...))` d'U5c dans help-renderer 257-487, help.adb (unités encore String_Type → D3). Tests
  3333/3333, gmake test 0, 5 exemples OK, pre-review TREE seul (.serena). Vérifié par moi : sur main, 57 sign-off
  uniques, 0 co-author, workflow/ identique à la sauvegarde (ma modification pendant le rebase n'a pas fui).
- (archivé) Runner post-rebase 0de3aab1 : VPS run fc8ec8b3 @346a1e33, state=ok gate_rc=0 (vérifié) ; build-dev 0,
  test-cli 0 (3333), e2e 0, prove 0, prove-diff-cli 0 (66 = 66 : baseline cli abaissée par U5c), reqs 0 ; aucun push
  forcé nécessaire. Rebase + D1 = oracle-passed. Terra revue du rebase
  488ff49d-0dd2-4c44-be4b-0ef7df1ba7b0 (range-diff vs backup), 2026-12-26. Ensuite : D2 (completion racine + engine
  + install + Path + tests) avec le backlog U5c (factoriser 4 conversions code point → texte ; classer la troncature
  Message_Text MAX_INPUT_LENGTH de la complétion).
- (archivé) Terra revue du rebase 488ff49d : SHIPS, aucun finding.
- Codeur D2 Haiku 4bf9c75b-c428-4d7f-9976-495355ee3f68 (completion racine + engine ; backlog U5c (a) factoriser,
  (b) constater la troncature ; Path/App_Name non migrés, rapportés), depuis 346a1e33, 2026-12-26. Refus D2 : 0.
- (archivé) Codeur D2 4bf9c75b : rien de code ; Q-U5d-D2-1 (commit cfcf9bc4) forme de `Completion_Item`
  (completion.ads ~105-108, record public, Value/Description String_Type visibles) : A composant privé + Make +
  Value_Of/Description_Of (~150 sites, 3 sous-programmes publics nouveaux) / B composants UTF_8_String visibles /
  C String_Type jusqu'à U5e ; sans avis Codex. Faits : Path = String_Type (backend.ads:130 ; install.adb:156-201 ;
  Test_Home_Raw_Octets aclida_completion_tests.adb:4060-4132 ; shell_backend_tests.adb:1605) ; App_Name de la
  surcharge Shell install.ads:134 String_Type (autres surcharges déjà UTF-8). Backlog (a) : 2 des 4 copies sont dans
  help-builder.adb → factorisation à faire en D3 (ou D2 étendu). (b) : sites non localisés.
## Position Q-U5d-D2-1 (écrite AVANT l'avis Astra)
- A (patron U5b O-U5b-10/O-U5b-18 : record public conservé, textes dans un composant de type privé + accesseurs
  `<Champ>_Of`, constructeur) ; vérifier l'impact sur les fournisseurs de complétion des UTILISATEURS (exemples,
  custom_shell) : s'ils construisent des Completion_Item par agrégat, ils passent au constructeur (rupture de source
  admise avant 1.0). B contraire à A9 (UTF_8_String non contraint impossible comme composant de toute façon). C non.
- Positions Path/App_Name et Help (écrites AVANT l'avis Astra) : Path/App_Name gardent des OCTETS BRUTS (A5) ; s'il
  existe une représentation publique d'octets bruts (lots U3 : Get_Raw_Value…), la réutiliser, sinon les laisser en
  String_Type documentés comme frontière d'octets bruts jusqu'à U7 (retrait d'anystrings) ; Help : même patron que
  Completion_Item (records publics conservés, textes en composant privé + accesseurs) ; Renderer.Render et
  Renderer_Func en UTF_8_String (profil public, mécanique ADR-0045).
- (archivé) Astra 04fd718b (lu APRÈS mes positions) : (1) Completion_Item type PRIVÉ (patron Allowed_Value_Detail)
  + Make_Item/Value_Of/Description_Of ; (2) App_Name UTF-8 ; Home/XDG_* en `String` (octets, comme Get_Raw_Value) ;
  Path dans un type privé + constructeur depuis String + Raw_Path ; (3) Help_Section déjà privé ; Renderer_Func et
  Render_Section rendent déjà Terminal_Buffer (mon fait était faux) ; Definition_Entry composant privé, Annotation
  textes privés, Example_Entry privé ; Render en UTF_8_String. Comparaison : divergences sur (1) (forme) et (2) (je
  laissais String_Type) → je me rallie ; nouveaux publics → Q-U5d-D2-1 bis (humain, règle 25) envoyée au parent.
- A-U5d-D2-1 = (1) A, (2) A, (3) A (humain, questions.md). Codeur D2 dès qu'une place se libère (2 agents vivants :
  runner post-rebase 0de3aab1 + Astra D4 1a20d258). Puis D3 ; D4 après l'avis Astra et la question humaine.
## Position D4 (formes publiques de la sérialisation, écrite AVANT l'avis Astra)
- `Serialize_To_JSON (… ; Document : out String_Type)` : `out UTF_8_String` impossible (bornes de l'appelant) →
  soit fonction `return UTF_8_String` (si rien ne s'y oppose en SPARK : corps Off, pas de dispatch), soit porteur
  privé (patron Callback_Text). Préférence : fonction si elle n'a pas d'effet de bord, sinon porteur.
- `Dump_Options` (record public, textes ~ads:349-381) : textes dans un composant privé + constructeur/lecteurs
  (patron O-U5b-10) ; `Dump_Input` (privé) : `Stored_String` ; `Add_Dump_*` en UTF_8_String ; helpers imbriqués
  Emit_* en UTF-8 internes (sans API).
- (archivé) Astra D4 1a20d258 (lu APRÈS ma position) : Document → porteur privé Dump_Document + Value (procédures
  conservées : effets des fournisseurs) ; mon option « fonction » était conditionnée à l'absence d'effets → je me
  rallie ; records mixtes Dump_Options + Environment_Entry, Doc_Fact_Entry, Info_Doc_Facts : composant privé + X/Set_X
  (40 + Value = 41 publics) ; Add_* en UTF-8 ; interne : Dump_Input, helpers, To_Wide ~adb:1334 par Decode().Step ;
  docgen lit le JSON (pas d'appel Ada). → Q-U5d-D4-1 (humain, règle 25) envoyée.
- A-U5d-D4-1 = (1) A, (2) A (humain). Ordre d'écriture : D2 (en cours) → D3 → D4 (un seul codeur à la fois).
- (archivé) Codeur D2 v2 38fa0925 : bdb18d9e (Completion_Item privé, nested Item_Texts), 91a78e95 (octets bruts
  install : Raw_Install_Path + Raw_Path + Make_Raw_Install_Path ; Home/XDG_* en String), a9e46797 (moteur UTF-8) ;
  tests 3333 ; gmake test 0 ; exemples OK ; pre-review TREE seul. Écarts à trancher : (1) Raw_Install_Path stocké en
  Native_Vectors (le record à discriminant levait Storage_Error) — interne ; (2) `Same_Completion_Item` PUBLIC non
  prévu (égalité du vecteur instancié) — règle 25 si évitable ; (b) Message_Text ne tronque PAS (contrat
  text_seam.ads:95-111 : bien formé inchangé, mal formé > borne → placeholder) ; sites engine.adb:175, :706, :748 ;
  non atteignable par argv selon le codeur. Restes : engine.adb:91 To_String_Type vers Command_Lookup (hors
  périmètre) ; String_Type restant dans shells.ads, detect, registry (à recenser).
- (archivé) Terra r1 D2 2456cfa8 : DO NOT SHIP sur P2/P3 seuls (refus D2 : 0) : F1 exemple de fournisseur
  completion.ads:213 encore String_Type ; F2 tests Completion_Item/backends ASCII seulement ; F3 commentaire de
  Raw_Install_Path inexact. Avis : P-a Same_Completion_Item évitable (`"=" => Item_Texts."="`) → O-U5d-5 (consensus :
  le retirer, aucune API nouvelle) ; P-b vecteur validé (Storage_Error du record à discriminant par défaut énorme)
  → O-U5d-6 ; P-c Message_Text redondant, placeholder inatteignable (argv normalisé), ne rien changer → O-U5d-7 ;
  P-d restes String_Type justifiés sauf F1. ÉCART DE MÉTHODE : pas de position écrite avant l'avis pour P-b/P-c (au
  rapport). Codeur fix r1 D2 Haiku 84219f8f-f5c2-4254-a7b4-6b980d93e448.
- (archivé) Codeur fix r1 D2 84219f8f : 1e96f3bd (F1 exemple UTF-8 + P-a : `"=" => Item_Texts."="`, défaut `is <>`
  refusé « not directly visible » ; Same_Completion_Item retirée), 39f2cb67 (F2 : café / « → sortie », octets
  exacts Bash/Zsh/Fish/PowerShell), 6e932885 (F3) ; tests 3334. Vérification des P2 : à la revue de D3 (règle 21).
  Backlog : lignes directives Zsh/Fish/PowerShell avec espace initial (Natural'Image), Bash sans : préexistant.
- (archivé) Runner D2 43498a07 : VPS run 491959a7 @8857fc5f, state=ok gate_rc=0 (vérifié) ; build-dev 0, test-cli 0
  (3333), e2e 0, prove 0, prove-diff-cli 0 (66 = 66). Delta des correctifs r1 (1e96f3bd..39f2cb67) couvert au gate D3.
- (archivé) Codeur D3 21fa0d72 : 96f3f4ed (racine Help + Builder + Renderer UTF-8), 074ab61d (Q-U5d-D3-1) ; tests
  3333/3334 : ÉCHEC « Help pipeline: production --help on an 8 MiB stack (A20) : v2 » (aclida_help_stack_probe_tests,
  tâche 8 MiB, Generate_Help imbriqué → Storage_Error) ; gmake test / e2e / pre-review NON lancés. Nouveaux publics
  help.ads : Annotation_Texts (Annotation_Text privé, Make_Text, Value_Of), Text_Of/Env_Name_Of (Annotation),
  Make_Annotation (inutilisé), Make_Env_Annotation, Entry_Texts (Entry_Columns privé, Make_Columns, Left_Of,
  Right_Of), Left_Column_Of/Right_Column_Of, Make_Definition_Entry, Example_Entry privé + Description_Of/Command_Of,
  Make_Example UTF-8 ; retypés UTF-8 (Application_Name, Title_Of, …, Renderer.Render ×2). NON FAIT : factorisation
  (a) ; Render_To_String_Type (renderer.ads:33) et commentaires « Frontière U5c » ; Message_Text_Of (Spec.Separator)
  renderer.adb:701,705. Changement visible : help_demo affiche « … » au lieu de « ? » (ancienne conversion Latin-1).
## Position Q-U5d-D3-1 (écrite AVANT tout avis)
- Options 1 (agrandir la pile du binder des TESTS, .gpr interdit) et 2 (changer la sonde) MASQUENT une régression de
  production (la sonde mesure le --help de production sous 8 MiB ; débordement de pile = erreur d'exécution, AoRTE).
  Refusées. D'abord diagnostiquer (quelles trames, pile primaire ou secondaire, combien par niveau d'imbrication),
  puis corriger dans le code sans changer l'API décidée (Render reste UTF_8_String au sommet) : par ex. accumuler
  dans un Stored_String passé in out le long de la récursion au lieu de retours par valeur à chaque niveau. Décision
  de forme interne → avis Codex aveugle après diagnostic.
- (archivé) Diagnostic Sonnet 1c9c0fe6 : PAS de problème de pile ; bogue de la sonde migrée (`Ignored :
  UTF_8_String := ""` → Constraint_Error, avalé par `when Storage_Error`) ; --help imbriqué < 1 MiB ; trames
  inchangées. → A-U5d-D3-1 (question close, fait démenti). Ma position « corriger dans le code de production »
  reposait sur le fait faux : la correction est dans la SONDE (migration incorrecte), pas un masquage.
- (archivé) Codeur D3 fin e7c2d28f : 11a6bf92 (sonde : Unbounded local au test, handlers `others` +
  Exception_Information), 94bce66c (96f3f4ed ne compilait pas en -gnatwe : imports morts, agrégats `[…]`,
  commentaires Frontière U5c retirés, commentaire renderer.ads → Render_To_Text), 09a212e7 (format help_demo),
  322503d9 (Q-U5d-D3-2) ; tests 3334/3334 ; gmake -j2 test 0 (8 suites) ; 5 builds OK ; pre-review : MASKING FAIL
  list_layout.adb:267 (îlot Off préexistant de Delimiters_Annotation, signature retypée) + TREE. Factorisation (a) :
  Short_Text/Is_Prefix n'existent plus ; conversions via Aclida.UTF_8.Simple_Case.UTF_8_Of ; restent 2 boucles
  identiques engine.adb:183-188 et 756-762 (non factorisées). Spec.Separator : champ String_Type public de
  Root_Command (root_command.ads:2079) → U5e.
## Position Q-U5d-D3-2 (écrite AVANT l'avis Terra)
- Avant une dérogation, vérifier si l'îlot Off est encore NÉCESSAIRE : il existait parce que Tr_Template était hors
  SPARK ; si U5c l'a rendu appelable depuis SPARK, retirer l'îlot vaut mieux qu'un waiver. Sinon waiver MASKING limité
  à cette ligne = décision humaine (précédent A-U5b-52). Factorisation des 2 boucles restantes : petite, privée, à
  faire en D4 ou D5 si le relecteur la juge utile.
- Parent 2026-12-26 : 11a6bf92 utilise un Unbounded_String de test : interdit (CLAUDE.md, ada-style-guide) sauf
  exception écrite → P-3 ajouté à la revue Terra D3 (steer) ; sauf exception documentée, le remplacer (accumulateur de
  longueur seule si la sonde ne fait que consommer la sortie, ou type projet). MASKING : démarche validée.
- (archivé) Terra r1 D3 a62ff949 : OBJET 2 (correctifs D2) SHIPS → D2 revue CLOSE. OBJET 1 (D3) DO NOT SHIP, 4 P2
  (refus D3 : 0) : commentaire list_layout.adb:22-25 périmé ; en-têtes ADR-0006 « String_Type mandate » (help.ads:95,
  builder.ads:72, renderer.ads:71) ; tests directs non ASCII des 3 types migrés manquants ; Unbounded_String dans la
  sonde (ada-style-guide.md:18). Publics D3 conformes. P-1 : îlot Off de Delimiters_Annotation DOIT rester (Tr_Template
  SPARK_Mode Off) = ma position de repli → Q-U5d-D3-2 bis (waiver MASKING limité, humain) envoyée. P-2 : factorisation
  sans objet (conversion centralisée Simple_Case.UTF_8_Of ; les 2 boucles font l'inverse) → O-U5d-8. P-3 : remplacer
  par tests de longueur + Exception_Id. Codeur fix r1 D3 Haiku 4fa6de60-fa4e-451a-8b5d-4a52863c90aa.
- (archivé) Codeur fix r1 D3 4fa6de60 : F1 1b6d5bb5, F2 4bac8099 (+ backend.ads:82, layout.ads:78), F3 6ed5a8d8 (5 tests
  UTF-8 aller-retour + égalité Annotation, llr_12_help), F4 46e92595 (sonde : longueurs + Exception_Id, aucun stockage
  Unbounded) ; tests 3339/3339. Vérification des P2 : à la revue suivante (règle 21). Écart : un build lancé avec `&`
  puis attendu au premier plan.
- A-U5d-D3-2 = B (humain) : waiver REFUSÉ → sous-lot D3b (plan.md) ; plan envoyé au parent.
- Faits D3b (Explore, HEAD 331f45f5) : Call_Sites spec Off (:68 « consults the Off-island seam state »), corps hors
  SPARK ; `Consult` (adb:76-111) lit Translator_Failure + Active_Translation_Installed, appelle Translate (appel
  indirect Active_Translator, i18n.adb:204), `when others` → Contain qui ÉCRIT le garde (Set_Translator_Disabled) et
  appelle un observateur par accès. Traducteur : Translation_Func (accès, i18n.ads:233) stocké dans Root.Translator,
  activé par I18n.Activate (Off) dans des variables de bibliothèque. Choix documenté : ADR-0042 amendement 2026-11-17
  (:708-741, E0005 : une fonction d'une spec On ne peut atteindre Consult) ; boundaries.md B-VAL-2 règle Q-S3 (:107) ;
  options étudiées workflow/t3-11/spark-blocker.md §3 (A traduire au rendu, B drapeau, C Side_Effects, D îlots Off
  RETENU, E1 garde en état abstrait REFUSÉ). Îlots Off qui appellent I18n dans des corps On : list_layout
  Delimiters_Annotation :268 (SEUL sans autre construction non SPARK), Render_Allowed_Detailed :205, Render_Annotation
  :315 (Style.Render) ; help.adb Arity_Description :528, Get_Option_Arity_Description :633 ; execution.adb
  No_Handler_Message :41 ; arity.adb Validate_Arity :118, Describe_Arity :337. Baseline cli : rien dans ces unités.
- (archivé) Astra D3b a8e9b275 (lu APRÈS ma position) : Delimiters_Annotation a un SEUL appelant (branche
  Annot_Delimiters de Render_Annotation, Off) ; max(1, n) appels Tr_Template en chaîne → ma variante « pré-traduire »
  change le texte/les appels (ÉCARTÉE) ; options : 1 inliner dans la branche Off (sans API, sans risque, mais rien de
  nouveau prouvé), 1' + extraire Quote en On, 2 procédure de traduction SPARK (ADR-0042, coûteux). Divergence partielle
  levée en me ralliant ; question d'intention (A déplace du code Off) → Q-U5d-D3b-1 (humain).
- (archivé) Runner D3 dc0c5570 : VPS run cd5ad031 @11c5a18f, state=failed gate_rc=1 (vérifié : final.rc 1) ;
  build-dev 0, test-cli 0 (3334), reqs 0 ; e2e 1 : CONSTRAINT_ERROR length check failed help-renderer.adb:1224
  (doc_producer_demo, tests/doc_producer_demo.md:204) et :1173 (git_like_app, git_like_app.md:255) ; prove 1 /
  prove-diff-cli 1 : 71 vs 66, 5 NEW, toutes help.adb : E0018 « call to a function with side effects in declarative
  part » + « violation of aspect SPARK_Mode ». RÉGRESSIONS D3 (production) non vues par test-cli ni par la revue Terra.
  → correctif D3 par Sonnet 5.5 d'emblée (annoncé), APRÈS le codeur D4 (un seul écrivain) ; leçon : e2e + prove VPS
  après chaque sous-lot avant de le dire fini (déjà la règle ; la revue Terra ne remplace pas e2e).
- (archivé) Codeur D4 363413ab : 96845e17 (sérialisation UTF-8 ; root_command adapté) ; tests 3341 ; gmake test 0 ;
  docgen OK ; pre-review MASKING (îlot D3b connu) + TREE. Publics : Dump_Document + Value ; 4 types privés de textes ;
  40 X/Set_X ; signatures Serialize_To_JSON ×2, Add_Dump_Example/Metadata, Add_Excluded_Command. Écarts à juger :
  `Doc_Fact_Feed_Vectors` n'est PLUS public (instance interdite en partie visible sur type à composant privé) →
  Root_Command a sa propre instance privée ; commentaires « ancien modèle String_Type » restants ; accumulateurs
  `UTF_8_String := ""` remplacés par Stored_String (même défaut que D3) ; delimiteurs par Decode().Step.
  Le codeur a écrit une mémoire `utf8-migration-pitfalls.md` dans ~/.claude/projects/…aclida-next/memory (à relire).
- Codeur Sonnet D3 fix 68536455-d1d4-481e-9c31-e828f3614f2c (e2e renderer :1173/:1224, 5 erreurs SPARK help.adb, audit
  du patron) ; Terra r1 D4 416e765c-5393-455a-aac2-70137663d8a0 (96845e17 ; P-1 Doc_Fact_Feed_Vectors, P-2 octets,
  P-3 patron), 2026-12-26. Ensuite : gate VPS (D2-fix + D3 + D3-fix + D4) + check-coverage (fin de D4, règle 27).
- (archivé) Terra r1 D4 416e765c : DO NOT SHIP, REFUS D4 = 1 : F1 P1 Doc_Fact_Feed_Vectors retiré de l'API sans
  décision (track2-p7e/study.md:198 le dit public) → garder une instance PUBLIQUE en Ada.Containers.Indefinite_Vectors
  (Root_Command la réutilise) ; F2 P1 serialization.adb:1509 `Position := Position + Length` déborde en fin de
  délimiteurs à Natural'Last (même classe que To_Json_String) ; F3 P2 commentaire AoRTE adb:60 (« unbounded
  UTF_8_String » → Stored_String). Avis : octets du dump préservés ; aucun objet UTF_8_String initialisé puis réaffecté.
  Correctif D4 (Haiku neuf) APRÈS le codeur Sonnet D3 (un seul écrivain).
- (archivé) Codeur Sonnet D3 fix 68536455 : 3b256b5f (renderer : Right_Plain/Right_Text constantes par expression
  conditionnelle ; cause : `Right_Text : UTF_8_String := Right_Column_Of (...)` puis réaffecté « (DEPRECATED …) »),
  e6db4ab8 (help.adb Get_Arity_Description : `Arity_Description` (partie privée de Help) rend Annotation_Text,
  affectation simple puis Value_Of ; Compose imbriquée dans le corps déjà Off ; Builder adapté), af13f46e (tests
  sous-commande/positionnel dépréciés). gnatprove --mode=check help.adb/help-builder.adb 0 ; tests 3343 ; e2e local des
  2 scénarios 0 ; gmake test 0. Audit : aucun autre objet UTF_8_String initialisé puis réaffecté. Revue : Terra D3-fix.
- Codeur fix r1 D4 Haiku 364d5c45-3af4-484e-a3b4-bcf983661669 (F1 Indefinite_Vectors public, F2 index, F3) ; Terra r2
  D3 fdcc7152-3730-4a07-833c-a84354a52c60 (11c5a18f..af13f46e), 2026-12-26. Puis gate VPS commun + check-coverage.
- (archivé) Terra r2 D3 fdcc7152 : SHIPS ; F1-F4 ACCEPTED ; correctifs de régression corrects (octets identiques, cas
  déprécié avec et sans description) ; Arity_Description privé et SPARK-légal ; tests af13f46e auraient échoué avant.
  D3 revue CLOSE (refus D3 : 0) ; reste le gate VPS (et D3b, question humaine).
- (archivé) Codeur fix r1 D4 364d5c45 : F2 CONFIRMED dfef2d8f (sortie sur le dernier octet ; pas de test : helper
  imbriqué, bornes 1..N via Stored_String), F3 CONFIRMED d2bebd41 (commentaires modèle UTF-8) ; F1 BLOQUÉ : « premature
  use of type with private component » (ads:334) pour toute instance en partie visible. Tests 3343 ; gmake test sans
  échec (RC non capturé ; rejoué au VPS).
## Position F1 D4 (écrite AVANT l'avis Terra)
- Garder le NOM public par une instanciation de niveau bibliothèque, enfant public :
  `package Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors is new Ada.Containers.Vectors (Positive,
  Doc_Fact_Entry)` (+ égalité prédéfinie) : le type est gelé à la fin de la spec parente, l'enfant peut l'instancier ;
  nom développé identique pour les clients ; Root_Command la réutilise. Aucun retrait d'API, aucune question.
  Si illégal : question humaine (retrait de l'instance publique).
- (archivé) Terra r2 D4 eff09f97 : SHIPS sur le delta (F2, F3 ACCEPTED ; refus D4 restent 1). Avis F1 : l'enfant public
  serait ILLÉGAL (gel) — DIVERGE de ma position (le type est gelé en fin de spec parente ; « premature use » ne vaut
  que dans la même région). Divergence sur un FAIT vérifiable → tranchée par le compilateur : codeur Haiku
  31835750-c0cd-42f5-8f7c-a831983f600e (enfant public si accepté ; sinon revert + erreur exacte → question humaine
  « retrait de l'instance publique »). Si le compilateur me donne raison : décision O-U5d-9, à lister au rapport.
- (archivé) Codeur F1 D4 31835750 : ACCEPTÉ par le compilateur → 444ba6b2 : enfant public de bibliothèque
  `Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors` (pragma SPARK_Mode (On), Vectors, égalité prédéfinie) ;
  instance privée du parent renommée Doc_Fact_Store_Vectors (le parent ne peut pas with son enfant) ; Root_Command
  réutilise l'enfant. Tests 3343 ; docgen OK. → O-U5d-9 (divergence Terra tranchée par le fait ; nom public conservé,
  aucun retrait d'API). Revue du delta : au round suivant (règle 21). D4 : refus 1.
- (archivé) Codeur D3b d59d656f : 4117c1f0 (Delimiters_Annotation supprimée, calcul mot pour mot dans la branche Off de
  Render_Annotation ; Quote en SPARK On, Global null, Pre Pos <= 16#10_FFFF#, Post longueur et apostrophes), ece56501
  (tests llr_12_help.20 : 1/2/3 délimiteurs, texte exact ; traducteur compteur : max(1, n) appels) ; îlots Off de
  list_layout 6 → 5 ; tests 3345 ; gmake -j2 test 0 ; pre-review MASKING PASS sans dérogation (7 NEEDS-EVIDENCE sur
  îlots préexistants) ; TREE seul en FAIL (mes notes). Cas 0 délimiteur non testé (le builder ne l'émet pas).
- (archivé) Terra f1ed9bde : D3b SHIPS, D4 F1 (444ba6b2) SHIPS, aucun finding → revues D3b et D4 CLOSES (refus D4 : 1).
- (archivé) Codeur D5 601f5525 : 17e4e9c7 (pot : 242 entrées, 0 msgid ajouté/retiré/modifié, références seules) ;
  validate-reqs 0 (19 W-RS3 préexistants) ; aucun implemented_by à corriger ; trace-check RC 2 : 5 E-TRACE-UNTRACED
  (aclida_unicode_help_tests.adb l. 200, 209, 221, 232, 243 : `--@covers llr_12_help` = conteneur, pas une clause ;
  tests de 6ed5a8d8) → Q-U5d-D5-1 (écrite par le codeur) : correctif de tags par un codeur tests (clause exacte
  assertée par chaque test, règle --@covers partielle), vérifié par Terra (classification, règle 18).
- (archivé) Codeur tags D5 7c395372 : 4ee903cc ; trace-check 0 ; 4 tests en `--@covers none:` (accesseurs Text_Of,
  Env_Name_Of, Left/Right_Column_Of, égalité d'Annotation : aucune clause ne les nomme), Test_Example_Utf8_Round_Trip →
  llr_12_help.18 (le plus proche). Classification à faire vérifier par Terra (règle 18) ; LLR dérivée éventuelle =
  question humaine.
- (archivé) Runner D2-D4 c2ced18b : VPS run deb6fb23 @6f18e274, state=failed gate_rc=1 (vérifié : final.rc 1) ;
  build-dev 0, test-cli 0 (3343), e2e 0 (régression D3 CORRIGÉE confirmée), prove 0 ; prove-diff-cli 1 : 74 vs 66,
  8 NEW, tous Help (D3) : help.adb « Result.Allow_Empty is not initialized », « Result.Is_Sensitive is not
  initialized » ; help.ads Post non prouvées Env_Name_Of (Make_Env_Annotation'Result) = Env_Name, Left_Column_Of
  (Make_Definition_Entry'Result) = Left_Column, Text_Of (Make_Annotation'Result) = Value ;
  spark-containers-parameter_checks.ads ×3 « postcondition might fail, in instantiation at
  spark-containers-formal-vectors.ads:N, in instantiation at aclida-cli-help.ads:N ». reqs 2 : 5 tags (en cours).
  → réparation de preuve Sonnet 5.5 d'emblée (comme P3), APRÈS le codeur tags ; NEW = 0 sans baseline.
- (archivé) Terra D5 030f57f9 : pot vérifié (SHA-256 hors commentaires identique, 242 msgid) ; 4 tags `none` corrects ;
  P2 : Test_Example_Utf8_Round_Trip ne relève pas de llr_12_help.18 (Add_Example/rendu) → `none` aussi ; pas de LLR
  dérivée : `none` conforme aux précédents U5b/U5c (Extended_Option) → O-U5d-10 (consensus ; ÉCART : pas de position
  écrite avant l'avis sur ce point). Correctif d'une ligne confié par steer au codeur Sonnet en cours.
- (archivé) Codeur Sonnet D3 proof 6d969452 : a5a8f36c (Make_Annotation par agrégat par genre ; `raise Program_Error`
  pour Annot_Env/Annot_Allowed_Values_Detailed exclus par la Pre, déchargé par GNATprove ; lecteurs Text_Of,
  Env_Name_Of, Left/Right_Column_Of en expression functions ; Section_Groups_Equal compare Value (Title) au lieu de
  Stored_String."=" sans contrat) ; da2d40a0 (tag none du test Make_Example) ; gnatprove --mode=prove -u help.adb local :
  0 finding ; tests 3345 ; gmake -j2 test 0 ; trace-check 0. À juger en revue : le raise Program_Error (défensif ?).
- Runner tête Haiku e5e02153-049d-4abd-bad8-aeb17f07ed93 (VPS @7141e7b7 : build-dev test-cli e2e prove prove-diff-cli
  coverage reqs pot) ; Terra D3 proof 43475f5b-9d20-4ac8-988d-f30f7173a213 (a5a8f36c + da2d40a0 ; avis raise),
  2026-12-27. Si vert + SHIPS : D5 fini → demande de créneau de clôture D6 au parent.
- Parent 2026-12-27 : le `raise Program_Error` de Make_Annotation (branche exclue par la Pre) = code défensif (SPARK
  way) ET violation stmt/mcdc au ratchet → forme sans raise impossible par le type (sous-type de discriminant
  restreint, case complète sur un sous-type, fonction par variante) ; si seule forme = changement d'API publique
  décidée → question humaine. Relayé à Terra 43475f5b (steer). Anticiper : coverage du runner e5e02153 probablement
  rouge sur cette ligne.
- (archivé) Terra D3 proof 43475f5b : DO NOT SHIP, F1 P1 (refus « preuve D3 » : 1) : le raise est une garde défensive
  → forme interne : sous-type `Text_Annotation_Kind` (Static_Predicate, 7 genres texte) + helper
  `Make_Text_Annotation` à case exhaustif, Make_Annotation délègue `Text_Annotation_Kind'(Kind)`, profil/Pre publics
  inchangés → O-U5d-11 (consensus, conforme à la règle du parent). Reste confirmé (égalité de groupes identique, tag).
  Codeur Sonnet c7a7a5c3 (archivé) : 1435d73f (sous-type et helper dans le CORPS de Help, case exhaustif sans others ni
  raise ; Make_Annotation délègue ; spec intacte) ; 7 genres = complément exact de la Pre ; gnatprove -u help.adb 0
  finding ; tests 3345. Runner e5e02153 @7141e7b7 en cours : à rejouer sur 1435d73f (coverage). Terra r2 ensuite.
- (archivé) Terra r2 Help 41976e98 : SHIPS, F1 ACCEPTED. Toutes les revues de code du lot sont CLOSES (D2, D3, D3b, D4,
  D5, preuve Help). Reste : gate VPS sur la tête 5af9a994 (après fin du runner e5e02153) + coverage, puis clôture D6.
- (archivé) Runner tête e5e02153 : VPS run 6b05f52b @7141e7b7 (AVANT 1435d73f), state=failed gate_rc=1 (vérifié : final.rc
  1) ; build-dev 0, test-cli 0 (3345), e2e 0, prove 0, reqs 0 ; prove-diff-cli 1 : 67 vs 66, 1 NEW
  `aclida-cli-help-list_layout.adb|check|medium|predicate check might fail` (probablement Quote D3b) ; coverage 2
  (ratchet) : serialization.adb 0→1, shells-ascii_text.adb 0→8, shells-backend.adb 0→4, help.adb 35→42 (dont le raise
  retiré par 1435d73f ?), help.ads 6→7, style_seam.adb 0→5 ; pot 1 (références #: de help.adb décalées). → tâche
  « couverture + preuve + pot » : Sonnet 5.5 d'emblée (annoncé), violations exactes lues sur l'hôte (lecture seule) ;
  SPARK way : test réel, ou suppression de code mort, ou sous-type/Pre ; jamais d'exemption (humain).
- (archivé) Codeur Sonnet couverture+preuve+pot ee81da3b : e57da386 (Quote : To_Well_Formed + Lemma_Wrap Ghost Static ×2
  Lemma_Concatenation ; Post de longueur de Quote RETIRÉE, apostrophes gardées), 7bfc15ce (paquet privé Style_Seam
  supprimé : aucun appelant), bb5971a5 (gardes inatteignables : serialization.adb:801 balayage → for ; backend Join :
  Pre `Left'Length > 0`, garde supprimée), 794dc606 (tests Make_Annotation ×7 genres, Annotations_Equal, Is_White,
  Upper, Trim, Raw_Path vide), 87da5abe (pot, références), 9cfd7b4d (ordre des conjoints de la Pre de Join : step
  limit backend.adb:264 réglé). gmake test 0 ; gnatprove list_layout.adb 0 ; pot --check 0. À vérifier : Join et
  Quote internes (pas d'API publique), Style_Seam privé (suppression sans client). Vérifié : seul .ads touché =
  suppression de style_seam.ads (privé) → aucune API publique changée. `Join` : déclaré et défini dans le CORPS
  seulement (completion-shells-backend.adb:215 déclaration, :239 corps), absent de toute .ads → Pre interne, pas de
  question (vérifié à la demande du parent ; à mentionner au prochain jalon).
- Runner tête Haiku a77a28e6-7f74-4a87-b3c0-ca7aab0a79b3 (VPS @4b1605b1, complet + coverage + pot) ; Terra
  f4bfb41e-bdd3-41d3-9f62-b40675e9f26d (5af9a994..9cfd7b4d), 2026-12-27. Si vert + SHIPS : demande du créneau D6.
- (archivé) Terra f4bfb41e : DO NOT SHIP (refus « couverture » : 1) : F1 P1 test Upper (shell_backend_tests.adb:1995)
  n'asserte que Kind (pas les images) → couvre sans vérifier ; F2 P2 aclida_test_style.ads:13 parle encore de Style_Seam.
  Codeur fix Haiku e4901fb7 (archivé) : F1 CONFIRMED 44e84d1d (images exactes « NUMBERED 1 » / « TOY » lues par
  Get_Type_Info, Register assertés), F2 CONFIRMED 32f78c2d ; autres tests de 794dc606 déjà exacts ; tests 3348 ;
  trace-check 0. Historique vérifié par moi (linéaire, une signature par commit, auteur = config git) après la
  réécriture de message par commit-tree.
- (archivé) Terra r2 couverture ec1f20c4 : SHIPS, F1 et F2 ACCEPTED (le test Upper tomberait avec Upper identité).
  Revue de la tâche couverture CLOSE (refus : 1). Toutes les revues du lot closes. Reste : verdict du runner a77a28e6
  (@4b1605b1) puis clôture D6 sur la tête finale.
- (archivé) Runner tête a77a28e6 : VPS run a51bad4e @4b1605b1, state=ok gate_rc=0 (vérifié : final.rc 0) ; build-dev 0,
  test-cli 0 (3348), e2e 0, prove 0, prove-diff-cli 0 (66 = 66), coverage 0 (« none grown », 91,07 % ≥ 87,34 %),
  reqs 0, pot 0. Delta 4b1605b1..HEAD = 2 commits de tests + notes. main inchangée (4bb38d09) : pas de rebase.
  TOUS LES SOUS-LOTS oracle-passed. → demande du créneau de clôture D6 au parent.
- Parent 2026-12-27 : créneau D6 ACCORDÉ (VPS libre, disque 78 %, main = origin/main = 4bb38d09). Ligne : preset closing
  (pre-review SANS dérogation) puis ci-local-fast au VPS (DETACH=1), + check-client (dans `gmake test`) + 3 sondes (dans
  ci-local-fast) + gmake test complet local. Disque > 85 % → prévenir le parent avant toute relance. Rapport : table
  étape → RC → SHA, nouveaux publics par décision, O-U5d-n et écarts, exception AoRTE A-U5d-P4-2, backlog.
- Runners D6 sur abe83a7a : VPS bae963aa-2da0-43bb-9a16-a2fb063fd46f (closing puis ci-local-fast) ; local
  930fde00-e4c3-4c67-9189-5c193f2e4c81 (gmake test). AUCUN commit pendant les runs (HEAD figée).
- (archivé) Runner local 930fde00 : `gmake test` @abe83a7a RC 0 (vérifié dans /tmp/u5d-closing-gmake-test.log : 8 suites
  « Failed Assertions: 0 » — cli 3348, env_read_failure 13, validation_truncation 3, docgen 313, style 208, reflow 111,
  terminal 56, common 179 — et `check_client_no_ada2022: ok`, dernière commande de la recette).
- (archivé) Runner VPS bae963aa : CLÔTURE VERTE @abe83a7abd9f475fe3882593be64aeab6c5b6c29 (vérifié : final.rc 0 des deux
  runs, table, HEAD). Run fadf6b8b preset closing : 21 étapes RC 0 (build-dev, build-style-dev, build-style-release,
  build-release, build-all-crates, test-cli 3348, e2e, prove froid, prove-diff common/style/reflow/layout/
  aclida-terminal/cli/docgen sans NEW (cli 66 = 66, common 8, style 8), flow, coverage 91,07 % none grown, reqs, pot,
  dco 118 signés, pre-review TOUT PASS sans dérogation : TREE, COMMITS 118, MASKING, TESTS 34 procédures taguées, TRACE,
  FORMAT 97 fichiers). Run 2acc33e1 ci-local-fast RC 0 (sondes check_help_surface / check_framework_only /
  check_execution_context ok). Disque VPS 78 %. D6 : rapport puis run léger final (pre-review, dco, reqs) sur la
  tête documentaire.
- (archivé) Rédacteur Sonnet daffef47 : report.md 19c5030d. Écarts relevés : `Make_Annotation` PUBLIC et NOUVEAU, non
  nommé par A-U5d-D2-1 (3) (« Annotation … type privé constructible ») → question humaine au message « prêt à merger »
  (règle 25 ; commit D3 ancien) ; constructeurs/lecteurs imbriqués (Make_Text, Value_Of, Make_Columns, Left_Of,
  Right_Of) = dans les types décidés ; `Version_Meets_Minimum (Version : String_Type)` et `with String_Types` dans
  shells.ads : octets bruts de version, backlog U7 ; commentaire périmé help-list_layout.ads:28 → codeur Haiku
  b97a210c (commentaires seulement). Puis run léger final (pre-review, dco, reqs, + build-dev) sur la tête.
  → 729a97d7 (help-list_layout.ads:27-29 et help-layout.ads :11/:16/:19/:32/:81/:100/:118 : String_Type → UTF-8 ;
  mentions justes laissées : detect.ads:31, backend.ads:38, shells.ads:60/125). Build 0.
- (ancien) Codeur Sonnet D3 proof 6d969452-e2f5-4498-b98b-5cafb2621a55 (8 NEW Help), depuis 7c200bf9 ; Terra D5
  030f57f9-c4e0-4293-ae18-2fd6a304db76 (classification des tags 4ee903cc + pot 17e4e9c7 ; LLR dérivée ?), 2026-12-27.
- (ancien) Terra r2 D4 eff09f97-bb00-4705-a535-059ddb954b5f (dfef2d8f + d2bebd41 ; avis F1 enfant de bibliothèque) ; runner
  D2-D4 Haiku c2ced18b-36d0-4d59-95f3-17d0a911c23a (VPS @6f18e274 + reqs), 2026-12-26.
- A-U5d-D3b-1 = A' (humain, questions.md) ; codeur D3b après le codeur F1 D4 (un seul écrivain). Backlog Track 3 :
  traduction appelable en SPARK (option B, révision d'ADR-0042), lot dédié, au rapport.
## Position D3b (écrite AVANT l'avis Astra)
- Rendre Tr* appelable depuis SPARK (procédures à Global In_Out World/garde, ou état abstrait) REVIENT sur le choix D
  d'ADR-0042 (amendement, options A-E1 déjà arbitrées) → décision humaine (ADR), hors périmètre migration UTF-8 ;
  à proposer comme lot dédié (backlog Track 3).
- Pour CET îlot (le seul « pur ») : solution LOCALE sans API : remonter les 3 appels Tr_Template de
  Delimiters_Annotation dans ses appelants déjà Off (Render_Allowed_Detailed / Render_Annotation), et passer les
  gabarits traduits en paramètres ; Delimiters_Annotation devient SPARK On (Decode_Run, UTF_8_Of, UTF_8_Storage déjà
  On). Aucun nouvel îlot, un îlot en moins, aucune API publique. Gate : prove-diff NEW = 0 (nouvelles obligations de
  la fonction devenue On), MASKING vert. Variante si les paramètres alourdissent : Tr fait par l'appelant, fonction
  pure qui assemble.
- (ancien) Terra r1 D3 a62ff949-32df-4dfc-be43-0d94a269773b (1ec630a0..09a212e7 + vérif. P2 de D2 ; P-1 îlot Off, P-2
  factorisation) ; runner D3 Haiku dc0c5570-c154-4f60-80cf-a06c82918ee4 (VPS @11c5a18f + reqs), 2026-12-26.
- (ancien) Codeur D3 fin Haiku e7c2d28f-3820-4a9b-ae59-e39364841323 (sonde + handler fidèle ; factorisation (a) ;
  Render_To_String_Type ; commentaires ; Spec.Separator ; gmake test ; pre-review), depuis 37150cd4, 2026-12-26.
  Ensuite : Terra r1 D3 (96f3f4ed..fin, + vérif. des P2 de D2) + runner VPS D2-fix + D3 ; puis D4.
- (ancien) Terra r1 D2 2456cfa8-feb0-40c7-9387-b7e36e67449e (8c7cca82..a9e46797 ; avis P-a Same_Completion_Item, P-b
  Raw_Install_Path, P-c Message_Text, P-d restes) ; runner D2 Haiku 43498a07-885c-4b95-a74e-1f74a36bc366 (VPS
  @8857fc5f), 2026-12-26. D3 après le verdict D2 (le worktree reste libre pendant la revue, mais une correction D2
  éventuelle passe avant).
- Parent 2026-12-26 : si le bare VPS refuse le push non fast-forward, `git push --force-with-lease` de CETTE branche
  de lot (feat/utf8-u5d-help-completion) vers le bare VPS est permis ; jamais de force sur main ni sur une autre
  branche.
- INCIDENT (moi) : j'ai édité notes.md pendant le rebase (fichier d'un commit intermédiaire) ; restauré aussitôt
  depuis l'index ; règle : ne jamais toucher le worktree pendant qu'un codeur rebase.

## Prochaine action
PRÊT À MERGER envoyé au parent (2026-12-27) : tête 7c23d77d ; clôture complète verte @abe83a7a (fadf6b8b closing,
2acc33e1 ci-local-fast, gmake test local) ; run léger final vert @1f3fea07 (a35faf89) ; rapport complet. Question
humaine jointe : `Make_Annotation` public (A garder, recommandé / B retirer). Attendre la décision de merge ; après
merge (par le parent ou l'humain) : supprimer backup/u5d-pre-rebase-ab22f416 avec accord, resynchroniser le cache de
preuve si demandé. Aucun agent en vol.

(ancien) Partie pré-U5c finie (P1-P5 oracle-passed, tête 24ecc490 gatée). Attendre l'annonce du merge U5c par le parent ;
alors : rebase sur main (prendre les expressions Tr_* de U5c telles quelles), puis D1 (retrait des conversions autour
de Tr), D2-D4 (dont reports : reste de Renderer et quotage des délimiteurs → D3 ; Dump_Options/Dump_Input,
Document, To_Wide adb:1322 → D4), D5 (traces, pot, backlog : capacité du dump KI-045/Track 3), D6 clôture.
(ancien :) Plan v2 envoyé au parent (c732ad93). Q-U5d-1 envoyée (671bb76e) : P2 attend la réponse (défaut proposé : A).
Sur annonce du merge FORMAT : rebase sur main → P1..P5 en série (codeur Haiku neuf par sous-lot, packet flock -j2,
Serena ; Terra neuf ; prove-diff cli VPS). Puis merge U5c → rebase → D1..D6.
