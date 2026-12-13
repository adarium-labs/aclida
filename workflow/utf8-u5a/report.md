# utf8-u5a — rapport de lot (ébauche, complétée à la clôture ; modèle workflow/utf8-u4/report.md)

## Points ouverts (hors U5a)
- `Value_Vectors` (façade publique de `Aclida.CLI.Types.Constrained.Strings`) est en `SPARK_Mode => Off` (revue
  Terra O-U5a-4) : à traiter dans un futur lot de preuve (décision humaine 2026-12-11 : pas dans U5a).

## Reporté à U5b
- Les redéfinitions des primitives de `Aclida.CLI.Arguments.Abstract_Argument` (Add_Value_From_String,
  Add_Value_From_Ingress, Get_Allowed_Values_Description, Get_Default_Value_As_String, Get_Default_Value) gardent
  `String_Type` dans les génériques typés (O-U5a-3, RM 8.3.1) : U5b change ensemble la base et les redéfinitions.

- Contrat `Pre'Class => Length (Value) <= Argv_Limit` sur `Abstract_Argument.Add_Value_From_String` /
  `Add_Value_From_Ingress` (A-U5a-9) : en U5a la validation de longueur reste un rejet (`Validation_Failure`) dans
  une surcharge interne à limite injectable ; U5b décide du contrat en migrant ces primitives.

## Reporté à U5c
- Bascule du nom court (A-U5a-1/5/6/7) en un commit transversal : `Aclida.CLI.Short_Names` (sous-types de
  `Wide_Wide_Character`, domaine `Lu Ll Lt Lm Lo Nd` UCD 18.0.0), `-?` long seul, tests `-@`/`-=` négatifs,
  llr_8_parse.22, guide (`-W`, `-o=file`) ; défaut `Assign_Locations` (lexer.adb:345, 436, 636). Détail :
  workflow/utf8-string-type/migration-plan.md §6.

## Backlog outillage
- VPS paseo-agents (2026-12-12) : des `.ali` GNAT/SPARK 15 périmés (2026-12-01) dans les dossiers `gnatprove/` des
  libs sœurs partagées faisaient échouer `prove` (« Corrupted ali file … inconsistent spark version ») ; gnatprove 16
  ne les régénère pas. Cause PATH écartée pour l'env remote-gate (gnatprove Alire 16.1.0 seul). Purge manuelle
  (14 dossiers → corbeille). Suivi proposé : détection/purge des caches gnatprove de version différente dans
  `tools/remote_gate.sh` / `prove.sh`, ou caches de preuve des sœurs par worktree (non traité en U5a).
- Effet de bord : `alr toolchain --select` dans un worktree slug avance l'index Alire partagé de l'hôte.
- Règle (parent, 2026-12-12) : un runner ne doit pas lancer `alr toolchain --select` sur un hôte partagé.
- `tools/prove.sh` : la ligne « all proved: … cli … » s'affiche alors que cli garde 112 checks non prouvés (égaux à la
  baseline) — libellé trompeur ; distinguer « 0 non prouvé » de « = baseline ».

## Hors périmètre signalé
- docs/guide/reference/api-validation.md l. 166-173 décrit encore le « standard back end » (matrice de backends
  supprimée par U1, ADR-0045) ; non modifié en U5a.
- docs/guide/how-to/customize-help.md l. ~203 : `Term.Plain (To_String_Type (...))`, à revoir en U5d.
- `tools/i18n_extract/scripts/regen_pot.sh` construit l'extracteur avec gprbuild `-j0` interne : OOM sur la machine
  locale 16 Gio ; contourné par `alr build -- -j2` de l'extracteur puis `--no-build`.
