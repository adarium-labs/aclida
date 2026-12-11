# utf8-u5a — rapport de lot (ébauche, complétée à la clôture ; modèle workflow/utf8-u4/report.md)

## Points ouverts (hors U5a)
- `Value_Vectors` (façade publique de `Aclida.CLI.Types.Constrained.Strings`) est en `SPARK_Mode => Off` (revue
  Terra O-U5a-4) : à traiter dans un futur lot de preuve (décision humaine 2026-12-11 : pas dans U5a).

## Reporté à U5b
- Les redéfinitions des primitives de `Aclida.CLI.Arguments.Abstract_Argument` (Add_Value_From_String,
  Add_Value_From_Ingress, Get_Allowed_Values_Description, Get_Default_Value_As_String, Get_Default_Value) gardent
  `String_Type` dans les génériques typés (O-U5a-3, RM 8.3.1) : U5b change ensemble la base et les redéfinitions.

## Reporté à U5c
- Bascule du nom court (A-U5a-1/5/6/7) en un commit transversal : `Aclida.CLI.Short_Names` (sous-types de
  `Wide_Wide_Character`, domaine `Lu Ll Lt Lm Lo Nd` UCD 18.0.0), `-?` long seul, tests `-@`/`-=` négatifs,
  llr_8_parse.22, guide (`-W`, `-o=file`) ; défaut `Assign_Locations` (lexer.adb:345, 436, 636). Détail :
  workflow/utf8-string-type/migration-plan.md §6.
