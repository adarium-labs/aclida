# utf8-u5c — plan

Lot U5c (ADR-0045) : parsing/errors/i18n/diagnostics en UTF-8, bascule Short_Name, salvage lexer, backlog U5b § e.
Base main 14a155d4 ; rebase sur main après le merge FORMAT (aucun commit de code avant).
Découpage arrêté après avis Astra aveugle eb73e16f (notes.md § Avis Astra ; O-U5c-1, O-U5c-2).

| Sous-lot | Contenu | Fichiers (principaux) | Dépend de | Oracle | Statut |
|---|---|---|---|---|---|
| S0 | Planification, exploration, avis Astra, questions | workflow/utf8-u5c/* | — | — | oracle-passed |
| S1 | 3 cherry-picks séparés 12e83d49, d07478a5, d8ddcacc (contrats lexer), adaptation minimale | parsing-lexer.ad? | merge FORMAT + rebase | build, test-cli ; VPS `prove` + `prove-diff-cli` NEW = 0 (mesure 1) | in-progress |
| S2a | parsing-tokens + parsing-ast en UTF-8 (représentation privée, getters UTF-8 'First = 1), appelants, tests | parsing-tokens.ads, parsing-ast.ad?, appelants, tests | S1 | build, test-cli, prove-unit diag | oracle-passed (d30fab77, Terra r3 SHIPS) |
| S2b | parsing-lexer + parsing-parser en UTF-8 (noms courts historiques gardés) ; `Resolution_Result.Error_Name` typé + accesseur (A-U5b-15) ; seams ; tests ; 2 sites `Conversion_Boundary.To_Wide` d'arguments (attribution parent) | lexer.ad?, parser.ad?, seams, command.ad?, arguments.ad?, tests lexer/parser/posix | S2a | build, test-cli, prove-unit lexer (Gold) | oracle-passed (f019f799, Terra SHIPS) |
| S2c | Commit correctif Assign_Locations : double coordonnée scalaires/octets ; tests valeur attachée, séparateur présent/absent, valeur vide, positions de diagnostic, non-ASCII | parsing-lexer.adb, tests lexer | S2b | build, test-cli | oracle-passed (f4eb0b26, Terra r2 SHIPS) |
| S3a | i18n* (6) en UTF-8, `Tr` et callbacks ; stockage privé défini pour `Translation_Request`/paramètres ; adaptation des appelants `Tr` (dont 8 fichiers U5d, sites réservés) | i18n*.ad?, appelants Tr, tests i18n | S2 | build, test-cli, pot | oracle-passed (Q-U5c-6 en attente) |
| S3b | errors* (2) + `Types.Validation_Failure` (A-U5b-45) | errors.ad?, types.ads, appelants, tests error | S3a | build, test-cli | oracle-passed |
| S3c | diagnostics* (4) + rendu ; sites `To_Wide` de diagnostics (attribution parent) | diagnostics*.ad?, tests diagnostics | S3b | build, test-cli, prove-unit diag | oracle-passed |
| S4 | Bascule Short_Name en UN commit (O-U5c-1) : paquet `Aclida.CLI.Short_Names` + table d'intervalles générée (Lu Ll Lt Lm Lo Nd, UCD 18.0.0) + générateur (Q-U5c-1) ; stockage, lexer (2 chemins, groupes, valeur attachée), help, completion, IR, built-ins ; `-?` long-only ; tests `-@`/`-=` négatifs ; llr_8_parse.22 et llr_1_cmd.yaml:297-304 amendées (meta.decision, O-U5c-2) ; guide `-W` POSIX et `-o=file`. Relais de codeurs sur branche de travail `wip/u5c-short-names` (WIP commits), intégrateur squash → 1 commit signé | ≈ 110 fichiers (liste ci-dessous) | S2c (S3 conseillé) | build, test-cli, e2e, check-client, sondes CI, exemples touchés compilés | oracle-passed |
| S5a | Preuve du lien tranche Value_Slices ↔ valeur AST (Assign_Locations prouvable) ; retrait Pre testée + pont, provenance des octets bruts conservée (A-U5b-6.1) | lexer.adb, value_slices, root_command.adb (pont) | S4 | build, test-cli, prove-unit | deferred (A-U5c-15) |
| S5b | LLR dérivée de la troncature `Validate_All` (crate validation_truncation) | requirements/llr, tests validation_truncation | — | validate-reqs, trace-check | oracle-passed |
| S5c | Conversions totales aux tests completion (`To_UTF_8 (From_Env.Path)`, 4148/4158 à 14a155d4, O-U5b-19) | aclida_completion_tests.adb | S4 | test-cli | oracle-passed (sans objet, O-U5c-22) |
| S5d | Q-U5c-2/3 tranchées par consensus (O-U5c-3, O-U5c-4) : aucun travail, statu quo | — | — | — | oracle-passed |
| S6 | Clôture (créneau VPS demandé au parent) : rebase main ; `prove` + `prove-diff-cli` NEW = 0 (mesure 2, HEAD final) ; check-coverage, check-client, sondes CI (check_help_surface, check_framework_only, check_execution_context), test-cli, e2e, flow, reqs, pot, pre-review BASE=main, dco, ci-local-fast ; revue Terra fraîche du diff complet ; rapport | — | tout | RC vérifiés sur SHA final | oracle-passed (merge = décision humaine) |

Preuve : deux mesures complètes de la crate cli au VPS (après S1, au HEAD final) ; prove-unit diagnostic entre les
deux ; check-coverage/check-client/sondes passées AVANT S6 (après S4 au plus tard).

## Fichiers du commit Short_Name (S4) — liste réservée transmise au parent (O-P-1)
Version par sous-programme : voir notes.md § Liste réservée (établie par Explore a084608f).
Autres fichiers du commit (hors U5d) : arguments.ad?, command-options.ad?, parsing-tokens/lexer/parser.ad?,
commands-root_command.ad? (U5e), context.ad?, types-constrained-*.ad? (8), ≈ 50 tests, ≈ 22 exemples,
docs/guide/tutorials/01-getting-started.md, requirements/llr/llr_8_parse.yaml:434-447, llr_1_cmd.yaml:297-304.

## Questions ouvertes
- Q-U5c-1 : tranchée A-U5c-1 (humain) = extension de tools/ucd (src + regenerate.sh).
- Q-U5c-2 : tranchée O-U5c-3 (statu quo).
- Q-U5c-3 : tranchée O-U5c-4 (statu quo).
