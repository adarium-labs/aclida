# utf8-u5d — plan

Lot U5d (ADR-0045) : help, completion, command-serialization, shortcuts de libs/cli en `UTF_8_String` ; 6 sites
`Conversion_Boundary.To_Wide` du périmètre remplacés par le décodage `Aclida.UTF_8` ; `To_Json_String` conforme à
`llr_21_command_ir_json_dump.12` ; adaptations mécaniques laissées par U5b. Base main 14a155d4 ; aucun commit de code
avant le merge FORMAT + rebase. Découpage : O-U5d-1 (avis Astra 252abe29, notes.md § Décisions).

Contraintes : sites Short_Name réservés à U5c jusqu'à son merge (liste au niveau site, notes.md § Journal ; type du
nom court gardé) ; U5c S3 migre `I18n.Call_Sites.Tr*` et adapte ses 97 appels dans 8 fichiers U5d ; pas de pont `Tr`.
Chaque sous-lot : un passage par unité (spec + corps + appelants + tests au même point compilable), toute la suite
cli compilée, traces touchées, `prove-diff CRATE=cli` NEW = 0 au VPS, revue Terra neuve.

| Sous-lot | Contenu | Fichiers | Dépend de | Oracle | Statut |
|---|---|---|---|---|---|
| S0 | Planification, inventaire, avis Astra, plan au parent | workflow/utf8-u5d/* | — | — | oracle-passed |
| P1 | AVANT U5c : `Delimited_Candidates`, `completion-engine.adb:578` : `Get_Delimiters` (déjà UTF-8) décodé par `Aclida.UTF_8.Case_Mapping.Decode_Run` au lieu de `To_String_Type` + `To_Wide` ; résultat local `Wide_Wide_String` gardé ; test d'un délimiteur multi-octet (préfixe conservé) | completion-engine.adb (hors 68-92, 371-417), un test completion (hors sites réservés) | FORMAT mergé + rebase | build, tests completion, prove-diff cli VPS | todo |
| D1 | Shortcuts + Handle.Callbacks (stockage des jetons, profils de callbacks, sorties) ; `Handle` vérifié sans modif si profils identiques ; tests shortcuts | shortcuts.ad?, shortcuts-handle-callbacks.ad?, aclida_shortcuts_tests | U5c mergé + rebase | idem | todo |
| D2 | Completion, Engine (dont To_Wide :574), Shells et enfants (backend, 4 backends, arguments, builtins, detect, registry), Install, au même point compilable ; octets bruts HOME/XDG_* préservés (invalides compris) ; suites completion, completion_runtime, unicode_completion, doubles de backends, install | 26 src completion* + tests ; appelants (types-constrained-*, arguments, root_command, exemples) adaptés mécaniquement | D1 | idem + e2e | todo |
| D3 | Help.Layout, Help + IR, Builder, List_Layout, Renderer en un groupe ; To_Wide list_layout:262 et renderer:191 avec le champ d'annotation qui les alimente ; distinguer octets, points de code (Pad_Right), colonnes d'affichage ; sondes `Character_Type'Pos (Element (S, 1))` revues ; seams et suites help* | 10 src help* + tests | D2 | idem + e2e | todo |
| D4 | Command.Serialization spec + corps : `To_Json_String` en `UTF_8_String`, décodage `Aclida.UTF_8` (llr_21.12), To_Wide :159/:1320, notes « 4 backends » retirées ; tests ASCII, contrôles, BMP, paire astrale en hexa minuscule, rattachés à .12 ; dump IR comparé octet à octet avant/après | 2 src + suites serialization, serialization_authors, serialization_aclida2 | D1, D2, D3 | idem + e2e | todo |
| D5 | Traces requirements (llr_12, 20, 21, 19, 17, 13, …) restantes ; pot | requirements/, .pot | D1-D4 | validate-reqs, trace-check, pot | todo |
| D6 | Clôture : rebase main ; check-coverage, check-client, sondes CI (check_help_surface, check_framework_only, check_execution_context) AVANT ; puis ligne complète VPS (prove-diff cli NEW = 0, test-cli, e2e, pre-review BASE=main, dco, ci-local-fast) ; rapport | — | tout | RC vérifiés sur SHA final | todo |

## Hors U5d (signalé au parent)
17 sites To_Wide hors périmètre : diagnostics-rendering ×8 (U5c), arity ×5, code_point_slice ×1, root_command ×1
(U5e), arguments ×2 (propriétaire à fixer). `Conversion_Boundary` se retire au dernier consommateur.

## Questions ouvertes
Aucune.
