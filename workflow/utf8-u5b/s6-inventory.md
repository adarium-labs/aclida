# utf8-u5b — S6 : inventaire (exploration Haiku 6bae54db, lecture seule, HEAD 66267136)

## 1. LLR dont le texte cite une signature devenue fausse
- `llr_6_execution_context_narrow.yaml` items 2, 3, 4, 5 (l.31-34, 49-52, 67-70, 83-86) : citent
  `Get_Argument/Get_Argument_Ref/Get_Option/Get_Flag (Ctx; Name : String_Type)` comme signatures supprimées ; texte
  vrai (context.ads:70-74) mais le type `String_Type` est périmé → citer seulement le nom.
- `llr_7_exit_codes.yaml` item 2 (l.37-41) : « `Exit_Code_Entry` (`Code` … `Description`) » et « string abstraction »
  faux ; `Exit_Code_Entry` privé + `Entry_Code`/`Entry_Description` (command.ads:159-168, :705-719) ;
  `Add_Exit_Code (Cmd; Code; Description : UTF_8_String)` (command.ads:374).
- `llr_21_command_ir_json_dump.yaml` l.255-256 : composant `Description` → `Entry_Description` ; l.281-282 :
  `Category_Description{Name, Description}` faux → `Texts` privé, `Make_Category`, `Name_Of`, `Description_Of`
  (arguments.ads:264-279).
- Faux positifs (ne pas toucher) : llr_13:63 (déjà UTF_8_String) ; llr_12 (help.ads reste String_Type) ; llr_3 l.161-163 ;
  llr_10 l.101 ; llr_1 l.1160.
- Hors lot, déjà faux à la base : llr_17_env.yaml:441 cite `Set_Option_Category_Description` (introuvable) → backlog.

## 2. implemented_by et unités ajoutées (aucune trace)
| Unité | Visibilité | Proposition |
|---|---|---|
| Command_Lookup | privée | llr_1_cmd.2 |
| Value_Slices (+Lemmas) | privée | interne ; via llr_8_parse |
| Failure_Cut, Failure_Messages, Bounded_Stored_Text | privées | interne ; via llr_1_cmd (borne texte d'échec) |
| Metadata_Table | privée | interne ; via llr_3_hooks.6 / llr_21 |
| Context_Contract_Client | privée | interne ; Context |
| Prerequisites.Vectors | PUBLIQUE | ajouter à implemented_by de llr_2_cmd_prerequisites |
| Value_Vectors | PUBLIQUE | aucune LLR → à décider |
384 entrées implemented_by résolues (sauf Aclida_Cli_Config, généré).

## 3. Tests `--@covers none:` (54 lignes, 17 fichiers, ajoutés par le lot)
Re-tag proposé : aclida_constrained_enum_alias_tests.adb → `--@covers llr_11_constrained_enumerations.2` ;
aclida_arguments_tests.adb (Test_Get_Values) → id de la LLR si vérifiée exactement ; garder none pour Value_Vectors (17),
Value_Slices (10), llr_1_cmd.2 / llr_7_exit_codes.16 (review-verified).

## 4. Docs
- README.md:123-134, :162-171 (quickstart String_Types/To_String_Type ; modèle : libs/cli/examples/readme_quickstart).
- docs/guide : reference/api-command.md l.232-233, 294, 298, 373, 403 ; reference/api-exit-codes.md l.31-36, 94-107, 141 ;
  reference/api-help.md l.102-106 ; how-to/customize-help.md l.16, 49-50 ; how-to/declare-exit-codes.md l.46, 52, 140,
  143 ; how-to/validate-input.md l.100-109 ; how-to/markdown-docs.md l.47 ; how-to/man-pages.md l.31 ;
  how-to/command-shortcuts.md (4) ; how-to/shell-completions.md (10) ; tutorials/01-getting-started.md (8) ;
  explanation/design-philosophy.md (1).
- docs/architecture : 03-building-blocks.md l.227-235, 311-315, 441-442 ; 06-shell-completion.md l.195, 223.
- docs/tech-specs : 26 fichiers → ne pas toucher (historique ; ADR-0045 fait référence).

## 5. i18n
libs/cli/po/aclida_cli.pot non modifié par le lot ; `#:` avec numéros de ligne (22/30 fichiers référencés modifiés) →
dérive attendue ; aucun nouveau msgid au texte près (à confirmer) ; `tools/i18n_extract/scripts/regen_pot.sh --check`
(sans --check réécrit). report.md § « Nouveaux msgid .pot » : « aucun nouveau msgid ; `#:` régénérés ».

## 6. Découpage
Codeur 1 (~0,5 j) : exigences + re-tags + pot. Codeur 2 (~1 j) : README + ~12 docs/guide + 2 docs/architecture.

## Points de décision
(a) traçabilité de Value_Vectors / Prerequisites.Vectors (API publique sans LLR) ; (b) Root_Command.Set_Epilogue
(root_command.ads:1573) et Set_Metadata (:1547) encore String_Type alors que Context.Set_Metadata est UTF-8 et que
llr_7 décrit Add_Exit_Code comme miroir ; (c) llr_17:441 hors lot.
