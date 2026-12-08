# Rapport « PRÊT À MERGER » — lot utf8-u3 (ingress UTF-8 : argv et environnement, octets bruts)

Branche `feat/utf8-u3-ingress-raw`, base = main = origin/main = `43c95630` (merge-base vérifié, pas de rebase
à faire), HEAD `6abd88ae`, 242 commits. Aucun trailer IA (`Co-authored-by`, `Assisted-by`, `Generated-by` : 0).
Les commits portent tous `Signed-off-by`. Rapport établi en lecture seule : `git diff 43c95630..HEAD`,
`workflow/utf8-u3/`, Serena (`find_symbol` : `Store_Environment_Ingress`,
`libs/cli/src/aclida-cli-arguments.ads:1528-1539`). Numéros de ligne = HEAD. Les codes retour des gates
viennent de `notes.md` et de l'orchestrateur, rien n'a été rejoué ici.

**Statut 2026-12-08 : VALIDÉ par l'humain** — A29 (§1.1, §1.2 validés tels quels), A30 (suppression de
waiver:3.5 acceptée, entrée orpheline de signoffs.yaml à retirer), A31 (merge + push ; HLR/LLR du §4 validées).
Voir questions.md « Q-U3-A29/A30/A31 ».

Légende : `A<n>` = décision humaine, `O-U3-<n>` = décision de l'orchestrateur, tous deux dans
`workflow/utf8-u3/questions.md` ou `notes.md`. « À VÉRIFIER » = non établi par ce rapport.

## Gates (faits vérifiés par l'orchestrateur)

- G r3, tour `pc-amd`, sur 86bc7b57, preuve SANS cache (caches renommés puis sortis du worktree) : build-dev,
  style-dev, style-release et release 0 ; test-cli 0 ; e2e 0 ; prove 0 (523 s) ; prove-diff common, style,
  reflow, layout, aclida-terminal, cli et docgen 0 ; flow 0 ; coverage 0 ; reqs 0 ; dco 0.
- pot 1 : le `.pot` est régénéré par 73fdd2f8 (seules les références `src:ligne` changent).
- Complément tour sur 82058c69 : pot 0, dco 0, reqs 0, pre-review 2 (seule la section MASKING, admise par A21
  et A22 : le preset `closing` ne transmet pas `PRE_REVIEW_ALLOW`). Pre-review local avec
  `PRE_REVIEW_ALLOW=MASKING` : 0.
- `ci-local-fast` VPS `paseo-agents` sur 82058c69 : RC 0 (2029 s, 6 jobs act réussis).
- Commits après 82058c69 : 5cd25b51 `docs(changelog)` (revue Terra aveugle SHIPS, pre-review local 0,
  validate-reqs 0 ; pas de G r3 complet pour un commit docs) et 6abd88ae `docs(workflow)`. `git diff
  82058c69..HEAD` ne touche ni `libs/`, ni `requirements/`, ni `tools/`.

---

## 1. Changements de contrat public À VALIDER par l'humain (partie visible des .ads)

Les deux premiers (1.1 Pre de longueur env, 1.2 `Read` volatile) sont issus d'O-U3-2 et annoncés pour
validation humaine dès la session 1 (notes.md l. 84-87) : aucune réponse tracée. Les suivants (1.3 à 1.13)
ont chacun leur décision humaine.

Diffs exacts : `git diff 43c95630..HEAD -- <fichier>`. Extraits des déclarations visibles ci-dessous.

### 1.1 Longueur des noms d'environnement : `Aclida.CLI.Environment` (`aclida-cli-environment.ads`)
Décision : O-U3-2 (SPARK On de `Environment`/`Env_Reader`), commit 26bf21d9. La session 1 prévoyait de les
présenter groupés à l'humain, sans blocage (notes.md l. 82-87). Aucune réponse humaine tracée : **À
VÉRIFIER**. Motif A-U2-Q1 (bornes proches de `Natural'Last`).
```ada
-- :73
type Env_Source is (Unset, Empty, Present, Oversized);          -- A3 : valeur ajoutée (voir 1.9)
-- :118-120
function Derive_Env_Name (Long_Name : String_Type; Prefix : String_Type) return String_Type
with Pre => Full_Upper_Length (Long_Name) <= Long_Long_Integer (Natural'Last) - Long_Long_Integer (Length (Prefix)) - 1;
-- :167-169
function Decode_Multi_Value (Raw : String_Type; Delimiter : Character_Type) return ...Vector
with Pre => Length (Raw) < Natural'Last;
-- :202-210
function Resolve_Effective_Name (...) return String_Type
with Pre => Env_Is_Explicit or else Is_Empty (Long_Name) or else Is_Empty (Prefix)
            or else Full_Upper_Length (Long_Name)
                    <= Long_Long_Integer (Natural'Last) - Long_Long_Integer (Length (Prefix)) - 1;
```
Le même fichier passe en `pragma SPARK_Mode (On)` (:50, il était Off).

### 1.2 `Read` volatile (`aclida-cli-environment.ads:136-138`)
Décision : O-U3-2 / O-U3-18 (état `Environment_State` en Async_Writers), même réserve qu'en 1.1.
```ada
function Read (Name : String_Type) return Env_Reading
with Volatile_Function;  --  the process environment changes asynchronously (OS_State)
```
Effet : un client SPARK ne peut appeler `Read` que dans les contextes admis pour une fonction volatile (RM
7.1.2). Un client non SPARK n'est pas touché. Notes : `Volatile_Function` a été **rejeté** pour
`Aclida.OS_Ingress` (O-U3-18), mais gardé ici.

### 1.3 A5 — `Add_Value_From_Ingress` : `Pre'Class` affaiblie (`aclida-cli-arguments.ads:822-831`)
Décision : A5 (humain, 2026-12-05, réponse à Q-U3-C2bis, option A). À ne pas confondre avec la décision A5
de l'ADR.
```diff
    with
      Pre'Class =>
        (if To_UTF_8 (Value)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
-       then
-         Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
-         and then Aclida.UTF_8.Substitution.To_Well_Formed (Raw)
-                  = Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Value)));
+        then Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH);
```
Raison : un alias traduit (`yes`, `1`) a un brut différent du texte (`true`).

### 1.4 A2 — `Aclida.CLI.Native_Vectors` : de l'instance `Indefinite_Vectors` à un type privé SPARK
Décision : A2 (2026-12-04), commits d47ddead, 86a991fe. Même nom de paquet, `Run` et ses appels inchangés.
```ada
package Aclida.CLI.Native_Vectors with SPARK_Mode is                          -- :31-34
   type Vector is private with Default_Initial_Condition => Length (Vector) = 0;   -- :40
   MAXIMUM_LENGTH : constant Ada.Containers.Count_Type := ... (Positive'Last);      -- :43
   function Empty_Vector return Vector with Global => null, Post => Length (Empty_Vector'Result) = 0;   -- :46-47
   function Length (Container : Vector) return Ada.Containers.Count_Type with Global => null;
   function Element (Container : Vector; Index : Positive) return String
     with Global => null, Pre => Index <= Natural (Length (Container)), Post => Element'Result'First = 1;
   procedure Append (Container : in out Vector; Item : String)
     with Global => null, Pre => Length (Container) < MAXIMUM_LENGTH,
          Post => Length = Length'Old + 1 and then Element (last) = Item and then (anciens éléments inchangés);
```
Perdus (acceptés par A2) : curseurs, `for … of`, indexation `V (I)`. `Empty_Vector` est une **fonction**
(c'était une constante). `Native_Vectors` est importé publiquement par `Aclida.CLI.Arguments`, `Context`,
`Constrained.*`.

### 1.5 `Get_Raw_Values` et `Get_Raw_Value` sur l'argument (A1, A2)
Décision : A1 (« B, tous les miroirs »), A5 (portée typée ou chaîne), A2 (type de retour).
- `aclida-cli-arguments.ads:1402-1403` : `function Get_Raw_Value (Argument_Instance : Argument_Access) return
  String with Post => Get_Raw_Value'Result'First = 1;`
- `aclida-cli-arguments.ads:1411` : `function Get_Raw_Values (Argument_Instance : Argument_Access) return
  Aclida.CLI.Native_Vectors.Vector;` (sans Post).
- Familles typées, même forme : `Get_Raw_Value` (Pre `Has_Value`), `Get_Raw_Value_At` (Pre `Index <=
  Value_Count`, Post `'First = 1`), `Get_Raw_Values` (Post : longueur = `Value_Count` et `Element (R, I) =
  Get_Raw_Value_At (Arg, I)`) : integers :746/:755/:763, modular :721/:730/:738, floats :722/:731/:739,
  fixed_point :723/:732/:740, enumerations :722/:731/:739 (booleans par instanciation d'`Enumerations`), strings
  :921 et :929 (déjà publics sur main) + `Get_Raw_Values` :937 (Post analogue).
- Nit (non bloquant) : `enumerations.ads:716` garde le commentaire « Gets all typed values as a vector. »
  au-dessus du nouveau `Get_Raw_Value`, alors que `Get_Values` (:746) est plus bas. Le commentaire est mal
  placé.
- Changement de comportement public : la règle du brut devient la provenance (A1, A-U2-7 option C), voir
  `strings.ads:910-917`, ADR-0045 §4, CHANGELOG « Changed ».

### 1.6 A6 — paramètre `Raw` (`Context.Record_Occurrence`, `Command.Options.Make_Occurrence`)
Décision : A6 (« P », 2026-12-05). `Add_Value (Opt, Value)` inchangé, pas de surcharge. Étendu par A28
(1.12).
```diff
 -- aclida-cli-command-options.ads:569-579
      Has_Value       : Boolean;
      Value           : String_Type;
+     Raw             : String;
      Origin_Id       : Command_Id_Extended;
-    Is_Continuation : Boolean) return Recorded_Option
+     Is_Continuation : Boolean;
+     Is_Negated      : Boolean) return Recorded_Option      -- A28
 -- aclida-cli-context.ads:591-603 : Record_Occurrence gagne Raw (:600) puis Is_Negated (:602), mêmes positions
```

### 1.7 A7 — `Option_Values` imbriqué et `Extended_Option.Values` (A4)
Décision : A4 (2026-12-04) puis A7 (paquet imbriqué, 2026-12-05). `aclida-cli-command-options.ads:155-193`.
```ada
package Option_Values is
   type Stored_Value is private;
   function Text (Item : Stored_Value) return String_Type;
   function Raw  (Item : Stored_Value) return String with Post => Raw'Result'First = 1;
   function Make (Value : String_Type; Octets : String) return Stored_Value
     with Post => Text (Make'Result) = Value and then Raw (Make'Result) = Octets;     -- --@covers llr_8_parse.63
   function Equal (Left, Right : Stored_Value) return Boolean
     with Global => null, Post => Equal'Result = (Text (Left) = Text (Right) and then Raw (Left) = Raw (Right));
private ... record Text_Value, Raw_Value : String_Type
end Option_Values;
package Stored_Value_Vectors is new SPARK.Containers.Formal.Vectors (Index_Type => Positive,
   Element_Type => Option_Values.Stored_Value, "=" => Option_Values.Equal);
subtype Stored_Value_Vector is Stored_Value_Vectors.Vector;
-- :225
-     Values     : Value_Vector (Max_Stored_Values);
+      Values     : Stored_Value_Vector (Max_Stored_Values);
```
Les Post de `Make_Flag` (:260) et `Make_Option` (:303) passent de `Value_Vectors.Length` à
`Stored_Value_Vectors.Length`. `Value_Count` (:445) et `Get_Value_At` (:449) gardent leur signature.
`Value_Vectors`/`Value_Vector` restent déclarés (utilisés par `Get_Option_Chain`).

### 1.8 Getters bruts sur `Extended_Option` et `Option_Result` (A1)
Décision : A1.
```ada
-- command-options.ads:454-456
function Get_Raw_Value (Opt : Extended_Option) return String
  with Pre => not Is_Flag (Opt), Post => Get_Raw_Value'Result'First = 1;
-- :458-461
function Get_Raw_Value_At (Opt : Extended_Option; Index : Positive) return String
  is (Option_Values.Raw (Stored_Value_Vectors.Element (Opt.Values, Index)))
  with Pre => Index <= Value_Count (Opt), Post => Get_Raw_Value_At'Result'First = 1;
-- context.ads:453-454
function Get_Raw_Value (Result : Option_Result) return String
  with Pre => Has_Bound_Value (Result), Post => Get_Raw_Value'Result'First = 1;
```
Aussi : `Argument` et `Environment_Variable` : `Add_Value_From_Ingress` redéfinie en public (voir 1.10).
`Option_Result` (privé) gagne `Raw_Value`.

### 1.9 A3 — `Env_Source.Oversized` et `Oversized_Env_Diagnostic`
Décision : A3 (2026-12-04). `environment.ads:73` (voir 1.1) ;
`aclida-cli-commands-root_command-internal.ads:76` : `function Oversized_Env_Diagnostic return
Aclida.CLI.Diagnostics.Diagnostic;` (paquet `Internal`, destiné aux tests).

### 1.10 A24 — Post publique sur deux `Add_Value_From_Ingress` concrets (42b26b53)
Décision : A24 (« A », 2026-12-06). Redéfinitions rendues **visibles**, Post spécifique (pas `'Class`).
```ada
-- aclida-cli-arguments.ads:1096-1105 (Argument)  et  :1513-1522 (Environment_Variable, non-dispatching)
overriding procedure Add_Value_From_Ingress (Argument_Instance : in out Argument | Environment_Variable;
      Value : String_Type; Raw : String; Outcome : out Aclida.CLI.Types.Validation_Result)
with Post => (if To_UTF_8 (Value)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
              then Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome));
```
Conséquence : 12 gardes `Is_Ok` numériques supprimées (68dcae46). Les 4 gardes de `boolean_forms` relèvent
d'A26 (borne privée, aucune API).

### 1.11 A27 — `Store_Environment_Ingress` (a401b2c6)
Décision : A27 (« A », 2026-12-07). Procédure publique **non primitive**
(`aclida-cli-arguments.ads:1524-1539`).
```ada
procedure Store_Environment_Ingress
  (Argument_Instance : in out Environment_Variable'Class; Value : String_Type; Raw : String;
   Outcome : out Aclida.CLI.Types.Validation_Result)
with Pre  => (if To_UTF_8 (Value)'Length <= MAX_INPUT_LENGTH then Raw'Length <= MAX_INPUT_LENGTH),
     Post => (if To_UTF_8 (Value)'Length <= MAX_INPUT_LENGTH then Is_Ok (Outcome));
```
L'override public de 1.10 et les 6 familles typées l'appellent (revue Terra aveugle 18bb024e SHIPS).

### 1.12 A28 — `Is_Negated` (4f1475ce, 86206ca5)
Décision : A28 (« A », 2026-12-07). Les deux déclarations publiques gagnent **ce seul** paramètre :
`Context.Record_Occurrence` (`context.ads:602`) et `Command.Options.Make_Occurrence`
(`command-options.ads:579`), voir 1.6. Comportement : `--no-x` se lit `false` (texte et brut) dans le contexte ;
llr_8_parse.66 réécrite. Revue Terra aveugle 029327bd SHIPS.

### 1.13 A16 — `Aclida.OS_State` (nouveau paquet public, `libs/common/src/aclida-os_state.ads:30-39`)
Décision : A16 (« A », 2026-12-06). Aucune opération ni type, deux états abstraits seulement.
```ada
package Aclida.OS_State with SPARK_Mode,
  Abstract_State => ((Environment_State with External => Async_Writers),
                     (Argument_State with External => Async_Readers)),
  Initializes => Argument_State, Elaborate_Body is end Aclida.OS_State;
```
Corps vide, `SPARK_Mode Off` (voir §3). Aucun appelant `libs/cli` modifié. Pas d'ADR (plan.md).

### 1.14 Changements de .ads **non rattachés à une décision A/O explicite** (à valider ou à écarter)
1.  **`Aclida.UTF_8` (`libs/common/src/aclida-utf_8.ads`, −64 lignes)** : la partie *privée* (5 lemmes
   fantômes `Lemma_Same_Width`, `Lemma_Covered_Inside`, `Lemma_Covered_Transfer`, `Lemma_Next_Sequence`,
   `Lemma_Single_Sequence`) est retirée. Elle migre vers `Aclida.UTF_8_Lemmas` (paquet privé, commit 2b7471b1
   « move UTF-8 coverage lemmas to a private sibling »). **Aucune ligne visible ne change.** Rattachement :
   travail de preuve A10/A12/A14 ; pas de décision dédiée. Le diff se vérifie par `git diff 43c95630..HEAD
   -- libs/common/src/aclida-utf_8.ads`.
2.  `aclida-utf_8-substitution.ads` : commentaire seul (O-U3-19, notes.md l. 515). Même nature :
   `aclida-cli-i18n.ads`, `aclida-cli-ingress.ads`, `-completion-install.ads`, `-completion-shells-detect.ads`
   (commentaires, plus l'en-tête de `environment.ads`).
3.  **Exemple public** `libs/cli/examples/raw_argv_demo/src/raw_argv_demo_handler.ads` : l'argument `path`
   reçoit `Env_Name => "RAW_ARGV_DEMO_PATH"`, `Env_Is_Explicit => True` (sous-lot B, e2e env). Ce n'est pas
   l'API du framework.
4.  Nouveaux paquets **privés** (aucune API publique) : `Aclida.OS_Ingress`, `OS_Ingress_Decoding`,
   `OS_Ingress_Value`, `UTF_8_Boundaries`, `UTF_8_Decoded`, `UTF_8_Decoding`, `UTF_8_Lemmas`, `UTF_8_Steps`,
   `UTF_8_Walk` (libs/common) ; `Aclida.CLI.Env_Decisions`, `Env_Fields`, `Env_Reader`, `Env_Text` (libs/cli).
   `Aclida.UTF_8_Decoded.Properties` et `Aclida.UTF_8_Walk.Lemmas` sont des enfants publics de parents privés,
   donc invisibles hors de leur hiérarchie. `Aclida.CLI.Stored_String_Vectors` était déjà privé (O-U3-26 :
   Pre allégée, `Rebase` ajouté).
5.  Le reste des `.ads` modifiés est en partie privée (`Raw_Strings`, `Raws`, `Store_Typed`, `Add_Raw`,
   `Add_Env_Ingress_Bounded`, `Parse_And_Store`, `Store_Ingress`, `Toggle_Set`, `Ingress_Text_Limit`). Vérifié
   : aucune n'est avant le mot `private`. Les enfants de test `*-ingress_access.ads` sont sous `tests/src`.
6.  Build : `libs/common/aclida_common.gpr` et `libs/style/aclida_style.gpr` (`Host_OS`, `src/posix` ou
   `src/windows`) ; `src/windows/` n'existe pas, donc un build Windows échoue jusqu'à U3w (écrit dans le
   .gpr). `Makefile` (inventaire par crate ; binaire common lancé avec l'argument `café` sous couverture :
   hors « tests seulement », relu par Terra, jugé correct), `tools/merge_inventories.py` (P2 suivi : chemins
   absolus), `tools/ci/siblings.txt` (pin anystring c5ca8f6, voir §6).

CHANGELOG : la lacune relevée plus tôt (aucune entrée pour `Oversized`, les Pre env, `Read` volatile,
`Aclida.OS_State`, `Store_Environment_Ingress`, la Post A24, les getters bruts typés, `Native_Vectors`, A5) est
résolue par 5cd25b51 (`docs(changelog)`).

---

## 2. Politiques d'assertion locales

Autorisation : A15 (« oui », `Assertion_Policy (Ghost => Ignore)` limité aux unités concernées, précédent
`aclida-utf_8-case_mapping.ads:38`, sans toucher `Global_Configuration_Pragmas`). Arbitrage : notes.md l.
516-519, 551-559 (Terra r2 a4f8aa5b : « 17 sites » ; le refus de r1 42cca190 a été réfuté, non compté).
Les extensions `Post`/`Pre`/`Loop_*`/`Assert` au-delà de `Ghost` sont l'arbitrage « Pre/Post => Ignore » de
session 6, à reconfirmer : **À VÉRIFIER** (la trace de l'arbitrage est dans notes.md l. 551-559, pas dans
questions.md).

17 sites ajoutés par le diff (`git diff 43c95630..HEAD -U0 | grep Assertion_Policy`, recoupé par `git grep` à
HEAD) :

- 1 `libs/common/src/aclida-os_ingress_decoding.ads:44` : `Ghost => Ignore, Post => Ignore`
- 2 `libs/common/src/aclida-os_ingress_decoding.adb:15-16` : `Ghost, Post, Loop_Invariant, Assert, Loop_Variant
  => Ignore`
- 3 `libs/common/src/aclida-utf_8-substitution.adb:19` : `Ghost => Ignore`
- 4 `libs/common/src/aclida-utf_8_boundaries.ads:34` : `Ghost => Ignore`
- 5 `libs/common/src/aclida-utf_8_boundaries.adb:13` : `Ghost => Ignore`
- 6 `libs/common/src/aclida-utf_8_decoded.ads:30` : `Ghost => Ignore`
- 7 `libs/common/src/aclida-utf_8_decoded.adb:11` : `Ghost => Ignore`
- 8 `libs/common/src/aclida-utf_8_decoded-properties.ads:30` : `Ghost => Ignore`
- 9 `libs/common/src/aclida-utf_8_decoded-properties.adb:14` : `Ghost => Ignore`
- 10 `libs/common/src/aclida-utf_8_decoding.ads:32` : `Ghost => Ignore, Post => Ignore`
- 11 `libs/common/src/aclida-utf_8_decoding.adb:18-25` : `Ghost, Pre, Post, Loop_Invariant, Assert,
  Loop_Variant => Ignore` (**seul site avec `Pre => Ignore`**)
- 12 `libs/common/src/aclida-utf_8_steps.ads:34` : `Ghost => Ignore`
- 13 `libs/common/src/aclida-utf_8_steps.adb:13` : `Ghost => Ignore`
- 14 `libs/common/src/aclida-utf_8_walk.ads:34` : `Ghost => Ignore`
- 15 `libs/common/src/aclida-utf_8_walk.adb:11` : `Ghost => Ignore`
- 16 `libs/common/src/aclida-utf_8_walk-lemmas.ads:24` : `Ghost => Ignore`
- 17 `libs/common/src/aclida-utf_8_walk-lemmas.adb:11` : `Ghost => Ignore`

Préexistants sur main, hors diff : `case_mapping` (.ads:38, .adb:12-13), `simple_case` (.ads:38, .adb:14-15),
`utf_8-validation.adb:13`, et deux `pragma Assertion_Policy (Pre => Check)` dans
`libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:366,915`. Aucun changement de `.gpr`/`.adc` sur
les politiques (`Global_Configuration_Pragmas` intact). Autres moyens d'inhibition (`pragma Check_Policy`,
`-gnata`) : aucun trouvé dans le diff. Effet : GNATprove garde les obligations (A15) ; à l'exécution, les
`Pre`/`Post` fantômes de ces unités privées ne sont plus vérifiés. Note notes.md l. 581 : la Pre
`Text'First=1` de `Native_Value` n'est vérifiée à l'exécution qu'aux sites SPARK.

---

## 3. Dérogation MASKING et baseline de couverture

### 3.1 MASKING — A22 (« oui », 2026-12-06), commit 30de9c2e
`PRE_REVIEW_ALLOW="MASKING"` pour ce lot, limité à 2 sites ; tout autre site MASKING = arrêt. Listés dans
`docs/proof/boundaries.md` (+34 lignes, B-OS-1 et B-OS-2, avec justification A16 et ADR-0045 §4.1) :
- **B-OS-1** `libs/common/src/aclida-os_state.adb:13`, corps vide `SPARK_Mode Off` (la spec a `Elaborate_Body`,
  donc exige un corps).
- **B-OS-2** `libs/common/src/posix/aclida-os_ingress.adb:30`, `SPARK_Mode Off` : liaison `Ada.Command_Line` /
  `Ada.Environment_Variables`, contrats de la spec **admis et non prouvés** contre ce corps.

Vérifié par le codeur (session 11, l. 920-925) : `pre-review BASE=main` + MASKING = exactement ces 2 sites.
Lors du gate r3 le preset `closing` ne passe pas `PRE_REVIEW_ALLOW`, d'où le `MASKING` listé en échec (sites
A22 + `coverage_baseline.json`) : état admis, pas un 3e site. Précédent : O-U3-1 avait refusé une
dérogation globale (Q-U3-5). `Env_Text` et `Environment.Internal` sont passés en SPARK On. Remarque :
`boundaries.md` garde 112 lignes > 120 colonnes préexistantes (non touchées).

### 3.2 Baseline de couverture — A21 (« oui », 2026-12-06), commit 51707a35, diff exact
```diff
--- a/tools/coverage_baseline.json
+++ b/tools/coverage_baseline.json
@@ -45,7 +45,8 @@
     "aclida-cli-parsing-tokens.ads": 8,
     "aclida-cli-shortcuts.adb": 28,
     "aclida-cli-suggestions.adb": 14,
-   "aclida-cli-types-constrained-booleans.adb": 20,
+    "aclida-cli-types-constrained-booleans.adb": 22,
+    "aclida-cli-types-constrained-enumerations-boolean_forms.adb": 10,
     "aclida-cli-types-constrained-enumerations.adb": 98,
```
Rien d'autre dans la baseline (conforme à A21). Le gate r3 a mesuré `coverage` RC 0, « none grown »
(notes.md l. 968). Pas d'exemption Xcov (O-U3-22, approuvé). Pas de baseline de preuve touchée
(`tools/proof_baseline/` absent du diff).

---

## 4. HLR/LLR nouvelles ou modifiées, à valider par l'humain

Aucune LLR/HLR existante n'est modifiée en place (les diffs `requirements/llr/*.yaml` et
`requirements/hlr/*.yaml` ne contiennent que des ajouts). CONOPS inchangé. Décisions citées en
`meta.decision`.

**HLR (actives, `status: implemented`)** — A11 (« A ») pour .12 et .7, A1 pour .11 et .6 :
- `hlr_2_cli_parsing.11` : valeur argv ≤ limite, mal formée UTF-8 sous POSIX : texte U+FFFD et octets reçus
  comme valeur native.
- `hlr_2_cli_parsing.12` : valeur argv > limite : rejet avec exactement un diagnostic d'usage (source CONOPS
  §3.5 et §7.1).
- `hlr_6_cli_env_config.6` : même règle pour une variable d'environnement, `HOME` et `XDG_*` inclus.
- `hlr_6_cli_env_config.7` : variable d'environnement > limite : présente, texte indisponible.

**HLR backlog modifiées** (partie Windows seule gardée, U3w) : `hlr_2_cli_parsing_backlog.1`,
`hlr_6_cli_env_config_backlog.1`, `llr_17_env_backlog.1` (reformulées), `llr_8_parse_backlog.1` et `.2`
supprimées, backlog renumérotée. **LLR `llr_8_parse` (13 nouvelles)** :
- .57 : texte Algorithme R de chaque argument ≤ limite (POSIX), avant tokenisation.
- .58 : octets reçus conservés, via `Get_Raw_Value`, `_At`, `Get_Raw_Values` (un élément par valeur, borne
  1).
- .59 : brut d'une valeur liée = octets de l'élément entre les frontières scalaires (règle de provenance,
  A1).
- .60 : valeur sans octets reçus (littéral de raccourci, implicite, défaut, provider) : UTF-8 du texte.
- .61 : valeur argv > limite : un diagnostic d'usage, sans conversion ni handler.
- .62 : argument sans valeur ni défaut : `Get_Raw_Values` vide.
- .63 : une valeur d'option stockée garde son texte et ses octets reçus (`Option_Values.Make`, A7).
- .64 : brut d'une option non-flag à l'index (`Extended_Option.Get_Raw_Value_At`).
- .65 : brut d'un `Option_Result` = octets de l'occurrence visée, sinon UTF-8 du texte.
- .66 : **réécrite par A28** : un flag a pour texte et brut l'UTF-8 de la valeur booléenne de l'occurrence
  (`true`/`false`). Décision `meta.decision` A28.
- .67 : le lexer donne au jeton de valeur ses frontières dans le texte décodé de l'élément.
- .68 : tranche d'octets entre deux frontières scalaires = exactement ces octets (preuve).
- .69 : décodage d'une tranche = tranche du décodage du tout (preuve).
- .70 : valeur native d'une valeur analysée = tranche des octets de son origine, ou son texte si pas d'origine
  ou texte vide.

**LLR `llr_17_env` (11 nouvelles)** :
- .35 : variable ≤ limite sous POSIX : mêmes texte et brut qu'argv.
- .36 : variable > limite : présente ; chaque lecteur qui convertit rejette avec un diagnostic d'usage (A3).
- .37 : chemins d'installation depuis `HOME`/`XDG_*` : octets exacts, variable vide = non définie (A5).
- .38 : variable délimitée : un brut par champ, champs vides et mal formés inclus.
- .39 : argv et env fournis pour la même entité : la ligne de commande gagne et garde ses octets.
- .40 : > limite, lecteur de présence seule : lie la présence, sans conversion.
- .41 : > limite, lecteurs de complétion (curseur, nom du shell) : aucun texte, repli.
- .42 : > limite, variable de locale : sautée sans diagnostic, comme vide.
- .43 : > limite, prérequis d'environnement : présente, jamais égale à l'attendue.
- .44 : > limite, détection du shell : aucun texte, comme un candidat vide (formulation A13).
- .45 : chaîne de locale entièrement absente, vide ou > limite : locale vide détectée. Plus :
  `docs/adr/0045-utf8-string-type.md` (+ §4 portée A5, ligne de table U3-A1),
  `docs/guide/reference/api-command.md`, `docs/requirements-migration-map.md`. 7 TAG-GAP ouverts et 52 tests
  common non tracés signalés en session 6 (notes.md l. 580) : **À VÉRIFIER** après le gate r3.

---

## 4 bis. Points à valider par l'humain

**Validé** : A30 (2026-12-08) accepte la suppression ; A29 couvre §1.1/§1.2 ; A31 couvre §4.

### `waiver:3.5` supprimé en entier

- Commit 8d5e0b5f (2026-12-05). Motif du commit : la feuille CONOPS 3.5 est désormais réalisée par
  `hlr_2_cli_parsing.11` et `hlr_6_cli_env_config.6`, et `validate-reqs` signale `W-TRACE-WAIVER-REDUNDANT`.
- Écart : `plan.md:57` (ligne E) prévoyait « waiver CONOPS 3.5 réduit à U3w ». Le waiver est supprimé,
  pas réduit. La partie Windows reste en backlog (`hlr_2_cli_parsing_backlog.1`,
  `hlr_6_cli_env_config_backlog.1`, `llr_17_env_backlog.1`).
- Aucune décision humaine ne couvre cette suppression.
- Entrée orpheline : `requirements/signoffs.yaml:17-19` (`item: waiver:3.5`, digest `478db0be…`, signé le
  2026-12-02). Le sign-off est réservé à l'humain : ni lu pour être modifié, ni touché par ce lot.

Diff exact (`git diff 43c95630..HEAD -- requirements/trace_waivers.yaml`) :

```diff
--- a/requirements/trace_waivers.yaml
+++ b/requirements/trace_waivers.yaml
@@ -9,14 +9,6 @@ waivers:
       Q-B), whose LLRs are approved and land from sub-lot K3 on
       (workflow/ki-051-root-ownership/PLAN.md). The waiver is removed when the
       umbrella moves to hlr_1_cli_commands.10.
- - leaf: "3.5"
-   reason: >-
-     backlog: realized only by hlr_2_cli_parsing_backlog.1,
-     hlr_6_cli_env_config_backlog.1 and hlr_13_nfr_backlog.5 (leaf added by
-     human decision 2026-12-01, utf8-string-type A6), whose LLRs are approved
-     and land with sub-lots U0, U3 and U3w (workflow/utf8-string-type/). The
-     waiver is removed when the umbrellas move to hlr_2_cli_parsing,
-     hlr_6_cli_env_config and hlr_13_nfr.
   - leaf: "7.3"
     reason: >-
       backlog: realized only by hlr_13_nfr_backlog.1 (NFR-PERF-001, -002,
```

### Autres points

- Les Pre de longueur env et `Read` volatile (§1.1, §1.2) : voir §1.
- Sorts de `Has_Typed_Value` (annexe 1) et des `config/*` partagés (annexe 4) : décision du parent ou de
  l'humain.

---

## 5. Défauts préexistants sur main corrigés dans U3

- **A23** (humain, 2026-12-06 ; défaut O-U3-25) : une variable d'environnement seule sur un type `Fixed_Point`
  ou `Modular` donnait `Value_Count = 0`, `Get_Value` levait `Constraint_Error`, alors que `Has_Value` était
  vrai. Corrigé par e76b0e36 (corps privés, branche environnement). Vérifié sans le défaut pour floats,
  integers, enumerations, strings, booleans (Terra aveugle db856ec2). CHANGELOG « Fixed » : « Typed values of
  `Fixed_Point` and `Modular` types (a defect already on `main`)… » (0a7b39c2, `CHANGELOG.md:~433`).
- **A28** (humain, 2026-12-07 ; défaut introduit par 4f6f6f2c, confirmé par blame sur 43c95630) :
  `--no-color` se lisait `true` dans `Context.Get_Local_Option` (texte et brut) alors que `Args.Get_Flag =
  False`. Corrigé par 4f1475ce + 86206ca5 (`Is_Negated`, voir 1.12). CHANGELOG « Fixed » : « Flag given as
  `--no-x` (a defect already on `main`, 4f6f6f2c)… » (`CHANGELOG.md:~430`). Test `Root.Run` dans les deux
  polarités (le test rouge d4b84ee6 et son revert d4e64714 ont été retirés par le rebase, arbre identique).

---

## 6. Annexes

1.  **`Strings.Has_Typed_Value` sans branche environnement** :
   `libs/cli/src/aclida-cli-types-constrained-strings.adb:1420-1429` ne teste que `String_Argument` et
   `String_Option` (ni `String_Environment_Variable`). Ses appelants (:1704, :1778, :1879, :2010, :2145) en
   dépendent pour le système de contraintes typées. Incohérence potentielle, **hors périmètre U3**
   (notes.md l. 743) ; `Get_Typed_Value` est dans le même cas. Non corrigé.
2.  **`waiver:3.5` orphelin** : voir §4 bis (suppression du waiver, `signoffs.yaml:17-19`).
3.  **anystring `c5ca8f6` publié** (A17, A19) : master GitHub `adarium-labs/anystring` = c5ca8f6 (rebasé sur
   d13a3ef, ajoute la Post d'aller-retour des octets de `To_String_Type`/`To_UTF_8`, A8).
   `tools/ci/siblings.txt` pointe dessus (commit 2f95f2ab). Bare `~/git/anystring.git` de la tour et du VPS :
   master créé à c5ca8f6 (A19). Pas de CI GitHub dans anystring (notes.md l. 626). Checkouts partagés
   local/tour/VPS au même commit (A18) ; le local a `.serena/project.yml` modifié (constaté : seule
   modification de `~/workspaces/anystring`).
4.  **Config umwi/vss modifiées par des builds partagés** (constaté en lecture seule, 2026-12-07) :
   `~/workspaces/umwi` : `config/umwi_config.ads|gpr|h` modifiés (+ `.serena/` non suivi) ;
   `~/workspaces/vss_text` : `config/vss_text_config.gpr` modifié. Non touchés par ce lot (A25-bis le confirme
   pour `config/umwi_config.*`). Ce sont des fichiers générés par Alire lors de builds depuis plusieurs
   worktrees. **À VÉRIFIER** : s'ils doivent être restaurés avant de merger (le dépôt Aclida lui-même
   n'est pas touché).
5.  **Écrivain « GNAT Lib v15 » inconnu** : un `.ali` « GNAT Lib v15 » (15:18, 2026-12-06) est apparu hors
   worktree dans `umwi/obj/release/gnatprove`, recopié dans `umwi/lib/gnatprove`, d'où « Corrupted ali » et
   `prove` RC 1 (A25, A25-bis). Mis à la corbeille deux fois (runner fe08edd5 ; runner 78ac1acf).
   `umwi/obj/release/gnatprove` a été **recréé** à 00:08 par un run sans lien causal établi (notes.md l.
   858). Le gate r3 a donné prove 0. **Écrivain jamais identifié** (ni `ps`, ni PATH, ni autres worktrees
   tracés). Aujourd'hui `umwi/lib/gnatprove` contient des dossiers du 2026-12-07 08:31 (sain d'après le gate).
   Cache `.proof-cache` de common jugé non fiable (notes.md l. 507) : preuves de clôture sans cache. Même
   constat pour `vss_text/.objs/release/static/gnatprove` (SPARK 15, 2026-11-09) : source des erreurs docgen
   vss, résolue par la corbeille du cache docgen du worktree, vss_text non touché.
6.  **Worktree `anystring-pin-d13a3ef` partiellement obsolète** (notes.md l. 598, 650) : lot « anystring pin
   bump » gelé ; son pin d13a3ef est absorbé par U3 (c5ca8f6 ⊃ d13a3ef). Présent à
   `~/.paseo/worktrees/2sulhz1d/anystring-pin-d13a3ef` ; **non touché**, décision du parent/humain (A18). Le
   worktree `~/workspaces/anystring-pin-d13a3ef` n'existe pas. La branche anystring
   `feat/string-type-eq-equivalence` (d13a3ef) reste sur la tour.
7.  Divers : (a) tests G1 non relus par Terra (notes.md l. 650), probablement couverts depuis par les revues G2
   et A24 : **À VÉRIFIER** ; (b) revue A16 : 5 P3 de conformité (Terra 48a0f836) sans correctif ; (c) les
   lecteurs `Ada.Environment_Variables` de `style`, `aclida_terminal` et `docgen` restent hors U3 (plan.md) ;
   `Exit_Status` d'anystrings reste jusqu'à U7.

---

## 7. Compteurs de refus par tâche (notes.md)

- **A (seam + env)** : refus 2 puis 0, 2 Haiku (9bdb1867), escalade Sonnet 5ffcac05, SHIPS r3 Terra f47b756a
- **B** : refus 0, SHIPS r1 Terra c3586534
- **C** : refus 0, SHIPS r1 Terra 7f024f07
- **C2a / C2b** : refus 0 / 0, C2b : r1 7e229f23 « procédural », non compté ; SHIPS r2 dd982081
- **D** : refus 1, r1 43e6f144 (test délimiteur multi-octets) ; SHIPS r2 03ac84a4
- **E (exigences)** : refus 6, 3 Haiku/Sonnet, puis Opus 2/2 (+ exception humaine A13 pour .44) ; SHIPS r8
  (Terra 85de1932)
- **A10-1, A10-2** : refus 0, blocages de codeurs comptés à part (Haiku 1, Sonnet 1, Opus réussi)
- **A14 (+O-U3-18, A12-2)** : refus 0, r1 42cca190 et r2 a4f8aa5b réfutés, non comptés ; SHIPS
- **A16** : refus 0, SHIPS r1 48a0f836
- **anystring A8** : refus 0, SHIPS r1 94b4ff8b, r2 e6aa817a
- **A20 / G1b** : refus 0 / 0, SHIPS dc565796 ; SHIPS 3a84dad9
- **A24** : refus 0, SHIPS 7208092c
- **G2** : refus 3, Haiku 2/2 (43711c1b, 2873e073) ; Sonnet 1/2 (6dd0572f, 3b6f68ee..4f1475ce) ; fin SHIPS
  029327bd (A28 + O-U3-31)
- **A27** : refus 0, SHIPS 18bb024e
- **« preuve os_ingress »** : refus 1, 8201c9a3 (wrappers POSIX sans la Pre de longueur, O-U3-33) ; SHIPS
  dc6d9b6e
- **A28 + O-U3-31** : refus (compté dans G2), DO NOT SHIP 6dd0572f (Sonnet 1/2) corrigé par a46c1f18 ; r2
  Terra 029327bd SHIPS
- **CHANGELOG (5cd25b51)** : refus 0, revue Terra aveugle SHIPS

Échelle (notes.md) : 2 refus Haiku → Sonnet ; 2 refus Sonnet → Opus ; 2 refus Opus → parent. G2 est à
Haiku 2/2, Sonnet 1/2.

---

## 8. Commits (242, base 43c95630 → HEAD 6abd88ae ; liste complète : `git log --reverse 43c95630..HEAD`)

Répartition (240 commits au 82058c69) : docs 134 (dont ~100 `docs(workflow)`), test 39, feat 22, refactor 18,
fix 17, style 6, chore 3, build 1.

**Seam OS et lecteurs d'environnement (sous-lot A)** : d7798c77 seam privé, 70a62e0b argv via le seam, eabe101c
texte et frontières, d72f5ee3 install HOME/XDG bruts, 6df69afa, 469e1101, f91a00bf, c3fca43e, d0eed7b7,
f3483266, 5e1277a9, 4fc6e4fb, 6f672460, b7a4b13b, cdbcc5f9, e87a2379, 7157ee39, 6b97efbd, b0b04dab, 1e7de3ec,
26bf21d9 (Environment/Env_Reader SPARK On).

**Brut de l'environnement (B)** : f3ea1ea8, 53199941, 5ee26c10, e0b9583a.

**Miroirs bruts (C)** : 0dafb6e3, 09f640e5, 5e93904c, b4dd7946, 41b8d6e8, 5f348b2a, 712d2152, 435d1056,
9c4045c5, 8ef55bfd, 653347c5.

**Miroirs étendus (C2 : A1, A2, A4, A6, A7)** : d47ddead, 43b77f50, 86a991fe (Native_Vectors) ; 3c16f383,
d20d4ab2, e8b26a3b (options) ; 0ee1f38d.

**Règle de provenance (D)** : 3b48e2c5, 6c4b95ac, 99ba2249, 465ffb2a (jeton de valeur d'un préfixe d'option).

**Preuve du découpage brut (A10, A12, A14, A16, O-U3-18/32/33)** : 2b7471b1, ef4d840e, 845ff40e, b8dcc5e1,
5f353505, f2f0f4db, 53c4f83d, 6dff1e40, c5d3f781.

**Exigences et traçabilité (E)** : 8d5e0b5f, f899b05c, f1b3a940, 3880af4e, c3e7dd0f, 475d253f, 9bf1a9cf,
71f84a23, a65c0b34, 7cedf587, b5072270, efec1554, 56223785, a5528f39, e9e79955, 19f0e684, 7b77868c, 1c11cd12,
53e88e70, f9697931, 59fb38bf, 64a3cc36, 8f3fb24f (llr_8_parse.66 reflow).

**Défauts préexistants et vides bruts (A20, A23, O-U3-23..28)** : e76b0e36 (A23), 0b6fc3b7, 25d3c0b2,
76801662, 49effb88, d9a4a44e, c81af189, 0a7b39c2 (CHANGELOG A23), b847c60c, 68dcae46, 47f14b27, a89e0564
(boolean_forms, A26), 6aa2dd7f, af8c8766, 63a42533.

**Contrat public A24/A27** : 42b26b53 (A24), a401b2c6 (A27).

**Couverture et tests G1/G2** : 25d6845e, 6e62ef41, 093760d4, 54c49fec, 3637fefa, 07bff14f, 700336ff, 28b1f758,
560720ef, ac991fe2, 1cc1dfb2, cc45d16a, 02eb83e9, 5eec7ff0, d8bff302, 665a651d, 5e49504f, 832b0ea6, 10ca5e4f.

**A28 et O-U3-31** : 4f1475ce, 86206ca5, 7d2a7d1b, 75a4fc36, 0a2aaea8.

**Gouvernance (A21, A22)** : 51707a35 (baseline), 30de9c2e (boundaries.md).

**CHANGELOG** : 5cd25b51 (entrées U3 de [Unreleased]).

**Build, pin, i18n, style** : 2f95f2ab (pin anystring c5ca8f6), 7e2a0914, 73fdd2f8 (catalogue .pot), 165fc37b,
3b6f68ee (format), 64a3cc36 (migration map).

Les `docs(workflow)` (journal, questions, HANDOFF) vivent dans `workflow/utf8-u3/` et ne touchent pas le code.
82058c69 consigne le gate G r3 de la tour ; 6abd88ae le complément tour et le CHANGELOG.

---

