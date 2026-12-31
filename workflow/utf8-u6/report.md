# utf8-u6 — rapport de lot

Branche `feat/utf8-u6-examples-docgen`, base `main` = `c95effdc` (inchangée : U5f pas encore mergé, pas de rebase).
Tête de code testée : `3f6f97b0` ; les commits suivants ne touchent que `workflow/utf8-u6/`.

**Prêt à merger** (décision de merge et push : humain).

## 1. Résumé
- Les 11 crates d'exemples qui citaient encore anystrings (showcase_app, telemetry_hook, help_demo, hook_points,
  value-provider-dotenv, command-shortcuts, positional_args_demo, custom_shell, relationships_demo, env_vars,
  env_mapping) et `libs/docgen` (src, tests, manifestes) sont sur l'API UTF-8 directe. Les 18 autres crates
  n'avaient aucun site. Aucun manifeste d'exemple ne citait anystrings (dépendance transitive par `aclida_cli`) :
  rien à retirer côté exemples ; U7 retire la dépendance de `libs/cli/alire.toml:44,54`.
- Gate du lot : `workflow/utf8-u6/grep-gate.sh` (fd8cab58) RC 0 sur examples / docgen / README / guide, exceptions :
  2 pages du guide et la ligne `README.md:235` (P-2, P-4, U7).
- docgen : `pragma Suppress (Discriminant_Check)` retiré (backlog U5e) ; aucune lecture de variante inactive révélée
  par les tests ; il masquait celle qui rendait la garde de `Message_Image` atteignable (O-U6-5).
- Revues : Terra 6.1 (profil Reviewer 5.6 indisponible, consigne parent), une neuve par round, toutes SHIPS ; 0 refus.
  P2 corrigés sans bloquer (règle 21) : S1 1, S2 4, S3 3, correctifs 3, couverture 1.
- Aucun changement de `libs/*/src` hors docgen, aucun test d'autre bibliothèque, aucune baseline ni exemption,
  aucun waiver, aucune nouvelle référence `Unbounded`.

## 2. Commits (c95effdc..3f6f97b0, hors docs(workflow))
- S1 : 21090d22 showcase_app, d4518ce1 telemetry_hook, 7d9d0555 help_demo, 4b3a1c38 hook_points.
- S2 : 5b382b3e value-provider-dotenv, 1a248062 command-shortcuts, a165329a positional_args_demo, 5dec62c7
  custom_shell, 8437432c relationships_demo, 1d6e86ce env_vars, 3ce8cd9c env_mapping, 81c52e35 help_demo (commentaires
  du manifeste), 349964a6 telemetry_hook (bbt non ASCII), d94b4944 README des exemples.
- S3 : 7afb08e9 Generate_Help, aa7ed957 docs docgen, 2cbd62ac retrait du Suppress.
- Correctifs de revue : 159f5d21, 72b9788d, ea0da4c4 (S2) ; 1a3cbf73 (S3) ; 0283eaff, e3e3e1bb, 12f06d42, f2e865f6,
  58789d19 (fix2).
- S4 : 7f75508d, fd8cab58 (grep-gate.sh).
- Couverture : fa019786 (garde), fcd67e41 (test), 3fd5614a (`--@covers none`).

## Décisions du parent (planification et périmètre)
- P-1 : tech-specs et docs/requirements hors U6 (U7) ; découpage S1-S4 + C ; comptage réel au rapport.
- P-2 : mentions du guide → U7 ; S4 peut être vide ; Generate_Help → UTF_8_String (spec publique docgen) ;
  commentaires String_Types de libs/cli et libs/common → U7.
- P-3 : Unbounded_String de docgen hors U6 (backlog), aucune nouvelle référence.
- P-4 : exception de LIGNE README.md:235 ; closing sur la tour, ci-local-fast sur le VPS.
- P-5 : condition « prêt à merger » : diff hors workflow/ entre le closing complet et la tête = commentaires Ada.
- Consignes : U6-01 par la dérivation du framework (Derive_Env_Name / Case_Map), relecteur gpt-6.1-terra,
  `ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2"` pour les builds locaux (OOM), tour pour les gates.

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
- `help_demo` : bannière et libellé du scénario 7 « String_Type » → « UTF-8 » (O-U6-1), golden 4 lignes.
- `telemetry_hook` : scénario ajouté `deploy préprod --verbose` → `env=préprod` en UTF-8 exact (C3 A9) (O-U6-2) ;
  avant, le code passait par `To_Latin_1` (sortie non mesurée à c95effdc).
- `custom_shell` : scénario ajouté `ACLIDA_COMPLETE_SHELL=nu custom_shell __complete -- --help` → candidat `--help`
  et `Display this help message and exit` (la tabulation n'est pas assertée par bbt) (O-U6-4).
- `value-provider-dotenv` : clé dérivée en majuscule Unicode complète au lieu d'octets ; aucun changement visible
  avec les options de l'exemple (toutes ASCII), pas de scénario (O-U6-3).
- Tous les autres exemples : sortie identique (captures avant/après des codeurs S1/S2, goldens bbt inchangés).

## Écarts
- Serena non utilisé par le codeur S1 (outils différés non chargés) ; corrigé dans les packets suivants.
- Builds locaux souvent bloqués par le verrou machine (U5f) ; un e2e local coupé (job détaché tué) relancé.
- `gnatprove --mode=check -P aclida_docgen.gpr` lancé directement par le codeur S3 : RC 1 sur `vss-strings.ads:489`
  (dépendance transitive) ; non retenu comme verdict : preuve VPS/tour RC 0.
- Closing r1 et r2 en échec (couverture, puis traçabilité des 2 tests ajoutés) : corrigés, re-run court sur la tête.

## Gates intermédiaires
| Run | Hôte | SHA testé | Étape | RC | Verdict |
|---|---|---|---|---|---|
| 129e45695907453fb8561a5186cb59a7 | paseo-agents | 9fb8105c | prove (froid, 3016 s) | 0 | common 8, style 8, cli 65 non prouvés |
| idem | idem | idem | prove-diff-docgen | 0 | 0 finding, baseline 0 |
| idem | idem | idem | prove-diff-cli | 0 | 65 = baseline 65, 0 NEW, 0 FIXED |
| local (S4) | dev | fd8cab58 | grep-gate.sh / check_readme_example.sh / `gmake e2e` / tests docgen | 0/0/0/0 | e2e 36 scénarios (29 cli, 5 style, 1 reflow, 1 docgen), docgen 314 |

## Gates de clôture
| Run | Hôte | SHA testé | Résultat |
|---|---|---|---|
| 9fc14e175b53454bb794382b68f836e6 (closing r1) | pc-amd-wsl | 79be12c6 | 25/26 RC 0 ; coverage RC 2 (`aclida_docgen-errors.adb` 20 → 21) → O-U6-5 |
| a0a5773445244cbcb247ee8866df3d4d (ci-local-fast r1) | paseo-agents | 79be12c6 | RC 0 (3525 s) |
| c3b08c069fbe43c3b96205c03b468a7c (closing r2) | pc-amd-wsl | 8978f5ad | 24/26 RC 0 : builds ×5, test-cli, test, check-client, 3 sondes, e2e, prove, prove-diff ×7 (common 8/8, style 8/8, cli 65/65, reflow, layout, aclida-terminal, docgen 0/0 ; 0 NEW, 0 FIXED), flow, coverage (errors.adb 19 ≤ 20), pot, dco ; reqs RC 2 et pre-review RC 2 (2 tests sans `--@covers`) |
| da72c987242d45cbac07be961d9a5126 (re-run court) | pc-amd-wsl | 3f6f97b0 | test 0 (docgen 316), reqs 0 (0 E-TRACE-UNTRACED), dco 0, pre-review 0 (7 catégories PASS, aucun waiver) |
| 3e1b4c8bc3ab4c3ea1bd9aec62e52fdf (ci-local-fast r2) | paseo-agents | 3f6f97b0 | RC 0 (3483 s, job act `workflow-push` PASS) |

Contrôle P-5 (8978f5ad..3f6f97b0, hors workflow/) : `git diff -U0 8978f5ad..HEAD -- . ':!workflow' | grep '^[+-][^+-]' |
grep -v '^[+-][[:space:]]*--'` → sortie vide ; diff = 2 lignes `--@covers none: …` ajoutées
(`libs/docgen/tests/src/aclida_docgen_json_reader_tests.adb:1777,1787`).
Disques : VPS 47 % → 51 % ; tour 13 % → 14 %.

## Sous-lot S4 (README, guide)
- Vide (aucun site), comme prévu : README, `readme_quickstart`, `tools/check_readme_example.sh` sans site ; le guide n'a que des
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
