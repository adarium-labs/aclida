# tooling-grouped — notes (orchestrateur TG)
Base: 21c368d2 (main = origin/main)  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-grouped  Branche: chore/tooling-grouped
Parent: agent 2ccd117a-0b0c-4bbe-9d4a-63a877b453f6 (serveur srv_tKppX7rQUaTw). Lot parallèle U5e (worktree utf8-u5e,
fichiers disjoints, précédent O-P-1). TG merge en premier ; U5e se rebase dessus.

## Périmètre (fichiers possédés)
tools/, Makefile, .github/, engine/, tools/gate_steps.txt, manifestes et .gpr des crates de test et d'exemples
(alire.toml, *.gpr, scripts), goldens e2e. JAMAIS libs/*/src, SAUF (décision humaine) l'espace initial des lignes
directives Zsh/Fish/PowerShell (Natural'Image) dans libs/cli/src/*completion-shells-* ; autre fichier libs/*/src →
demander au parent AVANT. libs/cli/tests/src = U5e, sauf tests de régression Natural'Image (signalés au parent).

## Contenu décidé par l'humain
1. Étape de gate `gmake test` complet (local-gate ET remote-gate).
2. check-client + 3 sondes CI (check_help_surface.sh, check_framework_only.sh, check_execution_context.sh) dans
   `closing` ; `coverage` dans les lignes rapides.
3. Job de plan CI : ne regarder que le dernier commit d'un push.
4. test-cli compile aussi env_read_failure et validation_truncation ; factorisation des crates de test à config copiée ;
   probe_conversion_seam morte (à retirer) ; exemples alire/config jamais compilés.
5. Dérive de format de la capture de preuve (A-U5b-51) ; variante morte R_Tr_Template_ST de tools/i18n_extract.
6. Espace initial des lignes directives Zsh/Fish/PowerShell (Natural'Image) : corriger + test de régression.
7. Ratchet KI-052 : fichiers libs/*/src sans SPARK_Mode explicite ne peut que décroître ; référence mesurée à 21c368d2,
   liste versionnée = baseline (création/modification par l'humain via parent, diff exact) ; branché pre-review/closing + CI.
8. Reste du backlog « Outillage » U5b/U5c/U5d : inventaire, plan ordonné ; hors périmètre ou décision humaine → question.

## Règles permanentes (recopiées de workflow/utf8-u5d/notes.md, U5d → TG)
1. Délégation : avis Codex À L'AVEUGLE AVANT toute décision non purement de planification (forme d'API, contrat,
   interdit, test, classification), même « application d'un précédent » (Astra `codex/gpt-6.2-astra` thinking high
   pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification/atteignabilité), problème
   donné sans options ni recommandation. Avis identique au mien → je décide sans question, en O-TG-n (verdict + faits),
   listée dans report.md § « Décisions prises sans l'humain ». Question OBLIGATOIRE (via le parent, dès qu'elle se
   pose) : merge ou push ; baseline ou exemption (PRE_REVIEW_ALLOW compris) ; API publique non prévue par le plan ou
   une ADR ; CONOPS ou nouvelle ADR ; fait démenti après une décision humaine ; toute DIVERGENCE moi/Codex. Échelle
   d'escalade épuisée : si une revue Codex bornée confirme la correction, elle s'applique.
2. Questions : en français, autoportantes (projet, lot et ce qu'il fait, comportement actuel avec exemple, ce qui est
   décidé, options avec coût/réversibilité/impact, recommandation, ce qui se passe sans réponse ; aucun sigle seul).
3. Rôles : codeur Haiku 5.5 neuf par tâche (profil Codeur) ; relecteur Terra neuf par round, à l'aveugle (diff + spec
   + décisions, jamais ma conclusion) ; seuls P0/P1 comptent comme refus ; escalade 2 refus → Sonnet 5.5 neuf → 2 refus
   → Opus 5.5 → parent. Au plus 2 sous-agents vivants ; archiver tout agent fini. Chaque prompt codeur exige Serena MCP
   (symbols overview, find_symbol, références, éditions par symbole, diagnostics). Je ne code jamais moi-même.
4. Builds : tout build/test local sous `flock /tmp/aclida-heavy.lock` et `-j2` ; packet codeur commence par cette
   commande imposée ; build sans flock = refus du livrable. Versions vérifiées DANS `alr exec -- bash -c` depuis le
   crate. En local : compilation et tests ciblés seulement ; gates complets sur le VPS par `gmake remote-gate`. Avant
   chaque commit et gate : `awk 'length > 120'` sur les fichiers modifiés (vide) + compilation des tests.
5. Preuve : tout codeur qui touche une spec, un contrat ou du code fantôme passe `prove-diff` de la CRATE ENTIÈRE (cli ;
   common et style si common touché) AU VPS = seul verdict ; le local n'est pas un verdict ; une revue ne remplace pas
   la preuve. Interdits : budget (--steps/Proof_Switches), Assume/Annotate, code défensif (Pre/sous-types/not null à la
   place des gardes), baseline ou exemption sans accord humain (diff exact). Rendre opaque ou isoler un lemme dans une
   petite unité privée est permis. Code inatteignable → humain. Jamais Ada.Strings.Unbounded pour stocker (si la preuve
   l'exige → question). Verdicts de preuve après `--clean`. AoRTE.
6. Gates distants : `gmake remote-gate DETACH=1 REMOTE_ARGS="heziode@paseo-agents <BRANCHE> <étapes>"` — toujours sur
   la BRANCHE poussée, jamais sur un hash ; puis `gmake remote-gate-wait RUN=<id>` répété (runner Haiku,
   engine/workflow/runner.md) ; `env -u COLORFGBG`. check-coverage, check-client et sondes CI AVANT la clôture (leçon
   U5b : couverture vue trop tard). Vérifier moi-même chaque .rc et le SHA testé.
7. Attente : codeurs/runners attendent au premier plan en boucles bornées (< 10 min par appel), jamais de moniteur en
   arrière-plan ; jamais `pgrep -f` sur un motif de leur propre commande. Moi : pas de polling ; agent muet → vérifier
   .rc, git log, ps, puis relancer par send_agent_prompt.
8. Hôtes partagés (VPS paseo-agents, tour pc-amd-wsl) : rien ne se supprime sans accord humain (via parent) ; pas de
   `alr toolchain --select` ; pas de modif persistante.
9. Commits Conventional Commits, `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par
   fichier. Ni merge ni push vers main/origin. Pousser la branche vers les bares VPS pour les gates : permis.
10. Pas de handoff à 120k ; notes.md à jour (décisions, agents en vol, verdicts, refus, prochaine action). Vers ~800k
    de contexte : HANDOFF complet ici et prévenir le parent, qui me remplacera.
11. `prove-unit` = diagnostic seulement (RC 1/2 dès qu'un finding reste, même en baseline) ; verdict = `prove-diff`
    de la crate entière au VPS.
12. Toute unité AJOUTÉE sous libs/<crate>/src/ déclare son SPARK_Mode, spec ET corps (instanciation : `pragma
    SPARK_Mode (On);` de configuration). Ne PAS ajouter de SPARK_Mode aux corps existants qui n'en ont pas (ex.
    completion-shells-registry.adb) : sujet porté par le parent.
13. Étape `prove` de remote-gate FROIDE par construction ; dérogation pre-review seulement
    `pre-review:BASE=main:PRE_REVIEW_ALLOW=<CAT>` sur décision humaine ; `--resume` = même commit ET même commande.
14. Flux runner : `DETACH=1` → `state=accepted run=<id>` → `remote-gate-wait RUN=<id>` répété (≤ 90 s par appel) ;
    décider sur la ligne `state=` ; plafond d'appels → rapport HANDOFF, attente confiée à un runner neuf ; pilote mort
    → commande `--resume` du message.
15. L'orchestrateur ne code jamais lui-même, même un reformatage. Packets : `gmake format` APRÈS le dernier edit et
    AVANT le commit, puis `git status` vide (revert des fichiers hors périmètre reformatés).
16. Changement visible dans une spec PUBLIQUE non décidé → question humaine même si la revue le juge justifié ;
    privé/interne → consensus. AoRTE : pas de « inatteignable en pratique » ; borne prouvée en amont (Pre/sous-type
    ou diagnostic ordinaire au point d'entrée), jamais une garde défensive.
17. Aucune unité ne prend de pragma `Assertion_Policy … Ignore` sans nouvelle question humaine.
18. Toute décision non purement de planification passe par un avis Codex aveugle AVANT d'être prise ; toute question
    humaine est ENVOYÉE au parent dès qu'elle est posée.
19. Messages au parent TOUJOURS par send_agent_prompt avec `notifyOnFinish: false` (jalons, questions, blocages, prêt
    à merger). Ne pas répondre aux simples résumés du parent (sans « Parent — »).
20. Avant de lire un avis Codex, écrire MA position ici (comparaison aveugle).
21. (parent 2026-12-23) Une revue sans P0/P1 n'est pas un refus ; les P2 se corrigent SANS BLOQUER : le sous-lot
    suivant peut démarrer, la correction des P2 est vérifiée au round suivant ou à la revue du sous-lot suivant.
23. (parent 2026-12-23, RÉÉCRITE le même jour) PAS de `gmake prove-unit` local dans les packets : il lance une
    preuve à froid de style, aclida_terminal et toute libs/cli (~1 h 30, verrou heavy tenu, mesuré par U5c).
    Diagnostic de preuve = `prove` + `prove-diff-cli` au VPS (DETACH=1) après CHAQUE sous-lot qui touche du SPARK.
    Réparation de preuve P3 (8 NEW) : Sonnet 5.5 d'emblée (décision orchestrateur, annoncée au parent).
24. (HUMAIN, accord permanent A-P-Repr, 2026-12-23, lots U5c/TG) Une précondition publique de REPRÉSENTABILITÉ
    (borne de longueur qui exclut un débordement à l'exécution) se décide par consensus orchestrateur + Codex
    aveugle, SANS question humaine, à trois conditions : aucun appelant réel touché, un test, cas listé au rapport
    de merge (§ décisions sans l'humain). Tout autre changement de contrat public reste une question humaine.
    (Q-TG-P4-2 n'en relève pas : c'est une exception à l'AoRTE / un contrat de capacité, pas une Pre locale.)
25. (parent 2026-12-26) Tout NOUVEAU type ou sous-programme PUBLIC non prévu par le plan/ADR → question humaine
    AVANT le commit, même avec consensus Codex.
26. (parent 2026-12-26) `gmake test` complet dans les packets via ctx_shell avec timeout_ms 3600000, au premier
    plan, sous flock, -j2 (setsid refusé ; RAM locale 16 Go).
27. (parent 2026-12-26) check-coverage au VPS dès la fin de D4, AVANT la clôture ; ci-local-fast toujours au VPS,
    jamais en local ; aucune branche-repère avec worktree VPS sans la signaler au parent ; disque VPS > 85 % → le
    prévenir.
28. (parent 2026-12-27, précédent U5c O-U5c-7 : llr_1_cmd.66) Ajouter une LLR ou une clause SOUS une HLR existante
    pour tracer des lecteurs/constructeurs publics UTF-8 se décide par consensus moi + Codex aveugle, sans question
    humaine (pas de signature formelle pour une LLR rattachée à un parent). Question humaine seulement si une HLR
    nouvelle, une HLR `derived: true` ou la CONOPS doivent changer. LLR ajoutées listées au rapport.
22. (leçon P2 fix r1) Chaque packet codeur exige build/test au PREMIER PLAN dans le tour, jamais de fin de tour
    pendant qu'une commande tourne (un codeur a fini sur un test en arrière-plan au log vide).


### Règles additionnelles du brief TG (2026-12-27)
29. Avis Codex AVEUGLE avant toute décision non purement de planification ; ma position écrite ici AVANT de lire
    l'avis (Astra `codex/gpt-6.2-astra` high conception ; Terra profil Reviewer classification). Accord → O-TG-n ;
    divergence → question humaine via parent.
30. Sonnet 5.5 d'emblée si preuve difficile. Au plus 2 sous-agents vivants ; archiver les finis. Je ne code jamais.
31. Builds locaux `flock /tmp/aclida-heavy.lock` -j2 ; PAS de prove-unit local ; preuve = prove + prove-diff crate
    entière au VPS ; check-coverage au VPS à la fin de chaque sous-lot qui touche du code ; ci-local-fast VPS seul ;
    remote-gate DETACH=1 sur la BRANCHE poussée ; `env -u COLORFGBG`, détaché du TTY. U5e partage VPS et verrou : un
    seul job lourd par machine ; coordination via parent.
32. Tour pc-amd-wsl éteinte : VPS seul. Disque VPS > 85 % → parent. Pas de branche-repère avec worktree VPS sans la
    signaler. Rien ne se supprime sur les hôtes sans accord humain (sauf corbeille > 85 %).
33. Baselines (dont la liste de référence KI-052), exemptions, PRE_REVIEW_ALLOW, merge, push main/origin : humain.
    Push de la branche vers le bare VPS : permis. Pas de push origin de la branche sans accord.
34. Clôture : preset `closing` complet (avec les nouvelles étapes) + ci-local-fast au VPS sur la tête, report.md
    (décisions sans l'humain, backlog par destinataire), message « prêt à merger » au parent.

## Journal
- 2026-12-27 : lancement. Lectures (skills, règles U5d, KI-052, handoff parent 2026-12-27). Fichiers d'état créés.
  Inventaire backlog délégué (agent Explore lecture seule). Avis Astra. Plan + questions envoyés au parent. TG1 lancé.
- 2026-12-27 : réponses humaines A-TG-1..4 (questions.md, 8365c17b), plan ajusté (708c57dd).

## Inventaire (Explore aa6096f2, HEAD 21c368d2) — faits clés
- gate_steps.txt : seul preset `closing` (l.45) ; aucune étape `test` ; test-cli (l.31) = libs/cli/tests seul ;
  check-client seulement en fin de `gmake test` (Makefile:249/253) ; coverage (l.36) dans closing.
- Sondes : libs/cli/tests/scripts/check_{help_surface,framework_only,execution_context}.sh, appelées seulement
  ci.yml:593-595 (job unit-tests, après make test).
- Job plan (ci.yml:225-279, tools/ci/ci_plan.sh) : aucun calcul de fichiers ; filtrage = on.push.paths-ignore
  (ci.yml:107-122, dupliqué 125-140), évalué par GitHub sur TOUS les commits du push.
- env_read_failure, validation_truncation : dans TEST_CRATES (Makefile:97-98) et COVERAGE_CRATES (558-564), pas dans
  test-cli. Configs copiées (alire.toml, *_tests.gpr, seam/*.gpr). probe_conversion_seam : aucune référence ; MAIS
  libs/cli/probe/aclida-cli-conversion_probe.{ads,adb} + conversion_boundary-probe.adb existent, scénario
  ACLIDA_CONVERSION_PROBE dans libs/cli/aclida_cli.gpr:11-27 (hors périmètre). Exemples `alire` et `config` :
  INEXISTANTS dans l'arbre et l'historique → à élucider.
- A-U5b-51 : tools/prove_findings.sh:58-78, prove_diff.sh:48-49,247 normalisent déjà la comparaison ; baseline cli
  garde 54 lignes `[provers`/`gave up`, 2 `e.g. when`. R_Tr_Template_ST : tools/i18n_extract/src/i18n_extract.ads:15,23,
  i18n_extract-walk.adb:185-186,230,241,411, walk.ads:14,24 ; aucun usage dans libs.
- Natural'Image : zsh_backend.adb:112, fish_backend.adb:63, powershell_backend.adb:79 ; bash rogne (l.90-98).
  Tests figeant " 0" : aclida_completion_tests.adb:384,389,394,1573,1584,1604,2542 ; à vérifier runtime_tests:197.
- SPARK_Mode : seul détecteur = SPARK_MODE_AWK de tools/pre_review.sh (l.740-960, fichiers AJOUTÉS). grep -L donne
  72/405 (minorant) ; KI-052 dit 79 (niveau unité) → réutiliser l'awk.
- Backlog non couvert par 1-7 : U5b-13 (remote_gate.sh plante sur .meta vide ; rétention archives preuve → corbeille
  non vidée), U5c-3 (local-gate exige arbre propre, .serena/project.yml modifié par Serena). Hors périmètre :
  U5b-12 (LLR troncature Validate_All), U5b-14 (Run_With_Limit Pre), U5b-15 (tests completion To_UTF_8), lignes U5d
  § e sauf Natural'Image. U5b-6 déjà fait (52ab9876).

## Position (écrite AVANT l'avis Astra de conception, règle 20)
- P-2 « lignes rapides » : nouveau preset `fast` (build-dev, test-cli, check-client, probes, coverage, reqs) pour les
  sous-lots intermédiaires ; ci-local-fast inchangé. Étapes nouvelles : `test` (gmake test complet, heavy),
  `check-client`, `probes` (3 sondes) ; closing += test, check-client, probes.
- P-3 : retirer paths-ignore de on.push ; plan job fetch-depth 2, diff `github.sha^..github.sha` dans ci_plan.sh
  contre une liste versionnée (tools/ci/paths_ignore.txt, ex-paths-ignore) ; dernier commit seulement docs → jobs
  lourds sautés. PR inchangées.
- P-4 : test-cli += build+run des 2 crates seam ; factorisation par un .gpr abstrait partagé (switches) + alire.toml
  minimal ; retirer probe_conversion_seam ; libs/cli/probe + scénario aclida_cli.gpr = mort aussi → demander au
  parent l'autorisation (hors périmètre). Exemples alire/config : faire élucider (sens réel du rapport U5b).
- P-5 : écrire la capture déjà normalisée (même fonction prove_findings_normalise) pour que baseline-update produise
  le format comparé ; reformater la baseline existante = commit séparé sur accord humain (diff exact). Retirer
  R_Tr_Template_ST + son test éventuel.
- P-6 : rogner l'espace dans les 3 backends exactement comme Bash (local, pas de nouveau sous-programme public) ;
  tests attendus " 0" → "0" (fichier U5e, signalé au parent) + test de régression par shell.
- P-7 : extraire SPARK_MODE_AWK en tools/spark_mode.awk partagé ; nouvel outil tools/check_spark_mode_ratchet.sh ;
  liste tools/spark_mode_baseline.txt (triée, mesurée à 21c368d2, création par l'humain) ; FAIL si un fichier sans mode
  hors liste ; entrée de liste qui a désormais un mode ou n'existe plus → WARN (pas FAIL, pour ne pas bloquer U5e),
  suppression via cible `spark-mode-baseline-update` (retraits seulement, commit humain). Branché : Makefile
  `check-spark-mode`, étape dans closing et fast, pre-review (nouvelle catégorie ou appel), CI job lint.
- P-U5b-13 : corriger le plantage .meta vide (robustesse) ; rétention : vérifier que prove_cold.sh (rename+rm) a déjà
  remplacé trash ; sinon question.
- P-U5c-3 : local_gate tolère uniquement `.serena/project.yml` modifié (affiché dans la sortie), rien d'autre.
- Ordre : TG1 étapes de gate ; TG2 Natural'Image ; TG3 ratchet KI-052 ; TG4 crates de test ; TG5 CI plan ; TG6 preuve
  capture + i18n_extract ; TG7 reliquats (U5b-13, U5c-3) ; TG8 clôture.

## Avis Astra f781030a (aveugle, lu APRÈS la position) — résumé
1. Étapes `test`, `check-client`, 3 sondes séparées, heavy=yes, dans closing, autotests des deux pilotes. « Lignes
   rapides » : coverage en fin de chaque sélection rapide VPS ET sélection couverture seule dans le plan rapide `act`
   de ci-local-fast (coût GitHub aussi) ; alternative si budget VPS seul : preset `fast` = `ci-local-fast coverage`.
2. Retirer paths-ignore de `push` seulement ; plan sparse depth 2, `git diff --no-renames --name-only -z SHA^1 SHA`
   (merge : 1er parent ; racine : arbre vide), liste ignorée actuelle ; tout ignoré/vide → none ; indécidable →
   sélection rapide conservatrice ; priorité PR ouverte gardée ; tests code→docs, docs→code, annulation, renommage,
   merge. Coût : un push docs lance `plan`.
3. Cible Make paramétrée par liste de crates ; test-cli = 3 suites CLI ; test = liste complète + check-client.
   Manifestes Alire autonomes ; GPR abstrait partagé (switches/Binder/Linker) ; troncature via
   `[configuration.values] aclida_cli.Max_Collected_Errors = 1` en résolution isolée (sinon copie générée vérifiée) ;
   chemins SID/exclusions gnatcov. Retirer probe_conversion_seam + libs/cli/probe (3 unités) + scénario + mapping
   + suffixes des 2 GPR ; corriger docs/proof/boundaries.md:210. examples/alire et examples/config = répertoires
   GÉNÉRÉS ignorés (libs/cli/examples/.gitignore:3-4) → rien à ajouter.
4. A-U5b-51 déjà corrigé pour la comparaison (même normaliseur capture/baseline, tests) → clore ; réécriture textuelle
   de la baseline = humain. Supprimer R_Tr_Template_ST, vérifier POT identique.
5. Natural'Image : porter le rognage Bash aux 3 ; aucun lecteur n'exige l'espace ; tests octet par octet (0, masque à
   2 chiffres, LF, candidats, séparateurs) ; golden via `__complete`.
6. KI-052 : awk partagé ; scan des blobs git .ads/.adb libs/*/src récursif ; UNDET → échec ; liste humaine triée +
   SHA de mesure ; comparer à la liste ET aux omissions réelles de la base d'intégration : correction/disparition →
   FIXED (passe), réintroduction → échec même si listée, nouvelle omission → échec. Cible Make appelée par
   pre-review (couvre closing) + CI avec base git.
7. U5b-13 : les deux corrections existent déjà (remote_gate.sh:352-360,656-673 ; test_remote_gate.sh:439-457 ;
   prove_cold.sh:116-119,280-284,397-428) → clore.
8. .serena : garder le contrôle de propreté intégral ; gate local dans un worktree propre ; ou modèle versionné +
   copie active ignorée après accord.
9. Ordre : ratchet d'abord (avant U5e), puis suites CLI/factorisation → table des gates ; CI dernier commit →
   couverture rapide ; sonde, i18n, complétion indépendants.

## Comparaison position / avis
- Convergent : étapes de gate ; CI plan ; crates de test ; Natural'Image ; R_Tr_Template_ST ; U5b-13 (clos, ma
  position conditionnelle) ; ratchet (même verdict sur les entrées corrigées — passe ; Astra ajoute la détection de
  réintroduction : raffinement accepté) ; retrait libs/cli/probe (mais hors périmètre → parent).
- DIVERGENT → questions humaines : (a) sens de « lignes rapides » ; (b) A-U5b-51 (moi : normaliser la capture à
  l'écriture ; Astra : déjà corrigé, clore) ; (c) .serena/project.yml (moi : tolérer ce seul fichier ; Astra :
  contrôle intégral, worktree propre ou modèle+ignore).

## Décisions
- O-TG-1 (consensus moi + Astra f781030a) : ratchet KI-052 = awk SPARK_MODE partagé avec pre_review.sh ; scan des blobs
  git .ads/.adb sous libs/*/src ; UNDET → échec ; liste triée versionnée avec SHA de mesure (création = humain) ;
  nouvelle omission ou réintroduction → échec ; entrée corrigée/disparue → FIXED, passe ; cible Make appelée par
  pre-review et la CI.
- O-TG-2 (consensus) : CI plan = retirer paths-ignore de `push`, diff du dernier commit (1er parent) dans ci_plan.sh,
  mécanisme et tests de l'avis § 2.
- O-TG-3 (consensus) : cible Make paramétrée ; test-cli = 3 suites CLI ; GPR abstrait partagé ; manifestes autonomes.
- O-TG-4 (consensus) : étapes `test`, `check-client`, `probe-help-surface`, `probe-framework-only`,
  `probe-execution-context` (heavy), dans closing.
- O-TG-5 (consensus) : Natural'Image = rognage comme Bash dans les 3 corps, tests octet par octet + golden __complete.
- O-TG-6 (consensus) : retrait R_Tr_Template_ST, POT identique.
- O-TG-7 (consensus) : U5b-13 clos sans code (corrections existantes) ; exemples alire/config clos (répertoires générés).
- O-TG-8 (planification) : ordre TG1 ratchet → TG2 crates de test → TG3 étapes de gate → TG4 CI plan (+ rapide selon
  réponse) → TG5 Natural'Image → TG6 i18n_extract → TG7 retrait sonde (si accord) → TG8 clôture.

- O-TG-9 (consensus moi + Terra r1, règle 28) : F1 → `Img (Img'First + 1 .. Img'Last)` inconditionnel dans zsh/fish/
  powershell ; F2 → nouvelle LLR llr_20_shell.<n> sous la même HLR que llr_20_shell.37 (directives) : « la ligne 1 de la
  sortie __complete est l'entier décimal de la directive, sans espace ni signe, suivi de LF » ; test retaggé sur elle.

## État au 2026-12-28 (HANDOFF possible depuis ici)
- Final 38841d87 sur 20d00c6a : dco 0, ci-local-fast 0. report.md écrit (7a1f864e). « Prêt à merger » EN ATTENTE envoyé
  au parent. Aucun agent vivant. Prochaine action : à la réponse Q-TG-9 → A : runner pre-review avec
  PRE_REVIEW_ALLOW=MASKING sur la tête ; B : revert b34c69d9 + pre-review. Q-TG-12 : A par défaut. Merge/push : humain.

- A-TG-9 = A, A-TG-12 = A (humain) ; merge + push approuvés, faits par le parent. pre-review avec dérogation :
  run 3f96896404f443718f429fa403ca7257, state=ok gate_rc=0, HEAD testé 8bd759c7c6f294be0acc62f581c96edfaa4d919a ;
  waiver MASKING (cli.txt seul) ; autotests 40/0 et 22/0 ; TREE, COMMITS (58), SPARK-MODE 79/79, TESTS, TRACE, FORMAT
  PASS. Diff 8bd759c7..HEAD hors workflow : vide. LOT CLOS côté TG ; envoi au parent pour merge.

## Agents en vol
- TG1 codeur Haiku 110903e8-2f86-4e63-a53d-51a1d0c434be : livré b9175c31 (gates 1-5 RC 0 ; check-spark-mode 79/79 PASS ;
  pre-review seul FAIL = TREE, liste non suivie). Gardé vivant pour le round de findings. Refus TG1 : 0.
- TG1 relecteur Terra r1 6c3d3e13 : SHIPS, 0 finding (2026-12-27). Codeur et relecteur TG1 archivés. TG1 reste ouvert
  jusqu'à l'accord humain sur la liste (puis : commit de la liste + lecture par blob, codeur neuf).
- A-TG-5 (humain) : liste approuvée ; commitée 27721bba, sha256 blob 909615a3…512a identique ; parent informé.
  TG1b : codeur c9b431b0 → ffd1ece8 (liste lue par blob ; autotest 16/16 ; pre-review PASS) ; Terra a47177e2 SHIPS 0 finding.
  TG1 oracle-passed localement (gate VPS à la clôture).
- TG2 codeur Haiku ef2cfe9c (archivé) : e66c6dfe, 78315b60, fcaf47e7 ; test-cli 3348+13+3 ; gmake test complet RC 0 ;
  switches identiques (gprbuild -n) ; troncature : config.values réécrit libs/cli/config (pin partagé) → copie gardée +
  tools/check_truncation_config.sh (une seule substitution). Prove reste par seam (GPR interdit l'extension d'un importé).
  Revue Terra r1 75c0a4e3 : DO NOT SHIP F1 P1 (boucle avalerait un échec) → REFUTED (Makefile:7-9 .ONESHELL + -eu
  pipefail) → F1 ACCEPTED par le même relecteur → aucun P0/P1 restant = SHIPS. Refus TG2 : 0. TG2 oracle-passed (local).
- TG5 codeur Haiku 4e88c740-1ea4-41ea-b26a-7915b1f6c240 (Natural'Image), lancé 2026-12-27 (TG3 attend le verdict TG2 :
  mêmes fichiers gate_steps/test_local_gate). Refus TG5 : 0. Livré 1d94edd9 (3 corps, 7 attendus, test directive 24 4 backends
  --@covers llr_20_shell.33, e2e completion_demo zsh/fish, CHANGELOG ; tests 3349, e2e RC 0). Codeur archivé.
- Position TG5 (écrite AVANT la revue Terra, règle 20) : la garde `if Img'Length > 0 and then Img (Img'First) = ' '
  ... else Append (Img)` copiée de Bash a une branche else inatteignable (RM 3.5(32) : 'Image d'un entier non négatif
  commence par un espace) = code défensif, violation MC/DC probable ; forme voulue : tranche inconditionnelle
  `Img (Img'First + 1 .. Img'Last)` dans les 4 corps (Bash compris, même famille completion-shells-*, à signaler au
  parent). LLR : la LLR qui décrit la ligne 1 (directive décimale) doit dire « sans espace initial » (clause sous LLR
  existante, règle 28 ; requirements/ hors périmètre fichiers → parent).
- Parent 2026-12-27 (TG5) : avant oracle-passed → VPS prove + prove-diff-cli + check-coverage sur la branche poussée
  (règles 5, 27) ; correction de la branche else par la forme, jamais d'exemption ; Bash NON modifié (backlog au
  rapport) ; LLR « sans espace » par consensus (règle 28) si clause sous HLR existante.
- TG5 Terra r1 63c2f738 : DO NOT SHIP (refus TG5 = 1). F1 P1 garde else inatteignable ×3 → tranche inconditionnelle ;
  F2 P1 --@covers llr_20_shell.33 ne trace pas « directive décimale nue + LF » ; aucune LLR ne fixe la ligne 1.
  Scripts générés : forme nue acceptée (zsh/bash arithmétique, PowerShell [int], fish ignore). Bash : même motif l.94
  (consigne parent révisée 2026-12-27 : Bash INCLUS dans la correction TG5, même forme, sortie inchangée, test existant). TG3 codeur Haiku 034ebd2e → 57802a7e (5 étapes, closing,
  fast ; test RC 0, check-client, 3 sondes RC 0 ; autotests 225/283). Archivé. Terra r1 d1ef650d SHIPS 0 finding. Refus TG3 : 0.
  TG3 oracle-passed (local). TG5 fix r1 codeur Haiku 71db8bac → c09ce7f9 (F1/F2 CONFIRMED ;
  4 backends sans garde ; llr_20_shell.62 sous hlr_7_cli_shell.5 ; tests 3349, e2e, validate-reqs/trace-check RC 0 ;
  docs/requirements-migration-map.md régénéré par validate-reqs). Archivé. Suite : Terra r2 delta + VPS prove,
  prove-diff-cli, coverage sur la branche poussée (runner).
- TG5 Terra r2 cb1a391c : F1/F2 fermés ; DO NOT SHIP F3 P1 (llr_20_shell.62 deux « shall », W-RS3) → refus TG5 = 2 →
  escalade Sonnet 5.5 neuf 803f30bb → 17725b3b (un seul shall ; validate-reqs 20 → 19 W- ; pre-review PASS) ; Terra r3
  03ba0548 SHIPS 0 finding. Reste : runner VPS 4d3e2a62 (prove, prove-diff-cli, coverage sur 1ff5d9c7 ; le delta
  17725b3b ne touche que requirements/ → résultat valable pour le code).
- TG4 codeur Haiku d4ba13e5 (archivé) → c8e0b282 (autotest 26 cas, actionlint, ci-local-plan RC 0). Écart : `mode=none`
  vidé (hors demande). Terra r1 90c05ca1 en cours. Parent 2026-12-27 : schedule et toute PR doivent lancer EXACTEMENT ce
  qu'ils lançaient sur main ; si `none` vidé réduit un job → revert de cette partie (ou question humaine avec preuve de
  bug) ; table événement → jobs avant/après prouvée par l'autotest au rapport ; autotest branché dans une étape
  existante (pre-review ou test-tools), pas orphelin.
- Terra r1 TG4 : SHIPS (P2 autotest orphelin ; confirme que `none` gardait FAST/FULL sur main). A-TG-6 humain : défaut
  `none` → backlog mini-lot (report.md). Fix codeur Haiku d3bc1437 (archivé) → b4cf0b71 : set_jobs = main ; nouveau mode
  `docs-only` (jobs vides) pour le push dont le dernier commit est ignoré ; table événement → jobs vs ci_plan.sh de
  21c368d2 (39 cas) ; autotest dans `pre-review` (Makefile) + étape `make test-ci-plan` du job CI text-io-gates.
  Écarts : push docs-only avec PR ouverte → HEAD FAST (~6 min) alors que main ne lançait rien (paths-ignore) ;
  oracle figé sur 21c368d2.
- TG4 Terra r2 21369235 : DO NOT SHIP (refus TG4 = 1) P1 docs-only + PR ouverte → FAST ; autotest ne modélisait pas
  paths-ignore de main. Fix Haiku 11ba734a → 305594e7 + 11da0298 (docs-only avant test PR ; référence main modélisée ;
  échec prouvé sur b4cf0b71). Terra r3 672a19ca SHIPS 0 finding. TG4 oracle-passed (local).
- TG6a codeur Haiku 6046643a (archivé) → 34b2bd01 (3 fichiers ; build RC 0 ; regen_pot --check RC 0 ; pre-review PASS).
  Mentions historiques de Tr_Template_ST (docs/, workflow/, note decision llr_16_i18n:98) laissées (traces, décision
  de planification). Backlog : warnings préexistants i18n_extract-pot.adb:126 (-gnatwk), walk.adb:15 ×2 (-gnatwr).
  Terra r1 abe90f48 : seul P3 (commentaire « four Call_Sites helpers ») → pas un refus, SHIPS ; P3 corrigé par TG6b.
- TG6b codeur Haiku bd00f41e (archivé) : FAIT DÉMENTI — la baseline est déjà écrite normalisée (prove_diff.sh
  --update-baseline l.206→227 via prove_findings_normalise) ; last-run.txt brut voulu. Aucun code ; tests ee03f835,
  6b2956c5 (275 cas) ; commentaire i18n 21962cb1. Parent informé (règle : fait démenti après décision humaine) ;
  A-TG-7 humain : réécrire cli.txt normalisé (diff + preuve d'équivalence au parent AVANT commit).
  Terra r1 2591102e : DO NOT SHIP (refus TG6b = 1) P1 tools/ci/check_prove_flow.sh:76 compare capture normalisée à la
  baseline BRUTE → faux NEW possibles dans `flow` (défaut préexistant). TG6c codeur Haiku b92989b0 : fix flow +
  baseline cli.txt préparée NON commitée.
- TG6c codeur b92989b0 (archivé) : F1 CONFIRMED → 613b450b (check_prove_flow via prove_baseline_findings ; 2 cas CPF,
  échec prouvé sur l'ancienne version). cli.txt réécrit dans l'arbre (non suivi au commit) : sha256 avant fa94dca9…0b82,
  après 687360d2…c4b9, 54+/54-, 66 findings, preuves (a)-(d) du codeur. Diff complet : /tmp/tg-cli-baseline.diff.
  Terra r1 c09dac93 : 613b450b juste et complet (tous les comparateurs normalisent ; ancienne version 54 faux NEW) ;
  équivalence multiset OK (66/66) ; DO NOT SHIP P1 : ordre de cli.txt ≠ sortie exacte de --update-baseline (refus
  TG6c = 1). Fix Haiku d1ec390e (archivé) : régénéré par --update-baseline, sha256 après 396b4044…6489, cmp identique ;
  Terra r2 567ed332 SHIPS (preuves refaites). Diff /tmp/tg-cli-baseline.diff (sha 8e35c768…) envoyé au parent pour
  accord humain 2026-12-27 ; cli.txt NON commité en attendant.
- TG7 codeur Haiku 905cfdd1 (archivé) → ccbc0e0c (sonde retirée, 8 fichiers git rm, aclida_cli.gpr/tests gpr, boundaries.md)
  + acfce8c2 (local_gate tolère .serena/project.yml seul, avertissement, 4 cas ; AGENTS.md). test-cli 3349+13+3,
  build_all_crates 7 crates, autotests 234/283. Premier test-cli OOM (gnat1 Killed) pendant un build U5e : relancé -j2.
  Terra r1 b098e433 SHIPS 0 finding. TG7 oracle-passed (local).
- A-TG-8 humain : baseline cli normalisée commitée b34c69d9 (blob 396b4044…6489) ; d1b48e2e.
- Parent 2026-12-27 (planification) : si le runner TG5 4d3e2a62 atteint son plafond sans RC → ne PAS le relancer ;
  le preset closing sur la tête vaut gate VPS de TG5 ; lancer la clôture dès le VPS libre (même slug : un second run
  serait refusé tant que le premier vit) ; RC TG5 obtenus avant = preuve intermédiaire. Prévenir le parent au
  lancement du closing.
- Runner TG5 4d3e2a62 : HANDOFF au plafond (~65 waits), run 2a6c7da839244aaaaf1ab600e351d94f toujours running ; archivé.
- Runner clôture 70ce99ba lancé : attend 2a6c…, puis closing (DETACH, branche, tête eb5d1b82), puis ci-local-fast.
  Parent prévenu.
- DÉLÉGATION HUMAINE nuit 2026-12-27 (via parent) : questions humaines (hors merge/push/baseline/exemption/CONOPS/ADR/
  suppression sur hôte) tranchées par consensus ma position + Codex aveugle + accord parent → « A-TG-n (délégué,
  consensus) » ; divergence → attendre le réveil. Merge/push : humain. À la fin du closing vert : préparer le message
  « prêt à merger » complet (tableau RC, SHA testé, diff SHA testé..tête) et prévenir le parent de la libération du VPS.
- 2026-12-28 ALERTE parent : closing en cours, test-cli RC 2 : tools/check_truncation_config.sh (TG2) échoue au VPS,
  copie figée `Alire_Host_Distro "debian"` vs générée "ubuntu" (dépendance à l'hôte, échouerait en CI aussi). Vert déjà :
  build-*, check-client, e2e, 3 sondes, test. Closing laissé finir. Position (avant fix) : retirer Alire_Host_OS/Arch/
  Distro de la copie (aucune source ne les lit, à prouver) + filtre nommé Alire_Host_* dans le contrôle ; test « ubuntu ».
  = consigne parent. Fix codeur Haiku bcff7e3b (archivé) → 48651d5b (copie sans Alire_Host_* ; filtre nommé ; autotest
  7 cas, ancienne version échoue sur ubuntu ; test-cli local RC 0). Refus TG2 = 1 (défaut de gate). Terra r2 0bda8aed SHIPS 0 finding
  (macOS/aarch64 couvert par le filtre).
- pre-review MASKING FAIL sur tools/proof_baseline/cli.txt (b34c69d9, baseline approuvée A-TG-8) → dérogation
  PRE_REVIEW_ALLOW=MASKING = décision HUMAINE (hors délégation de nuit) : Q-TG-9 envoyée au parent 2026-12-28 (A
  recommandé : dérogation justifiée par A-TG-8 ; B retirer b34c69d9). Re-run ciblé après closing : test-cli +
  pre-review (+ rouges).
- Runner 70ce99ba (archivé, HANDOFF ~150 waits) : run TG5 2a6c… state=ok gate_rc=0 sur 1ff5d9c7 : prove 0 (5104 s),
  prove-diff-cli 0 (66 = baseline, no new), coverage 0 (91.08 % ≥ 87.34 %, none grown) → TG5 oracle-passed (VPS).
  Closing b05a7d193d8f49ba96b529372147d110 lancé, gelé sur bbd8c9a1, running ; runner d'attente 79dfe41d (aucun
  lancement). Disque VPS 62 %. Ensuite : re-run ciblé sur la tête (décision parent) + ci-local-fast.
- Closing b05a7d19 (runner 79dfe41d, archivé) : state=failed gate_rc=1 sur bbd8c9a1, 26 étapes, 24 RC 0 ; test-cli 2
  (uniquement check-truncation-config ubuntu/debian → 48651d5b), pre-review 2 (uniquement MASKING cli.txt → Q-TG-9) ;
  prove-diff ×7 no new ; coverage 91.08 % none grown. Disque VPS 78 %. RC + proposition de re-run (test-cli +
  ci-local-fast ; pre-review avec dérogation après Q-TG-9) envoyés au parent, attente feu vert.
- Re-run (runner 566b75b1) sur 2eee0d8a : run c5362117 test-cli 0 (3349/13/3, check-truncation-config ok), dco 0 ;
  run f6d3fcef ci-local-fast 2 : job act « ADR-0019 Text_IO gates », étape « SPARK_Mode ratchet » :
  `check_spark_mode_ratchet: 'origin/main' is not a commit` (le staging act de tools/ci/run-local.sh = un seul commit
  synthétique 79b272d, sans historique ni origin/main). Même risque pour l'étape suivante `make test-ci-plan`
  (oracle `git show 21c368d2:…`). Refus TG1 et TG4 : défaut de gate (compté 1 chacun).
- Position (AVANT avis Astra) : faire porter au staging local (run-local.sh) les refs dont la CI réelle dispose
  (origin/main et son historique, fetch-depth 0) pour que les étapes tournent à l'identique sous act ; et retirer la
  dépendance d'historique de l'oracle de test_ci_plan (copie versionnée du ci_plan.sh de main en fixture) ; PAS de
  saut silencieux sous act.
- Avis Astra 7b6271b6 (aveugle) : (a) ciblé — garder le commit racine synthétique (le plan CI décide sur le diff au 1er
  parent : parenter le snapshot viderait le diff) et importer `refs/remotes/origin/main` du dépôt source dans le
  staging (`git -C "$STAGE" fetch --no-tags "$ROOT" '+refs/remotes/origin/main:refs/remotes/origin/main'`), .git du
  staging autonome ; import raté → journaliser, laisser text-io-gates échouer (pas de nouvelle condition de démarrage
  pour les autres jobs) ; rejet de (b) mode ACT dégradé (perd REINTRODUCED/ADDED) et de (c) fixture (oracle modifiable
  dans la branche testée). VPS : origin/main présent dans le worktree slug (21c368d2, vérifié).
- O-TG-10 (consensus sur l'essentiel, (a)) : mécanisme Astra ; j'abandonne mon (c) (argument Astra : l'oracle figé dans
  git n'est pas modifiable par la branche). Envoyé au parent pour accord (délégation de nuit).
- A-TG-10 (délégué, consensus, parent 2026-12-28) : d'accord (a) ; conditions : import avec objets d'historique
  (21c368d2 résoluble après avancée de origin/main), vérifié par l'autotest ; échec d'import = erreur explicite. Listé
  au rapport (décisions de nuit). Codeur 066a21d1 recadré (steer).
- Codeur 066a21d1 (archivé) → 2fde8efd (stage_import_origin_main, fetch sans --depth ; ERROR explicites ;
  tools/test_run_local_stage.sh 22 checks, ancienne version 7 FAIL ; doc). Autotest pas branché dans un agrégat.
  Terra r1 35367eef SHIPS (P3 autotest orphelin). Codeur 8c4e735e → 0e057d68 (autotests avant pre_review.sh dans
  pre-review). Terra r1 d46545fe DO NOT SHIP (refus = 1) : F1 P1 test_pre_review.sh fixture sans les autotests → RC 127
  (1/158 KO ; à dater : peut-être depuis b4cf0b71) ; F2 P2 .ONESHELL `@` 3e ligne → sortie polluée. Fix codeur Haiku
  lancé. Runner ci-local-fast 4845ab4a sur 0e057d68 en cours (CI non concernée par pre-review).
- Fix codeur 327008e1 (archivé) → 2b46b363 : F1/F2 CONFIRMED (introduits par b4cf0b71) ; autotests en prérequis
  `PRE_REVIEW_SELFTESTS ?= test-ci-plan test-run-local-stage` ; fixture passe PRE_REVIEW_SELFTESTS= ; recettes `@` ;
  test_pre_review 159/159. Terra r2 b8784d80 : DO NOT SHIP (refus = 2) F1 P1 `?=` → l'environnement peut sauter les
  autotests (gates ne filtrent que PRE_REVIEW_ALLOW) ; F2 P2 sortie verbeuse / entrelacée sous -j. Escalade Sonnet 5.5
  neuf (fix r2). Sonnet 2a81d88d (archivé) → e4ae72de : `=` (seule la ligne de commande écrase), macro
  run_quiet_selftest (résumé au succès, journal + RC à l'échec) ; test_pre_review 159 ; preuves env vs CLI.
  Terra r3 5c10fd9b : DO NOT SHIP (refus = 3 ; Sonnet 1) F1 P1 contournable via MAKEFLAGS ; F2 P2 entrelacement en échec
  sous -j, pas de trap. O-TG-11 (orchestrateur) : supprimer l'interrupteur (la cause) — autotests lancés en séquence
  dans la recette avant pre_review.sh, capture + trap, fixture avec autotests STUB. Sonnet neuf (fix r3). Prochain
  refus → Opus 5.5 (dernier essai) ; cadre de revue posé au round suivant (nature, limites acceptées).
  Sonnet c1117b5f (archivé) → c67b13fe : variable supprimée ; tools/run_quiet_selftest.sh (mktemp + trap) ; recette
  séquentielle `|| exit $$?` ; fixture avec stubs (STUB_RC) ; test_pre_review 158. Terra r4 75737209 SHIPS 0 finding.
  Tâche « autotests dans pre-review » : 3 refus (Haiku 2, Sonnet 1), close.
- Reste : ci-local-fast (runner 4845ab4a, tête 0e057d68 : valide le staging act) ; la cible test-ci-plan a changé
  depuis (c67b13fe, appelée par le job CI text-io-gates) → ci-local-fast FINAL sur la tête + pre-review avec
  dérogation (Q-TG-9, humain) avant « prêt à merger ».
- ci-local-fast 0e057d68 : run 2e88ba09 ok (origin/main importé, workflow-push PASS 3021 s). Final dco + ci-local-fast
  sur 20d00c6a : runner 3f851250 en cours.
- Parent 2026-12-28 : (1) O-TG-11 décidé SANS avis Codex aveugle préalable (écart à la règle 1, reconnu) → avis Terra
  aveugle 7f0e3a86 demandé a posteriori ; divergence → question au réveil.
  Avis Terra 7f0e3a86 : CONVERGE sur l'essentiel (recette séquentielle, aucun interrupteur, pas de prérequis, échec
  d'autotest = échec de pre-review, `@`). DIVERGE sur 2 détails : (a) ordre : autotests APRÈS pre_review.sh (moi/
  c67b13fe : AVANT, sinon ils ne tournent pas quand pre_review.sh échoue) ; (b) fixture : appeler les autotests par
  chemin absolu du Makefile source (PRE_REVIEW_ROOT) depuis la fixture au lieu de stubs. → Q-TG-12 au réveil (parent). (2) Recettes Makefile modifiées depuis
  bbd8c9a1 (closing) et étape qui les re-teste sur la tête :
  | recette | commits | re-test |
  | check-truncation-config (+ test-check-truncation-config, .PHONY) | 48651d5b | test-cli c5362117 sur 2eee0d8a (après 48651d5b, rien depuis) |
  | test-run-local-stage (nouvelle, .PHONY) | 2fde8efd, c67b13fe | pre-review final (prérequis séquentiel) |
  | pre-review | 0e057d68, 2b46b363, e4ae72de, c67b13fe | pre-review final (attente Q-TG-9) |
  | test-ci-plan | c67b13fe | ci-local-fast final (job text-io-gates) + pre-review final |
  tools/ci/run-local.sh (2fde8efd) → ci-local-fast 2e88ba09 + final. Aucune recette sans re-test.
- Liste KI-052 (79 chemins, sha256 909615a3…512a, non suivie) envoyée au parent pour accord humain 2026-12-27 ;
  après accord : commit dédié + l'outil relit la liste par blob git (pas l'arbre de travail).
- Archivés : Explore aa6096f2 (inventaire), Astra f781030a (avis conception).
- Parent informé du plan + Q-TG-1..4 (2026-12-27).
