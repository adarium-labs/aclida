# utf8-u5f — rapport de lot

Lot U5f (ADR-0045 ; décision humaine A-U5e-1 = A) : retirer anystrings des suites de test pour qu'U7 retire
anystrings des manifestes. Branche `feat/utf8-u5f-tests`, rebasée sur main `9c3d355b` (merge d'U6 ; 71 commits rejoués sans conflit, patches
identiques ; sauvegarde locale `backup/u5f-pre-rebase`, à supprimer après merge).
Rien poussé vers origin (seulement vers les bares des hôtes par `gmake remote-gate`).

## 1. Résultat
- `libs/*/tests` : 0 référence de code anystrings (`String_Types*`, `String_Type`, `anystring`), et 0
  `Ada.Strings.Unbounded` hors `libs/docgen/tests` (périmètre U6). Contrôle scripté :
  `workflow/utf8-u5f/check_no_anystrings.sh` (RC 0, « 0 finding(s) » ; `--self-test` 29 cas, RC 0).
- Suite : 4 360 tests (4 355 + 5 du helper `To_Latin_1`), 0 échec (`gmake test` local, puis `test-cli` et `test`
  de `closing` sur la tour).
- Aucun fichier de `libs/*/src`, `libs/cli/examples`, `libs/docgen`, `docs/`, `tools/`, `Makefile`, manifeste ou lib
  sœur modifié. Aucun SPARK_Mode retiré. Manifestes : anystrings toujours déclaré (U7).

## 2. Sous-lots (commits sous libs/ et workflow/)
| Sous-lot | Commits | Revue | Refus |
|---|---|---|---|
| U5f-1 helpers + seam + script | 2cad8dd1 … 57d3c947, e7a66ed5, 2aabca09, fa7ec9df, e725aebc | Terra r1-r3 + Astra | 2 (escalade Sonnet) |
| U5f-2 parsing | 03c53d52, 6a47086a, 2f56eabc, a103a6cd | Terra + Astra 32/32 | 0 |
| U5f-3 options/valeurs | 34b54eaf | Terra (incomplète) + Astra 123/123 | 0 |
| U5f-4 types contraints/conversion | 97aaf807, 7cb0da36 | Astra 92/92 | 0 |
| U5f-5 i18n + environnement | a83d257c, 649e72e8, 42bc0e89, 8383f414 | Astra 169/169, Terra r2 | 1 |
| U5f-6 commandes/hooks/exécution | 45e9a9e2 … 7341f6b3, 12dc8d37 … e096b5c6, 6e1004ad, edaac2bc | Astra A/B, r2, r3 | 2 (escalade Sonnet) |
| U5f-7 complétion/suggestions | 7d2550c7, 14945214, 9270aa17 | Astra 64/64, Terra r2 | 1 |
| U5f-8a help/diagnostics/erreurs | 122e0256, 4a3684e7, 4b251fcf, 51958426 | Astra 91/91 | 0 |
| U5f-8b Unbounded autres crates | a764ffae … a2537e15, 894664d2, 9fbb59a2, 002b4590, b20215ce | Terra r1, r2 | 1 |
| U5f-9 docs | 54c1c14c (migration-plan U5f/U7) | — | — |

## 3. Gate de clôture @ 1f4694793618b9beab919b2f2a81eb17e2cc13ee (tête rebasée)
- Tour `pc-amd@pc-amd-wsl`, preset `closing` complet, run `48f0f5ec195944ca860253fd4f89b50c` : state=ok, gate_rc=0 ;
  26/26 étapes RC 0 (build-dev, build-style-dev/release, build-release, build-all-crates, test-cli, test,
  check-client, probe-help-surface, probe-framework-only, probe-execution-context, e2e, prove (à froid),
  prove-diff ×7 crates, flow, coverage, reqs, pot, dco, pre-review sans waiver). `.rc` et `head=` des `.meta`
  vérifiés par l'orchestrateur.
- VPS `heziode@paseo-agents`, `ci-local-fast`, run `9bd94094bc0b43d0834191ffc96c7f8b` : state=ok, gate_rc=0.
- Script U5f : `--self-test` 29 cas RC 0 ; arbre « 0 finding(s) » RC 0.
- Run antérieur (avant rebase, @ d40bfef9, e152dd48… / 03799522…) : 25/26, `coverage` RC 2 (ratchet
  aclida_docgen-errors.adb 20 → 21, régression de main corrigée par U6) — remplacé par le run ci-dessus.

## 4. Décisions prises sans l'humain (consensus orchestrateur + Codex aveugle, ou planification)
- O-U5f-P1 (planification) : cascade des helpers → adaptateurs anystrings temporaires aux points d'appel, retirés
  par famille.
- O-U5f-1 : texte variable en test → `Ada.Containers.Indefinite_Holders` (cellule) / `Indefinite_Vectors` (liste) /
  constante locale (instantané) ; octets bruts en `String` ; jamais de conteneur borné nouveau.
  (`Aclida.Containers.String_Vectors` est BORNÉ : non retenu.)
- O-U5f-2 : longueur en points de code d'un test → `Wide_Wide_Strings.Decode (X)'Length` (pas de compteur public
  dans libs/common). **Écart à la règle 1 (pas d'avis Codex préalable), accepté par le parent.**
- O-U5f-3 : `Termicap.Terminal_Identity` (champs Unbounded vides) → agrégat nommé avec `<>`.
- Règles de migration fixées par l'orchestrateur : un helper identité n'est retiré que si toutes ses entrées sont
  ASCII ; oracles indépendants de la production ; aucune normalisation ajoutée avant une comparaison octet par octet.
- Helper partagé `Aclida_UTF8_Test_Text.To_Latin_1` : projection Latin-1 historique d'anystrings (pin c5ca8f6),
  parcours direct (indépendant du décodeur de production), BOM → `?`, sous-parties maximales → `?` ; testé
  (`aclida_utf8_test_text_tests`, 5 routines, `--@covers none`).
- Adaptateur d'environnement de test (`Env_Value`, aclida_i18n_tests) sur `Ada.Environment_Variables`, contrat de
  l'ancien (`""` sur absence ou exception). Limite connue : au-delà de `Natural'Last / 3` octets il rend `""`
  (précondition de `To_Well_Formed`), l'ancien restituait les octets.
- Question de codeur U5f-7 : octets bruts en `Indefinite_Holders (String)`.
- Question de codeur U5f-8b : fixtures XTVERSION contrôlées par `Status = Success` seulement (comparaison des
  valeurs impossible sans Unbounded ; les assertions de comportement en vérifient l'effet).

## 5. Questions au parent (toutes répondues)
- A-U5f-3 : (a) accepté — fixtures XTVERSION par `Parse_XTVERSION_Response` + `Status = Success`, aucune
  dérogation ; exclusion Unbounded sous libs/docgen/tests acceptée (backlog, lot docgen dédié).
- A-U5f-4 : ratchet aclida_docgen-errors.adb (régression de main, commits U5e b77c6e5d / 76f29159) résolu par le
  test docgen d'U6 ; aucune baseline ; coverage RC 0 au run 48f0f5ec….

## 6. Faits utiles aux lots suivants
- Source pinnée d'anystrings (tools/ci/siblings.txt, c5ca8f6) : `/home/heziode/.paseo/worktrees/2sulhz1d/anystring`.
  `~/workspaces/anystring-ki046` (7413335) est un ancêtre à l'algorithme de remplacement différent.
- Sur le backend standard, `String_Types.String_Type` = sous-type d'Unbounded_String et `Length` compte des octets.
- Builds locaux : `ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2"` (le Makefile fixe gprbuild `-j0` ; OOM sinon).
- Revues : Terra 6.1 tronque les gros diffs → Astra par fichier pour les sous-lots, Terra pour < ~300 lignes.

## 7. Backlog par destinataire
- Lot docgen dédié (prévu au rapport U6 pour libs/docgen/src) : `Ada.Strings.Unbounded` dans 13 fichiers de
  `libs/docgen/tests` (exclus du contrôle U5f, accord parent A-U5f-3).
- U7 : retirer anystrings des manifestes (les tests n'en dépendent plus) ; promouvoir éventuellement
  `check_no_anystrings.sh` en gate permanent sous tools/ (avec l'exclusion docgen levée après U6).
- KI-051 K6 : supprimer l'identité `Aclida_UTF8_Test_Text.To_String_Type` et ses enveloppes.
- Tests : `aclida_conversion_golden_tests.adb` `Test_Unicode_Delimiters` (~l. 416) — `Largest_Code` = 255, les cas
  U+2192 / U+1F600 sont sautés (comme sur main) ; les exercer par l'API de délimiteurs UTF-8 ajouterait des
  assertions (hors « comportement inchangé »).
- termicap (lib sœur, humain) : constructeurs sans Unbounded pour `Terminal_Identity` / `XTVERSION_Result`.
