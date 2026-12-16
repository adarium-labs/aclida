# tooling-gates — notes (orchestrateur Opus 5.5, Paseo 8f2acfc3, rend compte au parent 27a76fac)

## Règles permanentes (humain/parent, recopiées du packet de lancement 2026-12-15)
1. Délégation (humain 2026-12-14) : revue Codex à l'aveugle avant toute décision (Astra `codex/gpt-6.2-astra`
   thinking high pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification), problème
   donné sans options ni recommandation. Avis concordant → décision sans question, en O-Tool-n (verdict + faits),
   listée dans report.md § « Décisions prises sans l'humain ». Question OBLIGATOIRE (via le parent) seulement :
   merge ou push ; baseline ou exemption (PRE_REVIEW_ALLOW compris) ; API publique non décidée ; CONOPS ou nouvelle
   ADR ; fait démenti après une décision humaine ; toute DIVERGENCE orchestrateur/Codex. Échelle épuisée : si une
   revue Codex bornée confirme la correction, elle s'applique.
2. Questions : en français, autoportantes (projet, lot et ce qu'il fait, comportement actuel avec exemple, ce qui est
   décidé, options avec coût/réversibilité/impact, recommandation, effet d'une absence de réponse ; aucun sigle).
3. Rôles : codeur Haiku 5.5 neuf par tâche (profil Codeur) ; relecteur Terra neuf par round, à l'aveugle ; seuls
   P0/P1 bloquent ; escalade 2 refus → Sonnet 5.5 → 2 refus → Opus 5.5 → parent. Au plus 2 sous-agents vivants ;
   archiver tout agent fini. Chaque prompt codeur exige Serena MCP pour le code.
4. Builds : tout build/test local sous `flock /tmp/aclida-heavy.lock` et `-j2` ; packet codeur commence par la
   commande de build imposée sous flock ; build sans flock = refus. Versions vérifiées DANS `alr exec -- bash -c`
   depuis le crate. Local : compilation et tests ciblés ; gates complets sur le VPS par `gmake remote-gate`. Avant
   chaque commit : `awk 'length > 120'` sur les fichiers modifiés (vide) ; shellcheck sur les scripts touchés ;
   actionlint si CI touchée.
5. Preuve : prove-diff sur la CRATE ENTIÈRE au VPS ou à la tour pour tout verdict ; local non probant ; verdicts
   après `--clean`. Interdits : budget (--steps/Proof_Switches), Assume/Annotate, baseline ou exemption sans accord
   humain (diff exact).
6. Gates distants : `gmake remote-gate REMOTE_ARGS="<hôte> <BRANCHE> <preset>"` — toujours sur la BRANCHE poussée,
   jamais sur un hash. Clôture : rebase sur main, closing sur la tour (créneau via le parent) puis ci-local-fast ;
   vérifier soi-même chaque .rc et le SHA testé. Avant une clôture : `mv` (jamais rm) du `.proof-cache` et des
   `obj/gnatprove` du WORKTREE DE SLUG du lot sur l'hôte vers ~/remote-gate/tooling-proof-cache-backup/<date>/, puis
   `.proof-cache` vide ; le clone partagé n'est jamais touché. Gates détachés du TTY, `env -u COLORFGBG`.
7. Attente : un agent qui rend la main pendant un gate détaché n'est jamais réveillé. Codeurs/runners : attente au
   premier plan en boucles bornées (`tail --pid` ou boucle sur le .rc, chaque appel < 10 min), jamais de moniteur
   en arrière-plan avant de rendre la main ; jamais `pgrep -f` sur un motif de sa propre commande. Orchestrateur :
   pas de polling ; agent muet → vérifier .rc, git log et ps, puis relancer par send_agent_prompt.
8. Hôtes partagés (VPS paseo-agents, tour pc-amd-wsl) : rien ne se supprime sans accord humain (via le parent) ;
   pas de `alr toolchain --select` ; pas de modif persistante hors worktree de lot.
9. Commits Conventional Commits, `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par
   fichier. Ni merge ni push vers main/origin. Pousser la branche vers les bares VPS/tour pour les gates : permis.
10. Pas de handoff à 120k tokens (humain 2026-12-15) ; notes.md à jour.

## Périmètre (O-P-1, consensus parent + Astra b99effa8)
Possédé : tools/, Makefile, CI (.github/ ; push origin = accord humain), doc et gabarits runners, projets
consommateurs pour (f) (libs/style/aclida_style.gpr et équivalents ; jamais config/*_config.*). Interdits : sources et
tests Ada de libs/cli, requirements/ (sauf question). U5b (feat/utf8-u5b-arguments-command) merge APRÈS ce lot :
interface des scripts rétrocompatible (presets, noms d'étapes, fichiers .rc) ou rupture documentée dans report.md.
Changement de verdict de gate → mesure sur main ; nouvelle exemption/baseline = question humaine.

## Objet
(a) clôture « sans cache » rejouant un cache de preuve périmé (prove.sh sans --clean, cache VC indexé par version
    des prouveurs seulement, remote_gate.sh ~524-529 copie le cache partagé) → preuve propre, prouvée par test.
(b) preset closing sans compilation de chaque crate seul en -gnatwe (ci-local-fast le fait).
(c) prove-unit RC 0 avec findings ; prove.sh « all proved » à findings = baseline.
(d) MASKING (tools/pre_review.sh) aveugle aux unités sans pragma SPARK_Mode.
(e) remote-gate ne transmet pas PRE_REVIEW_ALLOW.
(f) -gnatW8 d'aclida_common non transmis aux consommateurs de libs/common/src (libs/style/aclida_style.gpr:14-16).
(g) runners qui rendent la main avec un moniteur en arrière-plan (doc/gabarits).
(h) local-gate oublie parfois un .rc.
Autres points à classer (O-Tool-n, avis Terra) : prove-flow.txt laissé par flow, ctx_shell ~110 s, regen_pot -j0 OOM,
.ali gnatprove 15 périmés des sœurs, runner AUnit sans filtre, etc. Politique de nettoyage des worktrees scratch
remote-gate = question humaine. Hors lot d'office : ~/.alire/bin/gnatprove FSF 15 dans le PATH (humain).

## Journal
- 2026-12-15 : lancement ; état créé ; exploration déléguée.
- 2026-12-15 (parent) : CLAUDE.md et workflow/session-study/parent-handoff-2026-12-02.md ne sont pas versionnés ;
  les lire dans le checkout principal /home/heziode/workspaces/aclida-next/, ne jamais les copier dans le worktree
  (à rappeler dans chaque packet qui cite CLAUDE.md § Toolchain).

## Exploration (ecb46568, archivé, 2026-12-15) — faits @86640c81
- (a) cache VC `<repo>/.proof-cache` (`PROOF_CACHE_DIR`, tools/prove_lib.sh:46), chemin `<jeton>/<crate>/`
  (:51-54), jeton = versions gnatprove + prouveurs seulement (:31-39). `PROOF_CACHE=off` désactive (prove.sh:512).
  prove.sh sans --clean par défaut (:28-31) ; --clean seulement dans prove-report (Makefile:499). Étape
  `prove|yes||tools/prove.sh -- -k` (gate_steps.txt). remote_gate.sh:526-528 copie $SHARED/.proof-cache si
  $WT/.proof-cache absent ; worktree réutilisée (:516) garde cache et libs/<crate>/obj/gnatprove. Le runner distant
  n'exporte que PATH, REMOTE_GATE_STATE, STEP (:325-332).
- (b) closing = build-dev (cli dev, Makefile:202), build-style-dev/-release, build-release (cli). ci-local-fast
  (Makefile:289-290 → tools/ci/run-local.sh --event push push-all) → job build-crates (ci.yml:322-396) →
  tools/ci/build_all_crates.sh : common style reflow layout aclida_terminal docgen cli, debug + release. -gnatwe
  dans les Default_Switches de chaque gpr ; manque = racines common, reflow, layout, aclida_terminal, docgen.
- (c) prove-unit (Makefile:308-310) → prove.sh --unit ; statut = RC gnatprove + « Phase 3 of 3 » (:818-831) ;
  findings comptés seulement (:831-833) ; « all proved » si FAILED vide (:839-842). Comparaison baseline seulement
  dans prove_diff.sh (:253, :271).
- (d) MASKING (pre_review.sh:304-320) : lignes ajoutées de libs/**.ad[sb], aucune lecture de SPARK_Mode. Origine
  (utf8-u3 notes:107, :175) : « MASKING ne voit pas une unité sans aspect SPARK » = une unité nouvelle hors SPARK
  (pas de SPARK_Mode) échappe à la preuve sans être signalée. Waiver PRE_REVIEW_ALLOW (:55, :376).
- (e) seules les variables déclarées dans la table passent (`pre-review|yes|BASE|gmake pre-review`), encodées
  dans CMD_B64 ; aucun canal pour PRE_REVIEW_ALLOW.
- (f) PRÉMISSE DÉMENTIE : -gnatW8 absent de aclida_common.gpr (:23-35) ; aclida-utf_8.ads:39 « compilé sans
  -gnatW8 » ; aclida-utf_8-substitution.ads sans octet non ASCII sur main. Seul consommateur de common/src :
  libs/style/aclida_style.gpr:14,16 (switches :42-45 `-gnatyM120 -gnat2022 -gnatwe`, ni -gnata ni -gnatW8). Le
  constat U3w (diag 0a085cbe) portait sur un état intermédiaire. Reste un risque latent : divergence des switches.
- (g) aucun gabarit runner ; « Block until it finishes » (.claude/commands/dev.md:134, .opencode/commands/dev.md:133,
  engine/workflow/README.md:68) ; rien n'interdit le moniteur en arrière-plan.
- (h) local_gate.sh sans trap : tué → ni .rc ni tableau, étape orpheline ; refus avant lancement (python3/flock
  absent, arbre sale) → pas de .rc ; échec write_runner/mv sous set -e. run_detached.py rend 128+N / 127.
- Notes : prove-flow.txt dans $REMOTE_GATE_STATE (hors worktree) ; regen_pot.sh sans -j (PRÉMISSE DÉMENTIE ; seul
  -j = PROOF_JOBS prove.sh:68,709) ; aucun nettoyage de worktrees ni d'états dans remote_gate.sh (:507-519).
- Interface consommée (U5b) : preset `closing` ; étapes build-dev, build-style-dev, build-style-release,
  build-release, test-cli, e2e, prove, prove-diff-{7 crates}, flow, coverage, reqs, pot, dco, pre-review(BASE),
  ci-local-fast ; fichiers `<step>.{log,rc,meta,runner}` dans ~/.cache/aclida-local-gate/<slug>/ et
  ~/remote-gate/<slug>/.

## Position orchestrateur AVANT avis aveugles (2026-12-15)
- P1/(a) : closing prouve à froid sans rien supprimer : étape prove de closing avec cache VC neuf (PROOF_CACHE_DIR
  pointant vers un dossier vide propre au run, ou --clean + pas de réensemencement depuis le clone partagé) et
  obj/gnatprove neufs ; nom d'étape `prove` conservé ; test shim dans tools/test_*.sh (cache vide constaté).
- P2/(b) : étape additive `build-crates` (tools/ci/build_all_crates.sh) dans closing ; mesure sur main.
- P3/(c) : libellé « all proved (0 unproved) » vs « N unproved (= baseline: M) » ; prove-unit RC ≠ 0 si findings
  NOUVEAUX vs baseline de la crate (filtrés sur l'unité), 0 si égaux à la baseline.
- P4/(d) : MASKING signale un fichier .ads/.adb ajouté (status A) sous libs/*/src sans SPARK_Mode ; mesure sur main.
- P5/(f) : prémisse démentie ; pas de changement de switches ; éventuellement test qui vérifie que les sources de
  libs/common/src restent ASCII (ou que style reprend les switches de jeu de caractères de common). Faible valeur.

## Avis Astra 114c7cd8 (archivé) et décisions O-Tool
- O-Tool-1 (a, consensus) : l'ÉTAPE de gate `prove` (gate_steps.txt) devient froide, même demandée seule ; `gmake
  prove` reste incrémental. Wrapper sous le verrou lourd, au lancement effectif de l'étape (`--resume` garde une
  preuve finie) : archive par `mv` (même FS, chemins confinés au worktree, arrêt sur erreur) `.proof-cache` et les 7
  `prove_proof_dir`, puis `PROOF_CACHE=off tools/prove.sh -- -k` avec racine de capture = `.proof-cache` du worktree
  (prove-diff-* lisent les captures neuves). remote_gate.sh n'amorce plus depuis le clone partagé quand `prove` est
  demandé. Aucun effacement, aucun budget. Test : faux hôte, sentinelles (clone partagé, slug, 7 arbres), faux
  prouveur qui vérifie leur absence, archives présentes, clone intact, compteur inchangé après --resume. Risques :
  durée, espace des archives (nettoyage = question humaine), écarts auparavant cachés. Faits Astra :
  prove.sh:28-38,512-518,709-713 ; prove_lib.sh:42-63,104-112 ; --clean seul quitte avant l'analyse.
- O-Tool-2 (b, consensus) : étape lourde additive `build-all-crates` insérée avant test-cli dans closing ;
  réutilise tools/ci/build_all_crates.sh en corrigeant : `--release` explicite à la 2e construction (la boucle ne
  change que ACLIDA_BUILD_MODE, build_all_crates.sh:31-33,41-65). Test faux `alr` : 7 racines × 2 profils + 2
  normalisations, échec injecté layout release → RC ≠ 0 ; mettre à jour les assertions d'ordre
  (test_local_gate.sh:199-205, test_remote_gate.sh:588-598). Mesure sur main.
- O-Tool-3 (c) : position initiale orchestrateur = RC ≠ 0 seulement pour findings NOUVEAUX vs baseline ; Astra =
  `--unit` RC 0 si analyse valide et 0 finding de l'unité, 1 si échec technique / analyse invalide / finding (même
  baseliné), 2 usage ; preuve complète garde son RC ; libellé « analyse terminée, N erreurs, M non prouvés »,
  « all proved » seulement sans finding ; prove-diff seul dit « aucun nouveau finding ». Orchestrateur se RALLIE à
  Astra : le défaut confié (« prove-unit rend RC 0 avec des findings ») vise tout finding ; prove-unit n'est dans
  aucune étape de gate (grep) ; la comparaison baseline reste `gmake prove-diff`. Ralliement signalé au parent.
  Rupture pour U5b : un codeur qui utilisait prove-unit sur une unité cli à findings baselinés aura RC 1.
- O-Tool-4 (d, consensus) : MASKING examine les .ads/.adb AJOUTÉS sous libs/ dans BASE...HEAD (blob HEAD), mode
  de l'unité (corps : hérité de la spec), commentaires/chaînes/aspects imbriqués ignorés ; mode absent → MASKING
  FAIL localisé ; Off reste couvert par PRE_REVIEW_ALLOW=MASKING (humain). Tests : absence, aspect multiligne,
  pragma, héritage, faux positif textuel, Off ±dérogation, ancien fichier modifié (test_pre_review.sh:195-217).
  Risque : tests/exemples ajoutés sous libs/ → mesurer sur main et l'historique récent ; si une nouvelle
  exemption devient nécessaire → question humaine.
- O-Tool-5 (f, consensus) : prémisse démentie, aucun changement de .gpr (-gnatW8 changerait l'interprétation des
  littéraux String ; -gnata délibéré, ADR-0046) ; O-Tool-2 couvre les deux contextes de compilation de common/src.

- O-Tool-6 (classement backlog, consensus Terra fac2b246 archivé) :
  1. prove-flow.txt : runner → $REMOTE_GATE_STATE (gate_steps.txt:28), pas de résidu ; CI → racine, voulu
     (artefact, ci.yml:1104,1123). Aucune action.
  2. ctx_shell ~110 s : hors lot (outil agent) ; traité par la doc runners (T6 : attente sur .rc, --resume).
  3. regen_pot -j0 : faux (regen_pot.sh:55 = `alr build`). Hors lot.
  4. .ali gnatprove 15 des sœurs partagées : prove.sh réutilise obj/gnatprove (prove.sh:639) sans garde de
     version ; purge des sœurs interdite → humain (backlog ; T1 ne touche que le worktree du lot).
  5. filtre AUnit : hors lot (code Ada libs/cli/tests).
  6. alr toolchain --select : humain (tools/toolchain.expected:3,36) ; interdiction rappelée dans la doc runners.
  7. nettoyage worktrees scratch / états ~/remote-gate : humain (remote_gate.sh:407,507) → question Q1 ; inclut
     les archives de preuve créées par O-Tool-1.
  8. ~/.alire/bin/gnatprove FSF 15 : humain (hors lot d'office ; remote_gate.sh:127 met ~/.alire/bin en tête du
     PATH, mais prove.sh passe par alr exec :795).
  9. binaire cli lancé depuis libs/cli/tests : déjà respecté (gate_steps.txt:17).

- Parent 2026-12-15 : O-Tool-3 accepté (ralliement, pas une question) + ligne « findings = baseline / nouveaux »
  dans T2 ; O-Tool-5/6 acceptés ; A-Tool-1 (Q1) = option A → sous-lot T1b.
- T1 (Haiku 7cabe978, archivé) : 33dd335d, ad9e422f, 38b1c674 (Q2 flow), 14694215 ; tests remote 199, local 51,
  prove-tools 49, prove-cold 42 checks RC 0 ; pre-review BASE=main RC 0 ; vérifié : arbre propre, -s, pas de
  trailer IA. Écarts : local_gate non testé ; mkdir échoué et PROOF_CACHE_DIR relatif non testés ; mv inter-FS.
  Q2 (flow incrémentale dans la même clôture) soumise à la revue Terra r1 (aveugle) avant décision.

- T1 r1 Terra 84caa14e (archivé) : SHIPS ; P2 test_remote_gate.sh:563 (« red without dependency line, within
  baseline: RC 0 ») rouge 198/199 chez Terra, bloc inchangé depuis 280c17c7 → T1b. Q2 → O-Tool-7 (A2).
- T5 (Haiku 99008fcd, archivé) : 9caf3bec, 1e826c60 ; test-pre-review 57 OK, format-selection 20 OK, pre-review 0.
  Règle : mode explicite (aspect, 1er pragma, pragma de config avant l'unité) ; corps sans mode = Auto, pas
  d'héritage de la spec (SPARK UG + training AdaCore) ; enfant sans mode = mode du parent ; Auto → FAIL. Aucun
  pragma de config SPARK_Mode dans le dépôt. Mesure @86640c81 : 919 .ads/.adb sous libs/*/src, 68 sans mode
  effectif (cli 61) dont ~7 corps à spec On (non analysés par gnatprove si la règle est juste → trou de preuve
  pour 1.0.0, à signaler au parent) ; 16 fichiers ajoutés depuis 2026-10-01 échoueraient s'ils étaient ajoutés
  aujourd'hui. Listes : /tmp/maskm.{nomode,added,hist_fail}. Écarts : sous-programmes sans mode = FAIL (UG :
  Auto dérivé de la légalité) ; heuristique pragma private non testée ; RC non asserté dans les cas MASKING.

- T5 r1 Terra 7c69670e (archivé) : DO NOT SHIP (refus T5 = 1). P1 parseur : generic, plusieurs pragmas en tête,
  separate (pre_review.sh:447,:499) ; P1 règle sous-programme de bibliothèque (Auto résolu par légalité) ; P2 RC
  non asserts (test_pre_review.sh:416). Confirme : corps sans mode non analysé (hooks.adb, registry.adb) ; prove.sh
  :795 --no-subprojects. Constat transmis au parent (trou de preuve 1.0.0, consigne U5b).
- Position orchestrateur avant avis : politique EXPLICITE. O-Tool-8 (consensus Astra 7a8534d9, archivé) : toute
  spec/corps/separate ajouté sous libs/<crate>/src/ porte un SPARK_Mode explicite (On ; Off → contrôle existant +
  dérogation) ; spec enfant et sous-programme de bibliothèque aussi ; générique : déclaration de l'unité et corps,
  formels ignorés ; forme non analysable → FAIL motif distinct « indéterminé » ; message nomme la convention
  (pas « GNATprove ignore ») ; reconnaissance lexicale bornée (aspect multiligne, pragma après d'autres pragmas),
  plus de découpage naïf sur `;` ; 68 fichiers historiques hors contrôle.
- T1b (Haiku b12d84e7, archivé) : 250a9c54 (course state_script remote_gate.sh:306-325 : .rc lu puis liveness →
  `lost` ; .pid effacé après .rc ; test : unset PROOF_CACHE_DIR), 22eaf483 (rétention dans prove_cold.sh:174, KEEP
  défaut 2, invalide → exit 2, tri par nom, trash absent/échec → signalé). test-remote-gate ×3 201/201,
  prove-cold 97, local 51, pre-review 0. trash présent (/usr/bin/trash) sur VPS et tour ; CLI réel non vérifié.

- T1b r1 Terra 219997f2 (archivé) : SHIPS, aucun finding ; trash-cli 0.24.5.26 sur VPS et tour (`trash FILE...`,
  chemin absolu donc sûr) ; local_gate sans protocole asynchrone (pas de course) ; tests rejoués verts.
- T5 r2 (Haiku c5620f50, archivé) : 638db27a, 5aa257a3 ; test-pre-review 83/83, format-selection 20, pre-review 0
  (MASKING n'exerce pas de vraie unité : branche tools/ seule). Mutants corps/generic/separate détectés. Mesure
  (snapshot libs/ @86640c81 traité « tout ajouté ») : 371 .ads/.adb sous libs/*/src (le 919 de r1 incluait
  tests/exemples) ; 80 signalés (79 sans mode explicite dont 43 corps, 31 specs ; 1 indéterminé = instanciation
  aclida-cli-identities.ads:38) ; 18 ajouts depuis 2026-10-01 échoueraient. Findings r1 : generic NON reproduit,
  pragmas multiples / separate / sous-programme / RC CONFIRMED et corrigés ; + `private with` corrigé. Non
  testés : `reader failed`, header + section. Point ouvert : instanciation de bibliothèque → « indéterminé »
  FAIL.
- T5 r2 Terra eef8f9dc (archivé) : DO NOT SHIP (refus T5 = 2 → escalade Sonnet 5.5 neuf). P1 : instanciation
  précédée d'un pragma de configuration SPARK_Mode classée undetermined (pre_review.sh:548 sort avant cfg :569) ;
  l'aspect SPARK_Mode est illégal sur une instanciation (SPARK UG) → accepter cfg, sans cfg reste undetermined.
  F1-F3 confirmés corrigés ; 5 unités réelles OK.
- T2 (Haiku a81ab7ea, archivé) : e40d7a88 (prove_findings.sh partagé), 2e012be6, cb9a1611 ; test-prove-tools 63
  (+14), prove-cold 97, pre-review 0 ; mutant détecté (5 cas). Écarts : --unit/--subp d'un fichier non possédé
  par la crate et `--unit -- --clean` passent de RC 0 à 1 ; --changed non testé de bout en bout ;
  docs/guide/how-to/prove-incrementally.md muet sur le RC (→ T6).
- T2 r1 Terra 18595dd3 (archivé) : DO NOT SHIP (refus T2 = 1). P1 : « all proved » sans analyse (prove.sh:866,:901 :
  `prove.sh common -- --clean` → « all proved: common » ; --changed tests seuls → « all proved: none »). P2 :
  --changed sans test de bout en bout (test_prove_tools.sh:572). Reste confirmé.
- T5 r3 (Sonnet c49a9a29, archivé) : 75575486 ; instanciation + cfg On → PASS, Off → chemin Off, sans →
  undetermined avec forme attendue ; reader failed + header/section testés ; test-pre-review 96, pre-review 0 ;
  mutant cfg ignoré → 8 échecs.
- T5 r3 Terra dd9bdcb1 (archivé) : DO NOT SHIP (refus T5 = 3, dont 1 Sonnet → r4 Sonnet neuf, dernière tentative
  Sonnet). P1 : `pragma SPARK_Mode => On;` (non Ada) accepté avant une instanciation (pre_review.sh:447) ;
  orchestrateur : contournement théorique (le build refuse), corrigé quand même. P2 : cas manquants (chaîne, pragma
  après l'instanciation, .adb, private package is new).
- T2 r2 (Haiku 6f851784, archivé) : 1287eb45 ; ANALYSED_CRATES, « no analysis: clean only | no Ada source
  changed », RC inchangés ; test-prove-tools 74, prove-cold 97, pre-review 0 ; mutant détecté (U14). F1
  CONFIRMED ; F2 : cas (1) ajouté, (2)(3) déjà corrects → non-régression.
- T2 r2 Terra 026d7789 (archivé) : SHIPS, aucun finding ; cas mixte accepté ; prove-tools 74, prove-cold 97.
- T5 r4 (Sonnet 47b22a91, archivé) : c5db7383 ; pragma SPARK_Mode lu sous `;`, `(On);`, `(Off);` seulement (cfg et
  tête de section ; aspect `=> On` inchangé) ; pragma cfg invalide collant ; test-pre-review 110, pre-review 0 ;
  mutant `=>` détecté (4 cas). .adb : extension sans effet.
- T5 r4 Terra daa695cc (archivé) : DO NOT SHIP (refus 4) : P1 `with SPARK_Mode (On)` accepté (:460) ; P1 second
  pragma invalide après un mode valide ignoré (:591, :595). 110/110.
- O-Tool-9 (consensus Terra 434d4005, archivé ; accepté par le parent = règle humaine 2026-12-14, échelle
  épuisée + revue bornée) : GNAT 16.1.0 rejette (a) `with SPARK_Mode (On)` « missing "is" », (b)/(c) second pragma
  `=> On` « missing "(" », (d) `pragma SPARK_Mode => On;` « missing "(" » → aucun chemin vers main ni masquage de
  preuve → P3 (backlog). Règle de sévérité du lecteur : P0/P1 = forme acceptée par GNAT qui neutralise la preuve
  ou contourne la convention ; P2 = faux blocage sur code compilable ; P3 = code non compilable. T5 accepté.
- Parent : créneau tour quand T3, T4, T6 acceptés ET ligne VPS (étapes rapides + coverage + ci-local-fast) verte
  sur la branche rebasée.
- T3 (Haiku 31fbb0f8, archivé) : 23dd018e, a395e20c ; requête `step:NAME=v[:NAME=v]`, ARGNAME `BASE,
  PRE_REVIEW_ALLOW` ; virgule → espaces (pre_review lit une liste espacée) ; ligne `waiver:` ; .meta `command=` ;
  `unset PRE_REVIEW_ALLOW` dans les runners ; local .rc sur INT/TERM/HUP, `lost` signalé (non compté dans le RC) ;
  remote --resume réutilise seulement si même commit ET même commande (command_b64) ; tests local 98, remote 215
  ×2, run-detached, prove-cold 97, pre-review 0. Écarts : petits-enfants non signés ; étape lourde (exec flock)
  garde le verrou jusqu'à sa fin, non testé ; pas de run réel avec dérogation.
- Parent (attention T3) : `lost` local doit faire échouer le run (aligné sur remote) sauf argument contraire de la
  revue 4bbd14ce ; SIGINT sur étape lourde qui garde le verrou : corriger ou au moins documenter dans T6.
- T4 (Haiku 939e3b72, archivé) : c93bc3e1 (--release explicite, une racine par appel, message `<crate> (<mode>)
  build failed`), 38e6b50f (étape build-all-crates avant test-cli, test-build-all-crates 11 checks, ordre mis à
  jour) ; local 98, remote 217, pre-review 0 ; mutant détecté. ci.yml inchangé (même script ; passe release CI
  désormais vraiment release). À confirmer sur VPS : siblings matérialisés sur le slug.
- T3 r1 Terra 4bbd14ce (archivé) : DO NOT SHIP (refus T3 = 1). P1 local_gate.sh:211 `flock … bash -c` sans -F :
  le signal tue flock, l'étape lourde survit (RC 130/143 écrit, chevauchement possible) ; P1 remote_gate.sh:368,391
  commande seulement en base64 dans .runner/.meta (dérogation illisible) ; P2 course fin d'étape/signal
  (local_gate.sh:295,304) ; P2 tests : étape lourde signée, HUP, .runner/.meta distants. Injection : OK. Pas
  d'argument contre `lost` = échec → appliqué au r2 (parent).
- T6 (Haiku e4f713c8, archivé) : 7ea2948c (engine/workflow/runner.md + renvois README/dev.md ×2), 7f2ac487 (guide
  prove-unit), 3c57e67c (AGENTS.md 5 puces) ; check-workflow 0, pre-review 0. Écarts : local-gate n'a pas de
  --resume ; flow ne réutilise pas de VC (PROOF_CACHE=off n'en écrit pas) mais réutilise obj/gnatprove ; doc
  `lost` non compté → à réaligner au T3 r2 ; verrou après SIGINT formulé « may keep ».
- T4 r1 Terra 9cf45100 (archivé) : SHIPS. P2 doc : build_all_crates.sh:37 et AGENTS.md:242 annoncent RC 1 pour
  toute erreur, la normalisation (:75) propage le RC d'alr → passe doc. P2 CLAUDE.md:98 (non versionné) sans
  build-all-crates ni étapes style → action humaine post-merge.
- T6 r1 Terra 812cf4cb (archivé) : DO NOT SHIP (refus T6 = 1). P1 : doc dit `gmake prove-unit` RC 1 ; make rend 2
  (Makefile:315, prove.sh:83) ; prove-incrementally.md:63, tasks/prove.md:47, AGENTS.md:287.
- T3 r2 (Haiku 7eeceaea, archivé) : f30e8816, 34b103f4 ; run_detached.py relaie au groupe (killpg), attend le
  groupe vide, SIGKILL après RUN_DETACHED_GRACE_SECONDS=10 ; flock -F (local + remote) ; handler installé avant
  lancement (bash ignorait SIGINT hérité) ; finish_step unique ; `lost` → exit 1 ; remote `command=` en clair ;
  local 136 ×2, remote 221 ×2, run-detached, prove-cold 97, pre-review 0, check-workflow 0. Mutants détectés sauf
  `-F` (masqué par le relais de groupe). Limites : descendant en setsid non atteint ; branche drain_group
  (survivant après SIGKILL) non testée.
- T6 r2 (Haiku 9892269e, archivé) : 0dd8fbba (prove.sh --unit 1 / gmake prove-unit 2 ; build_all_crates : 14
  builds → 1 + message, normalisation → RC d'alr) ; revue Terra 383649c7 (archivé) SHIPS, aucun finding.
- T3 r2 Terra 54fcc25b (archivé) : SHIPS. P2 local_gate.sh:325 hook LOCAL_GATE_TEST_SIGNAL_AFTER_REAP actif hors
  test si la variable est héritée → second opt-in ; P3 runner.md:92 `<BRANCH>` au lieu du slug ; P3 AGENTS.md:286
  avertir de l'effet du SIGKILL (10 s) sur les intermédiaires gprbuild/gnatprove. → sous-lot P (nettoyage).
- Parent : cas réel U5b (client remote_gate mort après « launched prove », agent 1 h sur sleep/cat) → F4 doc
  runner.md § WAIT (kill -0 du client, lecture des .rc hôte, --resume) ; cause plausible au backlog.
- P (Haiku 8193b343, archivé) : de3f76bb (hooks de test seulement avec LOCAL_GATE_TEST_HOOKS=1 / équivalent
  run_detached, test hook ignoré sans opt-in), eca41883 (slug local, avertissement SIGKILL), 3359e70a (F4 : PID du
  client relu dans le run id de réservation `run=<epoch>-<pid>-<rand>` remote_gate.sh:595,:831 ; kill -0 ; ssh .rc/
  head=/.pid ; `gmake remote-gate REMOTE_ARGS="--resume …"` Makefile:263 ; local : flock -n "$S/.lock", relancer
  seulement les étapes sans .rc). check-workflow 0, pre-review 0. Non vérifié : commandes ssh sur un vrai hôte.
- P r1 Terra 74f743e5 (archivé) : SHIPS ; P2 borne anti-réutilisation de PID ; P3 flock absent. Déconseille le
  lancement détaché (consigne parent) : règle gmake seul + allowlist setsid ; run_detached attend son enfant.
  Parent : consigne RETIRÉE, A + C (backlog). P r2 (Haiku 3b14ea4d, archivé) : 4eddd425 runner.md seul (kill -0 +
  ps args, borne 30 × 20 s liée à REMOTE_GATE_RESERVE_TTL, flock gardé par command -v) ; check-workflow 0,
  pre-review 0.
- P r2 Terra 2d80fcb6 (archivé) : SHIPS ; P2 runner.md:151 ssh sans ConnectTimeout → ajouté par l'orchestrateur
  (une option, doc) après la ligne VPS.
- V (runner Haiku e9f938fc, archivé) : VPS heziode@paseo-agents, 14/14 RC 0, head 18d8c21c18c4 ; vérifié par
  l'orchestrateur (ssh : 14 .rc = 0, 14 .meta head=18d8c21c18c4311f…). build-all-crates 316 s, coverage 89,79 %
  ≥ 87,34 %, pre-review PASS, ci-local-fast PASS 2053 s, aucune dérogation. Incident : client coupé 3 fois par
  ctx_shell (~110 s), 2 reprises --resume, puis 3e reprise lancée en tâche de fond Bash (écart au gabarit
  § DO NOT) → preuve que § WAIT seul est coûteux ; renforce la piste backlog C. Run U5b concurrent sur l'hôte
  (verrou lourd partagé, normal).
- Clôture (parent : créneau tour, gel 65432074, ci-local-fast re-run VPS, pas de tâche de fond) : tour c919076a
  21/21 RC 0 ; VPS a1362b78 ci-local-fast RC 0 (écart : `timeout 95/90`) ; tour fcd76226 prove froid réel (archive
  8 sources, moves.txt complet) + prove-diff ×7 RC 0 ; tout vérifié par ssh (rc, head=65432074, archive, clone
  partagé intact). report.md « prêt à merger ».

## Prochaine action
Rapport final au parent ; attendre la décision de merge (humaine). Aucun agent en vol.


## Agents en vol

## Prochaine action
Recevoir le rapport d'exploration → plan.md en sous-lots → avis aveugle Astra → rapport parent.
