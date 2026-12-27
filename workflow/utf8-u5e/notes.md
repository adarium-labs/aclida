# utf8-u5e — notes de passation

Lot U5e (ADR-0045, `workflow/utf8-string-type/migration-plan.md` ligne U5e) : migration UTF-8 du reste de `libs/cli`
(root command, execution/hooks/middleware, environment/providers, arena/identities, types contraints, validation
effects, arity, prerequisites, suggestions, autres) ; backlog U5e des rapports U5c/U5d ; décision humaine C
(Make_Annotation privé) ; KI-052 (SPARK_Mode des fichiers touchés, commits séparés mesurés). Gate de merge : `closing`
complet (migration-plan : U5e fait partie des lots à closing) + prove-diff CRATE=cli NEW = 0 au VPS.

Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5e`, branche `feat/utf8-u5e-root-rest`, base main =
origin/main = `21c368d2`. Orchestrateur : agent 17df17ee (Opus 5.5). Parent : agent
`2ccd117a-0b0c-4bbe-9d4a-63a877b453f6` (serverId `srv_tKppX7rQUaTw`). `.proof-cache` copié ; obj/ non copié (common
et style se reprouvent d'abord).

## Périmètre (humain, ne se rouvre pas)
- Possédé : `libs/*/src` SAUF `libs/cli/src/aclida-cli-completion-shells-*` (exception humaine, lot outillage :
  espace initial Natural'Image) ; `libs/cli/tests/src` ; traces `requirements/`.
- INTERDIT (lot outillage groupé, branche chore/tooling-grouped, worktree tooling-grouped, en parallèle) : `tools/`,
  `Makefile`, `.github/`, `engine/`, `tools/gate_steps.txt`, manifestes et `.gpr` des crates de test et d'exemples,
  goldens e2e, backends completion-shells-*. L'outillage merge EN PREMIER ; rebase dessus avant la clôture.
- Premier sous-lot : décision C (2026-12-27) — Make_Annotation, Make_Env_Annotation, Make_Definition_Entry passent en
  partie privée d'Aclida.CLI.Help ; tests via la seam ; lecteurs publics. Aucune autre forme d'API à décider.
- KI-052 : SPARK_Mode des fichiers touchés, commits SÉPARÉS, mesurés (prove-diff) ; Aclida / Aclida.CLI seulement
  après mesure de l'effet hérité.
- Tour pc-amd-wsl éteinte : VPS paseo-agents (srv_o6Z0bY7MONr7) seul ; un seul job lourd par machine (partagé avec
  le lot outillage).

## Règles permanentes (recopiées de workflow/utf8-u5d/notes.md l. 33-115, U5d → U5e ; brief U5e 2026-12-27)
1. Délégation : avis Codex À L'AVEUGLE AVANT toute décision non purement de planification (forme d'API, contrat,
   interdit, test, classification), même « application d'un précédent » (Astra `codex/gpt-6.2-astra` thinking high
   pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification/atteignabilité), problème
   donné sans options ni recommandation. Avis identique au mien → je décide sans question, en O-U5e-n (verdict + faits),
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
29. (brief U5e) Builds locaux `flock /tmp/aclida-heavy.lock` -j2 ; preuve = prove + prove-diff de la crate entière au
    VPS ; check-coverage au VPS à la fin de CHAQUE sous-lot qui touche du code ; remote-gate DETACH=1 sur la BRANCHE
    poussée ; `env -u COLORFGBG`, détaché du TTY ; VPS partagé avec le lot outillage (un job lourd à la fois).
30. (brief U5e) SPARK way : ni raise, ni clamp, ni garde inatteignable, ni Assume/Annotate/budget/Assertion_Policy ;
    pièges UTF-8 : accumulateur `UTF_8_String := ""` à longueur figée, fonction à effets en partie déclarative,
    Unbounded_String interdit même en test.
31. (brief U5e) Pas de branche-repère avec worktree VPS sans la signaler ; disque VPS > 85 % → prévenir le parent ;
    rien ne se supprime sur les hôtes sans accord humain (sauf corbeille > 85 %).

## Journal
- 2026-12-27 : lancement. Lectures (CLAUDE.md, AGENTS.md, migration-plan, reports U5c/U5d, questions U5d fin,
  notes U5d règles, KI-052, handoff parent 2026-12-27, mémoire). Fichiers d'état créés. Inventaire délégué.

## Agents en vol
- Inventaire : fini (rapport ci-dessous).
- Astra 38372773 : fini, archivé (accord).
- Plan envoyé au parent 2026-12-27 (notifyOnFinish=false).
- Sous-lot C : codeur Haiku 9e9956dd-2d71-44ce-843f-d2492d40b41f (Paseo, srv_tKppX7rQUaTw), refus 0.

## Prochaine action
Après retour codeur C : vérifier preuve, éditer+commiter migration-plan.md (U5f), état U5e (commit docs), revue Terra C, puis E1.

## Inventaire (Explore, 21c368d2) — faits clés
- 699 refs hors completion-shells-* (28). root_command 278 (.adb 226/11 218 l., .ads 52), aucun SPARK_Mode unité.
- Conversion_Boundary.To_Wide : code_point_slice.adb:15, root_command.adb:7320, arity.adb:537,580,582,598,601.
- Tests : libs/cli/tests/src 645 `String_Type` + 1 431 `To_String_Type` ; 99/106 unités `with String_Types`
  (anystrings) ; identité locale `Aclida_UTF8_Test_Text.To_String_Type` (aclida_utf8_test_text.ads:36) dans 7 unités ;
  `String_Types.Text_IO` (help_encoding_tests:19), `.Environment` (i18n_tests:37). anystrings déclaré seulement dans
  libs/cli/alire.toml:44,54. reflow : 0 ref, pas de dépendance anystrings (U4 fait ; le « 91 » du brief ne se vérifie
  pas). docgen 7 refs → U6. Plan : principe 5 envoie les wraps à KI-051 K6, or K3–K8 commencent APRÈS U7 → migration
  des tests NON ASSIGNÉE avant U7 (les tests ne compileraient plus).
- Make_Annotation & co : aucune mention dans requirements/, docs/, examples/.

## Position Q-U5e-1 (tests vs U7, écrite AVANT l'avis Astra)
Hors plan → question humaine. Ma recommandation : un lot dédié « tests UTF-8 » entre U6 et U7 (après U5e qui
migre les dernières API) : remplacer `with String_Types` par un paquet de support de test local (identité
`To_String_Type`, variables en `UTF_8_String`/`Stored_String`), mécanique, ~106 unités, ~3 j. Alternatives : (b)
l'absorber dans U5e (gonfle un lot déjà L, retarde la clôture) ; (c) garder anystrings dépendance de test seulement
jusqu'à KI-051 K6 (contredit « hors de tout manifeste » d'U7 et ADR-0045 ; manifeste test = lot outillage). U5e
continue sans attendre : les éditions de tests nécessaires à la compilation restent dans chaque sous-lot.

## Avis Astra 38372773 (Q-U5e-1, aveugle, lu APRÈS ma position) — archivé
Verdict : non assigné avant U7. Recommande un lot test-only U5f après U5e, parallélisable avec U6, requis avant U7,
2–4 j ; retirer imports/usages anystrings des tests, enveloppes vers l'identité locale (suppression à K6), gate 0 ref
anystrings + suite verte. Accord avec ma position (variante : parallèle à U6). Question envoyée au parent (option A
recommandée). U5e n'en dépend pas.

## Coordination lot outillage TG (parent, 2026-12-27) — interdits supplémentaires
32. NE PAS toucher (TG5) libs/cli/tests/src/aclida_completion_tests.adb et aclida_completion_runtime_tests.adb (si
    indispensable : prévenir le parent d'abord) ; rebase dessus au sous-lot Z.
33. NE PAS toucher (TG7, retirés par TG) : libs/cli/probe/, scénario ACLIDA_CONVERSION_PROBE de libs/cli/aclida_cli.gpr,
    crate libs/cli/tests/probe_conversion_seam, docs/proof/boundaries.md:210.
34. TG1 : ratchet KI-052 (fichiers libs/*/src sans SPARK_Mode, mesuré à 21c368d2 ; un fichier corrigé passe) —
    compatible avec nos commits SPARK_Mode. TG3 : nouveau preset `fast` = ci-local-fast + coverage.
Ces règles 32-33 sont à recopier dans CHAQUE packet codeur.
