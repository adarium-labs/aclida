# Étude : collections non bornées — inventaire (commit 8cb36e5f)

Inventaire en lecture seule des stockages bornés physiques de `libs/cli/src` (hors completion-shells), lu à `8cb36e5f` et dans `libs/cli/config/aclida_cli_config.ads`. Les SPARK_Mode d'unité ne sont lus que pour quelques unités ; le reste est marqué « non vérifié ». Rien n'a été modifié.

## 1. En tête : métadonnées du root

| Élément | Constat |
|---|---|
| Stockage | `Metadata_Table is array (1 .. Max_Metadata) of Metadata_Entry` (`root_command.ads:2687`), champ `Metadata_Map` (`:2928`), compteur `Metadata_Used_Count 0 .. Max_Metadata`. |
| Borne | `Max_Metadata := Serialization.Max_Dump_Metadata = 1024` (`root_command.ads:1789`, `serialization.ads:212`). Constante fixe, hors config. |
| Piège de nom | `Aclida_Cli_Config.Max_Metadata` vaut 16 et alimente `Context.Max_Metadata` (`context.ads:130`). C'est un autre stockage. |
| SPARK_Mode | `root_command.adb:178` : On. `.ads` : non vérifié. |
| Dépendances | `Metadata_Used_Count` (sous-type), Pre de `Set_Metadata` (`ads:1803`), Post exacte sur le compteur, tableau trié avec décalage (`adb:2598-2627`), dump (`adb:10601`), constante `Max_Dump_Metadata` aliasée. |
| Réserve built-ins | Aucune. |

**Coût de passage en non borné :**
- (a) `SPARK.Containers.Formal.Unbounded_Vectors` (Positive, `Metadata_Entry`), déjà utilisé dans la même unité (`ads:2699, 2773-2812`). Les positions restent des `Positive`. Il faut réécrire le tri et l'insertion (`adb:2598-2627`).
- (b) Pre `Count < Count_Type'Last` à ajouter. Pas de `Storage_Error` prouvable, comme pour les vecteurs non bornés existants.
- (c) Une seule unité touchée. Risque faible : Post et Pre déjà structurées par compteur.
- (d) Sans effet sur la réserve des built-ins.

## 2. Registre et handlers (cœur)

| # | Fichier:ligne | Type / borne | Ce qui dépend de la borne | Coût de passage en non borné |
|---|---|---|---|---|
| R1 | `command.ads:113-116` | `Command_Id 1 .. Max_Commands` (256) | Sous-type d'index de `Command_Vectors` (`:1044`, déjà Unbounded, KI-051 K1a), `help-builder.adb:1389` (`Chain_Array`), Pre `Count < Max_Commands` (`:585`) | **Sous-type, pas stockage**. Sa suppression change les identifiants en `Positive` ou `Natural`, d'où un impact large (non chiffré). La borne est déjà une Pre logique. |
| R2 | `command.ads:82` | `Max_Subcommands` (défaut alire 64, valeur config non vérifiée) | Pre de `Add_Subcommand` et de la réserve | Compteur logique. Le retirer ne coûte que des Pre. |
| R3 | `execution.ads:137` | `Handler_Vector (Max_Handlers)`, Formal.Vectors bornés (256), `execution.adb:74` | Pre `Handler_Count < Max_Handlers` (`:169`), réserve (`root_command.ads:1352`, `adb:1411`) | Passer à `Unbounded_Vectors`, comme déjà fait pour le registre. Unité SPARK On. Risque de preuve modéré, car la Pre de réserve disparaît. |
| R4 | `execution.ads:138` | `Middleware_Vector (Max_Middleware)` (16) | Pre `Max_Middleware` ; `execution_machine.ads:58` | Même schéma que R3. |
| R5 | `hooks.ads:553`, `hooks.adb:51` | `Hook_Vectors.Vector (Max_Total_Hooks)` (128) ; `Max_Hooks_Per_Point` 16 | `Max_Dump_Hooks`, Pre d'enregistrement | Même schéma que R3. |
| R6 | `command.adb:633, 648, 725`, `command.ads:666` | `Command_Path (Max_Path_Depth)` (16) | `Pre … Path.Capacity = Max_Path_Depth` (`context.ads:425`), `Word_Args array (1..Max_Path_Depth)` (`root_command.adb:4179`) | Profondeur de chemin : voir § 5. |
| R7 | `command.ads:85, 88` | `Max_Aliases` (8), `Max_Exit_Codes` (24) | Exit codes déjà stockés non bornés (`:750`), borne = Pre de `Add_Exit_Code`. | Seule la Pre est à lever. |

**Réserve des built-ins** (`Builtin_Command_Reserve = 5`, `root_command.ads:301`, `Remaining_Builtin_Reserve` `:315`) : elle n'existe qu'à cause de `Max_Commands`, `Max_Subcommands` et `Max_Handlers`. Ses Pre sont aux lignes `ads:1322-1514` et `adb:1409-1411, 1825-1829`, et ses `Compile_Time_Error` aux lignes `ads:329-337`. Si ces trois bornes disparaissent, la réserve, `Has_Shortcut_Command_Capacity` et ces Pre disparaissent avec elles (suppression nette). Si une seule subsiste, la réserve reste nécessaire pour elle.

## 3. Tables par commande et options

| # | Fichier:ligne | Borne | Remarque |
|---|---|---|---|
| T1 | `command-options.ads:283, 292` | `Short_Aliases (Max_Option_Aliases)` (4) | Formal.Vectors bornés |
| T2 | `command-options.ads:343`, `.adb:109, 441, 623, 836` | `Values (Max_Stored_Values)` (64) | idem |
| T3 | `command-options.adb:532, 547` | `Extended_Option_Vector (Max_Extended_Options)` (64) | idem |
| T4 | `arity.ads:68` | `Max_Values := 256` | Constante d'arité, pas un stockage |
| T5 | `argument_arena.ads:90` | `MAX_ARGUMENTS` (256) | Arène à croissance par paliers (`Next_Capacity`, `:111-127`) plafonnée à cette valeur |
| T6 | `root_command.adb:3080, 3081, 4374, 5791, 5793`, `ads:2746` | `array (1 .. Max_Custom_Args)` (64 + 6) | Tableaux d'exécution, `MAX_DECLARATIONS` `ads:769`, `BUILTIN_DECLARATIONS` `ads:2728`, Pre `Has_Declaration_Capacity` (`:774`) |
| T7 | `help.ads:1013, 1053, 1056`, `help-renderer.adb:1051`, `help.ads:322` | `Definition_List (Max_Entries_Per_Section)` (128), `Group_List (16)`, `Annotation_List (8)` | Pre `Capacity = Max_Entries_Per_Section` (`help.adb:309`). Les sections sont allouées avec cette capacité. |

Coût de T1 à T3 et T7 : remplacement par `Unbounded_Vectors`. Les Pre de capacité sont aussi à reporter côté appelants.

## 4. Tables de config et autres

| # | Fichier:ligne | Borne |
|---|---|---|
| C1 | `error_log.ads:124` | `Entry_Array (1 .. MAX_ENTRIES)` (32), SPARK On |
| C2 | `errors.ads:94` | `Suggestion_Storage` (`Default_Max_Suggestions`) |
| C3 | `validation.ads:408` | `Validator_Array (Max_Chain_Validators)` (16) |
| C4 | `i18n.ads:442` | `Param_Cells (Max_Translation_Params)` |
| C5 | `root_command.ads:2485, 2712, 2308, 2371-2372` | `Max_Option_Field_Specs` 16, `Max_Section_Order` 16, `Max_*_Category_Priorities` 1024 (constante inutilisée comme borne physique ; le stockage est déjà un vecteur non borné, `:2699`) |
| C6 | `root_command.adb:3367-3368` | `Rows : array (1 .. 1024)`, local à une procédure |
| C7 | `serialization.ads:901, 912, 916`, `.adb:2184` | `Max_Registry_Args` 71, `Max_Excluded_Commands` 8, `Max_Authors` 64 |
| C8 | `root_command.ads:2927`, `.ads:2616` | `Authors : String_Vectors.Vector (Max_Authors)`, `Shortcut_Binding (Capacity)`. Non borné seulement si `String_Vectors` l'est (non vérifié). |
| C9 | `damerau_levenshtein.ads:35` | `Max_Text_Length` (`Max_Suggestion_Input_Length`, 256) |
| C10 | `serialization.ads:209-230` | `Max_Dump_*` : compteurs logiques du dump (constantes, pas de stockage physique) |

Les constantes `Max_Dump_*` (1024 et 4096 pour les providers, contraintes et faits de doc) sont des bornes logiques de sérialisation, sans stockage physique. Le dump (SPARK_Mode Off, `serialization.ads:141`) en dépend pour ses Pre de capacité (D1/D2).

## 5. Synthèse

**Groupes**
1. **Registre et handlers** (R1 à R5, R7 et la réserve) : le registre de commandes est déjà non borné. Il reste les handlers, les middleware, les hooks, et les Pre de capacité.
2. **Tables par commande** (T1 à T3, T7) : mécanique identique, à traiter en un lot.
3. **Config et erreurs** (C1 à C4, C7) : petites tables, faible risque.
4. **Métadonnées du root** (§ 1) : la plus simple.

**Ordre conseillé**
1. Les métadonnées du root et les vecteurs à la structure déjà connue.
2. Les handlers, middleware et hooks, qui ouvrent la voie à la suppression de la réserve des built-ins.
3. Les tables par commande.
4. Seulement ensuite le sous-type `Command_Id`, avec KI-045 et Track 3.

**Ce qui ne peut raisonnablement pas être non borné**
- **`Command_Id 1 .. Max_Commands`** : l'identifiant est un index dans un vecteur et un type de valeur. Il faut une borne sur ce type pour que les preuves de plage tiennent. On peut garder un sous-type, mais pas supprimer la borne sans changer la nature des identifiants.
- **`Max_Path_Depth`** (16) : la profondeur de chemin est liée à la récursion et à la taille de pile. Il faut une borne pour l'AoRTE.
- **`Max_Arguments` / `MAX_ARGUMENTS`** : l'arène sert l'AoRTE du lexer (`Next_Capacity`, `argument_arena.ads:111-127`).
- **`Max_Suggestion_Input_Length`** : c'est le coût de calcul de Damerau-Levenshtein, pas une capacité de stockage.
- **Tableaux locaux dimensionnés par `Max_Custom_Args`** (T6) : la borne est un invariant de l'exécution, pas du stockage.

**Risques transversaux**
- Dans tous les cas, `Storage_Error` n'est pas prouvable : il faut accepter la même hypothèse que pour les vecteurs non bornés existants.
- Reste la Pre `Count < Count_Type'Last`.
- Le lot a un impact de preuve sur `libs/cli` (KI-039 : ne passe pas encore GNATprove).

**Non vérifié**
- Les SPARK_Mode de toutes les unités autres que `root_command.adb`, `error_log.ads`, `hooks.ads`, `command.ads`, `execution.ads` et `serialization.ads`.
- La valeur de `Max_Subcommands` dans la config générée.
- Si `Aclida.Containers.String_Vectors` est borné.
- Les occurrences exactes de `Command_Id` et de `Max_*` dans les tests (non lus).
