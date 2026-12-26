# utf8-u5c — notes de passation

Lot U5c (ADR-0045, `workflow/utf8-string-type/migration-plan.md` l. 48) : migration UTF-8 des unités `parsing-*` (7),
`errors*` (2), `i18n*` (6), `diagnostics*` (4) de `libs/cli`, avec tests et traces ; bascule `Short_Name` en un seul
commit transversal (plan l. 170-184) ; récupération des contrats du lexer (branche gelée `build/anystring-pin-d13a3ef`,
commits 12e83d49, d07478a5, d8ddcacc ; plan l. 140) ; backlog U5c du report U5b § e.

Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5c`, branche `feat/utf8-u5c-parsing-errors`, base main =
origin/main = `14a155d4` (cache de preuve copié). Parent : agent `0f56a99f-5c28-4a44-9d69-e8b886667807`
(serverId `srv_tKppX7rQUaTw`). Lot parallèle U5d : `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5d` (lecture seule,
coordination par le parent uniquement).

## Périmètre (décidé par l'humain, ne se rouvre pas)
- Unités libs/cli `parsing-*`, `errors*`, `i18n*`, `diagnostics*`, leurs tests, leurs traces `requirements/`.
- Bascule `Short_Name` en UN commit (A-U5a-1/5/6/7) : type `Aclida.CLI.Short_Names` (Wide_Wide_Character,
  `Optional_Short_Name`/`No_Short`, `Short_Name`), stockage Arguments/Command.Options, reconnaissance lexer, valeur
  attachée, help, IR, `-h`/`-V` ; domaine alnum Unicode (GC Lu Ll Lt Lm Lo Nd, UCD 18.0.0, table d'intervalles
  générée, prédicat prouvable sans locale) ; même commit : `-?` long-only, tests lexer `-@`/`-=` négatifs,
  `llr_8_parse.22` amendée (`meta.decision`), guide (réservation POSIX `-W`, `-o=file` vs getopt).
  Correction `Assign_Locations` (`=` lu à une position de code point utilisée comme index d'octet,
  lexer.adb:345, 436, 636).
- Salvage lexer : cherry-pick 12e83d49, d07478a5, d8ddcacc puis re-mesure prove-diff cli ; ni le pin ni le reste.
- Backlog : `Resolution_Result.Error_Name` typé + accesseur (A-U5b-15) ; lien tranche Value_Slices ↔ valeur AST
  prouvé puis retrait de la Pre testée et du pont (A-U5b-6.1) ; `Types.Validation_Failure` (types.ads:76, A-U5b-45) ;
  piste interface `Get_Default_Value` (API publique → question humaine) ; Post `Simple_Lower` (libs/common → question
  humaine avant) ; LLR troncature `Validate_All` ; conversions P1 `aclida_completion_tests.adb:4123,4133` (O-U5b-19).
- Sites Short_Name RÉSERVÉS à U5c jusqu'à son merge (O-P-1) : help builder (~:398), completion engine (~:337),
  command-serialization .ads (~:372), tests completion (~:524). Liste exacte → parent tôt.
- Interdit : `tools/`, `Makefile`, `.github/`, tout `.gpr`, tout `alire.toml` (besoin → question au parent) ;
  migration substantielle help/completion/serialization/shortcuts hors sites Short_Name (= U5d).

## Séquencement
- Mini-lot FORMAT (gnatformat de tout le dépôt) merge d'abord. AUCUN commit de code avant annonce du merge FORMAT par
  le parent ET rebase sur main. Ordre de merge : FORMAT → U5c → U5d.
- Gates : tour pc-amd-wsl hors ligne ; VPS `heziode@paseo-agents` (srv_o6Z0bY7MONr7) pour tout ; créneau de clôture
  demandé au parent.
- Clôture : rebase sur main ; prove-diff CRATE=cli NEW = 0 au VPS ; ligne du plan + check-coverage, check-client,
  sondes CI (check_help_surface.sh, check_framework_only.sh, check_execution_context.sh), test-cli, e2e,
  pre-review BASE=main, dco, ci-local-fast ; chaque RC vérifié par moi sur le SHA final.

## Précisions U5c aux règles (parent, lancement 2026-12-22)
- P1. Avis Codex À L'AVEUGLE AVANT toute décision non purement de planification, même « précédent » ; ma position
  écrite ici AVANT lecture de l'avis. Concordant → je décide (O-U5c-n, au rapport). Question humaine obligatoire (via
  parent, dès qu'elle se pose) : merge/push ; baseline/exemption ; API publique non prévue par plan/ADR ; CONOPS/ADR ;
  fait démenti après décision humaine ; divergence moi/Codex.
- P2. Seuls P0/P1 = refus. Codeur Haiku 5.5 neuf par tâche (Serena MCP), relecteur Terra neuf par round ; escalade
  2 refus → Sonnet 5.5 → 2 refus → Opus 5.5 → parent ; ≤ 2 sous-agents vivants ; je ne code jamais.
- P3. Builds locaux `flock /tmp/aclida-heavy.lock`, `-j2` ; prove-diff crate entière (cli ; + common, style si common
  touché) au VPS = seul verdict ; pas de budget/Assume/Annotate/code défensif ; AoRTE ; SPARK_Mode explicite (spec et
  corps) sur toute unité ajoutée ; pas d'`Assertion_Policy Ignore` nouvelle sans question humaine.
- P4. remote-gate `DETACH=1` sur la BRANCHE poussée, puis `gmake remote-gate-wait RUN=<id>` répété (runner Haiku,
  engine/workflow/runner.md) ; `env -u COLORFGBG`. check-coverage, check-client, sondes CI AVANT la clôture.
- P5. Hôtes partagés : rien ne se supprime sans accord humain ; pas de `alr toolchain --select`. Commits Conventional,
  `git commit -s`, sans Co-Authored-By ni marqueur breaking ; jamais merge/push vers main/origin.
- P6. Messages au parent par send_agent_prompt `notifyOnFinish: false` ; ne pas répondre aux simples résumés.
  Questions en français, autoportantes, options + recommandation.
- P7. Agent muet : .rc, git log, ps, puis relance. Pas de handoff à 120k ; vers ~800k, HANDOFF complet ici + parent.

- P8. (humain A-P-Repr, 2026-12-23, lots U5c/U5d) Une précondition publique de REPRÉSENTABILITÉ (borne de longueur
  qui exclut un débordement à l'exécution) se décide par consensus orchestrateur + Codex aveugle, sans question
  humaine, si : aucun appelant réel touché, un test, cas listé au rapport (§ décisions sans l'humain). Tout autre
  changement de contrat public reste une question humaine.

## Règles permanentes (recopiées de workflow/utf8-u5b/notes.md l. 19-108)
1. Délégation (humain 2026-12-14) : revue Codex à l'aveugle avant toute décision (Astra `codex/gpt-6.2-astra`
   thinking high pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification/atteignabilité),
   problème donné sans options ni recommandation. Avis identique au mien → je décide sans question, en O-U5b-n (verdict
   + faits), listée dans report.md § « Décisions prises sans l'humain ». Question OBLIGATOIRE (via le parent) seulement
   pour : merge ou push ; baseline ou exemption (PRE_REVIEW_ALLOW compris) ; API publique non décidée par le plan ou
   une ADR ; CONOPS ou nouvelle ADR ; fait démenti après une décision humaine ; toute DIVERGENCE moi/Codex. Échelle
   d'escalade épuisée : si une revue Codex bornée confirme la correction, elle s'applique.
2. Questions : en français, autoportantes (projet, lot et ce qu'il fait, comportement actuel avec exemple, ce qui est
   décidé, options avec coût/réversibilité/impact, recommandation, ce qui se passe sans réponse ; aucun sigle seul).
3. Rôles : codeur Haiku 5.5 neuf par tâche (profil Codeur) ; relecteur Terra neuf par round, à l'aveugle (diff + spec
   + décisions, jamais ma conclusion) ; seuls P0/P1 bloquent ; escalade 2 refus → Sonnet 5.5 neuf → 2 refus → Opus 5.5
   → parent. Au plus 2 sous-agents vivants à la fois ; archiver tout agent fini. Chaque prompt codeur exige Serena MCP
   (symbols overview, find_symbol, références, éditions par symbole, diagnostics).
4. Builds : tout build/test local sous `flock /tmp/aclida-heavy.lock` et `-j2` ; packet codeur commence par cette
   commande imposée ; build sans flock = refus du livrable. Versions vérifiées DANS `alr exec -- bash -c` depuis le
   crate. En local : compilation et tests ciblés seulement ; gates complets (gmake test, e2e, preuve multi-unités) sur
   le VPS par `gmake remote-gate`. Avant chaque commit et gate : `awk 'length > 120'` sur les fichiers modifiés (vide)
   + compilation des tests.
5. Preuve : tout codeur qui touche une spec, un contrat ou du code fantôme passe `prove-diff` de la CRATE ENTIÈRE (cli ;
   common et style s'il touche common) SUR LE VPS ou la tour ; le local n'est pas un verdict ; une revue ne remplace
   pas la preuve. Interdits : budget (--steps/Proof_Switches), Assume/Annotate, code défensif (Pre/sous-types/not null
   à la place des gardes), baseline ou exemption sans accord humain (diff exact). Rendre opaque ou isoler un lemme dans
   une petite unité privée est permis. Code inatteignable → humain. Jamais Ada.Strings.Unbounded pour stocker (si la
   preuve l'exige → question). Verdicts de preuve après `--clean`.
6. Gates distants : `gmake remote-gate REMOTE_ARGS="<hôte> <BRANCHE> <preset>"` — toujours sur la BRANCHE poussée,
   jamais sur un hash. Clôture : rebase sur main, puis preset `closing` sur la tour (créneau à demander au parent) puis
   `ci-local-fast`, ligne complète avec TOUS les ratchets ; vérifier moi-même chaque .rc et le SHA testé. Avant une
   clôture : `mv` (jamais rm) du `.proof-cache` et des `obj/gnatprove` du worktree de slug du lot sur l'hôte vers
   `~/remote-gate/u5b-proof-cache-backup/<date>/`, puis `.proof-cache` vide (sinon remote_gate.sh:526 le réensemence) ;
   clone partagé jamais touché. Gates détachés du TTY avec `env -u COLORFGBG` (setsid).
7. Attente : codeurs/runners attendent au premier plan en boucles bornées (`tail --pid` ou boucle sur .rc, < 10 min par
   appel), jamais de moniteur en arrière-plan avant de rendre la main ; jamais `pgrep -f` sur un motif de sa propre
   commande. Moi : pas de polling ; agent muet → vérifier .rc, git log, ps, puis relancer par send_agent_prompt.
8. Hôtes partagés (VPS paseo-agents, tour pc-amd-wsl) : rien ne se supprime sans accord humain (via parent) ; pas de
   `alr toolchain --select` ; pas de modif persistante.
9. Commits Conventional Commits, `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par
   fichier. Ni merge ni push vers main/origin. Pousser la branche vers les bares VPS/tour pour les gates : permis.
10. Pas de handoff à 120k tokens (humain 2026-12-15) ; notes.md à jour (décisions, agents en vol, verdicts, refus,
    prochaine action).

11. (parent 2026-12-15) Le lot outillage fait rendre RC 1 à `gmake prove-unit` dès qu'une unité a un finding, même
    en baseline. Dans les packets : `prove-unit` = diagnostic seulement ; verdict = `prove-diff` de la crate entière
    au VPS/tour. Jamais de critère « prove-unit RC 0 » sur une unité cli ayant des findings en baseline
    (command.adb, command-options.adb, command.ads).
12. (parent 2026-12-15, outillage T5) Toute unité AJOUTÉE sous libs/<crate>/src/ déclare son SPARK_Mode, spec ET
    corps (un corps n'hérite pas du On de sa spec ; sinon pre-review MASKING échoue). Ne PAS ajouter de SPARK_Mode
    aux corps existants qui n'en ont pas (ex. completion-shells-registry.adb) : sujet séparé porté par le parent.

13. (parent 2026-12-16, outillage fusionné, main = origin/main = d6ae9d44) : prove-unit RC 1/2 dès qu'un finding
    reste (diagnostic) ; étape `prove` de remote-gate FROIDE par construction (archive du cache du slug) → la partie
    « mv du .proof-cache avant clôture » de la règle 6 est CADUQUE ; `closing` gagne build-all-crates ; MASKING :
    SPARK_Mode explicite sur toute unité ajoutée (instanciation : `pragma SPARK_Mode (On);` de configuration) ;
    dérogation seulement `pre-review:BASE=main:PRE_REVIEW_ALLOW=<CAT>` ; `--resume` = même commit ET même commande ;
    gabarit runner : engine/workflow/runner.md § WAIT (y pointer les packets runner). Rebase sur d6ae9d44 confié au
    codeur Sonnet S2d-fix2 avant son gate VPS.

14. (parent 2026-12-16, gate-detach fusionné, main = 9c53ef20) : flux runner = `gmake remote-gate DETACH=1
    REMOTE_ARGS="…"` → `state=accepted run=<id>` ; puis `gmake remote-gate-wait RUN=<id>` répété (≤ 90 s par
    appel, sans ssh) ; décider sur la ligne `state=` ; plafond d'appels → rapport HANDOFF avec l'id, attente confiée
    à un runner neuf, rien relancé ; pilote mort → commande --resume du message. Idem local-gate. Tous mes packets
    runner passent à ce flux (engine/workflow/runner.md). Rebase sur 9c53ef20 confié au codeur S2b-1 avant son VPS.

15. (parent 2026-12-16) L'orchestrateur ne code plus lui-même, même un reformatage : tout passe par un codeur. Il a
    codé 3 fois inline (formats 340c2de4, value_providers_tests, et format du 16/12) : à ne plus faire.
    Packets : `gmake format` APRÈS le dernier edit et AVANT le commit, puis `git status` vide.

16. (parent 2026-12-17, arbitrage S1a-2) (1) Changement visible dans une spec PUBLIQUE non décidé → question humaine
    même si la revue le juge justifié ; privé/interne → consensus. FAIT : `Aclida.CLI.Env_Reader` est un
    `private package` (env_reader.ads:27) → Raw_Reading interne → décision par consensus. (2) AoRTE : pas de
    « inatteignable en pratique ». Atteignabilité théorique confirmée → borne prouvée en amont (Pre/sous-type ou
    diagnostic ordinaire au point d'entrée), jamais une garde défensive ; choix d'API/comportement non décidé →
    question humaine.

17. (humain A-U5b-10, 2026-12-17) Aucune autre unité ne prend de pragma `Assertion_Policy … Ignore` sans nouvelle
    question humaine (Value_Slices seule autorisée).

18. (humain via parent, 2026-12-18, SANS EXCEPTION) Toute décision qui n'est pas de la pure planification (forme
    d'API, contrat, interdit, test, classification) passe par un avis Codex À L'AVEUGLE AVANT d'être prise ;
    « application d'un précédent » ne dispense pas. Les décisions déjà prises sans avis restent marquées au rapport
    (relues par le parent au merge). Toute question humaine est ENVOYÉE au parent (send_agent_prompt) dès qu'elle est
    posée.

19. (parent 2026-12-18) Jalons (sous-lot clos, question humaine, blocage) → message explicite au parent par
    send_agent_prompt AVEC `notifyOnFinish: false` (sinon boucle de notifications) ; par
    send_agent_prompt. Résumés du parent (sans « Parent — ») : ne pas y répondre.

20. (parent 2026-12-18) Avant de lire un avis Codex, écrire MA position dans notes.md (comparaison aveugle).
    O-U5b-20 a été formée après l'avis Astra : écart noté au rapport.


## Faits d'exploration (Explore 2026-12-22, HEAD 14a155d4)
- 19 unités : diagnostics (4), errors (2), i18n (6), parsing ast/lexer/parser/tokens (7). String_Type le plus dense :
  errors.adb 40, errors.ads 39, i18n.adb 23, lexer.adb 22 (+13 Character_Type), parser.adb 19.
- `Aclida.CLI.Short_Names` n'existe pas. Sites short name : ~33 src (arguments, command-options, parsing-tokens/lexer/
  parser, help-builder.adb 399-461/720-783/824, completion-engine.adb 68-92/371-417, command-serialization.ads 374/881
  et .adb 220/548-550/618/693/1370-1410/1514-1534, root_command.ad? (built-ins 1313/1325/1339, 1516-1553, 1850-1854…),
  context.ad? 690/716, types-constrained-* (8 specs + corps)), ~50 tests, 22 exemples, 2 tests docgen, guide
  tutorials/01-getting-started.md 119/127. Total ≈ 109 fichiers.
- llr_8_parse.22 = requirements/llr/llr_8_parse.yaml:434-447 (ASCII visible 33-126 sauf `-`, `:`, `;`) ; citée
  lexer.adb:382 et aclida_posix_compliance_tests.adb (9 sites).
- Assign_Locations : `Pos` compte des code points (lexer.adb:604-606) puis indexe le String_Type (636-641) ; commentaire
  596-598 « Short option characters are ASCII ».
- Commits gelés hors HEAD : d8ddcacc (format lexer.ad?), 12e83d49 (lexer.adb), d07478a5 (lexer.ad?).
- `Types.Validation_Failure (String_Type)` types.ads:76 (surcharge UTF-8 validation.ads:88) ; 106 appels / 38 fichiers.
- `Resolution_Result.Error_Name : Unknown_Command_Name` command.ads:662 (privé `new String_Type`, :727) ; lu à
  command.adb:628, 637 seulement.

## Position orchestrateur sur le découpage (écrite AVANT l'avis Astra)
- S1 salvage : cherry-pick des 3 commits sur le lexer encore String_Type, build + tests lexer, prove-diff cli VPS
  (re-mesure ; attendu ≤ baseline, 112→106 historique sur standard). Premier, petit, isole l'effet de preuve.
- S2 parsing UTF-8 (tokens, lexer, parser, ast, seams, tests) + correction Assign_Locations (positions en octets,
  test non-ASCII régressif) + contrats de position token→AST préparant A-U5b-6.1. Le lexer reste Gold-candidat.
- S3 errors/i18n/diagnostics UTF-8 (12 unités) + tests + `Types.Validation_Failure` (A-U5b-45).
- S4 Short_Name : S4a commit préalable du paquet `Aclida.CLI.Short_Names` (prédicat, table d'intervalles générée
  UCD 18.0.0, tests, non utilisé) ; S4b bascule transversale en UN commit (codeurs successifs sur une branche de
  travail, squash final en un commit) avec `-?` long-only, tests `-@`/`-=` négatifs, llr_8_parse.22 amendée, guide.
  Le générateur de table ne peut pas aller dans tools/ (interdit) → question au parent (emplacement).
- S5 backlog : S5a Error_Name typé + accesseur (A-U5b-15, dépend S2) ; S5b preuve du lien Value_Slices ↔ AST puis
  retrait Pre testée + pont (A-U5b-6.1, dépend S2) ; S5c conversions completion tests 4123/4133 ; S5d LLR troncature
  Validate_All ; questions humaines Get_Default_Value (interface) et Simple_Lower (libs/common) posées tôt, travail
  seulement si accord.
- S6 clôture. Ordre S1→S2→S3→S4→S5→S6 (S3 et S4 indépendants ; S4 après S2 car la reconnaissance lexer en dépend).

## Agents en vol
- Astra eb73e16f-a34c-4877-8e8e-e4b85c3fc691 (codex/gpt-6.2-astra high, auto-review, consigne lecture seule) : avis
  aveugle sur le découpage, lancé 2026-12-22.

## Journal
- 2026-12-22 : notes.md/plan.md créés (plan PROVISOIRE) ; liste des fichiers Short_Name envoyée au parent.
- 2026-12-22 parent : (1) les 2 sites `Conversion_Boundary.To_Wide` d'arguments et ceux de diagnostics me sont
  attribués (arity, code_point_slice, root_command restent U5e) ; (2) numéros de lignes completion tests à revérifier
  (U5d voit 4148/4158, 585) → liste par fonction ; sites d'appel `Tr` dans 8 fichiers U5d (help-builder,
  help-renderer, help, help-list_layout, shortcuts, install, engine, registry) à ajouter à la liste réservée.
  Explore a084608f lancé pour la liste par sous-programme.

## Avis Astra eb73e16f sur le découpage (lu APRÈS la position ci-dessus) — archivé
Ordre : (1) 3 cherry-picks séparés 12e83d49, d07478a5, d8ddcacc ; (2) parsing UTF-8 : commit Tokens+AST, commit
lexer+parser, noms courts historiques conservés, Error_Name + accesseur dès l'AST typé ; (3) commit correctif dédié
Assign_Locations (double coordonnée scalaires/octets, tests valeur attachée, séparateur, vide, positions) ;
(4) i18n puis Errors + Types.Validation_Failure puis Diagnostics (risque : tableau de paramètres et composants de
`Translation_Request` i18n.ads:136-161 → stockage privé défini) ; (5) Short_Names en UN commit, paquet compris
(commit préalable = décision humaine) ; relais de codeurs à rédacteur unique + intégrateur ; (6) lien Value_Slices ↔ AST
sur la grammaire finale (Assign_Locations est SPARK_Mode Off), retrait du pont ; commits indépendants LLR Validate_All
et completion tests 4148/4158. Oublis : llr_1_cmd.yaml:297-304 prescrit aussi `-?` (à amender) ; générateur sous
libs/cli/scripts/ lisant tools/ucd/data/18.0.0. Preuve : prove + prove-diff-cli après les cherry-picks et au HEAD
final ; prove-unit entre.

Comparaison : concordance sur l'ordre général, Assign_Locations avant la bascule, Value_Slices après parsing.
Écarts : (a) j'avais un commit préalable S4a pour le paquet Short_Names → Astra : décision humaine. Je me range à la
lecture stricte de la décision humaine (paquet dans le commit unique) : O-U5c-1, pas de question (retour au périmètre
imposé). (b) Error_Name dès S2 (Astra) vs S5a (moi) : planification, adopté. (c) Value_Slices en fin (Astra) vs après
S2 (moi) : planification, adopté (grammaire finale). (d) générateur : moi question, Astra libs/cli/scripts →
question Q-U5c-1 au parent avec options (tools/ucd existe : crate Ada + regenerate.sh + data/18.0.0).
- O-U5c-1 (consensus après ralliement) : `Aclida.CLI.Short_Names` et sa table entrent dans le commit unique de la
  bascule ; préparés dans le worktree par relais de codeurs, commit signé par l'intégrateur.
- O-U5c-2 (planification) : amender aussi llr_1_cmd.yaml:297-304 (`-?`) dans le commit Short_Name.

## Liste réservée par sous-programme (Explore a084608f, HEAD 14a155d4) — envoyée au parent
Correction : mes premiers numéros 524/4123/4133 venaient du rapport U5b (périmés) ; à 14a155d4 : 585 et 4148/4158.
Short_Name :
- help-builder.adb : Build_Left_Column (399-401, 440-474) ; Fill_Options_Section (720-722, 775, 783, 787) ;
  Fill_Inherited_Options_Section/Same_Name (824).
- completion-engine.adb : Find_Chain_Option (68-92) ; Classify_Option_Word (127, 138) ; Get_Option_Completions (277)
  et Append_Command_Options (371-419) ; Generate_Normalised/Collect_Already_Used (698) ; Generate_Normalised (766).
- command-serialization.ads : Dump_Options.Version_Short_Name (370-374) ; Dump_Input privé (877-881).
- command-serialization.adb : Make_Dump_Input (220) ; dans Serialize_To_JSON : Short_Spelling (548-550),
  Display_Name (618), Same_Option_Key (686, 693), Emit_Short_Alias (1370-1375), Emit_Feed_Option (1390-1432),
  Emit_Def_Option (1514-1534).
- aclida_completion_tests.adb : Test_Create_Option_With_Value_Hint 585 ; Test_Context_Option_Value_After_Long_Option
  720 ; Test_Context_Flag_Then_Next_Word 786 ; Test_Context_Consumed_Option_Value 812 ;
  Test_Provider_Invoked_For_Option_Value 931-936 ; Test_Value_Hint_For_Option_Value 963-966 ;
  Test_Hidden_And_Deprecated_Options_Filtered 1053-1055 ; Test_Global_Option_On_Subcommand 1118 ; 6 tests
  `Should_Early_Exit (…,'h','V')` 1215-1260 ; Test_Cursor_At_Last_Word 1313 ; Test_Already_Used_* 2544-2595 ;
  Test_Inherited_Option_Along_Nested_Chain 2625 ; Test_Nested_Subcommand_* 2654, 2707 ;
  Test_Global_Option_Before_Subcommand_Resolves 2680 ; Surface_Complete 3748 ; Test_Non_ASCII_Subcommand_Completion
  4216 ; S5c : Test_Home_Raw_Octets 4148, 4158.
Tr (`I18n.Call_Sites.Tr (Msgid : String_Type; Ctxt : String) return String_Type`, call_sites.ads:86), sites U5d :
help-builder 39 (Overflow_Group_Title, Build_Annotations, Fill_Options_Section, Fill_Inherited_Options_Section,
Fill_Positional_Arguments_Section, Fill_Section) ; help-renderer 12 (Annotation_Text, Render_Detailed_Block) ; help 9
(Arity_Description, Get_Option_Arity_Description) ; help-list_layout 5 (Render_Allowed_Detailed, Render_Annotation) ;
shortcuts 6 (Add ×2, Remove) ; completion-install 3 (Reload_Hint) ; completion-engine 2 (Get_Option_Completions) ;
registry 0. Hors U5d : diagnostics-rendering 6, validation 6, arity 4, validation-concrete_conditions 2,
validation-concrete_effects 2, errors 1, execution 1, types-constrained-strings 1 (total 99).
To_Wide (attribués) : arguments.adb Canonical_Delimiter 627, Get_Implicit_Value_As_String 703 ;
diagnostics-rendering.adb Quote_Token 122, WW_Length 193, Marker_Rows 425/450, Wide_Argv 497, Highlighted 506/539,
Snippet 650.

## Position orchestrateur Q-U5c-2/3 (écrite AVANT l'avis Astra e17e2859)
- Q-U5c-2 Get_Default_Value : garder en l'état dans U5c (1 violation en baseline, API publique, K4 de KI-051 refond
  les lectures typées par handles) ; renvoyer à KI-051 K4 / Track 3. Pas de travail U5c.
- Q-U5c-3 Simple_Lower : aucun besoin concret dans U5c (parsing/erreurs/i18n/diagnostics/noms courts n'utilisent pas
  de clé repliée) ; renvoyer à un lot libs/common ultérieur. Pas de travail U5c.
- Agent en vol : Astra e17e2859-fd11-4da9-bf74-2c5111168fbd (avis Q-U5c-2/3). Jalon 2 envoyé au parent (plan, liste
  réservée corrigée, Q-U5c-1 ; défaut (B) libs/cli/scripts).

## Avis Astra e17e2859 (lu après ma position) — archivé ; CONCORDANT
- Get_Default_Value : corps de base (fonction d'expression, arguments.ads:1264/1277) inatteignable car 18 paires
  redéfinies (6 familles × positionnel/option/env) ; l'essai A-U5b-53-14 du getter abstrait portait les violations de
  1 à 2 ; interface publique = coût transversal, à réserver à un besoin d'extension concret. Garder.
- Simple_Lower : Post inconditionnelle de bien-formation FAUSSE (entrée `C3 28` ressort intacte, test
  case_mapping_tests:384) ; seule une forme conditionnelle `Is_Well_Formed (S) ⇒ Is_Well_Formed (Result)` serait
  juste ; idempotence coûteuse ; aucun consommateur U5c. Garder.
- O-U5c-3 (consensus) : A-U5b-53-14 maintenue, aucun travail Get_Default_Value dans U5c, aucune API publique changée.
- O-U5c-4 (consensus) : A-U5b-37 maintenue, libs/common non touché ; à rouvrir (forme conditionnelle) au premier
  consommateur qui conserve/renvoie le résultat typé. S5d sans objet → plan mis à jour.

## Prochaine action
- S1 code fait (codeur Haiku 2e0c4dee, archivé) : 37fddafb (12e83d49), ad61ade2 (d07478a5), 50cbefaa (d8ddcacc ; d'abord
  sauté à tort par le codeur, réappliqué sur consigne). Vérifié par moi : diff main..HEAD hors workflow = lexer.ad?
  seuls ; build cli RC 0 ; tests 3273 OK / 0 échec (sur ad61ade2, 50cbefaa = blancs seuls, build RC 0). Sign-off en
  double (trailer source + -s, même identité) : sans effet DCO.
- En vol : runner Haiku VPS `prove prove-diff-cli` (mesure 1), DETACH=1 sur la branche.
- Runner 44461c46-5fee-4f36-8444-c013c371e163 : VPS prove + prove-diff-cli sur 48789485 (mesure 1).

## Position orchestrateur sur la forme d'API S2 (écrite AVANT l'avis Astra S2)
- Précédents U5b (O-U5b-2/3/4, A9) : tout record PUBLIC de parsing-tokens/ast portant du texte → texte dans un
  composant de type privé (Stored_String) + accesseurs `UTF_8_String` (Post 'First = 1) et constructeurs UTF-8 ;
  collections publiques de chaînes → `Aclida.Containers.String_Vectors` ou type collection privé.
- Lexer/parser : profils publics en `UTF_8_String` ; entrée argv = UTF_8_String validé en amont (Ingress) ; les
  octets bruts ne passent pas par le lexer. Noms courts gardés en Character_Type (S4).
- `Resolution_Result.Error_Name` : type privé `Unknown_Command_Name` gardé, contenu `Stored_String` issu de la valeur
  AST typée, accesseur public `Unknown_Command_Name_Text (R) return UTF_8_String` (nom à décider), décidé A-U5b-15.
- Seams de test suivent les profils. Positions (`Loc`) : en octets dès S2b ? → non, S2c dédié (Astra 1).
- Astra 2a37c78d-9ebe-4934-9845-12999c3284a4 : avis aveugle forme d'API S2 (tokens/AST/lexer/parser).

## Avis Astra 2a37c78d (forme d'API S2, lu après ma position) — archivé ; CONCORDANT
- Commit 1 (S2a) : `Token` garde Kind/Loc/Level publics, `Value` dans un porteur privé (Stored_String) lu par
  `Get_Value → UTF_8_String` ; fabriques UTF-8 ; `Make_Short_Option (Character_Type)` encode en UTF-8 ; Null_Token,
  Tokens_Equal, Value_Length à sémantique préservée. AST : Unknown_Parameter (Name, Value), Parsed_Option (Name,
  Value), Parsed_Flag (Name), Parsed_Argument (Value) masqués dans des porteurs privés, `Make_Unknown` ajouté ;
  distinction valeur vide/absente préservée ; égalités comparent les mêmes champs (Unknown_Params_Equal ignore Loc et
  Is_Positional). Porteurs définis avant l'instanciation des vecteurs (modèle Option_Text) ; Post de contenu sur les
  fabriques. `Unknown_Command_Name` → porteur Stored_String ; `Get_Error_Name (Result) return UTF_8_String` total, vide
  au succès ; Resolve_Command passe `AST.Get_Argument (Tree, 1)` ; détour `Error_Result_Text` supprimé.
- Commit 2 (S2b) : lexer lit l'élément typé de String_Vectors ; `Is_*_String`, `Looks_Like_Negative_Number`,
  `Tokenize` privé en UTF-8, Pre de longueur (10 000) gardées, bornes quelconques ; contrats Find_Char/Max_Token_Vector/
  Append_Token gardés ; Extract_Word par fonction ou porteur (pas d'`out UTF_8_String`). Parser : `Option_Def` public,
  porteur privé Long_Name/Description/Delimiters + 3 lecteurs, Short_Name Character_Type ; Def_* et
  Too_Many_Unknown_Message en UTF-8 ; Options_Equal. Seams (libs/cli/tests/src) migrés ensemble. Champs
  Message/Token des diagnostics de Parse_Result : coordonner avec S3c.
- Impact : root_command.adb ~137 lignes candidates, tests lexer 179, parser 122, POSIX 77.
- O-U5c-5 (consensus) : forme d'API S2 ci-dessus (conséquence d'A9 + A-U5b-15) ; accesseur `Get_Error_Name`.

## S2a (2026-12-23)
- Codeur Haiku b97b9b4a (vivant pour les corrections) : commit 17ffcb46 (26 fichiers, +991/−394) ; build lib/tests
  RC 0 ; 3274/3274 tests (+1 Test_Get_Error_Name_Keeps_UTF_8_Bytes) ; vérifié par moi : git log/status/stat, sign-off.
- Signalé par le codeur : `Short_Option_Text` remplace un octet ≥ 128 par U+FFFD, branche morte depuis le lexer
  (Is_Valid_Short_Option_Char ASCII) ; vivante pour un appelant direct de Make_Short_Option ; disparaît à S4.
- `--@covers none:` sur le test Get_Error_Name (aucune LLR n'énonce l'accesseur) ; erreur préexistante : le test
  voisin cite llr_1_cmd.2 (alias) → backlog trace.
- Nouveau paquet de test `aclida_parse_support.ad?` (renommages Has_Flag → Flag_Present…).
- Revue Terra r1 : 3709a37a-125d-4d48-8a65-e6a202ef45bd. Refus S2a : 0.
- Parent 2026-12-23 : classification U+FFFD = atteignabilité → avis Terra aveugle avant de la retenir ; si atteignable
  en théorie, borne prouvée en amont (règle 16) ; LLR (ou clause) pour Get_Error_Name avant clôture, par consensus.
- Position orchestrateur (AVANT avis Terra) : (1) ATTEIGNABLE en théorie — `Make_Short_Option` est public, un appelant
  direct peut passer un octet ≥ 128 ; SPARK way : Pre `Is_Valid_Short_Option_Char (Opt)` (ou plage '!'..'~') sur
  Make_Short_Option et retrait de la branche U+FFFD ; contrat transitoire (S4 remplace le profil) ; renforcement de
  Pre d'une fonction publique dont le seul appelant de production respecte déjà la borne. (2) LLR : clause ajoutée à
  la LLR du diagnostic de commande inconnue (llr_8_parse.27 ?) — « le nom inconnu est restitué à l'octet près par
  Get_Error_Name, vide au succès » — avec meta.decision, plutôt qu'une LLR nouvelle.
- Parent : une Pre sur Make_Short_Option (public) = question humaine ; envisager « avancer en S4 » (sous-type du
  domaine). Position révisée (avant avis) : S2a garde une conversion TOTALE (U+FFFD = réparation explicite, pas une
  garde : documentée dans le commentaire de spec) ; S4 remplace le profil par Short_Names.Short_Name, ce qui borne le
  domaine par sous-type et supprime la branche ; aucune Pre provisoire, donc pas de question.
- Terra r1 3709a37a (archivé) : DO NOT SHIP (refus S2a = 1). P1-1 aclida_parse_support.adb:13 `To_UTF` = `To_UTF_8`
  non total → `Text_Seam.Message_Text_Of`. P1-2 test Get_Error_Name non tracé → nouvelle LLR llr_1_cmd.66 (parent
  hlr_1_cli_commands.1). P2-3 Post de Get_Error_Name : vide au succès + aller-retour Resolution_Error_Result.
  Q1 : atteignable par client direct, pas depuis le lexer ; peut rester jusqu'à S4 (total documenté) + test direct
  Character'Val (16#80#) → EF BF BD. Q2 : LLR nouvelle llr_1_cmd.66 plutôt que clause de llr_8_parse.27.
- O-U5c-6 (consensus) : branche U+FFFD de Make_Short_Option gardée jusqu'à S4 (comportement total documenté), test
  direct ajouté ; aucune Pre provisoire, pas de question humaine.
- DIVERGENCE Q2 (moi : clause de llr_8_parse.27 ; Terra : LLR nouvelle llr_1_cmd.66) → question Q-U5c-4 au parent ;
  travail continue sur l'hypothèse Terra (recommandée, réversible).
- P2-3 accepté (Post sur une API nouvelle du lot, A-U5b-15) : correction dans l'amend.
- O-U5c-7 (consensus après ralliement, parent 2026-12-23, précédent O-Tool-3) : LLR dérivée NOUVELLE dans
  llr_1_cmd.yaml sous hlr_1_cli_commands.1 pour Get_Error_Name (option A Terra r1) ; ma position initiale (B : clause
  sous llr_8_parse.27) abandonnée. À lister au rapport : LLR dérivées à signer par l'humain au merge.
- Amend r1 : f9034d2f (3275/3275, validate-reqs RC 0, LLR llr_1_cmd.66 ; test 16#80# tracé none:). Revue Terra r2 lancée.
- Terra r2 3d2272f6 (archivé) : DO NOT SHIP (refus S2a = 2 → escalade : codeur Sonnet 5.5 neuf). Unique P1 :
  aclida_parse_support.adb:15 `To_Well_Formed (To_UTF_8 (Item))` jugé non total (« retypé UTF-8 avant la
  substitution ») ; fix proposé Text_Seam.Message_Text_Of. Le reste de S2a jugé conforme.
  Faits vérifiés par moi (lecture) : anystrings `To_UTF_8 (Source : String_Type) return String` (anystrings.ads:103) →
  pas de retypage ; `To_Well_Formed (S : String) return UTF_8_String` total sauf Pre `S'Length <= MAX_INPUT_LENGTH`
  (substitution.ads:52-58) ; `Aclida.CLI.Text_Seam` est `private package` (text_seam.ads:70) → inaccessible au crate
  de tests. Le codeur Haiku b97b9b4a (archivé) l'avait relevé.
  À faire (Sonnet) : vérifier le finding (CONFIRMED/REFUTED avec preuve) ; rendre la seule obligation restante
  explicite (Pre de longueur sur To_UTF, ou troncature/borne comme Message_Text_Of) ; fixup dans f9034d2f.
- Fix Sonnet f6c9ac5b (archivé) : finding r2 PARTIELLEMENT RÉFUTÉ (To_UTF_8 renvoie String ; Text_Seam privé) ;
  obligation de longueur rendue explicite : Pre `Length (Item) <= MAX_INPUT_LENGTH` sur To_UTF + commentaire.
  Commit de code réécrit d30fab77 (historique rebasé : docs 872a6d41, 97e57d50) ; 3275/3275 ; vérifié par moi :
  diff f9034d2f..d30fab77 = parse_support seul. Le codeur a utilisé git stash (déposé puis supprimé, liste vide).
- Revue Terra r3 : 6017352e-0109-4fad-b5f8-268651973e09.
- Terra r3 6017352e (archivé) : SHIPS. P2 : commentaire « Total » de To_UTF inexact (Pre de longueur) → corriger le
  commentaire dans S2b. S2a = oracle-passed (refus 2, escalade Sonnet 1 fois).
- S2b en vol : codeur Haiku 5c776e9a-631d-4e06-a873-70434fd324af.
- Preuve S2a (runner 39acfd0e, archivé) : run 85ee701f35c14a4eb0abf325a6b342b5 sur 5c8b9b4e : prove RC 0 (2492 s),
  prove-diff-cli RC 1 : 106 findings / baseline 111, FIXED 6 (lexer), NEW 1 `parser.adb precondition might fail`.
- Diagnostic Sonnet 65aa5308 (archivé) : NEW = parser.adb:818:34, `Next_Is_Value (Tokens, Context.Current_Index)`
  appelé 2 fois dans Collected_Value/Mode_Collector par d30fab77 (1 fois avant) ; même classe que 11 alarmes de la
  baseline (« cannot prove Index >= Tok.First_Index (Tokens) », Pre de Process_Token parser.ads:367 ne relie pas
  Context et Tokens). Correction A (S2b, steer au codeur) : un seul appel, constante `Has_Value`. Option B (Pre de
  Process_Token + Post de First_Index, tokens.ads:264) → backlog Track 3 (gain de preuve, baseline à régénérer).
- S2b : codeur 5c776e9a → f019f799 (32 fichiers ; 3275/3275 ; Has_Value l. 816 ; Find_Char Post Length (S) →
  S'Length, conséquence du type). To_Wide d'arguments.adb (Canonical_Delimiter, Get_Implicit_Value_As_String) GARDÉS :
  `Conversion_Boundary.To_Wide` n'accepte que String_Type → reportés en S3c avec les To_Wide de diagnostics (même
  mécanisme de décodage). Revue Terra r1 S2b + runner preuve sur la branche lancés.
- Terra r1 S2b 9256a6ff (archivé) : SHIPS, 0 finding.
- Preuve S2b (runner 1da9b82b, archivé) : run b818e6b803ff4e718fd2baef1ce2755d sur 05465e99 : prove RC 0 (2527 s),
  prove-diff-cli RC 1 : 121 / baseline 111, FIXED 16, NEW 26. Détail : lexer.adb 34:19, 39:67 (overflow S'First + I),
  39:34 (predicate), 213:35 ×6 (overflow Result_Len + 1, inlinés 244-273), 214:18 ×6 (index), 286:47 ×3 (Buffer init,
  range, predicate ; invariant l. 278) ; parser.adb 61:14 (predicate), 72:46/72:91 (Decimal_Image, range/predicate),
  220:86 (range "no-" & Long_Name (Opt), Pre parser.ads:429) ; spark-containers-parameter_checks.ads 46/49/52 (Post,
  instanciation aclida-cli-command.ads:791). S2b NON clos : sous-lot S2b-proof (après S2c, même fichier lexer).
- Parent 2026-12-23 : (1) aucun S3 avant prove-diff-cli NEW = 0 au VPS sur S2 complet (S2a-c + correctif) ;
  (2) packets SPARK : `flock … gmake prove-unit UNIT=<fichier>` en diagnostic local avant commit (verdict = VPS) ;
  correctif de preuve : Sonnet d'emblée possible (annoncer), lemmes isolés en petites unités privées si saturation.
  Ajouté au packet S2c par steer.
- S2c codeur 8235f90e : correctif écrit (Assign_Locations UTF_8_String, Pos code points + Byte_Pos octets par
  Sequence_Width_At ; Code_Point_Count local via Sequence_Width_At), 4 tests (3279/0). Aucun test rouge possible :
  défaut LATENT (Is_Valid_Short_Option_Char ASCII, donc octets = code points avant le `=`) — classification à faire
  confirmer par Terra (règle). Observation : un positionnel seul reçoit Loc 0 .. 0 (Last = From). Tests `--@covers
  none` : aucune LLR des positions de tokens dans llr_8_parse.yaml → arbitrage (LLR dérivée ?) via Terra.
  prove-unit local = preuve à froid de la crate entière (> 1 h 30, 7/22 443 VC) : arrêté sur ma décision ;
  `UNIT=` exige le chemin depuis la racine. Leçon : prove-unit local inutilisable sans cache chaud → le signaler au
  parent ; diagnostic de preuve = VPS.
- S2c commit 65b84754 (3279/0, format reflow lexer, prove-unit arrêté, aucun processus de preuve restant).
- Position orchestrateur (AVANT avis Terra S2c) : (a) défaut LATENT : Assign_Locations est un sous-programme de
  corps, appelé par le seul lexer après filtrage ASCII des noms courts → aucun appelant ne peut l'atteindre avec un
  octet non ASCII avant le `=` ; correctif préparatoire, tests de non-régression suffisants. (b) Trace : les
  positions de tokens (ADR-0030, legacy FUNC-PARSE-027) méritent une LLR dérivée dans llr_8_parse.yaml (Loc en code
  points, valeur attachée lue au bon octet), à créer dans S2c (amend) si aucune LLR existante ne les énonce.
- Codeur preuve Sonnet 16a6d02d-86f0-4217-af53-0bc42d1f0238 en vol (26 NEW, boucle VPS ≤ 3).
- Terra r1 S2c 1f0d73e7 (archivé) : DO NOT SHIP (refus S2c = 1) : P1 4 tests `--@covers none` alors que
  llr_8_parse.67 (yaml:1322, bornes du token valeur dans le texte décodé, parent hlr_2_cli_parsing.11) les couvre.
  Q1 : défaut LATENT confirmé (Assign_Locations privé, seul appelant Tokenize_Args_Leveled, noms courts '!'..'~').
- O-U5c-8 (consensus) : défaut d'Assign_Locations latent, correctif préparatoire sans test rouge ; trace des tests
  S2c = llr_8_parse.67 existante (ma position : LLR dérivée seulement si aucune n'existe → concordant).
  Correction confiée au codeur Sonnet (fixup + autosquash après sa boucle de preuve), puis Terra r2 S2c.
- Codeur preuve Sonnet 16a6d02d (archivé) : commit a2fcf268 ; itérations VPS : b53a6d37 (100/111, NEW 7),
  e0516f5f (94/111, NEW 2), 8038bd86 sur b7a21ed2 (93/111, NEW 1, FIXED 19). Corrections : Byte/Part indexés
  S'First + (I - 1) ; nouvelle unité privée aclida-cli-parsing-boundary_cuts.ad? (Is_Boundary, Cut, lemmes Static) ;
  Add_Octet Pre/Post + invariant ; Buffer initialisé ; Decimal_Image manuel + Post + Lemma_ASCII_Well_Formed ;
  Matches_Option par tranches ; Option_Store_Vectors avec égalité `Same_Option` (champ à champ) ; Code_Point_Count
  avec lemme + Loop_Variant. Fixup trace S2c → f4eb0b26 (llr_8_parse.67), validate-reqs/trace-check-code RC 0.
  NEW restant : lexer.adb:342:47 Extract_Word `To_Stored (Buffer (1 .. Result_Len))` predicate (Start_Pos peut
  tomber au milieu d'une séquence). Le codeur croyait Extract_Word/Skip_Whitespace publics : FAUX, ils sont dans la
  PARTIE PRIVÉE de lexer.ads (private l. 188 ; déclarations l. 290, 301) → contrat interne, pas de question humaine.
- Position orchestrateur (AVANT avis Terra) : Pre interne `Sequence_Width_At (Input, Start_Pos - 1) > 0` sur
  Extract_Word + Post de Skip_Whitespace (frontière après espaces ASCII), copie par séquences entières avec
  invariant de préfixe bien formé ; Tokenize prouve la Pre par le lemme de frontière après ASCII.
- Terra 74e1b621 (archivé) : S2c f4eb0b26 r2 SHIPS → S2c oracle-passed (refus 1). Preuve a2fcf268 r1 DO NOT SHIP
  (refus tâche preuve = 1) : P1 `pragma Assertion_Policy` dans boundary_cuts.ads:26 et .adb:14 (interdit) ;
  P1 NEW Extract_Word (contre-exemple « é », Start_Pos = 2 → A9). Comportement jugé inchangé (Decimal_Image 0 et
  Natural'Last, Matches_Option, Same_Option, Buffer).
- O-U5c-9 (consensus, Terra concordant avec ma position) : contrats PRIVÉS (partie privée lexer.ads:188) :
  Extract_Word Pre `Boundary_Cuts.Is_Boundary (Input, Start_Pos - 1)` ; Skip_Whitespace Post résultat non nul =
  frontière ; copie par séquences entières + invariant de frontière ; lemme de concaténation/coupe. Pas de question.
- Parent 2026-12-23 : consigne prove-unit local RETIRÉE ; diagnostic = prove + prove-diff-cli au VPS (DETACH=1) après chaque sous-lot SPARK ; pas de seed du cache local.
- Codeur preuve r2 Sonnet cd5be7e6 (archivé) : runs 9d6070b0 (96/111, NEW 4) puis
  6421a6d1985b4b82b4c25ad1f02752d8 sur 6ee89528 : prove RC 0 (3709 s), prove-diff-cli RC 0, 88 / baseline 111,
  NEW 0, FIXED 23 — vérifié par moi (remote-gate-wait) ; arbre 6ee89528 = HEAD 4e484ee0 (git diff vide). Commit
  de preuve squashé : 23f4aed8. Assertion_Policy retirés (grep vide). Contrats privés Skip_Whitespace/Extract_Word
  (Pre `Input'Length < Natural'Last`, frontière ; Post frontière) ; lemmes Lemma_Append, Lemma_Boundary_At_Start,
  Lemma_Same_Content, Lemma_ASCII_Octet ; copie par séquences dans Extract_Word.
- Revue Terra r2 du commit de preuve 23f4aed8 lancée.
- Terra 277f8172 (archivé) : preuve 23f4aed8 r2 SHIPS, 0 finding. S2 COMPLET clos : S2a d30fab77, S2b f019f799,
  S2c f4eb0b26, preuve 23f4aed8 ; prove-diff-cli NEW 0 (run 6421a6d1985b4b82b4c25ad1f02752d8, 88/111).

## Position orchestrateur sur la forme d'API S3a i18n (écrite AVANT l'avis Astra)
- `Call_Sites.Tr`, `Tr_Text`, `Tr_Template` : Msgid/Default/arguments et résultat en `UTF_8_String` ; `Ctxt` reste
  `String` ; forme syntaxique des appels (`Msgid => "..."`) inchangée pour l'extraction .pot (pot = oracle).
- `Translation_Request` et records publics de I18n portant du texte : porteurs privés (A9) + accesseurs UTF-8 ;
  tableau de paramètres → type collection privé d'éléments Stored_String (ou String_Vectors), longueur bornée par
  contrat ; callbacks de traduction (accès à sous-programme) en UTF-8.
- Résultat d'un catalogue mal formé/absent : chemin total (repli sur Default), pas de conversion non totale.
- Appelants (99 sites Tr hors i18n, dont 7 fichiers U5d réservés) : adaptation de l'expression d'appel seule.

## Avis Astra 01f82ae0 (forme d'API S3a, lu après ma position) — archivé
- Tr (Msgid, Ctxt : UTF_8_String) return UTF_8_String ; idem Msgid_Plural, Default, résultats de Tr_Template/
  Tr_Plural ; Tr_Text/Tr_Text_Plural gardent leur résultat structuré ; App_Text/Opaque UTF-8 ; FUSION de
  Tr_Template_ST dans Tr_Template (l'extracteur reconnaît déjà Tr_Template) ; Localized_Message rend UTF-8 (repli =
  message du diagnostic, y compris erreur de capacité).
- Translation_Request : Kind et N publics, 3 textes en composant privé + fabrique/lecteurs ; Params/Param_Count →
  collection privée (8 cellules Stored_String, compte 0 .. 8, Element sous 1 <= I <= Count, ajout sous Count < 8,
  Post ordre/contenu/compte). Translated_Text → type privé (fabrique, lecteurs rendu/msgid/contexte/paramètres),
  No_Text gardé ; copie au traducteur expurgée.
- Translation_Func, Translate, Compose_Identity, Get_Active_Locale, Normalize_Locale, Detect_Locale → UTF-8 ;
  comportements à préserver : Translate sans callback → msgid singulier ; Consult → Default si vide/désactivé ;
  Compose_Identity → pluriel si N /= 1 ; Compose : jetons ASCII 1-2 chiffres, tranches UTF-8 complètes, test
  `Piece'Length <= Natural'Last - Length (Result)` sinon modèle intact.
- POT : appels résolus à Call_Sites, noms/ordre des formels, littéraux nus ou concaténés gardés ; adaptations AUTOUR
  de l'appel ; le gate compare aussi les références fichier:ligne (régénérer, seules les références changent).
- Locale : Read_Environment → Env_Text.Value_Outcome (Argv_Limit) → First_Non_Empty → Normalize_Locale
  (LC_ALL, LC_MESSAGES, LANG, cache).
- POINT À DÉCIDER AVANT migration : l'observateur d'échec (call_sites.adb:35-45, translator_failure.ads:68-93) peut
  recevoir un préfixe coupé au milieu d'un caractère UTF-8 ; un UTF_8_String ne peut pas le conserver à l'octet.
- Commits : (1) collection, records, composition, callbacks, expurgation, observateur, exemples, seams ; (2) locales
  + consommateurs Root_Command ; (3) Tr + ~99 sites ; (4) helpers paramétrés/pluriels, Opaque, App_Text,
  Localized_Message, handlers de raccourcis, adaptations errors/diagnostics. Call_Sites et Parse_Messages sont Off.
Comparaison : concordant sur porteurs privés, collection, appels inchangés pour le POT, chemin total. Écarts :
`Ctxt` (moi : String ; Astra : UTF_8_String) → je me rallie (cohérence ADR-0045 : tout texte en UTF-8 ; un littéral
convient aux deux) : O-U5c-10. Fusion Tr_Template_ST : retrait public, conséquence de la représentation unique
(précédents A9/O-U5b-3) : O-U5c-10. Observateur coupé : à classer (Terra) avant décision.
- Position orchestrateur observateur (AVANT avis Terra) : appliquer le précédent humain A-U5b-2 (troncature au plus
  long préfixe UTF-8 complet, unité Failure_Cut) au texte transmis à l'observateur ; changement d'octets seulement
  quand la coupure tombait dans un caractère ; conséquence d'ADR-0045 + A-U5b-2, test dédié ; pas de question si
  Terra concorde.
- Terra f59af2bd (archivé) : observateur = coupe `Whole (1 .. 200)` en octets sans marqueur ; enregistré par
  Root_Command (Record_Translator_Failure → diagnostic callback-error) ; tests figent la coupe ASCII
  (i18n_failure_tests.adb:271-319, 750-762) ; aucune coupe multi-octets testée. Classement Terra : DÉCISION HUMAINE
  (A-U5b-2 visait Bounded_Failure_Text 65 536 ; changement visible dans le diagnostic). DIVERGENCE avec ma position
  → Q-U5c-5 au parent (recommandation : plus long préfixe complet sans marqueur, ASCII inchangé).
- A-U5c-5 (humain) : observateur = plus long préfixe UTF-8 complet ≤ 200 octets, sans marqueur ; test 199 a + é + z → 199 a. À inclure dans le commit S3a « collection/records/observateur ».
- S3a-loc codeur Haiku 062fe62d : 9d4a41b8 (locales UTF-8 ; Root_Command.Set_Locale/Get_Locale UTF-8, cache
  Stored_String ; pot régénéré références seules ; 3279/0 ; prove --unit i18n.adb 0 constat). Boundary_Cuts déplacé
  vers l'enfant privé Aclida.CLI.Boundary_Cuts (accepté, interne). Pliage ASCII dans Normalize_Locale REFUSÉ
  (changement non ASCII, ex. POSİX) → Simple_Lower + To_Well_Formed (total, octets identiques si bien formé), amend.
  Leçon : sous -gnatW8 un littéral "é" de test = 1 octet Latin-1 → écrire les octets UTF-8 par Character'Val.
  Serena find_referencing_symbols vide sur Ada (édition texte).
- Amend b6574f9e : Normalize_Locale passé SPARK Off (Simple_Lower Off) ; le codeur montre que POSİX ne changeait pas (Simple_Lower ne replie que les séquences de même longueur ⇒ pliage ASCII équivalent pour la comparaison). Mon refus reposait sur une prémisse fausse → retour à la version 9d4a41b8 (SPARK On) + tests POSİX + commentaire d'équivalence (à faire vérifier par Terra).
- S3a-loc final : 46f437a5 (= 9d4a41b8 + commentaire d'équivalence + tests POSİX ; 3279/0 ; prove --unit i18n.adb 0). Codeur 062fe62d archivé. Revue Terra + runner VPS lancés.
- Terra 2c485059 (archivé) : S3a-loc 46f437a5 SHIPS ; P2 : ajouter un test KELVIN SIGN (POS + U+212A → inchangé) → dans le commit S3a suivant.
- Preuve S3a-loc : run 9ecd1de2713a4be38581dd63a2c97aa1 sur 4d6a45fd : prove RC 0, prove-diff-cli RC 0, 88/111, NEW 0 (vérifié). S3a-core en vol : codeur Haiku 79e672e3-6add-40c5-b96c-39a59187fa94.
- S3a-core codeur 79e672e3 : b25c1b8f (≈ 60 fichiers de test migrés ; 3280/0 ; pot références seules ; test
  observateur 199 a + é + z → 199 a OK ; Kelvin ajouté). prove --unit i18n.adb : 15 NON PROUVÉES (Compose_Identity :
  post, Scan_Token, overflow I + 1, boucle) → correctif de preuve requis avant clôture S3a.
  API : Translation_Request (Kind, N publics ; Make_Request, Add_Param, Set_Param, lecteurs Msgid/Msgctxt/
  Msgid_Plural/Param_Count/Param) ; Message_Param_Array RETIRÉ ; Translated_Text privé (Make_Translated,
  Add_Text_Param, lecteurs, No_Text) ; Translator_Failure.Bounded_Message UTF-8 (A-U5c-5).
- Position orchestrateur (AVANT avis Terra) : (1) Pre publiques `Param (Index <= Param_Count)`, `Add_Param
  (Count < 8)`, Set_Param, Add_Text_Param = préconditions de REPRÉSENTABILITÉ (capacité 8 préexistante comme borne
  du tableau, débordement exclu) → A-P-Repr si aucun appelant réel touché + test + rapport. (2) Test
  `Test_Unset_Params_Beyond_Count_Not_Repacked` : propriété désormais garantie par construction (cellules au-delà
  de Count inobservables) → réduction acceptable si le test vérifie encore Param_Count et l'ordre ; à confirmer.
  (3) Redact + Simple_To_Lower sur octets UTF-8 : préexistant → backlog.
- Parent : A-P-Repr = bornes de LONGUEUR seulement ; une précondition de CAPACITÉ ne s'en réclame que si la borne
  était déjà un contrat public (sous-type d'index, Pre) reportée telle quelle ; sinon question humaine (précédent
  A-U5b-30 B). FAIT sur main (i18n.ads:127-153, 199-200) : `Max_Translation_Params = 8`, `subtype
  Translation_Param_Count is Natural range 0 .. 8`, `Message_Param_Array is array (1 .. 8)` ; champs publics Params
  et Param_Count ; doc « Params (1 .. Param_Count) is meaningful ». Donc : capacité 8 (Add_Param Count < 8,
  Set_Param/Add_Text_Param index ≤ 8) = borne publique PRÉEXISTANTE reportée ; MAIS `Param (Index <= Param_Count)`
  est plus strict qu'avant (lecture d'un indice 1 .. 8 au-delà du compte permise, valeur conservée — c'est ce que
  figeait Test_Unset_Params_Beyond_Count_Not_Repacked) → probable question humaine ; attendre l'avis Terra.
- Terra e520972f (archivé) : S3a-core b25c1b8f r1 DO NOT SHIP (refus = 1). P1 : Pre `Index <= Param_Count` de
  Param/Set_Param (i18n.ads:204) = nouveau contrat sémantique → décision humaine ; `Count < 8` d'Add_Param/
  Add_Text_Param (211, 285) = capacité préexistante, aucun appelant réel ne dépasse, MAIS aucun test ne remplit les 8
  cellules → ajouter un test de capacité complète (2 collections). Q2 : réduction du test légitime, le renommer
  (« Beyond_Count_Not_Repacked » faux). Q3 : Redact sans risque nouveau. A-U5c-5, Translate/Consult/pluriel,
  expurgation, conversions, profils Tr, .pot : conformes. CONCORDANT avec ma position → Q-U5c-6 au parent.
- S3a-proof Sonnet f0dd427e : 16b3abf9 (Compose_Identity prouvé : Scan_Token sur String + Post `Text (Last) = '}'`,
  Selected_Template Post, Append_Piece/Append_Run/Append_Param, Find_Next, Lemma_Closing_Boundary/End_Boundary
  Ghost Static, Loop_Variant ; `Fits` supprimé ; contrats en partie privée seulement) ; prove --unit i18n 0 finding ;
  VPS run 42a4aba3a3ac40c8b2db368867461238 sur 16b3abf9 : prove RC 0, prove-diff-cli RC 0, 88/111, NEW 0 (vérifié).
  Fixup tests edd0673e (renommage Test_Callback_Receives_Exactly_Count_Params ; capacité complète 8 + 8,
  llr_16_i18n.4) ; 3281/0. Squash du fixup par le codeur, puis Terra r2 S3a-core + revue 16b3abf9.
- Squash : cœur i18n 479313ba, preuve 712cd5d6 (arbre src = 16b3abf9 prouvé). Terra 698872b8 (archivé) : 479313ba r2
  SHIPS et 712cd5d6 SHIPS, 0 finding (Q-U5c-6 laissée à l'humain). S3a-core et sa preuve oracle-passed.
- S3a-tr en vol : codeur Haiku bc89e1ce-a98c-444a-995f-5a7805065e9b (Tr UTF-8 + ~99 appels).
- S3a-tr : e4fbf067 (Tr UTF-8, 125 appels src+tests, .pot : 33 lignes #: seulement, 3281/0). Msgid dynamiques (34 sites) : conversion gardée, mais aller-retour supprimé quand la source est déjà UTF-8 (amend demandé).
- S3a-tr amend final 9f2afbdf (3281/0, pot msgid inchangés ; 5 Message_Text_Of restants à source String_Type : Ann.Text ×2, Raw_Label, Ex.Description, Root.Get_Epilogue — U5d/U5e ; 21 allers-retours retirés). Codeur archivé ; Terra + runner VPS.
- Terra 4efff008 (archivé) : S3a-tr 9f2afbdf SHIPS, 0 finding. MAIS : `gmake test` échoue à compiler libs/cli/tests/env_read_failure (sélecteur privé Translated_Text.Text) — régression de 479313ba dans une crate de test séparée (leçon U5b) → à corriger dans le commit suivant, gate = gmake test complet + probes CI.
- Preuve S3a-tr : run 1033afb1bc5243a4b2745ade43019211 sur ac41fd2a : prove RC 0, prove-diff-cli RC 0, 88/111, NEW 0 (vérifié). S3a-rest en vol : codeur Haiku 1f703005-b2ea-434f-b1bf-997bffe38001.
- S3a-rest codeur 1f703005 (archivé) : 87a5d712 (env_read_failure réparée : lecteur I18n.Text ; support de test
  sans Aclida_Parse_Support) ; 0b5f010f (Tr_Template/Tr_Plural/Tr_Text*/App_Text/Opaque UTF-8, Tr_Template_ST
  fusionné, Localized_Message UTF-8 ; .pot : #: seules ; gmake test RC 0 complet, sondes 0/0/0, check-client 0 ;
  3281/0). Restes : libellés de tests et docs citant Tr_Template_ST (i18n_failure_tests 146-154, 987 ;
  docs/tech-specs/i18n.md ; docs/proof/boundaries.md).
- Décision à valider : type public privé `Param_Value` (Stored_String) + `To_Param` pour les tableaux de paramètres
  des helpers (élément de tableau contraint). Position orchestrateur (AVANT avis Terra) : conséquence d'A9/O-U5b-3
  (collection publique de chaînes → élément privé UTF-8) ; alternative à évaluer : réutiliser la collection privée
  de paramètres déjà créée (Translation_Request) ou Aclida.Containers.String_Vectors pour éviter un 2e type.
- Terra 54b00b8b (archivé) : 87a5d712 SHIPS, 0b5f010f SHIPS. Q1 : Param_Value (privé, Stored_String) + To_Param +
  `Param_Array is array (Positive range <>) of Param_Value` ; 235 To_Param dans 31 fichiers ; forme la plus conforme
  (A9/O-U5b-3) ; réutiliser Param_Collection ou String_Vectors alourdirait les appels. P2 : références obsolètes
  Tr_Template_ST : tests aclida_i18n_failure_tests .ads:34, .adb:146,154,987,999-1001,1110-1111 ;
  docs/tech-specs/i18n.md:706 ; docs/proof/boundaries.md:89,123 ; llr_16_i18n.yaml:81 ; CHANGELOG.md:166 ; et
  l'extracteur tools/i18n_extract (i18n_extract.ads:15,23 ; -walk.ads:14,24 ; -walk.adb:185,186,230,241,411 :
  variante R_Tr_Template_ST morte) — tools/ INTERDIT → signaler au parent.
- O-U5c-11 (consensus) : Param_Value + To_Param + Param_Array (conséquence d'A9/O-U5b-3) ; pas de réutilisation.
- À faire : commit docs/tests/LLR/CHANGELOG du renommage Tr_Template_ST (avec S3b) ; extracteur → parent.
- Preuve S3a-rest : run 215585139e194809861b6d0efcb431fc sur d55793d7 : prove RC 0, prove-diff-cli RC 0, 88/111, NEW 0 (vérifié). S3a CLOS (46f437a5, 479313ba, 712cd5d6, 9f2afbdf, 87a5d712, 0b5f010f).

## Position orchestrateur sur la forme d'API S3b errors (écrite AVANT l'avis Astra)
- Records publics d'Aclida.CLI.Errors portant du texte (message, détails, suggestions, nom d'option…) → textes dans
  un composant privé (Stored_String) + fabriques et lecteurs UTF-8 (A9, précédents O-U5b-2/10, O-U5c-5) ; vecteurs
  de textes → collection privée ou String_Vectors (O-U5b-3) ; rendu des messages via Tr* déjà UTF-8.
- `Types.Validation_Failure (Message : String_Type)` (types.ads:76) → `UTF_8_String` (A-U5b-45), sans nouvelle Pre ;
  ses ~68 appels qualifiés : littéraux nus ou textes déjà UTF-8.
- Troncatures/bornes existantes : reprendre Failure_Cut (A-U5b-2) si un texte est borné.

## Avis Astra f82b358b (forme d'API S3b, lu après ma position) — archivé ; CONCORDANT
- 3 commits : (1) Types.Validation_Failure UTF-8 sans Pre (deux fonctions gardées : instanciations génériques
  distinctes ; qualifier seulement les sites ambigus ; types-constrained-* integers/floats 14, modular/enumerations/
  fixed_point 8, strings 3, boolean_forms 1 ; tests ; exemple constrained_strings_demo 6 ; expression seule de
  completion-shells-registry.adb:374 ; helper docgen aclida_docgen-options.adb:323 à remonter vers UTF-8) ;
  (2) Substitution privée (2 Stored_String, Make_Sub, lecteurs Placeholder/Value), Substitution_Array public
  d'éléments privés (comme Param_Array), Format_With_Template UTF-8 ; ordre et recherche répétée préservés ;
  CORRIGER le débordement `Pos + Length (Placeholder)` sur correspondance terminale (suffixe vide avant l'addition) ;
  terminaison si une valeur réintroduit sa clé : préexistant, pas de Pre publique (backlog) ; (3) CLI_Error public
  (Category, Has_Custom) avec porteur privé (Message, Command_Path, Argument_Name, Provided_Value, Expected, Got,
  Custom_Message) défini avant CLI_Error_Array ; 3 Get_* gardés + 4 lecteurs ajoutés ; No_Error et distinctions
  vide/personnalisé ; 2 Make_Error, 10 fabriques, From_Validation_Result, From_Aggregate_Result, Set_Custom_Message,
  With_Command_Path, With_Argument_Name en UTF-8 ("" aux défauts) ; Format_Error/_Color/Format_Suggestions → UTF-8 ;
  candidats Unknown_* : vecteur UTF-8 ordonné ; résultats : stockage fixe de 3 suggestions (nom privé + distance),
  adaptation locale à Sug.String_Array dans le corps (Suggestions hors périmètre) ; Count de Format_Suggestions :
  pas de nouvelle borne. Aucun texte tronqué dans Errors. Rendu : Aclida.Terminal.Render_To_Text inchangé.
- O-U5c-12 (consensus) : forme ci-dessus.
- A-U5c-6 (humain) : (A) confirmée ; rien à changer (479313ba conforme).
- Parent : extracteur tools/i18n_extract → backlog outillage (ne pas toucher) ; CHANGELOG : seule la section Unreleased (steer envoyé) ; O-U5c-11 Param_Value = nouveau type public → Q-U5c-7 humaine a posteriori envoyée.
- A-U5c-7 validée. RÈGLE (parent) : tout NOUVEAU type ou sous-programme public non prévu par plan/ADR → question AVANT le commit, même avec consensus ; capacité 3 suggestions de CLI_Error : vérifier borne existante.
- Capacité 3 suggestions = Max_Error_Suggestions = Default_Max_Suggestions (errors.ads:71-74) : borne PRÉEXISTANTE. Q-U5c-8 (nouveaux sous-programmes publics S3b) envoyée AVANT les commits 2-3.
- S3b-1 codeur a1d1c9a8 (archivé) : 2a149ebe (refs Tr_Template_ST ; test doublon
  Test_Empty_Translation_Tr_Template_ST_Uses_Default SUPPRIMÉ → à confirmer par Terra ; CHANGELOG:166 est dans
  Unreleased) ; 37e89d10 (Types.Validation_Failure UTF-8 ; gmake test RC 0, sondes 0, 5 exemples, pot #: seules ;
  3280/0). docs/improvement-backlog.md garde Tr_Template_ST (historique, laissé). Terra + runner VPS lancés.
- Terra 36e3f9ea (archivé) : 2a149ebe SHIPS (suppression du test doublon légitime : corps identique, même --@covers llr_16_i18n.3), 37e89d10 SHIPS. P2 : lignes > 120 ajoutées dans docs/proof/boundaries.md:596,647 et llr_16_i18n.yaml:327 → replier (prochain codeur) ; .pot:273 ligne générée (artefact, pas d'action).
- A-U5c-8 (humain) : (A). Codeur S3b-2/3 lancé.
- Preuve S3b-1 : run 3799ab45b2d94d2fa7ea69c03bdf21d2 sur 22af088a : prove RC 0, prove-diff-cli RC 0, 88/111, NEW 0 (vérifié). S3b-2/3 en vol : codeur 2110768c-a3cd-435d-b934-6446c5a36890.
- S3b codeur 2110768c : ec927e96 (repli lignes), 8e20d6c9 (Substitution privé, Make_Sub, lecteurs, débordement
  terminal corrigé + tests ; gmake test RC 0, sondes 0, pot #:). Commit CLI_Error PRÊT NON COMMITÉ : nécessite un
  accesseur hors liste pour les tests llr_9_val.5 (ordre/distance des suggestions) ; aussi composant public
  `Content : Error_Content` (type privé) dans CLI_Error (forme O-U5b-10, couvert par A-U5c-8 ?).
- Position orchestrateur (AVANT avis Terra) : préférer un accesseur indexé `Get_Suggestion (Error, Index) return
  Error_Suggestion` avec Pre `Index <= Get_Suggestion_Count (Error)` (Get_Suggestion_Count existe déjà ; même forme
  que Param, A-U5c-6) plutôt que `Get_Suggestions` qui expose tout le stockage fixe ; question humaine dans les
  deux cas (sous-programme public nouveau).
- Terra 0a89c0e0 (archivé) : CONCORDANT : (b) `Get_Suggestion (Error, Index)` Pre `Index <= Get_Suggestion_Count`,
  retirer Get_Suggestions ; tests inchangés hormis l'appel ; borner le compte à 0 .. Max_Error_Suggestions
  (errors.adb:126-134 copie au plus le max mais stocke la longueur entière). Content : Error_Content = forme
  O-U5b-10 (couverte par A-U5c-8). → Q-U5c-9 au parent.
- A-U5c-9 (humain) : (A). Codeur 2110768c FERMÉ par Paseo, travail CLI_Error non commité dans le worktree → codeur neuf depuis l'état du worktree.
- S3b-3 codeur 4a6db992 (archivé) : 861e044b (CLI_Error UTF-8, Get_Suggestion indexé A-U5c-9, compte 0 .. 3 privé,
  Store_Suggestions = nombre copié ; gmake test RC 0 (4163 tests), sondes 0, help_styles_demo 0, pot #: (15),
  prove --unit errors 0). Question du codeur : Max_Count > 3 → troncature. Position orchestrateur (AVANT Terra) :
  inatteignable par les fabriques Unknown_* qui utilisent Default_Suggestion_Policy (Max_Count =
  Default_Max_Suggestions = Max_Error_Suggestions, même constante, configurable ensemble) → pas d'action ; à faire
  confirmer par Terra.
- Terra b2065550 (archivé) : ec927e96, 8e20d6c9, 861e044b SHIPS, 0 finding. Q1 : troncature Store_Suggestions INATTEIGNABLE (fabriques Unknown_* : Default_Suggestion_Policy, Max_Count = Default_Max_Suggestions = Max_Error_Suggestions ; Store_Suggestions privé) → O-U5c-13 (consensus) : aucune action.
- Preuve S3b : run ee71d604d6b543aa8a9578597c1bed64 sur 551e4a7c : prove RC 0, prove-diff-cli RC 0, 88/111, NEW 0 (vérifié). S3b CLOS (2a149ebe, 37e89d10, ec927e96, 8e20d6c9, 861e044b).

## Position orchestrateur sur S3c diagnostics (écrite AVANT l'avis Astra)
- Records publics de Diagnostics (Message, Token, Label.Text, Highlight.Text, Argv…) → porteurs privés + lecteurs
  UTF-8 (A9) ; tout NOUVEAU type/sous-programme public → question humaine AVANT commit (liste dans le packet).
- Rendu (diagnostics-rendering) : les 8 `Conversion_Boundary.To_Wide` (Quote_Token, WW_Length, Marker_Rows ×2,
  Wide_Argv, Highlighted ×2, Snippet) remplacés par le décodage de libs/common `Aclida.UTF_8` (code points), même
  rendu à l'octet près (colonnes de carets en code points) ; idem les 2 d'arguments.adb (Canonical_Delimiter,
  Get_Implicit_Value_As_String : aller-retour String_Type supprimé si le consommateur accepte UTF-8).
- Parsing : champs Message/Token de Parse_Result/Tokenize_Result (paquet parent Parsing) alignés sur la nouvelle
  forme ; Localized_Message déjà UTF-8.
- Parent : O-U5c-13 révisée → option CONTRAT : Store_Suggestions (errors.adb:127-134, privé) porte un clamp `Natural'Min (Suggestions'Length, Max_Error_Suggestions)` (pas de branche, pas de violation de couverture, mais clamp = code défensif) → Pre privée `Suggestions'Length <= Max_Error_Suggestions` prouvée depuis la Post de Suggest_* (Length <= Policy.Max_Count, politique par défaut = même constante), clamp retiré ; à faire en tête de S3c.

## Avis Astra ac113bf5 (S3c, lu après ma position) — archivé ; concordant sur le fond
- Diagnostics : profils texte simples → UTF-8 (Code des 4 constructeurs, Error/Warning/Add_Help/Add_Note/Point_At
  applicatifs, texte d'Add_Highlight, Rendering.Quote_Token) ; Diagnostic.Code en Stored_String privé ;
  Redacted_Marker "***" gardé ; Translated_Text/Span.Label/Pending_Point.Label… gardés (structurés) ; String_Lists
  = Indefinite_Vectors (Positive, UTF_8_String) (précédent effect_interface.ads:56) ; Highlight PRIVÉ (texte + rôle)
  → NOUVEAUX lecteurs publics Get_Text (H), Get_Role (H) → QUESTION.
- Rendering : garder les algorithmes en Wide_Wide_String, décoder par Aclida.UTF_8.Case_Mapping.Decode_Run
  (1 Wide_Wide_Character par scalaire, comme l'ancien décodeur sur entrée valide) ; géométrie MIXTE à préserver
  (First/Last en code points ; départs et plages internes en largeur Umwi.Count par scalaire ; longueur des labels
  et QL en code points) ; "***" ; réencodage sans BOM. Spéc du rendu à compléter (commentaire).
- Arguments : Canonical_Delimiter par Case_Mapping.Decode (S, S'First).Code_Point (Pre et repli `?` gardés) ;
  jointure : octets du premier scalaire (Sequence_Width_At (S, 0)). RISQUE PRÉEXISTANT : Set_Optional_Value permet
  plusieurs valeurs sans délimiteur → le getter indexe une chaîne vide (AoRTE) → à classer.
- Parsing : Parse_Diagnostic (partagé par Parse_Result/Tokenize_Result) : Kind, Is_Long, Loc, Position publics ;
  Message + Token dans un porteur privé → NOUVEAUX : type Parse_Diagnostic_Text (vue privée), Make_Parse_Diagnostic,
  Get_Message, Get_Token → QUESTION. Troncature à 4 096 (llr_8_parse.yaml:1134 dit « caractères », backend coupe en
  octets, rendu répare par U+FFFD) → QUESTION de sémantique.
- Commits : (1) Arguments ; (2) Parsing (porteur, troncature, tests) ; (3) Diagnostics API ; (4) Rendering (8
  To_Wide, comparaison d'octets : couleur, CJK, combinants, quotes, fenêtres, insertions, secrets ; golden
  libs/cli/tests/golden/diagnostics.golden).
- O-U5c-14 (consensus) : plan ci-dessus ; commit 0 = Pre privée de Store_Suggestions (clamp retiré).
  Q-U5c-10 (API nouvelle) et Q-U5c-11 (4 096) au parent ; risque Set_Optional_Value à faire classer par Terra.
- Position orchestrateur (AVANT Terra) sur le risque Set_Optional_Value : si plusieurs valeurs implicites sans
  délimiteur sont possibles par l'API publique, Get_Implicit_Value_As_String indexe une chaîne vide → défaut AoRTE
  préexistant ATTEIGNABLE ; correction par contrat (Pre sur Set_Optional_Value : délimiteur non vide si plusieurs
  valeurs, ou sous-type) = changement de contrat public → question humaine ; si inatteignable par construction
  (un seul chemin, délimiteur garanti), le documenter par une Pre privée.
- Terra 97950433 (archivé) : CONCORDANT : défaut AoRTE ATTEIGNABLE par l'API publique (Option aliased +
  Set_Optional_Value (O, ["a","b"]) sans délimiteur + Get_Implicit_Value_As_String → `Wide (Wide'First ..
  Wide'First)` sur chaîne vide, arguments.adb:694-709) ; fabriques typées l'empêchent déjà (types-constrained-
  strings.ads:791-806) ; forme conforme = Pre publique sur Set_Optional_Value `Length (Values) <= 1 or else
  Has_Delimiters (O)` → QUESTION. Divergence exigence/code : REQ-IRJSON-018 (llr_21_command_ir_json_dump.yaml:
  827-830) dit « même convention » que les défauts = ", " (llr_12_help.yaml:139-144) alors que le code joint par le
  délimiteur canonique → QUESTION (Q-U5c-12).
- A-U5c-10 (A), A-U5c-11 (C : 4 096 code points, contre ma recommandation). Position orchestrateur (AVANT avis Codex)
  sur le contrat interne de la coupe : fonction privée `Cut_At_Code_Points (Token : UTF_8_String; Max : Positive)
  return UTF_8_String` avec Post `Code_Point_Count (Result) <= Max`, `Result'Length <= 4 * Max`, Result préfixe de
  Token à une frontière (Boundary_Cuts.Is_Boundary), `Result = Token` si Code_Point_Count (Token) <= Max ; compteur
  linéaire par Sequence_Width_At + lemmes Ghost Static existants (boundary_cuts) ; marqueur ajouté après.
- Astra 7d7bf1db (archivé) : unité privée dédiée, Kept_Octets (B ≤ S'Length, B ≤ 4K, Is_Boundary, C(S,B) = min
  (N,K)), Cut (R'First = 1, longueur bornée, identité si court, préfixe B octets & marqueur sinon), compteur ghost
  opaque itératif C (octets hors 80..BF), lemmes Static (vide, avancement, croissance, préfixe + marqueur ASCII),
  copie indexée depuis 1 ; tests é/€/😀 autour de la borne, exactement K, K + 1, vide, 😀^K & z. Astra proposait
  de couper à la construction (Token stocké borné) ; MAIS llr_8_parse.55 (yaml:1106-1121) et parsing.ads:70-120
  disent : borne sur le texte CITÉ seulement (Bounded_Token/Dashed), marqueur COMPTÉ DANS les 4 096,
  Parse_Diagnostic.Token garde le token entier ; A-U5c-11 = « conforme au texte actuel de llr_8_parse ».
- O-U5c-15 (décision, alignée sur l'exigence humaine existante) : `Bounded_Token (UTF_8_String) return UTF_8_String`
  en CODE POINTS : identité si ≤ 4 096 code points ; sinon préfixe de 4 096 − 12 = 4 084 code points & marqueur
  (exactement 4 096 code points) ; borne en octets prouvée (≤ 4 × 4 084 + 12) ; Dashed ≤ 4 096 + 2 code points ;
  Token stocké ENTIER ; contrat interne selon Astra (Kept_Octets/compteur ghost opaque/lemmes Static) dans une
  unité privée. Pas de question (exigence existante appliquée) ; meta.decision A-U5c-11 sur llr_8_parse.55.
  Tests : P = a^4095 & X (X ∈ é, €, 😀) → entier ; P & z → coupé (4 084 cp + marqueur) ; a^4084 & X & … → coupe
  avant/après X ; 😀^5000 → borne octets ; vide.
- A-U5c-12 (humain) : (A)/(A) ; commit Arguments débloqué.
- S3c-0 : 10cfdb83 (Store_Suggestions : Pre privée, clamp retiré ; 3282/0 ; prove --unit errors 0). Constat répété : `gmake format` reformate 4 fichiers hors périmètre (showcase_app_types.adb, constrained-booleans.adb, enumerations-boolean_forms.adb, constrained-integers.adb) → dérive de format sur la branche (37e89d10 ?) à vérifier/corriger avant clôture.
- S3c-1 codeur 226a151d : d9915bfd (format 4 fichiers, tokens identiques), e5ed5468 (Pre Set_Optional_Value,
  To_Wide retirés d'arguments.adb, REQ-IRJSON-018 amendée, tests llr_8_parse.45 ; gmake test RC 0, sondes 0,
  prove --unit arguments 0). NON PRÉVU : surcharge PUBLIQUE ajoutée `Has_Delimiters (Option'Class)` (pour la Pre) ;
  défaut RÉSIDUEL : Set_Delimiters (O, "") après 2 valeurs implicites rétablit l'état invalide.
- Position orchestrateur (AVANT Terra) : invariant à garantir aux deux mutateurs : Pre publique sur Set_Delimiters
  `Delimiters'Length > 0 or else Implicit_Value_Count (O) <= 1` (lecteur existant ? sinon nouveau) ; la surcharge
  Has_Delimiters (Option'Class) est la façon minimale d'exprimer la Pre. Les deux = question humaine.
- Terra 493687c4 (archivé) : CONCORDANT : chemin résiduel confirmé ; seul mutateur fautif = Set_Delimiters
  (arguments.adb:604) ; fabriques typées sûres ; forme : Pre publique sur Set_Delimiters `Delimiters'Length > 0 or
  else Implicit_Count (O) <= 1` ; nécessite une surcharge publique `Implicit_Count (Option'Class)` (l'existante
  prend Argument_Access, arguments.ads:1395) ; `Has_Delimiters (Option'Class)` (arguments.ads:1350) nécessaire.
  → Q-U5c-13 au parent (2 surcharges publiques + Pre publique sur Set_Delimiters).
- Terra fe5eb3fc (archivé) : 10cfdb83, d9915bfd, e5ed5468 SHIPS, 0 finding (Q-U5c-13 hors classement). S3c-2 Parsing en vol : Sonnet 1f03b991-6c7b-4ba1-981b-6717d47cb8cf.
- A-U5c-13 (humain) : (A) ; petit commit confié (file d'attente) au codeur Sonnet 1f03b991 après son commit Parsing.
- S3c-2 Sonnet 1f03b991 (archivé) : 34d75532 (Parse_Diagnostic_Text privé + Make_Parse_Diagnostic/Get_Message/
  Get_Token ; Bounded_Token en code points via unités privées Diagnostic_Token_Counts (Count ghost opaque) et
  Diagnostic_Token_Cuts (Kept_Octets, Bounded…, Capacity_Text) ; 3287 tests) ; be7df163 (A-U5c-13 :
  Implicit_Count (Option'Class) + Pre Set_Delimiters ; 3288). VPS run 66e6e16f6be74e38b2efdf5b8b29dca8 sur
  be7df163 : prove RC 0, prove-diff-cli RC 0 (vérifié). Écarts signalés : (1) Post publique de Bounded_Token en
  octets (≤ 4 × 4 096, identité si ≤ 4 096 octets ?) — les Post en code points sont privées ; (3) `Kind : … :=
  Error_Unknown_Option` (DÉFAUT AJOUTÉ à un champ PUBLIC) + Default_Initial_Condition pour le flow ; (4) Error
  initialisé en tête de Process_Token ; (5) `with String_Types` ajoutés à tokens/parser/lexer .ads ; (7) Count ghost
  exécuté sous -gnata. Commit : aucune adresse privée dans les messages (vérifié).
- Position orchestrateur (AVANT Terra) : (3) défaut public sur Kind = changement visible non décidé → éviter :
  initialiser l'out/la variable au site (Make_Parse_Diagnostic) ; sinon question humaine. (1) vérifier que la Post
  publique « identité si ≤ 4 096 octets » ne contredit pas la sémantique code points (identité attendue jusqu'à
  4 096 CODE POINTS). (5) régression de dépendance publique à anystrings dans des specs migrées → à retirer si
  possible.
- Terra 5db4299a (archivé) : 34d75532 DO NOT SHIP (refus tâche Parsing = 1) : P1 défaut public `Kind :=
  Error_Unknown_Option` (parsing.ads:120) non décidé → retirer, initialiser explicitement par Make_Parse_Diagnostic
  au point d'usage (parser.adb:272 déjà correct) ; Relaxed_Initialization en dernier recours ;
  Default_Initial_Condition du type privé peut rester. Reste conforme (tests limites, unités privées, .pot, LLR).
  Q2 : `with String_Types` nécessaires (Character_Type dans les signatures publiques jusqu'à S4). Post publique en
  octets de Bounded_Token : acceptable comme contrat minimal (pas de fonction publique de comptage). be7df163 SHIPS.
- CONCORDANT avec ma position. Correction (fixup de 34d75532) APRÈS le codeur Diagnostics b8a8e29d (un seul
  écrivain) : codeur Sonnet neuf + VPS.
- S3c-3/4 codeur b8a8e29d (archivé) : f587e0aa (Diagnostics UTF-8, Highlight privé + Get_Text/Get_Role A-U5c-10,
  String_List Indefinite_Vectors UTF-8 ; gmake test RC 0, 3288) ; ff5bcfca (Rendering : 8 To_Wide → Decode_Run,
  Encode sans BOM, 3 tests d'octets CJK/combinant/secret ; gmake test RC 0 (3289), gmake e2e RC 0 ; exemples env_vars
  et telemetry_hook réparés (`with String_Types` inutilisé en spec cassait e2e AVANT : régression du lot, corrigée
  dans ff5bcfca)). Sondes check_*.sh NON exécutées (allowlist lean-ctx) → à faire exécuter. Argv mal formé :
  Message_Text_Of vs ancien To_Wide, identique pour UTF-8 valide, non testé pour invalide → à classer (Terra).
- Terra 4714ffb5 (archivé) : f587e0aa et ff5bcfca SHIPS, 0 finding ; géométrie conservée ; réparation des exemples légitime ; Q1 argv mal formé INATTEIGNABLE (Current_Run.Argv rempli par Message_Text_Of, root_command.adb:7969 ; ingress répare, ADR-0045:239 ; String_List n'admet que UTF_8_String) → O-U5c-16 (consensus) : pas de test supplémentaire. Fix Kind en vol : Sonnet 12fae9a2-f430-4bac-9048-c1e5fe4f4071.
- Terra 69b26f02 (archivé) : 0557687a r2 SHIPS (P1 corrigé, initialisation Parse_Success neutre) ; beb6de60 neutre.
  S3c CLOS. Preuve : run c9b0e7514cc04df5a757e5d23bc498b6 sur 460ed05d : prove RC 0, prove-diff-cli RC 0, NEW 0,
  68 / baseline 111 (43 FIXED) — vérifié.

# HANDOFF (2026-12-25, fin de S3c ; contexte orchestrateur ~650k ; remplacement demandé par le parent)

## État
- Branche feat/utf8-u5c-parsing-errors, worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5c, base main
  c60a125f (FORMAT mergé). HEAD = commit docs de ce handoff. Rien poussé vers origin (le remote-gate pousse vers le
  bare du VPS seulement). `.serena/project.yml` modifié localement par Serena : JAMAIS commité.
- Aucun agent en vol. Plan : workflow/utf8-u5c/plan.md. Questions/réponses : workflow/utf8-u5c/questions.md.
- Sous-lots clos (revue Terra SHIPS + prove-diff-cli NEW 0 au VPS, RC vérifiés par moi) : S0, S1, S2a, S2b, S2c,
  preuve S2, S3a, S3b, S3c, S5d (sans objet). Restent : S4, S5a, S5b, S5c, S6.
- Commits de code (main..HEAD, hors docs) :
  S1 : 37fddafb, ad61ade2, 50cbefaa (contrats lexer repris).
  S2 : d30fab77 (tokens/AST, Get_Error_Name, llr_1_cmd.66), f019f799 (lexer/parser), f4eb0b26 (Assign_Locations),
       23f4aed8 (preuve ; unité privée Aclida.CLI.Boundary_Cuts, déplacée ensuite sous Aclida.CLI).
  S3a : 46f437a5 (locales), 479313ba (requêtes/résultats de traduction), 712cd5d6 (preuve Compose_Identity),
        9f2afbdf (Tr), 87a5d712 (crate env_read_failure), 0b5f010f (helpers, Param_Value).
  S3b : 2a149ebe (refs Tr_Template_ST), 37e89d10 (Types.Validation_Failure), ec927e96 (repli lignes),
        8e20d6c9 (Substitution), 861e044b (CLI_Error).
  S3c : 10cfdb83 (Store_Suggestions par contrat), d9915bfd (format), e5ed5468 (Set_Optional_Value + To_Wide
        d'arguments), 0557687a (Parse_Diagnostic UTF-8, coupe 4 096 cp ; ex-34d75532), 97d022f1 (Set_Delimiters,
        ex-be7df163), 9dc471fb (Diagnostics, ex-f587e0aa), beb6de60 (Rendering, ex-ff5bcfca).
  (Certains hashes cités plus haut dans ces notes sont antérieurs à des autosquash : se fier à cette liste.)
- Dernier état vérifié : gmake test RC 0 (3289 tests cli + autres crates), 3 sondes RC 0, check-client RC 0,
  e2e RC 0 (sur beb6de60), pot : seules des lignes `#:` ont changé, prove-diff-cli NEW 0 (68/111).

## Décisions humaines (questions.md) : A-U5c-1 (générateur = extension de tools/ucd/src + regenerate.sh, aucun
.gpr/alire.toml), A-U5c-5 (observateur : plus long préfixe UTF-8 ≤ 200 octets sans marqueur), A-U5c-6 (Pre
Index <= Param_Count), A-U5c-7 (Param_Value validé a posteriori), A-U5c-8 (Errors complet), A-U5c-9 (Get_Suggestion
indexé), A-U5c-10 (Highlight Get_Text/Get_Role ; Parse_Diagnostic_Text), A-U5c-11 (4 096 CODE POINTS, marqueur dans
la borne, Token entier), A-U5c-12 (Pre Set_Optional_Value ; REQ-IRJSON-018 amendée), A-U5c-13 (Implicit_Count
(Option'Class) + Pre Set_Delimiters), A-P-Repr (Pre publique de LONGUEUR par consensus).
## Décisions par consensus : O-U5c-1 … O-U5c-16 (voir sections ci-dessus) ; à lister au rapport, avec O-U5c-11
« prise sans question préalable, validée A-U5c-7 ».
## Compteurs de refus (Terra) : S2a 2 (escalade Sonnet), S2c 1, preuve S2 1, S3a-core 1, S3c-Parsing 1 ; autres 0.

## Règles ajoutées en cours de lot (en plus de P1-P8 et 1-20)
- Tout NOUVEAU type ou sous-programme PUBLIC non prévu par plan/ADR → question humaine AVANT le commit, même avec
  consensus. Précondition de CAPACITÉ ≠ A-P-Repr sauf borne publique préexistante reportée.
- Code inatteignable : soit un contrat le rend impossible (Pre/sous-type prouvé, branche/clamp supprimé), soit
  question humaine ; jamais de clamp.
- prove-unit local abandonné (preuve à froid) ; diagnostic = VPS prove + prove-diff-cli DETACH=1 après chaque
  sous-lot SPARK. Packets : `gmake test` COMPLET (crates séparées env_read_failure, validation_truncation…), 3
  sondes `bash libs/cli/tests/scripts/check_*.sh` (outil Bash natif si lean-ctx refuse), regen_pot --check.
- CHANGELOG : section Unreleased seulement. tools/i18n_extract : ne pas toucher (backlog outillage).
- Littéraux de test non ASCII : octets par Character'Val (sous -gnatW8 un "é" n'est pas UTF-8).
- Les codeurs Paseo peuvent être fermés en cours de tâche : vérifier git status/log et relancer un codeur neuf
  depuis l'état du worktree.

## Backlog / rapport (à reprendre en S6)
- LLR dérivée llr_1_cmd.66 (Get_Error_Name) à signer par l'humain au merge.
- Baseline de preuve cli : 68 findings contre 111 → mise à jour en commit dédié à la clôture (décision humaine).
- Backlog outillage : variante morte R_Tr_Template_ST dans tools/i18n_extract.
- Track 3 : Pre de Process_Token liant Context.Current_Index et Tokens + Post de First_Index (gain de preuve).
- Préexistant : Format_With_Template ne termine pas si une valeur réintroduit sa clé (pas de Pre, à décider).
- 5 Message_Text_Of à source String_Type (Ann.Text ×2, Raw_Label, Ex.Description, Root.Get_Epilogue) : U5d/U5e.
- docs/improvement-backlog.md cite encore Tr_Template_ST (historique).
- Test voisin de Get_Error_Name citant llr_1_cmd.2 (alias) : trace erronée préexistante.
- `gmake format` reformatait des fichiers hors périmètre : corrigé par d9915bfd ; revérifier en S6 (pre-review).

## Prochaine action : S4 (bascule Short_Name en UN commit)
- Spec : plan.md ligne S4 + notes § Périmètre + migration-plan l. 170-184 ; A-U5c-1 (table générée par extension de
  tools/ucd : src + regenerate.sh seulement ; rejouer regenerate.sh, tables de casse de libs/common identiques) ;
  O-U5c-1 (paquet Aclida.CLI.Short_Names DANS le commit unique) ; O-U5c-2 (amender aussi llr_1_cmd.yaml:297-304) ;
  `-?` long-only ; tests lexer `-@`/`-=` négatifs ; llr_8_parse.22 amendée ; guide (-W POSIX, -o=file vs getopt).
  Le défaut d'Assign_Locations est déjà corrigé (f4eb0b26) : tester `-é=x` dans S4.
  Make_Short_Option : sa branche U+FFFD (O-U5c-6) disparaît avec le nouveau type.
- Liste réservée des sites (à revérifier par sous-programme sur HEAD : les numéros de lignes ont bougé) :
  § « Liste réservée par sous-programme » plus haut ; ≈ 110 fichiers.
- Méthode : relais de codeurs sur une branche de travail, squash final en un commit signé ; questions humaines AVANT
  commit pour tout public nouveau non couvert par A-U5a-1/5/6/7 (paquet Short_Names décidé) ; puis S5a (lien
  Value_Slices ↔ AST, Assign_Locations prouvable), S5b (LLR troncature Validate_All), S5c (completion tests
  Test_Home_Raw_Octets 4148/4158), S6 clôture (créneau VPS à demander au parent ; ligne complète : rebase main,
  prove + prove-diff-cli, check-coverage, check-client, sondes, test-cli, e2e, pre-review BASE=main, dco,
  ci-local-fast ; RC vérifiés sur SHA final ; report.md).

# Orchestrateur n°2 (prise de poste 2026-12-25, HEAD 07118c2a vérifié, aucun agent en vol)

## Position orchestrateur sur la méthode S4 (écrite AVANT l'avis Astra)
- Branche de travail `wip/u5c-short-names` créée à 07118c2a dans le même worktree (un seul rédacteur à la fois) ;
  un codeur NEUF par étape, un commit WIP par étape verte ; intégrateur final : `git merge --squash` (ou reset --soft)
  sur `feat/utf8-u5c-parsing-errors` → UN commit signé `refactor(cli): type option short names as Unicode code points`.
- W1 (Sonnet, preuve) : extension tools/ucd/src + regenerate.sh (A-U5c-1) générant la table d'intervalles Lu Ll Lt
  Lm Lo Nd UCD 18.0.0 ; paquet `Aclida.CLI.Short_Names` (SPARK_Mode On spec+corps, Optional_Short_Name/No_Short,
  Short_Name à prédicat, fonction de domaine prouvable sans locale) + tests unitaires ; rejouer regenerate.sh, tables de
  casse libs/common identiques ; non utilisé. Push wip → VPS prove + prove-diff-cli (diagnostic précoce du prédicat).
- W2 (Haiku) : cœur — Arguments/Command.Options (stockage, Make_Short_Option sans branche U+FFFD), Tokens/Lexer (2
  chemins, groupes, valeur attachée)/Parser, Context, root_command built-ins `-h`/`-V`, `-?` long-only,
  types-constrained-* ; gate = build lib (les tests peuvent casser jusqu'à W4, admis sur WIP).
- W3 (Haiku) : sites RÉSERVÉS seulement — help-builder, completion-engine, command-serialization (.ads/.adb) ; build.
- W4a (Haiku) : tests cli (~50, dont completion réservés) + tests docgen ; négatifs `-@`/`-=`, `-é=x`, nom court
  non ASCII (lettre, chiffre Nd non ASCII), rejet ponctuation/symbole ; gate = gmake test complet.
- W4b (Haiku) : exemples (~22) compilés + e2e.
- W5 (Haiku) : llr_8_parse.22 et llr_1_cmd.yaml:297-304 amendées (meta.decision), traces --@covers, guide (-W POSIX,
  -o=file vs getopt, tutorial 01), CHANGELOG Unreleased ; validate-reqs, trace-check.
- Intégrateur (Haiku) : squash, gmake format, awk 120, gmake test, e2e, check-client, 3 sondes, regen_pot --check ;
  puis revue Terra neuve du commit unique ; puis VPS prove + prove-diff-cli NEW 0 sur la branche poussée.
- Risque : W2 casse la compilation des tests jusqu'à W4a → WIP intermédiaires non verts côté tests (accepté, jamais
  mergés). Tout nouveau public hors Short_Names → question humaine avant le commit final.
- 2026-12-25 parent (précision) : les sites Short_Name listés par sous-programme (help-builder, completion-engine,
  command-serialization, tests completion) sont réservés À U5c : S4 les modifie. Le reste de ces fichiers est à U5d :
  ne pas y toucher. Le message 7118ceca n'avait aucun contenu à renvoyer.

## Avis Astra aacea241 (méthode S4, lu APRÈS ma position) — archivé ; CONCORDANT sur le fond
Branche wip + un rédacteur + squash par intégrateur (checkpoint WIP = reprise, commit S4 = acceptation) ; relais
A (Sonnet : Short_Names, prédicat, table, générateur ; gate : régénération double identique, tables de casse
inchangées, appartenance vérifiée exhaustivement contre UCD 18.0.0 Lu Ll Lt Lm Lo Nd plages First/Last comprises,
No_Short à part) → B (stockage, signatures, constructeurs, types contraints ; inventaire avant/après ; public nouveau
= question) → C (lexer/parser 2 chemins, groupes, valeur attachée, multioctets, `-o=file`, Assign_Locations) → D
(built-ins, help, completion, IR, docgen ; scénario transversal d'un nom multioctet ; `-h`/`-V` libres/occupés, pas
d'alias `-?`) → E (tests, exemples, LLR, guide ; gate complet). Squash : parent unique 07118c2a, rev-list = 1, arbre
identique au dernier WIP, DCO. Preuve : candidat squashé seulement. Revue : par checkpoint (surtout A, C) + revue
finale fraîche B..candidat ; inventaire `rg -ni 'short_name|no_short|short_spelling|version_short'`, hunks des fichiers
U5d confrontés aux sous-programmes réservés, pas de `.gpr`/`alire.toml`, sites Tr et S5c exclus.
Écarts : (a) découpage plus fin (B et C séparés, D regroupe help/completion/IR/built-ins), adopté (planification) ;
(b) revues par checkpoint A et C, adoptées ; (c) preuve : Astra seulement sur le candidat squashé ; je garde en plus un
diagnostic VPS sur wip après A (le prédicat est le seul risque de preuve neuf ; coût = un run) : planification.
- O-U5c-17 (consensus) : méthode S4 = relais A→E sur `wip/u5c-short-names` (base B=07118c2a), squash signé unique
  vérifié (parent B, 1 commit, arbre = dernier WIP), revue Terra aux checkpoints A et C + revue finale, preuve VPS
  du candidat (+ diagnostic après A).

## Agents en vol (orchestrateur n°2)
- S4-A : codeur Sonnet 9a0a7186-f163-43db-9d3a-9024d68ab2ce (Short_Names + table UCD + générateur + tests ; WIP
  sur wip/u5c-short-names ; diagnostic VPS prove + prove-diff-cli). Lancé 2026-12-25. Puis revue Terra du checkpoint A.
- 2026-12-25 S4-A livré (Sonnet 9a0a7186, archivé) : WIP 6e489799 sur wip/u5c-short-names (vérifié : 1 commit sur
  07118c2a, signé, 8 fichiers). gmake build/test RC 0 ; régénération ×2 identique ; libs/common inchangé ; script
  exhaustif 158 942 cp, 0 écart, 746 intervalles ; pas de .gpr/alire.toml. Public : Is_Valid_Short_Name (nom choisi
  par le codeur), No_Short, Optional_Short_Name, Short_Name ; table en private package UCD_Table. Dichotomie
  remplacée par balayage linéaire (4 findings Is_Sorted au run 1). Spec : Is_Valid_Short_Name SANS Post (à surveiller).
- BLOCAGE : disque VPS plein ; run 83130439002948d5baafef5f9cc6b134 mort (prove DEVICE_ERROR, affiché running).
  Parent prévenu (libération disque demandée). Relancer prove + prove-diff-cli sur wip après son feu vert.
- Revue Terra r1 du checkpoint A : 71d5a13a-b5af-45a1-b7ee-b3e5d3c83dfd (en vol).
- notes.md/plan.md : modifs non commitées, portées sur la branche wip ; à commiter sur feat après le squash.
- Revue Terra r1 checkpoint A (71d5a13a, archivé) : SHIPS ; P2 = ajouter tests négatifs U+4DFF et U+A48D (bornes de
  l'intervalle fusionné U+4E00..U+A48C) → confié au relais B. Refus S4-A : 0.

## Position orchestrateur : contrat de Is_Valid_Short_Name pour les appelants SPARK (écrite AVANT l'avis Astra)
- Fait : la spec publique déclare `Is_Valid_Short_Name` sans Post ; corps = balayage de la table privée. Les relais
  D (built-ins `-h`/`-V`, constantes de sous-type Short_Name) et C (conversion d'un code point d'argv) en SPARK ne
  pourront pas prouver le prédicat d'une constante littérale.
- Position : ajouter à la spec une Post PARTIELLE prouvable par le corps, fixant le cas ASCII :
  `(if C in 'a'..'z' | 'A'..'Z' | '0'..'9' then Result) and (if C <= 16#7F# hors alnum then not Result)` ; aucun
  nouveau sous-programme public ; le non-ASCII reste opaque (les appelants testent par `if Is_Valid_Short_Name (C)`
  avant conversion). Classement : renforcement de contrat d'une API décidée et non mergée → consensus, sans question.
- En vol (2026-12-25) : Astra aaae1e45-be1c-4e75-8b2e-01654829e074 (avis aveugle contrat Is_Valid_Short_Name) ;
  codeur Haiku S4-B c4c14ea0-2edc-4b22-8d15-68d7a9473cac (stockage/signatures Arguments, Command.Options,
  constructeurs, types-constrained, context ; + P2 tests U+4DFF/U+A48D ; ne touche pas short_names.ads).

## Avis Astra aaae1e45 (contrat Is_Valid_Short_Name, lu APRÈS ma position) — archivé ; CONCORDANT
Littéraux `'h'`/`'V'` et défauts IR improuvables sans valeur connue (Global => null ne fixe rien) ; conversion
d'argv OK sous garde `if Is_Valid_Short_Name (C)` ; `S /= No_Short` déductible seulement si la fonction rejette 0.
Recommandation : Post ASCII `(if Wide_Wide_Character'Pos (C) <= 127 then Result = (C in '0'..'9' | 'A'..'Z' |
'a'..'z'))` ; corps : même test en branche ASCII, `Contains` en else (preuve locale, pas d'instanciation sur 746
intervalles). Aucun public nouveau. Un littéral non ASCII demande une garde.
- O-U5c-18 (consensus) : Post ASCII ci-dessus (forme Astra, équivalence sur 0..127, couvre No_Short) + corps à branche
  ASCII ; appliquée au relais C (premier relais après B), testée, listée au rapport (renforcement de contrat d'une
  API décidée, non mergée ; aucun appelant existant).
- 2026-12-25 parent : VPS libéré (82 %, 15 Go). Branche-repère wip/u5c-s4a = 6e489799 (A seul, car B commite déjà
  sur wip/u5c-short-names : 54653f55). Runner Haiku 6f747686-f4af-4223-bd1a-57a85e7f5e9b : prove + prove-diff-cli
  DETACH=1 sur wip/u5c-s4a. Disque > 85 % → prévenir le parent tôt.
- S4-B livré (Haiku c4c14ea0, archivé) : WIP 54653f55 (vérifié, signé, 23 fichiers : arguments, command-options,
  context, types-constrained ×8, test P2). gmake build RC 2, erreurs seulement command-options.adb:645 (attend
  Parser.Def_Option Short en Optional_Short_Name, relais C) et command-serialization.adb:618/693/1391 (relais D).
  Tests non construits (admis WIP). Choix du codeur à relire : (1) clés de recherche Matches_Short/Find_By_Short/
  Has_Short_Alias en Wide_Wide_Character brut ; (2) Get_Display_Name via Ada.Strings.UTF_Encoding.Wide_Wide_Strings
  (stdlib, SPARK ?) ; (3) Matches_Any via Character'Pos sur nom de longueur 1.
## Position orchestrateur sur ces choix (écrite AVANT la revue Terra du checkpoint C)
- (1) Clé de recherche brute Wide_Wide_Character : correct (fonction totale, un code point non valide → « non trouvé »
  sans violation de prédicat) ; garder. (2) Encodage : utiliser l'encodeur code point → UTF-8 du projet s'il existe
  (SPARK, prouvé), sinon stdlib seulement hors SPARK → à vérifier au relais C. (3) Matches_Any : acceptable si le
  nom long d'un caractère est garanti ASCII par contrat ; sinon décoder le code point.
- En vol : runner 6f747686 (VPS S4-A) ; codeur Sonnet S4-C da2d73c5-ad19-49e4-aca1-4f193ed894bb (lexer/parser,
  command-options.adb:645, O-U5c-18 appliquée, tests lexer). Puis revue Terra checkpoint C (diff 6e489799..C : B+C).
- S4-C livré (Sonnet da2d73c5, archivé) : WIP 79571714. Build : erreurs seulement root_command, help-builder,
  completion-engine, command-serialization (D) ; 9 fichiers de tests à E. O-U5c-18 appliquée. Lexer : décodage
  Case_Mapping.Decode + Sequence_Width_At ; Is_Valid_Short_Option_Char et Is_Known_Option supprimés ; fantôme récursif
  Valid_From ajouté (O(n²) sous -gnata) ; No_Short_Option gardée (= No_Short) ; Get_Display_Name via Simple_Case.UTF_8_Of ;
  tests -+ -# -! aussi inversés. QUESTION du codeur : UTF_8_Of a Pre CP <= 16#10FFFF#, non garantie par
  Is_Valid_Short_Name.
## Position orchestrateur (écrite AVANT la revue Terra du checkpoint C)
- Post de Is_Valid_Short_Name : ajouter le conjoint `(if Is_Valid_Short_Name'Result then Wide_Wide_Character'Pos (C)
  <= 16#10FFFF#)` (prouvable : Code_Point de la table borné) ; même classe que O-U5c-18 → consensus.
- Valid_From récursif : risque connu (mémoire : Post fantôme récursive = boucle d'appariement, coût d'exécution sous
  -gnata) ; préférer un invariant de boucle linéaire (« chaque nom déjà lu est valide ») sans fantôme récursif.
- No_Short_Option doublon de No_Short : à supprimer (pas de doublon public) au relais D/E en touchant ses usagers.
- 2026-12-25 parent : (1) No_Short_Option est dans la partie VISIBLE de la spec publique Aclida.CLI.Parsing.Parser
  (parser.ads:228, utilisée :270) → la supprimer = retrait public non prévu → question humaine avant le commit final
  (sinon la garder, retypée). Par défaut : GARDÉE ; ma position « supprimer » devient une question si Terra concorde.
  (2) tests -+ -# -! négatifs = conséquence du domaine A-U5a-6 : à lister au rapport parmi les changements visibles ;
  le guide (relais E) doit décrire le domaine alnum Unicode.
- Revue Terra r1 checkpoint B+C (4a5b44d8, archivé) : DO NOT SHIP. P1 Post Is_Valid_Short_Name sans borne 10FFFF
  (UTF_8_Of Pre) ; P2 Valid_From récursif Θ(n²) sous -gnata → invariant local/lemme ; P3 tests groupe Unicode
  déclaration-aware (-aéb avec defs) et -éval, Source_Loc. Refus S4-C : 1.
  Q1 concordant → O-U5c-19 : Post += `(if Result then Wide_Wide_Character'Pos (C) <= 16#10FFFF#)`, pas de Pre.
  Q2 concordant → O-U5c-20 : clés de recherche Wide_Wide_Character brut gardées.
  Q3 Terra : garder No_Short_Option ; moi : supprimer → je me rallie (statu quo, aucun retrait public ; parent :
  suppression = question humaine) → O-U5c-21 (ralliement, écart noté au rapport).
- Fix S4-C r1 → codeur Sonnet neuf.
- En vol : runner 6f747686 (VPS S4-A) ; codeur Sonnet fix S4-C r1 f5b5ed79-e598-46d9-8e9b-b7b23ec7e144. Puis revue Terra r2 (diff 79571714..fix).
- Fix S4-C r1 livré (f5b5ed79, archivé) : WIP 5501b74b (P1/P2/P3 CONFIRMED ; Valid_From supprimé, All_Short_Names = expression function quantifiée + Lemma_Next_Start). Revue Terra r2 lancée.
- Revue Terra r2 checkpoint C (cbed2909, archivé) : SHIPS, aucun finding. S4-C clos (refus 1). En vol : runner 6f747686 (VPS S4-A) ; codeur Haiku S4-D 405b288b-2b15-4ea1-b818-a3236f23edc6 (built-ins, help, completion, IR ; sites réservés seulement ; gmake build RC 0).
- Runner 6f747686 (archivé) : run 9732fb08edf2465a9063e3a2afb386be state=ok, prove RC 0 (2441 s), prove-diff-cli RC 0, SHA 6e489799, cli 68/111, NEW 0. VPS 86 % → parent prévenu. Branche-repère wip/u5c-s4a à supprimer après le squash.
- 2026-12-25 parent : VPS à 65 % (28 Go) ; worktree+gate wip-u5c-s4a supprimés côté VPS ; branche locale wip/u5c-s4a supprimée. Règle : pas de branche-repère avec worktree VPS sans besoin ; la signaler au parent pour nettoyage après usage.
- S4-D livré (Haiku 405b288b, archivé) : WIP 8395d356 (vérifié, signé, 6 fichiers), gmake build RC 0. -h/-V libres →
  court+long ; occupés → long seul ; -? supprimé partout. Public changé : Builtin_Help/Version_Short_Name,
  Should_Early_Exit (types → Optional_Short_Name, prévu), Create_Help_Flag_Fallback SUPPRIMÉE (root_command.ads) →
  Q-U5c-14 au parent (reco A supprimer). Hunks hors liste dans root_command (compilation) : Sync_Option_To_Command,
  Display_Name, NUL, Emit_Unknown_Option (+ Is_Prefix privé). Limite : completion-engine marche les grappes par octet
  (`-aé` non complété) → site RÉSERVÉ U5c (Classify_Option_Word) → correctif D-fix. 4 copies de conversion UTF-8
  (Short_Text, Is_Prefix, inline) : à juger en revue finale. Tests à migrer (E) : captured_run, command_serialization
  _aclida2, declaration_checks, help_layout, inherited_help, integration, level_classification, occurrence_policy,
  parse_diagnostics, run_reset ; 33 exemples non compilés.
- Q-U5c-14 envoyée au parent (2026-12-25). En vol : codeur Haiku D-fix 65f1388c-78dd-4fe1-a5d5-f0dfb7446182 (grappes Unicode en complétion).
- A-U5c-14 = (A) suppression ; CHANGELOG Unreleased (relais E) + rapport.
- D-fix livré (Haiku 65f1388c, archivé) : WIP 6bca564e, gmake build RC 0, seul Classify_Option_Word (grappe) + with Case_Mapping ; décodage via Message_Text(…, MAX_INPUT_LENGTH) (troncature ? revue finale). En vol : codeur Haiku S4-E1 947729e2-d00c-4032-a3b0-fc7244ee3e28 (tests, gmake test complet, sondes). Suivent E2 (exemples + e2e), E3 (LLR, guide domaine alnum, CHANGELOG A-U5c-14), intégrateur.
- E1 (947729e2) : DÉFAUT trouvé en test : completion-engine.adb:127 et :800 passent ' ' (prédicat Optional_Short_Name violé ; 24 ERROR) → autorisé à le corriger (No_Short, commit WIP séparé, recherche d'autres sites de même nature), puis tests nouveaux a/b/c + gate complet. Test lexer -v?h → -v1h accepté. Tests 3289 → 3299 (avant nouveaux).
- E1 livré (947729e2, archivé) : WIP 5bad974f (No_Short aux 2 appels long-name, Classify_Option_Word et Generate_Normalised) + 6a7bd89c (tests, 18 fichiers ; 3307 tests, 0 échec ; gmake test RC 0 ; 3 sondes RC 0). Nouveau fichier aclida_short_name_switch_tests (llr_1_cmd.15, llr_8_parse.22, llr_21_command_ir_json_dump.5) + 2 tests completion (llr_20_shell.28). IR échappe é en \u00e9 (llr_21 .5) : le packet disait UTF-8 brut, la LLR prévaut. Reformatage completion-engine en attente → E2. En vol : Haiku S4-E2 fe11da92-3ed3-4644-b004-42fed774ff1c (exemples, e2e, docgen).
- E2 livré (fe11da92, archivé) : 46100ca2 (format completion) + a3abac21 (12 exemples : with String_Types déplacés, aucun comportement changé ; 28 exemples compilés ; e2e 36 ok RC 0 ; gmake test RC 0). docgen : décodeur \uXXXX établi par lecture seule → test ajouté en E3. En vol : Haiku S4-E3 432fc1ab-904d-48f7-8ed9-bac8d13ef679 (llr_8_parse.22, llr_1_cmd.15, guide, CHANGELOG, test docgen é).
- E3 livré (432fc1ab, archivé) : 7d580803 (llr_8_parse.22 + llr_1_cmd.15 amendées avec meta.decision ; reference/api-command.md § Short option names ; CHANGELOG Unreleased ; test docgen \u00e9 → -é, --@covers none : llr_23_markdown_docs.33/.15 vérifiées par review seulement → backlog rapport ; -W admis comme nom ordinaire). validate-reqs/trace-check/gmake test RC 0 ; regen_pot --check RC 1 (#: seulement) → régénéré par l'intégrateur. En vol : intégrateur Haiku 094896d0-294c-4f48-8dfd-bc2270566085 (squash sur feat, pot, gate local complet). Ensuite : revue Terra finale 07118c2a..S4 + VPS prove/prove-diff-cli sur feat.
- Intégrateur (094896d0, archivé) : S4 = 55f3d73d sur feat (parent 07118c2a, 1 commit, 79 fichiers, 1 Signed-off-by, diff vs wip = pot #: + format docgen test) ; gate local RC 0 vérifié (/tmp/u5c-gate/rc.txt) : build, test 4189, e2e, check-client, 3 sondes, pot, validate-reqs, trace-check, 29 exemples. Suite : revue Terra finale + VPS prove/prove-diff-cli sur feat.
- Docs 2e7217f2. En vol : Terra finale r1 87ff6558-716b-451b-bba0-4517d594773f (diff 07118c2a..55f3d73d) ; runner VPS 6c4aac14-6711-4a3d-bf59-794933cdc5cb (prove + prove-diff-cli sur feat).
- Parent 2026-12-25 : /tmp/u5c-gate/rc.txt n'a NI gmake build NI gmake test (vérifié : aucun log test dans /tmp/u5c-gate). « 4189 tests » sans preuve → rejouer gmake build + gmake test au premier plan sous flock par un runner neuf (log + .rc datés) dès qu'un des 2 agents en vol finit (plafond 2). À citer au jalon de clôture S4.
- Terra finale r1 (87ff6558, archivé) : DO NOT SHIP, P1 Collect_Already_Used (completion-engine.adb:718) parcourt par octet → -é non répétable re-proposé. Refus S4 final : 1. Fix Haiku ce1bf7f2-bf24-4bc4-8178-3f5a69f40ece (fixup+autosquash, gate complet au premier plan avec rc.txt daté /tmp/u5c-s4-final). Runner VPS 6c4aac14 continue sur 2e7217f2 (diagnostic ; re-preuve après fix).
- Runner VPS 6c4aac14 (archivé) : run 57ce6da2c8ce4bab8a952cbd654843c2 sur 2e7217f2 state=failed : prove RC 0 (2514 s), prove-diff-cli RC 1 : cli 67/111, FIXED 45, 1 NEW = lexer.adb overflow « Next_Off + 1 » (32 bits). VPS 68 %. → correctif de preuve Sonnet après le fix Collect_Already_Used (un rédacteur).
- Fix final r1 (ce1bf7f2, archivé) : S4 = b2a3e64d (HEAD~2), HEAD d02ff543 ; Collect_Already_Used par code point + 2 tests (llr_20_shell.28) ; gate local au premier plan /tmp/u5c-s4-final/rc.txt : build, test (3309 cli), e2e, check-client, 3 sondes, pot, format RC 0 sur d02ff543 (vérifié). Suite : Sonnet preuve NEW lexer Next_Off + 1, puis Terra r2 des 2 correctifs + VPS.
- En vol : Sonnet preuve 046ce426-345f-4dc2-be1b-c4aafc196cf3 (NEW lexer Next_Off + 1, fixup S4, VPS prove) ; Terra finale r2 c81b1741-5443-4720-a914-2b96c94a1cca (diff 55f3d73d..b2a3e64d). docs e900ef8a. Test log : 8 suites, 0 échec, 3309 cli.
- Terra finale r2 (c81b1741, archivé) : SHIPS, aucun finding (Collect_Already_Used correct, tests discriminants, llr_20_shell.28 pertinent, diff dans le sous-programme réservé). Reste pour clore S4 : NEW = 0 au VPS (Sonnet 046ce426) + revue du correctif de preuve.
- Preuve (Sonnet 046ce426, archivé) : S4 = 55a00a2f, HEAD 5c02235a (vérifié : 4 commits, diff vs e900ef8a = lexer seul +9/-6, 1 Signed-off-by). Cause : Pos := Next_Off + 1 (Next_Off ≤ Arg_Len ≤ Natural'Last) ; fix : boucle sur Offset, invariant 1 ≤ Offset ≤ Arg_Len + Is_Boundary, pas Offset := Next_Off. VPS run a0f755b0bf5d435391de913cc403dfb3 state=ok, prove RC 0, prove-diff-cli RC 0 sur 5c02235a : cli 66/111, NEW 0, FIXED 45. gmake test du codeur sur arbre non commité (HEAD e900ef8a) → rejoué par runner 73f70d5d-7a7b-4683-afb1-ab730a59b122 sur 5c02235a (/tmp/u5c-s4-close). Terra r3 38f79900-3f70-4031-9b6e-661e183301b7 sur le fix lexer.
- Terra r3 (38f79900, archivé) : SHIPS, aucun finding (équivalence exacte Pos = Offset + 1, invariant via Lemma_Boundary_After_ASCII/Lemma_Next_Start, variant strict, tests -o=value/-ovalue/-o=/grappes/-p). Reste : RC du runner 73f70d5d sur 5c02235a.
- Runner 73f70d5d (archivé) sur 5c02235a : build RC 0, e2e RC 0, test RC 2 = gnat1 « Killed signal » sur root_command.adb (OOM probable ; machine 16 Go, 2 Go dispo ; gmake test lance gprbuild sans -j). Relance runner 8eb89d9d-b92b-450c-beb3-3a88c4699c0e avec ACLIDA_CI_BUILD_SWITCHES='-s -m -m2 -j2'.
- Runner 8eb89d9d (archivé) : test-r2 sans RC — job ctx_shell auto-détaché tué en silence (log figé après « Build finished », pas d'OOM tracé). Relance r3 254bfc30-fc20-42b0-8a3a-5d41fea52831 : Bash natif, setsid nohup + flock + -j2, attente au premier plan sur rc.txt. Leçon : gmake test (> 110 s) jamais par ctx_shell au premier plan ; setsid + boucle sur .rc.
- Parent : voie locale longue = gmake local-gate DETACH=1 + local-gate-wait. Fait vérifié : tools/gate_steps.txt n'a PAS d'étape « gmake test » complète (seulement test-cli = libs/cli/tests ; build-all-crates compile sans tester) ; local-gate exige un arbre suivi propre (.serena/project.yml modifié → à mettre de côté par cp avant). Si r3 (ctx_shell timeout 3600000) échoue : local-gate DETACH=1 test-cli + signaler au parent l'absence d'étape test complète. setsid falsifié (allowlist) : ne plus le proposer.
- Runner r3 (254bfc30, archivé) : gmake test COMPLET RC 0 sur 5c02235a (19:17, ctx_shell timeout 3600000, ~22 min) ; 8 suites,
  0 échec, 3309 cli (vérifié /tmp/u5c-s4-close/rc.txt + test-r3.log). build RC 0, e2e RC 0 sur 5c02235a.

## S4 CLOS (2026-12-25) — oracle-passed
- Commit unique 55a00a2f `refactor(cli): type option short names as Unicode code points` (parent 07118c2a, 1 Signed-off-by),
  + docs 2dc904fd, 71ae4d49, 5c02235a. Revues Terra : A SHIPS r1 ; B+C DO NOT SHIP r1 → SHIPS r2 ; finale DO NOT SHIP r1
  (Collect_Already_Used) → SHIPS r2 ; fix preuve lexer SHIPS r3. Refus S4 : C 1, finale 1.
- Preuve VPS run a0f755b0 sur 5c02235a : prove RC 0, prove-diff-cli RC 0, cli 66/111, NEW 0, FIXED 45.
- Local sur 5c02235a : build 0, gmake test complet 0 (3309 cli), e2e 0. Sur d02ff543 (avant le seul fix lexer) : check-client,
  3 sondes, pot, format RC 0 ; validate-reqs/trace-check/29 exemples RC 0 sur 55f3d73d. Tout rejoué en S6.
- Décisions : O-U5c-17 (méthode), O-U5c-18 (Post ASCII), O-U5c-19 (borne 10FFFF), O-U5c-20 (clés brutes), O-U5c-21 (No_Short_Option
  gardée, ralliement), A-U5c-14 (humain : Create_Help_Flag_Fallback supprimée). Changements visibles au rapport : -? supprimé,
  --help seul si -h pris, noms courts non alnum refusés (-@ -= -+ -# -! -?), -W admis, IR \uXXXX.
- Backlog : test docgen --@covers none (llr_23_markdown_docs.33/.15 vérifiées par review) ; 4 copies de conversion code point →
  texte (factorisation U5d ?) ; Message_Text(…, MAX_INPUT_LENGTH) dans completion (mot tronqué au-delà de la borne) ;
  remote/local gate sans étape « gmake test » complète (outillage, parent).
- Branche wip/u5c-short-names : conservée jusqu'au merge (à supprimer ensuite, locale seulement).
- Prochaine action : S5a (lien Value_Slices ↔ AST, retrait du pont A-U5b-6.1).
- En vol (S5) : Explore Haiku 3ef64923-3ccb-4d7d-9962-d2550eb48380 (faits pont Value_Slices ↔ AST, lecture seule) ; codeur Haiku S5c 449ef031-8257-4eee-9d52-eca8569511f3 (Test_Home_Raw_Octets, O-U5b-19).

## S5a — faits (Explore 3ef64923, archivé ; HEAD 296b53eb)
- Pont = `Lexed_Text` (root_command.adb:219-250) + frère octets `Native_Value` (175-210, seul SPARK_Mode On explicite de
  root_command.adb ; root_command.ads n'en déclare pas). Post des deux : `'Result'First = 1` seulement ; `Text` (valeur AST)
  n'est lu que pour `Length (Text) = 0`. L'égalité AST = tranche est un commentaire « TESTÉE » (Test_Text_Bridge_* ×5,
  argv_ingress_tests.adb:830-866, sans --@covers). Appelants : 5668, 5723, 5996, 6011 ; Native_Value : 5724, 5871.
- Value_Slices (542 l., privé, On, Assertion_Policy Ghost/Post Ignore) : Scalar_Slice prouvée (longueur/frontières).
  Origines Before/Through via Token_Origin (146-153) / Field_Origin (880-885) depuis Value_Loc, non contraintes.
- Lexer : Assign_Locations SPARK_Mode Off (lexer.adb:777) + 2 autres Off (839, 872) ; aucune Post token ↔ sous-chaîne de
  l'argument dans tokens.ads/ast.ads. Lexed_Argv (réécrit par raccourcis, To_UTF_8_Text) et Native_Argv non reliés.

## Position orchestrateur S5a (écrite AVANT l'avis Astra)
- La preuve complète « valeur AST = tranche » au point du pont exige : Assign_Locations et 2 voisins en SPARK, Post des
  tokens valeur reliant Get_Value à Part (Arg, Value_Loc), conservation par le parser/AST, relation Lexed_Argv ↔ argv
  réécrit, et des sites d'appel prouvés dans root_command.adb, qui n'est pas en SPARK (cible Track 3 / U5e). Hors de portée
  en U5c à coût raisonnable : le « lien prouvé » ne peut l'être que jusqu'à la sortie du lexer.
- Proposition : (1) supprimer le besoin d'égalité PAR CONSTRUCTION : le pont ne prend plus `Text` (valeur AST) ; la valeur
  liée est la tranche de Lexed_Argv à Value_Loc ; le cas « origine absente / texte vide » devient explicite par l'origine
  (pas par Length (Text) = 0) ; la Pre « testée » disparaît, les tests Test_Text_Bridge_* restent (régression, --@covers) ;
  (2) côté lexer, Post prouvée liant chaque token valeur à `Part (Arg, Value_Loc)` si Assign_Locations peut passer en
  SPARK sans coût excessif, sinon backlog Track 3 ; (3) Lexed_Argv ↔ Native_Argv après raccourci : reste testé, listé.
- Classification : (1) change un sous-programme interne (corps de root_command), pas d'API publique → consensus ; si (1)
  n'est pas faisable ou si la preuve lexer (2) est abandonnée, l'écart avec A-U5b-6.1 (« preuve complète en U5c ») est un
  FAIT DÉMENTI → question humaine.
- En vol : Astra cb6a3e26-7b89-4db8-85ef-7c3477e3d8c7 (avis aveugle S5a) ; codeur S5c 449ef031.
- S5c (Haiku 449ef031, archivé) : QUESTION, rien modifié. O-U5b-19 (u5b report.md:162, 420-421) ne prescrit aucune forme ;
  finding d'origine : `To_UTF_8 (From_Env.Path)` « conversion non totale » sur octets mal formés injectés.
## Position orchestrateur S5c (écrite AVANT l'avis Terra)
- Depuis U1 (ADR-0045), anystrings n'a plus que le backend standard : String_Type = Unbounded_String d'octets ; To_UTF_8
  copie les octets tels quels (leçon ada-lessons-learned « byte-exact emitter on every backend »), donc totale et exacte même
  sur octets mal formés. La non-totalité ne valait que pour les backends wide, supprimés. → S5c SANS OBJET (comme S5d),
  aucun changement, classé O-U5c-22 si Terra concorde ; sinon question.
## Avis Astra cb6a3e26 (S5a, lu APRÈS ma position) — archivé ; DIVERGENCE de portée
Astra : produire texte + provenance ensemble dans le lexer (Scalar_Slice à l'émission), conserver la provenance par le
parser/AST (attention Tokens_Equal ignore Loc) et les champs délimités, puis basculer les appelants et retirer Lexed_Text ;
chemin natif (Native_Value, raccourcis synthétiques, U+FFFD) = obligation distincte, commit séparé. Piège : `--clé=`
(diagnostic sur `=`, contenu vide après `=`). Hors SPARK : Assign_Locations, Tokenize_Args_Leveled, Visible_Defs.
Estimation 1 à 2 semaines. Si U5c se limite au texte de l'AST : remonter à l'humain que l'égalité reste ouverte.
Comparaison : concordance sur « preuve complète non triviale » et « limitation = question humaine » ; divergence : moi
« hors de portée en U5c », Astra « faisable en 1-2 semaines ». → Q-U5c-15 à l'humain (portée/calendrier, U5d attend).
- Q-U5c-15 envoyée au parent (reco C : S5a en lot dédié ; S5a ne démarre pas, merge attend). En vol : Terra S5c b7b81612 (classification + type cible, précision parent) ; Haiku S5b b2b21c9d-c278-4c9d-a863-069fbef8396c (LLR dérivée troncature Validate_All).
- A-U5c-15 = (C) : S5a reporté (lot dédié). plan.md corrigé (mon sed S4 avait aussi marqué S5a/S5c in-progress via leur colonne de dépendance « S4 »).
- Terra b7b81612 (S5c, archivé) : verdict (a), CONCORDANT. From_Env.Path : String_Type = Unbounded_String (backend standard,
  sans prédicat) ; To_UTF_8 rend un String Ada (`return To_String (Source)`, anystring standard_string_operations.adb:139-148) ;
  au site (aclida_completion_tests.adb:4145-4149, 4157-4159) le résultat n'est qu'opérande d'une égalité String = String
  dans Assert, aucun UTF_8_String (prédicat aclida-utf_8.ads:112-113) n'est cible ; -gnata sans effet ; ADR-0045:425-430.
- O-U5c-22 (consensus) : S5c SANS OBJET (aucun changement) ; finding O-U5b-19 clos (préexistant, caduc depuis U1).
- S5b livré (Haiku b2b21c9d, archivé) : 5ec18407 ; LLR DÉRIVÉE llr_9_val.39 (origin: synthesized + meta.decision, forme du
  corpus ; parent hlr_3_cli_validation.4 ; à SIGNER par l'humain au merge) ; 2 tests annotés + 1 test nouveau
  (Test_Every_Validator_Runs_After_The_Cut) ; validate-reqs, trace-check, crate validation_truncation RC 0.
  Backlog : validation.ads:99 et :212 citent llr_9_val.7 (motifs) au lieu de llr_9_val.39 (hors périmètre U5c).
- En vol : Terra S5b 7f950ae4-02f4-492f-aa28-52ac546ad9eb. Parent : demande créneau VPS S6 + SHA de main (local main = merge-base = c60a125f).
- Parent : main = origin/main = c60a125f (rien à rebaser) ; créneau VPS ACCORDÉ (closing DETACH=1, puis check-client, 3 sondes, ci-local-fast ; gmake test local sur SHA final) ; VPS 72 % (> 85 % → prévenir avant relance) ; vérifier aucun gnatprove/gprbuild résiduel au VPS avant ; baseline 66/111 = question humaine avec diff exact, avec le rapport. Lancement après le verdict Terra S5b.
- Terra S5b r1 (7f950ae4, archivé) : DO NOT SHIP ; P1 implemented_by sans Aclida.CLI.Validation.Validate_All (README:132) ; P2 ordre « in chain order » non discriminé (3 validateurs identiques). Refus S5b : 1. Fix Haiku d50736cb-e4a0-4162-8a5f-734a44eaabd6 (fixup+autosquash sur 296b53eb).
- S5b fix r1 (d50736cb, archivé) : S5b = e64e969d (P1 implemented_by + Validate_All ; P2 Trace = [1, 2, 3]) ; validate-reqs/trace-check/crate RC 0. S6 lancé : docs commit, puis closing VPS + Terra r2 S5b en parallèle.
- S6 (2026-12-25) : docs aad8904e. En vol : runner closing VPS 2d89ecd3-3cee-4b4d-9be4-c1775408ceb3 (preset closing sur aad8904e) ; Terra S5b r2 a2b348c9-3340-4840-a6eb-d718f543052f. Ensuite : check-client, 3 sondes, ci-local-fast, gmake test local, Terra fraîche main..HEAD, report.md.
- Terra S5b r2 (a2b348c9, archivé) : SHIPS, aucun finding. S5b clos (refus 1). Lancement de la revue Terra fraîche du diff complet c60a125f..aad8904e.
- En vol : runner closing 2d89ecd3 ; Terra fraîche diff complet 920654be-1209-466c-b50d-cf9f76898bd1 (c60a125f..aad8904e, 207 fichiers).
- Terra fraîche diff complet (920654be, archivé) : DO NOT SHIP. P1 : spec publique Lexer garde `with String_Types`,
  `Is_Option_Char (Character_Type)` (aucun appelant, doc « Latin-1 … vss » caduque ADR-0045) et `Is_Whitespace
  (Character_Type)` (appelé seulement dans lexer.adb:215, 304, 356 ; aucun test) = double représentation résiduelle.
  P2 : command-options.ads:273 commentaire « one-octet elements » faux (Short_Name = code point). Refus revue de lot : 1.
- Position (concordante avec Terra) : retirer Is_Option_Char ; Is_Whitespace → privé (corps ou partie privée) sur Character ;
  retirer le with String_Types de la spec. Retrait public non décidé → Q-U5c-16 humaine. P2 corrigé dans le même correctif.
  Le gate closing en cours sur aad8904e continue (diagnostic) ; un nouveau closing sera nécessaire sur le SHA corrigé.
- Q-U5c-16 envoyée au parent (reco A). En vol : runner closing 2d89ecd3 (diagnostic sur aad8904e) ; Haiku 15070e8a-af84-4b97-abda-4e1e9c44ac62 prépare (A) sur wip/u5c-lexer-residue.
- A-U5c-16 = (A). Après le codeur 15070e8a : fast-forward de feat sur wip/u5c-lexer-residue, Terra du correctif, nouveau closing.
- Codeur 15070e8a (archivé) : correctif A-U5c-16 écrit non commité sur feat (pas de wip) ; gmake build RC 0 ; tests cli impossibles : gnat1 OOM ×3 (-j2/-j1), /dev/shm 7,5 Go de p0-5c-* (autres sessions) → parent prévenu. Commit confié à Haiku 827da653-abc3-4cf3-9683-a8523499783d (format, build, commit). Vérification : Terra + nouveau closing VPS (après fin du closing diagnostic, même slug).
- Parent : /dev/shm libéré (382 Mo), RAM dispo 8 Go ; gmake test local de nouveau possible (-j2, flock, ctx_shell timeout_ms 3600000). Plan A-U5c-16 validé.
- Fix A-U5c-16 commité : 994de1f2 (Haiku 827da653, archivé ; build RC 0). gmake format reformate le test validation_truncation de S5b (non formaté → pre-review FORMAT) → commit style par Haiku ad0aaa09-5921-49be-92c4-95ec5976141f. Ensuite Terra du correctif (994de1f2 + style).
- Style c077ba2e (Haiku ad0aaa09, archivé ; diff -w vide, build RC 0). Terra correctif ccd00e64-3b8b-4ff0-a72d-bf7ce5917970 (aad8904e..c077ba2e). Runner closing diagnostic 2d89ecd3 toujours en vol.
- Terra correctif (ccd00e64, archivé) : SHIPS, aucun finding. Revue de lot : 1 refus (résidu lexer) → corrigé A-U5c-16 → SHIPS. Candidat final = commit docs ci-dessous ; local gmake test + closing VPS dessus.
- Candidat final 5391420a. En vol : runner closing diagnostic 2d89ecd3 (aad8904e) ; runner local 2c32a186-3c65-4331-bec1-8be64e961f25 (build, gmake test, e2e, check-client, 3 sondes, pot, ci-local-fast sur 5391420a ; /tmp/u5c-s6-local/rc.txt). Closing VPS sur 5391420a après le diagnostic.
- Parent : ci-local-fast retiré du runner local (steer 2c32a186) → au VPS DETACH=1 après le closing sur 5391420a.
- Runner local 2c32a186 (archivé) : sur 5391420a build, gmake test COMPLET (8 suites, 0 échec, 3309 cli), e2e, check-client, 3 sondes, pot : RC 0 (vérifié /tmp/u5c-s6-local/rc.txt). ci-local-fast retiré (VPS). Attente : runner closing diagnostic 2d89ecd3.
- Closing DIAGNOSTIC (runner 2d89ecd3, archivé) run a142bdd3ed9b4c21abd2b4e9844dfa98 sur aad8904e : state=failed.
  RC 0 : build ×4, build-all-crates, test-cli, e2e, prove (2522 s), prove-diff ×7 (cli 66/111 NEW 0 FIXED 45 ; common 8/8 ;
  style 8/8 ; autres 0), flow, reqs, pot, dco. RC 2 : coverage (ratchet : boundary_cuts.ads 0→1, command.ads 3→4,
  diagnostic_token_cuts.adb 0→1, errors.adb 29→31, parsing-parser.adb 85→86) ; pre-review FORMAT (test validation_truncation,
  déjà corrigé par c077ba2e). MASKING PASS avec 4 NEEDS-EVIDENCE préexistants (i18n.ads:325/357/426, lexer.adb:777) → rapport.
  VPS 75 %. → tâche coverage (tests sur les 6 violations nouvelles ; inatteignable = STOP/question).
- En vol : Sonnet coverage 241a3b9a-82a0-4a5b-9963-64e28117da25 (6 violations nouvelles, tests, VPS coverage). Ensuite closing complet + ci-local-fast au VPS sur le SHA final.
- Coverage (Sonnet 241a3b9a, archivé) : 41ab2091 + 376b45dc (tests : accesseurs d'erreur, débordement Max_Nodes de
  Process_Token llr_8_parse.50, Same_Option de command.ads ; 3312 tests 0 échec local). VPS e148c95d…9e0 : coverage encore
  RC≠0 sur 2 violations classées INATTEIGNABLES : (1) boundary_cuts.ads:28 `Is_Boundary` (expression function des
  Pre/Post de Cut et des lemmes ; sortie FALSE seulement si Pre violée) ; (2) diagnostic_token_cuts.adb:190 `Decimal_Image`
  `First < 10 and then …` (appelants : constantes ≥ 10 Max_Tokens/Max_Nodes/MAX_UNKNOWN_PARAMETERS ; paquet privé).
  Deux tests citent `--@covers none` (accesseurs d'erreur, Same_Option) → à juger.
## Position orchestrateur (écrite AVANT l'avis Astra) sur les 2 inatteignables (unités PRIVÉES → consensus, règle 16)
- (1) Is_Boundary : si elle n'est utilisée que dans des contrats et du code fantôme, la déclarer `Ghost` (c'est sa nature) ;
  sinon (usage exécutable) la question devient humaine. Pas d'exemption (unité SPARK On).
- (2) Decimal_Image : `Pre => Value >= 10` (tous les appelants réels sont des constantes ≥ 10, paquet privé) et retrait du
  conjoint `First < 10 and then` devenu prouvablement vrai (SPARK way : contrat au lieu de garde) ; preuve à refaire au VPS.
- En vol : Astra 255266b5-7489-48b0-b0ee-569c9c83c3a6 (avis aveugle sur les 2 inatteignables de couverture).
## Avis Astra 255266b5 (lu APRÈS ma position) — archivé
(1) Is_Boundary : tous les usages sont contrats/invariants/assertions/fantôme (boundary_cuts, lexer, diagnostic_token_cuts,
i18n) ; FALSE légal (offset de continuation) ; → `Ghost` simple ; précédent mesuré workflow/track2-p7e/study.md:47 (4
obligations → 0). CONCORDANT → O-U5c-23.
(2) Decimal_Image : ATTEIGNABLE — Capacity_Text passe Max_Tokens / Max_Nodes, configurables par Alire 1..10000
(libs/cli/alire.toml:14) ; ma prémisse « constantes ≥ 10 » est FAUSSE, ma Pre Value >= 10 casserait une config légale.
→ test AUnit (unité enfant de Aclida.CLI) sur Capacity_Text ("tokens", 1). Je me rallie → O-U5c-24 (ralliement, écart
noté au rapport). Pas d'API publique, pas d'exemption.
- En vol : Haiku 877e25e0-301b-45ff-98a3-dc0b29bccc0a (Ghost Is_Boundary + test Capacity_Text("tokens",1) + VPS coverage). Puis Terra des commits coverage, closing complet + ci-local-fast, gmake test local, report.
- 877e25e0 : Ghost sur Is_Boundary REFUSÉ par le compilateur (« incompatible ghost policies » : Ghost Ignore vs Pre/Post
  Check de Cut/Prefix/Part/Kept_Octets) → O-U5c-23 RÉVISÉ : test direct via seam (TRUE offsets 0 et 2, FALSE offset 1 sur
  C3 A9 ; FALSE légal selon Astra 255266b5) ; source inchangée. Test O-U5c-24 fait (Test_Capacity_Text_Single_Digit_Limit,
  llr_8_parse.50, 3313 tests verts). Puis commit + VPS coverage.
- Parent (2026-12-26) : (1) inatteignable → voie SPARK d'abord (Pre, sous-type, not null, Post prouvée), question humaine
  seulement si impossible ou API publique non décidée, exemption Xcov en dernier recours (frontière Off). Ici aucun
  inatteignable restant : les 2 « U » se sont révélées atteignables/testables. (2) DÉVIATION au rapport : check-coverage
  exigé après S4 et avant S6 (plan.md l. 25, P4) n'a pas tourné → régression découverte au closing (même leçon qu'U5b).
- Coverage fix 2 (Haiku 877e25e0, archivé) : 17e30982 (seams Boundary_Cuts_Test_Seam + Diagnostic_Token_Cuts ; tests
  Is_Boundary TRUE/TRUE/FALSE sur C3 A9 --@covers llr_8_parse.67 (llr_8_parse.68 vérifiée par preuve seule, refusée par
  trace-check) ; Capacity_Text ("tokens", 1) llr_8_parse.50) ; 3316 tests 0 échec ; trace-check 0. VPS run
  f747c3aacdaf4b14ad2776d4b5fa987e : coverage RC 0 (2112 s) sur 17e30982.
- Suite S6 : commit docs → closing complet + ci-local-fast au VPS ; Terra des commits de test 5391420a..17e30982 en parallèle ;
  gmake test local sur le SHA final ; report.md.
- Terra tests de couverture (c0c3dfcd, archivé) : DO NOT SHIP. P1 tests Is_Boundary citent llr_8_parse.67 (hors sujet) →
  `--@covers none` justifié ; P2 test Max_Nodes n'exerce pas Tok.Argument en mode normal → Check ajouté. 2 `none`
  (accesseurs, Same_Option) jugés justifiés. Fix Haiku 1da1b20b-5ae9-4116-8dc2-d3fe5269f780 (tests seuls).
- Plan de gate final (planification) : closing complet en cours sur d2461449 (runner e6f716ca, ci-local-fast retiré) ; le
  fix ne touche que des tests → sur le SHA final F : vérifier `git diff --stat d2461449 F -- libs/*/src` vide, puis rejouer
  au VPS les étapes dépendant des tests : test-cli, coverage, reqs, pre-review, dco, ci-local-fast ; + gmake test local.
  prove/prove-diff/flow/builds/e2e de d2461449 valent pour F (sources identiques) — à expliciter au rapport.
- Parent : plan accepté + `build-all-crates` et `pot` ajoutés. Étapes rejouées sur le SHA final F : build-all-crates, test-cli,
  coverage, reqs, pot, pre-review:BASE=main, dco, ci-local-fast + gmake test local complet. Rapport : deux SHA explicites
  (closing complet d2461449 ; étapes rejouées F ; preuve `git diff --stat d2461449..F -- libs/*/src` vide).
- Fix traçabilité (Haiku 1da1b20b, archivé) : 0e01df71 (3 --@covers none: justifiés ; Check argument ajouté) ; tests cli 3316/0 échec ; trace-check 0. Terra r2 1ff4cf44-cee1-4d2c-a37a-bbc10e745bf8 en vol ; runner closing e6f716ca en vol.
- Terra r2 traçabilité (1ff4cf44, archivé) : SHIPS ; P2 raison absente sur la ligne des 3 tags --@covers none: (convention) → Haiku e9994b7b-7667-4667-ab1d-70b5a69da0ff (commentaires seuls). Ensuite docs → SHA final F.
- Tags (Haiku e9994b7b, archivé) : 3ae6bbd5 (raisons sur les 3 tags none ; trace-check 0 ; build tests 0). SHA final F = commit docs suivant.
- Runner local 1731106a (archivé) : sur F = 9321e9af build, gmake test COMPLET (8 suites, 4199 tests, 0 échec, 3316 cli), e2e, check-client, 3 sondes, pot : RC 0 (vérifié /tmp/u5c-s6-final/rc.txt). git diff --stat d2461449..9321e9af -- libs/*/src : VIDE (vérifié). Attente : closing d2461449 (e6f716ca).
- Closing COMPLET (runner e6f716ca, archivé) run 6ba6f5b5ea77413f9ffd5e37b8f72733 sur d2461449 : state=ok, 21 étapes RC 0
  (prove 2539 s ; prove-diff : cli 66/111 NEW 0 FIXED 45, common 8/8, style 8/8, autres 0 ; coverage PASS 90,92 % > 87,34 %,
  aucune régression ; pre-review PASS, 4 NEEDS-EVIDENCE préexistants i18n.ads:325/357/426, lexer.adb:784). VPS 75 %.
- En vol : runner 5b070dc8-7908-4e4b-a5a0-bb4d18b0328a (F 9321e9af : build-all-crates test-cli coverage reqs pot
  pre-review:BASE=main dco ci-local-fast) ; Sonnet de05185e-b2a3-4ca1-a5a7-301f24537788 rédige report.md (non commité).
- report.md rédigé (Sonnet de05185e, archivé), 481 l., non commité ; 9 marqueurs À COMPLÉTER (8 run VPS F, 1 liste des 45 FIXED) ; CHANGELOG Unreleased ne couvre pas les changements publics S2/S3 → entrées à ajouter (commit docs) puis pre-review + dco rejoués sur le nouveau SHA.
- Runner 5b070dc8 (archivé) run 0d8b59533f5f498896117b81990c2edd sur F 9321e9af : build-all-crates 0, test-cli 0, coverage 0
  (90,92 %), reqs 0, pot 0, pre-review 0 (FORMAT PASS 199 fichiers ; 4 NEEDS-EVIDENCE préexistants), dco 0 (79 commits) ;
  ci-local-fast LOST (« Terminated », 2 timeouts SSH, pas de .rc). VPS 81 %.
- Plan : (1) commit CHANGELOG (changements publics S2/S3) → F2 ; (2) au VPS sur F2 : pre-review:BASE=main, dco, ci-local-fast
  (nouveau run) + extraction des 45 FIXED ; (3) report.md complété, commit workflow/ seul → SHA de merge (docs workflow).
- CHANGELOG S1-S3 (Haiku ecd3b6be, archivé) : F2 = 0b9d6c67 (CHANGELOG seul). Runner c9f57687-aec7-49d7-9f27-7d0885d5874a : pre-review:BASE=main, dco, ci-local-fast sur F2 + extraction des 45 FIXED (/tmp/u5c-fixed-45.txt).
- Runner c9f57687 (archivé) run 695849890b6942ddbe27be18c2c16371 sur F2 0b9d6c67 : pre-review 0 (4 NEEDS-EVIDENCE préexistants), dco 0, ci-local-fast 0 (2972 s, 6 jobs act OK). VPS pic 86 % (05:21 CET) puis 75 %. 45 FIXED → /tmp/u5c-fixed-45.txt (log prove-diff-cli de d2461449).
- report.md complété (Haiku 061954b7, archivé) : 0 marqueur ; 4 MASKING NEEDS-EVIDENCE = `SPARK_Mode => Off` préexistants
  (i18n.ads:325 Activate, :357 Translate, :426 Detect_Locale ; lexer.adb:784 corps d'Assign_Locations) « à confirmer au merge ».
## S6 CLOS (2026-12-26) — lot prêt à merger sous réserve des décisions humaines (report.md § h)
- Code et gates : 0b9d6c67. Commit suivant (workflow/ seul) = SHA de merge. Rien poussé vers origin, rien mergé.
- En attente humaine : merge ; signature llr_1_cmd.66 et llr_9_val.39 ; baseline cli 111 → 66 (45 FIXED, commit dédié) ;
  confirmation des 4 NEEDS-EVIDENCE. Branche locale wip/u5c-short-names à supprimer après le merge.
- Baseline (Haiku 9ae18c2b, archivé) : e10ee543 (cli.txt 113 → 68 l. ; 19 exactes + 26 par préfixe, suffixe « provers reached
  step limit » tronqué dans le log). Run 7757b4e9d0df44fab645499f0b238f36 sur e10ee543 : prove 0 (2576 s), prove-diff-cli 0
  « 66 finding(s) now, 66 in the baseline, ok — no new finding » (0 NEW, 0 FIXED), dco 0, pre-review 2 : MASKING FAIL
  « 1 baseline file(s) changed: tools/proof_baseline/cli.txt » SEUL → waiver A-U5c-19 appliqué : runner 9b490412-1105-4e6f-
  a38f-84cc78e6b14d (pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING + dco). VPS 69 %.
- Runner 9b490412 (archivé) run 3dab6d2050944c659a6f1a67cb80812f sur e10ee543 : state=ok ; pre-review 0 avec waiver
  `PRE_REVIEW_ALLOW=MASKING` (ligne waivée : « 1 baseline file(s) changed: tools/proof_baseline/cli.txt » SEULE) ; dco 0.
  L'alerte « hors périmètre » du runner est une lecture erronée : les 4 NEEDS-EVIDENCE sont non bloquants et identiques au
  run sans waiver 7757b4e9 (où MASKING ne FAIL que sur la baseline) ; acceptés par A-U5c-20.
