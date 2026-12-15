# Lot U5b — exploration 2 (lecture seule)

Base : `86640c81` (branche `feat/utf8-u5b-arguments-command`). Aucun build, test, preuve ni édition de source.
Complète `exploration.md` (§2.2 = liste d'API publique de référence). Commande de comptage : `grep -lw` par identifiant,
par groupe de fichiers. **Les comptes sont des nombres de FICHIERS contenant le mot, pas d'occurrences.** Les identifiants
génériques (`Hint`, `Delimiters`, `Image`, `Message`, `Label`, `Contains`, `Fail`, `Apply`, `Equal`, `Less`, `Get_Value`,
`Matches_Name`) sont bruités : ils matchent des homonymes locaux (voir § A.2).

Groupes : (1) `aclida-cli-help*` ; (2) `aclida-cli-completion*` ; (3) `aclida-cli-command-serialization*` ;
(4) `aclida-cli-commands-root_command*` ; (5) `aclida-cli-parsing*` ; (6) autres `libs/cli/src/*.ad[sb]` (hors périmètre
U5b, hors (1)-(5)) ; (7) `libs/docgen` ; (8) `libs/cli/examples` ; (9) `libs/cli/tests`.

Effectifs : `libs/cli/examples` = 114 fichiers `.ad[sb]` dont 69 `.adb` (26 `.adb` contiennent `Get_Value`) ;
`libs/cli/tests` = 294 fichiers `.ad[sb]` ; `libs/docgen` = 72 fichiers `.ad[sb]`.

---

## A. Question A — usages par élément d'API publique

### A.1 Tableau (nombre de fichiers par groupe)

| Élément (exploration §2.2) | (1) help | (2) compl. | (3) serial. | (4) root_cmd | (5) parsing | (6) autres src | (7) docgen | (8) examples | (9) tests |
|---|---|---|---|---|---|---|---|---|---|
| `String_Type_Vectors` | 0 | 3 | 1 | 2 | 0 | 15 | 0 | 0 | 7 |
| `String_Type_Array` | 1 | 2 | 2 | 2 | 0 | 0 | 0 | 2 | 10 |
| `Declarable_Name` (sous-type à prédicat) | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 1 |
| `Hint_Text` / `To_Hint_Text` | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 16 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| `Delimiter_Set` / `To_Delimiter_Set` | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 16 / 0 | 0 / 0 | 0 / 0 | 0 / 2 |
| `Hint_String` / `Delimiter_String` | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 8 / 6 | 0 / 0 | 0 / 0 | 0 / 0 |
| `Get_Name` | 2 | 1 | 1 | 2 | 1 | 2 | 0 | 0 | 19 |
| `Get_Description` | 1 | 1 | 1 | 2 | 0 | 0 | 0 | 0 | 13 |
| `Set_Description` | 0 | 1 | 0 | 0 | 0 | 7 | 0 | 0 | 4 |
| `Get_Deprecation_Message` | 1 | 0 | 1 | 1 | 0 | 0 | 0 | 0 | 5 |
| `Set_Deprecation_Message` | 0 | 0 | 0 | 0 | 0 | 6 | 0 | 0 | 3 |
| `Get_Env_Name` | 1 | 0 | 1 | 2 | 0 | 0 | 0 | 0 | 8 |
| `Set_Env_Name` | 0 | 0 | 0 | 1 | 0 | 10 | 0 | 5 | 13 |
| `Get_Group_ID` | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 7 |
| `Set_Group_ID` | 0 | 0 | 0 | 0 | 0 | 7 | 0 | 0 | 3 |
| `Set_Default_Hint` | 0 | 0 | 0 | 0 | 0 | 8 | 0 | 0 | 1 |
| `Get_Default_Hint` (non listé §2.2) | — | — | — | — | — | 0 | 0 | 4 (ex+tests+docgen) | |
| `Get_Alias` / `Add_Alias` | 0 / 0 | 0 / 0 | 1 / 0 | 1 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 1 | 1 / 4 |
| `Get_Long_Name` | 1 | 0 | 1 | 1 | 0 | 0 | 0 | 0 | 4 |
| `Get_Allowed_Values_Description` | 1 | 1 | 1 | 0 | 0 | 16 | 0 | 0 | 3 |
| `Get_Default_Value_As_String` | 0 | 0 | 0 | 0 | 0 | 12 | 0 | 0 | 8 |
| `Get_Default_Value` | 0 | 0 | 1 | 1 | 0 | 12 | 0 | 0 | 4 |
| `Get_Values` | 0 | 0 | 0 | 1 | 0 | 12 | 0 | 6 | 7 |
| `Get_Completion_Values` | 0 | 2 | 0 | 0 | 0 | 6 | 0 | 0 | 1 |
| `Get_Accepted_Values` | 0 | 1 | 0 | 1 | 0 | 6 | 0 | 0 | 0 |
| `Add_Value_From_String` | 0 | 2 | 0 | 1 | 0 | 25 | 0 | 0 | 23 |
| `Add_Value_From_Ingress` | 0 | 0 | 0 | 1 | 0 | 16 | 0 | 0 | 12 |
| `Rejection_Message` | 0 | 2 | 0 | 1 | 0 | 0 | 0 | 0 | 14 |
| `Get_Display_Name` | 0 | 0 | 0 | 1 | 0 | 1 | 0 | 0 | 0 |
| `Allowed_Value_Detail` (record) | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 2 |
| `Enumeration_Value_Info` (record) | 0 | 1 | 0 | 0 | 0 | 1 | 0 | 0 | 1 |
| `Argument_Specification` (record) | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `Is_Declarable_Name` / `Is_Declarable_Option_Name` | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 8 | 0 / 0 | 0 / 0 | 0 / 0 |
| `Strings_Equal` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `Get_Command_Name` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 4 | 2 |
| `Get_Error_Message` | 0 | 0 | 0 | 1 | 0 | 1 | 0 | 2 | 8 |
| `Get_Last_Error_Message` | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 1 |
| `Failure_Message` (record `Prerequisites`) | 0 | 0 | 1 | 0 | 0 | 1 | 0 | 0 | 2 |
| `Predicate_Name` (record `Prerequisites`) | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 4 |
| `Failure_Text` / `Reported_Key` | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 1 / 0 | 0 / 0 | 0 / 0 | 1 / 1 |
| `Get_All_Errors` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 1 |
| `Rule_Text` | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 2 |
| `Make_Command` | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 9 | 34 |
| `Make_Root_Command` | 0 | 0 | 0 | 1 | 0 | 0 | 0 | 0 | 15 |
| `Make_Direct_Command` / `Make_Hybrid_Command` | 0 / 0 | 0 / 0 | 0 / 0 | 1 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 8 / 1 | 4 / 4 |
| `Get_Raw_Value` | 0 | 0 | 0 | 1 | 0 | 14 | 0 | 6 | 15 |
| `Get_Value` (bruité) | 0 | 0 | 0 | 2 | 2 | 19 | 17 | 36 | 51 |
| `Matches_Name` (bruité, voir A.2) | 0 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 2 |
| `Get_Local_Option` / `Get_Option_Chain` / `Get_Long` | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 10 / 5 / 4 |
| `Get_Primary_Option_Name` (condition_interface) | 0 | 0 | 0 | 0 | 0 | 1 | 0 | 0 | 6 |
| `Validation_Failure` / `Rule` / `Apply` / `Value_Vectors` | — | — | — | — | — | 13 / 4 / 2 / 14 | 0 | 0 | 21 / 17 / 10 / 31 (ex+tests+docgen) |

Remarques sur le tableau :
- `Argument_Specification`, `Is_Declarable_Name`, `Strings_Equal` : 0 partout (identifiants présents seulement dans leur
  propre `.ads`).
- `To_Hint_Text` : 0 usage hors `arguments.ads` (définition l.279). `Hint_Text` n'est utilisé que dans `types-*` (16 fichiers).
- Les `types-*` (groupe 6) sont **hors** périmètre U5b mais dépendent de `Hint_Text`, `Delimiter_Set`, `Set_Default_Hint`, `Set_Env_Name`… : ce sont des fabriques de `Args` (`arguments.ads`).
- Colonne (7) docgen : `Get_Value`, `Delimiters` et `Image` sont bruités ; les usages `Make_*`/`Add_*` de docgen sont
  dans `libs/docgen/src/aclida_docgen-command.adb`, `…-options.adb` (diff U5a, voir B).

### A.2 Homonymes à exclure du décompte

- `help-list_layout.adb:258`, `help-renderer.adb:190` : `Delimiters_Annotation (Delimiters : String_Type)`, fonction locale, pas l'API.
- `completion-shells-backend.ads:229` : `Matches_Name (Self : Shell_Backend; Value : String_Type)` : primitive de
  `Shell_Backend`, pas `Args.Matches_Name`.
- `completion-shells-registry.adb:49, 55, 357, 388` : `Get_Allowed_Values_Description`, `Get_Completion_Values`… : **ce sont des
  surcharges** (`overriding`, `registry.ads` l.~40-58) des primitives `Args.*` sur `Shell_Selector_Argument`. Elles comptent
  comme dépendances réelles.
- `Hint` (groupes 1, 2, 3) matche `Get_Default_Hint`, `Get_Value_Hint` (`Value_Hint_Kind`, `completion.ads`) : bruit.

---

## A.3 Question A (suite) — usages (1)-(3) : lignes exactes et effet de compilation

Règle appliquée : un élément dont le type passe de `String_Type` (Unbounded, anystrings) à
`Aclida.UTF_8.UTF_8_String` (subtype de `String` à `Dynamic_Predicate`, `libs/common/src/aclida-utf_8.ads:115`) **n'a pas de
conversion implicite** : tout usage typé `String_Type`, toute opération `String_Types.*` (`Is_Empty`, `Length`, `&`), tout
paramètre `String_Type`, tout champ `String_Type` casse à la compilation. Un usage enveloppé par une fonction déjà UTF-8 compile.
Les champs de record et paramètres de `Emit_Str`/`Tr` n'ont pas tous été relus : ils sont marqués « probable » quand le
verdict dépend de leur type.

### (1) help — `libs/cli/src/aclida-cli-help*`

| Lignes | Usage | Verdict |
|---|---|---|
| `help-builder.adb:381`, `:397` | `Name`/`Long_Name : constant String_Type := Args.Get_Name (Arg)` | **casse** (déclaration typée String_Type) |
| `help-builder.adb:991`, `:1052`, `:1696` | `Root.Get_Name (Root_Cmd)` → `String_Type` const / `IR.App_Name :=` | **casse** (const typée ; champ `App_Name` probable String_Type) |
| `help-builder.adb:1263`, `:1510` | `E.Left_Column := Cmd.Get_Name (Sc)` | casse probable (champ String_Type) |
| `help-builder.adb:749, 875, 921, 995, 1160, 1264, 1413, 1512` | `I18n_Calls.Tr (Args/Cmd.Get_Description (…), "app-text")` ; `Tr (Msgid : String_Type; Ctxt : String)` (`aclida-cli-i18n-call_sites.ads:86`) | **casse** |
| `help-builder.adb:684`, `:1169`, `:1272` | `I18n_Calls.Tr (…Get_Deprecation_Message…)` | **casse** |
| `help-builder.adb:552`, `:660`, `:1342`, `:1411` | `Env_Name => Args.Get_Env_Name (…)`, `Build_Env_Left_Column (A, Args.Get_Env_Name (A))` | casse probable (champ / paramètre String_Type) |
| `help-builder.adb:640` | `Allowed_S : constant String_Type := Args.Get_Allowed_Values_Description (Arg.all)` | **casse** |
| `help-builder.adb:550`, `:658`, `:1340` | `Long_Name => Args.Get_Long_Name (…)` | casse probable |
| `help-builder.adb:817-818` | `Length (Args.Get_Long_Name (A)) > 0` ; `Args.Get_Long_Name (A) = Args.Get_Long_Name (B)` | **casse** (`Length` = `String_Types.Length`) ; `=` compile (même type UTF-8 des deux côtés) |
| `help.adb:397-398`, `help-list_layout.adb:223, 235`, `help-renderer.adb:448, 460` | `Aclida.CLI.Arguments.Allowed_Value_Detail` (record public, `arguments.ads:910-913` : `Label`, `Description` String_Type) | casse probable (dépend de l'usage des champs, non relu) |

### (2) completion — `libs/cli/src/aclida-cli-completion*`

| Lignes | Usage | Verdict |
|---|---|---|
| `completion-engine.adb:512` | `Values : constant Args.String_Type_Vectors.Vector := Args.Get_Completion_Values (Arg.all)` | **casse** (type vecteur) |
| `completion-engine.adb:449`, `:455` | `As_UTF_8 (Cmd.Get_Name (Sub_Cmd))` ; `As_UTF_8 (Cmd.Get_Description (Sub_Cmd))` | enveloppé : compile **seulement si** `As_UTF_8` accepte UTF_8_String. **Définition non trouvée dans `libs/`** (grep sans résultat) : non déterminé |
| `completion-engine.adb:126, 171, 583, 599, 802, 825` | `Args.String_Type_Array` (paramètre `Words`, sous-tableaux) | suit le renommage du type ; casse si les valeurs viennent d'une fonction non migrée |
| `completion-shells-registry.adb:42-45`, `:344-354` | `overriding function Rejection_Message`, `procedure Add_Value_From_String (…; Value : String_Type …)` | **casse** : surcharge avec profil conforme (RM 8.3.1) ; doit suivre la base |
| `completion-shells-registry.adb:49, 357-360` | `Get_Allowed_Values_Description (Arg) return String_Type` (surcharge) | **casse** (profil de retour) |
| `completion-shells-registry.adb:55, 388-395`, `:58, 398-407` | `Get_Completion_Values` / `Get_Accepted_Values` return `Value_Vectors.Vector` (surcharges) | suit la base (vecteurs) |
| `completion-shells-registry.adb:317-319` | `Args.Set_Name / Set_Description (Result.all, Description)` | casse probable (si `Description` est String_Type) |
| `completion-shells-registry.adb:350` | `Args.Add_Value_From_String (Args.Argument (Arg), Value, Outcome)` | casse probable (`Value` String_Type) |
| `completion-shells-registry.adb:416` | `Item : Args.Enumeration_Value_Info` (champs String_Type `arguments.ads:957-966`) | casse probable (champs non relus) |
| `completion-engine.adb:449, 455` (Cmd) | voir ligne 449 ci-dessus | |

### (3) command-serialization — `libs/cli/src/aclida-cli-command-serialization*` (réservé U5d)

| Lignes | Usage | Verdict |
|---|---|---|
| `command-serialization.adb:611`, `:688`, `:706`, `:1332` | `Long : constant String_Type := Args.Get_Long_Name (Handle)` ; `Strip_Leading_Dashes (Args.Get_Long_Name …)` ; `Long_Name => …` | **casse** |
| `command-serialization.adb:614`, `:1518` | `return Args.Get_Name (Handle)` / `Emit_Str (…, "name", Args.Get_Name (Handle))` | casse probable (retour / `Emit_Str` String_Type) |
| `command-serialization.adb:1234-1235`, `:1362-1363`, `:1366-1367`, `:1522-1523`, `:1542-1543` | `if not String_Types.Is_Empty (Args.Get_{Deprecation_Message,Description,Group_ID} (Handle))` | **casse** (`String_Types.Is_Empty` n'accepte pas UTF_8_String) |
| `command-serialization.adb:1926-1927`, `:1949-1950`, `:2263-2264` | `String_Types.Is_Empty (Cmd.Get_Description / Get_Deprecation_Message (C / Root_C))` | **casse** |
| `command-serialization.adb:728-730` | `Path := String_Types."&" (String_Types."&" (Cmd.Get_Name (C), ' '), Path)` | **casse** |
| `command-serialization.adb:1925` | `Emit_Str (Level, "name", Cmd.Get_Name (C))` | casse probable |
| `command-serialization.adb:1435`, `:1516`, `:1569` | `Allowed_S : constant String_Type := Args.Get_Allowed_Values_Description (…)` | **casse** |
| `command-serialization.adb:708`, `:1382` | `Env_Name => Args.Get_Env_Name (Handle)` ; `Delimiters => Args.Get_Delimiters (Handle)` (agrégats) | casse probable |
| `command-serialization.adb:1188` | `Hint : constant String_Type := Args.Get_Default_Hint (Handle)` | **casse** |
| `command-serialization.adb:999, 1035-1053, 1114` | `Args.String_Type_Vectors.Append / Length / Vector` | **casse** (tant que le vecteur reste String_Type ; sinon suit) |
| `command-serialization.adb:2208-2213` | `P.Predicate_Name`, `P.Failure_Message` (record `Prerequisites`) avec `String_Types.Is_Empty` | **casse** si le record change (périmètre U5b) |
| `command-serialization.adb:1937` | `Emit_Element (Level + 1, Cmd.Get_Alias (C, I))` | probable |
| `command-serialization.ads:582`, `.adb:382` | `Set_Authors (…; Authors : Aclida.CLI.Arguments.String_Type_Array)` (API publique de serialization) | casse si `String_Type_Array` change ; réservé U5d |

---

## B. Question B — traitement des appelants hors périmètre par U5a (`b3bfe398..2ec2323e`)

Stat : `git diff --stat b3bfe398 2ec2323e` = 169 fichiers (tous chemins, dont `workflow/`) ; sous `libs/cli/src` = 30 fichiers ; sous `libs/cli/examples` = 38 fichiers ; `libs/docgen` : `aclida_docgen-command.adb` et `-options.adb` modifiés (autres fichiers docgen non relus).
Constat général : U5a **n'a pas migré l'API `Arguments`/`Command`/`Command_Options`** (encore `String_Type` : `Make_Command` `command.ads:227`,
`Long_Name : String_Type` `command-options.ads:203` à `2ec2323e`). Il a migré les **fabriques typées** `Types.Constrained.*`
(`types-constrained-strings.ads:326-378` : `Name : Aclida.UTF_8.UTF_8_String`), et laissé des **ponts** (`To_String_Type`, `Text_Seam`).
Les appelants hors périmètre ont donc été réécrits pour passer des littéraux à ces fabriques typées.

### Hunk B1 — `libs/cli/src/aclida-cli-commands-root_command.adb:3290` (`String_Args = Types.Constrained.Strings`, l.99)

```diff
         String_Args.Create_Argument
-          (Name        => To_String_Type ("command"),
-           Description => To_String_Type ("Command path to show help for"),
-           Arity_In    => Ari.Any_Count);
+          (Name => "command", Description => "Command path to show help for", Arity_In => Ari.Any_Count);
```
Même schéma : `:9725` (`"words"`), `:10566` (`"arguments"`), `:10571` (`"token"`).

### Hunk B2 — `libs/cli/src/aclida-cli-completion-shells-arguments.adb:10-36` (pont explicite)

```diff
+with Aclida.CLI.Text_Seam;
+
+   package Seam renames Aclida.CLI.Text_Seam;
...
-            Shell_Enums.Add_Alias_For (Entity => Entity, Value => Kind, Alias => Alias);
+            Shell_Enums.Add_Alias_For (Entity => Entity, Value => Kind, Alias => Seam.To_UTF_8_Text (Alias));
-      Shell_Enums.Set_Value_Representation (Value => Kind, Representation => Kind_Name (Kind));
+      Shell_Enums.Set_Value_Representation (Value => Kind, Representation => Seam.To_UTF_8_Text (Kind_Name (Kind)));
```
Pont à retirer en U5d (completion) : `Text_Seam.To_UTF_8_Text` sur les entrées d'`Enumeration`.

### Hunk B3 — `libs/cli/examples/advanced_parsing/src/advanced_parsing_handlers.ads:54-56, 65-70`

```diff
     Port_Option : constant Args.Argument_Access :=
       Port_Opts.Create_Option
-       (Long_Name   => To_String_Type ("port"),
-        Short_Name  => 'p',
-        Description => To_String_Type ("Server port number"),
-        Default     => 8080);
+       (Long_Name => "port", Short_Name => 'p', Description => "Server port number", Default => 8080);
```
Le `Strings.Create_Argument` / `Port_Opts.Create_Option` sont des fabriques typées (UTF_8_String). Exemples : 38 fichiers modifiés, 237 insertions / 369 suppressions.

### Hunk B4 — `libs/docgen/src/aclida_docgen-command.adb` (docgen, hors périmètre)

```diff
-          (Name        => String_Types.To_String_Type (String'("aclida-doc")),
-           Description =>
-             String_Types.To_String_Type (String'("render reference documentation from the Command IR JSON dump")),
+          (Name        => To_String_Type ("aclida-doc"),
+           Description => To_String_Type ("render reference documentation from the Command IR JSON dump"),
...
-          (Long_Name   => String_Types.To_String_Type (String'("output-dir")),
+          (Long_Name   => String'("output-dir"),
```
Docgen : `String'("…")` explicite pour lever l'ambiguïté d'overload quand `String_Types` et le type cible coexistent.
Docgen seul passe de 63 lignes modifiées (`aclida_docgen-command.adb`) ; `aclida_docgen-options.adb` 16.

Conséquence pour U5b : `Text_Seam` (`aclida-cli-text_seam.ads:76`, `private package`) et les ponts `To_String_Type` (`root_command`) sont
listés dans `workflow/utf8-u5a/report.md` l.149-160 comme **à retirer en U5b/U5c**.

---

## C. Question C — ADR-0045 et étude 2026-12-01

Fichiers : `docs/adr/0045-utf8-string-type.md` (660 l.) ; `docs/plans/studies/2026-12-01-utf8-string-type-study.md` (356 l.).

**(i) Enregistrements publics stockant un String_Type.**
- ADR §3 « Storage » (l.176-227), bloc l.216-220 : « Public records that expose `String_Type` components or vectors in their
  visible part are made private or replaced by getters (migration plan, lots U5). » Si un générique public a besoin d'un texte
  stocké : repli `Aclida.UTF_8.Holders` (**non présent** dans `libs/` : grep négatif).
- Type de remplacement : `Aclida.UTF_8_Storage.Stored_String` (ADR §3 l.179-201 ; fichier `libs/common/src/aclida-utf_8_storage.ads`,
  `private package`, type `Stored_String is private`, `Default_Initial_Condition => Length = 0`, invariant
  `Is_Well_Formed` sur la vue privée `Bytes : Unbounded_String`). Opérations : `Length` (octets), `Value` (post `'First = 1`, `Length`),
  `To_Stored`, `Append` (pré `Item'Length <= Natural'Last - Length (Target)`).
- Ce qu'a fait U5a : `Stored_String` n'apparaît **que** dans des parties privées ou des corps : `arguments.ads` (4 occ. dont
  `Stored_String_Vectors.Vector` l.1692, l.1813, dans la partie privée, `private with Aclida.CLI.Stored_String_Vectors` l.122) ;
  `command.ads:755` (`Long_Description : Aclida.UTF_8_Storage.Stored_String`, après `private` l.693) ; corps `types-constrained-*.adb`
  (enumerations 12, strings 19, floats/integers/modular/fixed/booleans 3 chacun), `arguments.adb` 23.
  `command.ads:473` `Set_Long_Description (…; UTF_8_String)` était déjà UTF-8 avant U5a (exploration §2.1).
- Public, non migré : `Argument_Specification` (`Name`, `Description` l.187/192), `Allowed_Value_Detail` (l.910/913),
  `Enumeration_Value_Info` (l.957-966), bornes et contraintes (l.980-1021), `Get_Values` (l.1392) — toujours `String_Type`.

**(ii) Vecteurs publics de chaînes.**
- ADR : même règle que (i) (« components or vectors »). Vecteur privé équivalent : `Aclida.CLI.Stored_String_Vectors`
  (`libs/cli/src/aclida-cli-stored_string_vectors.ads`, `private package`, l.35 ; `Vector` privé l.42 avec `Default_Initial_Condition`).
  API : `Length`, `Is_Empty`, `Element` (→ `String_Type`, l.57), `Text_At` et `First_Text` (→ `UTF_8_String`, `Post 'First = 1`, l.61-66),
  `Raw_At` (→ `String`, l.70). Ajout par `Append_Ingress` (texte remplacé + octets natifs, l.20-26 de la spec).
- Public, non tranché : `String_Type_Vectors` (`arguments.ads:140`, `command.ads:131`, `command-options.ads:134/144`) et
  `String_Type_Array` (`arguments.ads:144`) restent `String_Type`. La doc ne décrit pas de vecteur public UTF-8 de remplacement
  (le seul repli écrit est `Holders`, non implémenté).

**(iii) API en `Wide_Wide_String` (`To_Hint_Text`, `To_Delimiter_Set`).**
- Aucune mention dans ADR-0045 ni dans l'étude (grep `Hint|Delimiter|Wide` : seuls l'étude l.130 `Wide_Wide_Character`
  pour `aclida-cli-diagnostics-rendering.adb:127`, et `migration-plan.md:174-175` pour `Short_Name`→`Aclida.CLI.Short_Names` en U5c).
- Code : `arguments.ads:276-279` `type Hint_Text is private with String_Literal => To_Hint_Text ; function To_Hint_Text (S : Wide_Wide_String)`,
  `:303-306` idem `Delimiter_Set`. **Décision non documentée.** U5a a laissé ces signatures telles quelles.

**(iv) Sous-types à prédicat dynamique sur `String_Type`.**
- Pas de disposition dans ADR/étude. Cas recensés : `Declarable_Name` (`arguments.ads:413`,
  `subtype … is String_Type with Dynamic_Predicate => Is_Declarable_Name (…)`), `Failure_Text` (`context.ads:209`),
  `Reported_Key` (`context.ads:212`), `Bounded_Failure_Text` (`context.ads:216`).
- Principe documenté voisin : ADR §Drivers l.45 « A predicate protects parameters and results, not record components. » et
  étude §2.2 l.57-60 (« A `Dynamic_Predicate` constrains objects of the subtype, but a record component … carries no predicate »).

**(v) Fonctions retournant une chaîne (retour `UTF_8_String` non contraint).**
- ADR l.160-164 (§ String bounds) : « Every Aclida function that returns a `String` or `UTF_8_String` states `Result'First = 1` in its postcondition. »
- Étude §2.4 l.84-96 : offsets à partir de 0 ; `To_String` retourne `'First = 1`.
- Code U5a conforme : `Stored_String_Vectors.Text_At` (`Post => Text_At'Result'First = 1`, l.62), `First_Text` (l.66),
  `Aclida.UTF_8_Storage.Value` (`Post … 'First = 1`, `aclida-utf_8_storage.ads`). `UTF_8_String` lui-même :
  `subtype UTF_8_String is String with Dynamic_Predicate => Is_Well_Formed (UTF_8_String)` (`libs/common/src/aclida-utf_8.ads:115`).
- ADR §4 (l.229+) : texte (`Get_Value`) = `UTF_8_String` ; brut (`Get_Raw_Value`) = `String`.

---

## D. Question D — helper de test `libs/cli/tests/src/aclida_utf8_test_text.ads`

Contenu intégral (39 l.) : package `Aclida_UTF8_Test_Text` (hors namespace Aclida) avec **une seule fonction** :

```ada
function To_String_Type (Item : String) return String is (Item);
```

Documentation dans l'en-tête : « Literal wraps `To_String_Type ("...")` in the test units still compile while the API takes
`Aclida.UTF_8.UTF_8_String`: Ada resolves the overload by the expected type. The octets are unchanged. » Pas de conversion, pas de borne.

Utilisation : `use Aclida_UTF8_Test_Text;` à côté de `use String_Types;` dans les unités de test. Quand le paramètre attendu est
`UTF_8_String`, `To_String_Type ("x")` résout vers l'identité ; quand il est `String_Type`, vers `String_Types.To_String_Type`.
Fichiers qui le référencent (grep, le `.ads` se compte lui-même) : `aclida_types_constrained_floats_tests.adb`,
`aclida_constraint_introspection_tests.adb`, `aclida_types_constrained_modular_tests.adb`,
`aclida_types_constrained_fixed_point_tests.adb`, `aclida_optional_value_tests.adb`, `aclida_typed_ingress_limit_tests.adb`,
`aclida_types_constrained_integers_tests.adb`, `aclida_option_delimiter_tests.adb` (8 unités de test).

Point de vigilance : l'identité est un **pont de test**, pas une migration. Elle devra disparaître avec les `To_String_Type` des tests
quand `Arguments`/`Command_Options` passeront à `UTF_8_String` (sinon l'overload masque une erreur de type).

---

## E. Question E — `Argv_Limit`, `MAX_INPUT_LENGTH`, seams `Within_Limit` / `Ingress_Access`

**E.1 Valeurs.**
- `Argv_Limit : constant Natural := Aclida.Conversion.MAX_INPUT_LENGTH / 3;` (`libs/cli/src/aclida-cli-ingress.ads:38`).
- `Aclida.Conversion.MAX_INPUT_LENGTH = Natural'Last - MAX_FRAME_LENGTH` (`libs/common/src/aclida-conversion.ads:97`), `MAX_FRAME_LENGTH = 63`
  (exploration §3.2). Calcul : `(2 147 483 647 − 63) / 3 = 715 827 861`.
- `Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH = Natural'Last / 3` (`libs/common/src/aclida-utf_8-substitution.ads:36`) = **715 827 882**.
- Relation : `Argv_Limit` (715 827 861) < `MAX_INPUT_LENGTH` (715 827 882), écart 21 octets. `ingress.ads:20-21` : « Argv_Limit is Aclida.Conversion.MAX_INPUT_LENGTH / 3, not the seam bound Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH ».
  `text_seam.ads:47` : « Argv_Limit is at most Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH, so the bound holds for every caller. »
- Précondition de la graine : `Text_Seam.To_UTF_8_Text` (`libs/cli/src/aclida-cli-text_seam.ads:76-80`) : `Pre => Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH`.
- Précondition de la surface ingress : `Cursor_Value (…; Limit) with Pre => Limit <= Argv_Limit` (`ingress.ads:64`).
- Usages de `Argv_Limit` : 29 fichiers (`src` + `tests`) ; hors périmètre src : `aclida-cli-environment.adb:63-64`, `i18n.adb:241`, `commands-root_command.adb:9531` (exploration §3.2).

**E.2 Surcharges privées `Add_Text_Within_Limit` / `Add_Ingress_Within_Limit` (U5a, A-U5a-9).**
Déclarations dans les `.ads` (privées, hors partie publique) :
- `libs/cli/src/aclida-cli-types-constrained-enumerations-boolean_forms.ads:398-420` : 2 × `Add_Text_Within_Limit`, 2 × `Add_Ingress_Within_Limit`.
- `libs/cli/src/aclida-cli-types-constrained-floats.ads:907-941` : 3 × `Add_Text_Within_Limit` (l.907, 914, 918), 3 × `Add_Ingress_Within_Limit` (l.925, 933, 941).
- `libs/cli/src/aclida-cli-types-constrained-integers.ads:965-1003` : 3 × `Add_Ingress_Within_Limit` (l.965, 973, 981), 3 × `Add_Text_Within_Limit` (l.989, 996, 1003).
- `modular`/`fixed_point` : pas de déclaration (mentions en commentaires seulement, exploration §3.1).

Corps et appelants (le paramètre `Limit` est fourni par la surcharge publique) :
- `types-constrained-floats.adb:743-760` (définition l.743, appelée l.760 avec `Aclida.CLI.Ingress.Argv_Limit`), `:912-927`, `:1281-1298`.
- `types-constrained-integers.adb:729-750` (Ingress, l.750 avec `Argv_Limit`), `:962-979`, `:1060-1071`.
- `types-constrained-enumerations-boolean_forms.adb` (même schéma, non relu ligne à ligne).

Seams de test (`libs/cli/tests/src/`) qui exposent ces surcharges avec une limite explicite :
- `aclida-cli-types-constrained-floats-ingress_access.adb` (appels l.16, 26, 33, 43, 52, 62) ;
- `aclida-cli-types-constrained-integers-ingress_access.adb` (l.46, 56) ;
- `aclida-cli-types-constrained-enumerations-boolean_forms-ingress_access.adb` (l.31, 41, 50, 60) ;
- `aclida-cli-types-constrained-strings-ingress_access.adb` (existe ; appels non relus) ;
- `aclida-cli-arguments-ingress_access.ads/.adb` : `function Accepted (Text : String; Limit : Natural) return Boolean` (l.13 du `.adb`),
  qui appelle `Store_Ingress` (`arguments.ads:1529-1534`, non primitive, partie privée).

Appelant de tous ces seams : `libs/cli/tests/src/aclida_typed_ingress_limit_tests.adb` (`with` l.16-26 : `Floats.Ingress_Access`,
`Integers.Ingress_Access`, `Arguments.Ingress_Access`, `Boolean_Forms.Ingress_Access`, `Strings.Ingress_Access`).

Relation avec U5b : le rapport U5a (`workflow/utf8-u5a/report.md` l.159-160) prévoit que le `Pre'Class` de U5b rende ces surcharges
inutiles. **État actuel** : le `Pre'Class` de `Add_Value_From_Ingress` existe (`arguments.ads:822-830`, sur
`Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH`, pas sur `Argv_Limit`) ; `Add_Value_From_String` (`arguments.ads:809-813`) n'a **pas** de `Pre`.

---

## Limites de cette exploration

- Compte par fichiers (`grep -lw`), pas par occurrence. Les colonnes (1)-(3) ont été relues ligne à ligne pour les identifiants
  non bruités ; les colonnes (4)-(9) sont des comptes de fichiers.
- Non vérifié : type exact des champs `Env_Name`, `Long_Name`, `App_Name`, `Left_Column` dans les records d'aide/sérialisation ; corps
  de `As_UTF_8` (introuvable dans `libs/`) ; `Store_Ingress` relu seulement d'après `exploration.md`.
- Aucun build, test ou preuve lancé (consigne du lot).
