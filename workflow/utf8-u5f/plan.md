# utf8-u5f — plan

Lot U5f : suites de test sans anystrings (A-U5e-1). Base `c95effdc`. Inventaire : agent 8ac037fb (Haiku, lecture
seule), résumé ci-dessous.

## Inventaire (c95effdc)
- Seul `libs/cli/tests` touche anystrings : 78 `with String_Types` (68 `use`), ~1 870 jetons (`To_String_Type`
  1 168, `String_Type` 536, `String_Types.` 168). common, style, reflow, layout, aclida_terminal : 0 (commentaires
  et noms de tests seulement). docgen/tests (U6) : 0 dans le code. Aucun `.gpr`/`alire.toml`/script de test ne cite
  anystrings.
- `String_Types.Text_IO` : 0 usage (sortie par `Ada.Text_IO`). `String_Types.Environment` : `aclida_i18n_tests.adb`
  seul (→ `Ada.Environment_Variables`, comme `libs/cli/src/aclida-cli-environment.adb`).
- Autres primitives anystrings : `To_UTF_8` 48, `From_UTF_8`, `UTF_8_Decode_Result`, `Get_Value`, `Is_Ok`, `Length`,
  `Simple_To_Lower`, `Empty_String`, 27 `"+" renames To_String_Type`.
- Tableaux de `String_Type` (6 fixtures : help_pipeline `Spy_Msgids`, suggestions `String_Array`,
  level_classification `Line_List`, command_serialization_aclida2 `Name_List`, i18n `Recorded_Params`,
  compose_identity `Cases`) → conteneur non borné (Q-U5f-1 ; NB `Aclida.Containers.String_Vectors` est BORNÉ) ; tableau de
  `UTF_8_String` illégal.
- `Ada.Strings.Unbounded` : 14 tests (4 au backlog U5e) → retirés en U5f-8 (interdit même en test).
- Helpers partagés (à migrer d'abord) : `aclida_occurrence_test_support` (41 dépendants), `aclida_integration_support`
  (37), `aclida_parse_support` (24), `aclida_test_terminal` (20) + seam de test `aclida-cli-terminal_text_test_seam`
  (dans `libs/cli/tests/src`, donc possédée), `aclida_test_style`, `aclida_failure_text_bound_tests`,
  `aclida_utf8_argv_tests`. Identité locale `aclida_utf8_test_text.ads:36` (`To_String_Type (Item : String) return
  String is (Item)`).
- Aucun test n'exige de changement de `libs/*/src` (à confirmer à la compilation de U5f-1).

## Règles de migration (communes à tous les packets)
- Texte fixe → `String`/`UTF_8_String` ; `String_Type` → `UTF_8_String` (variables initialisées) ou conteneur non
  borné existant (conteneur non borné selon Q-U5f-1 ; `Stored_String` via seams existantes) ; jamais
  `Ada.Strings.Unbounded` ; jamais de nouveau conteneur borné.
- `To_UTF_8`/`From_UTF_8` sur du texte déjà UTF-8 → suppression (identité) ; assertions sur octets bruts conservées.
- Enveloppes `To_String_Type`/`"+"` restantes → `Aclida_UTF8_Test_Text.To_String_Type` (KI-051 K6 les supprime).
- Pièges : accumulateur `UTF_8_String := ""` à longueur figée ; Text_IO double-encode (Stream_IO pour golden).

## Gate du lot (oracle)
Script `workflow/utf8-u5f/check_no_anystrings.sh` (RC 0 = OK), écrit en U5f-1 : 0 ligne de code (hors commentaires)
dans `libs/*/tests` (docgen compris, déjà à 0) pour `\bString_Types\b`, `\bString_Type\b`, `anystring` (insensible
à la casse, aussi dans `.gpr`/`.toml`/scripts), `Ada.Strings.Unbounded` ; tout `To_String_Type` restant résout vers
`Aclida_UTF8_Test_Text` (garanti par l'absence de `String_Types`). Plus : `gmake test` vert, `check-coverage` sans
régression, `prove-diff` sans NEW, preset `closing` + `ci-local-fast` au VPS.
Par sous-lot : compilation des tests + `gmake test` (flock, -j2), script restreint aux fichiers du sous-lot, revue Terra.

## Sous-lots
| # | Famille | Unités | Réf. | Statut |
|---|---|---|---|---|
| U5f-1 | helpers partagés + seam terminal + script de gate (adaptateurs temporaires, O-U5f-P1) | 53 f. | — | SHIPS (r3) |
| U5f-2 | parsing (`parse*`, lexer, parser) | 5 | 29 lignes | SHIPS (03c53d52, e725aebc) |
| U5f-3 | options, valeurs, délimiteurs, occurrences | 9 | 71 lignes | SHIPS (34b54eaf) |
| U5f-4 | types contraints + conversion | 6 | 68 lignes | SHIPS (97aaf807) |
| U5f-5 | i18n + environnement (adaptateur → `Ada.Environment_Variables`) | 10 | 198 lignes | SHIPS (r2) |
| U5f-6 | commandes, hooks, exécution, captured run, dispatch | 20 | 144 lignes | SHIPS (r3) |
| U5f-7 | complétion, suggestions, unicode | 4 | 46 lignes | SHIPS (r2) |
| U5f-8 | 8a cli help/diagnostics/erreurs (+Unbounded) ; 8b Unbounded common/style/aclida_terminal | 20 + ? | 89 + 43 | SHIPS (8a ; 8b r2) |
| U5f-9 | docs : ligne U5f/U7 de `migration-plan.md` (commit docs séparé) | 1 | — | fait (54c1c14c) |
| Clôture | `closing` tour (48f0f5ec) + `ci-local-fast` VPS (9bd94094) @ 1f469479 | — | — | oracle-passed |

Ordre : U5f-1 seul d'abord (les helpers propagent `String_Type`) ; puis U5f-2…U5f-8 en séquence (un seul écrivain),
chacun avec revue Terra avant le suivant (P2 non bloquants, règle 21).
