# utf8-u6 — rapport de lot

(à compléter à la clôture : résumé, décisions humaines, décisions sans l'humain O-U6-n, changements de comportement et
goldens justifiés, écarts, gates avec RC et SHA testé, backlog U7.)

## Périmètre et volume
- Comptage réel à `c95effdc` (grep, 2026-12-30) : ~130 lignes concernées dans 12 crates d'exemples + docgen + 2 pages
  du guide. Il remplace l'estimation du plan de migration (848 enveloppes, 119 références, ~1 000 lignes), déjà
  résorbée en grande partie par les lots précédents (décision parent P-1).

## Changements de spec publique
- `libs/docgen` : `Aclida_Docgen.Command.Generate_Help` rend `UTF_8_String` au lieu de `String_Types.String_Type`
  (traduction directe ADR-0045, décision parent P-2).

## Décisions sans l'humain (consensus orchestrateur + Codex aveugle)
- O-U6-1 : `help_demo` scénario 7, libellés « String_Type » → « UTF-8 » (bannière `=== Scenario 7: UTF-8 Generate_Help
  Output`, `(UTF-8 length: N chars)`) : `Generate_Help` rend `UTF_8_String` (`root_command.ads:2280-2282`) ; golden
  `help_demo/tests/help_demo.md` 4 lignes (7d9d0555). Avis Astra 3c5e9186 identique.

- O-U6-2 : `telemetry_hook`, payload du deploy : octets UTF-8 de la valeur d'environnement écrits tels quels (avant :
  `To_Latin_1`, octets différents pour une valeur non ASCII) ; correction UTF-8 voulue, scénario bbt non ASCII ajouté
  (finding P2 U6-01 de la revue Terra c7b2b1aa, fix proposé par le relecteur).

- O-U6-3 : correctifs des P2 de la revue S2 (dotenv : clé par `Derive_Env_Name (Long_Name, "")`, dérivation du
  framework, consigne parent ; stockage à discriminant de longueur sans allocation ; custom_shell / command-shortcuts :
  remplissage itératif). O-U6-4 : `(<>)` pour le provider dotenv, contrôle `Derived_Name_Fits` dans `Lookup`
  (absent au lieu d'une violation de `Pre`), `Total + (Count - 1)`, scénario bbt `Format_Output`, commentaire `-gnata`.
- O-U6-5 : couverture `aclida_docgen-errors.adb` (20 → 21 au gate 9fc14e17) : le TRUE de la garde de `Message_Image`
  n'était atteint que par la lecture de variante inactive masquée par le `Suppress` retiré ; `Error_Record` public
  permet légalement `Length > Max_Message` → garde gardée, réduite à une comparaison (les deux étaient équivalentes),
  test ajouté. Baseline et exemptions inchangées. Avis Astra 9db2980b concordant.

## Changements de sortie des exemples (goldens)
- `help_demo` : voir O-U6-1. Les autres exemples de S1 (showcase_app, telemetry_hook, hook_points) : sortie identique
  octet pour octet (captures avant/après du codeur S1).

## Gates intermédiaires
| Run | Hôte | SHA testé | Étape | RC | Verdict |
|---|---|---|---|---|---|
| 129e45695907453fb8561a5186cb59a7 | paseo-agents | 9fb8105c | prove (froid, 3016 s) | 0 | common 8, style 8, cli 65 non prouvés |
| idem | idem | idem | prove-diff-docgen | 0 | 0 finding, baseline 0 |
| idem | idem | idem | prove-diff-cli | 0 | 65 = baseline 65, 0 NEW, 0 FIXED |

## Sous-lot S4 (README, guide)
- Probablement vide : README, `readme_quickstart`, `tools/check_readme_example.sh` sans site ; le guide n'a que des
  mentions d'anystrings (pin, tableau des siblings), vraies tant qu'anystrings reste dépendance → U7 (P-2).

## Backlog hors U7
- docgen sans `-gnata` : aucune justification écrite hors de l'ancienne note du `.gpr` (lectures de `Get_Error` non
  gardées, corrigées depuis) ; réactiver les assertions dans `aclida_docgen.gpr` n'a pas été essayé (décision et
  mesure à faire, avec le lot docgen sans Unbounded_String).
- Lot dédié docgen « stockage sans Unbounded_String » (décision parent P-3 ; destinataire : après U7, lié à l'étude
  « collections non bornées »). `libs/docgen/src` stocke modèle et rendus en `Ada.Strings.Unbounded` (préexistant,
  sans lien avec anystrings). Le même lot étudie `Aclida_Docgen.Errors.Error_Record` : record public sans
  discriminant ni prédicat, qui admet des valeurs hors contrat (`Length > Max_Message`, d'où la garde de
  `Message_Image`, O-U6-5) ; options : type privé, ou prédicat / précondition, qui rendraient la garde inutile
  (changement de contrat public → décision humaine) (parent, 2026-12-31). Inventaire par unité : constraints.adb 4, constraints.ads 2, filename.adb 2, filename.ads 3, json_reader.adb 46, aclida_docgen_main.adb 4,
  man_renderer.adb 52, man_renderer.ads 3, markdown.adb 2, markdown.ads 3, markdown_renderer.adb 44, model.adb 12,
  model.ads 92, options.adb 11, options.ads 15, renderer.ads 4, roff.adb 2, roff.ads 3, writer.adb 6, writer.ads 2
  (lignes contenant « Unbounded », `libs/docgen/src/aclida_docgen-*`, mesuré le 2026-12-30 pendant S3). U6 n'en ajoute aucune.

## Backlog U7
- `libs/docgen/alire.toml` ne déclare pas `aclida_terminal`, utilisé par `aclida_docgen_main.adb` (arrive
  transitivement par `aclida_cli`) : à déclarer avec le nettoyage des manifestes (constat S3-fix 1a3cbf73).
- AGENTS.md annonce 310 tests docgen ; le compte réel est 314 (S3).
- Mentions anystrings du guide : `docs/guide/explanation/design-philosophy.md:71`,
  `docs/guide/how-to/use-aclida-in-a-crate.md:10,21,28,54` (P-2).
- `README.md:235` : liste des dépendances externes (« `anystrings`, `functional`, … ») — exception de ligne du
  grep de gate (application de P-2), à retirer avec la dépendance.
- Commentaires `String_Types` : `libs/cli/src/aclida-cli-context.adb:28`, `libs/common/src/aclida-utf_8.ads:18` (P-2).
- `docs/tech-specs/**` et `docs/requirements/**` (StrictDoc historique) qui citent anystrings/String_Type : hors U6,
  à traiter avec les docs projet en U7 (décision parent P-1).
