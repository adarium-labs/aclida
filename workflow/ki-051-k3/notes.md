# ki-051-k3 — notes

Lot KI-051 K3 (PLAN.md § K3, workflow/ki-051-root-ownership/PLAN.md l. 116-136) : Root_Command `limited private`,
Initialize / Destroy (ADR-0044 § 1), Is_Live / Is_Reclaimed / Identity ; la racine possède l'arène (K2) et le store
de bindings ; store legacy séparé ; grep ratchet des noms legacy ; leak protocol 500 cycles.

- Base : main `9e089926` (= origin/main, lot 3b mergé)
- Worktree : `/home/heziode/.paseo/worktrees/2sulhz1d/ki051-k3` (workspace wks_dcfb3b40e7d639b8)
- Branche : `feat/ki-051-k3-limited-root`
- Parent : agent `f11b8c10-a373-497d-bbb0-5f52db897d2f` (serveur `srv_tKppX7rQUaTw`), messages notifyOnFinish=false
- Ouverture : 2027-01-01
- Écart plan/réalité connu : PLAN.md antérieur à ADR-0045 → mentions de backends (vss, wide_wide_string, colonne bk)
  obsolètes (O-1).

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


## Ajustements lot 3b (2027-01-01, brief parent)

q. Règles 1-46 + a-p ci-dessus restent en vigueur (U7 → lot 3b) ; pas de règles 47-50.
r. Tout NOUVEAU type ou sous-programme public non prévu par le plan ou une ADR → question humaine AVANT le commit.
s. Builds locaux : `flock /tmp/aclida-heavy.lock alr build -- -s -m -m2 -j2` ; `env -u COLORFGBG` (setsid bloqué par
   lean-ctx). Closing : tour pc-amd-wsl si revenue (injoignable 2027-01-01 00h), sinon VPS paseo-agents ;
   ci-local-fast VPS.
t. Aucune ré-introduction de String_Type / anystrings / Ada.Strings.Unbounded. ADR-0046 règle 4 : tout nouveau site
   Assume/Annotate/budget/Assertion_Policy = humain.
u. Ratchets (preuve, couverture) et dérogation pre-review MASKING = humain, diff exact soumis avant commit.
v. L'orchestrateur ne merge ni ne pousse sur main ; rapport READY-TO-MERGE au parent.


## Ajustements K3 (2027-01-01, brief parent)

w. Règles 1-46 + a-v ci-dessus restent en vigueur (lot 3b → K3).
x. Relecteurs : codex/gpt-5.6-terra INDISPONIBLE → codex/gpt-6.1-terra (auto-review, medium) petits deltas ;
   codex/gpt-6.2-astra (high) revues de sous-lot et repli ; packets découpés par fichier.
y. Codeurs : Haiku 5.5 par défaut ; Sonnet 5.5 d'emblée pour le cœur K3 (Root_Command limited, arène, bindings) et la
   preuve difficile. ≤ 2 sous-agents vivants ; git push interdit aux codeurs.
z. Nouveau SPARK_Mode Off (ex. corps d'Invoke) = vérifier ADR-0046 règle 4 / boundaries ; tout nouveau site = humain.
aa. CONOPS (retrait dérogation leaf 1.4) = humain : diff exact soumis avant commit.
ab. Frameworks de référence : /home/heziode/workspaces/aclida-next/existing/frameworks/.

## § Inventaire

Agent 5fac172b (Sonnet, lecture seule, 2027-01-01, archivé). Faits clés :
- K2 sur main : `Aclida.CLI.Argument_Arena` (Arena limited private, Is_Valid/Is_Reclaimed/View/Identity/Count/
  Capacity/Open/Insert/Clear, Slot_Reference, Owns(Decl_View), Extends) et `Aclida.CLI.Identities` (Issue,
  Last_Issued, NO_IDENTITY), SPARK On, 0 non prouvé ; rien câblé dans la racine.
- `Root_Command` = `tagged private` (root_command.ads:130), record :2928 ; `New_Root_Command` = `new` + affectation
  composant par composant (adb:1693-1741). Paquetage sans SPARK_Mode de niveau paquetage ; `-internal` Off.
- Copies/affectations de Root_Command à réécrire pour `limited` : **0** (libs, tests, examples, docgen : tout passe
  par Root_Command_Access). Risque : composants non limités — compilation.
- Handlers : `Execution_Engine.Handlers` borné (execution.ads:137) ; store legacy = `Custom_Args_Record`
  (root_command.ads:2795). Pas d'Abstract_Binding. B-CB-1 = Handler_Handle.Callbacks.Invoke (Off) ;
  registre Off = docs/proof/boundaries.md (B-CB-1, B-CB-2).
- ADR-0046 « 69 sites » = Assertion_Policy, pas des Off → règle 4 sans objet pour Invoke ; un corps Off nouveau =
  entrée boundaries.md (humain).
- Baseline cli.txt : aucune entrée root_command (paquetage non analysé).
- Grep ratchet (mots entiers, .ads/.adb ; cli/src | tests/src | examples | docgen) : Root_Command_Access 463 | 1481 |
  42 | 2 ; New_Root_Command 7 | 391 | 29 | 1 ; Argument_Access 1026 | 1732 | 160 | 1 ; Flag_Access 54 | 306 | 81 |
  1 ; Command_Id 656 | 714 | 58 | 0. (§ 5.1 = tableau de sites ; liste des noms SYNTHESIS:418, PLAN:277.)
- mallinfo2 lié seulement dans spikes/ki-051-k1-measure/src/ki_051_k1_measure.adb:30-46.
- Exigences : IDs cités existent ; cibles renumérotées (hlr_1_cli_commands.10 libre ; llr_1_cmd après .79 ;
  llr_4_... après .7). Dérogation leaf 1.4 = requirements/trace_waivers.yaml:5-11 (conops.md:76 inchangé).
  `llr_1_cmd_backlog.5` (Destroy) hors liste K3 alors que Destroy livré en K3.
- Écarts plan : colonne bk / « standard et vss » (O-1) ; spikes/ki-051-ownership/measure supprimé (68d80725) ;
  known-issues.md:31 « K2–K8 pending » périmé ; SYNTHESIS:74 String_Type.

## § Position orchestrateur (écrite AVANT l'avis Codex, 2027-01-01)

P1. `limited private` coût quasi nul côté usages (0 copie) ; le coût réel = Destroy complet (tout ce que le record
    possède, adb 11k lignes) prouvé par le leak protocol (égalité uordblks 10 vs 500).
P2. Abstract_Binding : en K3 aucun Bind (K4) → un store toujours vide = code non couvert (check-coverage rouge) et
    corps Invoke Off sans appelant. Position : différer store + classe fermée en K4 (avec Bind), O-n ; aucune entrée
    boundaries.md en K3 ; Destroy libère les bindings à partir de K4.
P3. Invariant Legacy_Count = 0 or else Arena_Count = 0 : en K3 aucune insertion publique dans l'arène (déclarations
    K4) → structurellement vrai ; fonctions privées (partie privée / -internal), vérifiées par test, pas d'API
    publique nouvelle.
P4. Nouvelle racine en K3 = objet `aliased` Initialize'd ; les API existantes (Root_Command_Access) s'y appliquent via
    'Access dans les tests (hooks/middleware/handlers sur legacy ET nouvelle racine dans une suite). Destroy total
    (ADR § 1.3), ne libère jamais les objets de l'appelant (§ 1.4) ; le leak test libère ses propres Argument_Access
    ou n'utilise que des déclarations possédées par la racine.
P5. llr_1_cmd_backlog.5 (Destroy) : le déplacer aussi en K3, puisque Destroy + leak protocol y sont livrés ; sinon
    garder la liste du plan. (à trancher avec Codex)
P6. Sous-lots : A1 (Sonnet) spec+corps Initialize/Is_Live/Is_Reclaimed/Identity/limited + tests cycle de vie ;
    A2 (Sonnet, même chaîne) Destroy complet + leak protocol (binding mallinfo2 côté tests) + suite callbacks sur les
    deux racines ; C (Haiku) exigences + trace_waivers (diff soumis à l'humain) + docs (known-issues chiffres, STATUS,
    CHANGELOG) + compteurs ratchet au rapport. Séquentiel (un écrivain).
P7. Estimation : 2,5-3 j ; gates ≈ 3 `gmake test` locaux (~1 h chacun) + closing VPS (~3,5 h) + ci-local-fast (~1,25 h).

## § Décisions (O-n)

- O-1 : PLAN.md § K3 mentionne des backends (vss, wide_wide_string, colonne bk) : obsolète depuis ADR-0045, un seul
  modèle UTF-8, aucune matrice.
- Avis Codex aveugle : agent 9d83a5f0 (codex/gpt-6.2-astra high, 2027-01-01, archivé). Accord sur le fond.
- O-2 (consensus, décidé 2027-01-01 sur consigne du parent : pas humain ; listé au rapport de merge) : le store de bindings (classe fermée Abstract_Binding,
  store, corps Invoke Off) est différé en K4 avec son premier utilisateur Bind. Raison : store toujours vide en K3,
  donc invérifiable et non couvert ; l'entrée B-CB-1 de boundaries.md est amendée en K4. L'architecture de l'ADR-0044
  § 6 reste inchangée.
- O-3 (consensus) : l'invariant des stores séparés est privé. Une fonction d'expression privée sur la représentation
  (`Custom_Args.Count` et `Argument_Arena.Count (Root.Arena)`) est portée par un contrat privé (Type_Invariant ou
  Post des mutateurs internes). Pas de compteur public. Le mode de construction (legacy par New_Root_Command, owned
  par Initialize) fixe quel store peut recevoir la première entrée.
- O-4 (consensus) : la nouvelle racine de la suite de callbacks est `aliased` au niveau bibliothèque dans un paquet
  de test, et passe aux API existantes par 'Access. La vue reste `tagged limited private`. Le leak protocol réutilise
  la même racine sur 500 cycles (Initialize, même main + mêmes sous-commandes, Destroy) avec mesure juste après
  Destroy, et documente que l'arène reste vide (Open n'alloue rien avant Insert) ; à refaire en K4 avec arguments et
  bindings.
- O-5 (consensus, décidé 2027-01-01 sur consigne du parent : pas humain ; listé au rapport de merge) : Destroy est total (ADR § 1.3) et s'applique aussi à une
  racine legacy. Une racine legacy active (New_Root_Command) a Is_Live=True et Is_Reclaimed=False ; Destroy libère
  ce que la racine possède, détache sans libérer les objets de l'appelant (§ 1.4) et laisse False/True. L'objet
  alloué par `new` reste alloué. Cela lit la phrase du plan « Destroy seulement pour les nouvelles racines » comme
  « seules les nouvelles racines sont récupérées en pratique ».
- O-6 (Codex, position P5 révisée) : llr_1_cmd_backlog.5 (Destroy) reste au backlog. Il exige la libération des
  arbres de règles (K5) et sera promu quand toute sa portée sera vérifiée.
- O-7 (Codex) : Command_Handle (privé) et Owns (Root, Command_Handle) (public, exécutable : identité et présence dans
  le registre des commandes) sont avancés en K3, parce qu'Initialize (ADR § 1.2) a `Main : out Command_Handle` et
  `Post => Owns (Root, Main)`. Ils sont prévus par ADR-0044 § 4, donc ce n'est pas une API non prévue.
  Initialize prend `Name : UTF_8_String` (ADR-0045).
- O-9 (planification) : fix S1 r1 (F1-F4) fusionné dans S2 (même code : Destroy) ; le leak protocol passe de S3 en S2
  (oracle de la complétude de Destroy) ; S3 = suite callbacks legacy + nouvelle racine et chiffres de fuite dans
  known-issues. Revue r2 = delta S1 + S2.
- O-10 (orchestrateur, planification) : le détachement de Current_Root par Destroy est exécuté par les tests (Run puis
  Destroy) mais sa valeur n'est pas observée : aucune API publique de test n'est ajoutée (option B = API non prévue),
  et Current_Root est supprimé en K4 (ADR-0044 § 6.6).
- O-11 : un Run fait croître le tas de 2 à 8 Ko par paliers sur quelques centaines d'appels, puis la croissance se
  stabilise (cause non identifiée ; Initialize+Destroy seuls sont exactement plats sur 1000 cycles). Le protocole
  § 5.3 exclut Run. S3 l'écrit dans known-issues § KI-051 ; le leak protocol de K4 (avec Run) devra le refaire.
- O-12 (orchestrateur ; fait vérifié, le relecteur S3 le revérifie à l'aveugle) : Root_Command n'a aucune API
  d'enregistrement de middleware (Register_Middleware / Register_Global_Middleware n'existent que sur un
  Execution_Engine autonome, aclida-cli-execution.ads:278,288). La suite K3 exerce hooks et handlers sur les deux
  racines ; le middleware sur racine arrive en K4 (ADR-0044 § 6.7). Aucune API publique ajoutée.
- O-13 (consensus Astra + orchestrateur) : le Post public d'Initialize est renforcé par la progression de l'émetteur
  (Last_Issued = Last_Issued'Old + 1), cohérente avec ADR-0044 § 2.2 (Post d'Issue) ; contrat d'un sous-programme déjà
  prévu, pas d'API nouvelle ; la preuve du corps reste en K8.
- O-8 : le paquet de mesure `spikes/ki-051-ownership/measure` cité par le plan a été supprimé (68d80725) ; le leak
  protocol est un test AUnit ou un programme de test (binding mallinfo2 côté tests, modèle
  spikes/ki-051-k1-measure).

## § Tâches en vol
- S1 : agent 8855bf80 (Sonnet 5.5, archivé) → commit 5fe1f6f1 ; gate codeur : builds lib/tests/examples RC 0, tests 3531/3531, pre-review RC 0. Revue r1 : agent ea5df076 (Astra high, archivé) DO NOT SHIP : F1 P2 en-tête mono-tâche (llr_1_cmd_backlog.3), F2 P2 doc Is_Reclaimed « suffit pour Initialize » faux à MAX_IDENTITY, F3 P2 Destroy modifie une racine fraîche (styles), F4 P1 traducteur actif I18n et Current_Root survivent à Destroy. **Refus S1 : 1.**
- S2 (+ fix S1 r1 + leak protocol) : agent 3bf7a6d5 (Sonnet 5.5, archivé) → 562e7d99 + 0429e062 ; gate codeur : builds
  RC 0, tests 3539/3539 (rc 0), pre-review RC 0 ; F1-F4 CONFIRMED ; uordblks cycle 10 = cycle 500 = 533937600
  (Test_Leak_Protocol : Initialize, main, 2 sous-commandes avec alias et descriptions, traducteur, Generate_Help,
  Destroy) ; Test_Builtin_Arguments_Freed (avec Run) 533939648 après les vies 50 et 350, tolérance 32 Ko.
- Revue r2 (S1 fix + S2) : agent 1b614894 (Astra high, archivé). Les 4 findings de S1 sont FIXED → **S1 close
  (refus 1)**. Nouveaux findings S2 : F1 P1 diagnostics du dernier Run (Point_At sur un flag libéré) non vidés par
  Destroy ; F2 P1 I18n.Activate public direct après Generate_Help(A) : Destroy(A) désactive le traducteur de
  l'application (Seam_Owner) ; F3 P1 import mallinfo2 inconditionnel dans le binaire AUnit → pas de link macOS ;
  F4 P2 doc Get_Help_Flag/Get_Version_Flag « never freed » ; F5 P3 test builtins n'exerce pas les 2 args shortcut.
  **Refus S2 : 1.**
- Fix S2 r1 : agent 22bfea25 (Sonnet 5.5, archivé) → 38c6f3f2, a682654b, 8baebbb3 ; F1-F5 CONFIRMED ; tests 3541/3541
  rc 0, pre-review RC 0 ; nouvelle unité privée Aclida.CLI.Seam_Installer (SPARK On) ; mesure du tas par shim C
  (glibc ≥ 2.33 mesure, sinon tests « NOT MEASURED », non vérifié localement) ; tolérance builtins 4096 o ;
  uordblks 10 = 500 = 533938016.
- Revue S2 r2 : agent d3a8e2bc (Astra high, archivé) **SHIPS** ; old F1-F5 FIXED ; N1 P3 tag K3 manquant
  (llr_1_cmd_backlog.3 sur Test_Direct_Activate_Takes_Over_Seam), N2 P3 doc des 2 imports C → faits en S3.
  **S2 close (refus 1).**
- S3 : agent 910a07d0 (Haiku 5.5, archivé) → 178ec25e, fd3a03d7, 9052e670, 9d272fef ; tests 3545 (rc 0), pre-review
  RC 0 ; uordblks 10 = 500 = 533942048 (remesuré) ; builtins vie 50 = 350 = 533943680. Middleware non exercé (O-12).
- Revue S3 r1 : agent a2842b26 (Terra 6.1, archivé) DO NOT SHIP : F1 P1 aclida_root_callbacks_tests.adb:239, la vie 2
  ré-enregistre les handlers avant tout Run, donc un handler de la vie 1 conservé par erreur serait masqué.
  MIDDLEWARE non atteignable confirmé (O-12 validé par consensus). **Refus S3 : 1.**
- Fix S3 r1 : agent 5c0726f1 (Haiku, archivé) → e3d3421d ; tests 3545 rc 0 ; mutation détectée (l. 249). Revue S3 r2 :
  agent 5bded94d (Terra 6.1, archivé) **SHIPS** ; old-F1 FIXED ; N1 P2 commentaire l. 243 (« serve » de la vie 1) → S4.
  **S3 close (refus 1).**
- S4 : agent fe85e4d0 (Sonnet, archivé) → e03cad8a, 7d0b5360, 873bd384 ; waiver préparé non commité ; STATUS.md retiré
  du périmètre (règle road-to-1.0.0 : orchestrateur seul, au merge).
- Revue S4 r1 : agent c7372c89 (Astra, archivé) DO NOT SHIP : F1 P1 retrait de `proof` sur 4 LLR promus alors que la
  couche PROOF lit des Post tagués ; F2 P2 renumérotation du backlog contraire à PLAN.md:46-51 (clés retired) ;
  F3 P2 notes de succession llr_4 fausses. **Refus S4 : 1.**
- A-K3-1 (humain, 2027-01-01) : retrait du waiver CONOPS 1.4 approuvé tel que soumis → commit bf7037c6 (orchestrateur) ;
  `gmake signoff` reste humain, hors lot.
- A-K3-2 (humain, 2027-01-01) : retrait temporaire de `proof` accepté (test seul + meta.decision, preuve au lot de preuve
  de libs/cli), sauf P1 d'Astra. Appliqué seulement à llr_4_handler_captured_arg_access.9 (épuisement = Pre seulement,
  aucun Post) ; les autres gardent `proof` avec Post tagués (F1).
- Fix S4 r1 : agent 9ae76091 (Sonnet, archivé) → 2128a532, 6fa0bc51, 81ee4f27, b4f2ac89, 537ce974 (F1-F3 CONFIRMED ;
  clés retired ; Post tagués : llr_1_cmd.80 ← Initialize.Post (non prouvé, KI-039), llr_4.8 ← Generic_Identities.Issue,
  llr_4.10 ← Argument_Arena.Open/Clear) ; agent 567afafc (Haiku, archivé) → e565cb58, 8da42003 (llr_4.9 test seul,
  A-K3-2). validate-reqs, trace-check, pre-review RC 0.
- Grep ratchet (vérifié orchestrateur, git diff main..HEAD -- libs/cli/src) : New_Root_Command 7 → 15 = +8 commentaires
  de doc ; Flag_Access 54 → 55 = instanciation Free_Flag_Object (Destroy libère les flags built-in) ; aucun usage legacy
  nouveau en production. Compteurs de fin = baseline.
- Revue S4 r2 : agent 22b751ec (Astra, archivé) DO NOT SHIP : old F2/F3 FIXED ; old F1 NOT FIXED via N1 P1 (Post
  d'Initialize sans fraîcheur : Last_Issued = Last_Issued'Old + 1 manque) ; N2 P2 ADR-0044:281 « seven » → six ;
  N3 P2 llr_1_cmd_backlog.yaml:143 bindings « Planned K3 » → note K4. Tag Post hors SPARK jugé conforme.
  **Refus S4 : 2 → escalade Opus 5.5 neuf.**
- Fix S4 r2 : agent 45886202 (Opus 5.5, archivé) → 02d93bcb, e90839b5, 5d595e66 ; N1-N3 CONFIRMED ; Post d'Initialize =
  progression en premier opérande (RM 6.1.1(27)) ; builds debug + release RC 0, tests 3545/3545 rc 0, reqs, trace,
  pre-review RC 0.
- Revue S4 r3 : agent 2fadce09 (Astra, archivé) **SHIPS**, aucun finding. **S4 close (refus 2, escalade Opus).**
- STATUS.md : section K3 écrite par l'orchestrateur avant le closing (pour qu'elle soit dans le commit testé).
- Closing 1 (runner 807163ab, Haiku, archivé) sur e045a675, VPS (tour : ssh RC 255 timeout) : run ddac9113…
  state=failed, 5/26 rouges : prove 1 (cli : 72 findings) ; prove-diff-cli 1 (7 NEW : 3× Root_Command'Class not
  allowed in SPARK, primitive calls in Default_Initial_Condition ; 3× access to incomplete type Root_Command_Access
  required in SPARK ; 1× Seam_Installer.Installer_State needs to be a constituent of some state abstraction) ; flow 1
  (mêmes 7) ; coverage 2 (root_command.ads non-exempted violations 0 → 1) ; pot 1 (DRIFT, références de lignes
  root_command.adb). Fast run 00c632d4… state=failed : ci-local-fast 2 (job « SPARK flow baseline »), coverage 2.
  Disque VPS 46 %. → sous-lot S5 (fix closing, Opus).
- S5 : agent f35bc849 (Opus 5.5 high, archivé) → ede065f6 (Seam_Installer : état de corps caché, sans Abstract_State),
  f92b3937 (invariant écrit dans l'aspect Type_Invariant, fonction Stores_Are_Separate supprimée : décision SCO
  inatteignable), 162f8df8 (pot). Preuve ciblée à froid : seam_installer flow + prove 0 finding ; root_command.ads
  flow + prove NEW 2 (ligne 140, Q-S5-1). check-coverage 3 fichiers : 0 violation. Tests 3545/3545, examples, pot
  --check, reqs, trace, pre-review RC 0.
- Q-S5-1 (humain, à poser) : GNATprove 16.1 refuse un DIC qui appelle des primitives d'un type tagué (« not yet
  supported ») → Root_Command'Class et Root_Command_Access hors SPARK (6 findings). Options codeur : A non tagué
  (lettre ADR-0044 § 1.1 ; profil public Register_Builtin_Shortcut_Command : Self devient `aliased in out` ; Free des
  tests ; api-command.md:28 ; et Type_Invariant + DIC sur non tagué = 2 nouvelles erreurs → invariant O-3 à déplacer) ;
  B tagué sans DIC (ADR à amender) ; C baseline (ratchet).
- Position orchestrateur Q-S5-1 (écrite AVANT l'avis Codex) : A. Le caractère tagué n'est utilisé nulle part (0
  dérivation, 0 'Class hors Root_Command_Access, tests/examples verts à l'essai), A suit l'ADR mot pour mot, le seul
  coût public est `aliased` sur un paramètre (les appelants passent déjà un objet aliased ou un .all). Pour
  l'invariant O-3 : le différer en K4 avec les insertions dans l'arène (il est vide de sens en K3 : aucune insertion
  publique) plutôt que des Post sur les mutateurs legacy publics (contrats publics nouveaux). O-4 (« garder tagged
  limited private », Astra) est démenti par l'outil.
- A-K3-3 (humain, 2027-01-01, après deux analyses « vision 1.0 » : q-s5-1-vision-opus.md, q-s5-1-vision-astra.md) :
  Root_Command `limited private` NON tagué (lettre ADR-0044 § 1.1) ; Root_Command_Access = `access all Root_Command`.
  O-4 (« garder tagged ») est remplacé.
- A-K3-4 (humain) : amendement ADR-0044 § 1.1 bis approuvé sur le principe (texte proposé en fin de
  q-s5-1-vision-opus.md) ; corriger docs/guide/reference/api-command.md:27-28 ; texte EXACT soumis à l'humain avant
  commit.
- A-K3-5 (humain) : A1-b : nouvelle fonction publique Has_Shortcut_Command_Capacity (Root : Root_Command) (forme
  1.0), la surcharge par accès délègue jusqu'en K8 ; Self → Root sur Register_Builtin_Shortcut_Command ; surcharge
  objet de Remaining_Builtin_Reserve seulement si la Pre l'exige (= 2e fonction publique : le signaler au parent).
- A-K3-6 (humain) : A2-a : invariant des stores séparés retiré de Type_Invariant, aucun contrat de remplacement en K3 ;
  consigne K4 écrite (côté legacy : Pre Identity (Root.all) = NO_IDENTITY sur les insertions legacy, ou contrainte
  documentée jusqu'en K8) ; le trou est démontré par aclida_root_lifecycle_tests.adb:557 (racine Initialize passée à
  l'API legacy). O-3 est remplacé.
- S6 : agent 982a3667 (Opus 5.5 high, archivé) → 25306931, 347025c5, c269b042, 4863be96 (Argument_Arena.Is_Valid :
  test de slot écrit en ligne au lieu de Slot_Fits, rejet GNATprove d'un DIC client ; sens inchangé, preuve arène à
  froid 0), 7e0c73b7 (pot), 2d843bdc (format). Preuve à froid root_command / seam_installer / argument_arena flow +
  prove 0 ; flow cli complet + prove-diff : aucun NEW ; check-coverage : aucune violation nouvelle (root_command.adb
  186 vs 190) ; tests 3544/3544 (Test_Stores_Are_Separate retiré avec l'invariant). Pas de 2e fonction publique.
  ADR 1.1 bis non commité.
- Revue S6 r1 : agent be937344 (Astra, archivé) DO NOT SHIP : F1 P1 Has_Shortcut_Command_Capacity (objet) lit Root_Id
  sur une racine déclarée/détruite (Pre de Get_Command violée) ; F2 P2 raison ADR 1.1 bis inexacte (le Type_Invariant
  posait problème combiné au DIC sur le type non tagué) ; F3 P2 « cannot be derived » (CHANGELOG:11, ads:136, ADR)
  faux en Ada : dérivation non supportée par l'API, pas d'extension ni de vue de classe. Texte ADR proposé par Astra
  (1.1 bis + § 8) retenu : /tmp/k3-s6/adr-text.md. **Refus S6 : 1.**
- O-14 (orchestrateur, règle SPARK way du projet : Pre plutôt que garde) : F1 corrigé par `Pre => Is_Live (Root)` sur
  la forme objet de Has_Shortcut_Command_Capacity (la surcharge par accès : `Root /= null and then Is_Live (Root.all)`)
  et Is_Live en tête de la Pre de Register_Builtin_Shortcut_Command, pas par un court-circuit False.
- Fix S6 r1 : agent b48c4a5e (Sonnet, archivé) → c8981f71, 9f5b1cea, 4899dfa9, b0876855 ; preuve à froid root_command
  flow + prove 0 ; tests 3545/3545 (avant le commit de format) ; check-coverage partiel (crate cli seul) 195 vs 190 :
  à trancher au gate limité ; ADR réécrit avec le texte d'Astra, non commité, soumis à l'humain (A-K3-4).
- Revue S6 r2 : agent 67ceb2ef (Astra, archivé) **SHIPS** ; old F1-F3 FIXED ; N1 P3 (le test accepte toute
  Assertion_Error ; pas de cas négatif des surcharges par accès) : note. **S6 close (refus 1).**
- Gate limité (leçon parent) : runner 5b2d6e50 (Haiku, archivé), VPS, HEAD fca6ed71 : run 0dd55304… prove 0 (2624 s),
  prove-diff-cli 0, flow 0, pot 0, coverage lost (Terminated pendant des timeouts SSH) ; relance coverage seul run
  075e24f3… state=ok gate_rc=0 (3515 s). → les 5 verts.
- A-K3-4 (humain) : texte exact de l'amendement ADR-0044 (1.1 bis + § 8) approuvé, lignes coupées à 120 colonnes (mots
  identiques au texte soumis, vérifié par comparaison mot à mot) → commit orchestrateur. O-14 signalé à l'humain, non
  contesté. Closing 2 lancé.
- STATUS.md corrigé (d9fea4ae : racine non taguée, pas de contrat de séparation en K3).
- Closing 2 (runner 1793d123, Haiku, archivé) sur d9fea4ae, VPS (tour ssh 255) : run a90cb2aa… state=ok gate_rc=0,
  26/26 RC 0 ; fast run efdb675e… state=ok (ci-local-fast 0, coverage 0). Disque VPS 57 %.
  → READY-TO-MERGE (report.md).
- Leçon (parent, 2027-01-01) : K4+ : flow et prove-unit à froid des unités touchées dans le GATE de chaque sous-lot
  SPARK, et un remote-gate limité (prove-diff-cli, flow, coverage, pot) avant tout closing complet.

## § Verdicts / refus

## § Pièges
- Run state modifié non commité pendant qu'un codeur travaille → pre-review TREE rouge : commiter notes/plan AVANT de
  lancer un codeur.
- Binaire de tests à lancer depuis libs/cli/tests (goldens en chemin relatif).

## § HANDOFF

État au 2027-01-01 (HEAD fd01d912) : S1-S4 SHIPS ; S5 (fix closing 1) livré, reste Q-S5-1 (6 findings
root_command.ads:140, DIC sur type tagué). Q-S5-1 SUSPENDUE par le parent : l'humain veut un choix aligné sur la
vision 1.0 (notation préfixée, API cible K4-K8, lot 2b, ADR-0047) ; deux analyses lecture seule lancées par le parent
(Opus baa54f7a, Astra cbc30379 ; sorties /tmp/k3-q-s5-1/). Ne rien lancer sur Q-S5-1 avant la réponse du parent.
Ensuite : codeur (Opus) de l'option retenue → revue Astra → remote-gate limité (prove-diff-cli, flow, coverage, pot)
→ closing 2 complet VPS + fast VPS → report.md + READY-TO-MERGE. Q-S5-1 répondue (A-K3-3..6) ; S6 SHIPS ; closing 2 vert ; READY-TO-MERGE envoyé au parent ; aucun agent vivant.
