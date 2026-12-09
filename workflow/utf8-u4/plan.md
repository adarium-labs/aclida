# utf8-u4 — plan (pile terminal sans anystrings)

Source : migration-plan.md ligne U4 ; ADR-0045 §1-3 (UTF_8_String public, Stored_String privé, A9), §5 (largeur) ;
A-U1-1 (questions.md utf8-string-type:240-257 : lever les pins larges de reflow, 7 assertions vertes).
Base main 752ef03f. Exploration 2026-12-08 (2 agents lecture seule) ; avis aveugle Astra a46268a8 en vol.

## Constats d'exploration (résumé)
- aclida_terminal : spec SPARK On, corps Off ; `Terminal_Buffer` record VISIBLE avec `Text : String_Type`
  (aclida-terminal.ads:141) et spans en indices de points de code (:118) ; `Put_To_Sink` `To_UTF_8` (adb:182).
- style : pas de SPARK ; aucun record public ne stocke de texte ; `Hyperlink_Results is new Aclida.Results
  (Success_Type => String_Type)` (ads:257) ; `Visible_Width` via `To_UTF_8` (adb:1344-1349) ; cache de détection
  `String_Type` dans le corps (adb:109-128).
- reflow : spec On / corps Off ; `Wrap_Options` record VISIBLE avec `Initial_Indent`/`Subsequent_Indent : String_Type`
  (ads:117-118) ; défaut §2.7 : `To_Latin_1` (adb:487, 542, 847, 955, 987, 1048, 1186) envoyé à umwi comme UTF-8 ;
  aucun appelant hors du crate. Pins larges : `libs/reflow/tests/alire.toml:19-22`,
  `libs/reflow/examples/paragraph_demo/alire.toml:34-38`.
- layout : package vide ; dépendance anystrings `alire.toml:11,17`, doc `src/AGENTS.md:12`.
- **Écart au plan de migration** : la ligne U4 (~165 refs, 3 j) ignore les appelants libs/cli encore en `String_Type`
  jusqu'à U5 : ~200 sites src (help renderer, errors, layouts, root_command, diagnostics) et ~680 sites tests
  (`Captured` ≈ 631) + docgen 1 + exemples. Stratégie de frontière à décider (avis Astra en vol).
- Baselines preuve : terminal/reflow/layout vides (0 check) ; style 8 checks hérités de `aclida-conversion.adb`
  (common). Couverture : reflow.adb 121, style.adb 144, terminal.adb 16 violations.

## Changements d'API publique
| # | Changement | Statut |
|---|---|---|
| 1 | Paramètres/résultats texte `String_Type` → `Aclida.UTF_8.UTF_8_String` : terminal `Plain`, `Styled`, `Display_Width`, `Captured`, `Render_To_String_Type` ; style `Render`(×2), `Prefix_For`/`Suffix_For`(×2), `Hyperlink`, `Try_Hyperlink`, `Strip_Ansi`, `Visible_Width`, `Hex`, `With_True_Color` ; reflow `Wrap`, `Fill`, `Indent`, `Dedent`, `Truncate` | décidé (ADR-0045 §1-2, plan U4) |
| 2 | Crates terminal/style/reflow/layout sans dépendance anystrings ; pins larges reflow levés | décidé (plan U4, A-U1-1) |
| 3 | `Default_Ellipsis` = « … » (U+2026) sans repli « ... » (repli propre aux backends étroits) | décidé (conséquence de la représentation unique, ADR §1 ; golden paragraph_demo.md:98 déjà « … ») |
| 4 | `Terminal_Buffer` : composant texte visible → privé/getters (A9) ; forme exacte | à valider |
| 5 | Unité des offsets de spans (`Start_Offset`/`Length`) : points de code → octets ? | à valider |
| 6 | `Wrap_Options` : `Initial_Indent`/`Subsequent_Indent` visibles → privé/getters/setters (A9) ; forme exacte | à valider |
| 7 | `Hyperlink_Results`/`Try_Hyperlink` : formel défini de `Aclida.Results` vs `UTF_8_String` indéfini | à valider |
| 8 | `Repeat_Plain (C : Character_Type)` → type du caractère | à valider |
| 9 | Nom `Render_To_String_Type` (garder / renommer) | à valider |
| 10 | Frontière libs/cli (String_Type) ↔ pile terminal (UTF_8_String) jusqu'à U5 : conversions aux sites d'appel / adaptateur transitoire / autre | à valider (écart au plan) |

## Sous-lots
| Sous-lot | Contenu | Dépend de | Statut |
|---|---|---|---|
| U4-L | layout : retirer anystrings (`alire.toml`), doc `src/AGENTS.md:12` ; vérifier build layout | — | oracle-passed (SHIPS r2 ; 2d79cfc2 ; prove-diff-layout RC 0) |
| U4-R | reflow : API #1, #3, #6 ; corps sans `To_Latin_1` (UTF-8 direct vers umwi, défaut §2.7) ; tests (support, constructeurs) + régression « é » / « → » ; pins A-U1-1 levés ; paragraph_demo ; manifest | #6 | oracle-passed (SHIPS r2 ; 612a1960..2e9a4858 + b3abc69f ; U4R-001 CLOSED) |
| U4-T | aclida_terminal : API #1, #4, #5, #8, #9 ; `Stored_String` en partie privée ; `Put_To_Sink` direct ; tests ; appelants cli/docgen selon #10 | #4 #5 #8 #9 #10 | oracle-passed (SHIPS ; 4bcc200d..68c4a1b9) |
| U4-S | style : API #1, #7 ; `Visible_Width` sans `To_UTF_8` ; cache de détection ; tests ; appelants cli/exemples selon #10 | #7 #10, après U4-T | oracle-passed (SHIPS r3 ; 0da4271f..092b9721) |
| U4-Z | clôture : CHANGELOG, docs (AGENTS.md, guide), baselines (accord humain si diff), revue finale, gate tour `closing` + `ci-local-fast` VPS | tous | oracle-passed (gate tour 7b50e194 20/20 RC 0 ; ci-local-fast VPS RC 0 ; rapport report.md) |

Ordre : U4-L tout de suite ; U4-R dès #6 ; U4-T puis U4-S (style dépend de terminal ? à confirmer) dès #10.

## Suivi
| Sous-lot | Agent | Commits | Refus revue | Statut |
|---|---|---|---|---|
| U4-L | Haiku 66fbabf9 (archivable) | 2d79cfc2 | 0 | oracle-passed (prove-diff-layout RC 0 vérifié) ; revue groupée avec U4-R ; anystrings absent des 4 manifestes depuis U4-S |
| U4-R | Haiku ca99dc00 (archivé) | 612a1960..2e9a4858, b3abc69f | 1 | oracle-passed (SHIPS r2) |
| U4-T | Haiku 7835a236 (archivé), puis relais Sonnet (ID non consigné) | 4bcc200d..68c4a1b9 | 2 Haiku + 1 Sonnet | oracle-passed (SHIPS r3) |
| U4-S | Haiku 102b718c (archivé), Sonnet 811b7b85 (archivé) | 0da4271f..092b9721 | 2 + 0 | oracle-passed (SHIPS r3) |
| U4-Z | Haiku (codeur neuf, session 3) | 83fd0b29 (T1), 5c2d9e85 (T2), c4519f0d (T3), T4 (plan) | 0 | oracle-passed |
