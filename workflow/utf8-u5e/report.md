# utf8-u5e — rapport de lot

Lot U5e d'Aclida (ADR-0045, une seule représentation de texte : UTF-8) : fin de la migration UTF-8 de `libs/cli`.
Branche `feat/utf8-u5e-root-rest`, base `main` = `b8fae578` (le lot outillage a été mergé en cours de route ; les
89 commits déjà faits ont été rebasés sans conflit), tête au moment de la rédaction `4a779dd2` (237 commits depuis la
base). Sources : `notes.md`, `questions.md`, `plan.md`, `study-unbounded-collections.md`, `closing-*.diff`,
`git log b8fae578..HEAD`. Le tableau de gates de la section 6 a un emplacement « CLOSING : à compléter ».

Méthode : la liste d'API publique du § 4.1 est établie à partir de `git diff b8fae578..HEAD` sur les `.ads` de `libs/cli/src` et `libs/common/src` (lignes de commentaires exclues), puis rapprochée des décisions. Les `.ads` des exemples et des tests ne sont pas listés.

## 1. Résumé

**Ce que le lot a fait**, par sous-lot (chacun : codeur neuf, revue aveugle, preuve et couverture sur le VPS) :

| Sous-lot | Contenu |
|---|---|
| C | Décision humaine C : `Make_Annotation`, `Make_Env_Annotation`, `Make_Definition_Entry` passent en partie privée d'`Aclida.CLI.Help` (tests via `Help.Test_Seam`). |
| E1 | `environment`, `env_reader`, `env_diagnostics`, `value_providers` et leurs callbacks. Réparation de preuve associée (contrats de `String_Vectors`, `Derived_Name_Fits`). |
| E2 | `execution`, `hooks`, `hook_types`, callbacks, `middleware_chain`, `callback_outcome`. |
| E3 | `arity`, `code_point_slice`, `suggestions`. Réparation de preuve (régression de complexité de `Is_Delimiter_At`). |
| E4, E4c | `types-*` restants, `validation`, `prerequisites-predicates` ; correction du défaut préexistant des préfixes et suffixes de `Constrained.Strings` (octets contre code points). |
| E5a, E5b, E5c | Texte et diagnostics ; `context`, `arguments`, `command*`, `ingress`, `defaults` ; `argument_arena`, `command-options`. |
| E6 | Backends `completion-shells-*` et parent, `Add_Alias_For`, tests de complétion (après le merge du lot outillage). |
| R1 à R7 | `root_command` par zones (métadonnées et man ; noms et priorités ; erreurs et rapport des hooks ; diagnostics ; liaison AST, environnement et fournisseurs ; sorties anticipées, suggestions, `Run_Core` ; retrait de `Conversion_Boundary` et du paquet transitoire `String_Type_Text`). |
| BS | `Bind_Shortcuts` rend un record privé `Shortcut_Binding` et des lecteurs. |
| R-CAP A à E | Contrats de capacité (compteurs publics, `Pre`, `Post`, tests) de toute la famille des collections alimentées par l'appelant. |
| C2 | Capacité des fournisseurs de raccourcis (`Shortcut_Count`, `Pre'Class`, `Post'Class`) et refus propre de `shortcut add` à plein. |
| BI | Réserve des commandes intégrées : `Run` ne peut plus échouer faute de place. |
| D1, D2 | Flux publics de la sérialisation (dump) et marqueurs des commandes intégrées. |
| E1 (capacité), E2 | Validateurs (`Add_Validator` ×6) ; table d'alias (`Add_Alias_For`) et `Register_Catalog_Aliases`. |
| DL | Dédoublonnage à la création d'un fournisseur de raccourcis fichier (la première entrée gagne). |
| AS | `libs/cli/src` sans dépendance de code à anystrings (`Character_Type` → `Character`, `Exit_Status` → `Ada.Command_Line`, `String_Type_Array` → `Text_Array`). |
| G | 11 pages du guide alignées sur l'API UTF-8. |
| L | 25 clauses de LLR (exigences de bas niveau) ajoutées sous des HLR (exigences de haut niveau) existantes, plus 4 clauses `llr_21` (`.49` à `.52`) de la correction ; réécriture systématique après revue (voir § 3). |
| Réparations de preuve | E1 (19 NEW → 0), E3, E5c/arène, R-CAP (4 NEW → 0). |

**État final** (vérifié le 2026-12-30 sur `4a779dd2`) : `grep -w String_Type libs/cli/src` ne renvoie plus rien, code et
commentaires compris. Les seules mentions d'anystrings restantes dans `libs/cli/src` sont 3 commentaires
(`aclida-cli-context.adb:28`, `aclida-cli-help-renderer.adb:52`, `aclida-cli-value_providers.ads:65`). Le code de
`libs/cli/src` n'a plus aucune dépendance à anystrings ; U7 n'a plus que les manifestes à retirer. Suite de tests
`libs/cli` : 3471 tests. Les backends `completion-shells-*` sont migrés (le périmètre a été étendu, A-U5e-29).

## 2. Décisions humaines

Toutes transmises par le parent (« humain via parent »), 2026-12-27 à 2026-12-30.

| N° | Sujet | Décision et effet |
|---|---|---|
| A-U5e-1 | Tests `libs/cli` encore sur anystrings | Option A : nouveau lot U5f « tests sans anystrings » après U5e, parallélisable avec U6, obligatoire avant U7. U5e ne l'exécute pas. |
| A-U5e-2 | Forme de `Environment.Env_Reading` | Discriminant sans défaut `(Length : Natural)`, `Value : UTF_8_String (1 .. Length)`, `Length` = 0 pour Unset, Empty, Oversized. |
| A-U5e-3 | SPARK_Mode de `Env_Diagnostics` | B : rien posé en U5e ; reste dans la liste KI-052 (Track 3, famille Diagnostics/I18n). |
| A-U5e-4 | `out` texte de `Value_Providers.Handle.Callbacks` | Type privé `Callback_Text` + `Value` dans le paquet (patron A-U5d-1). |
| A-U5e-5 | Accord permanent callbacks | Même patron dans chaque paquet de callbacks (hook, legacy pre/post, predicate, middleware), sans réutilisation entre paquets ; chaque cas listé ici. |
| A-U5e-6.1 | Valeurs de fournisseur mal formées | Callback-error au lieu de la réparation U+FFFD ; addendum à A-U5b-6.2 ; test de réparation retiré ; chemin mort `root_command.adb:6863-6891` supprimé. |
| A-U5e-6.2 | `Environment.String_Type_Vectors` | Instance publique supprimée. |
| A-U5e-7.1 | Records publics à texte (E2) | `Execution_Result`, `Hook_Context_Entry`, `Callback_Outcome.Outcome` deviennent privés avec lecteurs. |
| A-U5e-7.2 | Accord permanent records à texte | Record public à composants texte → type privé + lecteurs `<Champ>_Of` (+ `Make_…` si des clients construisent). |
| A-U5e-8.1 | Nom de paquet de `Hook_Context_Entry` | Paquet imbriqué visible `Hook_Types.Hook_Context_Entries` ; unités `Hook_Context_Impl` et `.Vectors` supprimées. |
| A-U5e-8.2 | Défaut GNAT A-T2-4 sur `Execute_Command` | Paquet imbriqué visible `Execution.Command_Execution` + renommages. |
| A-U5e-9.1 | Régularise E-U5e-1 (Hooks) | `Hooks.Callback_Text` + `Value` approuvés. |
| A-U5e-9.2 | Régularise E-U5e-1 (middleware) | `Middleware_Chain.Raised_Text`, `No_Raised_Text`, `Value` approuvés ; test non-ASCII exigé avant le VPS d'E2. |
| A-U5e-10.1 | Postconditions de `String_Vectors` | Acceptées (`Empty_Vector`, `Append`, `Length`) ; prouvées. |
| A-U5e-10.2 | Borne 3× de `Derive_Env_Name` / `Resolve_Effective_Name` | Acceptée, testée à `(Natural'Last - 2)/3` et au successeur ; backlog Track 3 pour revenir à la borne exacte. |
| A-U5e-11.1 | Tableaux publics d'E3 | `Suggestions.String_Array` supprimé (→ `String_Vectors.Vector`), `Arity.Value_Array` supprimé (`Value_List` privé + `Truncated_Of`), paquet imbriqué `Arity.Delimited_Fields`. |
| A-U5e-11.2 | Accord permanent P1 | Tableau public de texte → `Aclida.Containers.String_Vectors.Vector`. |
| A-U5e-11.3 | Accord permanent P2 | Record à texte privé, élément d'un vecteur formel du même paquet → paquet imbriqué visible. |
| A-U5e-12 | Test de la borne 3× | Fonction publique `Environment.Derived_Name_Fits (Mapped_Length, Prefix_Length : Long_Long_Integer)`, appelée par les deux `Pre`. |
| A-U5e-13 | `"="` et `Make_Field` de `Delimited_Field` | Délégué (consensus, voir § 3). |
| A-U5e-14 | SPARK_Mode du corps d'`Arity` et `Split_Delimited` | Délégué (consensus) ; point 2 relu par l'humain : GARDÉ. |
| A-U5e-15 | `Version` des fonctions de shell | `UTF_8_String`, octets mal formés réparés avant comparaison ; déroge à la logique A5 d'U3. |
| A-U5e-16 | `Env_Binding`, `Shell_Detection` | Lecteurs `Value_Of`, `Version_Of`, `Shell_Name_Of` rendent un `UTF_8_String` réparé ; `Make_Env_Binding` prend `UTF_8_String`. |
| A-U5e-17 | Capacité des collections alimentées par l'appelant | B : toute la famille dans U5e, patron U5b (compteur public, `Pre`, `Post`, tests). |
| A-U5e-18 | Forme de `Bind_Shortcuts` | B : record privé de résultat avec lecteurs `…_Of`. |
| A-U5e-19 | Périmètre d'A-U5e-17 | A : étendu (`Set_Handler`, `Add_Exit_Code`, `Set_Section_Order`, `Add_Alias_For`, `Add_Validator` ×6, `Value_Vectors.Append`, `Translator_Failure.Add_Sensitive_Value`, `Condition_Interface.Add`, puits de Diagnostics) ; `Pre'Class` sur l'`Add` abstrait des fournisseurs ; `Add_Author` borné à 64. |
| A-U5e-20 | Remplacement à plein ; `String_Type_Array` ; borne des métadonnées | (a) compteurs à clé (0 ou 1) pour priorités et faits du man ; (b) `String_Type_Array` → `Text_Array` ; (c) aucune borne inférieure à la capacité effective de main (métadonnées ≥ 50, 16 refusé). |
| A-U5e-21 | Valeurs des bornes | Métadonnées 1024, faits du man 4096, priorités 1024 (commandes) et 1024 (options), auteurs 64. |
| A-U5e-22 | Primitives de compte des fournisseurs de raccourcis | B : `Shortcut_Count (Self)` et `(Self, Token)` non abstraites, implémentation par défaut sur `List`, redéfinies par Static et File. |
| A-U5e-23 | `Completion_Result.Append` | A : retiré de R-CAP ; `llr_19_config.9` inchangée ; capacité de la complétion au backlog Track 3. |
| A-U5e-24 | Registre plein, `Run` échoue sur les commandes intégrées | A : réserve consommable (250 commandes, 59 filles directes de la racine, 251 handlers par défaut) ; consigne : aucun nouveau stockage borné physique là où un vecteur non borné et une `Pre` suffisent ; étude « collections non bornées » au rapport. |
| A-U5e-25 | Tableau borné des métadonnées du root | Gardé (1024) ; placé en tête de l'étude. |
| A-U5e-26 | `Add_Alias_For`, `Value_Vectors.Append` | (a) observateur public + `Alias_Count`, raise supprimé ; (b) rien à ajouter pour `Value_Vectors.Append`. |
| A-U5e-27 | Doublons d'un jeton chargés par `Load` | B : dédoublonnage à la création du `File_Shortcut_Provider`, PREMIÈRE entrée gardée ; clause LLR « la première entrée chargée gagne » sous `hlr_7_cli_shell.2`. |
| A-U5e-28 | Puits alimentés par des flux amont non bornés | A : `Condition_Interface.Add`, `Translator_Failure.Add_Sensitive_Value`, puits de Diagnostics restent non bornés sans `Pre` de capacité ; backlog. `Post` de `Subcommand_Count` OK. |
| A-U5e-29 | Périmètre `completion-shells-*` (décision du PARENT) | Dans le périmètre U5e depuis le merge outillage ; `Pre` sur `Register_Catalog_Aliases`, appelants vérifiés, revue. Sous-lot G (docs) approuvé. |

## 3. Décisions prises sans l'humain

### 3.1 Consensus de l'orchestrateur et d'un avis Codex aveugle (O-U5e-n)

| N° | Verdict | Faits |
|---|---|---|
| O-U5e-1 | `Make_Example` reste public | Constructeur vivant (`Root_Command.Add_Example`), hors décision C. |
| O-U5e-2 | `Value_Vector` et `Command_Path` privés, vecteur formel sur `Stored_String` | Ils étaient déjà privés (fait corrigé par l'avis Astra 7f9c033e). |
| O-U5e-3 | `Derive_Env_Name` via `Aclida.UTF_8.Case_Mapping.Case_Map` | `llr_18_env_prefix_binding` exige la casse Unicode complète (straße → STRASSE) ; ma position « ASCII seul » était fausse. |
| O-U5e-4 | Délimiteur d'`Environment.Decode` : `Character`, comparaison par encodage complet | `Character_Type` était un sous-type de `Character` ; test « aéb ». |
| O-U5e-5 | `Test_Provider_Name_UTF_8_Value` tracé `llr_20_shell.10` | Clause existante (Name : `UTF_8_String`). |
| O-U5e-6 | `Join` local à `Environment` : `Pre Left'Length > 0` | Interne. |
| O-U5e-7 | `Same_Text` comme égalité du vecteur formel de `Value_Providers` | Même sémantique. |
| O-U5e-8 | Paquet privé transitoire `Aclida.CLI.String_Type_Text` accepté jusqu'à R7 | Fonctions de conversion pures ; supprimé en R7 (fait). `Ada.Strings.Unbounded` interdit même là (parent). |
| O-U5e-9 | `Option_Values.Raw_Value` porté par `Native_Vectors.Vector` privé | Octets arbitraires, type existant et prouvé ; `Make` et `Raw` inchangés. |
| O-U5e-10 | `Argument_Arena.Texts` en `Stored_String` ; `Text_At` et `Append_Text.Value` en `UTF_8_String` | Traductions directes. |
| O-U5e-11 | `Same_Text` de l'arène gardé | Chemin réel : `Grow` → `Move_Slot` (`Post` qui compare les vecteurs) ; test de croissance ajouté. |
| O-U5e-12 | `Set_Metadata` sans limite de 50 clés (avant : erreur d'exécution à la 51e) | Revue Terra 086a987f ; changement observable. Superseded en pratique par la borne 1024 d'A-U5e-21. |
| O-U5e-13 | Stockage R-CAP-A : auteurs en `String_Vectors` (64), métadonnées en tableau privé borné | Avis Astra fef1a579 ; supprime les égalités mortes `Same_Text` et `Same_Entry` du root. |
| O-U5e-14 | `String_Type_Info` (corps seul) garde son nom ; anystrings retiré de 5 sites | Aucun appelant externe. |
| O-U5e-15 | `with` public de `Serialization` dans la spec du root accepté | Aucun cycle (`Serialization` ne remonte jamais au root) ; avis Astra d4850beb. |
| O-U5e-16 | R-CAP-B : compteurs et bornes des registres | `Max_Value_Providers` et `Max_Shortcut_Providers` 1024 ; `Max_Environment_Variables` et `Max_Constraints` 4096 ; réutilisation de `Get_Env_Entity_Count`, `Constraint_Count`, `Get_Exit_Code_Count` ; `Execution.Attach_Handler` assoupli pour le remplacement. |
| O-U5e-17 | R-CAP-C : `Token_Vector.Append` et `Entries.Append` bornés | `Max_Shortcut_Tokens` 4096, `Max_Shortcut_Entries` 4096 ; avis Astra 9591f818. |
| O-U5e-18 | `shortcut add` à plein : diagnostic ordinaire avant `Add` | Message existant plus une note « the shortcut provider is full » (1 msgid ajouté, vérifié) ; test via `Run`. |

Autres consensus sans numéro O, consignés en notes : posts de `String_Vectors` et `Derived_Name_Fits` (devenus A-U5e-10.1/12), `Metadata_Maps` privé en R1, `Option_Field_Spec` privé en R2 (A-U5e-7.2), compteurs objet et accès de `Shortcut_Provider_Count` (déviation d'R-CAP-B jugée cohérente), tests de durée et de couverture, retag des `--@covers`.

Entités publiques sans décision dédiée, lecture de l'orchestrateur **confirmée par le parent** (2026-12-30) :

| Point | Décision | Couverture |
|---|---|---|
| `Execution.Has_Handler` devient fonction expression (même profil, même résultat) | consensus (réparation de preuve, revue SHIPS) | confirmé par le parent |
| Prédicat de longueur sur le sous-type privé `Subcommand_Store` | interne, consensus | confirmé par le parent |
| `Max_Validators` (constante publique existante, inutilisée) 16 → 1024 | couvert par A-U5e-19 point 2 | confirmé par le parent |
| `Max_Builtin_Commands` (69), `Max_Builtin_Roles` (5), `Builtin_Command_Count`, `Builtin_Role_Count`, Pre/Post d'`Add_Builtin_Command` | couverts par A-U5e-17 (flux de sérialisation) | confirmé par le parent |
| `7fa55708` : Pre des 6 adders de faits du man réordonnées (même conjonction) | consensus (revue Astra), pour rendre vraie llr_14_doc_facts.3 ; **changement de comportement observable mineur** : à budget plein, l'Assertion_Error porte le message nommé (identifiant/texte) au lieu de celui de capacité | confirmé par le parent |

### 3.2 Décisions déléguées de nuit (2026-12-27 au 2026-12-28)

Consensus orchestrateur + Astra + parent, A-U5e-n (délégué) :

| N° | Décision | Faits |
|---|---|---|
| A-U5e-13 | `"="` explicite de `Arity.Delimited_Fields.Delimited_Field` supprimé (égalité prédéfinie) ; `Make_Field` public gardé avec `Post` aller-retour | Avis Astra 878a3d4f. Régularise E-U5e-2. Plus tard, un `"="` en partie privée a été nécessaire pour la preuve sans changer l'API visible. |
| A-U5e-14 | Corps d'`Arity` rétabli en SPARK_Mode On ; `Split_Delimited` : `Pre Split_Delimited_Fits (Raw'Length)` ; prédicat public `Split_Delimited_Fits` | Avis Astra 8b1830a1. Renommages-corps refusés par GNAT (`arity.adb:287,619,658,674`), repli sur deux paquets imbriqués visibles `Arity_Validation` et `Value_Operations`. Relu par l'humain : GARDÉ. Appels de production (`arguments.adb:780`, `root_command.adb:4679,6034`) : argv borné par ARG_MAX. |

### 3.3 Décisions et consignes du parent

- A-U5e-29 (périmètre) : voir § 2.
- Précision DL : « doublons non comptés » est une précision du parent, retirée. La limite BRUTE de 4096 sur ce que `Load` renvoie (doublons compris) est acceptée, sans tampon d'entrée ; la spec dit « Load may return at most Max_Shortcut_Entries entries, duplicates included; duplicates are then dropped, first wins » ; test à la borne brute.
- Consigne 46 : tout appelant hors `libs/cli/src` qu'une traduction casse (docgen, outils, exemples) est adapté au minimum, compile-only, en commits séparés ; la migration de fond reste à U6.
- Consigne 47 : `libs/cli/src` sans dépendance à anystrings (sous-lot AS). Consigne 48 : une nouvelle primitive abstraite imposée au code utilisateur est une question avant commit. Consigne 49 : aucun nouveau stockage borné physique en R-CAP-D/E. Consigne 50 : si un lot de revue LLR reste incomplet, relecteur de repli Astra (changement de profil, pas escalade).
- Décision sur la correction des LLR : A avec repli B. Opus neuf, correction bornée ; revue Astra bornée ; SHIPS → appliqué ; un nouveau P1 sur une clause → clause supprimée, tests à `none`, liste au rapport. Aucune clause n'a eu à être supprimée.
- Règle 44 (après E-U5e-3) : `git push` interdit aux codeurs et aux runners.

## 4. Changements d'API publique et de comportement

### 4.1 API publique (liste établie à partir de `git diff b8fae578..HEAD -- libs/cli/src/*.ads libs/common/src/*.ads`, tête `4a779dd2`)

Légende de la colonne « Couvert par » : A-U5e-n = décision humaine ; O-U5e-n = consensus ; « accord permanent n° 35 / 36 / 38 / 39 » = règles des notes (A-U5e-5, A-U5e-7.2, A-U5e-11.2, A-U5e-11.3) ; « traduction directe » = `String_Type` → `UTF_8_String` sans autre changement (ADR-0045 et plan U5e) ; « sans décision dédiée » = voir § 5 bis. Les unités marquées *privées* (`private package`) ne sont pas de l'API publique : `code_point_slice`, `command_lookup`, `env_diagnostics`, `env_reader`, `ingress`, `terminal_seam`, `text_seam`, `translator_failure` ; leurs changements sont listés en fin de § 4.1. Unités retirées : `Aclida.CLI.Conversion_Boundary` (spec et corps, privée), corps `terminal_seam.adb` ; unité ajoutée : corps `callback_outcome.adb`.

**Types rendus privés, lecteurs et constructeurs**

| Entité | Changement | Couvert par |
|---|---|---|
| `Environment.Env_Reading` | devient `(Length : Natural)` sans défaut, `Value : UTF_8_String (1 .. Length)` ; `Env_Reader.Raw_Reading.Reading : Env_Reading (Text_Length)` | A-U5e-2 |
| `Execution.Execution_Result` | privé (discriminant `Status` gardé, défaut `Exec_Success`) ; ajoute `Callback_Raised_Of`, `Callback_Message_Of` ; `Error_Message_Of` rend `UTF_8_String` | A-U5e-7.1 |
| `Execution.Command_Execution` | paquet imbriqué visible portant `Execute_Command` (`SPARK_Mode => Off`, `Pre Has_Command`), ré-exporté par `renames` | A-U5e-8.2 |
| `Hook_Types.Hook_Context_Entry` | sous-type de `Hook_Context_Entries.Entry_Type` (privé) ; `Key_Of`, `Value_Of`, `Make_Entry` (`Post` aller-retour), `Entry_Equal` (égalité par clé) ; unités `Hook_Context_Impl` et `.Vectors` supprimées | A-U5e-7.1, A-U5e-8.1 |
| `Callback_Outcome.Outcome` | privé ; ajoute `Status_Of`, `Exception_Name_Of`, `Exception_Message_Of` ; `Success` constante différée ; `Raised_Outcome` prend des `UTF_8_String`, avec `Post` ; `Is_Ok` et lecteurs en `Global => null` | A-U5e-7.1 |
| `Callback_Text` + `Value` | type privé dans chacun de : `Value_Providers.Handle.Callbacks` (aussi `Long_Name : UTF_8_String`, `Result : out Callback_Text` de `Try_Lookup`), `Hook_Handle.Callbacks`, `Legacy_Pre_Hook_Handle.Callbacks`, `Legacy_Post_Hook_Handle.Callbacks`, `Predicate_Handle.Callbacks`, `Hooks` (sortie `Error_Msg` d'`Execute_Hooks_At_Point`, vue dans `Execution`) | A-U5e-4, A-U5e-5 (accord n° 35), A-U5e-9.1 pour `Hooks` |
| `Middleware_Chain.Raised_Text`, `No_Raised_Text`, `Value` | porteur privé du composant `Chain.Raised_Message` ; `Chain` reste un record public | A-U5e-9.2 |
| `Arity.Arity_Result` | privé ; ajoute `Is_Valid_Of`, `Error_Message_Of` ; `Valid_Arity` constante différée ; `Pre` d'`Append (Aggregate, Result)` réécrite avec `Is_Valid_Of` | A-U5e-7.2 (accord n° 36) |
| `Arity.Value_List` | privé ; `Value_Array` supprimé ; ajoute `Truncated_Of` ; `Get_Value` et `Append` : `Pre` sur `Value_Count` | A-U5e-11.1 |
| `Arity.Delimited_Fields.Delimited_Field` | paquet imbriqué visible ; `Value_Of`, `Span_Of`, `Make_Field` (`Post`) ; `"="` explicite en partie privée ; sous-type `Delimited_Field` | A-U5e-11.1, A-U5e-11.3 (accord n° 39), A-U5e-13 |
| `Arity` paquets imbriqués | `Arity_Validation` (`Validate_Arity`), `Value_Operations` (`Split_Delimited`, `Validate_Value_List`, `Parse_And_Validate`), ré-exportés par `renames` ; `Split_Delimited_Fits (Length)` public, `Pre` de `Split_Delimited` | A-U5e-14 |
| `Suggestions.Suggestion` | privé ; ajoute `Name_Of`, `Distance_Of` ; `No_Suggestion` constante différée | A-U5e-7.2 (accord n° 36) |
| `Completion.Shells.Detect.Env_Binding` | privé ; `Make_Env_Binding`, `Name_Of`, `Value_Of` | A-U5e-16 |
| `Completion.Shells.Detect.Shell_Detection` | privé ; `Status_Of`, `Backend_Of`, `Version_Of`, `Shell_Name_Of` ; `Shell_Var_Name : UTF_8_String` | A-U5e-16 (avis Astra 0965f715 pour `Shell_Var_Name`) |
| `Root_Command.Option_Field_Spec` | privé ; `Field_Of`, `Placement_Of`, `Separator_Of`, `Make_Option_Field_Spec` (`Post`) | A-U5e-7.2 (accord n° 36) |
| `Root_Command.Shortcut_Binding` | type privé à discriminant `Capacity` ; `Arguments_Of`, `Expanded_Of`, `Original_Token_Of`, `Provider_Name_Of`, `Outcome_Of` ; `Bind_Shortcuts` devient une fonction qui le rend | A-U5e-18 |
| `Help` : `Make_Annotation`, `Make_Env_Annotation`, `Make_Definition_Entry` | déplacés en partie privée (tests via `Help.Test_Seam`) | décision C |

**Types, profils et unités supprimés ou renommés**

| Entité | Changement | Couvert par |
|---|---|---|
| `Environment.String_Type_Vectors` | supprimée ; `Decode_Multi_Value` rend `String_Vectors.Vector`, délimiteur `Character`, `Pre Raw'Length < Natural'Last` | A-U5e-6.2 ; O-U5e-4 |
| `Suggestions.String_Array` | supprimé ; `Suggest_Command` et `Suggest_Option` (et `Errors.Unknown_Command_Error`, `Unknown_Option_Error`) prennent un `String_Vectors.Vector` | A-U5e-11.1, A-U5e-11.2 (accord n° 38) |
| `Effect_Interface.String_Type_Array` | renommé `Text_Array` (idem alias de `Concrete_Effects` et `Get_Referenced_Arguments` ×8) | A-U5e-20(b) |
| `Metadata_Maps`, `Author_Vectors`, `Default_Metadata_Capacity`, `String_Type_Vectors` du root | supprimés (parties privées) | O-U5e-13 |
| `Arity` | `Character_Type` → `Character` (`Default_Delimiter`, `Delimiter_Spec`, `Custom_Delimiter`, `Get_Delimiter_Char`, `Split_By_Char`) ; `Arguments.Canonical_Delimiter` rend `Character` | consigne 47 (sous-lot AS) ; O-U5e-14 |
| `Defaults`, `Root_Command` | `Exit_Code`, `Exit_Success`, `Exit_Failure` depuis `Ada.Command_Line` (même type sous-jacent) | consigne 47 (AS) |
| `Types.Failure` | paramètre `UTF_8_String` | traduction directe |
| `Enumerations.Add_Alias_For` | plus de `raise` de conflit (voir plus bas), `Pre` sur `Alias'Length > 0` au lieu de `Length (To_String_Type (Alias)) > 0` | A-U5e-26(a) |

**Profils passés en `UTF_8_String` (traduction directe, ADR-0045 et plan U5e)** : `Argument_Arena.Text_At`, `Append_Text.Value` (O-U5e-10) ; `Arguments.Get_Implicit_Value_As_String`, `Get_Default_Display` ; `Command_Options` : `Raw_Value` porté par `Native_Vectors.Vector` (O-U5e-9) ; `Context.Set_Error`, `Record_Failure`, `Append_Failure_Text`, `Report_Error` ; `Root_Command.Callback_Error_Diagnostic`, `Get_Name`, `Get_Description`, `Get_Long_Description`, `Builtin_Help_Long_Name`, `Builtin_Version_Long_Name`, `Set/Get_Env_Prefix`, `Set/Get_Version`, `Add_Author`, `Set_Metadata`, `Get_Metadata`, `Has_Metadata`, `Set/Get_Epilogue`, les procédures de licence et de contact, `Set_Man_Title/Source/Manual`, `Add_See_Also`, `Add_File`, `Add_Standard`, `Set_Bugs`, `Set_History`, `Add_Custom_Section`, `Get_Path_String`, trois fonctions de génération d'aide, priorités de catégorie ; `Value_Providers` : `Segment`, `Append_Segment`, `Element`, `Append`, `Make_Found`, `Name`, `Lookup` (la primitive abstraite `Name` et `Lookup` changent de profil pour le code utilisateur) ; `Ingress.Cursor_Value` ; `Completion.Shells.Is_Version_Supported`, `Backend.Is_Version_Supported`, `Version_Meets_Minimum` (A-U5e-15 : version réparée avant comparaison).

**Constantes `Max_*` et autres constantes nouvelles ou changées** (valeurs par défaut de `libs/cli/alire.toml`, vérifiées : `Max_Commands` 256, `Max_Subcommands` 64 (plage 1 .. 512), `Max_Handlers` 256, `Max_Examples` 16, `Max_Total_Hooks` 128, `Max_Tokens` 1000, `Max_Options` 100)

| Constante | Valeur | Couvert par |
|---|---|---|
| `Command.Serialization.Max_Dump_Examples` | `Max_Commands` × `Help.Max_Examples` = 4096 | A-U5e-17 (flux de sérialisation), A-U5e-21 |
| `…Serialization.Max_Dump_Metadata` | 1024 | A-U5e-21 |
| `…Serialization.Max_Dump_Hooks` | `Hooks.Max_Total_Hooks` = 128 | A-U5e-17 |
| `…Serialization.Max_Dump_Value_Providers`, `Max_Dump_Shortcut_Providers` | 1024, 1024 | A-U5e-21, O-U5e-16 |
| `…Serialization.Max_Dump_Constraints`, `Max_Dump_Doc_Facts`, `Max_Dump_Environment_Entities` | 4096, 4096, 4096 | A-U5e-21, O-U5e-16 |
| `…Serialization.Max_Builtin_Commands` | 5 + `Command.Max_Subcommands` = 69 | sans décision dédiée |
| `…Serialization.Max_Builtin_Roles` | `Builtin_Role'Pos (Role_Shortcut)` = 5 | sans décision dédiée |
| `Root_Command.Max_Value_Providers`, `Max_Shortcut_Providers`, `Max_Environment_Variables`, `Max_Constraints` | alias des constantes de sérialisation : 1024, 1024, 4096, 4096 | O-U5e-16, A-U5e-21 |
| `Root_Command.Max_Authors`, `Max_Metadata`, `Max_Doc_Facts` | alias : 64, 1024, 4096 | A-U5e-19 (auteurs 64), A-U5e-21 |
| `Root_Command.Max_Command_Category_Priorities`, `Max_Option_Category_Priorities` | 1024, 1024 | A-U5e-21 |
| `Root_Command.Max_Section_Order` | 16 (passe de privée à publique) | A-U5e-19 point 1 |
| `Root_Command.Builtin_Command_Reserve`, `Shortcut_Tree_Command_Count`, `Shortcut_Tree_Root_Children`, `Shortcut_Tree_Handler_Count` | 5, 4, 1, 3 | A-U5e-24 |
| `Shortcuts.Max_Shortcut_Tokens` | `Integer'Max (4096, Max_Tokens)` = 4096 | O-U5e-17 |
| `Shortcuts.Max_Shortcut_Entries` | 4096 | O-U5e-17 |
| `Enumerations.Max_Aliases` | 64 (déjà borne interne, rendue publique) | A-U5e-26(a) |
| `Types.Max_Validators` | 16 (jamais utilisée) → 1024 | A-U5e-19 point 2 pour le contrat ; valeur sans décision dédiée |
| Cinq `pragma Compile_Time_Error` dans la spec du root | `Max_Commands`, `Max_Subcommands`, `Max_Handlers` ≥ réserve + arbre + 1 ; `Max_Examples ≥ 5` ; `Max_Options ≥ 2` | A-U5e-24 (vérification statique des minima) |

**Compteurs, surcharges à clé, observateurs**

| Entité | Couvert par |
|---|---|
| Serialization : `Example_Count`, `Metadata_Count`, `Hook_Count`, `Value_Provider_Count`, `Shortcut_Provider_Count`, `Constraint_Count`, `Doc_Fact_Count`, `Author_Count`, `Environment_Entity_Count` (chacune `Post <= Max_…`), `Builtin_Command_Count`, `Builtin_Role_Count` (`Post` sur les bornes des intégrées) | A-U5e-17, A-U5e-19 ; les deux compteurs d'intégrées : sans décision dédiée |
| Root : `Value_Provider_Count` (objet et accès), `Shortcut_Provider_Count` (objet et accès), `Handler_Count (Root)` et `(Root, Command_Id)`, `Author_Count`, `Metadata_Count`, `Doc_Fact_Count (Root)` et `(Root, Command_Id, Kind)` (expose `Serialization.Doc_Fact_Kind`), `Command_Category_Priority_Count` et `Option_Category_Priority_Count` (total et `(Root, Category)` ≤ 1) | A-U5e-17, A-U5e-19, A-U5e-20(a), A-U5e-21 ; O-U5e-16 |
| Root : `Get_Env_Entity_Count` et `Constraint_Count` (réutilisés ; `Post <= Max_…`), `Subcommand_Count` ×2 (déclarées avant `Add_Subcommand`, sans changement de profil) | O-U5e-16 |
| `Root_Command.Remaining_Builtin_Reserve (Root)`, `Has_Shortcut_Command_Capacity (Root)` | A-U5e-24 |
| `Shortcuts.Shortcut_Count (Self)` et `(Self, Token)` (primitives non abstraites ; redéfinies par Static et File) | A-U5e-22 |
| `Enumerations.Alias_Count` et `Alias_Count (Alias)`, `Is_Alias_Compatible (Alias, Value)` (pas d'`Alias_Value`) | A-U5e-26(a) |
| `Environment.Derived_Name_Fits (Mapped_Length, Prefix_Length)` | A-U5e-12 |
| `Arity.Split_Delimited_Fits (Length)` | A-U5e-14 |
| Réutilisés sans nouvelle entité : `Command.Get_Exit_Code_Count`, `Get_Type_Info.Validator_Count`, `Shortcuts.Length` des vecteurs, `Execution.Handler_Count` | A-U5e-19 |

**`Pre`/`Post` ajoutées ou modifiées sur des sous-programmes existants**

| Sous-programme | Changement | Couvert par |
|---|---|---|
| `Command.Subcommand_Count` | `Post <= Max_Subcommands` ; `Subcommand_Store` reçoit un prédicat privé `Length <= Max_Subcommands` | A-U5e-28 (Post OK), réparation de preuve (prédicat : sans décision dédiée, privé) |
| `Command.Add_Exit_Code` | `Post` : compte exact | O-U5e-16, A-U5e-19 |
| `Command.Add_Subcommand` (registre) | `Post` ré-exprimée en `Boolean'Pos (…) + Boolean'Pos (…) = 2` | O-U5e-16 |
| `Execution.Attach_Handler` | `Pre` : `Has_Handler or else Handler_Count < Max_Handlers` ; `Post` exacte (ancienne `Post >=` remplacée) | O-U5e-16, A-U5e-19 point 1 |
| `Execution.Has_Handler` | devient une fonction expression (déclarée avant `Attach_Handler`) : contrat visible plus précis, même sémantique | réparation de preuve : sans décision dédiée |
| `Root_Command.Add_Subcommand` ×5 | `Pre` (`Root /= null`, `Command_Count`, `Subcommand_Count`, `Handler_Count` moins `Remaining_Builtin_Reserve`) et `Post` exacte | A-U5e-17, A-U5e-24 |
| `Set_Handler` ×2 | `Pre` (remplacement à capacité permis) et `Post` | A-U5e-19 point 1, A-U5e-24 |
| `Add_Exit_Code` ×2 (root) | `Pre` (capacité ou code présent, code non réservé), `Post` | A-U5e-19 point 1 |
| `Set_Section_Order` | `Pre Order'Length <= Max_Section_Order`, `Post Get_Section_Order_Array = Order` | A-U5e-19 point 1 |
| `Register_Value_Provider` ×2, `Register_Shortcut_Provider` ×2, `Add_Environment_Variable` ×2, `Add_Constraint` ×2 | `Pre` de capacité et `Post` ; `Register_Shortcut_Provider` (objet) et `Register_Builtin_Shortcut_Command` : `Pre Has_Shortcut_Command_Capacity` | A-U5e-17, O-U5e-16, A-U5e-24 |
| `Set_Authors`, `Add_Author`, `Set_Metadata`, priorités de catégorie ×2, `Add_See_Also`, `Add_File`, `Add_Standard`, `Add_Custom_Section`, `Set_Bugs`, `Set_History` | `Pre` de capacité (remplacement permis pour métadonnées, priorités, Bugs, History), `Post` exacte ; les `Pre` nommées (commande enregistrée, texte non vide) sont évaluées avant le budget | A-U5e-17, A-U5e-20(a), A-U5e-21 ; réordonnancement 7fa55708 : sans décision dédiée (LLR r3) |
| `Serialization.Make_Dump_Input` | `Pre` : ajoute `Options.Hooks.Length <= Max_Dump_Hooks` | A-U5e-17 |
| `Serialization.Add_Dump_Arg`, `Add_Dump_Example`, `Add_Dump_Metadata`, `Add_Dump_Hook`, `Add_Dump_Value_Provider`, `Add_Dump_Shortcut_Provider`, `Add_Dump_Constraint`, `Add_Doc_Fact`, `Add_Environment_Entity`, `Set_Environment_Entities`, `Set_Authors` | `Pre` de capacité, `Post` exacte (succès pour `Add_Dump_Arg` et `Add_Dump_Hook`) | A-U5e-17, A-U5e-19 |
| `Serialization.Add_Builtin_Command` | `Pre` bornes `Max_Builtin_Commands` et `Max_Builtin_Roles`, `Post` pondérée | sans décision dédiée (Astra 6acf16e5, D2) |
| `Shortcuts.Token_Vector.Append`, `Entries.Append` | `Pre` bornes, `Post` `Length + 1` | O-U5e-17, A-U5e-19 |
| `Shortcuts.Shortcut_Provider.Add` (abstraite) | `Pre'Class` (`Shortcut_Count (Self, Token) = 1 or else Shortcut_Count (Self) < Max_Shortcut_Entries`), `Post'Class` ; `Shortcut_Count (Self, Token)` : `Post'Class <= 1` | A-U5e-19 point 3, A-U5e-22 |
| `Enumerations.Add_Alias_For` | `Pre` : `Alias'Length > 0` et (`Is_Alias_Compatible` ou (`Alias_Count (Alias) = 0` et `Alias_Count < Max_Aliases`)), `Post` | A-U5e-26(a) |
| `Completion.Shells.Arguments.Register_Catalog_Aliases` | `Pre` quantifiée sur `Kind_Aliases` (surestimée, voir § 8 limites) | A-U5e-29 |
| `Add_Validator` ×6 (`Integers`, `Floats`, `Fixed_Point`, `Modular`, `Strings`, `Enumerations`) | `Pre Validator_Count < Max_Validators`, `Post` : +1 si le handle est du type de l'instanciation, 0 sinon | A-U5e-19 point 2 |
| `Environment.Derive_Env_Name`, `Resolve_Effective_Name` | `Pre` par `Derived_Name_Fits (Case_Length (…), Prefix'Length)` (borne 3×) | A-U5e-10.2, A-U5e-12 |
| `Aclida.Containers.String_Vectors.Empty_Vector`, `Append` (`libs/common`) | `Post` (`Capacity` et `Length = 0` ; `Length'Old + 1`) ; `Empty_Vector` déplacée | A-U5e-10.1 |
| `Hooks.Callback_Text` en sortie d'`Execute_Hooks_At_Point` | profil `out` modifié | A-U5e-9.1 |

Aucun changement de `.ads` public dans `libs/style`, `libs/reflow`, `libs/layout`, `libs/aclida_terminal`, `libs/docgen` (docgen : 3 lignes de corps `.adb`, règle 46).

**Unités privées de `libs/cli/src` (hors API publique, pour mémoire)** : `Text_Seam` : `To_UTF_8_Text`, `Element_Text`, `Error_Text` retirés ; `Message_Text_Of (Octets : String)` ; `Make_Error` en `UTF_8_String`. `Terminal_Seam` : `To_Text` retiré, `Plain` et `Styled` en `UTF_8_String` (renommages vers `Aclida.Terminal`), `Render_To_String_Type` → `Render_To_Text`. `Translator_Failure` : `Add_Sensitive_Value` et `Redact_Text` en `UTF_8_String`, `Redact_Octets` ajoutée. `Code_Point_Slice.Slice`, `Command_Lookup.Same_Name` et la recherche d'identifiant, `Env_Diagnostics`, `Env_Reader.Read_With_Limit` et `Read_Raw` : `UTF_8_String`. `Conversion_Boundary` supprimée.

### 4.2 Changements de comportement observables

| Changement | Détail |
|---|---|
| Raccourcis fichier : la première entrée gagne (A-U5e-27, E-U5e-4) | Une version intermédiaire (9cdea17d) faisait gagner la dernière ; elle a été remplacée par le dédoublonnage à la création (première entrée gardée, comportement d'avant pour `Load`). `Add` remplace, `Remove` supprime l'entrée unique. Le bug « shortcut add ne prend pas effet » reste corrigé. |
| `shortcut add` sur fournisseur plein | Diagnostic ordinaire (message existant plus une note « the shortcut provider is full », 1 msgid) au lieu d'une violation de précondition. |
| Réserve des commandes intégrées | Capacité utilisateur par défaut : 250 commandes, 59 filles directes de la racine, 251 handlers (réduction de 6, 5 et 5 places) ; `Run` ne peut plus échouer faute de place. |
| Bornes publiques nouvelles | Auteurs 64 (le 65e est refusé par la `Pre`), métadonnées 1024 (avant : 51e clé = erreur d'exécution, O-U5e-12), faits du man 4096, validateurs 16 → 1024 (`Max_Validators` n'était pas utilisé). |
| Valeurs de fournisseur mal formées | Callback-error au lieu d'une réparation U+FFFD (A-U5e-6.1). |
| Version et valeurs détectées par les shells | Réparées en U+FFFD avant comparaison et lecture (A-U5e-15/16) ; test « 5.9\xFF » ; `Test_Detect_Live_Version_Raw_Octets_Kept` inversé. |
| `Add_Alias_For` | Plus de `raise` : conflit refusé par la `Pre` ; formule exacte `compatible or else (Alias_Count (Alias) = 0 and then Alias_Count < Max)` (la formule du brief laissait écraser un alias lié à une autre valeur). |
| `Constrained.Strings` préfixe et suffixe | Correction d'un défaut préexistant sur main : longueur en code points contre indexation en octets (non ASCII). Tests rouges d'abord (E4c). |
| Corrections AoRTE | Index à `Positive'Last` (`code_point_slice`, `arity`), valeur vide à `Natural'Last` (`arguments.adb`), préfixe de `completion-engine.adb:48-49`, `Metadata_Position`. |
| Environnement | `Derive_Env_Name` applique la casse Unicode complète (llr_18). |
| Aide de test | Écrite en `Stream_IO` (octets) ; la production passe toujours par `Aclida.Terminal`. |

## 5. Écarts

| N° | Écart | Régularisation |
|---|---|---|
| E-U5e-1 | 2026-12-27, E2, règle 25 : deux types publics nouveaux commités avant la question humaine, `Hooks.Callback_Text` (+ `Value`) et `Middleware_Chain.Raised_Text` (+ `No_Raised_Text`, `Value`), commits 3a78f22d, ae73b64e. Cause : mon packet disait « STOP, QUESTION » sans « avant commit ». | Règle 37 ajoutée aux packets ; question Q-U5e-9 ; régularisé par A-U5e-9.1 et A-U5e-9.2, sans commit de correction. |
| E-U5e-2 | 2026-12-28, E3, règle 37 : `"="` public de `Delimited_Field` et `Make_Field` commités (274e2478) avant décision. | Régularisé par A-U5e-13 (délégué) : `"="` supprimé, `Make_Field` gardé. |
| E-U5e-3 | 2026-12-28, réparation de preuve E3 : `git push` non demandé vers origin (GitHub public) de la branche à 0e792a47, par un codeur. | Décision humaine A : branche distante supprimée par le parent (vérifié `ls-remote`) ; règle 44 ajoutée. |
| E-U5e-4 | 2026-12-29 : 9cdea17d (dernière expansion gagnante pour les doublons de `Load`) codé sur un finding de revue sans avis Codex aveugle préalable (règle 1). Avis Astra b9a7b171 a posteriori : le commit corrigeait le cas `Add` mais créait une règle observable nouvelle après `Load`. | Question Q-U5e-27 ; A-U5e-27 : première entrée gagnante par dédoublonnage (b744fa65). Aucune réécriture d'historique. |

### 5 bis. Contradictions et points non établis dans les sources

Résolus par la lecture du diff et de `libs/cli/alire.toml` : `Max_Subcommands` vaut 64 par défaut (plage 1 .. 512, `aclida_cli_config.ads:122`), donc `Max_Builtin_Commands` = 5 + 64 = 69 ; les 8 constantes `Max_Dump_*` / `Max_Environment_Entities` ont leurs noms exacts (§ 4.1) ; `plan.md` est mis à jour.

Encore ouverts :

- Capacité de main des métadonnées : l'inventaire de R-CAP-A dit « aucune borne côté root », le codeur R1 parle d'une « capacité fixe 50 » dont la 51e clé était une erreur d'exécution, A-U5e-20(c) exige « ≥ 50 ». Les sources ne tranchent pas ; la valeur finale 1024 est cohérente avec A-U5e-21 et le diff (`Default_Metadata_Capacity := 50` retirée de `root_command.ads`, donc le 50 est confirmé côté code).
- Valeurs intermédiaires des bornes d'R-CAP-A (64 pour les métadonnées dans une note, 16 dans O-U5e-13) : remplacées par 1024 (A-U5e-21) ; seule la valeur finale est retenue.
- Le diff montre des points d'API sans décision A/O dédiée (colonne « sans décision dédiée » du § 4.1) : `Execution.Has_Handler` fonction expression, prédicat privé de `Subcommand_Store`, valeur 1024 de `Max_Validators`, `Max_Builtin_Commands`, `Max_Builtin_Roles`, `Builtin_Command_Count`, `Builtin_Role_Count` et `Pre`/`Post` d'`Add_Builtin_Command`, réordonnancement des `Pre` des faits du man (7fa55708, justifié par la revue LLR r3). À confirmer par l'humain ou à ranger sous A-U5e-17/19 au merge.
- Les consignes 47 à 50 du parent figurent dans le journal des notes, pas dans la liste numérotée des règles (qui s'arrête à 46).
- Non repris : décompte des revues Terra et Astra par sous-lot.

## 6. Gates

### 6.1 Runs VPS (hôte `heziode@paseo-agents`)

| Run | Tête testée | Résultat |
|---|---|---|
| 0887d839 | 1a64196d (C) | prove 0, prove-diff-cli NEW 0 (66 = baseline), coverage 0, 91,07 %. |
| 94b110ac | E1 | prove-diff-cli 19 NEW → réparation de preuve. |
| 99c3bcb6 | 7c6f426c (E1 réparé) | build-style ×2, prove froid, prove-diff common 8 = 8, style 8 = 8, cli 66 = 66 : verts. |
| cd0be5df | bfbf679f (E2) | prove-diff-cli 42 NEW (hooks.adb 20 erreurs SPARK dues à 5b5e4600, revert) ; coverage 2. |
| 0a8ee98a | 4733c546 (E1-E4c) | prove-diff-cli 40 NEW (E3) ; coverage 2 (test de durée sous couverture, régression de complexité). |
| 2302d121 | 0e792a47 | prove-diff 0 NEW (cli 66 = 66) ; coverage 2 (translator_failure, prerequisites). |
| 712cb055 | df98600e | prove-diff ×3 verts (E1-E5a) ; coverage 2 (translator_failure). |
| 35c86de7, 9739e62a | E5c (52d8732d, 01f0676a) | Arène prouvée ; égalité par défaut refusée (70/66 NEW 4) ; coverage 2 puis 0. |
| 2bf45391 | cb877f92 (E1-E6) | 7/7 RC 0 vérifié, prove-diff ×3 verts, coverage 91,13 %, none grown. |
| 867cd84c | b5094f9c (E1-R7) | prove et prove-diff verts ; coverage 2 (`Same_Text` et `Same_Entry` du root, code mort retiré en R-CAP-A). |
| b9a7f149 | 33bcb470 | prove-diff-cli 70 = 66 + 4 NEW (`command.ads`, `execution`) ; coverage 0 ; pot 1 (dérive). |
| **51fddb2f** | **b765983d** | **Dernier run vert** : prove 0, prove-diff common 0, style 0, cli 0 (65 contre 66 de baseline), coverage 0 (91,19 %, none grown). `.rc` et tête vérifiés. |

**Attention** : b765983d précède des commits qui touchent des contrats ou du code prouvé : DL et E2 (`53425119`, `7847874f`, `b744fa65`, `Add_Alias_For` en SPARK On), ré-ordonnancement des `Pre` des faits du man (`7fa55708`), tests et clauses LLR, `.pot` (`2d984fff`). Le closing sur la tête finale est donc le premier à les prouver.

### 6.2 Preuve et couverture

Non prouvés dans `libs/cli` : 65, contre 66 dans `tools/proof_baseline/cli.txt` (amélioration de 1, voir § 7). Couverture : 91,19 %, aucun fichier ne régresse (79 fichiers = ratchet). Les écarts de `prove-diff` common 8 = 8 et style 8 = 8 sont inchangés.

### 6.3 CLOSING

Run `f322e3f376574c14b3936ff2c0338681` (preset `closing`, tête `4a779dd2`, .rc et tête vérifiés par l'orchestrateur sur l'hôte) puis run `ae794f3728744e15899349132aa667c0` (`ci-local-fast`, même tête) :

| Étape | RC | HEAD |
|---|---|---|
| build-dev, build-style-dev, build-style-release, build-release, build-all-crates | 0 | 4a779dd2 |
| test-cli | 0 | 4a779dd2 |
| test | **2** (1 erreur docgen, voir ci-dessous) | 4a779dd2 |
| check-client, probe-help-surface, probe-framework-only, probe-execution-context | 0 | 4a779dd2 |
| e2e | 0 | 4a779dd2 |
| prove (froid) | 0 | 4a779dd2 |
| prove-diff common / style / reflow / layout / aclida-terminal / cli / docgen | 0 (aucun NEW ; cli 65 contre 66) | 4a779dd2 |
| flow | 0 | 4a779dd2 |
| coverage | 0 (91,25 %, aucune violation nouvelle) | 4a779dd2 |
| reqs, pot, dco | 0 | 4a779dd2 |
| pre-review (BASE=main) | **2** (COMMITS, MASKING : waiver A-U5e-31) | 4a779dd2 |
| ci-local-fast | 0 | 4a779dd2 |

**Échec `test` (docgen)** : `Test_Section_Accepts_1_To_9` (CONSTRAINT_ERROR « aclida_docgen-errors.adb:112 invalid data »). Cause : comportement indéfini PRÉEXISTANT du harnais de tests docgen (le message d'`Assert` lisait `Get_Error (R)` même quand `R` était Ok, variante inactive d'un `Result` à discriminant, `Discriminant_Check` supprimé par `aclida_docgen.adc`, `-gnatVa`) ; dépend de la pile, non reproduit en local (HEAD et main). Correction de test seulement : `d440b58f` (4 messages d'`Assert` gardés, test `Test_Harness_Reads_Error_Only_On_Failure`, détection documentée comme opportuniste) puis, après une revue DO NOT SHIP (lectures de `Get_Value` avant le test de variante), `913985e8` (`Must_Parse` et 9 sites du lecteur JSON via `Parsed_Document`) ; revue delta SHIPS (chaque site de `libs/docgen/tests/src` gardé) ; aucune lecture non gardée dans `libs/docgen/src`. Retrait du `pragma Suppress (Discriminant_Check)` : backlog U6.

**Waiver pre-review (A-U5e-31)** `pre-review:BASE=main:PRE_REVIEW_ALLOW=COMMITS,MASKING` : COMMITS = 3 sujets `Revert "…"` générés par `git revert` (e2b5666c, 0aae5555, fa534a46) ; MASKING = 15 `with SPARK_Mode => Off` explicites — `aclida-cli-arity.adb:130/291/532/645/695/703` et `aclida-cli-arity.ads:178/467/471/482` (repli des paquets imbriqués, A-U5e-14), `aclida-cli-execution.adb:41/775` et `aclida-cli-execution.ads:383` (frontière SPARK des callbacks, A-U5e-8.2), `libs/cli/tests/src/aclida-cli-execution-test_seam.ads:27` / `.adb:9` (seam de test) — et 9 NEEDS-EVIDENCE (masquages préexistants dans des instructions modifiées : arity.adb:560/583, arity.ads:222, context.adb:686, hooks.adb:177/281/301, translator_failure.adb:297, constrained-strings.adb:621).

**Re-run court sur la tête finale** : voir § 6.4.

### 6.4 Re-run court (tête finale)

`libs/*/src` identique depuis `4a779dd2` (closing) : pas de nouvelle preuve ; verdict de preuve = closing (cli 65 = nouvelle baseline).

| Run | Tête | Étapes → RC |
|---|---|---|
| `9c938914787247269ae1f41d68c36717` | `98520978` | test 0 (8 suites, 0 erreur ; docgen corrigé), prove-diff ×7 0 (cli lu sur la capture `flow` : pas un verdict de preuve), reqs 0, pot 0, dco 0, **pre-review 2** (COMMITS non waivable, MASKING waivé PASS) |
| `1920af5f8d4e4bb6939908ab1b7fc53d` | `98520978` | ci-local-fast 0 |
| `3041f06a979d434eb2a84b72abfd6410` | `4e5a6678` | pre-review 0 (COMMITS PASS 244 commits ; MASKING waivé A-U5e-31/32 ; TREE, SPARK-MODE, TESTS, TRACE, FORMAT PASS), dco 0, reqs 0, test 0 (8 suites, 0 erreur) |

**Réécriture des sujets (A-U5e-32)** : sauvegarde locale `backup/u5e-pre-reword` = `98520978` ; `git filter-branch --msg-filter` sur la 1re ligne des 3 sujets exacts (`e2b5666c~1..HEAD`, 214 commits, 0 merge) → tête réécrite `4fe0b0f56818aa909ee7f14a7a24a220edde302c` ; `git diff 98520978 4fe0b0f5` vide ; tree `d885568ddaf162370f2a4b5aaa47deb867c8ee9c` des deux côtés ; nouveaux sujets `53a698ed chore(spark): revert "…"`, `5fa19af5 chore(hooks): revert "…"`, `35b21d0c fix(argument-arena): revert "…"` ; push `--force-with-lease` vers le bare VPS seulement. Puis commits `workflow/` uniquement (`27c6dff2`, `4e5a6678`, et ce rapport) : `git diff --stat 4fe0b0f5..<tête finale> -- . ':!workflow'` vide.

## 7. Baselines (accord humain A-U5e-30, appliqué)

Appliqués tels quels (`git apply`, contenu inchangé) après le closing (cli = 65 confirmé à la preuve froide) : `557fb78b` chore(spark) — `tools/spark_mode_baseline.txt` sha256 `a03a98cff4f559be74da65d094b342a142aa1f76bd910ecb7b90bd78abb47376` ; `754b55e0` chore(proof) — `tools/proof_baseline/cli.txt` sha256 `4a35ed9c856368fe410e4e7bd524d1885c4d3fdceb2bd72b92bdc891eb1547f0`.

**Ratchet KI-052** (`closing-ratchet-ki052.diff`, −2 : `numeric_conversions.ads/.adb` désormais avec SPARK_Mode, commit b6fbe79f) :

```diff
--- a/tools/spark_mode_baseline.txt
+++ b/tools/spark_mode_baseline.txt
@@ -52,8 +52,6 @@
 libs/cli/src/aclida-cli-types-constrained-integers-internal.adb
 libs/cli/src/aclida-cli-types-constrained-modular-internal.adb
 libs/cli/src/aclida-cli-types-constrained.ads
-libs/cli/src/aclida-cli-types-numeric_conversions.adb
-libs/cli/src/aclida-cli-types-numeric_conversions.ads
 libs/cli/src/aclida-cli-validation-concrete_conditions.adb
 libs/cli/src/aclida-cli-validation-concrete_conditions.ads
 libs/cli/src/aclida-cli-validation-concrete_effects.adb
```

**Baseline de preuve de `cli`** (`closing-baseline-cli.diff`, −1 : la ligne « loop … mention Cmd » de `aclida-cli-command.adb`, corrigée par 7cf2563c ; conditionnée au closing donnant 65) :

```diff
--- a/tools/proof_baseline/cli.txt
+++ b/tools/proof_baseline/cli.txt
@@ -14,7 +14,6 @@
 cli|aclida-cli-command.adb|check|medium|precondition might fail
 cli|aclida-cli-command.adb|check|medium|precondition might fail
 cli|aclida-cli-command.adb|check|medium|precondition might fail
-cli|aclida-cli-command.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Cmd in a loop invariant]
 cli|aclida-cli-command.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Current_Id in a loop invariant]
 cli|aclida-cli-command.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Current_Id in a loop invariant]
 cli|aclida-cli-command.adb|check|medium|precondition might fail [possible fix: loop at line N should mention Current_Id in a loop invariant]
```

Worktrees auxiliaires `utf8-u5e-proof`, `utf8-u5e-e3fix`, `utf8-u5e-e5afix` et branche `backup/u5e-pre-rebase` : déjà SUPPRIMÉS (intégrés par cherry-pick), avant la reprise du 2026-12-29.

## 8. Backlog par destinataire

### U5f (tests de `libs/cli`)

- 99 unités de test sur 106 font `with String_Types` (anystrings) ; gate : 0 référence anystrings dans les tests ; enveloppes vers `Aclida_UTF8_Test_Text.To_String_Type` (supprimées par KI-051 K6) ; suite complète verte (A-U5e-1).
- `Unbounded_String` préexistant dans 4 tests : `help_configuration`, `help_facade`, `help_layout`, `help_pipeline` (interdit même en test).
- Ligne U5f/U7 de `migration-plan.md` à mettre à jour (commit docs séparé).

### U6 (docgen et exemples)

- `libs/docgen` : 7 références ; 3 lignes compile-only déjà adaptées en U5e (`aclida_docgen-command.adb:81-82`, règle 46), à migrer au fond.
- Exemples `libs/cli/examples/env_vars` et `env_mapping` : `To_String_Type` et `Code_Point_Length` (compilent via les manifestes anystrings des exemples). `validate-input.md` a `Code_Point_Length` privé : remplacé par `Wide_Wide_Strings.Decode'Length`.
- `api-i18n.md` : boucle sur `Param (Request, Index)` corrigée (6cf1c0eb).

### U7 (manifestes)

- Retirer anystrings des manifestes (`libs/cli/alire.toml:44,54`, manifestes d'exemples et de tests). Le code de `libs/cli/src` n'en dépend plus. Trois commentaires de `libs/cli/src` citent encore anystrings (§ 1). `String_Type_Info` (corps de `constrained-strings`) garde son nom (O-U5e-14).

### Track 3

| Sujet | Détail |
|---|---|
| KI-052 non posés en U5e | Corps `Hooks` (revert de 5b5e4600 : appels vers des fonctions Off et une fonction à sorties globales) ; `Validation.Concrete_Effects` (gnatprove E0003, gel des types d'effets) ; corps `Validation` (défaut GNAT A-T2-4 sur `Validate_All`, contournement possible par paquet imbriqué) ; KI-052 d'`Arguments` non vérifié. |
| `Env_Diagnostics` | Sans SPARK_Mode (A-U5e-3), avec la famille `Diagnostics` / `I18n`. |
| Borne 3× | A-U5e-10.2 : prouver que `Case_Map` + `'-'` → `'_'` préservent la bonne formation UTF-8, retirer `To_Well_Formed` de `Derive_Env_Name`, revenir à la borne exacte. |
| Capacité de la complétion (A-U5e-23) | Fait démenti : A-U5e-19 citait `Completion.Append`, or `llr_19_config.9` et `completion.ads:147-149` disent « no limit on the number of candidates ». Appelants non bornables sans garde : `completion-engine.adb:574`, `:609` (boucle sur `Get_Completion_Values` non borné), `:653`, `:802`, `:862` (concaténations directes de `Items`). |
| Puits non bornés (A-U5e-28) | `Condition_Interface.Add` : 14 appelants (`concrete_effects.adb:522-576`, `concrete_conditions.adb:365-404`, `typed_constraints.adb:300-306`, `constrained-strings.adb:2831-2833`) qui bouclent sur un `Argument_Access_Array` de l'application. `Translator_Failure.Add_Sensitive_Value` : flux amont non bornés (`Split_Element_Texts`, `Limit => Positive'Last`, `root_command.adb:4717` ; `Bind_Source_Elements`, `:6552`/`:6563` ; `Default_Count` redéfinissable). Puits de Diagnostics (D3) : `Append` `:296`, `Append_New` `:299`, `Record_Reported` `:331`, spans `:130`, aides `:144/147`, notes `:149/152`, différés `:183/190`, highlights `:172`, masqués `:140`. Aussi : `Make_Dump_Input` a un `raise` dans sa `Pre` (`:501`, échec de `Pre` nommé). |
| Concaténations non bornées | Concaténations de 3 à 7 textes de l'appelant (> 2 Gio) dans `*_Raised_Message`, `Register_Shortcut_Provider`, `Names` : signalées en R3 et R4, jamais tranchées ; non traitées en U5e. |
| Étude « collections non bornées » | Voir ci-dessous. |
| Métadonnées 1024 en tête (A-U5e-25) | Tableau privé borné `Metadata_Table` (`root_command.ads:2687`, `Max_Metadata` = `Max_Dump_Metadata` = 1024). Piège de nom : `Aclida_Cli_Config.Max_Metadata` (16) alimente un autre stockage (`Context.Max_Metadata`). Passage en `Unbounded_Vectors` : une unité, risque faible, sans effet sur la réserve. |
| Défaut latent non vérifié | Les contrôles préfixe et suffixe de `Constrained.Strings` : corrigés en E4c (a857b8cf) ; plus à vérifier sauf valeurs non ASCII exotiques. |

**Étude « collections non bornées »** (`workflow/utf8-u5e/study-unbounded-collections.md`, 99 lignes, lu à 8cb36e5f, rien modifié). Résumé : quatre groupes. (1) Registre et handlers (`Command_Id`, `Max_Subcommands`, `Handler_Vector`, `Middleware_Vector`, `Hook_Vectors`, `Command_Path`, `Max_Aliases`, `Max_Exit_Codes`) : le registre de commandes est déjà non borné, restent handlers, middleware, hooks et `Pre` de capacité. (2) Tables par commande (`Short_Aliases`, `Values`, `Extended_Option_Vector`, `Definition_List`) : mécanique identique, un lot. (3) Config et erreurs (`Error_Log`, `Suggestion_Storage`, `Validator_Array`, `Param_Cells`, `Max_Authors`) : petites tables. (4) Métadonnées du root, la plus simple. Ordre conseillé : métadonnées et vecteurs de structure connue ; handlers, middleware, hooks (ouvre la suppression de la réserve des commandes intégrées, de `Has_Shortcut_Command_Capacity` et de leurs `Pre`) ; tables par commande ; `Command_Id` seulement ensuite, avec KI-045 et Track 3. Ne peuvent raisonnablement pas être non bornés : `Command_Id` (sous-type d'index), `Max_Path_Depth` (récursion), `MAX_ARGUMENTS` de l'arène (AoRTE du lexer), `Max_Suggestion_Input_Length` (coût de calcul), tableaux locaux dimensionnés par `Max_Custom_Args`. Risque transversal : `Storage_Error` non prouvable (même hypothèse que les vecteurs non bornés existants), `Pre Count < Count_Type'Last`, impact de preuve sur `libs/cli` (KI-039). Non vérifié : SPARK_Mode de la plupart des unités, valeur de `Max_Subcommands`, bornage de `String_Vectors`, usages de `Max_*` dans les tests. Les tables d'alias (64) et la consigne humaine A-U5e-24 (« passer tous les éléments bornés en non bornés ») sont à intégrer à l'étude ; destinataire : lot dédié avant ou avec KI-045 et Track 3.

### Traçabilité

Aucune clause de LLR supprimée. Clauses ajoutées : 25 (llr_1 `.67` à `.69`, llr_7 `.21`, llr_9 `.40` à `.42`, llr_12 `.34`/`.35`, llr_14 `.5`, llr_17 `.52`, llr_20_shell `.63` à `.70`, llr_21 `.30` à `.35`), plus `llr_11_constrained_enumerations.9/.10`, `llr_20_shell.71`, `llr_21.49` à `.52`, `llr_1_cmd.76` à `.79`, `llr_20_shell.84/.87` après la correction. `llr_14_doc_facts.3` a été MODIFIÉE (« sans borne » → « jusqu'au budget `Max_Doc_Facts` »). 35 tests retaggés. Le consensus de ces ajouts est celui de la règle 28 (revue Astra clause par clause, 7/7 corrigés au dernier tour, 0 finding). Plusieurs tests de capacité de handlers restent `covers none` avec raison écrite.

### Limites déclarées

- `Pre` de `Register_Catalog_Aliases` SUR-ESTIMÉE (un `'Reduce` imbriqué fait planter GNAT) : exacte avec le catalogue actuel mais refuse des appels légitimes (pwsh absent et 61 à 63 alias : une place suffit, la `Pre` en exige 4). Seul appelant : `aclida_completion_tests.adb:3708`.
- Refus de capacité des handlers non constructible avec la configuration par défaut (`Max_Handlers` 256 = `Max_Commands` 256 : à plein, un appel est un remplacement) ; atteignable si les deux sont configurés différemment ; risque de couverture de la clause `C < Max` jamais fausse, à surveiller au VPS.
- `Load` renvoie au plus 4096 entrées brutes (doublons compris) ; les doublons sont ensuite supprimés, première gagnante.
- Réserve conservative des commandes intégrées : `help`, `version`, `completion` gardent leurs places même quand ils ne sont pas installables maintenant ; la complétion désactivée après le premier `Run` ne rend pas la réserve exacte (clauses llr_1_cmd.77 corrigées en conséquence).
- Aucune libération des handles de `Root` avant KI-051 K8 (tests de capacité qui fuient, commentaire).

### Outillage

- Contrôle COMMITS de `tools/pre_review.sh` : accepter `revert` (ou un sujet de revert conforme, ex. `<type>(<portée>): revert "…"`) ; documenter que la catégorie COMMITS n'est PAS waivable par `PRE_REVIEW_ALLOW` (seul MASKING l'est, `tools/pre_review.sh:25`). Origine : A-U5e-32 (3 sujets `Revert "…"` réécrits par `filter-branch --msg-filter`, arbres identiques).
- `prove-diff-<crate>` d'un run qui ne relance pas `prove` lit la dernière capture du slug, y compris celle du step `flow` (« capture invocation differs … FIXED not reported ») : le verdict n'est alors pas un verdict de preuve. Documenter, ou faire échouer `prove-diff` quand le mode de la capture diffère de celui de la baseline.

### KI-052

Ratchet à 79 entrées au rebase (77 omissions mesurées, 2 FIXED : `numeric_conversions.ads/.adb`) ; 77 restent après application du diff § 7. Fichiers non posés en U5e : voir « KI-052 non posés » ci-dessus (Hooks, `Concrete_Effects`, corps `Validation`, `Env_Diagnostics`, famille Diagnostics/I18n) ainsi que les unités déjà listées au ratchet (`constrained-*`, `validation-concrete_conditions`, etc., inchangées).
