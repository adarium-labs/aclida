# utf8-u5b — rapport (en cours)

## a. Commits
(à remplir)

## b. Gate de clôture (étape → RC → SHA testé)
(à remplir)

## c. Décisions prises sans l'humain
| Id | Décision | Revue Codex |
|----|----------|-------------|
| O-U5b-1 | Adaptations MÉCANIQUES dans help/completion/serialization, root_command, exemples, docgen, tests, imposées par les profils changés (redéfinitions completion-shells-registry.adb:44 incluses) ; Short_Name et lignes U5c exclus | Astra ffb0372b (consensus) + autorisation parent 2026-12-15 |
| O-U5b-2 | Records publics porteurs de texte → privés + constructeurs + accesseurs `UTF_8_String` (ADR-0045 A9, § 3 l. 216-220) ; `Stored_Value` déjà privé : migrer `Text`/`Make`, `Raw` préservé à l'octet | Astra ffb0372b (consensus après correction : ma position initiale « composant Stored_String visible » est illégale, `Aclida.UTF_8_Storage` étant enfant privé) |
| O-U5b-3 | Collections publiques de chaînes → type collection privé à `Element` UTF-8 ; `Aclida.Containers.String_Vectors` pour les résultats de taille connue | Astra ffb0372b (consensus) |
| O-U5b-4 | Constructeurs `Wide_Wide_String` gardés (frontière littéraux), `Hint`/`Delimiters` en texte UTF-8, test d'un délimiteur multi-octet ; sous-types `Declarable_Name`, `Failure_Text`, `Reported_Key` rebasés sur `UTF_8_String`, prédicats métier gardés | Astra ffb0372b (consensus) |
| O-U5b-6 | API de S2d classée conséquence d'A9 (record privé ⇒ constructeurs, accesseurs, emplacement) : enfant public `Prerequisites.Vectors`, `"="` = `Prerequisites_Equal` (préexistant), `Require_Unregistered_Predicate` (remplace l'agrégat `No_Handle`), `Satisfied/Failed/Raised_Evaluation`, accesseurs `<Champ>_Of` | Terra 16c09134 (consensus, SHIPS r1) |
| O-U5b-7 | `Consistent_Occurrence` (prédicat public, utilisé dans la Pre publique de `Context.Record_Occurrence`) : paramètre `Value` gardé, type `String_Type` → `UTF_8_String` seulement (et non `Value_Length : Natural`) | Terra 92beafb7 F3 (« conséquence mécanique, hors surface annoncée ») ; correction = changement de type décidé par ADR-0045 |
| O-U5b-8 | `Aclida.CLI.Env_Reader` (private package, env_reader.ads:27) : `Raw_Reading` gagne `Text_Length`/`Text` pour transmettre le texte réparé typé à root_command sans conversion non prouvée ; extension interne, pas d'API publique | Terra f960c0d1 (consensus, S1a-2 r1) |
| O-U5b-9 | Correction AoRTE du débordement (texte réparé jusqu'à 3 × Argv_Limit = 2 147 483 583 > Substitution.MAX = 715 827 882 ; témoin 238 609 295 octets 0xFF, atteignable par argv, environnement et fournisseurs) : parcours PRIVÉ du texte bien formé dans libs/cli ; `Value_Slices` et `Lexed_Text` acceptent jusqu'à `Conversion.MAX_INPUT_LENGTH`, sans `Scalar_Count`/`Octets_Before` de common sur le texte réparé ; comportement, API et libs/common inchangés | Astra 3623667b (consensus) ; Terra f960c0d1 P2 |
| O-U5b-10 | `Extended_Option` (S2c) : record PUBLIC conservé ; ses 4 textes (`Long_Name`, `Default_Value`, `Description`, `Deprecated_Msg`) et ses 2 collections d'alias regroupés dans un composant de type PRIVÉ (défini en partie privée) avec accesseurs UTF-8 ; `Short_Name : Character_Type` et `Get_Short` inchangés (gel U5c) ; état d'exécution accessible. Affine O-U5b-2 pour ce record : A9 satisfait (aucun texte visible), ~45 sélections au lieu de ~30 sites externes + tests d'états invalides perdus | Astra d9b2c4a1 (consensus) |
| A-U5b-11 | Forme `Option_Text` (paquet imbriqué visible, type privé, imposée par les règles de gel d'Ada) ; mise à jour de baseline refusée, correction de preuve exigée | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r1 S2c `7e2d671d` (point 4 : conséquence d'A9) |
| A-U5b-12 | Débordement `Name'First + 2` de `Matches_Negated` corrigé par court-circuit sur la longueur (pas de garde défensive) | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r1/r2 S2c (sémantique de `Matches_Negated` équivalente) |
| A-U5b-13 | Noms d'Arguments migrés en UTF-8 dès S1b-1 (`Get_Name`, `Get_Long_Name`, `Get_Display_Name`, `Declarable_Name`, `New_Flag`, `Create_Selector`), ponts U5a retirés | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r2 `20c3cd69` (F2 corrigé, changements mécaniques) |
| O-U5b-14 | `Resolution_Result` (command.ads:651) reste PUBLIC ; seul `Error_Name` passe dans un composant de type privé (précédent O-U5b-10) ; 85 lectures externes des autres champs intactes. Typage du nom issu de l'AST : question humaine Q-U5b-15 (défaut : octets exacts gardés en interne, sans accesseur, jusqu'à U5c) | Astra 94164fb1 (consensus) |
| O-U5b-15 | Wrappers publics `Root_Command.New_Root_Command` (ads:180) et `Find_Subcommand` ×2 (ads:1255, 1265) en `UTF_8_String` : propagation mécanique du profil de `Command` (précédent S1b-1) | Terra d5c12308 (consensus) |
| O-U5b-17 | Extension d'O-U5b-15 (A-U5b-19) : `Root_Command.Add_Exit_Code` ×4 (ads:1596, 1603, 1613, 1620) et tout wrapper public de `Root_Command` qui transmet un texte à `Command` sans le transformer suivent le type de l'appelé (liste exhaustive au rapport de S3) | règle Terra d5c12308 appliquée (pas de nouvel avis) |
| O-U5b-16 | Garde `Is_Well_Formed` dans completion-engine refusée (défensive) ; recherche par octets dans un enfant PRIVÉ d'`Aclida.CLI` partagé par `Command` et `Completion.Engine` ; mot de complétion non converti | Terra d5c12308 + Astra e022ae69 (consensus) |
| A-U5b-23/24/25 | Conversions totales par `Text_Seam.Message_Text` (précédent Numeric.Image / S2b-3) au lieu de `To_UTF_8_Text` ; `Type_Info` public + composant privé `Type_Info_Text` ; contraintes chaîne en `Stored_String` ; records déclaratifs privés (`Make_*`, `*_Of`, `Value_Texts`) | SANS avis Codex préalable (par précédent) ; validées a posteriori par Terra r1 S1b-2a `6564debc` (points 1, 2, 4 : couverts, chemin total sans précondition non établie, octets identiques) |
| O-U5b-18 | `Category_Description` (révision de A-U5b-25 pour ce record) : record public, vue complète avant `Category_Access`, textes dans un composant de type privé (limitation GNATprove `unsupported-type-inv-access-type`) ; identité d'accès préservée | Astra 43ae1e5a (consensus) |
| A-U5b-16 | `Unknown_Command_Name` (type privé visible sans opération) accepté ; suppression publique d'`Exit_Code_Vectors` (A9) | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r1 S3 `f51a469a` (point 1 : « couverts par ADR-0045/A9 et A-U5b-14/16/19 ») |
| A-U5b-17 | Alias courts d'option = vecteur privé de `Character_Type`, profils inchangés (gel U5c) | SANS avis Codex préalable (écart de méthode) ; vérifiée par Terra r1/r2 S3 (`f51a469a` a relevé l'écart du code, `26dadf07` a confirmé la correction) |
| A-U5b-20 | Correction de preuve S3 exigée (baseline et retour du lookup dans command.adb refusés) | SANS avis Codex préalable ; la suite a été classée par Terra `3a6675ef` (déplacement d'obligations → Q-U5b-22) |
| O-U5b-19 | `To_UTF_8 (From_Env.Path)` directs de `aclida_completion_tests.adb:4123,4133` (octets mal formés injectés l.4110-4111, conversion non totale) : PRÉEXISTANTS (d72f5ee3, avant 9c53ef20), non touchés par U5b → backlog, pas de correction dans U5b ; l.4158/4167 sans défaut | Terra 555e4304 (classification aveugle) + orchestrateur (consensus) |
| O-U5b-20 | Forme de S4 (s4-design.md) : `Execution_Context`/`Execution_State` restent publics, textes dans des composants privés (`Stored_String`) + accesseurs UTF-8 (écriture préservée) ; `Metadata_Entry` privée ; `Prerequisite_State.Failure_Message` masqué, non borné ; `Option_Result` : `Value_Text`/`Get_Value` seulement ; troncature A-U5b-2 au plus long préfixe UTF-8 complet ; découpage S4a..S4d | Astra 70af048e + plan S4 + ADR-0045 A9 ; ÉCART DE MÉTHODE : ma position a été formée APRÈS lecture de l'avis Astra (comparaison non aveugle) ; acceptée sur le fond par le parent (couverte par le plan S4 + A9) |
| O-U5b-21 | Q-U5b-31 : preuve de la troncature (A-U5b-2) par lemmes privés `Ghost => Static` (unité `Aclida.CLI.Failure_Cut`, 053a1bf7), aucune `Assertion_Policy` ; appels ghost dans `Cut`/`Kept_Octets` conformes | Astra 871c481a (aveugle) + ma position écrite avant ; parent : accepté avec condition, vérifiée par Terra 5740b8f9 (compilation -gnata dev/release, aucune valeur non fantôme Static, Post/prédicats contrôlés) |
| O-U5b-22 | Q-U5b-32 : Post de présence de `Set_Metadata` par voie interne à libs/cli : comparateur privé `Left = Right or else Simple_Lower (Left) = Simple_Lower (Right)`, clé repliée non stockée, recherche = premier indice ; libs/common intact | Astra 265feb34 (aveugle) + ma position écrite avant ; parent : accepté (revue r3 : relation identique sur « Été »/« été », coût raisonnable) |
| O-U5b-23 | Q-U5b-34 (S4d-2, 51 step limits) : `Failure_Text`/`Reported_Key` RESTENT sous-types publics de `UTF_8_String` (prédicat de longueur) ; seul le PORTEUR du champ est privé, dans une petite unité privée (Stored_String, défaut vide, lecture 'First = 1 et longueur exacte, écriture/ajout à contrats de contenu) ; Post publique de `Bounded_Failure_Text` = A-U5b-2 complète (cas tronqué compris), exprimée sans nommer Failure_Cut ; `Cut` gagne `'First = 1` ; débordements Find / Append_Reported_Key réordonnés ; options tampon 64 Kio et baseline rejetées ; repli : compteur d'octets + invariant | Astra 2f925524 (aveugle) + ma position écrite avant (notes.md 7ede6c7a) |
| O-U5b-24 | Forme de S5 (s5-design.md) : profils UTF-8, textes stockés privés ; `Typed_Rule` : textes Id/Message dans un composant privé + `Id_Of`/`Message_Of` (patron Category_Description, A9) ; `Value_Vectors` vecteur UTF-8 privé ; découpage par familles S5a..S5e. Arbitrages capacités (Is_Truncated) et suppression de `Get_Referenced_Arguments` → Q-U5b-35 (humain) | Astra a657bc63 (aveugle) + ma position écrite avant (de43c096) |
| O-U5b-26 | Forme de A-U5b-35.1 (S5e) : compteurs publics existants `Validator_Count`/`Error_Count` (Post ≤ capacité) ; constructeurs Post compteur = 0 ; `Add_String_Validator` ×3 Pre `< Max_Chain_Validators` ; `Add_Error` ×2 Pre `< Max_Errors` ; `Add_Result` Pre `Is_Success or else < Max_Errors` ; `Is_Truncated` de la chaîne supprimé ; collecte interne de Validate_All garde `Is_Truncated` ; `Add_Arity_Result` propage la Pre | Astra f8af1669 (aveugle) + ma position écrite avant |
| O-U5b-27 | Traçabilité S6 : `Aclida.CLI.Value_Vectors` → nouvelle clause LLR sous hlr_3_cli_validation.6, bornée aux listes UTF-8 ordonnées des descriptions One_Of/Not_One_Of ; `Prerequisites.Vectors` → implemented_by de llr_2_cmd_prerequisites.8 ; pas d'HLR/CONOPS | exploration 6bae54db + Terra 111fa71e (aveugle) + ma position écrite avant |
| O-U5b-28 | `Root_Command.Set_Epilogue`/`Set_Metadata` (String_Type) stockent directement (pas de transmission à Command) → hors O-U5b-17, périmètre U5e (backlog) ; llr_7 reformulée sans identité de type ; llr_17:441 (API inexistante avant le lot) → backlog | Terra 111fa71e (aveugle) + ma position écrite avant |
| O-U5b-29 | Q-U5b-46 (2) : llr_8_parse.70 décrit un comportement observable (octets bruts de la tranche d'origine) vérifié par les 5 tests Test_Text_Bridge_* → ajouter `test` à sa méthode (proof + test) ; commentaires des tests : clause d'origine reçue seulement | Terra f98638e0 (aveugle) + ma position écrite avant |
| O-U5b-5 | Ordre : S2 → S1b → S1a → S3 → S4 → S5 → S6 → S7 ; rechiffrage après S2 | planification (orchestrateur), Astra : ordre feuilles d'abord, convergent |

## Changements d'API publique (synthèse)
- `Aclida.CLI.Command.Options` : `Option_Alias_Vector` et `Option_Alias_Vectors` SUPPRIMÉS (publics). Justification
  ADR-0045 A9 : les alias longs d'`Extended_Option` étaient des composants publics `String_Type` ; ils passent dans
  le composant privé `Option_Text` (O-U5b-10), lus par `Long_Alias` / `Long_Alias_Count` / `Short_Alias_Count`
  (ajoutés). Classé conséquence d'A9 par Terra r1 S2c (point 4).
- `Extended_Option` : `Long_Name`, `Default_Value`, `Description`, `Deprecated_Msg`, `Short_Aliases`, `Long_Aliases`
  remplacés par `Texts : Option_Text.Texts` (privé) ; `Short_Name`, `Get_Short` et l'état d'exécution inchangés.
- `Value_Vector` : éléments `String_Type` → `Option_Values.Stored_Value` (O-U5b-3).
- `Has_Long` : désormais à corps (accesseur).
- Prérequis (S2d, O-U5b-6), primitives d'`Abstract_Argument` (S1a-2, A-U5b-1), noms d'Arguments (S1b-1, A-U5b-13),
  `Consistent_Occurrence` (O-U5b-7) : `String_Type` → `UTF_8_String`.
- `Aclida.CLI.Command` (S3) : getters, `Make_*`, `Add_Alias`, `Set_Long_Description`, `Set_Deprecated`,
  `Matches_Name`, `Find_Subcommand`, `Resolution_Error_Result`, `Resolve_Arguments` en UTF-8 ; `command.ads:55`
  `private with String_Types` (dépendance publique retirée, Terra r2 : admissible) ;
  `Root_Command` : `New_Root_Command`, `Find_Subcommand` ×2, `Add_Exit_Code` ×4 en UTF-8 (O-U5b-15/17) ; `Exit_Code_Entry` rendu privé (accesseurs `Entry_Code`, `Entry_Description`,
  `Entry_From_Style`, `Make_Exit_Code_Entry`) ; instance publique `Exit_Code_Vectors` SUPPRIMÉE (conséquence A9, aucun
  usage hors command.ads, A-U5b-16) ; `Alias_Vector` → `Aclida.Containers.String_Vectors.Vector` (O-U5b-3) ;
  `Unknown_Command_Name` (type privé visible, sans opération, composant `Error_Name`, O-U5b-14 / A-U5b-16) :
  ACCÈS DIRECT à `Resolution_Result.Error_Name` RETIRÉ jusqu'à U5c (décision humaine A-U5b-15).
- `Aclida.CLI.Arguments` (S1b-2a, 2e748731) : `Category_Description` perd ses champs `Name`/`Description` au
  profit de `Texts : Category_Text.Texts` (privé) + `Make_Category`, `Name_Of`, `Description_Of` ; `Allowed_Value_Detail`
  et `Enumeration_Value_Info` privés dans `Value_Texts` (`Make_*`, `*_Of`, égalités) ; `Type_Info` : 9 champs texte →
  `Texts : Type_Info_Text.Texts` ; getters/setters Description, Group_ID, Deprecation_Message, Default_Hint, Env_Name,
  Delimiters, `Hint`/`Delimiter_String`, `Split_Option_Value`, `New_Flag`, `Create_Selector.Description` en UTF-8.
  Comportement : une description aux octets mal formés est désormais REFUSÉE par le prédicat `UTF_8_String`
  (`Set_Description`), elle n'est plus réparée en U+FFFD à l'affichage (Terra r1 : conséquence légitime de l'ADR-0045).
- `Aclida.CLI.Arguments` (S1b-2b, 5b116da1) : `String_Type_Vectors` et `String_Type_Array` SUPPRIMÉS (O-U5b-3) ;
  `Text_Lists` ajouté ; `Get_Values`, `Get_Completion_Values`, `Get_Accepted_Values`, `Split_Option_Value`,
  `Make_Enumeration_Value_Info`/`Aliases_Of` en `Aclida.Containers.String_Vectors.Vector` ;
  `Command.Serialization.Set_Authors`, `Root_Command.Set_Authors`/`Get_Authors`/`Should_Early_Exit`,
  `Completion.Engine.Generate_Completions` : vecteur UTF-8 ; `Environment.Decode_Multi_Value` → type local
  `Environment.String_Type_Vectors` (A-U5b-27). Liste vérifiée exhaustive par Terra r1 S1b-2b `d1546250`.
- `Aclida.CLI.Context` (S4a, f1146a85) : `Get_Command_Name`/`Set_Command_Name`, `Get_Value (Option_Result)` en UTF-8 ;
  `Execution_Context.Command_Name` dans le type privé `Command_Name_Text` ; `Option_Result.Value_Text` privé (O-U5b-20).
- `Aclida.CLI.Context` (S4b, cc90debf + correctif) : `Metadata_Entry`, `Metadata_Vector`, `Metadata_Vectors` SUPPRIMÉS
  (A-U5b-30.A) ; `Execution_Context.Metadata` → `Metadata_Store` privé ; `Set/Get/Has_Metadata` en UTF-8 ;
  `Set_Metadata` reçoit la Pre `Has_Metadata (Ctx, Key) or else Metadata_Count (Ctx) < Max_Metadata` et
  `Metadata_Count` est AJOUTÉE (A-U5b-30.B : plus de perte silencieuse au-delà de la capacité).
- `Aclida.CLI.Context` (S4c, f09f5990) : `Prerequisite_State.Failure_Message` → type privé `Prerequisite_Failure_Text` ;
  `Get_/Set_Prerequisite_Failure_Message` AJOUTÉS (UTF-8, sans borne) ; `Mode`, `Last_Index`, `Failed` inchangés.
- `Aclida.CLI.Context` (S4d, 053a1bf7, 72f5b85f, b178d279) : `Failure_Text`/`Reported_Key` sous-types publics de
  `UTF_8_String` (≤ 65 536 / 262 144 octets) ; `TRUNCATION_MARKER` UTF-8 ; `Bounded_Failure_Text (UTF_8_String)` Pre
  'First = 1, Post 'First = 1, ≤ MAX, `Is_Prescribed_Cut` (ghost public à Post complète A-U5b-2) ; AJOUTÉS
  `Is_Prescribed_Cut`, `Failure_Text_Of`, `Reported_Key_Of`, `Empty_Failure_Text`, `Empty_Reported_Key`, types privés
  `Stored_*` ; `Execution_State.Error_Msg`, `Last_Error_Msg`, `Later_Error_Msg`, `Reported_Texts` → `Stored_*` privés ;
  `Get_Error_Message`/`Get_Last_Error_Message` → UTF-8. (Q-U5b-41 peut regrouper 4 champs.)
- `Aclida.CLI.Validation.Descriptions` (S5a, 2b41ecf1) : constructeurs et callbacks de `Walk` en UTF-8 ; `Value_Vectors`
  privé (Empty_Vector, Length, Is_Empty, Element, Append ; Q-U5b-39 sur les opérations retirées).
- Décidés, à appliquer : A-U5b-33 (Normalized_Key, Q-U5b-37 ouverte), A-U5b-35.1 (Pre de capacité de Validation,
  O-U5b-26), A-U5b-35.2 (Get_Referenced_Arguments gardé, vecteur UTF-8 ordonné).
- `Aclida.CLI.Validation` (S5b, d01f8b39) : `Argument_Value_Function` (Condition/Effect_Interface) et formel générique
  `Image` de Typed_Constraints en UTF-8 ; instances integers/modular/enumerations/floats/fixed_point migrées.
- `Aclida.CLI.Validation` (S5c, 52bb69ce, e1aeeca9) : `To_String` (conditions et effets), `Get_Primary_Option_Name`,
  `Rule_Text`, `Fail_With_Message` (effets + façade `Validation.Constraints`) en UTF-8 ; `Get_Referenced_Arguments` :
  `String_Type_Array` → `Text_Vectors.Vector` UTF-8 ordonné, nom conservé (A-U5b-35.2) ; `Fail_Effect.Custom_Message`,
  `Expected`, `Pattern`, `Char_Set` privés (Stored_String).
- Décidés, à appliquer : A-U5b-37 (S4b : commentaire de spec, pas de Normalized_Key), A-U5b-39 (Value_Vectors surface
  complète), A-U5b-41 (4 champs de déduplication dans un composant privé à invariant).
- `Aclida.CLI.Context` (S4d A-U5b-41, 14769f76) : `Execution_State.Error_Msg`, `Later_Error_Msg`, `Later_Truncated`,
  `Reported_Texts` → un champ `Failure : Failure_Record` (privé, invariant de borne de la clé de déduplication, unité
  privée `Aclida.CLI.Failure_Messages`) ; AJOUTÉS `Empty_Failure_Record`, `First_Failure_Text`, `Later_Failure_Text`,
  `Is_Later_Truncated`, `Dedupe_Key`, `Set_First_Failure`, `Add_Failure_Text`, `Clear_Failure_Record` ; RETIRÉS
  `Stored_Reported_Key`, `Empty_Reported_Key`, `Reported_Key_Of` ; magasin de métadonnées délégué à l'unité privée
  `Aclida.CLI.Metadata_Table` (contrats publics des métadonnées inchangés). Capacité perdue décidée (A-U5b-41) :
  réaffectation isolée d'un des 4 champs.
- Décidés, à appliquer : A-U5b-42 (Value_Vectors sous-ensemble prouvable), A-U5b-40 (deux collectes internes).
- Décidés, à appliquer : A-U5b-44 (Value_Vectors : fonction ghost publique de position), A-U5b-45 (procédure
  publique AJOUTÉE `Validation.Mark_Truncated (A)`).
- `Aclida.CLI.Value_Vectors` (S5a, bc1ce6ad, 19b9f564) : unité PUBLIQUE nouvelle (A-U5b-42) ; fonction ghost publique
  `Position_Index` AJOUTÉE (A-U5b-44) ; contrats de navigation, Find (première occurrence), Replace_Element, « & ».
- `Aclida.CLI.Validation` (S5e, 284d4b76 + correctif) : tout en UTF-8 ; Pre de capacité (O-U5b-26) ; `Is_Truncated`
  de la chaîne SUPPRIMÉ ; `Mark_Truncated` AJOUTÉE (A-U5b-45) ; COMPORTEMENT (A-U5b-48, révise A-U5b-47, 424019a5) :
  chaque message coupé à l'insertion au plus long préfixe UTF-8 complet + marqueur (Failure_Cut), borne 65 536, sans
  Pre de longueur ; AJOUTÉS : constantes `MAX_ERROR_MESSAGE`, `TRUNCATION_MARKER`, ghost `Stored_Message`,
  `Is_Cut_Message`, `Errors_Preserved` (+ lemmes Static) ; `Get_All_Errors` Post 'First = 1 (prouvé, SPARK On).
- Docs (S6b, 713a281e) : README, docs/guide, docs/architecture alignés ; docs/tech-specs inchangés.
- `Aclida.Errors.Make_Error` (libs/common, A-U5b-50) : Post AJOUTÉE `Message (Make_Error'Result) = <argument>`
  (renforcement, hors périmètre initial du lot, décision humaine).
- (à compléter à chaque sous-lot)

## Hors périmètre
Fichiers hors des 34 unités touchés (adaptations mécaniques autorisées par le parent, 2026-12-15) :
| Fichier | Raison |
|---------|--------|
| libs/cli/src/aclida-cli-env_reader.ad? | S1a-2 : texte réparé typé transmis (O-U5b-8, unité privée) |
| libs/cli/src/aclida-cli-completion-shells-registry.adb, help-builder.adb, command-serialization.adb | S1a-2 : redéfinitions et conversions aux frontières (profils changés) |
| libs/cli/src/aclida-cli-commands-root_command.adb | S2b-2, S2b-3, S1a-1, S1a-2 : pont Value_Slices et sites qu'il alimente (A-U5b-5), liaison fournisseurs (A-U5b-6.2) |
| libs/cli/src/aclida-cli-execution.adb | S2d : une conversion `To_String_Type` au site d'appel (accesseur UTF-8) |
| libs/cli/src/aclida-cli-command-serialization.adb | S2d : lecture par accesseurs (record privé) |
| libs/cli/tests/src/aclida_command_serialization_aclida2_tests.adb, aclida_i18n_tests.adb, aclida_middleware_outcome_tests.adb | S2d : constructeurs/accesseurs à la place des agrégats/composants |
| libs/cli/examples/{prerequisites,doc_producer_demo,showcase_app} | S2d : constructeurs à la place des agrégats |

## d. Exemptions et baselines
- Aucune exemption.
- Baseline (décision humaine A-U5b-22, 2026-12-18), pour le SEUL déplacement d'obligations vers
  `Aclida.CLI.Command_Lookup` : à la clôture, commit dédié `gmake prove-baseline-update`, diff montré au parent
  avant commit. Retirer les 3 lignes FIXED (`aclida-cli-command.adb` ×2 « loop invariant » Current_Id/Sub_Id,
  `aclida-cli-command.ads` « Make_Topic ») et ajouter les 2 lignes `aclida-cli-command_lookup.adb` « precondition might
  fail ». cli.txt passe de 112 à 111 lignes.
- Décision humaine A-U5b-10 (2026-12-17) : politique d'assertions locale de `Aclida.CLI.Value_Slices`
  (`Ghost`/`Post`/`Loop_Invariant => Ignore`, value_slices.ads:41, value_slices.adb:13, lemmes) ; contrats prouvés,
  non vérifiés à l'exécution ; le reste de libs/cli garde `-gnata`.

## e. Backlog et reports
- Vers U5c (A-U5b-6.1) : prouver le lien entre la tranche typée du pont `Value_Slices` et la valeur de l'AST
  (contrats de position du lexer et du parser, `Assign_Locations`) ; retirer la précondition testée et le pont.

- Terra r4 S2b-3 (P2, non bloquant) : les 4 tests `Test_Implicit_Bridge_*` n'assertent pas le brut exact de
  l'implicite.

- Vers U7 (A-U5b-10) : règle proposée pour l'ADR-0046 (ou amendement) sur les pragmas `Assertion_Policy … Ignore`
  locaux d'unités SPARK prouvées, avec régularisation de libs/common/src/aclida-os_ingress_decoding.ads:44.

- Vers U5c/U5e : root_command.adb ~712, `Winner_Tokens` des raccourcis (antérieur au lot, ec1ac17a) convertit par
  `Text_Seam.To_UTF_8_Text` sans borne établie (AoRTE).
- Backlog outillage/preuve : `Run_With_Limit` / `Internal.Run_With_Limit` n'expriment pas `Limit <=
  Substitution.MAX_INPUT_LENGTH` en précondition (appels actuels conformes).

- Backlog outillage (parent, 2026-12-17) : (1) tools/remote_gate.sh:690 plante sur un `.meta` vide au lieu de
  marquer l'étape en échec ; (2) la rétention des archives de preuve met à la corbeille sans jamais la vider, donc
  l'espace n'est pas libéré (cause du disque plein du VPS le 2026-12-17).

- Vers U5c (A-U5b-15, humain) : typer en UTF-8 le nom de commande inconnu issu de l'AST
  (`Resolution_Result.Error_Name`, type `Unknown_Command_Name`, octets exacts aujourd'hui) et ajouter son accesseur
  UTF-8 public.

- Vers Track 3 (preuve), A-U5b-22 : risque non prouvé PRÉEXISTANT, les identifiants listés dans `Subcommands` ne
  sont pas prouvés valides (`Is_Tree` ne borne que les liens vers les parents). 2 obligations dans
  `aclida-cli-command_lookup.adb` (l.24 `Named_Like`, l.42 `Find_Subcommand_Text`). Pistes : invariant de type
  sur `Command_Registry`, ou `Is_Tree` étendu aux enfants.

- Vers le lot propriétaire des tests de chemins d'installation / environnement brut (O-U5b-19, P1 historique de
  test) : `aclida_completion_tests.adb:4123,4133` convertissent un `String_Type` chargé d'octets mal formés par
  `To_UTF_8` direct (non total) ; passer par un chemin total ou des littéraux UTF-8.

- Vers libs/common (A-U5b-37) : `Aclida.UTF_8.Case_Mapping.Simple_Lower` sans Post de bien-formation UTF-8 ni
  d'idempotence ; les ajouter (preuve du corps) permettrait une clé normalisée publique (A-U5b-33 abandonnée).
- Vers un lot ultérieur (S5c) : rendus internes `Render_Text` des effets encore en `String_Type` (profils publics
  UTF-8 ; `Message_Text_Of` à la sortie).

- Vers U5e (O-U5b-28) : `Root_Command.Set_Epilogue` et `Set_Metadata` (magasin `Root.Metadata_Map`) encore en String_Type.
- Hors lot (O-U5b-28) : requirements/llr/llr_17_env.yaml:441 cite `Set_Option_Category_Description`, inexistant avant U5b.

- Vers U5c (A-U5b-45) : `Aclida.CLI.Types.Validation_Failure` (types.ads:76) encore en String_Type.

## Nouveaux msgid .pot (verbatim)
(à remplir)
