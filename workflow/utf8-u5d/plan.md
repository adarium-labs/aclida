# utf8-u5d — plan (définitif v2, 2026-12-22)

Lot U5d (ADR-0045) : help, completion, command-serialization, shortcuts de libs/cli en `UTF_8_String` ; 6 sites
`Conversion_Boundary.To_Wide` du périmètre remplacés par le décodage `Aclida.UTF_8` ; `To_Json_String` conforme à
`llr_21_command_ir_json_dump.12` ; adaptations mécaniques laissées par U5b. Base main 14a155d4 ; aucun commit de code
avant le merge FORMAT + rebase.

Contraintes (parent 2026-12-22) : sous-programmes Short_Name réservés à U5c jusqu'à son merge (liste par
sous-programme, notes.md § Journal) ; fonctions appelant `Tr` migrables en gardant intacte la forme `Tr (...)`
(conversion autour, résolue au rebase ; Astra 252abe29 l'avait déconseillé, règle parent appliquée, noté au rapport).
Faisabilité par groupe : Explore 2026-12-22 (notes.md). Un composant de record ne peut pas être `UTF_8_String`
non contraint : composants lus/écrits par un réservé gardent leur type jusqu'à U5c.

Chaque sous-lot : spec + corps + appelants + tests au même point compilable, toute la suite cli compilée, traces
touchées, `prove-diff CRATE=cli` NEW = 0 au VPS, revue Terra neuve. Toute forme d'API non mécanique : avis Codex aveugle
avant le packet. Un seul codeur à la fois dans le worktree.

Écart assumé au principe « one pass per unit » (planification, pour paralléliser avec U5c) : Shells.Backend,
Command.Serialization et Completion.Engine sont touchés deux fois (avant / après U5c).

## Avant le merge U5c (après FORMAT + rebase)

| Sous-lot | Contenu | Fichiers | Oracle | Statut |
|---|---|---|---|---|
| S0 | Planification, inventaire, avis Astra, faisabilité | workflow/utf8-u5d/* | — | oracle-passed |
| P1 | Help.Layout + List_Layout + Renderer (unités complètes ; Tr gardés, conversion autour) ; To_Wide list_layout:262, renderer:191 si le champ qui les alimente n'est pas un composant Help bloqué (sinon reportés à D2) ; octets / points de code (Pad_Right) / colonnes distingués | help-layout.ad?, help-list_layout.ad?, help-renderer.ad? ; tests help_pipeline, help_facade, help_layout, … | build, tests help, e2e, prove-diff cli | oracle-passed (Terra r1 SHIPS ; VPS 8fe5f673 @364276a8 ; reste Renderer → D3) |
| P2 | Shortcuts + Handle + Callbacks (unités complètes) ; paramètres `out` texte de `Try_*` (callbacks.ads:47-71) → nouvelle forme (avis Astra avant) ; appelants `Shortcut_Name_Of`/`Shortcut_List_Of` (serialization, non réservés), root_command | shortcuts*.ad?, serialization.adb (480-530, 2381-2389), root_command.ad?, tests shortcuts | idem | oracle-passed (Terra r3 SHIPS ; VPS 71795734 @427dc1fb) |
| P3 | Pile shells : Shells, Shells.Backend (SAUF `Resolved_Install_Path.Path`), 4 backends, Shells.Arguments, Builtins, Detect, Registry, `Completion_Provider_Access` ; `Completion.Append`, `Completion_Item`, App_Name d'Install inchangés | completion-shells*.ad?, completion.ads (profil fournisseur), tests completion non réservés | idem | oracle-passed (Terra r1 SHIPS ; VPS ab3995e7 @12905fba ; B' A-U5d-P3-1) |
| P4 | Serialization, partie libre : `To_Json_String` en `UTF_8_String` + décodage `Aclida.UTF_8` (llr_21.12), To_Wide :159, `Emit_Quoted`, `Add_Dump_*`, paramètre `Document`, composants texte de Dump_Options ET Dump_Input au même type (sinon l'agrégat réservé de Make_Dump_Input bouge → bloqué) ; tests ASCII, contrôles, BMP, astral hexa minuscule (.12) ; dump IR comparé octet à octet | command-serialization.ad? (hors réservés), suites serialization, serialization_authors | idem + e2e | oracle-passed (Terra r3 SHIPS, escalade Sonnet ; VPS 85122430 @24ecc490 ; A-U5d-P4-1/2) |
| P5 | completion-engine.adb:578 : `Get_Delimiters` décodé par `Decode_Run` (profil de Delimited_Candidates inchangé) + test délimiteur multi-octet | completion-engine.adb, un test non réservé | idem | oracle-passed (Terra SHIPS ; VPS 6f739933 @a54ac2c5) |

## Après le merge U5c (rebase sur main)

| Sous-lot | Contenu | Fichiers | Oracle | Statut |
|---|---|---|---|---|
| D1 | Retrait des conversions autour de `Tr` (P1, P2) | fichiers P1/P2 | build, tests | oracle-passed (rebase + D1, VPS fc8ec8b3) |
| D2 | Completion racine (`Append`, `Completion_Item`), Engine complet (dont To_Wide :574, Word_Array, Name_Vectors, lookups), Install (App_Name), `Resolved_Install_Path.Path`, aclida_completion_tests.adb (Test_Home_Raw_Octets ; octets bruts HOME/XDG_* préservés, invalides compris) | completion*.ad?, tests completion* | build, test-cli, e2e, prove-diff cli | oracle-passed (Terra SHIPS ; VPS a51bad4e) |
| D3 | Help racine (`Definition_Entry`, `Help_Section`, …) + Builder complet ; To_Wide 262/191 s'ils ont été reportés | help.ad?, help-builder.ad?, tests help* | idem | oracle-passed (Terra SHIPS ; régression e2e corrigée ; VPS a51bad4e) |
| D3b | Frontière i18n SPARK (A-U5d-D3-2 = B, waiver refusé) : retirer l'îlot Off de `Delimiters_Annotation` (help-list_layout.adb:267) en restructurant `I18n.Call_Sites.Tr_Template`/frères (spec On + Global/Always_Terminates, corps Off isolé au seul appel du traducteur, patron Shortcuts.Handle.Callbacks) ; autres îlots Off qui n'existent que pour appeler Tr_* (liste établie en étape 1). Étapes : faits (lecture seule) → position → Astra aveugle → question si API publique → codeur → Terra → VPS | i18n-call_sites*, help-list_layout.adb, îlots listés + tests | prove-diff cli NEW = 0 VPS ; pre-review MASKING vert sans waiver | oracle-passed (A' ; MASKING vert sans waiver ; VPS a51bad4e) |
| D4 | Serialization, reste : helpers imbriqués (Emit_Str, Emit_Element, Emit_Value_Holder, Dashed_Long_Name, Holder_Placeholder, Strip_Leading_Dashes, Dash_Run, Feed_Env_Name), To_Wide :1320 | command-serialization.ad?, suites serialization* | idem | oracle-passed (Terra SHIPS ; VPS a51bad4e) |
| D5 | Traces requirements (llr_12, 20, 21, 19, 17, 13, …) ; pot | requirements/, .pot | validate-reqs, trace-check, pot | oracle-passed (traces, pot ; VPS a51bad4e coverage none grown) |
| D6 | Clôture : rebase main ; check-coverage, check-client, sondes CI (check_help_surface, check_framework_only, check_execution_context) AVANT ; puis ligne complète VPS (prove-diff cli NEW = 0, test-cli, e2e, pre-review BASE=main, dco, ci-local-fast) ; rapport | — | RC vérifiés sur SHA final | in-progress (créneau demandé au parent) |

## Hors U5d (signalé au parent)
17 sites To_Wide hors périmètre : diagnostics-rendering ×8 (U5c), arity ×5, code_point_slice ×1, root_command ×1
(U5e), arguments.adb:627, :703 (propriétaire à fixer). `Conversion_Boundary` se retire au dernier consommateur.

## Questions ouvertes
Aucune.
