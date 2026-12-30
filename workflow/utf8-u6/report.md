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

## Sous-lot S4 (README, guide)
- Probablement vide : README, `readme_quickstart`, `tools/check_readme_example.sh` sans site ; le guide n'a que des
  mentions d'anystrings (pin, tableau des siblings), vraies tant qu'anystrings reste dépendance → U7 (P-2).

## Backlog U7
- Mentions anystrings du guide : `docs/guide/explanation/design-philosophy.md:71`,
  `docs/guide/how-to/use-aclida-in-a-crate.md:10,21,28,54` (P-2).
- Commentaires `String_Types` : `libs/cli/src/aclida-cli-context.adb:28`, `libs/common/src/aclida-utf_8.ads:18` (P-2).
- `docs/tech-specs/**` et `docs/requirements/**` (StrictDoc historique) qui citent anystrings/String_Type : hors U6,
  à traiter avec les docs projet en U7 (décision parent P-1).
