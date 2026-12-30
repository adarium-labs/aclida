# utf8-u6 — plan

Lot U6 de la migration UTF-8 (ADR-0045, `workflow/utf8-string-type/migration-plan.md` ligne U6) : exemples
(`libs/cli/examples/**`), `libs/docgen` (src + tests), `readme_quickstart` + `tools/check_readme_example.sh`, goldens
e2e, extraits de code du guide `docs/guide/` passent à l'API UTF-8 directe, sans aucune dépendance de code à anystrings.

Branche `feat/utf8-u6-examples-docgen`, base `main` = `c95effdc`. U5f (tests de `libs/cli`) en parallèle.

## Gate du lot
- 0 référence anystrings (`String_Type`, `String_Types`, `To_String_Type`, `Anystring`, `+"…"` de conversion) dans
  examples / docgen / README / guide (grep scripté, `workflow/utf8-u6/grep-gate.sh`).
- Tous les exemples compilés ET exécutés (e2e + `tools/check_readme_example.sh`) ; docgen vert.
- `prove-diff CRATE=cli` NEW = 0 (mains SPARK des exemples) ; closing complet + ci-local-fast au VPS.
- Manifestes : anystrings NON retiré des `alire.toml` (U7), sauf accord du parent.

## Sous-lots (statut)
| Id | Contenu | Statut |
|---|---|---|
| I0 | Inventaire lecture seule par crate (Haiku) | done |
| S1 | Exemples lot A (showcase_app, telemetry_hook, help_demo, hook_points) | oracle-passed (SHIPS r1) |
| S2 | Exemples lot B (value-provider-dotenv, command-shortcuts, positional_args_demo, custom_shell, relationships_demo, env_vars, env_mapping) + goldens e2e | oracle-passed (SHIPS r1 ; 4 P2 → S2-fix) |
| S3 | docgen (src + tests ; retrait `pragma Suppress (Discriminant_Check)` du backlog U5e) | oracle-passed (SHIPS r1 ; 3 P2 → S3-fix ; preuve VPS en cours) |
| S4 | README quickstart, `check_readme_example.sh`, guide `docs/guide/`, `libs/*/README.md`, examples README | oracle-passed (0 site ; grep-gate fd8cab58 RC 0, check_readme 0, e2e 36 scénarios 0, docgen 314) |
| C | Clôture : rebase si U5f mergé, `closing` + `ci-local-fast` VPS (runner), report.md, « prêt à merger » | in-progress |

Découpage S1-S4 + C validé par le parent (P-1) ; `docs/tech-specs` et `docs/requirements` hors U6 → U7.
Ajustements fins après I0 (compte réel, bien inférieur à l'estimation du plan : ~130 lignes concernées à `c95effdc`).
