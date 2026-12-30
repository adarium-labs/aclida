# utf8-u5e — plan

Base initiale main 21c368d2, rebasée sur main b8fae578 (lot outillage mergé ; 89 commits, 0 conflit). Inventaire
(Explore, HEAD 21c368d2) : 699 refs `String_Type` dans libs/cli/src hors completion-shells-* (28, lot outillage ;
migrées en E6 après le merge). Chaque sous-lot : codeur neuf (Serena) → gate dans le packet (build, `gmake test`
complet, trace-check, format) → relecteur aveugle (SHIPS, P0/P1 seuls bloquants) → runner VPS : prove + prove-diff-cli
(crate entière, NEW = 0) + check-coverage. Commits KI-052 (SPARK_Mode) séparés, mesurés par le prove-diff du sous-lot.
Statuts : todo / in-progress / oracle-passed / blocked. Tête au 2026-12-30 : 4a779dd2 ; dernier run VPS vert : 51fddb2f
sur b765983d (prove 0, prove-diff common 0 / style 0 / cli 0 avec 65 contre 66, coverage 0, 91,19 %). Les commits
postérieurs à b765983d (L, E2, DL, 7fa55708, .pot) sont couverts par le closing.

| Id | Contenu | Refs | Statut |
|---|---|---|---|
| C | Décision humaine C : Make_Annotation, Make_Env_Annotation, Make_Definition_Entry en partie privée de Help ; tests via Help.Test_Seam | — | oracle-passed (aca84da4 ; SHIPS r1 ; VPS 0887d839 sur 1a64196d : prove 0, prove-diff-cli NEW 0 (66 = baseline), coverage 0 91.07 %) |
| E1 | environment, env_reader, env_diagnostics, value_providers(+handle-callbacks) ; conversions env | 57 | oracle-passed (SHIPS ; réparation de preuve 99c3bcb6 ; VPS 2bf45391 sur cb877f92 : prove-diff ×3 0 NEW, coverage none grown) |
| E2 | execution, hooks, hook_types, hook/legacy/predicate handle callbacks, middleware_chain(+callbacks), callback_outcome | 64 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92) |
| E3 | arity (To_Wide ×5), code_point_slice (To_Wide), suggestions | 47 | oracle-passed (SHIPS ; réparation de preuve 252b8728..0e792a47 ; VPS 2bf45391 sur cb877f92) |
| E4 | types-* restes, validation-concrete_effects, validation.adb, prerequisites-predicates ; E4c : préfixe/suffixe non ASCII de Constrained.Strings | 97 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92) |
| E5 | text_seam, translator_failure, terminal_seam, context, arguments, command_lookup, command, command-options, errors, diagnostics-rendering, rule_witnesses, i18n-call_sites, ingress, argument_arena, defaults… (E5a, E5b, E5c) | ~125 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92) |
| E6 | completion-shells-* (parent, backend, detect), Add_Alias_For, tests de complétion ; A-U5e-15/16 (version et valeurs détectées en UTF-8 réparé) | 28 + | oracle-passed (SHIPS r1b + r1c ; VPS 2bf45391 sur cb877f92) |
| R1 | root_command : métadonnées et man (c9c2037b, ebbd162a, 15733ea9, 9cf1813f, f1978eb3, bfa0ff68 ; fix 0609ec7a a3e996e6 5d691f77) | ~40 | oracle-passed (SHIPS sauf la capacité de Set_Metadata, reprise par R-CAP-A après 2 refus ; VPS 51fddb2f sur b765983d) |
| R2 | root_command : noms/descriptions, Env_Prefix, priorités, Option_Field_Spec privé (a08238b0 … ce317be5 ; fix 4be344e5 ce9f381d cc7a2da4 c41d2445) | ~45 | oracle-passed (SHIPS ; VPS 51fddb2f sur b765983d) |
| R3 | root_command : texte d'erreur/traducteur, rapport des hooks, Callback_Error_Diagnostic (0903bbc3 fb8cbad2 f923e9e3 a6ab44b3 91b464c0) | ~35 | oracle-passed (SHIPS ; Bind_Shortcuts → BS ; VPS 51fddb2f sur b765983d) |
| R4 | root_command : diagnostics, erreurs de parse (11d9b1ee c9409836 83e82c4f) | ~37 | oracle-passed (SHIPS ; VPS 51fddb2f sur b765983d) |
| R5 | root_command : liaison AST/env/providers (0305b287 72ac114d 1094494d) | ~36 | oracle-passed (SHIPS ; VPS 51fddb2f sur b765983d) |
| R6 | root_command : early-exit, suggestions, Run_Core, complétion ; retrait de `String_Types.Command_Line` (295bbfc0 20a3272d 1b4dde01) | ~60 | oracle-passed (SHIPS ; VPS 51fddb2f sur b765983d) |
| R7 | Retrait de Conversion_Boundary et String_Type_Text ; Types.Failure UTF-8 (a43973bc b5094f9c de72cfdc) | — | oracle-passed (SHIPS ; VPS 867cd84c puis 51fddb2f sur b765983d) |
| BS | Bind_Shortcuts → Shortcut_Binding privé + lecteurs, A-U5e-18 (1430c874 045a17da 203d72e1 3f9880c9) | — | oracle-passed (SHIPS r1 e447be43 ; VPS 51fddb2f sur b765983d) |
| R-CAP | A-U5e-17/19/20/21 : A (92cbcae8 59498d65 8c033659 ; fix 3217b4d8 7bb3f59b), B (e4c2a20e e5185355), C part 1 (954bdb57 35a43e4b a0d0ca3a 75f68788 a95e13f1) ; A-U5e-23 : Completion.Append retiré | — | oracle-passed (SHIPS ; VPS 51fddb2f sur b765983d) |
| C2 | Capacité des fournisseurs de raccourcis, A-U5e-22 (7d9125fe fff63613 8fcdc460 80ffb187) | — | oracle-passed (SHIPS a936bf73 ; VPS 51fddb2f sur b765983d) |
| BI | Réserve des commandes intégrées, A-U5e-24 (fa273635 6d2e7102) | — | oracle-passed (SHIPS 581b7d9f ; VPS 51fddb2f sur b765983d) |
| D1 | Flux publics de la sérialisation (9f1dae10 492144a8 ; 9cdea17d remplacé par DL) | — | oracle-passed (SHIPS 20f2e11a ; VPS 51fddb2f sur b765983d) |
| D2 | Marqueurs des commandes intégrées, Post de Subcommand_Count (e35f5050 313ccfb1 0d68d649) | — | oracle-passed (SHIPS 80bb578c ; VPS 51fddb2f sur b765983d) |
| E1 (capacité) | Add_Validator ×6, Max_Validators 1024 (b9911742 7c401a34 abc95c9e) | — | oracle-passed (SHIPS 70f87177 ; VPS 51fddb2f sur b765983d) |
| AS | libs/cli/src sans dépendance de code à anystrings (fd1b5fc3 bae980a4 c5160f89 ; 478929da abcb5939 10b4dcd5 becb3355) ; A-U5e-20(b) Text_Array | — | oracle-passed (SHIPS 04f3923f ; VPS 51fddb2f sur b765983d) |
| G | Docs : 11 pages du guide alignées sur l'API UTF-8 (9a04eed2, 6cf1c0eb) | — | oracle-passed (SHIPS, P2 corrigé ; pas de gate VPS propre) |
| Réparation de preuve | R-CAP : 9ca6801e 7cf2563c 2fcc9d62 (Has_Handler fonction expression) ; E1/E3/E5c : voir lignes E1, E3, E5 | — | oracle-passed (SHIPS 3ebe94b5 ; VPS 51fddb2f sur b765983d : prove-diff-cli 65) |
| L | LLR : clauses de capacité sous HLR existantes (1ef665c7 054b0125), réécriture clause par clause (2cf64f89 a719da7e), correction après revue Astra (586a9736 1a494167 b6fdd7cf 1453153a), conditions d'atteinte (f9dd4581 515d30cd), .pot (2d984fff) | — | SHIPS (revue Astra bornée finale 7f453fbc, 0 finding ; aucune clause supprimée) ; VPS : closing |
| E2 (alias) | Table d'alias bornée, Register_Catalog_Aliases, A-U5e-26, A-U5e-29 (53425119 7847874f 66ee78ce 5e0f5e10 ff57d33a) | — | SHIPS (Terra 3070190e) ; VPS : closing (sauf E2/DL/7fa55708) |
| DL | Dédoublonnage à la création d'un fournisseur de raccourcis fichier, A-U5e-27 (b744fa65 ; tests 66ee78ce) | — | SHIPS (Terra 3070190e) ; VPS : closing |
| 7fa55708 | Pre nommées des adders de faits du man avant le budget (L) | — | SHIPS (Opus b4db2a05 + Astra) ; VPS : closing |
| K | KI-052 : SPARK_Mode des fichiers touchés (numeric_conversions .ads/.adb : FIXED, b6fbe79f ; Hooks, Concrete_Effects, Validation, Env_Diagnostics non posés → Track 3) | — | oracle-passed (ratchet −2 : accord humain en attente, commit dédié après le closing) |
| T | Tests libs/cli vs U7 : A-U5e-1 → lot U5f, HORS U5e ; migration-plan.md mis à jour (24b35698, 1a64196d) | — | oracle-passed (docs seulement) |
| Z | (oracle-passed : closing f322e3f3 sur 4a779dd2 + re-runs 9c938914, 1920af5f, 3041f06a ; prêt à merger) Rebase sur l'outillage mergé (FAIT, main b8fae578) ; gate `closing` complet + ci-local-fast au VPS ; rapport `report.md` ; accords baselines | — | in-progress (closing en cours ; report.md § 6.3 à compléter) |

Ordre : C → E1 → E2 → E3 → E4 → E5 → E6 → R1 … R7 → BS → R-CAP → C2 → BI → D1 → D2 → E1 (capacité) → AS → G →
réparation de preuve → L → E2 (alias) + DL → Z.
