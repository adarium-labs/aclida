# utf8-u7 — notes

Lot U7 (ADR-0045, `workflow/utf8-string-type/migration-plan.md`) : clôture de la migration UTF-8 (retrait d'anystrings,
uxstrings et vss_text des manifestes et de siblings.txt, docs, fermeture des KI obsolètes, amendement d'ADR-0046,
ratchet groupé preuve+couverture, clôture complète).

- Base : main `6aeac540`
- Worktree : `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u7`
- Branche : `feat/utf8-u7-closing`
- Orchestrateur U7 : agent `e36ddaa2-5ba9-4583-873b-d86d644dc074` (titre « Orchestrateur U7 clôture migration UTF-8 »)
- Parent : agent `e0a31529-8c5e-418b-9133-ae9f5ff1e8b9` (serveur `srv_tKppX7rQUaTw`)
- Date d'ouverture : 2026-12-31

## Règles permanentes (recopiées de workflow/utf8-u5e/notes.md l. 27-149, U5e → U7 ; brief U5e 2026-12-27 gardé comme provenance)

Numérotation reprise telle quelle de la source (ordre de la source conservé). Source : 43 règles numérotées présentes
(1 à 31 et 35 à 46). Les numéros 32 à 34 sont dans la section « Coordination lot outillage TG » de la même source
(hors de ce bloc, non recopiés). Les numéros 47 à 50 n'existent dans aucun fichier du dépôt ; non inventés.

1. Délégation : avis Codex À L'AVEUGLE AVANT toute décision non purement de planification (forme d'API, contrat,
   interdit, test, classification), même « application d'un précédent » (Astra `codex/gpt-6.2-astra` thinking high
   pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification/atteignabilité), problème
   donné sans options ni recommandation. Avis identique au mien → je décide sans question, en O-U7-n (verdict + faits),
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
24. (HUMAIN, accord permanent A-P-Repr, 2026-12-23, lots U5c/U5e) Une précondition publique de REPRÉSENTABILITÉ
    (borne de longueur qui exclut un débordement à l'exécution) se décide par consensus orchestrateur + Codex
    aveugle, SANS question humaine, à trois conditions : aucun appelant réel touché, un test, cas listé au rapport
    de merge (§ décisions sans l'humain). Tout autre changement de contrat public reste une question humaine.
    (Q-U5e-P4-2 n'en relève pas : c'est une exception à l'AoRTE / un contrat de capacité, pas une Pre locale.)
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
29. (brief U7) Builds locaux `flock /tmp/aclida-heavy.lock` -j2 ; preuve = prove + prove-diff de la crate entière au
    VPS ; check-coverage au VPS à la fin de CHAQUE sous-lot qui touche du code ; remote-gate DETACH=1 sur la BRANCHE
    poussée ; `env -u COLORFGBG`, détaché du TTY ; VPS partagé avec le lot outillage (un job lourd à la fois).
30. (brief U7) SPARK way : ni raise, ni clamp, ni garde inatteignable, ni Assume/Annotate/budget/Assertion_Policy ;
    pièges UTF-8 : accumulateur `UTF_8_String := ""` à longueur figée, fonction à effets en partie déclarative,
    Unbounded_String interdit même en test.
35. (A-U5e-5) Patron Callback_Text privé + Value par paquet pour les `out` texte des frontières de callbacks E2 :
    accord permanent, à recopier dans le packet E2 ; tout autre forme = question.
36. (A-U5e-7.2) Record public à composants texte → type privé + lecteurs `<Champ>_Of` (+ `Make_…` si des clients
    construisent) : accord permanent ; à recopier dans les packets E3–E5/R ; autre forme = question.
37. (parent 2026-12-27, écart E2b) Chaque packet codeur dit : « tout type/sous-programme public non couvert par une
    décision citée (A-U5e-n, O-U5e-n, accord permanent) → STOP avant commit, rapport ». Mon packet E2b disait « STOP,
    QUESTION » mais pas « avant commit » explicitement pour la partie 1 : formulation à durcir.
38. (A-U5e-11.2) Tableau public de String_Type → Aclida.Containers.String_Vectors.Vector (entrée ou résultat), type
    tableau supprimé : accord permanent, au rapport.
39. (A-U5e-11.3) Record à texte rendu privé, élément d'un vecteur formel du même paquet → paquet imbriqué visible
    portant le type (patron A-U5e-8.1), noms conservés : accord permanent, au rapport. Hors 35/36/38/39 : question.
40. (parent, DÉLÉGATION HUMAINE nuit 2026-12-27 → retour humain) Questions humaines (API publique non prévue, contrat
    public, LLR/HLR) tranchées par consensus : ma position écrite + Astra aveugle + accord parent → « A-U7-n (délégué,
    consensus) ». Divergence → attend le réveil, j'avance sur le reste. Restent humains : merge/push, baselines,
    exemptions, PRE_REVIEW_ALLOW, CONOPS/ADR, suppressions sur hôtes. Rapport § « décisions déléguées de nuit ».
41. (leçon E3 r1) Chaque packet codeur exige : ne jamais retirer un `SPARK_Mode` d'unité existant ; avant commit,
    `git diff -U0 | grep -n "SPARK_Mode\|^[-+]package body\|^[-+]package "` sur les fichiers modifiés et justifier toute ligne.
42. (leçon E2 VPS) Toute pose de SPARK_Mode (KI-052) se vérifie par `gnatprove --mode=check` sur l'unité
    (légalité seulement, sous flock) AVANT commit ; la compilation GNAT ne suffit pas. (parent) Limité à la crate
    concernée, `--mode=check` uniquement, jamais de preuve locale ; si > 15 min en local → VPS. Disque VPS ≥ 85 % →
    prévenir le parent (78 % le 2026-12-28).
43. (parent 2026-12-28) Plus AUCUN run VPS sur fix/utf8-u5e-e1-proof ni fix/utf8-u5e-e3-review. Disque VPS ≥ 88 %
    avant le réveil humain → suspendre mes runs VPS et prévenir le parent (aucune suppression). Slug
    fix-utf8-u5e-e1-proof (5,7 Go) + worktree hôte (3,0 Go) : suppression après cherry-pick, accord humain demandé
    par le parent.
44. (écart E-U5e-3) Chaque packet codeur/runner dit : « git push INTERDIT (vers origin comme ailleurs) ; seul
    `gmake remote-gate` pousse vers l'hôte ».
45. (parent 2026-12-28) Délégation de nuit TERMINÉE : questions de nouveau à l'humain via le parent. Escalade
    E5b : 4e refus → Opus 5.5 (dernier essai) puis parent.
46. (parent 2026-12-28) Tout appelant hors libs/cli/src qu'une traduction directe d'API casse (docgen, tools, exemples) est
    adapté au minimum compile-only dans U5e, commits séparés, listés au rapport ; la migration de fond reste à U6.
31. (brief U7) Pas de branche-repère avec worktree VPS sans la signaler ; disque VPS > 85 % → prévenir le parent ;
    rien ne se supprime sur les hôtes sans accord humain (sauf corbeille > 85 %).

## Ajustements U7 (2026-12-31, brief parent)

a. Relecteurs : codex/gpt-5.6-terra INDISPONIBLE (remplace Terra des règles 1 et 3) ; codex/gpt-6.1-terra pour
   petits deltas ; codex/gpt-6.2-astra (thinking high) pour revues de sous-lot et repli dès qu'une revue Terra revient
   tronquée ; packets de revue découpés par fichier ; relecteur neuf à chaque round ; seuls P0/P1 comptent comme refus.
b. Avis Codex AVEUGLE avant toute décision non purement de planification, position de l'orchestrateur écrite AVANT ;
   accord → décision O-n loguée et listée au rapport ; divergence → parent.
c. Codeur Haiku 5.5 neuf par tâche (charger Serena MCP), Sonnet 5.5 d'emblée pour preuve difficile ; escalade 2 refus
   → Sonnet → 2 refus → Opus → parent ; ≤ 2 sous-agents vivants ; un seul écrivain par worktree ; l'orchestrateur ne
   code pas ; git push interdit aux codeurs (seul le runner pousse la branche pour remote-gate).
d. Nouveau type/sous-programme public non prévu → question au parent avant commit.
e. Builds locaux sous `flock /tmp/aclida-heavy.lock` avec ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2" ; `gmake test`
   complet via ctx_shell timeout_ms 3600000 au premier plan, RC dans un fichier .rc ; pas de preuve locale ;
   remote-gate DETACH=1 sur la BRANCHE poussée, jamais sur un hash ; setsid + env -u COLORFGBG ; gate closing de
   préférence sur la tour pc-amd@pc-amd-wsl, ci-local-fast sur le VPS heziode@paseo-agents.
f. SPARK way : aucun code défensif, aucun Assume/Annotate/budget/Assertion_Policy nouvelle ; AoRTE ; collections non
   bornées + Pre ; jamais Ada.Strings.Unbounded.
g. Commits Conventional, `git commit -s`, aucun Co-Authored-By/trailer IA, aucun `!`/BREAKING CHANGE.
h. Hôtes partagés : rien ne se supprime sans accord humain (sauf corbeille > 85 %) ; disque > 85 % → prévenir le parent.
i. Messages au parent via send_agent_prompt notifyOnFinish=false ; agent muet → .rc, git log, ps, puis message ; pas de
   handoff à 120k ; remplacement vers ~800k via § HANDOFF de notes.md.
j. Questions humaines via parent : français, autoportantes, avec avis Codex dans les options.
k. Parent seul juge : merge et push origin, baselines/exemptions/PRE_REVIEW_ALLOW, API publique non prévue, CONOPS et
   nouvelle ADR, fait démenti, divergence orch/Codex, suppressions sur hôtes partagés. Ratchet groupé preuve+couverture :
   diff exact soumis au parent AVANT commit.
l. Règles 32-34 de U5e (coordination TG) : TG mergé, 32-33 caduques ; 34 garde son effet (ratchet KI-052 : tout fichier
   libs/*/src ajouté déclare son SPARK_Mode). Correction (parent 2026-12-31) : les « règles 47-50 » du brief n'existent
   pas (numérotation erronée, U5e s'arrête à 46) ; leurs équivalents réels = ajouts de workflow/utf8-u5f/notes.md
   l. 37-45, recopiés en m-o.
m. (parent 2026-12-30) Relecteur `codex/gpt-6.1-terra`, mode `auto-review`, thinking `medium` ; revue commit par commit
   si le diff est gros ; repli `codex/gpt-6.2-astra` high si la revue revient incomplète.
n. (orchestrateur U5f-1) Builds locaux `ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2"` sous flock (Makefile fixe gprbuild
   `-j0` ; OOM gnat1 sinon). `check-client` peut encore OOM : le relancer seul.
o. (parent 2026-12-30) Gates distants (preuve, couverture, closing) : préférer la tour
   `REMOTE_ARGS="pc-amd@pc-amd-wsl <branche> <étapes>"` (DETACH=1 / remote-gate-wait) ; un job lourd par machine ;
   collision → l'un prend le VPS, prévenir le parent.
p. (parent 2026-12-31) `engine/ada_tracer` reste sur GNAT 15.1.2 (`ALIRE_TOOLCHAIN_TRACER`), `tools/i18n_extract` sur
   15.2.1 : tout changement de leur manifeste/lock se vérifie par un build avec CETTE toolchain (+ job CI correspondant
   dans closing / ci-local-fast). Sort des spikes = consensus Codex, listé au rapport.

## § Inventaire (Haiku 146a7edd, 2026-12-31, HEAD 6aeac540)
- Manifests: `libs/cli/alire.toml:44,54`; `engine/ada_tracer/alire.toml:38` vss_text (no source uses it);
  `spikes/ki-051-ownership{,-2}/alire.toml:11,16` + `.gpr` `with "anystrings"`; docgen lacks `aclida_terminal`
  (transitive, comment l.17-18); `tools/ci/siblings.txt:32,40`, `Makefile:160`, `.github/workflows/ci.yml:3-12`.
  No tracked alire.lock. anystring brought uxstrings + vss_text; termicap brings sparklib.
- No Ada `with` of anystrings/UXStrings/VSS. 8 `String_Types` mentions (incl. code: `tools/i18n_extract/src/
  i18n_extract-walk.adb:121`, fixture `tools/check_client_no_ada2022.sh:153`); 43 comment lines cite anystring/uxstring/vss.
- Grep gates: `workflow/utf8-u5f/check_no_anystrings.sh` (docgen exclusion l.19,47), `workflow/utf8-u6/grep-gate.sh`
  exceptions l.12-18.
- KI-001/004/037/046 (`docs/known-issues.md`) fixed, all backend-bound, none marked obsolete. ADR-0045 l.76 false
  until U7-1; interop page (l.436-438) missing. ADR-0006/0018 already superseded. 62 local `pragma Assertion_Policy`.
- `tools/coverage_baseline.json:80` docgen-errors still 20. docgen test count: AGENTS 310, S3 report 314, 316
  Register_Routine occurrences (to measure).

## § Décisions (O-n)
Positions orchestrateur écrites AVANT l'avis Codex aveugle (2026-12-31) :
- O-1 spikes `ki-051-ownership{,-2}` : `git rm` les deux spikes (preuve conservée dans l'historique ; pointer le commit
  dans la doc KI-051) plutôt que les porter en UTF-8 ; ils ne compileraient plus sans le sibling anystring.
- O-2 `engine/ada_tracer` vss_text : retirer (aucune source ne l'utilise), build du tracer en gate.
- O-3 i18n_extract matcher `String_Types.To_String_Type` : retirer la branche morte si aucun source ne produit plus ce
  motif ; sinon backlog K6. Codeur vérifie.
- O-4 check no-anystrings permanent : `tools/ci/check_no_anystrings.sh` sans exception docgen, appelé par `tools/
  pre_review.sh` (catégorie existante ou nouvelle) ; pas de nouvelle étape dans gate_steps.
- O-5 docs historiques (docs/tech-specs, docs/requirements .sdoc, CHANGELOG entrées passées, ADR superseded) : intacts
  (lignée) ; seuls les docs actifs changent.
- O-6 docgen déclare `aclida_terminal` explicitement (il l'utilise directement).

Avis Codex aveugle (Astra 6.2 high, 8a3c3af9, 2026-12-31) → décisions :
- O-1 DÉCIDÉ (accord) : `git rm` des deux spikes ki-051 ; la synthèse KI-051 cite le dernier commit qui les contient.
- O-2 DÉCIDÉ (position révisée sur fait) : on GARDE `vss_text = "=26.2.0"` dans `engine/ada_tracer/alire.toml:38` —
  il verrouille la solution du traceur (`prettier_ada` 26.0.0 dépend de vss_text) ; le retirer laisse VSS dans la
  clôture et ouvre une dérive ; migration-plan.md:144 range ce point au traceur, hors U7. Le traceur n'est pas une
  crate distribuée : ADR-0045 l.76 vise la clôture des libs.
- O-3 DÉCIDÉ (accord) : retirer le cas `String_Types.To_String_Type` de `tools/i18n_extract/src/i18n_extract-walk.adb`
  (l.62,109,121,135) et du `.ads:20` ; les appels retombent dans `Not_Static`. Build avec GNAT 15.2.1 (règle p).
- O-4 DÉCIDÉ (position révisée : argument transitif) : contrôle de la clôture RÉSOLUE dans l'étape existante
  `build-all-crates` (`tools/ci/build_all_crates.sh`) : échec si `anystrings`, `uxstrings` ou `vss_text` apparaît dans
  la solution d'une crate distribuée (libs/*). Pas de grep global permanent (il frapperait les exemples d'interop).
  Les scripts workflow/utf8-u5f et utf8-u6 restent comme preuve historique.
- O-5 DÉCIDÉ (accord) : docs historiques intacts (tech-specs, .sdoc lineage, CHANGELOG passé, ADR superseded).
- O-6 DÉCIDÉ (accord) : docgen déclare `aclida_terminal` (depends-on + pin + `with` GPR).

## § Tâches en vol

## § Verdicts / refus

## § Pièges

## § HANDOFF

### Journal
- 2026-12-31 U7-1 oracle-passed : Haiku 2bef7087, commits d4bbc712 68d80725 03d12b8d 862848e2 ; gates RC 0 (build,
  build_all_crates, gmake test 3476 cli / 316 docgen / 208 style / 111 reflow / 56 terminal / 179 common, check-client,
  pre-review 22/0) ; revue Terra 6.1 e5690b9c SHIPS r1, 0 refus. Orchestrateur a vérifié le matcher sur la sortie
  réelle d'alr (avant retrait). Écarts : setsid bloqué par l'allowlist lean-ctx (flock + env -u COLORFGBG seuls) ;
  sibling vss_text retiré (aucun pin path ; tracer via registre) ; fixture check_client corrigé ici (862848e2).
- Restes notés pour U7-3 : CONTRIBUTING.md:50, use-aclida-in-a-crate.md:33,59 (vss_text sibling), ci.yml:9-12 remotes.
- 2026-12-31 U7-2 code livré : Haiku 46ef2570, 4c7aef73..64dd2d9f (+ d8f2665c Q1/Q2) ; RC 0 extractor-build, pot
  --check, build, test (mêmes comptes que U7-1), pre-review. Revue en cours.
  Positions orchestrateur AVANT avis Codex :
  - O-7 (Q1) `scripts/check-string-types-text-io.sh` + étape `.github/workflows/ci.yml:294` : supprimer (vide depuis
    ADR-0045 ; la frontière d'encodage ADR-0019 reste gardée par `scripts/check-no-ada-text-io.sh`), en round de fix U7-2.
  - O-8 (Q2) preuve i18n_extract : accepter `regen_pot.sh --check` RC 0 + aucun appel `String_Types` dans les sources ;
    harnais de tests de l'extracteur au backlog.
  - O-7 DÉCIDÉ (accord Terra 6.1 36aa700d) = A1 ; O-8 DÉCIDÉ (accord) = A2. Backlog : harnais i18n_extract ; contrôle
    général de frontière d'encodage (Stream_IO, natifs).
- 2026-12-31 U7-2 oracle-passed : 4c7aef73..64dd2d9f + fix r1 7c193e13 5e5aed0f 6ae87fc0 (Haiku 8d9f047c) ; Astra
  99fab390 SHIPS r1 (4 P2, 3 P3 corrigés ; P2 engine/workflow/tasks → U7-3), Terra 6.1 803106fd SHIPS r2 (P3 ADR-0019:297
  → U7-5). 0 refus. RC 0 build/test-cli/pre-review (fichiers /tmp/u7-2f-*.rc vérifiés).
- 2026-12-31 U7-3 livré : Haiku 37f89cbf, ae9bc6a4..edb3685a (29 fichiers actifs) ; check-workflow/pre-review RC 0.
  Revue Astra 628b1e39 en cours (checklist requirements-changes.md:195).
- Parent 2026-12-31 : CLAUDE.md est gitignoré (.gitignore:44, overlay privé, seulement dans
  /home/heziode/workspaces/aclida-next/CLAUDE.md). Ne pas le modifier. report.md doit contenir § « Mises à jour
  CLAUDE.md (parent, après merge) » : lignes périmées + remplacement (siblings anystring/vss_text, compte de tests
  3,004 → 3476, « anystrings stays on standard until U7 », mentions backend wide/reflow vraies ou non). Tâche lecture
  seule à déléguer en U7-7.
- 2026-12-31 U7-3 revue r1 Astra 628b1e39 DO NOT SHIP (refus 1/2) : P1 docs/AGENTS.md:20 ; P1 ada-lessons-learned.md
  :224,324,385 ; P1 road-to-1.0.0.md:86,106-107 + STATUS.md:229 ; P2 ci-caching.md, « every crate » → libs/ (tracer),
  06-shell-completion.md:129, boundaries.md:40, 05-deployment-view.md (Docgen → Terminal) ; P3 run-ci-locally.md.
  Fix r1 → Haiku neuf (échelle : Sonnet seulement après 2 refus).
- 2026-12-31 U7-3 fix r1 Haiku 6907a009 → 35298f3a (F1-F9 fixés, RC 0 links/check-workflow/pre-review). Revue r2 Terra
  6.1 954e7f83 DO NOT SHIP (refus 2/2) : P1 docs/proof/boundaries.md:201 B-ARITY-1 « in force » mais contrat/preuve
  décrivent Split_Code_Points retiré (courant : Split_Octets) ; P2 :237 « moot » englobe à tort la preuve T3 du corps
  Boolean. ESCALADE annoncée : Sonnet 5.5 neuf (2 refus Haiku).
- 2026-12-31 U7-3 oracle-passed : Sonnet a5e1ed91 → 65169448 (B-ARITY-1 courant + History, B-BOOL-1, B-SLICE-1) ;
  Astra 1e4947ae SHIPS r3. Refus 2 (Haiku). Restes P2/P3 r3 (boundaries.md:201 « split proved » → « baseline sans
  check non prouvé » + tests ; :11 en-tête History ; :232 Slice aussi appelé par root_command 4810/7225/8914 ; :240
  lignes enumerations.adb:26, booleans.adb:13) + commentaire arity.ads:361-362 « every back end » → reportés en U7-5.
- Backlog : déclarations Off d'Arity sans entrée de registre (Natural_Image, Validate_Arity, Describe_Arity,
  Validate_Value_List, Parse_And_Validate) — antérieur à U7 ; défaut de format B-CB-2 « *Evidence* » collé.
- U7-4 : aucun crate d'exemple de guide n'existe ; exemples VSS/UXStrings compilés = dépendances dev. Avis Codex demandé.
  Position orchestrateur AVANT avis (O-9) : nouveau crate `docs/guide/examples/utf8_interop` (ou libs/cli/examples/
  utf8_interop) compilé+exécuté par une étape existante (e2e/examples) pour String Latin-1, Wide_Wide_String,
  Unbounded_String, Is_Well_Formed + constructeur vérifié ; VSS et UXStrings dans un 2e crate d'exemple optionnel
  tiré du registre Alire, construit par une étape existante ; anystrings : ligne non compilée (lib retirée), renvoi
  à sa doc. Ajout de dépendances dev → question parent si Codex ne confirme pas la justification ADR-0045 A4.
- 2026-12-31 U7-4 avis Codex Astra b0c6185c : un seul crate `libs/common/examples/utf8_interop/` (tests bbt, étape e2e
  existante tools/run_e2e.sh:72,107,129), comparateur tools/check_readme_example.sh + listes d'exclusion
  (tools/ci/paths_ignore.txt:16, ci.yml:118) ; VSS/UXStrings deps du seul exemple ; anystrings non compilé ; écart API
  Validate vs ADR-0045 l.430. O-9 révisé (accord, crate unique) ; Q1-Q3 U7-4 envoyées au parent (deps exemple,
  ligne anystrings, ADR-0045 constructeur) — EN ATTENTE.
- 2026-12-31 U7-5 livré : Haiku fb07d8ce (fermé par Paseo pendant le gate : OOM gnat1, relancé par message) ;
  854b8282 5c15895c 4f5ec5ab eb77ecf6 ; RC 0 build (alr build -- -s -m -m2 -j2 à la main), diff comment-only, liens,
  pre-review. KI-004, KI-037 clos obsolètes ; KI-001 laissé ouvert (Q3) ; KI-046 déjà clos. Brouillons :
  adr-0045-check.md (A-1..A-7), adr-0046-amendment-draft.md (+ note ADR-0019).
- PIÈGE : `gmake build` (Makefile:232) n'applique PAS ACLIDA_CI_BUILD_SWITCHES (alr build sans `--`) → gprbuild -j0 →
  OOM gnat1 possible. Dans les packets : `cd libs/cli && alr build -- -s -m -m2 -j2` sous flock après
  `gmake check-toolchain-libs`, ou cibles qui passent CI_GPRBUILD_SWITCHES. Outillage → backlog.
  Position orchestrateur AVANT avis Codex (O-10, Q3 KI-001) : (a) garder KI-001 ouvert (motif déclencheur toujours
  présent : array of Stored_String contrôlé, contournement -fno-tree-loop-vectorize actif aclida_cli.gpr:49) ;
  reproducer GNAT 16 aarch64 sur l'arbre UTF-8 = backlog, hors U7.
- 2026-12-31 U7-5 revue r1 Astra bc1f1706 DO NOT SHIP (refus 1/2) : P1 adr-0046-amendment-draft.md:25,37 forme (a)
  trop large (autorisation site par site ; A15 = Ghost => Ignore local ; règle U5e 17 ; noyau wtf8 Pre => Ignore à part,
  rationale aclida-utf_8_wtf8_kernel.ads:21-32 ; preuve B5 de la règle 2) ; P2 T9 pragmas dans corps de test
  (application par switches CLI) ; P2 note ADR-0019 : Stream_IO EST couvert par le motif, exemple = écritures natives ;
  P2 arity.ads:360 U+FFFD = chemin d'ingress texte ; P2 adr-0045-check lignes 17,24,26,36,44,60-62 ; P3 citations.
  KI-004/037/046 et boundaries.md validés.
  O-10 DÉCIDÉ (accord Astra) : KI-001 ouvert ; backlog lot reproducer GNAT 16.1 aarch64-Darwin (compilation release
  propre de l'unité avec/sans -fno-tree-loop-vectorize, réduction historique en témoin).
- 2026-12-31 U7-5 fix r1 Haiku aaa67b07 → fdaf8b73 5ace0a2c f2259c0c (RC 0) : 69 sites / 68 fichiers (multi-lignes), 13 A15,
  5 mixtes A15/OPEN, 2 A-U5b-10, 49 OPEN, 4 Pre => Ignore. Revue r2 Astra 7e1d1003 DO NOT SHIP (refus 2/2) : P1 règle 4
  renvoie à « § 3 » resté dans le brouillon + 4(c) contredit 4(b) ; P2 wrappers WTF-8 sans -gnata, « proof and/or
  tests » ; P2 A-2/A-3/A-9 phrases complètes ; P2 note ADR-0019 : exemption Float_IO ; P3 -gnatW8 compte.
  ESCALADE annoncée : Sonnet 5.5 neuf.
- 2026-12-31 U7-5 Sonnet 676efbed → c5e81ffa (Appendix A 69 lignes intégrée, remplacements exacts, § 4 questions FR ;
  RC 0). Revue r3 Astra f1b717c1 DO NOT SHIP (refus 3 ; 1er refus Sonnet) : P1 Q3 « précondition ghost seule » faux
  (Decoded_Length borne non ghost, Put_Step Offset < S'Length, aclida-utf_8_decoding.adb:88,112) ; P1 « retirer »
  doit être par (site, kind), pragma supprimé seulement à sa dernière association, coût selon build, combinaisons qui
  exigent du code (contrat actif → ghost ignoré, utf_16_walk.adb:15) ; P2 ADR-0019 « exactly two exception classes »
  (l.314) à marquer superseded ; P3 A-5/A-6 phrases complètes. Inventaire, citations, règle 2, ADR-0003 validés.
  Fix r3 → Sonnet neuf (échelle : Opus après 2 refus Sonnet).
- 2026-12-31 U7-5 Sonnet 82903042 → 224efb3e (RC 0). Revue r4 Astra 4f92bb90 DO NOT SHIP (refus 4 ; 2e refus Sonnet) :
  P1 N1/Q3 incomplets (Step_Written, Lemma_Step_Written conjoints ordinaires ; 3 lemmes du kernel .ads:86-94) ;
  P1 table de retrait fausse dans les deux sens (value_slices.adb:13 Loop_Invariant → Boundary_After ghost ignoré ;
  wtf8_steps.ads:30) ; P2 Q3 modèles importés (wtf8_encode.ads:28,66) ; P3 A-5 bornes.
  RE-PLANIFICATION (orchestrateur, planification pure) : la table exhaustive d'impact de retrait par (site, kind) est
  spéculative et source d'erreurs ; elle sort des brouillons. Les questions disent : tout retrait = lot dédié (code +
  preuve) dont l'analyse d'impact est faite dans ce lot. N1 garde l'analyse exacte des 4 sites Pre => Ignore seulement.
  ESCALADE annoncée : Opus 5.5 (dernière tentative), puis parent.
- 2026-12-31 U7-5 oracle-passed (brouillons) : Opus 360fd031 → 875b1376 (RC 0 gates 1-4) ; Astra 167cb2f3 SHIPS r5.
  Refus 4 (Haiku 2, Sonnet 2). P2 r5 « retirer les recommandations des questions » REJETÉ (règle projet : chaque
  question humaine porte une recommandation). P2 restants (Q4 renvoi au lot ultérieur ; Q1 compilation vs exécution)
  et P3 K5 (citer les 6 tests d'octets kernel.ads:89-94) : à appliquer avec l'application des ADR après accord parent.
  Paquet d'amendements ADR-0046/0019/0045 envoyé au parent.
- 2026-12-31 U7-4a (stdlib) Haiku 4c5d9a89 → 2b295c23 3fe4af21 32c848ab ; RC 0 build, run_e2e utf8_interop (5 OK),
  pre-review. Revue Astra 8cbaccf5 DO NOT SHIP (refus 1/2) : P1 push guide-only → `fast` sans e2e (tools/ci/ci_plan.sh:62
  FAST_JOBS) ; P2 blocs de sortie affichés non comparés aux attentes bbt ; P2 unbounded_round_trip.adb:40 test vacant ;
  P3 comparateur vacant si 0 paire. Fix → Haiku neuf.
- 2026-12-31 U7-4a oracle-passed : fix Haiku a3e56bbd → 0f8dc867 2e33ae47 7f617b30 (RC 0 test_ci_plan 44, build, e2e,
  mutations a/b RC 1, pre-review) ; Terra 6.1 f9afb390 SHIPS r2. Backlog : ci_plan.sh:261 push = dernier commit seul
  (préexistant) → utiliser la plage before/after ; push touchant libs/cli/src sans PR ne lance pas e2e ; allowlist
  lean-ctx bloque tools/check_guide_outputs.sh et les binaires d'exemple en direct.
- U7-6 : mesure preuve + couverture lancée sur la tour (runner) avant le closing final.
- 2026-12-31 U7-5b : ADR appliquées (A-U7-4) Haiku 3a49187c → d0c499e2 6a1eab4c cfe9f403 (RC 0 script/links/pre-review) ;
  Astra 70b1e65e SHIPS. P3 restants (à un commit docs avant closing) : ADR-0045:558 citer « § 4.1 Splitter grammar
  (A-U3w-1) » au lieu de l.360-371 ; ADR-0046:122,377-378 rubrique 4(e) « Follow-ups in later lots » + N2 « Q-A4 planifie
  le retrait et un rerun des tests libs/cli ».
- 2026-12-31 U7-6 mesure tour run 282ba2d7 (HEAD 45cc7c70) gate_rc 0 : preuve inchangée (common 8, style 8, cli 65,
  autres 0) ; couverture 87.34 → 91.25 %, 42 fichiers en baisse, aucune hausse ; candidat /tmp/u7-cov-candidate.json
  (diff /tmp/u7-cov-baseline.diff) soumis au parent — EN ATTENTE.
- 2026-12-31 U7-4b Haiku b9877ebc → 9d69d705 62cb469f : vss_text 26.2.0 + uxstrings 0.9.2+alpha-20260610 (UXS5) dans
  le seul manifeste utf8_interop, VSS compile sous GNAT 16 (pas de repli) ; RC 0 build/e2e/readme/pre-review ;
  mutations RC 1 ; contrôle de clôture libs/* propre. Revue en cours.
- 2026-12-31 U7-4 oracle-passed : U7-4b Terra 6.1 ab516a15 SHIPS (0 finding). Refus U7-4 total : 1.
- 2026-12-31 U7-7a docs : Haiku c0127aff → 5cbef973 74552af1 1518aab6 (report.md brouillon) ; Terra 6.1 3b041aa2 SHIPS. Attente décision ratchet couverture (parent).
- 2026-12-31 U7-7 closing : tour injoignable pendant coverage (run f1704f37…, failed gate_rc=3, ssh timeout ; réservation
  du slug restée sur la tour, rien supprimé). ci-local-fast VPS run 73bd26ce4f6941758e380e776ce737fb RC 0 (4905 s) sur
  f294e4d9. closing VPS run 6b920af423664bca8d454292b06b3294 sur f294e4d9 : 25/26 RC 0 ; pre-review RC 2 MASKING seul
  (tools/coverage_baseline.json = ratchet A-U7-5). Dérogation PRE_REVIEW_ALLOW=MASKING demandée au parent.
- 2026-12-31 U7-7 oracle-passed : pre-review waiver run d9f85cf04c1d4b589aa3c05b48774185 RC 0 sur f0f35905 ; report.md finalisé ; READY-TO-MERGE envoyé au parent.
