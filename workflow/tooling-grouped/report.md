# tooling-grouped — rapport de lot (lot outillage groupé)
Base : main 21c368d2 (= origin/main). Branche : chore/tooling-grouped. Tête : voir le message « prêt à merger ».
28 commits de code/outils (b9175c31 … c67b13fe) + commits workflow/. Statut : A-TG-9 = A (dérogation pre-review
MASKING, justifiée A-TG-8), A-TG-12 = A ; merge + push approuvés par l'humain, faits par le parent après pre-review RC 0.

## Contenu livré
- TG1 ratchet KI-052 : tools/spark_mode.awk (partagé avec pre_review.sh), tools/check_spark_mode_ratchet.sh,
  liste tools/spark_mode_baseline.txt (79 chemins, A-TG-5), `gmake check-spark-mode`, pre-review, CI text-io-gates
  (b9175c31, 27721bba, ffd1ece8).
- TG2 test-cli = 3 suites CLI (libs/cli/tests, env_read_failure, validation_truncation) ; switches partagés
  (GPR abstrait) ; tools/check_truncation_config.sh indépendant de l'hôte (e66c6dfe, 78315b60, fcaf47e7, 48651d5b).
- TG3 étapes de gate test, check-client, probe-help-surface, probe-framework-only, probe-execution-context dans
  closing ; preset fast = ci-local-fast coverage (A-TG-1) (57802a7e).
- TG4 CI plan : un push est décidé par son dernier commit ; mode docs-only ; autres événements = main, prouvé par
  table événement → jobs (c8e0b282, b4cf0b71, 305594e7, 11da0298).
- TG5 directive de complétion Bash/Zsh/Fish/PowerShell sans espace ni branche morte ; LLR llr_20_shell.62
  (1d94edd9, c09ce7f9, 17725b3b).
- TG6 retrait R_Tr_Template_ST (34b2bd01, 21962cb1) ; tests de la capture normalisée (ee03f835, 6b2956c5) ;
  contrôle flow sur baseline normalisée (613b450b) ; baseline cli normalisée (b34c69d9, A-TG-7/8, 66 = 66).
- TG7 retrait de la sonde de conversion (ccbc0e0c, A-TG-2) ; local-gate tolère .serena/project.yml (acfce8c2, A-TG-4).
- Clôture : staging act avec origin/main (2fde8efd, A-TG-10) ; autotests dans pre-review (0e057d68, 2b46b363,
  e4ae72de, c67b13fe, O-TG-11).

## Décisions prises sans l'humain (consensus orchestrateur + Codex aveugle, sauf mention)
- O-TG-1 ratchet KI-052 (conception) ; O-TG-2 CI plan dernier commit ; O-TG-3 crates de test (cible paramétrée, GPR
  abstrait) ; O-TG-4 étapes de gate ; O-TG-5 Natural'Image comme Bash ; O-TG-6 retrait R_Tr_Template_ST ;
  O-TG-7 U5b-13 et « exemples alire/config » clos sans code ; O-TG-8 ordre des sous-lots (planification).
- O-TG-9 (consensus orchestrateur + Terra, règle 28) : forme sans branche morte ; LLR llr_20_shell.62 ajoutée sous
  hlr_7_cli_shell.5 (même parent que llr_20_shell.37).
- O-TG-10 = A-TG-10 (délégation de nuit : consensus + accord parent) : import de origin/main avec historique dans le
  staging act ; échec d'import = erreur explicite.
- O-TG-11 (orchestrateur, SANS avis Codex préalable — écart à la règle 1 reconnu) : suppression de l'interrupteur
  PRE_REVIEW_SELFTESTS, autotests en séquence avant pre_review.sh, stubs dans la fixture. Avis Terra a posteriori :
  converge sur l'essentiel, diverge sur ordre et fixture → Q-TG-12.
- Décisions humaines du lot : A-TG-1..8 (questions.md) ; A-TG-6 backlog mode=none.
- Remontées/défauts trouvés en clôture : check_truncation_config dépendant de l'hôte (VPS ubuntu) ; ratchet et
  test-ci-plan sans origin/main sous act ; test_pre_review.sh fixture cassée depuis b4cf0b71 (corrigé c67b13fe).

## Compteurs de refus (DO NOT SHIP P0/P1)
TG1 0 · TG2 1 (gate hôte) · TG3 0 · TG4 1 · TG5 2 (escalade Sonnet) · TG6b 1 · TG6c 1 · TG7 0 ·
staging act 0 · autotests pre-review 3 (Haiku 2, Sonnet 1 ; cadre de revue posé au round 4).

## Gates
- Closing b05a7d193d8f49ba96b529372147d110 sur bbd8c9a1 : 24/26 RC 0 ; test-cli 2 (check-truncation-config hôte →
  48651d5b) ; pre-review 2 (MASKING cli.txt seul → Q-TG-9). prove-diff ×7 no new ; coverage 91.08 % ≥ 87.34 %.
- TG5 2a6c7da8… sur 1ff5d9c7 : prove 0, prove-diff-cli 0, coverage 0.
- Re-run c5362117 sur 2eee0d8a : test-cli 0, dco 0. ci-local-fast 2e88ba09 sur 0e057d68 : 0.
- Final 38841d87279e4d5e9856036a19c6a741 sur 20d00c6a : dco 0, ci-local-fast 0 (origin/main importé, workflow-push PASS).
- pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING sur la tête (A-TG-9) : voir notes.md (run final).

## Backlog par destinataire

### Outillage
- Mini-lot CI `mode=none` (A-TG-6, humain 2026-12-27) : sur main, tools/ci/ci_plan.sh garde FAST_JOBS (push sur une
  branche avec PR ouverte) ou FULL_JOBS (schedule dont le SHA a déjà un run vert) quand MODE=none ; la liste devrait
  être vide (tous les jobs dépendent de `needs.plan.outputs.jobs`, confirmé par la revue Terra r1 de TG4). Mini-lot
  dédié après TG, avec table événement → jobs avant/après ; réduit le coût CI de ces deux cas.
- tools/i18n_extract : warnings de compilation préexistants (i18n_extract-pot.adb:126 -gnatwk ; i18n_extract-walk.adb:15
  ×2 -gnatwr, `Analysis` déjà visible), vus par TG6a, non corrigés (hors objectif).

### Lot propriétaire de libs/cli/src (U5e ou suivant)
- libs/cli/src/aclida-cli-conversion_boundary.adb:9 et .ads:17 : commentaires citant le scénario ACLIDA_CONVERSION_PROBE,
  retiré par TG7 (ccbc0e0c) ; à corriger par le lot qui possède ces fichiers.
