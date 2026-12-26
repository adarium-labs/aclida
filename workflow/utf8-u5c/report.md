# utf8-u5c — rapport de lot (prêt à merger sous réserve des décisions humaines listées)

## Résumé

**Statut : prêt à merger ; décisions humaines prises** (A-U5c-17 à A-U5c-20, § d).

- SHA du code, des gates et de la baseline : **e10ee543**. Les sources `libs/*/src` sont identiques à 0b9d6c67 ;
  e10ee543 n'ajoute que la baseline `tools/proof_baseline/cli.txt`.
- SHA de merge : le commit de ce rapport (`workflow/` seul).
- Base : `main` = c60a125f (rien à rebaser).

**But du lot.** Migrer en UTF-8 (`UTF_8_String`, ADR-0045 « une seule représentation de chaîne ») les unités
`parsing-*` (7), `errors*` (2), `i18n*` (6) et `diagnostics*` (4) de `libs/cli`, avec leurs tests et leurs traces, et
basculer en un seul commit les noms courts d'options (`-v`) de `Character_Type` vers un code point Unicode (lettre ou
chiffre : catégories Lu, Ll, Lt, Lm, Lo, Nd d'UCD 18.0.0). Le lot reprend aussi les contrats du lexer (3 cherry-picks)
et une partie du backlog d'U5b. Branche `feat/utf8-u5c-parsing-errors`, 215 fichiers, +12 271 / −4 820 lignes.

**Commits de code du lot** (`git log c60a125f..9321e9af`, hors `docs(workflow)` : 34 commits, dont 31 de code et
3 de documentation de fond). Les 45 autres sont des `docs(workflow)` (journal, questions, revues).

| Sous-lot | Commits de code | Titre |
|---|---|---|
| S1 contrats du lexer | 37fddafb | refactor(cli): contract the lexer's Find_Char and Append_Token helpers |
| | ad61ade2 | refactor(cli): carry the token capacity in the lexer's vector subtype |
| | 50cbefaa | style(cli): format the lexer contracts |
| S2 parsing | d30fab77 | refactor(cli): store parsing token and AST text as UTF-8 |
| | f019f799 | refactor(cli): carry lexer and parser text as UTF-8 |
| | f4eb0b26 | fix(cli): read the lexer's attached-value separator at its byte index |
| | 23f4aed8 | fix(cli): restore the parsing proof after the UTF-8 migration |
| S3a i18n | 46f437a5 | refactor(cli): carry the active locale as UTF-8 |
| | 479313ba | refactor(cli): carry translation requests and results as UTF-8 |
| | 712cd5d6 | fix(cli): prove the UTF-8 translation composition |
| | 9f2afbdf | refactor(cli): translate plain messages as UTF-8 |
| | 87a5d712 | fix(cli): build the env-read-failure test crate against the UTF-8 i18n API |
| | 0b5f010f | refactor(cli): carry the remaining translation helpers as UTF-8 |
| S3b errors | 37e89d10 | refactor(cli): report typed validation failures as UTF-8 |
| | 8e20d6c9 | refactor(cli): carry error template substitutions as UTF-8 |
| | 861e044b | refactor(cli): carry CLI errors as UTF-8 |
| S3c diagnostics | 10cfdb83 | refactor(cli): bound the stored error suggestions by contract |
| | d9915bfd | style(cli): format the files of the validation failure migration |
| | e5ed5468 | fix(cli): require a delimiter for several implicit option values |
| | 0557687a | refactor(cli): carry parse diagnostics as UTF-8 |
| | 97d022f1 | fix(cli): keep a delimiter while an option has several implicit values |
| | 9dc471fb | refactor(cli): carry diagnostics as UTF-8 |
| | beb6de60 | refactor(cli): render diagnostics from UTF-8 text |
| S4 noms courts | 55a00a2f | refactor(cli): type option short names as Unicode code points |
| A-U5c-16 résidu du lexer | 994de1f2 | refactor(cli): drop the residual character API of the lexer |
| | c077ba2e | style(cli): format the validation truncation tests |
| Couverture | 41ab2091 | test(cli): cover the U5c parsing and diagnostics branches |
| | 376b45dc | test(cli): cover each field of the option equality of a command |
| | 17e30982 | test(cli): cover the single-digit capacity diagnostic and the boundary predicate |
| | 0e01df71 | test(cli): fix the traceability of the coverage tests |
| | 3ae6bbd5 | test(cli): state the reason on the boundary predicate trace tags |

Documentation de fond : 2a149ebe `docs(cli)` (retire le nom `Tr_Template_ST`), ec927e96 `docs` (replis de lignes),
e64e969d `docs(requirements)` (LLR dérivée de la troncature de `Validate_All`, S5b).

Sous-lots non commités ou sans objet : S5a reporté (§ k), S5c sans objet (O-U5c-22), S5d sans objet (O-U5c-3, O-U5c-4).

## a. Revue : verdicts et refus par sous-lot

Chaque sous-lot est relu par un relecteur Terra neuf, à l'aveugle, à chaque tour ; seuls P0 et P1 refusent. Compteurs
de refus (notes.md) :

- **S2a (tokens, AST)** : 2 (détail : r1 P1 `To_UTF` non total ; r2 même point ; escalade codeur Sonnet ; r3 SHIPS)
- **S2b (lexer, parser)** : 0 (détail : SHIPS en r1)
- **S2c (Assign_Locations)** : 1 (détail : tests `--@covers none` alors qu'une LLR existe ; r2 SHIPS)
- **Preuve du S2** : 1 (détail : `pragma Assertion_Policy` interdit, `Extract_Word` ; r2 SHIPS)
- **S3a-core (i18n)** : 1 (détail : précondition `Index <= Param_Count` = décision humaine (A-U5c-6) ; r2 SHIPS)
- **S3a (autres), S3b** : 0 (détail : SHIPS)
- **S3c-Parsing** : 1 (détail : défaut public ajouté sur `Kind` ; r2 SHIPS)
- **S4 (noms courts)** : 2 (détail : checkpoint B+C : borne `16#10FFFF#`, `Valid_From` récursif ; finale r1 :
  `Collect_Already_Used` par octet)
- **S5b (LLR `Validate_All`)** : 1 (détail : `implemented_by` incomplet ; r2 SHIPS)
- **Revue de lot du diff complet** : 1 (détail : résidu lexer (`Is_Option_Char`, `Is_Whitespace`) ; corrigé, A-U5c-16)
- **Tests de couverture** : 1 (détail : tests de `Is_Boundary` cités à une LLR hors sujet ; corrigé, r2 SHIPS)

## b. Gate de clôture

Deux SHA distincts, parce que les derniers correctifs ne touchent que des tests et de la documentation.

### (a) Closing complet au VPS sur d2461449

Run `6ba6f5b5ea77413f9ffd5e37b8f72733` @d2461449, `state=ok`, 21 étapes, toutes à RC 0.

| Étape | RC | Durée (s) | Remarque |
|---|---|---|---|
| build-dev | 0 | 86 | |
| build-style-dev | 0 | 13 | |
| build-style-release | 0 | 9 | |
| build-release | 0 | 151 | |
| build-all-crates | 0 | 318 | |
| test-cli | 0 | 950 | |
| e2e | 0 | 211 | |
| prove | 0 | 2539 | preuve à froid |
| prove-diff-common | 0 | | 8 = 8 |
| prove-diff-style | 0 | | 8 = 8 |
| prove-diff-reflow | 0 | | aucun finding |
| prove-diff-layout | 0 | | aucun finding |
| prove-diff-aclida-terminal | 0 | | aucun finding |
| prove-diff-cli | 0 | | 66 findings pour 111 en baseline ; 45 FIXED, 0 NEW |
| prove-diff-docgen | 0 | | aucun finding |
| flow | 0 | 56 | |
| coverage | 0 | 2272 | 90,92 % pour 87,34 % en baseline, aucune régression |
| reqs | 0 | 80 | |
| pot | 0 | 16 | |
| dco | 0 | 5 | |
| pre-review | 0 | 154 | toutes catégories PASS ; 4 NEEDS-EVIDENCE de masquage préexistants |

Les 4 NEEDS-EVIDENCE de `MASKING` sont du « masquage préexistant dans un statement modifié ». Chacun est un
`SPARK_Mode => Off` posé sur une déclaration déjà présente avant le lot, dont le statement a été modifié (types UTF-8) :

- `i18n.ads:325` : `procedure Activate (Translator, Locale : UTF_8_String)` avec `SPARK_Mode => Off`.
- `i18n.ads:357` : `function Translate (Request : Translation_Request) return UTF_8_String` avec `SPARK_Mode => Off`.
- `i18n.ads:426` : `function Detect_Locale return UTF_8_String` avec `SPARK_Mode => Off`.
- `lexer.adb:784` : `procedure Assign_Locations (Tokens, From, Arg, Index, Level)`, `SPARK_Mode => Off` dans le corps.

**Acceptés tels quels par l'humain (A-U5c-20).** Le gate rend RC 0 (aucun waiver demandé, `PRE_REVIEW_ALLOW` non
posé) ; ces 4 lignes restent NEEDS-EVIDENCE, pas FAIL. Backlog Track 3 et lot dédié S5a (§ j).

### (b) Étapes rejouées sur le SHA final 0b9d6c67

**Au VPS** : étapes qui dépendent des tests ou de la documentation, demandées par le parent : `build-all-crates`,
`test-cli`, `coverage`, `reqs`, `pot`, `pre-review:BASE=main`, `dco`, `ci-local-fast`.

Deux runs VPS. Run 0d8b5953 sur 9321e9af (code identique, CHANGELOG absent). Puis F2 = 0b9d6c67 (commit
`docs(changelog): record the U5c public API changes`, CHANGELOG.md seul, +19 lignes ;
`git diff --stat 9321e9af 0b9d6c67`) :
pre-review, dco et ci-local-fast rejoués sur ce SHA. Un changement du CHANGELOG ne touche que pre-review et dco (et
ci-local-fast, rejoué de toute façon). Le commit du rapport qui suit ne touche que `workflow/`.

| Étape (VPS) | RC | Run | SHA testé |
|---|---|---|---|
| build-all-crates | 0 (323 s) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| test-cli | 0 (914 s) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| coverage | 0 (2330 s ; PASS, 90,92 % contre 87,34 %) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| reqs | 0 (79 s) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| pot | 0 (16 s) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| pre-review:BASE=main | 0 (155 s) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| dco | 0 (4 s) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| ci-local-fast | LOST (« Terminated », 2 timeouts SSH, sans `.rc`) | 0d8b59533f5f498896117b81990c2edd | 9321e9af |
| pre-review:BASE=main | 0 (170 s ; 199 fichiers, FORMAT PASS) | 695849890b6942ddbe27be18c2c16371 | **0b9d6c67** |
| dco | 0 (3 s) | 695849890b6942ddbe27be18c2c16371 | **0b9d6c67** |
| ci-local-fast | 0 (2972 s) | 695849890b6942ddbe27be18c2c16371 | **0b9d6c67** |

`coverage` : PASS, aucune régression contre la baseline (87,34 %). `pre-review` du run F2 : TREE, COMMITS, MASKING,
TESTS, TRACE, FORMAT PASS. `ci-local-fast` du run F2 : job
`act workflow-push` PASS, 6 jobs (plan, ADR-0019 Text_IO gates, requirements, build every crate, AUnit suites, SPARK
flow baseline). Le `ci-local-fast` du premier run est perdu (voir § i) ; sa relance sur 0b9d6c67 vaut pour le SHA final.

**En local** sur le code (runner 1731106a ; `/tmp/u5c-s6-final/rc.txt`, lu pour ce rapport), tous à RC 0,
`HEAD=9321e9af` (sources identiques à 0b9d6c67, seul le CHANGELOG diffère) :

| Étape locale | RC | Fin (2026-12-26) |
|---|---|---|
| build | 0 | 01:39 |
| gmake test complet (8 suites, 4199 tests, 0 échec, dont 3316 pour libs/cli) | 0 | 01:50 |
| e2e | 0 | 01:53 |
| check-client | 0 | 01:55 |
| sonde check_help_surface | 0 | 01:56 |
| sonde check_framework_only | 0 | 01:56 |
| sonde check_execution_context | 0 | 01:56 |
| pot | 0 | 01:56 |

### (c) Sources identiques entre d2461449 et 0b9d6c67

`git diff --stat d2461449 0b9d6c67 -- 'libs/*/src'` (exécutée pour ce rapport) : **sortie vide**. Les sources des
bibliothèques (`libs/*/src`) sont donc identiques : `prove`, `prove-diff`, `flow`, les builds et `e2e` de d2461449
valent pour 0b9d6c67.

`git diff --stat d2461449 0b9d6c67` liste 4 fichiers (les 3 de tests et de notes, plus le CHANGELOG) :

```text
 CHANGELOG.md                                          | 19 +++++++++++++++++++
 libs/cli/tests/src/aclida_boundary_cuts_tests.adb     |  6 +++---
 libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb |  1 +
 workflow/utf8-u5c/notes.md                            | 13 +++++++++++++
 4 files changed, 36 insertions(+), 3 deletions(-)
```

Les tests `libs/cli/tests/src` changent entre d2461449 et 9321e9af ; ils sont couverts par le run VPS 0d8b5953
(`test-cli`, `coverage`) sur 9321e9af, et les sources `libs/*/src` par `prove-diff` de 6ba6f5b5.

### (d) Gate de baseline sur e10ee543

Commit `e10ee543` `chore(proof): record the cli findings the U5c lot removed`. Deux runs VPS sur ce SHA :

| Run | Étape | RC | Remarque |
|---|---|---|---|
| 7757b4e9d0df44fab645499f0b238f36 | prove | 0 | 2576 s |
| 7757b4e9d0df44fab645499f0b238f36 | prove-diff-cli | 0 | 66 findings, 66 dans la baseline, 0 nouveau |
| 7757b4e9d0df44fab645499f0b238f36 | dco | 0 | |
| 7757b4e9d0df44fab645499f0b238f36 | pre-review | 2 | MASKING FAIL seul (citation ci-dessous) |
| 3dab6d2050944c659a6f1a67cb80812f | state | ok | |
| 3dab6d2050944c659a6f1a67cb80812f | pre-review (MASKING waivé) | 0 | seule ligne levée : `cli.txt` |
| 3dab6d2050944c659a6f1a67cb80812f | dco | 0 | |

Citations : `prove-diff-cli` « 66 finding(s) now (0 error(s), 66 unproved check(s)), 66 in the baseline » et « ok — no
new finding in cli ». `pre-review` (run 7757) : MASKING FAIL « 1 baseline file(s) changed:
tools/proof_baseline/cli.txt ». Ligne waiver (run 3dab) : « waiver: pre-review BASE=main PRE_REVIEW_ALLOW=MASKING
(human decision, passed explicitly) ».

`git diff --stat 0b9d6c67 e10ee543` (sortie réelle) :

```text
 tools/proof_baseline/cli.txt |  45 ----
 workflow/utf8-u5c/notes.md   |  20 ++
 workflow/utf8-u5c/plan.md    |   2 +-
 workflow/utf8-u5c/report.md  | 565 +++++++++++++++++++++++++++++++++++++++++++
 4 files changed, 586 insertions(+), 46 deletions(-)
```

Le diff de code est, lui, réduit à `tools/proof_baseline/cli.txt` : `git diff --stat 0b9d6c67 e10ee543 -- libs tools
CHANGELOG.md requirements` ne sort que `tools/proof_baseline/cli.txt | 45 ----` (45 suppressions, 0 ajout).
Les autres fichiers sont ceux du journal et de ce rapport (`workflow/`).

## c. Preuve

Mesure finale `prove-diff` (run 6ba6f5b5, d2461449, valable pour 0b9d6c67 : sources `libs/*/src` identiques) :

| Crate | Findings | Baseline | Verdict |
|---|---|---|---|
| cli | 66 | 111 | 45 FIXED, 0 NEW |
| common | 8 | 8 | identique |
| style | 8 | 8 | identique |
| reflow, layout, aclida-terminal, docgen | 0 | 0 | aucun finding |

Aucune exemption, aucun `pragma Assume`, aucun `Annotate`, aucun budget de preuve ajouté, aucune
`Assertion_Policy Ignore` nouvelle. Les 45 findings corrigés viennent surtout du lexer (contrats repris en S1,
`Assign_Locations` en S2c et sa preuve) et du parser.

## d. Décisions humaines

Réponses données par l'humain, via le parent, datées dans `questions.md`. Une ligne par décision.

- **A-U5c-1** : Le générateur de la table des catégories de noms courts étend `tools/ucd` (seulement `src` et
  `regenerate.sh`, aucun `.gpr` ni `alire.toml`), une seule version UCD, tables de casse de libs/common inchangées
- **A-U5c-5** : L'observateur d'échec du traducteur reçoit le plus long préfixe UTF-8 complet dans 200 octets, sans
  marqueur ; test 199 « a » + « é » + « z »
- **A-U5c-6** : Précondition publique `Index <= Param_Count` sur `Param` et `Set_Param` gardée ; test de capacité
  complète (8 + 8) ajouté
- **A-U5c-7** : Type public `Param_Value` + `To_Param` + `Param_Array` gardés (a posteriori ; voir O-U5c-11)
- **A-U5c-8** : Migration complète d'`Errors` : `Substitution` privé + `Make_Sub` + lecteurs ; textes de `CLI_Error`
  privés + 4 lecteurs ; type privé de suggestion, capacité 3
- **A-U5c-9** : `Get_Suggestion (Error, Index)`, précondition `Index <= Get_Suggestion_Count`, compte borné à 0 .. 3
  par contrat ; `Get_Suggestions` retiré
- **A-U5c-10** : `Highlight` privé avec `Get_Text`/`Get_Role` ; `Parse_Diagnostic_Text` privé avec
  `Make_Parse_Diagnostic`, `Get_Message`, `Get_Token`
- **A-U5c-11** : Le token d'un diagnostic est coupé à 4 096 **code points** (marqueur compris), pas en octets ; le
  token stocké reste entier
- **A-U5c-12** : Précondition publique `Length (Values) <= 1 or else Has_Delimiters (O)` sur `Set_Optional_Value` ;
  REQ-IRJSON-018 amendée
- **A-U5c-13** : `Has_Delimiters (Option'Class)` gardée, `Implicit_Count (Option'Class)` ajoutée, précondition
  publique sur `Set_Delimiters`
- **A-U5c-14** : `Create_Help_Flag_Fallback` supprimée ; l'aide devient `--help` seul quand `-h` est pris
- **A-U5c-15** : S5a reporté à un lot dédié après les merges d'U5c et d'U5d (§ k) ; A-U5b-6.1 amendé
- **A-U5c-16** : `Is_Option_Char` retirée, `Is_Whitespace` privée, `with String_Types` retiré de la spec du lexer
- **A-U5c-17** : merge = oui. Le merge et le push sont faits par le parent.
- **A-U5c-18** : les LLR dérivées `llr_1_cmd.66` et `llr_9_val.39` (§ g) sont signées par l'humain. La signature
  formelle passe par `gmake signoff`, réservé à l'humain ; `requirements/signoffs.yaml` n'a pas été écrit par un agent.
- **A-U5c-19** : baseline `tools/proof_baseline/cli.txt` 111 → 66 findings (§ h), avec waiver `MASKING` limité au
  commit de baseline (précédent A-U5b-52).
- **A-U5c-20** : les 4 NEEDS-EVIDENCE de `MASKING` (§ b) sont acceptés tels quels. Backlog Track 3 et lot dédié S5a.
- **A-P-Repr** : Règle permanente : une précondition publique de représentabilité (borne de longueur) se décide par
  consensus orchestrateur et Codex aveugle si aucun appelant réel n'est touché, avec un test et un renvoi au rapport

Pas de réponse humaine pour A-U5c-2, A-U5c-3 ni A-U5c-4 : Q-U5c-2 et Q-U5c-3 sont tranchées par consensus
(O-U5c-3, O-U5c-4) ; Q-U5c-4 (LLR du test de `Get_Error_Name`) est close par le parent, sans question à l'humain
(ralliement, O-U5c-7).

## e. Décisions prises sans l'humain (consensus avec un Codex aveugle)

Méthode : ma position écrite dans `notes.md` avant lecture de l'avis ; avis aveugle d'Astra (conception) ou de
Terra (classification, atteignabilité) ; avis concordant ⇒ décision, sinon question humaine. Quand l'agent n'est
pas connu, c'est dit.

### Écarts de méthode (à relire au merge)

- **O-U5c-11** (`Param_Value`, `To_Param`) a été prise **sans question préalable** : nouveau type public décidé par
  consensus (Terra 54b00b8b). La règle « tout nouveau public non prévu = question avant le commit » est venue après ;
  l'humain l'a validée a posteriori par A-U5c-7.
- **O-U5c-21** (`No_Short_Option` gardée) et **O-U5c-24** (`Decimal_Image` : test et non précondition) sont des
  **ralliements** : ma position initiale était différente (supprimer `No_Short_Option` ; `Pre => Value >= 10`).
  La mienne reposait sur une prémisse fausse dans le second cas (voir plus bas).
- **O-U5c-23** a été **révisée** : Astra avait conclu `Ghost` pour `Is_Boundary` ; le compilateur le refuse
  (« incompatible ghost policies »), donc la décision devient un test direct par seam.
- O-U5c-7 est aussi un ralliement (Terra : LLR nouvelle ; moi : clause d'une LLR existante). O-U5c-13 a été révisée
  par le parent (précondition privée au lieu d'un clamp).

### Table des décisions

- **O-U5c-1** : Le paquet `Aclida.CLI.Short_Names` et sa table entrent dans le commit unique de la bascule (pas de
  commit préalable) (avis : Astra eb73e16f ; ralliement à la lecture stricte de la décision humaine)
- **O-U5c-2** : `llr_1_cmd` (texte sur `-?`) amendée dans le même commit que les noms courts (avis : planification
  (oubli relevé par Astra eb73e16f))
- **O-U5c-3** : `Get_Default_Value` gardée en l'état : corps de base inatteignable (18 paires redéfinies), aucune API
  changée (avis : Astra e17e2859, concordant)
- **O-U5c-4** : `Simple_Lower` de libs/common non touché : aucune postcondition de bien-formation (fausse en l'état),
  aucun consommateur dans le lot (avis : Astra e17e2859, concordant)
- **O-U5c-5** : Forme d'API du parsing : textes de jetons et d'AST dans des porteurs privés à accesseurs UTF-8,
  `Get_Error_Name` total (avis : Astra 2a37c78d, concordant)
- **O-U5c-6** : Branche U+FFFD de `Make_Short_Option` gardée jusqu'à S4 (conversion totale documentée), test direct,
  aucune précondition provisoire (avis : Terra 3709a37a)
- **O-U5c-7** : LLR dérivée **nouvelle** `llr_1_cmd.66` pour `Get_Error_Name` (avis : Terra 3709a37a ; ralliement (ma
  position : clause de `llr_8_parse.27`))
- **O-U5c-8** : Défaut latent d'`Assign_Locations` : correctif préparatoire sans test rouge ; tests tracés à
  `llr_8_parse.67` (avis : Terra 1f0d73e7, concordant)
- **O-U5c-9** : Contrats **privés** de `Skip_Whitespace` et `Extract_Word` (frontière de séquence UTF-8) (avis : Terra
  74e1b621, concordant)
- **O-U5c-10** : Forme d'API d'i18n : `Ctxt` en `UTF_8_String`, `Tr_Template_ST` fusionnée dans `Tr_Template`,
  porteurs privés (avis : Astra 01f82ae0 ; ralliement (ma position : `Ctxt : String`))
- **O-U5c-11** : `Param_Value` + `To_Param` + `Param_Array` (pas de réutilisation de la collection de
  `Translation_Request`) (avis : Terra 54b00b8b ; **sans question préalable**, validée par A-U5c-7)
- **O-U5c-12** : Forme d'`Errors` (3 commits : `Validation_Failure`, `Substitution`, `CLI_Error`) ; débordement
  terminal de `Format_With_Template` corrigé (avis : Astra f82b358b, concordant)
- **O-U5c-13** : Troncature de `Store_Suggestions` inatteignable ; **révisée par le parent** : précondition privée,
  clamp retiré (10cfdb83) (avis : Terra b2065550)
- **O-U5c-14** : Forme de S3c : 4 commits, rendu via `Decode_Run` de libs/common, géométrie mixte conservée (avis :
  Astra ac113bf5, concordant)
- **O-U5c-15** : `Bounded_Token` en code points (4 084 + marqueur = 4 096), token stocké entier, contrat interne en
  unités privées (avis : Astra 7d7bf1db ; exigence humaine A-U5c-11 appliquée)
- **O-U5c-16** : Argv mal formé dans le rendu : inatteignable (l'ingress répare), aucun test ajouté (avis : Terra
  4714ffb5)
- **O-U5c-17** : Méthode de S4 : relais de codeurs sur branche `wip/u5c-short-names`, squash en un commit signé (avis
  : Astra aacea241, concordant)
- **O-U5c-18** : Post de `Is_Valid_Short_Name` : équivalence exacte sur 0 .. 127 (alphanumériques ASCII) (avis : Astra
  aaae1e45, concordant)
- **O-U5c-19** : Post de `Is_Valid_Short_Name` : borne `<= 16#10FFFF#`, pas de précondition (avis : Terra 4a5b44d8,
  concordant)
- **O-U5c-20** : Clés de recherche de noms courts en `Wide_Wide_Character` brut, fonction totale (avis : Terra
  4a5b44d8, concordant)
- **O-U5c-21** : `No_Short_Option` (visible dans `Parser`) gardée, retypée (avis : Terra 4a5b44d8 ; **ralliement** (ma
  position : supprimer))
- **O-U5c-22** : S5c sans objet : depuis U1, `To_UTF_8` d'un `String_Type` copie les octets, donc total ; finding
  O-U5b-19 caduc (avis : Terra b7b81612, concordant)
- **O-U5c-23** : `Is_Boundary` : `Ghost` refusé par le compilateur ; test direct par seam (vrai aux offsets 0 et 2,
  faux à l'offset 1 de « é ») ; source inchangée (avis : Astra 255266b5 ; **révisée**)
- **O-U5c-24** : `Decimal_Image` : atteignable (`Max_Tokens` et `Max_Nodes` configurables de 1 à 10 000) ; test
  `Capacity_Text ("tokens", 1)`, pas de précondition (avis : Astra 255266b5 ; **ralliement**)

## f. Changements d'API publique et changements visibles

### Nouveau paquet `Aclida.CLI.Short_Names` (S4)

- `Is_Valid_Short_Name (C : Wide_Wide_Character) return Boolean` : vrai exactement pour les code points des
  catégories Lu, Ll, Lt, Lm, Lo, Nd (UCD 18.0.0), sans locale. Post : équivalence avec `[0-9A-Za-z]` sur 0 .. 127 et
  `C <= 16#10FFFF#` si vrai (O-U5c-18, O-U5c-19). Table d'intervalles générée par `tools/ucd` (746 intervalles ;
  vérifiée exhaustivement contre UCD sur 158 942 code points, 0 écart).
- `No_Short : constant Wide_Wide_Character` (U+0000) : sentinelle « pas de nom court ».
- `subtype Optional_Short_Name` (`No_Short` ou nom valide) et `subtype Short_Name` (nom valide).

### Types des noms courts

- `Aclida.CLI.Arguments` et `Aclida.CLI.Command.Options` : paramètres et champs de nom court en
  `Optional_Short_Name` / `Short_Name` au lieu de `Character_Type` ; alias courts : vecteur privé de code points.
- `Aclida.CLI.Commands.Root_Command` : `Builtin_Help_Short_Name`, `Builtin_Version_Short_Name` et
  `Should_Early_Exit` (paramètres `-h`, `-V`) en `Optional_Short_Name`.
- `Aclida.CLI.Parsing.Parser` : `Option_Def.Short_Name` en `Optional_Short_Name` ; `No_Short_Option` gardée
  (O-U5c-21). `Parsing.Tokens.Make_Short_Option` prend un `Short_Name` (branche U+FFFD supprimée).
- Même changement dans `Context`, les 8 paquets `Types.Constrained.*`, le moteur de complétion, le constructeur
  d'aide et la sérialisation (`Dump_Options.Version_Short_Name`).

### Retraits publics

- `Aclida.CLI.Commands.Root_Command.Create_Help_Flag_Fallback` supprimée (A-U5c-14).
- `Aclida.CLI.Parsing.Lexer.Is_Option_Char` supprimée ; `Is_Whitespace` devient privée (corps du lexer, sur
  `Character`) ; `with String_Types` retiré de la spec du lexer (A-U5c-16).
- `Aclida.CLI.Errors.Get_Suggestions` retirée au profit de `Get_Suggestion (Error, Index)` (A-U5c-9) ;
  `Message_Param_Array` d'i18n retiré ; `Tr_Template_ST` fusionnée dans `Tr_Template`.

### Changements visibles à l'exécution

- `-?` supprimé comme alias d'aide. Quand une déclaration utilisateur prend `-h` (par exemple `-h, --host`), l'aide
  est `--help` seul, comme `-V` quand il est pris. Avant : `-?, --help`.
- Noms courts refusés quand ils ne sont pas lettre ou chiffre : `-@`, `-=`, `-+`, `-#`, `-!`, `-?`.
- `-W` est admis comme nom court ordinaire (le guide note la réservation POSIX de `-W`) ; `-é` est valide ;
  `-o=fichier` est documenté contre getopt (guide `reference/api-command.md`, section des noms courts).
- IR JSON : un nom court non ASCII s'écrit `\uXXXX` (la LLR du dump l'impose), le fichier reste ASCII.
- Complétion : un nom court multi-octets (`-aé`, `-é` déjà utilisé) est traité par code point (défauts trouvés en
  tests, corrigés avant le commit final).
- Observateur d'échec du traducteur : coupé au plus long préfixe UTF-8 complet dans 200 octets (A-U5c-5).
- Token d'un diagnostic de parsing : coupé à 4 096 code points, marqueur compris (A-U5c-11).

### Autres changements publics des sous-lots S1 à S3

- **Parsing** : `Token` et les nœuds d'AST (`Unknown_Parameter`, `Parsed_Option`, `Parsed_Flag`, `Parsed_Argument`)
  gardent leur texte dans un porteur privé ; lecteurs `Get_Value` en UTF-8 ; `Make_Unknown` ajoutée ; `Option_Def` à
  porteur privé et 3 lecteurs. Profils du lexer et du parser en `UTF_8_String`.
- **`Command.Get_Error_Name`** (nouvelle, A-U5b-15) : nom inconnu restitué à l'octet près en UTF-8, vide hors
  `Resolution_Unknown_Cmd` ; `Unknown_Command_Name` à porteur privé.
- **i18n** : `Tr`, `Tr_Template`, `Tr_Plural`, `Tr_Text*`, `App_Text`, `Opaque`, `Localized_Message` et les locales en
  UTF-8 ; `Translation_Request` (`Make_Request`, `Add_Param`, `Set_Param`, lecteurs) et `Translated_Text` privés ;
  nouveaux `Param_Value`, `To_Param`, `Param_Array` ; `Root_Command.Set_Locale`/`Get_Locale` en UTF-8.
- **`Types.Validation_Failure`** : message en `UTF_8_String`, sans précondition nouvelle (A-U5b-45).
- **Errors** : `Substitution` privé (`Make_Sub`, lecteurs `Placeholder`/`Value`) ; `CLI_Error` à contenu privé avec
  4 lecteurs (`Provided_Value`, `Expected`, `Got`, `Custom_Message`) ; type privé de suggestion, capacité 3 ;
  `Format_*` en UTF-8.
- **Diagnostics** : `Highlight` privé (`Get_Text`, `Get_Role`) ; `Parse_Diagnostic_Text`, `Make_Parse_Diagnostic`,
  `Get_Message`, `Get_Token` ; `String_List` en UTF-8 ; rendu sans `To_Wide`, octets inchangés.
- **Arguments** : précondition publique sur `Set_Optional_Value` et sur `Set_Delimiters` ; surcharges publiques
  `Has_Delimiters (Option'Class)` et `Implicit_Count (Option'Class)` (A-U5c-12, A-U5c-13).

**CHANGELOG :** la section `Unreleased` du CHANGELOG décrivait S4, A-U5c-16 et le retrait de `Tr_Template_ST`
(`git diff c60a125f 9321e9af -- CHANGELOG.md`) sans les changements publics de S2 et S3 (parsing, i18n, errors,
diagnostics, arguments). Ces changements sont ajoutés par `0b9d6c67` (+19 lignes, CHANGELOG seul).

## g. LLR dérivées à signer par l'humain

Deux exigences de bas niveau ont été créées sans identifiant historique (`origin: synthesized`). Elles énoncent le
comportement du code existant, sans comportement nouveau.

**`llr_1_cmd.66`, SIGNÉE (A-U5c-18)** (`requirements/llr/llr_1_cmd.yaml`, parent `hlr_1_cli_commands.1`,
vérification `test`, `implemented_by` : `Aclida.CLI.Command.Get_Error_Name`) :

> When Resolve_Command or Resolve_Arguments returns Resolution_Unknown_Cmd, the framework shall return from
> Get_Error_Name the exact well-formed UTF-8 text of the unmatched command word; when the result contains no unknown
> command, it shall return empty UTF-8 text.

Décision (`meta.decision`) : « O-U5c, revue Terra r1 S2a: the unknown command name is read back from the result as
UTF-8 for the diagnostic; the accessor is total and empty outside Resolution_Unknown_Cmd. »

**`llr_9_val.39`, SIGNÉE (A-U5c-18)** (`requirements/llr/llr_9_val.yaml`, parent `hlr_3_cli_validation.4`,
vérification `test`, `implemented_by` : `Aclida.CLI.Validation`, `Aclida.CLI.Validation.Validate_All`) :

> The framework shall, when a validator chain is run on a value with Validate_All, run every validator of the chain in
> chain order and keep their failures in that order up to the capacity of the aggregate result, the failures beyond
> that capacity being dropped and recorded as a cut that Is_Truncated reports (false when nothing was dropped).

Décision (`meta.decision`) : « derived (U5c S5b, backlog U5b): LLR with no legacy UID for the collection cap of
Validate_All (A-U5b-53-15, crate validation_truncation); states the behaviour of the body, no new behaviour;
ADR-0030 collection rule ».

Autres exigences amendées avec `meta.decision` (pas de signature requise, mais à relire) : `llr_8_parse.22` et
`llr_1_cmd.15` (domaine des noms courts, `-?` retiré), `llr_8_parse.55` (coupe du token à 4 096 code points,
A-U5c-11), REQ-IRJSON-018 dans `llr_21_command_ir_json_dump.yaml` (jointure des valeurs implicites, A-U5c-12).
Signature : décision humaine A-U5c-18. La signature formelle passe par `gmake signoff`, réservé à l'humain ; aucun agent
n'a écrit `requirements/signoffs.yaml`.

## h. Décision humaine : baseline de preuve de libs/cli

**Décision (A-U5c-19) : oui.** La baseline `tools/proof_baseline/cli.txt` passe de 111 à 66 findings, dans le commit
dédié `e10ee543` `chore(proof): record the cli findings the U5c lot removed`, après le dernier gate de code (ratchet :
améliorations seulement).

- Commande : `gmake prove-baseline-update CRATE=cli`, depuis la capture du run VPS `6ba6f5b5` (d2461449). La capture
  locale du worktree date du 21 décembre et n'a pas été utilisée.
- Résultat : `tools/proof_baseline/cli.txt` passe de 113 à 68 lignes (2 en-têtes `#mode=full`, `#args=-k` et 66
  findings). 45 suppressions, 0 ajout.
- Correspondance des 45 lignes : 19 sont exactes, 26 se font par préfixe. Le log de `prove-diff` tronque le suffixe
  « [provers reached step limit before completing the proof] ».
- Gate sur e10ee543 (§ b (d)) : `prove` RC 0 (2576 s) ; `prove-diff-cli` RC 0 (66 findings, 66 dans la baseline,
  0 nouveau). `pre-review` RC 2 au premier run, seule cause MASKING FAIL « 1 baseline file(s) changed:
  tools/proof_baseline/cli.txt ». Relancé avec `PRE_REVIEW_ALLOW=MASKING` : RC 0, seule ligne levée celle du fichier
  de baseline. Le waiver est limité à ce commit de baseline (précédent A-U5b-52).

Source : log `prove-diff-cli` du closing `6ba6f5b5` sur d2461449 ; sources `libs/*/src` identiques à 0b9d6c67
(`git diff --stat d2461449 0b9d6c67 -- 'libs/*/src'` vide, § b (c)). Les 45 lignes retirées par e10ee543, verbatim :

```text
  - cli|aclida-cli-parsing-lexer.adb|check|medium|implicit aspect Always_Terminates on "Decimal_Image" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Input_Len + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: use pragma Overflow_Mode or switch -gnato13 or unit SPARK.Big_Integers]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Input_Len + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: use pragma Overflow_Mode or switch -gnato13 or unit SPARK.Big_Integers]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|overflow check might fail, cannot prove upper bound for Pos + 1 [reason for check: result of addition must fit in a 32-bits machine integer]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: loop invariant at line N should mention Result]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail [possible fix: subprogram at line N should mention Tokens in a precondition]
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail, cannot prove High <= Length (Source)
  - cli|aclida-cli-parsing-lexer.adb|check|medium|precondition might fail, cannot prove Starts_With (Arg, To_String_Type (")) [possible fix: subprogram at aclida-cli-parsing-lexer.ads:N should mention Arg in a precondition]
  - cli|aclida-cli-parsing-lexer.ads|check|medium|overflow check might fail, cannot prove upper bound for Tok.Length (Result_Tokens)'Old + 2 [reason for check: result of addition must fit in a 32-bits machine integer] [possible fix: use pragma Overflow_Mode or switch -gnato13 or unit SPARK.Big_Integers]
  - cli|aclida-cli-parsing-lexer.ads|check|medium|postcondition might fail
  - cli|aclida-cli-parsing-lexer.ads|check|medium|postcondition might fail [possible fix: call at aclida-cli-parsing-lexer.adb:N should mention Tokens (for argument Result_Tokens) in a postcondition]
  - cli|aclida-cli-parsing-lexer.ads|check|medium|postcondition might fail, cannot prove Tok.Length (Result_Tokens) >= Tok.Length (Result_Tokens'Old)
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|high|"Result.Error.Kind" is not initialized
  - cli|aclida-cli-parsing-parser.adb|check|medium|implicit aspect Always_Terminates on "Decimal_Image" could be incorrect, loop might be nonterminating [possible fix: add loop variant in the loop body]
  - cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  - cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  - cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  - cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail
  - cli|aclida-cli-parsing-parser.adb|check|medium|precondition might fail [possible fix: subprogram at aclida-cli-parsing-parser.ads:N should mention Opt in a precondition]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Is_Long" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Is_Long" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Loc.Arg" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Loc.Arg" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Loc.First" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Loc.First" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Loc.Last" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Loc.Last" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Message" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Message" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Position" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Position" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|low|"Error.Token" might not be set in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Token" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
  - cli|aclida-cli-parsing-parser.ads|check|medium|"Error.Kind" might not be initialized in "Process_Token" [reason for check: OUT parameter should be fully initialized on return] [possible fix: initialize "Error.Kind" on all paths, make "Error" an IN OUT parameter or annotate it with aspect Relaxed_Initialization]
```

- Aucune exemption (ni `Xcov`, ni `pragma Assume`, ni `Annotate`) n'a été ajoutée par le lot. Le `pre-review` du
  closing passe sans waiver. Le commit de baseline, lui, a demandé le waiver `MASKING` limité à `cli.txt` (A-U5b-52 b,
  A-U5c-19) : le refus MASKING du premier run était attendu, il porte sur ce seul fichier.

**Sans cette décision :** le lot aurait été mergé avec la baseline à 111 ; `prove-diff-cli` reste à RC 0
(66 < 111), mais le ratchet ne protégeait plus les 45 corrections.

## i. Déviations

- **`check-coverage` n'a pas tourné entre S4 et S6**, alors que le plan (P4, ligne S6) l'exigeait avant la clôture.
  La régression de couverture (boundary_cuts.ads 0 → 1, command.ads 3 → 4, diagnostic_token_cuts.adb 0 → 1,
  errors.adb 29 → 31, parsing-parser.adb 85 → 86) n'est apparue qu'au closing diagnostic sur aad8904e : même leçon
  qu'en U5b. Corrigée par 41ab2091, 376b45dc et 17e30982 (deux violations étaient atteignables : O-U5c-23, O-U5c-24).
- **Gates locaux tués par manque de mémoire.** Le test complet local a échoué avec `gnat1` « Killed signal » sur
  `root_command.adb` (machine à 16 Go, 2 Go libres). Une autre session avait laissé 7,5 Go de fichiers temporaires dans
  `/dev/shm` (`p0-5c-*`) : trois essais OOM pendant A-U5c-16 ; le parent a libéré l'espace.
- **Jobs morts.** Un job `ctx_shell` auto-détaché a été tué en silence (log figé après « Build finished », aucun
  RC). `setsid` n'est pas autorisé. **Méthode retenue :** `gmake test` complet par `ctx_shell` avec `timeout_ms` de
  3 600 000, `flock /tmp/aclida-heavy.lock` et `-j2` (`ACLIDA_CI_BUILD_SWITCHES='-s -m -m2 -j2'`), durée d'environ
  22 minutes ; log et `rc.txt` datés, vérifiés par l'orchestrateur.
- **Disque du VPS plein** (run `83130439…` mort, `DEVICE_ERROR` pendant `prove`) : libéré par le parent, relancé.
- **Disque du VPS à 85-86 %** vers 05:15-05:21 CET pendant `ci-local-fast` (run 695849890b…), retombé à 75 % ensuite,
  sans action. Le run n'a pas échoué pour cette raison.
- **`ci-local-fast` perdu au premier run** (run 0d8b5953 sur 9321e9af) : « Terminated » après 2 timeouts SSH du polling,
  sans `.rc`. Relancé sur 0b9d6c67 (run 695849890b…, RC 0). Le § b indique le SHA de chaque ligne.
- `prove-unit` local est inutilisable sans cache chaud (preuve à froid de toute la crate, plus de 1 h 30) : consigne
  retirée, le diagnostic de preuve passe par `prove` et `prove-diff-cli` au VPS.
- Un résumé de gate local, `/tmp/u5c-gate/rc.txt`, annonçait « 4189 tests » sans log de test : rejoué par un runner
  neuf (parent, 2026-12-25).
- Refus de revue par sous-lot : voir § a.
- Deux hashes cités dans le journal sont antérieurs à des autosquash (par exemple 34d75532 devenu 0557687a) : se
  fier à la liste du § « Résumé ».

## j. Backlog, par destinataire

### Lot dédié « preuve de provenance lexer → liaison » (A-U5c-15)

Prouver que la valeur liée à une option (tranche typée `Value_Slices` de l'argv) est égale à la valeur de l'AST, puis
retirer la précondition testée et le pont (`Lexed_Text`, `Native_Value` dans `root_command.adb`). Avis Astra
**cb6a3e26** : le lexer produit texte et provenance ensemble (`Scalar_Slice` à l'émission) ; le parser, l'AST et les
champs délimités conservent la provenance (`Tokens_Equal` ignore `Loc`) ; les appelants basculent ensuite ; le chemin
des octets natifs (`Native_Value`, raccourcis synthétiques, U+FFFD) est une obligation distincte, en commit séparé ;
piège `--clé=` (diagnostic sur `=`, contenu vide après). Hors SPARK aujourd'hui : `Assign_Locations`,
`Tokenize_Args_Leveled`, `Visible_Defs`, et `root_command.adb`. Estimation Astra : 1 à 2 semaines. Les 5 tests
`Test_Text_Bridge_*` tiennent la précondition en attendant.

### U5d / U5e

- 4 copies de la conversion code point → texte (`Short_Text`, `Is_Prefix`, deux conversions en ligne) : à factoriser
  (U5d).
- `Message_Text (…, MAX_INPUT_LENGTH)` dans la complétion : un mot au-delà de la borne est tronqué (U5d, à classer).
- 5 `Message_Text_Of` dont la source reste en `String_Type` : `Ann.Text` ×2, `Raw_Label`, `Ex.Description`,
  `Root.Get_Epilogue` (U5d, U5e).
- `Root_Command.Set_Epilogue` et `Set_Metadata`, `Environment` : déjà au backlog d'U5e (rapport d'U5b).

### Outillage

- Aucune étape « gmake test » complète dans `tools/gate_steps.txt` : `test-cli` ne lance que `libs/cli/tests`, et
  `build-all-crates` compile sans tester. Les crates de test séparées (`env_read_failure`, `validation_truncation`) et
  les 8 suites ne sont lancées que par `gmake test`. À ajouter au closing, avec `check-client` et les 3 sondes.
- Variante morte `R_Tr_Template_ST` dans `tools/i18n_extract` (`i18n_extract.ads:15,23`, `-walk.ads:14,24`,
  `-walk.adb:185,186,230,241,411`) : `tools/` était interdit au lot.
- `local-gate` exige un arbre suivi propre : `.serena/project.yml`, modifié par Serena, doit être mis de côté.
- `gmake format` reformatait des fichiers hors périmètre (corrigé par d9915bfd) : à revérifier à chaque lot.

### Track 3 (preuve)

- `Process_Token` (`parser.ads`) : une précondition qui relie `Context.Current_Index` à `Tokens`, plus une
  postcondition de `First_Index` (`tokens.ads`), supprimeraient 11 alarmes de la baseline « cannot prove
  Index >= Tok.First_Index (Tokens) ». Baseline à régénérer.
- `Get_Default_Value` (O-U5c-3) et `Simple_Lower` (O-U5c-4) : renvoyés au lot qui touchera leur premier
  consommateur (KI-051 K4 pour le premier ; un lot libs/common pour le second, avec une forme conditionnelle).

### Préexistant, hors du lot

- `Format_With_Template` ne termine pas si une valeur de substitution réintroduit sa clé : aucune précondition
  publique, à décider.
- `Redact` et `Simple_To_Lower` d'i18n travaillent sur des octets UTF-8 (relevé en S3a, non touché).
- `docs/improvement-backlog.md` cite encore `Tr_Template_ST` (historique, laissé).
- Le test voisin de `Get_Error_Name` cite `llr_1_cmd.2` (alias) : trace erronée préexistante.

### Traçabilité

- `validation.ads:99` et `validation.ads:212` citent `llr_9_val.7` (motifs) au lieu de `llr_9_val.39`
  (troncature de `Validate_All`) ; hors périmètre d'U5c.
- Un test de docgen (échappement `é` → `-é`) est tracé `--@covers none` : `llr_23_markdown_docs.33` et `.15`
  ne sont vérifiées que par revue. Deux autres tests de couverture portent `none` avec raison (accesseurs d'erreur,
  `Same_Option`), plus 3 tests de `Is_Boundary` (la LLR qui les couvre, `llr_8_parse.68`, n'est vérifiée que par la
  preuve et `trace-check` refuse de la citer).

## k. § e — suites

- **S5a reporté** (A-U5c-15, décision humaine) : la preuve du lien entre la tranche `Value_Slices` et la valeur de
  l'AST n'est pas faite en U5c. Mention exigée : elle est reportée à un lot dédié, après les merges d'U5c et d'U5d, sur
  la grammaire finale ; A-U5b-6.1 (« la preuve complète est faite en U5c ») est amendée en « lot dédié ». U5c merge avec
  la précondition testée actuelle (5 tests `Test_Text_Bridge_*`, `argv_ingress_tests.adb`). Voir § j pour le plan.
- **S5c sans objet** (O-U5c-22) et **S5d sans objet** (O-U5c-3, O-U5c-4) : aucun travail.
- Prochain lot : **U5d** (help, completion, serialization, shortcuts), qui attend le merge d'U5c ; ordre de merge
  fixé : FORMAT (mergé), U5c, U5d.
- Décisions humaines prises avant le merge : A-U5c-17 à A-U5c-20 (§ d) : merge, signature des 2 LLR (§ g), baseline
  cli (§ h), 4 NEEDS-EVIDENCE de MASKING (§ b). Le CHANGELOG reçoit les changements publics de S2 et S3 en `0b9d6c67`
  (§ f).
