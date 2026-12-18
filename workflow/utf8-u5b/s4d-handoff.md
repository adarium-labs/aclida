# utf8-u5b — passation S4d-1 → S4d-2 (troncature UTF-8 des messages d'erreur du contexte)

Source : rapport du codeur S4d-1 r2 `f8bb2be2` (2026-12-18). Commit de l'unité : 053a1bf7.
Décisions : A-U5b-2 (Post de la troncature), O-U5b-20 (s4-design.md § Troncature), O-U5b-21 (lemmes `Ghost => Static`,
condition du parent vérifiée par Terra 5740b8f9 : appels ghost dans du code exécutable conformes, aucune valeur non
fantôme issue de Static, Post et prédicats contrôlés à l'exécution).

## Unité `Aclida.CLI.Failure_Cut` (privée, SPARK On, prouvée 0 finding avant format)

Entités exécutables :
- `function Is_Continuation (Text : UTF_8_String; Offset : Natural) return Boolean` — `Pre => Text'First = 1`.
- `function Kept_Octets (Text : UTF_8_String; Limit : Natural) return Natural` — Pre : `Text'First = 1`,
  `Limit <= Natural'Last - 3`. Post : résultat ≤ min (Limit, Length) ; min (Limit, Length) ≤ résultat + 3 ;
  résultat = Length ou position résultat non-continuation ; toute position de résultat + 1 à min (Limit, Length) est
  une continuation.
- `function Cut (Text, Marker : UTF_8_String; Bound : Natural) return UTF_8_String` — Pre : `Text'First = 1`,
  `Marker'First = 1`, `Marker'Length <= Bound`, `Bound <= Natural'Last - 3`. Post : `Cut'Result'Length <= Bound` ;
  si `Text'Length <= Bound` alors résultat = `Text`, sinon résultat =
  `Text (1 .. Kept_Octets (Text, Bound - Marker'Length)) & Marker`.

Lemmes `Ghost => Static` (aucun `Assertion_Policy`) :

| Lemme | Visibilité | Appelants |
|---|---|---|
| `Lemma_Start_Not_Continuation` | corps | `Kept_Octets` (instruction ghost) |
| `Lemma_Continuation_Inside` | corps | `Lemma_Width_In_Prefix` |
| `Lemma_Width_In_Prefix` | corps | `Lemma_Covered_In_Prefix`, `Lemma_Covered_By_Back` |
| `Lemma_Covered_By_Back` (sur `String`) | corps | `Lemma_Covered_In_Prefix` |
| `Lemma_Covered_In_Prefix` | corps | `Lemma_Prefix_Well_Formed` |
| `Lemma_Prefix_Well_Formed` | spec | `Lemma_Cut_Well_Formed` |
| `Lemma_Cut_Well_Formed` | spec | `Cut` (instruction ghost) |

`Lemma_Concatenation` (non statique) n'est appelé que depuis `Lemma_Cut_Well_Formed`, jamais du chemin exécutable.

## Reste à faire (S4d-2), dans l'ordre
1. `Failure_Text` et `Reported_Key` : `String_Type` → `Aclida.UTF_8.UTF_8_String` (`aclida-cli-context.ads:204, 207`),
   prédicats de longueur ≤ MAX gardés.
2. `Bounded_Failure_Text` (`ads:211-218`, fonction-expression) → fonction à corps appelant `Failure_Cut.Cut` ;
   `TRUNCATION_MARKER` (`ads:201`) en `UTF_8_String` bien formée ; `Failure_Cut` ne peut pas l'importer (Context
   dépend de Failure_Cut) → le passer en paramètre.
3. `Append_Failure_Text` (`adb:442-488`) : seconde coupe, `Later_Truncated`, concaténations `Full` et `Entry_Key`,
   déduplication encadrée de NUL inchangée ; si le texte borné porte déjà le marqueur et que `Later` est vide, le
   garder tel quel (ne pas recouper un texte déjà marqué — avis Astra 871c481a).
4. Propagation forcée : `Get_Error_Message` (`ads:396-398`, concaténation avec `String'("; ")`),
   `Join_Failure_Message` (`aclida-cli-execution.adb:338-339`), `middleware_chain.ads` (Empty_String des champs),
   `aclida-cli-context-observation.adb:19`, `aclida-cli-hooks.adb:387`. `Set_Error` / `Record_Failure` gardent
   `String_Type` en entrée avec conversion totale `Text_Seam.Message_Text_Of` (A-U5b-23).
5. Tests AUnit aux valeurs exactes : ASCII identique ; coupes au milieu de caractères de 2, 3, 4 octets ; coupe sur
   frontière ; `Later_Truncated` ; NUL ; taille réelle ≥ 65 536 octets avec durée sous -gnata.
6. `gmake prove-unit` sur `aclida-cli-context.adb` (le plus lourd) et `failure_cut.adb` (re-preuve après format :
   NON faite), release après format (NON fait), format, commit, gate VPS.

## Pièges rencontrés
- Prédicat circulaire : un lemme qui prend un `UTF_8_String` sur `Text (1 .. Last)` déclenche le prédicat de
  bien-formation de la tranche, c'est-à-dire ce qu'il établit → `Lemma_Covered_By_Back` est sur `String`.
- Témoin existentiel : `Is_Covered` est un `for some` ; le prouveur ne l'instancie pas seul → lemme dédié qui prend le
  témoin (`Back`) en précondition, sinon « step limit ».
- `Last - 1` / `Last - 3` : `Natural` sous-dépasse à 0 → `Last >= 1 and then …` ; assertion `Last >= 3` justifiée par
  `Lemma_Start_Not_Continuation`.
- Lignes > 120 repérées par le build (`-gnatyM`), pas par `prove-unit`.
- Références : `libs/common/src/aclida-utf_8-sparklib_bridge.adb:26` (`Lemma_Valid_Walk`),
  `libs/common/src/aclida-utf_8.ads:104-132` (`Is_Covered`, `Is_Well_Formed`, `Lemma_Concatenation`).
