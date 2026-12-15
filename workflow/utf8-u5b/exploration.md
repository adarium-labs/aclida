# Lot U5b — exploration (lecture seule)

Base : `86640c81` (branche `feat/utf8-u5b-arguments-command`). Aucun build, test, preuve ni édition de source.
Sources lues : `workflow/utf8-string-type/migration-plan.md` (§1 principes l.12-31 ; ligne U5b l.47 ; §c/§e),
`workflow/utf8-u5a/report.md` (§ a-f, « Vers U5b » l.202-209, « Ponts transitoires » l.149-163), ADR-0045 (non relu
en détail, cité par les rapports), `libs/cli/src`, `libs/common/src`, `libs/cli/tests/src`, `requirements/`,
`tools/proof_baseline/cli.txt`. Comptes via `grep -c` sur les fichiers ; lignes citées par `awk`/`grep -n`.

Compte du périmètre : **34 fichiers** (confirmé) = `arguments*` 3 (`.ads`, `.adb`, `arguments-handle.ads`) + 12
(`command.ad?` 2, `command-options.ad?` 2, `context*` 4 dont `context-observation.ad?` 2, `prerequisites*` 4 dont
`prerequisites-predicates.ad?` 2) + `validation*` 19 (`validation.ad?` 2, `concrete_conditions` 2,
`concrete_effects` 2, `condition_interface` 2, `constraints.ads` 1, `descriptions` 2, `effect_interface` 2,
`typed_constraints` 2, `typed_relationships` 2, `typed_rules` 2). Total des lignes : 13 597 (compte `wc -l` de l'orchestrateur).

---

## 1. Fichiers du périmètre

Colonnes : L = lignes ; SS = `String_Type` ; TSS = `To_String_Type` ; TS = `To_String` (nu) ; UNB = `Ada.Strings.Unbounded` ;
WW = `Wide_Wide` ; ANY = mentions `anystring*` (hors commentaires : voir note) ; SPARK = pragma/aspect.

| Fichier (`libs/cli/src/aclida-cli-`) | L | SS | TSS | TS | UNB | WW | ANY | SPARK_Mode |
|---|---|---|---|---|---|---|---|---|
| `arguments.ads` | 1819 | 94 | 5 | 0 | 0 | 6 | 0 | aucun aspect (défaut) |
| `arguments.adb` | 1074 | 59 | 8 | 0 | 0 | 4 | 0 | aucun (défaut) |
| `arguments-handle.ads` | 63 | 0 | 0 | 0 | 0 | 0 | 0 | Off (l.16, l.48) |
| `command.ads` | 1010 | 29 | 0 | 0 | 0 | 0 | 0 | On (`with SPARK_Mode`, l.62) |
| `command.adb` | 804 | 41 | 20 | 0 | 0 | 1 | 2 | On (l.20) |
| `command-options.ads` | 689 | 50 | 4 | 0 | 0 | 0 | 0 | On (l.62) |
| `command-options.adb` | 613 | 46 | 10 | 0 | 0 | 0 | 0 | On (l.19) |
| `context.ads` | 738 | 36 | 2 | 0 | 0 | 0 | 0 | On (l.106) ; Off l.671 |
| `context.adb` | 613 | 25 | 1 | 0 | 0 | 0 | 0 | On (l.18) ; Off l.584, 603 |
| `context-observation.ads` | 79 | 0 | 0 | 0 | 0 | 0 | 0 | On |
| `context-observation.adb` | 22 | 0 | 0 | 0 | 0 | 0 | 0 | On |
| `prerequisites.ads` | 182 | 20 | 0 | 0 | 0 | 0 | 0 | On (l.36) |
| `prerequisites.adb` | 68 | 8 | 0 | 0 | 0 | 0 | 0 | Off (l.9) |
| `prerequisites-predicates.ads` | 61 | 2 | 0 | 0 | 0 | 0 | 0 | On (l.35) ; Off l.45 |
| `prerequisites-predicates.adb` | 332 | 50 | 27 | 0 | 0 | 0 | 1 | Off (l.16) |
| `validation.ads` | 311 | 18 | 0 | 0 | 0 | 0 | 0 | On (l.51) ; Off l.183-252 (≈15 sous-programmes) |
| `validation.adb` | 443 | 28 | 11 | 0 | 0 | 4 | 1 | aucun |
| `validation-concrete_conditions.ads` | 346 | 15 | 0 | 7 | 0 | 0 | 0 | aucun |
| `validation-concrete_conditions.adb` | 634 | 32 | 16 | 22 | 0 | 0 | 0 | aucun |
| `validation-concrete_effects.ads` | 363 | 17 | 0 | 7 | 0 | 0 | 0 | aucun |
| `validation-concrete_effects.adb` | 717 | 69 | 36 | 20 | 0 | 0 | 0 | aucun |
| `validation-condition_interface.ads` | 295 | 5 | 0 | 3 | 0 | 0 | 0 | aucun |
| `validation-condition_interface.adb` | 122 | 1 | 0 | 1 | 0 | 0 | 0 | aucun |
| `validation-constraints.ads` | 149 | 5 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-descriptions.ads` | 228 | 26 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-descriptions.adb` | 257 | 18 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-effect_interface.ads` | 183 | 5 | 0 | 1 | 0 | 0 | 0 | aucun |
| `validation-effect_interface.adb` | 47 | 2 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-typed_constraints.ads` | 216 | 7 | 0 | 2 | 0 | 0 | 0 | aucun |
| `validation-typed_constraints.adb` | 394 | 20 | 9 | 4 | 0 | 0 | 0 | aucun |
| `validation-typed_relationships.ads` | 147 | 0 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-typed_relationships.adb` | 128 | 0 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-typed_rules.ads` | 280 | 6 | 0 | 0 | 0 | 0 | 0 | aucun |
| `validation-typed_rules.adb` | 170 | 4 | 0 | 0 | 0 | 0 | 0 | aucun |

Totaux (somme de la colonne, 34 fichiers) : **SS = 738**, **TSS = 149**. `Ada.Strings.Unbounded` = 0 partout.

Notes :
- ANY : `command.adb:17` `with Anystrings_UTF_8_Replace;` et `command.adb:164` (`Decode_Replacing` sur
  `Aclida.UTF_8_Storage.Value (Cmd.Long_Description)`) ; les 2 autres occurrences sont des commentaires
  (`prerequisites-predicates.adb:48`, `validation.adb:241`). Donc anystrings réellement appelé en 1 endroit.
- WW : `arguments.ads:279, 306, 1569-1570, 1588-1589` (`To_Hint_Text`, `To_Delimiter_Set` publics sur `Wide_Wide_String`),
  `arguments.adb:467-540` (décodage code point), `validation.adb:354-360` (`Wide_Wide_String` pour le glob).
- Hors des 34 fichiers, `String_Types`, `To_UTF_8`, `To_String_Type`, `Empty_String`, `Length` (sur `String_Type`) ne sont
  **pas déclarés dans `libs/`** (grep négatif) : ils viennent de la dépendance externe (anystrings) — origine exacte non
  vérifiée dans ce lot.

---

## 2. API publique (partie visible `.ads`) mentionnant `String_Type` / anystrings

Visible = avant le `private` (`arguments.ads:1542`, `command.ads:693`, `command-options.ads:665`, `context.ads:690`,
`validation.ads:280`, `validation-concrete_conditions.ads:137`, `…concrete_effects.ads:167`, `…condition_interface.ads:281`,
`…descriptions.ads:183`, `…typed_constraints.ads:130`). Compte visible / privé : arguments 79/19, command 23/14,
command-options 50/0, context 34/2, prerequisites 20/0, validation 17/1, descriptions 22/4, concrete_conditions 1/14,
concrete_effects 2/15, condition_interface 5/1, constraints 5/0, effect_interface 5/0, typed_constraints 3/4,
typed_rules 6/0, typed_relationships 0/0, context-observation 0/0, prerequisites-predicates 2/0.

Légende : **(a)** déjà en double `UTF_8_String` ; **(b)** seulement `String_Type`.

### 2.1 Déjà doublé (a) — 2 cas seulement
- `arguments.ads:1384` `Get_Value (Argument_Instance) return Aclida.UTF_8.UTF_8_String` (la valeur lue est déjà UTF-8).
- `command.ads:473` `Set_Long_Description (…; Long_Description : Aclida.UTF_8.UTF_8_String)`.
- Côté valeurs brutes : `Get_Raw_Value` renvoie `String` (octets) dans `arguments.ads:1402`, `command-options.ads:454`,
  `context.ads:733` (pas `String_Type`, déjà en octets).

### 2.2 Seulement `String_Type` (b) — inventaire par fichier

**arguments.ads** (79 lignes visibles)
- Types/sous-types : `String_Type_Vectors` (l.140-141, `Element_Type => String_Type`), `String_Type_Array` (l.144),
  `Declarable_Name` (l.413, sous-type à prédicat dynamique), `Hint_Text`/`Delimiter_Set` (types publics avec `Text`, `Characters` ;
  `To_Hint_Text` l.279, `To_Delimiter_Set` l.306 prennent `Wide_Wide_String`).
- Fonctions/procédures : `Hint` l.282 ; `Hint_String` l.295 ; `Delimiters` l.309 ; `Delimiter_String` l.319 ; `Get_Name` l.355 ;
  `Get_Description` l.358 ; `Is_Declarable_Name` l.407 ; `Is_Declarable_Option_Name` l.425 ; `Set_Description` l.428 ;
  `Set_Group_ID` l.484 ; `Get_Group_ID` l.487 ; `Get_Deprecation_Message` l.520 ; `Set_Deprecation_Message` l.540 ;
  `Set_Default_Hint` l.556 ; `Set_Env_Name` l.622 ; `Get_Env_Name` l.633.
- **Primitives d'`Abstract_Argument` (le cœur U5b)** :
  - `Add_Value_From_String (Value : String_Type; Outcome : out Validation_Result) is abstract` — **l.809-813**, **aucun** Pre'Class.
  - `Add_Value_From_Ingress (Value : String_Type; Raw : String; Outcome) ` — **l.822-830**, `Pre'Class => (if To_UTF_8 (Value)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)` (l.827-830). Pas de `Argv_Limit`.
  - `Rejection_Message (…; Value : String_Type) return String_Type is (Empty_String)` — **l.894-895** (défaut).
  - `Get_Allowed_Values_Description (…) return String_Type` — **l.903** (déclaré, pas de défaut dans la spec).
  - `Get_Default_Value_As_String (…) return String_Type is (Empty_String)` — **l.1060-1061** (défaut).
  - `Get_Default_Value (…; Index : Positive) return String_Type is (Empty_String) with Pre'Class => Index <= Default_Count (…)` — **l.1084-1086**.
- Enregistrements publics avec champs `String_Type` : `Argument_Specification` `Name`/`Description` l.187/192 ; `Allowed_Value_Detail`
  `Label`/`Description` l.910/913 ; `Enumeration_Value_Info` `Value`/`Image`/`Aliases` (vecteur)/`Description` l.957-966 ;
  bornes numériques `Minimum`/`Maximum`/`Modulus`/`Delta_Image` l.980-990 ; contraintes chaîne `Charset`, `Forbidden_Charset`,
  `Prefix`, `Suffix`, `Contains`, `Allowed_Values`, `Forbidden_Values` l.1009-1021 ; `Deprecation_Message`/`Group_ID` l.1327-1328 ;
  `Get_Long_Name` l.1450 et l.1459 ; `Get_Display_Name` l.1483 ; `Get_Values` l.1392 (retour `String_Type_Vectors.Vector`) ;
  `Get_Completion_Values` l.1051 ; `Get_Accepted_Values` l.1057.
- Overridings `Argument` et `Environment_Variable` : `Add_Value_From_Ingress` l.1097-1105 (Post `Is_Ok` si longueur ≤ MAX_INPUT_LENGTH) ;
  l.1514-1522 (Environment_Variable) ; `Store_Environment_Ingress (Environment_Variable'Class; Value : String_Type; Raw : String)` l.1529-1534 (non primitive).

**command.ads** (23 visibles)
- `Strings_Equal` l.126 ; vecteur `…Vectors (Element_Type => String_Type)` l.131 ; champ `Description` l.164 ;
  `Make_Command`/`Make_Root_Command`/`Make_Direct_Command`/`Make_Hybrid_Command` l.227-249 ; `Make_…` (Long_Description) l.262 ;
  `Get_Name` l.277 ; `Get_Description` l.280 ; `Get_Long_Description` l.283 ; `Get_Deprecation_Message` l.310 ; `Get_Alias` l.333 ;
  `Add_Alias` l.341 ; `Add_Exit_Code` l.374 ; procédure à `Status : out Exit_Code_Declaration_Status` l.387 ; `Set_Deprecated` l.477 ;
  `Matches_Name` l.514 ; fonction `(Registry; Parent_Id; Name)` l.601 ; champ `Error_Name` l.655 ; l.665 (`Name` de résolution).
- Seul `Set_Long_Description` est déjà UTF-8 (§ 2.1).

**command-options.ads** (50 visibles)
- Vecteurs `String_Type` l.134, l.144 ; fonction `Text (Item : Stored_Value) return String_Type` l.160 ; `Make (Value : String_Type; Octets : String)` l.167 ;
  enregistrement `Stored_Value` `Text_Value`/`Raw_Value` l.180-181 (**type de stockage des valeurs, à lire pour U5b**).
- Champs `Long_Name`, `Default_Value`, `Description`, `Deprecated_Msg` l.203-220 ; factories `Make_…` (`Long`, `Description`, `Default`)
  l.250-322 (dont `To_String_Type ("version")`/`("help")` l.278-286, défauts `To_String_Type`) ;
  `Get_Long` l.339 ; `Get_Description` l.379 ; `Get_Default` l.383 ; `Add_Long_Alias` l.391 ; `Set_Deprecated` l.399 ;
  `Matches_Long`/`Matches_Negated`/`Matches_Any` l.415-421 ; `Get_Value` l.440 ; `Get_Value_At` l.448 ; `Add_Value` l.474 ;
  `First_Text` l.512 ; enregistrements l.552-575 ; `Classify_Occurrence` l.564 ; `Find_By_Long`/`Find_By_Name` l.594-598 ;
  `Get_Local_Option`… l.634-652.

**context.ads** (34 visibles)
- Enregistrements `Key`/`Value` l.141-142 ; sous-types `Failure_Text` l.209 et `Reported_Key` l.212 (prédicats dynamiques) ;
  `Bounded_Failure_Text (Text)` l.216 ; `Failure_Message` l.266 ; champ `Command_Name` l.289 ;
  `Get_Command_Name` l.348 ; `Get_Error_Message` l.384 ; `Get_Last_Error_Message` l.401 ; `Get_Value (Option_Result)` l.447 ;
  fonction `(Ctx; Name; Strategy)` l.484 (nom non relu) ; `Get_Local_Option` l.493 ; `Get_Parent_Option` l.501 ; `Get_Root_Option` l.509 ;
  `Get_Option_Chain` l.518 ; `Get_Metadata` l.563 ; `Has_Metadata` l.566 ; champs `Long`/`Value` l.594-599 ;
  l.618 (Short, Long) ; `Set_Metadata` l.622 ; `Set_Error` l.629 ; `Record_Failure` l.633 ; `Append_Failure_Text` l.642 ;
  `Set_Command_Name` l.652 ; l.677 et l.687 (`Message`, Handle).

**prerequisites.ads** (20 visibles) : `Failure_Message` l.61 ; champs de variantes `Metadata_*`, `Path`, `Environment_*`, `Predicate_Name`
l.65-83 ; `Error_Message`/`Exception_Name` l.137-139 ; `Error_Message_Of` l.154 ; `Exception_Name_Of` l.162 ;
`Require_Metadata` l.165 ; `Require_Metadata_Equals` l.168 ; `Require_File` l.171 ; l.174 (path) ; `Require_Environment` l.177 ;
l.180 (`Variable_Name`, `Expected_Value`).

**prerequisites-predicates.ads** (2) : champs `Predicate_Name`, `Message` l.42-43 (défauts `Empty_String`).

**validation.ads** (17 visibles) : `Validation_Failure (Message)` l.75 ; `Add_Error` l.98 ; `Get_All_Errors` l.117 (retour `String_Type`) ;
`String_Validator_Function` l.137 ; `Validate_All`/`Validate_First_Failure` l.185/190 ; `Not_Empty` l.202 ; `Not_Blank` l.206 ;
`Max_Length` l.210 ; `Min_Length` l.214 ; `Alphanumeric_Only` l.218 ; `Letters_Only` l.222 ; `Digits_Only` l.226 ;
`Matches_Pattern` l.234 ; `Apply` l.251 ; `Make_Pattern_Validator` l.278.

**validation-descriptions.ads** (22) : `Value_Vectors` l.88 (`Ada.Containers.Vectors` d'éléments String_Type) ; `Equal`, `Not_Equal`,
`Less`, `Less_Or_Equal`, `Greater`, `Greater_Or_Equal` l.109-114 ; `In_Range` l.117 ; `Length_*` l.124-128 ; `Starts_With`,
`Ends_With`, `Contains`, `Only_Characters`, `Without_Characters` l.131-137 ; `Fail` l.146 ; formels génériques
`On_Compared` l.165 et `On_Range` l.167, `On_Fail` l.170.

**validation-condition_interface.ads** (5) : `Argument_Value_Function` (access) l.72 ; `To_String (Self) return String_Type is abstract`
l.180 ; `Get_Primary_Option_Name` l.196.
**validation-effect_interface.ads** (5) : `String_Type_Array` l.52 ; `To_String` (abstract) l.136 ; `Get_Referenced_Arguments` l.152.
**validation-constraints.ads** (5) : `Fail_With_Message` l.112 ; `Rule (…; Message)` l.130 ; l.135 ; `With_Id` l.139 ; `With_Message` l.142.
**validation-typed_rules.ads** (6) : champs `Id`/`Message` l.113/116 ; l.147 ; `Rule` l.157 ; `With_Id` l.170 ; `With_Message` l.179.
**validation-typed_constraints.ads** (3 visibles) : formel générique `with function Image (Value : T) return String_Type is <>` l.55.
**validation-concrete_effects.ads** (2) : `String_Type_Array` (sous-type) l.44 ; `Fail_With_Message` l.126.
**validation-concrete_conditions.ads** (1) : `Rule_Text (Condition) return String_Type` l.135.

### 2.3 Hors `.ads` mais contractuel
- `…concrete_conditions.ads` et `…concrete_effects.ads` ont 14 et 15 occurrences **privées** ; elles n'ont pas de
  surface publique supplémentaire mais sont des points d'extension des types `Typed_*` (voir § 8).

---

## 3. Primitives `Abstract_Argument` restées en `String_Type` (reports U5a)

Lignes U5a (« Vers U5b », report.md l.202-209) : 809, 822, 903, 1060, 1084 — **toujours exactes** dans `arguments.ads`
(aucune dérive, vérifié). Ajouts par rapport au rapport U5a : `Rejection_Message` l.894 (non cité par U5a).

| Primitive | Ligne | Contrat actuel | Notes |
|---|---|---|---|
| `Add_Value_From_String` | 809-813 | aucun | abstract ; « Pre'Class ≤ Argv_Limit » demandé par A-U5a-9 **non** présent |
| `Add_Value_From_Ingress` (Abstract) | 822-830 | `Pre'Class` sur `Substitution.MAX_INPUT_LENGTH` (l.827-830) | seule précondition existante |
| `Rejection_Message` | 894-895 | défaut `is (Empty_String)` | |
| `Get_Allowed_Values_Description` | 903 | aucun | déclaré sans défaut |
| `Get_Default_Value_As_String` | 1060-1061 | défaut `is (Empty_String)` | |
| `Get_Default_Value` | 1084-1086 | défaut + `Pre'Class => Index <= Default_Count` | |

Redéfinitions (`overriding`) :
- `Argument.Add_Value_From_Ingress` l.1097-1105 (`Post` : `Is_Ok` si longueur ≤ MAX_INPUT_LENGTH) ;
  `Environment_Variable.Add_Value_From_Ingress` l.1514-1522 (même Post).
- Dans `types-*` (décomptes `grep -c` sur `^\s*(procedure|function) <nom>` ; `.ads` puis `.adb`) :
  `types-constrained-strings.ads` 15 / `.adb` 15 ;
  `types-constrained-enumerations.ads` 21 / `.adb` 21 ; `…enumerations-boolean_forms.adb` 20 ;
  `types-constrained-booleans.ads` 4 / `.adb` 4 ;
  `types-constrained-integers.ads` 18 + `-internal.ads` 3 / `.adb` 18 + 3 ;
  `types-constrained-modular.ads` 18 + `-internal` 3 / `.adb` 18 + 3 ;
  `types-constrained-floats.ads` 18 + `-internal` 3 / `.adb` 18 + 3 ;
  `types-constrained-fixed_point.ads` 18 + `-internal` 3 / `.adb` 18 + 3 ;
  `completion-shells-registry.adb` 6 (hors-périmètre, non vérifié). `arguments.ads` 12.
  Total des déclarations (`.ads`) des 6 noms (`Add_Value_From_String`, `Add_Value_From_Ingress`, `Get_Default_Value`,
  Pas de total fiable : les décomptes ci-dessus incluent les 5 noms sans distinction de surcharge ; à recompter par l'orchestrateur avant chiffrage.
- Le formel `Argument_Value_Function` (l.72 condition_interface) et `Validator_Function` ne sont pas des redéfinitions.

### 3.1 Surcharge interne « Limit injectable » (A-U5a-9)
- `Add_Text_Within_Limit` / `Add_Ingress_Within_Limit` : **privées**, 16 déclarations `.ads`:
  `types-constrained-enumerations-boolean_forms.ads` l.398-420 (4) ; `types-constrained-floats.ads` l.907-941 (6) ;
  `types-constrained-integers.ads` l.965-1003 (6). `modular`/`fixed_point` ne déclarent pas ces surcharges (mentions en commentaires).
- Elles prennent un `Limit` explicite ; les overridings passent `Aclida.CLI.Ingress.Argv_Limit` (ex. `floats.adb:760, 927, 1298, 1726, 1747, 1771`).
- Le `Pre'Class` de U5b (demandé par U5a l.205-209) rendrait ces surcharges inutiles (report l.159-160).

### 3.2 Où est `Argv_Limit`
- Déclaré : **`libs/cli/src/aclida-cli-ingress.ads:38`** `Argv_Limit : constant Natural := Aclida.Conversion.MAX_INPUT_LENGTH / 3;`
- Précondition : `aclida-cli-ingress.ads:64` `Cursor_Value (…; Limit) with Pre => Limit <= Argv_Limit;` ; `Length_OK` l.45.
- `Aclida.Conversion.MAX_INPUT_LENGTH = Natural'Last - MAX_FRAME_LENGTH` (`libs/common/src/aclida-conversion.ads:97`),
  `MAX_FRAME_LENGTH = MAX_PREFIX_LENGTH (57, l.90) + MAX_SUFFIX_LENGTH (6, l.91) = 63` (l.92).
- Valeur numérique (calcul, Natural'Last = 2³¹−1) : `(2147483647 − 63) / 3 = 715 827 861`.
- 29 fichiers utilisent `Argv_Limit` (tests et `src`). Hors périmètre : `aclida-cli-environment.adb:63-64`, `i18n.adb:241`,
  `commands-root_command.adb:9531`.
- `Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH = Natural'Last / 3` (`libs/common/src/aclida-utf_8-substitution.ads:36`) — **≠ Argv_Limit** ;
  c'est la borne utilisée par le `Pre'Class` actuel d'`Add_Value_From_Ingress`.

---

## 4. Appelants hors périmètre (estimation de casse)

Méthode : fichiers contenant `with Aclida.CLI.{Arguments|Command|Command.Options|Context|Prerequisites|Validation}…`
hors des 34 fichiers (correction : une première passe excluait à tort `commands-root_command`, `command-serialization`,
`command-options`… par préfixe ; comptes ci-dessous corrigés).

**Par répertoire** : `libs/cli/src` 51 fichiers ; `libs/cli/tests` 101 ; `libs/cli/examples` 57 ; `libs/docgen` 2 (`aclida_docgen-command.adb:16,18,19`, `.ads:43`, `command_handlers.ads:23`, `options.adb:50`).

**`libs/cli/src` (hors périmètre)** :
- Types U5a déjà migrés (`types-constrained-*`, 9 fichiers) : ils héritent de `Arguments` (redéfinitions).
- Serialisation / IR : `command-serialization.ads` (SS 46, TSS 1, SN 2) ; `command-serialization.adb` (SS 161, TSS 13, SN 5).
- Root command : `commands-root_command.ads` (SS 75, TSS 4, **SN 4**) ; `commands-root_command.adb` (**SS 594, TSS 283, SN 41**, 10 671 lignes au total pour les 4 fichiers `commands-root_command*`) ; `commands-root_command-internal.ads` (SPARK 2, SS 0).
- Aide : `help.ads/.adb`, `help-builder.ads/.adb` (SN 4), `help-list_layout.adb`, `help-renderer.ads/.adb` — total SS des bodies `command-serialization.adb` + `help*.adb` + `completion-*.adb` = **1 057** (somme `grep -c`).
- Completion : `completion-engine.ads/.adb` (SN `.adb` 3), `completion-shells-registry.ads/.adb`, `completion-shells-backend.ads`.
- Parsing : `parsing-lexer.ads/.adb` (SN 1/4), `parsing-parser.ads/.adb` (SN 5/6) — **ne `with` pas le périmètre**, mais contient `Short_Name`.
- Autres (`with` vers le périmètre, non détaillés) : `execution.ads/.adb` (SS 12, TSS 1), `hooks.ads`, `hook_handle*.ads`, `handler_handle*.ads`, `middleware_chain*.ads`, `legacy_*_handle*.ads`, `predicate_handle*.ads`, `value_providers.ads`, `rule_witnesses.ads`, `arity.ads`, `argument_arena.ads`, `diagnostics.ads`, `environment.ads`, `errors.ads`, `shortcuts.ads`, `translator_failure.adb`.

**`Short_Name` (gelé pour U5c, à ne pas basculer)** :
- Dans le périmètre : `arguments.ads` 12 occurrences, `command-options.ads` 10 ; `arguments.adb` 15 ; `command-options.adb` 10 ; `context.adb` 1.
- Hors périmètre `src` : `commands-root_command.adb` 41, `commands-root_command.ads` 4 ; `command-serialization.adb` 5, `.ads` 2 ; `help-builder.adb` 4 ; `completion-engine.adb` 3 ; `parsing-lexer.adb/.ads` 4/1 ; `parsing-parser.adb/.ads` 6/5 ; 16 fichiers `types-constrained-*` (U5a, `Short_Name` en `Character_Type`).
- Tests : 47 fichiers `tests/src` ; exemples : 9 fichiers.

**`help`, `completion`, `command-serialization` (interdits au lot)** :
- `command-serialization.ads/.adb` (with `Command`/`Arguments`/`Context`/`Validation`), `help.ads/.adb`, `help-builder.ads/.adb`,
  `help-list_layout.adb`, `help-renderer.ads/.adb`, `completion.ads`, `completion-engine.ads/.adb`,
  `completion-shells-backend.ads`, `completion-shells-registry.ads/.adb`.
- Si la signature change (`String_Type` → `UTF_8_String`), ils cassent à la compilation. Deux issues possibles :
  pont `To_String_Type` côté appelant, ou migration en U5d. **Décision à prendre par l'orchestrateur** (le plan prévoit U5d).

**Exemples (57 fichiers, 28 répertoires)** : `advanced_parsing`(2), `command-shortcuts`(2), `completion_demo`(2),
`constrained_strings_demo`(4), `custom_shell`(1), `defaults_demo`(1), `doc_producer_demo`(3), `env_mapping`(2), `env_vars`(1),
`flags_demo`(1), `git_like_app`(2), `hello_world`(1), `help_demo`(1), `help_styles_demo`(1), `hook_points`(2), `ls_like`(2),
`options_demo`(2), `package_manager_app`(2), `positional_args_demo`(3), `prerequisites`(2), `raw_argv_demo`(1),
`readme_quickstart`(1), `relationships_demo`(4), `showcase_app`(4), `subcommands_app`(2), `telemetry_hook`(4),
`translator_failure`(1), `validation_app`(2), `value-provider-dotenv`(1). (U6 les migre ; le delta U5b les casse si la
signature change.)

---

## 5. Tests (`libs/cli/tests/src` + probes)

- 101 fichiers importent un des 6 paquets du périmètre (96 dans `tests/src`, 5 dans les probes/`env_read_failure`).
- Sommes sur ces fichiers : **`String_Type` 3 683 ; `To_String_Type` 2 589**.
- Plus gros consommateurs `To_String_Type` : `aclida_root_command_tests.adb` 185 ; `aclida_command_options_tests.adb` 174 ;
  `aclida_value_providers_tests.adb` 151 ; `aclida_cli_prerequisites_tests.adb` 147 ; `aclida_types_constrained_strings_tests.adb` 133 ;
  `aclida_i18n_tests.adb` 110.
- Helper de test : **`libs/cli/tests/src/aclida_utf8_test_text.ads:36`** `function To_String_Type (Item : String) return String` (identité, décision migration-plan §1 principe 5).
- `libs/cli/tests/src` = 135 fichiers `.adb` au total ; 152 fichiers mentionnent `String_Type`.
- Les test units `…_tests.adb` de U5b sont l'essentiel du coût : ils ne « bougent pas deux fois » (principe 5) mais la conversion
  `To_String_Type` → `UTF_8_String` doit suivre les sous-lots.

---

## 6. Exigences (`requirements/`)

- `implemented_by` (lignes `  - Aclida.CLI.<unit>` en YAML, 26 fichiers, hors `Aclida.CLI.Commands.Root_Command`) :
  - `Aclida.CLI.Arguments` : **49** (llr_8_parse 24, llr_17_env 5, llr_12_help 4, llr_4_handler_captured_arg_access 7, …).
  - `Aclida.CLI.Context` : **29** (llr_6_execution_context_narrow 11, llr_8_parse 5, llr_1_cmd 3, …).
  - `Aclida.CLI.Command` : **23** (llr_1_cmd 6, llr_7_exit_codes 9, llr_13_help_topics 3, …).
  - `Aclida.CLI.Command.Options` : **11** (llr_8_parse 9).
  - `Aclida.CLI.Validation*` : **50** au total (Condition_Interface 8, Validation 8, Typed_Rules 7, Effect_Interface 6, Typed_Relationships 5, Typed_Constraints 5, Concrete_Effects 5, Concrete_Conditions 5, Descriptions 1) — `llr_9_val.yaml`, `llr_5_validation_callback_arg_ref.yaml`.
  - `Aclida.CLI.Prerequisites` : **8** (llr_2_cmd_prerequisites) ; `Prerequisites.Predicates` **6** (llr_1_cmd).
  - Hors périmètre mais touchés par les signatures : `Aclida.CLI.Command.Serialization*` **30** (llr_21_command_ir_json_dump 25) ; `Aclida.CLI.Commands.Root_Command*` non compté (plusieurs dizaines, llr_8, llr_17, llr_1, …).
- `String_Type` mentionné explicitement pour ces unités :
  - `requirements/llr/llr_6_execution_context_narrow.yaml:32, 50, 68, 84` : signatures `Get_Argument`, `Get_Argument_Ref`, `Get_Option`, `Get_Flag (Ctx; Name : String_Type)` — **à mettre à jour** si `Name` change.
  - `requirements/llr/llr_21_command_ir_json_dump.yaml:482` (décision « superseded 2026-12-01 … anystrings ingress ») : historique.
  - `llr_23_markdown_docs.yaml:970` : `String_Type` mentionné pour docs (hors périmètre).
  - `llr_28/llr_29/llr_27/llr_37/llr_12` : décisions D1/D2 (style/reflow), hors périmètre.
- `llr_8_parse.yaml:34-35` : `implemented_by: Aclida.CLI.Parsing.Lexer` (hors périmètre).
- Pas de LLR spécifique au `Argv_Limit` à ma lecture (non vérifié par grep ciblé).

---

## 7. Preuve (`tools/proof_baseline/cli.txt`)

- `cli.txt` : 114 lignes au total (en-tête `#mode=full #args=-k`).
- Lignes concernant le périmètre : **23**.
  - `aclida-cli-command.adb` : **16** lignes (check / medium).
  - `aclida-cli-command-options.adb` : **6** lignes (check / medium).
  - `aclida-cli-command.ads` : **1** ligne (check / medium).
  - `aclida-cli-command-options.ads` : 0.
  - `arguments*`, `context*`, `prerequisites*`, `validation*` : **0** ligne (aucune preuve non prouvée enregistrée).
- Les lignes du baseline sont des « precondition might fail / loop invariant » du type `provers reached step limit` (échantillon : `aclida-cli-command-options.adb`).
- Le ratchet exige NEW = 0 ; la base `command.adb` (16) est le point chaud.

---

## 8. API UTF-8 déjà disponibles et réutilisables

- **`Aclida.UTF_8` (`libs/common/src/aclida-utf_8.ads:41`)** : `subtype UTF_8_String is String with Dynamic_Predicate => Is_Well_Formed (UTF_8_String)` (l.115). `Is_Well_Formed` est utilisé par les Pre de U5a. `To_UTF_8` et `To_String_Type` ne sont pas déclarés dans `libs/` (voir § 1).
- **`Aclida.UTF_8_Storage` (`libs/common/src/aclida-utf_8_storage.ads`)** : type `Stored_String` **privé** (l.35, `Default_Initial_Condition => Length = 0`) et **enregistrement** `Stored_String` (l.65, invariant `Is_Well_Formed (Ada.Strings.Unbounded.To_String (Bytes))`) ; `Length (Item : Stored_String) return Natural` (l.38/70) ; `Value` (utilisée `command.adb:164`).
  - Conséquence : le stockage UTF-8 **sans** `Unbounded` public passe par `Stored_String`.
- **`Aclida.CLI.Stored_String_Vectors` (`libs/cli/src/aclida-cli-stored_string_vectors.ads:35`)** : vecteurs de `Aclida.UTF_8_Storage.Stored_String` (commentaire l.9-15).
- **U5a — comment les chaînes sont stockées** :
  - `Aclida.CLI.Arguments` : `private with Aclida.CLI.Stored_String_Vectors;` (l.122, partie visible) ; `Stored_String` 4 occurrences ; `Value_Vector` `new Stored_String_Vectors.Vector` (types-constrained-strings.ads:1289-1291 ; **ce fichier n'est pas dans U5b**).
  - `Aclida.CLI.Types.Constrained.Strings` : `Value_Vectors` façade en `SPARK_Mode Off` (`strings.ads:119-143`).
  - `Command.Options` : `Stored_Value` enregistrement avec `Text_Value`/`Raw_Value : String_Type` (l.180-181) — **le candidat direct à migrer**.
  - `Context` : `Raw_Value : Aclida.CLI.Native_Vectors.Vector` (l.701) — un autre type de vecteur d'octets (pas `String_Type`).
- `Aclida.CLI.Native_Vectors` (public, utilisé par `Get_Raw_Values` `arguments.ads:1411`).

---

## 9. Risques et ordre des dépendances

### 9.1 Risques
- **Preuve** : `command.adb` (16 lignes baseline) et `command-options.adb` (6) sont les points chauds (plan § U5b : « arguments/command sont des hot spots »). `command.ads` (1) et `command-options.ads` (0).
- **`SPARK_Mode Off`** : `context.adb` (3 blocs Off, l.584, 587, 603), `context.ads` l.671, `prerequisites.adb` (Off entier), `prerequisites-predicates.ads/.adb` (Off), `validation.ads` l.183-252 (≈15 sous-programmes, T3-11/B-VAL-2), `arguments-handle.ads` (Off). Les sous-unités `validation-*` n'ont pas de pragma (héritent). `arguments.ads/.adb` : aucun pragma (défaut du projet).
- **Redéfinitions `String_Type`** (RM 8.3.1) : changer la base `Abstract_Argument` impose de redéfinir **toutes** les redéfinitions dans `types-*` (≈ 125 déclarations, § 3) dans le même lot ou via pont temporaire — c'est la limite posée par U5a (report l.156).
- **Pont à retirer en U5b** (report § c) : `To_String_Type (Long_Name)` dans `Is_Declarable_Option_Name` et les Pre des fabriques d'option ; `To_String_Type (Alias)` dans `Add_Alias_For` (`enumerations.ads:852`, hors périmètre U5b mais dans `types-*` U5a).
- **Risque « dérive d'octets »** (Terra 750eb577, report l.162-163) : `To_UTF_8 (Value)` vs valeur stockée.
- **Short_Name** : `Character_Type` — ne pas toucher (U5c).
- **Wide_Wide** publics : `To_Hint_Text`, `To_Delimiter_Set` (`arguments.ads:279,306`) prennent `Wide_Wide_String` — hors `String_Type` mais en surface publique.
- **Contrats `Pre'Class`** : `Add_Value_From_Ingress` (l.827-830) est le seul ; tout ajout `Pre'Class => Length (Value) <= Argv_Limit` (A-U5a-9) change la liste des appelants `Add_Value_From_String` (uniquement tests et `types-*`).

### 9.2 Dépendances internes du périmètre (qui `with` qui)
Sans cycle détecté (chaque `with` ci-dessous est dans les `.ads` sauf mention `.adb`) :

- `arguments.ads` → aucun du périmètre (feuille).
- `prerequisites.ads` → aucun du périmètre (feuille).
- `command.ads` → `arguments`, `prerequisites`.
- `command-options.ads` → aucun (feuille).
- `context.ads` → `arguments`, `command`, `command-options`, `prerequisites`.
- `prerequisites-predicates.ads` → `command`, `context` (fils de `prerequisites`).
- `validation-descriptions.ads` → `arguments`.
- `validation-condition_interface.ads` → `arguments`, `descriptions`.
- `validation-effect_interface.ads` → `arguments`, `condition_interface`, `descriptions`.
- `validation-typed_constraints.ads` → `arguments`, `condition_interface` ; `.adb` → `descriptions`.
- `validation-concrete_conditions.ads` → `arguments`, `condition_interface` ; `.adb` → `descriptions`.
- `validation-concrete_effects.ads` → `arguments`, `condition_interface`, `effect_interface` ; `.adb` → `descriptions`.
- `validation-typed_rules.ads` → `concrete_effects`, `condition_interface`, `descriptions`, `effect_interface` ; `.adb` → `concrete_conditions`.
- `validation-typed_relationships.ads` → `arguments`, `concrete_effects`, `typed_rules` ; `.adb` → `concrete_conditions`.
- `validation-constraints.ads` → `arguments`, `concrete_conditions`, `concrete_effects`, `condition_interface`, `effect_interface`, `typed_rules`.
- `validation.ads` (racine) : aucun `with` vers le périmètre.

**Ordre de dépendance proposé (feuilles d'abord)** :
1. `arguments` (+ `arguments-handle`), `prerequisites`, `command-options`, `context-observation` (SPARK On, sans dépendance).
2. `command` (← arguments, prerequisites) ; `prerequisites-predicates` (← command, context : donc **après** context).
3. `context` (← arguments, command, command-options, prerequisites).
4. `prerequisites-predicates` (← command, context).
5. `validation-descriptions` → `validation-condition_interface` → `validation-effect_interface` → `validation-typed_constraints` → `validation-concrete_conditions` → `validation-concrete_effects` → `validation-typed_rules` → `validation-typed_relationships` → `validation-constraints` → `validation` (racine, sans dépendance vers le périmètre).

Le `validation` (racine, `.ads` 311 lignes, SS 18) n'a pas de `with` vers le périmètre et peut passer en premier de son groupe.

---

## Annexe — lignes de référence pour les sous-lots

- Abstract primitives : `arguments.ads:809, 822, 894, 903, 1060, 1084, 1097, 1514, 1529`.
- Argv_Limit : `aclida-cli-ingress.ads:38, 45, 64`.
- Pré-existants en U5a (ponts) : `enumerations.ads:852` (Add_Alias_For), `arguments.ads:1384` (Get_Value UTF-8), `command.ads:473`.
- Stockage existant : `common/aclida-utf_8_storage.ads:35, 65` ; `cli/aclida-cli-stored_string_vectors.ads:35`.
- Helper test : `tests/src/aclida_utf8_test_text.ads:36`.
