# utf8-u5b — migration UTF-8 de arguments, command, options, context, prerequisites, validation (ADR-0045)
Base: 86640c81  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5b  Branche: feat/utf8-u5b-arguments-command

Faits : `exploration.md` (inventaire, API publique §2) et `exploration-2.md` (consommateurs par élément, ADR §3).
Avis aveugle de conception : Astra `ffb0372b` (2026-12-15). Décisions O-U5b-1..5 : notes.md et report.md § c.
Questions ouvertes : Q-U5b-1 (borne du Pre'Class, bloque S1a), Q-U5b-2 (Bounded_Failure_Text, bloque ce point de S4).

## Sous-lots (ordre d'exécution)

| # | Sous-lot | Contenu | Agent / rôle | Statut | Refus | Preuve |
|---|----------|---------|--------------|--------|-------|--------|
| S2 | Options, prérequis, observation | `command-options.ad?` (`Option_Values.Stored_Value` déjà privé : `Text`/`Make`/stockage en UTF-8, octets `Raw` préservés exactement ; factories, getters, `Find_By_*`), `prerequisites.ad?` (records publics → privés + constructeurs + accesseurs), `context-observation.ad?` ; appelants adaptés mécaniquement ; tests | codeur Haiku 6fcb9958 | in-progress | 0 | |
| S1b | Arguments hors primitives d'ingress | getters/setters (`Name`, `Description`, `Env_Name`, `Group_ID`, `Deprecation_Message`, `Default_Hint`, `Long_Name`, `Display_Name`), `Hint`/`Delimiters` en texte UTF-8 (constructeurs `Wide_Wide_String` gardés), `Declarable_Name` rebasé sur `UTF_8_String`, records publics (`Category_Description`, `Allowed_Value_Detail`, `Enumeration_Value_Info`, `Deprecation`…) → privés + accesseurs, collections publiques (`Get_Values`, `Get_Completion_Values`, `Get_Accepted_Values`, `String_Type_Vectors`/`_Array`) → type collection privé à `Element` UTF-8 ; retrait des ponts U5a `To_String_Type (Long_Name)` et `To_String_Type (Alias)` ; redéfinitions `types-*` et `completion-shells-registry` des primitives concernées | codeur Haiku (2 tâches si besoin) | todo | 0 | |
| S1a | Primitives d'ingress d'`Abstract_Argument` | `Add_Value_From_String`/`_Ingress`, `Rejection_Message`, `Get_Allowed_Values_Description`, `Get_Default_Value_As_String`, `Get_Default_Value` → `UTF_8_String` ; contrat `Pre'Class` selon Q-U5b-1 ; sort des `*_Within_Limit` et seams `*-ingress_access` selon Q-U5b-1 ; redéfinitions `types-*`, `completion-shells-registry` | codeur Haiku | blocked (Q-U5b-1) | 0 | |
| S3 | Command | `Make_*`, getters, alias, exit codes, `Matches_Name`, vecteurs ; retrait `Anystrings_UTF_8_Replace` (command.adb:17, 164) | codeur Haiku | todo | 0 | |
| S4 | Context, Prerequisites.Predicates | `Failure_Text`/`Reported_Key` rebasés, records → privés, messages, `Command_Name` ; `Bounded_Failure_Text` selon Q-U5b-2 | codeur Haiku | todo | 0 | |
| S5 | Validation (19 fichiers) | ordre descriptions → condition_interface → effect_interface → typed_constraints → concrete_conditions → concrete_effects → typed_rules → typed_relationships → constraints → validation | codeur Haiku (2 tâches) | todo | 0 | |
| S6 | Exigences et docs | llr_6 (signatures `Name : String_Type`), autres LLR citant des signatures, guide si une signature citée change, pot | codeur Haiku | todo | 0 | |
| S7 | Clôture | rebase sur main avec l'outillage fusionné ; `closing` tour (créneau parent) + `ci-local-fast` ; report.md | runner Haiku | todo | 0 | |

Pour chaque sous-lot :
- revue Terra neuve, à l'aveugle (SHIPS) ;
- si une spec, un contrat ou du ghost change, `prove-diff CRATE=cli` sur la crate entière au VPS (règle 5) ;
- `prove-unit` ne sert qu'au diagnostic (règle 11) ;
- adaptations hors périmètre listées dans report.md § « Hors périmètre ».

Estimation : le plan annonce L (4 j). La reprise des consommateurs (help, completion, serialization, root_command,
exemples, docgen, tests) dépasse cette estimation, selon l'avis d'Astra. À rechiffrer après S2.

## Delta d'API publique
- Décidé par l'ADR-0045 et le plan : `String_Type` → `UTF_8_String` sur les paramètres et les retours, avec
  `Result'First = 1`.
- Décidé par l'ADR-0045 (A9, § 3 l. 216-220) : records et vecteurs publics porteurs de texte → privés, avec
  constructeurs et accesseurs (O-U5b-2, O-U5b-3).
- Décidé par l'humain (A-U5a-9) : un `Pre'Class` sur les primitives d'ingress. Sa borne est ouverte : Q-U5b-1.
- Ouvert : la postcondition de `Bounded_Failure_Text` (Q-U5b-2).
- Inchangé : constructeurs `Wide_Wide_String` (`To_Hint_Text`, `To_Delimiter_Set`) ; `Short_Name` (réservé à U5c).
