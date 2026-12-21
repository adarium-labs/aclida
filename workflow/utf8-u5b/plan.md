# utf8-u5b — migration UTF-8 de arguments, command, options, context, prerequisites, validation (ADR-0045)
Base: 86640c81  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5b  Branche: feat/utf8-u5b-arguments-command

Faits : `exploration.md` (inventaire, API publique §2) et `exploration-2.md` (consommateurs par élément, ADR §3).
Avis aveugle de conception : Astra `ffb0372b` (2026-12-15). Décisions O-U5b-1..5 : notes.md et report.md § c.
Réponses humaines : A-U5b-1 (Pre'Class ≤ 3 × Argv_Limit), A-U5b-2 (Post ≤ MAX), A-U5b-5 (pont privé de tranches dans
root_command, en U5b). A-U5b-3/4 : découpage de S2 (orchestrateur, consensus Astra).

## Sous-lots (ordre d'exécution)

| # | Sous-lot | Contenu | Agent / rôle | Statut | Refus | Preuve |
|---|----------|---------|--------------|--------|-------|--------|
| S2d | Prérequis, observation | `prerequisites.ad?` (record public → privé + constructeurs + accesseurs UTF-8), vérification de `context-observation` | Haiku 7d07bc3a, 1cb53e49 → Sonnet 0e4e258c | oracle-passed (Terra r1 SHIPS 16c09134) | 2 (gate) | d15886f6 ; VPS 9/9 RC 0 ; prove-diff cli NEW 0 |
| S2b-1 | Unité Value_Slices prouvée | `Aclida.CLI.Value_Slices` + lemmes Ghost (Cut, Boundary, Octets_Before_Scalars, Scalar_Slice) | Haiku c0a1c21d, 75d2612a | oracle-passed (Terra r2 SHIPS e9124aa5) | 1 (revue) + 2 (gate) | 4187f2bf (VPS 6/6 sauf FORMAT) + 340c2de4 format (VPS build/pre-review 0 @d4592d6d) ; prove-diff cli 112=112 |
| S2p | Conception du pont de tranches | avis aveugle Astra high : extraire de l'argument UTF-8 d'origine la tranche d'une valeur parsée, aux frontières de caractère, avec preuve d'identité (A-U5b-5) ; sortie = spec du pont, unités, contrats, lemmes | Astra 417faa72 | done | 0 | Q-U5b-6 → A-U5b-6.1/6.2 |
| S2b | Chaîne des valeurs parsées | `Option_Values` (stockage `Stored_String`, `Make`/`Text` en UTF-8, `Raw` exact), `Add_Value`, `Make_Occurrence`, `Context.Record_Occurrence`, factories `Make_*` et primitives publiques de `Command.Options` ; pont privé root_command (S2p) et ses sites d'appel seulement | Haiku 9db2fac7, 4561a085 | oracle-passed (Terra r2 SHIPS eaaf04f7) ; reste : liaison fournisseurs (A-U5b-6.2) | 0 | |
| S2b-3 | Implicites en UTF-8 | Get_Implicit_Value/Set_Optional_Value/stockage UTF-8, floats via chaîne Numeric.Image, tests implicites | Haiku af294e10, f2a73d6d, 1c6b30ab | oracle-passed (Terra r2 SHIPS eaaf04f7, r4 SHIPS 85416085) | 1 (revue) + 1 (gate) | 82d144a9 VPS 9/9 ; b4619805 build/test/pre-review 0 |
| S2c | `Extended_Option` (O-U5b-10) + S1b-1 noms + AoRTE AST | eae3d213, 2364b695, ee2a831b, 107060b0, 76d4e841, 1803c845, 466cc4a8 | Haiku ea431083, 191cf24e, 7d931d02, fd53a0e6 → Sonnet 67fbe499, d8ba2344 | revue SHIPS (Terra r4 e5cf78b4) ; gate VPS 9/9 @f82cfa1e (run 6fc68e4b) ; 466cc4a8 au prochain run | 3 (revue) + 1 (preuve) | preuve locale = baseline |
| S2c-old | `Extended_Option` privé | record public de 67 fichiers, contient `Short_Name` (gelé U5c) : avis Astra avant | codeur Haiku | todo | 0 | |
| S1b | Arguments hors primitives d'ingress | getters/setters (`Name`, `Description`, `Env_Name`, `Group_ID`, `Deprecation_Message`, `Default_Hint`, `Long_Name`, `Display_Name`), `Hint`/`Delimiters` en texte UTF-8 (constructeurs `Wide_Wide_String` gardés), `Declarable_Name` rebasé sur `UTF_8_String`, records publics (`Category_Description`, `Allowed_Value_Detail`, `Enumeration_Value_Info`, `Deprecation`…) → privés + accesseurs, collections publiques (`Get_Values`, `Get_Completion_Values`, `Get_Accepted_Values`, `String_Type_Vectors`/`_Array`) → type collection privé à `Element` UTF-8 ; retrait des ponts U5a `To_String_Type (Long_Name)` et `To_String_Type (Alias)` ; redéfinitions `types-*` et `completion-shells-registry` des primitives concernées | S1b-1 (dans S2c), S1b-2a bdc6163e, S1b-2b 942fdfba, 8060ed05, 3c66531d | oracle-passed (S1b-2a Terra r1 SHIPS 6564debc ; S1b-2b Terra r2 SHIPS 555e4304) | 1 (revue S1b-2b) | VPS @ff6d0041 (S1b-2a) ; @5b116da1 8/9 + A-U5b-22 ; @346805fa build/test/pre-review 0 |
| S1a-1 | Fournisseurs = entrée externe (A-U5b-6.2) | Bind_Config_Providers : borne + Oversized_Message, réparation, bruts | Haiku dc13c2f1 | oracle-passed (Terra r1 SHIPS f028cc16) | 1 (gate format) | 79ab4e4b VPS 8/9 + d2e95c70 build-dev/test-cli/pre-review 0 |
| S1a-2/3 | Primitives UTF-8 + borne AoRTE | 2fcf1a12, bccbf2a6 | Sonnet 4e94c791, Haiku ddb4254c | oracle-passed (Terra SHIPS f960c0d1, 4384737d ; A-U5b-10 humain) | 0 (revue) + 1 (disque) | VPS 9/9 @2fcf1a12 et @f82cfa1e, prove-diff cli 112=112 |
| S1a | Primitives d'ingress d'`Abstract_Argument` | `Add_Value_From_String`/`_Ingress`, `Rejection_Message`, `Get_Allowed_Values_Description`, `Get_Default_Value_As_String`, `Get_Default_Value` → `UTF_8_String` ; `Pre'Class => Length (Value) <= Aclida.Conversion.MAX_INPUT_LENGTH` (A-U5b-1) ; retrait des `*_Within_Limit` et seams `*-ingress_access` ; repli (c) si prove-diff échoue, rapporté ; valeurs fournies par le pont S2b ; redéfinitions `types-*`, `completion-shells-registry` | codeur Haiku | todo (après S2b) | 0 | |
| S3 | Command (O-U5b-14..17, A-U5b-16..20) | be1a0a63, c035ec76 ; Command_Lookup privé | Haiku ff030f1c, 61857a13, a9d17806, ba98f79d, 440f0bbd, 98cb8896 | revue SHIPS (Terra r2 26dadf07) ; gate VPS 8/9 @ff6d0041 (run cb532856), prove-diff-cli = 2 déplacés Q-U5b-22 ; Q-U5b-15, Q-U5b-22 ouvertes | 1 (revue) + 1 (preuve) | local 3186 OK, preuve = baseline sauf 2 déplacés (Q-U5b-22) |
| S3-old | Command | `Make_*`, getters, alias, exit codes, `Matches_Name`, vecteurs ; retrait `Anystrings_UTF_8_Replace` (command.adb:17, 164) | codeur Haiku | todo | 0 | |
| S4 | Context, Prerequisites.Predicates | `Failure_Text`/`Reported_Key` rebasés, records → privés, messages, `Command_Name` ; `Bounded_Failure_Text` : Post ≤ MAX, marqueur, plus long préfixe UTF-8 complet (A-U5b-2) | S4a..S4d (s4-design.md, O-U5b-20), codeurs Haiku séquentiels | oracle-passed (S4a f1146a85, S4b …48d265c1, S4c f09f5990, S4d …14769f76 ; VPS @2c2c389a) | 0 | |
| S5 | Validation (19 fichiers) | ordre descriptions → condition_interface → effect_interface → typed_constraints → concrete_conditions → concrete_effects → typed_rules → typed_relationships → constraints → validation | codeur Haiku (2 tâches) | oracle-passed (S5a-S5e clos ; VPS @e57ab641) | 0 | |
| S6 | Exigences et docs | llr_6 (signatures `Name : String_Type`), autres LLR citant des signatures, guide si une signature citée change, pot | codeur Haiku | oracle-passed (S6a 7239914d…, S6b 713a281e, S6c 877e4e8d…, doc 789f8f7a ; Terra SHIPS) | 0 | |
| S7 | Clôture | rebase sur main avec l'outillage fusionné ; `closing` tour (créneau parent) + `ci-local-fast` ; report.md | runner Haiku | todo | 0 | |

Pour chaque sous-lot :
- revue Terra neuve, à l'aveugle (SHIPS) ;
- si une spec, un contrat ou du ghost change, `prove-diff CRATE=cli` sur la crate entière au VPS (règle 5) ;
- `prove-unit` ne sert qu'au diagnostic (règle 11) ;
- adaptations hors périmètre listées dans report.md § « Hors périmètre ».

Rechiffrage (2026-12-15, après A-U5b-5) : le plan annonçait L (4 j). Nouvelle estimation : ~10 j de développement.
- S2d 0,5 ; S2p 0,5 ; S2b 3 (pont prouvé + chaîne) ; S2c 1 ; S1b 1,5 ; S1a 1 ; S3 1 ; S4 1 ; S5 1,5 ; S6 0,5 ;
  S7 1 (rebase + clôture tour).
- Facteurs : consommateurs hors lot (O-U5b-1), pont de tranches prouvé dans root_command (A-U5b-5), retours de
  codeurs Haiku sur des tâches trop larges (S2, S2a).
- Risque principal : la preuve du pont. Si elle échoue après une escalade complète → rapport au parent.

## Delta d'API publique
- Décidé par l'ADR-0045 et le plan : `String_Type` → `UTF_8_String` sur les paramètres et les retours, avec
  `Result'First = 1`.
- Décidé par l'ADR-0045 (A9, § 3 l. 216-220) : records et vecteurs publics porteurs de texte → privés, avec
  constructeurs et accesseurs (O-U5b-2, O-U5b-3).
- Décidé par l'humain (A-U5a-9) : un `Pre'Class` sur les primitives d'ingress. Sa borne est ouverte : Q-U5b-1.
- Ouvert : la postcondition de `Bounded_Failure_Text` (Q-U5b-2).
- Inchangé : constructeurs `Wide_Wide_String` (`To_Hint_Text`, `To_Delimiter_Set`) ; `Short_Name` (réservé à U5c).
