# utf8-u5e — plan

Base main 21c368d2. Inventaire (Explore, HEAD 21c368d2) : 699 refs `String_Type` dans libs/cli/src hors
completion-shells-* (28, lot outillage). Chaque sous-lot : codeur Haiku neuf (Serena) → gate dans le packet
(build, `gmake test` complet, trace-check, format) → relecteur Terra neuf aveugle (SHIPS, P0/P1 seuls bloquants) →
runner VPS : prove + prove-diff-cli (crate entière, NEW = 0) + check-coverage. Commits KI-052 (SPARK_Mode) séparés,
mesurés par le prove-diff du sous-lot. Statuts : todo / in-progress / oracle-passed / blocked.

| Id | Contenu | Refs | Statut |
|---|---|---|---|
| C | Décision humaine C : Make_Annotation, Make_Env_Annotation, Make_Definition_Entry en partie privée de Help ; tests via Help.Test_Seam | — | oracle-passed (aca84da4 ; SHIPS r1 ; VPS run 0887d839 sur 1a64196d : prove 0, prove-diff-cli NEW 0 (66=baseline), coverage 0 91.07 %) |
| E1 | environment, env_reader, env_diagnostics, value_providers(+handle-callbacks) ; conversions env (env_reader:59, environment:53, env_diagnostics:34) | 57 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92 : prove-diff ×3 0 NEW, coverage none grown) |
| E2 | execution, hooks, hook_types, hook/legacy/predicate handle callbacks, middleware_chain(+callbacks), callback_outcome | 64 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92 : prove-diff ×3 0 NEW, coverage none grown) |
| E3 | arity (To_Wide ×5), code_point_slice (To_Wide), suggestions | 47 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92 : prove-diff ×3 0 NEW, coverage none grown) |
| E4 | types-* restes (constrained-strings.adb 36, floats/fixed/integers/modular, numeric_conversions), validation-concrete_effects, validation.adb, prerequisites-predicates (+ Directories anystrings) | 97 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92 : prove-diff ×3 0 NEW, coverage none grown) |
| E5 | autres : text_seam, translator_failure, terminal_seam, context, arguments, command_lookup, command, command-options, command-serialization, errors, diagnostics-rendering, rule_witnesses, i18n-call_sites, ingress, completion-shells (parent), completion-engine:91, defaults (Command_Line) | ~125 | oracle-passed (SHIPS ; VPS 2bf45391 sur cb877f92 : prove-diff ×3 0 NEW, coverage none grown) |
| R1 | root_command : métadonnées et man (Set/Get_Version, Add_Author, Set/Get/Has_Metadata, Set/Get_Epilogue, License, Contact, Man_*, See_Also, File, Standard, Bugs, History, Custom_Section ; corps 2477-3062) + 12 `Message_Text_Of (Root.…)` de help-builder | ~40 | in-progress (c9c2037b..5d691f77 ; r1 DO NOT SHIP P1 Metadata_Position → fix ; r2 en cours) |
| R2 | root_command : noms/descriptions, Env_Prefix, Builtin_*_Long_Name, Get_Path_String, Generate_Help ×3, priorités de catégorie (`Category_Priority_Entry`, help-builder:755/1277), `Option_Field_Spec.Separator`, `String_Type_Vectors`, `Metadata_Maps` | ~45 | in-progress (SHIPS ; VPS au run suivant) |
| R3 | root_command : texte d'erreur/traducteur (220-628), Bind_Shortcuts, rapport des hooks (629-1049), Callback_Error_Diagnostic, Register_Shortcut_Provider | ~35 | in-progress (SHIPS r1 sauf Bind_Shortcuts → Q-U5e-18 ; VPS au run suivant) |
| R4 | root_command : diagnostics (4446-5423), constructeurs d'erreurs de parse (7230-7772) | ~37 | in-progress (SHIPS r1b ; Contains → Index et Env_Value en R5 ; VPS au run suivant) |
| R5 | root_command : liaison AST/env/providers (5424-7229, dont To_Wide :7320), env prefix (10923-11002) | ~36 | in-progress (SHIPS r1 ; VPS au run suivant) |
| R6 | root_command : early-exit, suggestions, Process_Early_Exit, Run_Core, Run_With_Argv, handlers de complétion (1153-1762, 4163-4445, 7773-10922) ; retrait `String_Types.Command_Line`, `Anystrings_UTF_8_Replace` | ~60 | in-progress (295bbfc0..1b4dde01 ; SHIPS r1 ; VPS au run suivant) |
| R7 | Retrait de `Conversion_Boundary` (dernier consommateur) ; `Types.Failure` en UTF-8 et retrait du `use String_Types` de types.ads ; contrôle 0 `String_Type` dans libs/cli/src hors completion-shells-* | — | in-progress (SHIPS r1 ; P2 doc boundaries.md:194 ; VPS en cours) |
| K | KI-052 : SPARK_Mode explicite des fichiers touchés (commits séparés par famille, Root_Command, Hooks… ; Aclida/Aclida.CLI seulement après mesure) | — | todo (au fil des sous-lots) |
| T | Tests libs/cli vs U7 : A-U5e-1 → lot U5f (après U5e, ∥ U6, avant U7), HORS U5e ; maj migration-plan.md (commit docs séparé, après retour du codeur C) | — | todo (docs seulement) |
| Z | Rebase sur l’"’"’outillage mergé (main b8fae578, FAIT après E5c) ; gate `closing` complet au VPS ; rapport | —  ; + Pre d’Enumerations.Add_Alias_For en UTF-8 et migration d’aclida_completion_runtime_tests.adb (après merge TG) | todo |

Ordre : C → E1 → E2 → E3 → E4 → E5 → R1 … R7 → Z (feuilles avant root_command ; un sous-lot à la fois dans le
worktree ; revue du sous-lot n pendant le codage de n+1 si fichiers disjoints).
| R-CAP | A-U5e-17 = B : compteurs publics + Pre de capacité + Post pour toute la famille des collections alimentées par l'appelant (inventaire d'abord) ; inclut le stockage métadonnées/auteurs sans égalité morte | — | todo (inventaire fait ; lots A-E dans notes § HANDOFF R-CAP) |
| BS | Bind_Shortcuts → Shortcut_Binding privé + lecteurs (A-U5e-18) | — | in-progress (SHIPS r1 e447be43 ; 2 P2 → packet R-CAP-A ; VPS au run complet) |
| AS | Consigne parent 47 : libs/cli/src sans dépendance anystrings (`with String_Types` arguments.ads, arity.ads, parsing-lexer.adb, defaults.ads + Command_Line) ; renommages publics hérités → question groupée | — | todo (inventaire en vol b599b236 ; après R-CAP, avant Z) |
