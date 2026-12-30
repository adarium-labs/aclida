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
    public, LLR/HLR) tranchées par consensus : ma position écrite + Astra aveugle + accord parent → « A-U5e-n (délégué,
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
31. (brief U5e) Pas de branche-repère avec worktree VPS sans la signaler ; disque VPS > 85 % → prévenir le parent ;
    rien ne se supprime sur les hôtes sans accord humain (sauf corbeille > 85 %).

## Journal
- 2026-12-27 : lancement. Lectures (CLAUDE.md, AGENTS.md, migration-plan, reports U5c/U5d, questions U5d fin,
  notes U5d règles, KI-052, handoff parent 2026-12-27, mémoire). Fichiers d'état créés. Inventaire délégué.

## Agents en vol
- C : commit aca84da4 (codeur 9e9956dd archivé ; build/test 3348/3348/trace/reqs RC 0). Make_Example reste public
  (constructeur vivant : Root_Command.Add_Example, root_command.adb:3433,10250) — hors décision C, pas de question.
  Revue Terra r1 247fd27b SHIPS (archivé). Runner 5e1e38e9 (archivé) : run 0887d839, 1a64196d, prove/prove-diff-cli/coverage RC 0 vérifiés par moi (ssh .rc+.meta). C ORACLE-PASSED. Disque VPS 52 %.
- E1 : b6baa2cd + 3f6be959 ; r2 SHIPS ; VPS 94b110ac 19 NEW → réparation Sonnet c568b411 (IDLE, worktree utf8-u5e-proof) : 1 NEW restant, round 3 bf981f2c prêt ; A-U5e-10.1/10.2 acceptés ; relancé en LOCAL (test de la Pre à la borne, build style, gmake test), puis round 3 VPS au feu vert parent. Vivants : E3 74e1c3a3 + preuve c568b411 = 2.
- E2 : e65feb1d..50bea18b. r1 DO NOT SHIP (test Raised_Text), r2 5c1fce41 DO NOT SHIP (tests non-ASCII des autres lecteurs : Outcome, Callback_Text ×5, Hook_Context covers none) → REFUS E2 = 2 → ESCALADE Sonnet d08eb469 (archivé) : bfbf679f, 7 tests non-ASCII (cli 3358). Terra r3 7be4a2a1 SHIPS (archivé). Run VPS E2 détaché cd0be5df11ab43cdb325c47761bc8f31 sur bfbf679f (runner 8c44c7f2 archivé ; à relire par un runner neuf : remote-gate-wait RUN=cd0be5df11ab43cdb325c47761bc8f31). VPS : clôture TG en cours → AUCUN nouveau run avant feu vert parent. Leçon : la règle « test non-ASCII par lecteur public » doit être DANS le packet codeur dès le départ.
- E3 : cac2deb2 274e2478 59076af1 55d70006 (codeur 74e1c3a3 archivé ; cli 3366 ; 0 String_Type arity/suggestions). Terra r1 4712c385 (archivé) DO NOT SHIP : P1-001 corps Arity sans SPARK_Mode (274e2478 a retiré `with SPARK_Mode`) ; P1-002 index à Positive'Last (code_point_slice, arity). REFUS E3 = 1. Fix Sonnet neuf, worktree utf8-u5e-e3fix, branche fix/utf8-u5e-e3-review (depuis 55d70006), à cherry-pick.
- E4 : f8ce2cab, d1a7704c (build seul) ; Haiku 634572a9 archivé (s’"’"’arrêtait à chaque étape). Décision orchestrateur : Types.Failure reste String_Type jusqu’"’"’en fin de lot (use String_Types sert aux enfants) → R7. Suite E4b : Sonnet neuf. Fix E3 Sonnet 47809187 archivé (d5605064 sur fix/utf8-u5e-e3-review)  ; A-U5e-14 → fix2 Sonnet a1dd239b-6695-4d2d-88e0-5b9b24fef06b (même worktree e3fix). Vivants : E4b 2958cf67 + fix2 = 2.
- Docs : 24b35698 (U5f dans migration-plan), 1a64196d (état U5e).
- Leçon : `gprbuild -j0` tué par OOM → packets avec ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2".

## Prochaine action
Retour E1 partiel → revue Terra ; réponses Q-U5e-2/3 → reprise Env_Reading. Runner C → C oracle-passed.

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

## Position Q-U5e-E1 (4 points du codeur E1 845f32d4, écrite AVANT l'avis Astra)
- Q1 `Environment.Env_Reading.Value` (champ public String_Type ; Stored_String privé inutilisable en spec publique) :
  PAS de discriminant avec défaut (`Length : Natural := 0` → objet mutable taille max → Storage_Error, précédent
  O-U5d-6). Préférence : discriminant SANS défaut (objets constants issus de `Read`), si les usages le permettent ;
  sinon type privé + lecteurs → nouveaux sous-programmes publics → question humaine.
- Q2 KI-052 Env_Diagnostics : On impossible (appelle I18n.Call_Sites et Diagnostics, specs Off) ; Off = décision
  humaine → ne rien poser, lister au rapport (famille Track 3). Pas de question.
- Q3 `Value_Vector` (value_providers, SPARK On) : `Aclida.Containers.String_Vectors.Vector` (O-U5b-3), sous
  réserve que ce soit SPARK-compatible ; pas de nouveau type.
- Q4 `Derive_Env_Name` To_Upper : majuscule ASCII seule sur octets (< 128), jamais Ada.Characters.Handling sur
  octets UTF-8 (casse les octets Latin-1 ≥ 16#E0#) ; réutiliser `Completion.Shells.Ascii_Text.Upper` en `with`
  (lecture seule, fichier du lot outillage) si public et SPARK, sinon helper local de corps.

## Avis Astra 7f9c033e (Q-U5e-E1, aveugle, lu APRÈS ma position) — archivé
- Q1 : discriminant SANS défaut `Env_Reading (Length : Natural)`, Value public ; Length 0 pour Unset/Empty/Oversized ;
  construit dans Reading_Of depuis Raw_Reading.Text. Accord sur la forme, mais type devenu indéfini = point de contrôle
  API humain → Q-U5e-2 (option A recommandée).
- Q2 : Astra = Off explicite spec+corps (profil renvoie Diagnostics.Diagnostic, type Off) ; moi = rien poser →
  DIVERGENCE + frontière Off humaine → Q-U5e-3.
- Q3 : Value_Vector/Command_Path déjà PRIVÉS (le codeur disait public) → stockage interne Stored_String, API
  inchangée. J'adopte (même principe O-U5b-3, fait corrigé) → O-U5e-2.
- Q4 : Case_Map Unicode complet exigé par llr_18_env_prefix_binding.yaml:81-87,102 (straße → STRASSE) ; mon ASCII
  seul était faux (exigence écrite) → O-U5e-3.

## Décisions
- O-U5e-1 : Make_Example reste public (constructeur vivant, Root_Command.Add_Example) — hors décision C.
- O-U5e-2 : Value_Vector/Command_Path privés, vecteur formel privé sur Stored_String (Astra 7f9c033e).
- O-U5e-3 : Derive_Env_Name via Aclida.UTF_8.Case_Mapping.Case_Map (llr_18 ; Astra 7f9c033e).
- A-U5e-2 (humain) : Env_Reading discriminant sans défaut → à envoyer au codeur E1 (file d'attente). Rapport : § API publique.
- A-U5e-3 (humain) : Env_Diagnostics sans SPARK_Mode → rapport § backlog Track 3 (famille Diagnostics/I18n).

## Position Q-U5e-E1b (4 points codeur E1, écrite AVANT l'avis Astra)
1. Test_Provider_Invalid_Octets_Repaired rouge : avec des profils UTF_8_String, un fournisseur ne peut plus livrer
   d'octets mal formés (prédicat) ; la réparation U+FFFD côté framework devient inatteignable. A (réparer dans le stub)
   ne teste plus le framework → rejeté. Préférence B : un fournisseur qui viole le contrat UTF-8 (prédicat levé dans
   son code, corps Off) est rapporté en callback-error par la frontière ; test réécrit en ce sens ; LLR qui exigeait
   la réparation des valeurs de fournisseur à ajuster (sous HLR existante → consensus ; si HLR/CONOPS → humain).
2. Suppression de l'instance publique `Environment.String_Type_Vectors` (seul Decode_Multi_Value l'utilisait,
   remplacée par Aclida.Containers.String_Vectors) : OK, précédent O-U5b-3 (Arguments.String_Type_Vectors supprimé).
3. Délimiteur de Decode `Character_Type` (anystrings) → `Character` : OK, traduction directe (retrait d'anystrings).
4. Nouveau test Test_Provider_Name_UTF_8_Value en `--@covers none` : préférable de tracer ; clause sous la HLR
   existante des fournisseurs/callbacks (consensus règle 28) si aucune clause existante ne couvre Try_Name.
- Parent (rappel E1b) : retrait de String_Type_Vectors public et type du délimiteur (si public) = API publique →
  couverts seulement si migration-plan/ADR les prévoit (citer la ligne), sinon question humaine même avec consensus.
  Réparation → callback-error : LLR sous HLR existante = consensus ; HLR/CONOPS = humain ; citer l'exigence.
  Regrouper en une question.

## Avis Astra afa5bfac (Q-U5e-E1b, aveugle, lu APRÈS ma position) — archivé
1. Retirer le test (callback-error déjà couvert :2132) ; LLR normatives déjà conformes (llr_20_shell:266,296 ;
   llr_8_parse:1225 .60 ; ADR-0045:274) ; chemin de réparation de liaison inatteignable (root_command.adb:6863-6891)
   à supprimer, garder contrôle de longueur ; addendum humain à A-U5b-6.2 → Q-U5e-6 point 1. Accord (moi : réécrire
   le test ; Astra : le retirer, car déjà couvert — j'adopte).
2. Retrait String_Type_Vectors : A-U5b-27 (décision ORCHESTRATEUR) l'avait déclaré temporaire → selon rappel parent,
   question humaine → Q-U5e-6 point 2.
3. `subtype Character_Type is Character` (anystrings standard string_types.ads:32) → aucun changement d'API ; défaut
   latent : comparaison octet du délimiteur non ASCII → tranche mal formée → comparer l'encodage complet. O-U5e-4.
4. `--@covers llr_20_shell.10` (clause Name : UTF_8_String) + màj TEST-GAP :283. O-U5e-5.
- O-U5e-4 : délimiteur Character + comparaison par encodage UTF-8 complet, test « aéb ».
- O-U5e-5 : Test_Provider_Name_UTF_8_Value → llr_20_shell.10.

## Fix E1 P1-001 (codeur E2 0c9a7fc8) — commit 3f6be959
Raw'Length+1 REFUTED (Pre) ; I+(Width-1), I+Width, I+1 à Positive'Last CONFIRMED ; correctif `Raw'Last - I`,
test tranche Positive'Last-2 .. Positive'Last (llr_20_shell.8). Gate sur arbre avec E2 partiel : RC 0, cli 3350.

## Position Q-U5e-E2 (composants texte de records publics, écrite AVANT l'avis Astra)
Execution_Result (Callback_Message, Error_Msg), Hook_Context_Entry (Key, Value), Callback_Outcome.Outcome
(Exception_Name, Exception_Message) : UTF_8_String non contraint impossible en composant. Hook_Context_Entry est
stocké dans un conteneur (élément défini requis) → discriminant exclu → type privé + lecteurs (nouveaux
sous-programmes publics → question humaine), sauf si le type n'est pas lu par les clients (alors le rendre privé
ou interne sans lecteur public). Execution_Result/Outcome : si objets non stockés, discriminants sans défaut possibles
(2 longueurs), mais lourd ; préférence globale : type privé + lecteurs `<Champ>_Of`, cohérent avec Help (U5d :
Text_Of…) et Callback_Text. Question humaine groupée dans tous les cas (A-U5e-5 ne couvre que les `out` texte).

## Avis Astra e106d8e8 (Q-U5e-E2, aveugle, lu APRÈS ma position) — archivé
Accord : 3 types privés + lecteurs. Execution_Result : privé, discriminant Status gardé, + Callback_Raised_Of,
Callback_Message_Of, Error_Message_Of en UTF-8. Hook_Context_Entry : privé défini (2 Stored_String), + Make_Entry,
Key_Of, Value_Of, paquet privé séparé (gel avant instanciation du vecteur). Outcome : privé, + Status_Of,
Exception_Name_Of, Exception_Message_Of ; octets d'exception réparés avant construction. Tous → humain : Q-U5e-7
envoyée (+ accord permanent demandé pour E3–E5/root_command). Codeur E2 : commit partiel indépendant autorisé.

## E2 avancement (codeur 0c9a7fc8) — commits e65feb1d (Callback_Text ×4, A-U5e-5), 1a95d9ff (Outcome privé),
e71e99e5 (Hook_Context_Entry privé) ; gates build + gmake test rc=0 (rapport) ; fichiers interdits : aucun (vérifié).
- Écart : e71e99e5 ajoute des UNITÉS PUBLIQUES `Aclida.CLI.Hook_Context_Impl` (+ `.Vectors`) — la décision
  A-U5e-7.1 prévoyait un « petit paquet privé technique » ; « Impl » = abréviation (anti-pattern).
- Bloquant : Execution_Result privé → GNAT « incorrect application of SPARK_Mode » sur Execute_Command
  (execution.ads:366 Off) ; WIP /tmp/u5e-execution-result-wip.patch ; non commité.
- Restent : middleware_chain.ads:87 Chain.Raised_Message (record → A-U5e-7.2 si public), hooks.adb messages I18n,
  KI-052 Hooks.

## Position Q-U5e-E2b (écrite AVANT l'avis Astra)
(a) Unité publique nouvelle non décidée + nom abrégé → question humaine. Préférence : pas d'unité « Impl » ; type
privé complété dans la partie privée de Hook_Types, vecteur instancié dans un enfant public au nom descriptif
(ex. `Hook_Types.Context_Vectors`) si le gel l'exige, alias conservés dans Hooks ; sinon unité privée si légal.
(b) Erreur SPARK_Mode : technique (probablement aspect SPARK_Mode d'un sous-programme Off dont le profil touche un
type désormais privé, ou incohérence spec/corps) → diagnostic Astra puis codeur Sonnet neuf (preuve/SPARK difficile).

## Avis Astra 05fe70b0 (Q-U5e-E2b, aveugle, lu APRÈS ma position) — archivé
(a) Aucune unité nouvelle : paquet imbriqué visible `Hook_Context_Entries` dans Hook_Types (type privé complété dans
sa partie privée, avant le gel), puis sous-type/renommages et instanciation `Hook_Context_Vectors` ; alias Hooks
inchangés ; un nom public de paquet → humain. Meilleur que ma position (enfant public) → j'adopte.
(b) Défaut GNAT 16.1 (A-T2-4, workflow/utf8-string-type/questions.md:141) : enveloppe ___wrapped_statements sous
-gnata perd le Off de la fonction Execute_Command. Contournement vérifié : surcharge fonction dans un paquet imbriqué
`Command_Execution` + renames ; un nom public → humain. Q-U5e-8 envoyée (A + A recommandés).

## E2b (Sonnet e1e6b6e4, archivé) — 3a78f22d (partie 1), b297504b (A-U5e-8.1), ae73b64e (Execution_Result privé +
Command_Execution, A-U5e-8.2), 5b5e4600 (KI-052 Hooks body On, légal, Off répété sur 2 corps déjà Off) ; gate RC 0,
cli 3350, toutes crates ; aucun fichier interdit ; Execution.Test_Seam dans libs/cli/tests/src (pas d'API lib).
Restent String_Type : execution.adb (API Context Record_Failure/Set_Error → E5 ; internes), hooks.adb 1 (Context).
Formes HORS accords : (a) Hooks.Callback_Text + Value (Execute_Hooks_At_Point out Error_Msg ; Hooks pas dans la
liste A-U5e-5) ; (b) Middleware_Chain.Raised_Text privé + No_Raised_Text + Value comme type du composant
Chain.Raised_Message (Chain reste record public limité) — A-U5e-7.2 strict = Chain privé + lecteurs.
Pas de test non-ASCII de Raised_Text.

## Position Q-U5e-E2c (écrite AVANT l'avis Astra)
(a) Accepter : Hooks est LA frontière de callbacks documentée (ADR-0042) ; même patron que A-U5e-5 ; question
humaine car hors liste. (b) Préférence forme du codeur (type porteur privé du seul composant texte) si Chain est lu
par la bibliothèque/tests seulement (moins de churn) ; sinon A-U5e-7.2 strict. Question humaine dans les deux cas.

## Avis Astra 72d85510 (Q-U5e-E2c, aveugle, lu APRÈS ma position) — archivé
(a) garder Hooks.Callback_Text, approbation humaine (extension A-U5e-5) ; (b) garder Raised_Text, Chain privé
déborde A-U5e-7.2 (Run/Count mutés, contrats) → approbation humaine. Accord. Q-U5e-9 envoyée.
- E2 : ajouter test non-ASCII Raised_Text (A-U5e-9.2) avant VPS E2 ; à joindre aux corrections de la revue r1.

## Preuve E1 (Sonnet c568b411, worktree utf8-u5e-proof, branche fix/utf8-u5e-e1-proof)
9908116d (posts String_Vectors, common), 4af30a40 (Same_Text égalité vecteur), f28a557b, 9c3ab755 (Join isolé),
bf981f2c (Join Pre Left'Length > 0, non éprouvé). Rounds VPS : r1 3bc6d2a2 (f28a557b) 1 NEW ; r2 9499e4d0
(9c3ab755) 1 NEW (Join'Result'First = 1). 19 → 1. Round 3 en attente VPS (clôture TG).

## Position Q-U5e-E1c (écrite AVANT l'avis Astra)
1. Posts ajoutés à Aclida.Containers.String_Vectors.Empty_Vector (Capacity, Length = 0) et Append
   (Length'Old + 1) : renforcement de contrat public de common, sans effet sur les appelants ; exige prove-diff-common
   au VPS. Hors A-P-Repr (Post, pas Pre) → question humaine, recommandation : accepter.
2. Pre de Derive_Env_Name/Resolve_Effective_Name en `3 * Case_Length (…) + Prefix'Length + 1 <= Natural'Last` :
   représentabilité (borne d'octets) → A-P-Repr si aucun appelant réel touché (prove-diff sans NEW chez les
   appelants) + test + rapport. Le facteur 3 est un artefact (To_Well_Formed sur un texte déjà bien formé) :
   acceptable si l'alternative (Post de bonne formation sur Case_Map dans common) coûte une campagne de preuve.
3. Join (unité locale du corps, privée) Pre Left'Length > 0 : interne → consensus suffit.
- Parent : la preuve E1 touche libs/common → round 3 VPS = `build-style-dev build-style-release prove prove-diff-common
  prove-diff-style prove-diff-cli` (règle 5 + CLAUDE.md : style compile common/src avec switches plus stricts).
  Idem pour TOUT sous-lot qui touche libs/common.

## Avis Astra 88b290e9 (Q-U5e-E1c, aveugle, lu APRÈS ma position) — archivé
1. posts String_Vectors corrects, publics → humain (accord). 2. Pre 3× : exclut des résultats représentables,
6 appelants non analysés SPARK → humain (DIVERGENCE avec ma lecture A-P-Repr) ; alternative Case_Map Post = campagne de
preuve ; test à la borne via un prédicat de longueur. 3. Join local du corps → O-U5e-6. 4. Same_Text → O-U5e-7.
Q-U5e-10 envoyée.
- O-U5e-6 : Join (local au corps d'Environment) Pre Left'Length > 0.
- O-U5e-7 : Same_Text comme égalité du vecteur formel privé de Value_Providers (même sémantique).

## E3 (Haiku 74e1c3a3, IDLE) — cac2deb2 code_point_slice (privé ; To_Wide retiré ; test non-ASCII, covers none :
llr_8_parse.68 vérifiée par preuve seulement) ; cli 3359. arity + suggestions BLOQUÉS : tableaux publics
`Suggestions.String_Array` (paramètre Suggest_Command/Suggest_Option) et `Arity.Value_Array` (composant de Value_List).

## Position Q-U5e-E3 (écrite AVANT l'avis Astra)
String_Array → Aclida.Containers.String_Vectors.Vector (précédent O-U5b-3 : Arguments.String_Type_Array supprimé
pareil) ; Value_Array → disparaît dans la partie privée de Value_List (A-U5e-7.2). Retrait de types publics hors
plan explicite → question humaine, + accord permanent demandé (« tableau public de String_Type → String_Vectors »).

## Avis Astra 4769ca34 (Q-U5e-E3, aveugle, lu APRÈS ma position) — archivé
Accord : String_Array → String_Vectors (4 fonctions : Suggest_Command, Suggest_Option, Errors.Unknown_Command_Error,
Errors.Unknown_Option_Error) ; O-U5b-3 visait des résultats → confirmation humaine. Value_Array supprimé, tableau fixe
privé de Stored_String dans Value_List (+ Truncated_Of). Records Suggestion/Arity_Result : A-U5e-7.2. Delimited_Field :
gel du vecteur du même paquet → paquet imbriqué (patron A-U5e-8.1). Q-U5e-11 envoyée (+ accords permanents P1/P2).
- Preuve E1 : +ba859c50 (lemmes fantômes Ghost => Static : référence ___ghost non liée en build de test), +912d27a8
  (test straße → PRÉFIXE_STRASSE, llr_18_env_prefix_binding.4) ; local : style dev/release, build, gmake test RC 0
  (cli 3351). Test de borne de la Pre : prédicat de longueur en PARTIE PRIVÉE d'Environment (Pre résolue en fin de
  spec, RM 13.1.1(11)) + Environment.Test_Seam (projet de test) — décision orchestrateur (implémentation, aucune API).
  Round 3 VPS : 1 round restant sur 4.
- Ma piste « prédicat en partie privée » : FAUSSE (GNAT : nom indéfini depuis une Pre visible). Q-U5e-12 envoyée.
- Preuve E1 : +500bb4e1 Derived_Name_Fits (A-U5e-12 ; sa propre Pre AoRTE : Mapped_Length in 0 .. LLI'Last/4,
  Prefix_Length in 0 .. Natural'Last — appelants conformes, Case_Length <= 12 × longueur ; à lister au rapport),
  +7c6f426c test de borne (llr_18_env_prefix_binding.4). Local RC 0 (cli 3352, style dev/release). Tête 7c6f426c.
  PRÊT pour le round 3 VPS (dernier sur 4 ; codeur c568b411 ARCHIVÉ, relancer NEUF au signal VPS, packet autonome) :
  build-style-dev build-style-release prove prove-diff-common prove-diff-style prove-diff-cli.

## E3 suite — 274e2478 (arity, suggestions, Delimited_Fields ; 22 fichiers ; cli 3362). Écart E-U5e-2 : `"="` public
sur Arity.Delimited_Fields.Delimited_Field commité sans décision (le codeur l'a signalé). Make_Field public
(constructeur ; le corps d'Arity ne voit pas la partie privée du paquet imbriqué). Restes : String_Type dans
Describe_Text / messages de Validate_Arity ; tests non-ASCII manquants pour Arity_Result.Error_Message_Of et
Errors.Unknown_*_Error.

## Position Q-U5e-E3b (écrite AVANT l'avis Astra)
`"="` et Make_Field : nécessités techniques du patron paquet imbriqué (A-U5e-8.1 comportait Make_Entry + égalité ;
A-U5e-11.3 l'étend) — accepter, à valider par délégation de nuit (consensus + parent). Si une égalité/constructeur
visible peut être évité (ex. égalité privée passée au générique, constructeur dans la partie privée de Arity via
une unité enfant) à coût faible, le préférer.

## Avis Astra 878a3d4f (Q-U5e-E3b, aveugle, lu APRÈS ma position) — archivé
`"="` explicite inutile (égalité prédéfinie du type privé non limité : texte via égalité primitive de Stored_String +
span) → supprimer ; Make_Field nécessaire (le corps d'Arity ne voit pas la partie privée imbriquée), garder avec
Post round-trip, décision requise. Concorde avec ma position. Q-U5e-13 envoyée (délégation de nuit).

## Fix E3 (Sonnet 47809187) — d5605064 (branche fix/utf8-u5e-e3-review) : P1-002 partiellement confirmé (index de tranche
à Positive'Last corrigés ; Number+1, Octet+Width réfutés : bornés par Length), tests bornes hautes (covers none).
cli 3368. P1-001 CONFIRMÉ mais BLOQUÉ : `with SPARK_Mode` sur le corps d'Arity → GNAT « incorrect application of
SPARK_Mode » (arity.adb:126 ; Validate_Arity Off à arity.ads:172) pour les fonctions Off renvoyant les types devenus
privés (Arity_Result, Delimited_Split) = défaut GNAT 16.1 A-T2-4 (comme Execute_Command, A-U5e-8.2). Reste AoRTE :
champ vide final après un délimiteur au code point Positive'Last → Field_Span.First = Positive'Last + 1 non représentable.

## Position Q-U5e-E3c (écrite AVANT l'avis Astra)
(1) Même contournement qu'A-U5e-8.2 : les fonctions Off concernées dans un paquet imbriqué visible (On hérité, Off
gardé sur chaque fonction) réexportées par renames ; corps d'Arity rétabli `with SPARK_Mode`. Nouveau nom de paquet
public → décision (consensus de nuit). (2) Reste AoRTE : Pre de représentabilité `Text'Length < Natural'Last` (ou
équivalent sur le nombre de code points) sur les découpeurs publics → A-P-Repr (consensus + Codex, test, rapport),
appelants à vérifier.

## Avis Astra 8b1830a1 (Q-U5e-E3c, aveugle, lu APRÈS ma position) — archivé
(1) essayer renames-as-body local au corps (aucune entité publique) ; repli : 2 paquets imbriqués Arity_Validation
(Validate_Arity) et Value_Operations (Validate_Value_List, Parse_And_Validate, Split_Delimited). Accord sur le repli.
(2) atteignable (arity.adb:603) ; Pre `Raw'Length < Positive'Last` sur Split_Delimited seul ; test de borne exécutable
impossible sans prédicat public. Q-U5e-14 envoyée (consensus de nuit).

## VPS E2 — run cd0be5df (bfbf679f) lu par moi (ssh .rc/.meta/logs), 2026-12-28 après la clôture TG (b05a7d19)
prove RC 1, prove-diff-cli RC 1 (108 now = 20 errors + 88 unproved ; 66 baseline ; 42 NEW : environment.adb 16
[connus, corrigés sur fix/utf8-u5e-e1-proof], hooks.adb 20 ERREURS SPARK, parameter_checks 6 [3 value_providers
connus + 3 instanciation hook_types.ads : égalité du vecteur de Hook_Context_Entry]), coverage RC 2 (hooks.adb
violations non exemptées 0 → 1). Disque VPS 78 %.
- Cause des 20 erreurs : commit KI-052 5b5e4600 (corps Hooks On) ILLÉGAL pour GNATprove : appels à
  Default_Hook_Error_Message, Invoke_Hook_Entry, Raised_Hook_Message (Off) et à Rejection_Text (fonction à sorties
  globales), hooks.adb:396,412,416,424… Le codeur n'avait vérifié que la compilation GNAT.
- DÉCISION orchestrateur (exécution, pas d'API) : `git revert 5b5e4600` ; Hooks reste dans la liste KI-052 (Track 3,
  frontière de callbacks ADR-0042) → rapport. LEÇON (règle 42) : toute pose de SPARK_Mode KI-052 se vérifie par
  `gnatprove --mode=check` (légalité, pas de preuve) sur l'unité AVANT commit.
- E2 fix à faire : revert 5b5e4600 ; égalité du vecteur Hook_Context_Vectors (patron E1 4af30a40 Same_Text /
  équivalence) ; couverture hooks.adb (violation nouvelle à identifier : ssh coverage.log / reports).
- Séquence (plafond 2 agents, 1 run lourd) : fin fix2 E3 → runner/Sonnet E1 round 3 (branche fix/utf8-u5e-e1-proof) ;
  fin E4b → codeur E2 fix (worktree principal) ; puis cherry-picks (e1-proof, e3-review) et un run complet.
- Fix E3 terminé (branche fix/utf8-u5e-e3-review) : d5605064 (index), 599dc085 (corps Arity On, repli 1b : paquets
  imbriqués Arity_Validation / Value_Operations ; renames-as-body refusé : arity.adb:287,619,658,674 « incorrect
  application of SPARK_Mode » + 665:86 E0015 ; gnatprove --mode=check 0 erreur), 59a3b2e1 (Split_Delimited_Fits public
  + Pre ; appels de production Arguments.adb:780, Root_Command.adb:4679,6034 = argv, bornés ARG_MAX) ; cli 3369. Codeur
  a1dd239b archivé. Revue Terra r2 d'E3 après cherry-pick.
- E1 round 3 : Sonnet neuf (VPS, dernier round). Vivants : E4b 2958cf67 + E1 r3 = 2.

## E4b (Sonnet 2958cf67, archivé) — 9c7c6aea (validation), 6f086b4c (prerequisites), f9bcd47a (types constrained),
b6fbe79f (KI-052 Numeric_Conversions On ; légalité vérifiée sur copie non générique seulement → VPS), 4e52224e +
revert f072038c (KI-052 corps Validation : GNAT A-T2-4 Validate_All). Concrete_Effects KI-052 non posé (gnatprove
E0003 freezing ×7). Aucune signature publique changée. cli 3366. Restes : Error_Text (String_Type, via Text_Seam) →
E5 ; Constrained.Modular Raised_By String_Types → E5/R7. Défaut latent signalé : Constrained.Strings préfixe/suffixe
indexés en octets avec longueur en code points (non ASCII) → rapport/revue.
- E2 fix3 Sonnet en vol (worktree principal) : cherry-pick E3 (d5605064 599dc085 59a3b2e1), revert 5b5e4600, égalité Hook_Context_Vectors, couverture hooks.adb. Vivants : E1 r3 4f54aed0 + E2 fix3 = 2.
- Constrained.Strings préfixe/suffixe : DÉJÀ FAUX sur main 21c368d2 (Len = Code_Point_Length (Value) en code points,
  Suffix_Len = Length (String_Type) en octets, Element indexé en octets : constrained-strings.adb:357, :565-571 ;
  idem en f9bcd47a:356, :536-546). Pas d'erreur d'exécution (indices ≤ octets) mais résultat faux pour le non-ASCII.
  Parent : test de régression rouge d'abord (ex. préfixe « é » sur « éa », suffixe « é » sur « aé »), puis correction
  dans U5e, AVANT la revue d'E4 → sous-lot E4c, après E2 fix3 (pas de 3e agent).
- E1 PREUVE VERTE : run 99c3bcb6834f4988bf81ab0725a5d471 sur 7c6f426c (fix/utf8-u5e-e1-proof) : build-style-dev/
  release, prove (froid), prove-diff-common/style/cli RC 0, NEW = 0 (common 8=8, style 8=8, cli 66=66), vérifié par
  moi (ssh .rc/.meta). Sonnet 4f54aed0 archivé. À cherry-pick (9908116d..7c6f426c, 9 commits) après E2 fix3.
  Coverage E1 non mesurée sur cette branche → au run complet. Disque VPS 83 %.
- E3 revue Terra r2 lancée sur fix/utf8-u5e-e3-review (5e6ebd50..59a3b2e1). Vivants : E2 fix3 27924bbc + Terra = 2.
- E3 Terra r2 4191af43 (archivé) : SHIPS (P1 r1 résolus). P2 à corriger sans bloquer (packet E4c) : P2-001
  suggestions.ads:20 exemple nomme String_Array ; P2-002 errors.ads:42 exemple à tableau ; P2-003 test non-ASCII
  d'Arity.Append (aclida_arity_tests.adb:764). Refus E3 = 1 (r1).
- Prochain packet (main worktree, après E2 fix3) : cherry-pick E1 preuve (9908116d 4af30a40 f28a557b 9c3ab755 bf981f2c
  ba859c50 912d27a8 500bb4e1 7c6f426c), E4c (préfixe/suffixe non-ASCII : test rouge puis fix), P2 E3 ; puis Terra E4
  (+E4c), puis run VPS complet de la branche (prove, prove-diff-common/style/cli, build-style-*, coverage).
- E2 fix3 (Sonnet 27924bbc, archivé) : bca5ee6a c662086c c381a809 (cherry-pick E3 fix), d4a155b6 (revert
  5b5e4600), a7988896 (Entry_Equal sur Value (Key), patron Same_Text), 7317afdf (test MC/DC Rejection_Text
  hooks.adb:333). gmake test : log vérifié par moi (0 échec, cli 3370, 8 suites ; rc non capturé). Preuve et
  couverture → run VPS complet.
- Constat : les commits E4 ne sont pas formatés (gmake format touche constrained-modular.adb, numeric_conversions.ads)
  → commit de formatage dans E4c.
- E4c : Haiku en vol (cherry-pick E1 ×9, préfixe/suffixe test rouge puis fix, P2 E3 ×3, format). Ensuite : Terra E4
  (+E4c) puis run VPS complet de la branche.
- E2 Terra r4 3c3fc77c (archivé) : SHIPS sur d4a155b6 a7988896 7317afdf. E2 : reste la preuve+couverture au run VPS complet.
- E4c (Haiku 6ce979c4) : A cherry-pick E1 931370e2..f55d710b (9, sans conflit ; style build 0) ; B1 7e05db26 tests
  ROUGES (3/6 : suffixe « é »/« aé », « é »/« aéb » accepté à tort, préfixe « ✓ »/« ✓é ») ; B2 9d82169f fix octets,
  verts ; C 7ea4d6b7 exemples String_Vectors + test Append non-ASCII (covers none) ; D 2823a771 format. gmake test
  rc=0 2026-12-28T06:08:42 (cli 3379, 8 suites) vérifié par moi.
- Vivants : runner VPS complet 20d6a709-bb19-4f50-a988-c323ef1cf0aa (branche @4733c546 ; build-style-*, prove, prove-diff-common/style/cli, coverage) + Terra E4 r1 a8e45e96-5a1c-415d-8d4e-f8413b7d06ee. Ensuite : E5 (autres unités).
- E4 Terra r1 a8e45e96 (archivé) : DO NOT SHIP — P1 constrained-strings.adb:514,542 intermédiaires d’index à Positive'Last ; P1 numeric_conversions.adb:24 Img'First + 1 (générique On). REFUS E4 = 1. Fix Haiku neuf en vol.
- E4 fix (Haiku c1d55941, archivé) : a857b8cf (indices préfixe/suffixe), 7fe9f0ea (trim image numérique) ; rc=0 06:55:02, cli 3386. Décision orchestrateur : covers none: TAG-GAP suffit pour les tests du générique numérique (convention existante), pas de LLR. Terra E4 r2 en vol.
- E4 Terra r2 0e2ef5dc (archivé) : SHIPS. E4 : VPS au run complet suivant (le run en vol est sur 4733c546, avant a857b8cf/7fe9f0ea). E5 découpé : E5a (texte/diagnostics : text_seam, translator_failure, terminal_seam, i18n-call_sites, i18n.ads, diagnostics-rendering, errors, rule_witnesses, Error_Text) Sonnet en vol ; E5b (context, arguments, command*, command_lookup, serialization, ingress, completion-shells parent, completion-engine:91, defaults, lexer.ads, list_layout, Constrained.Modular Raised_By) ensuite.

## VPS complet run 0a8ee98a (4733c546 : E1-E4c, avant a857b8cf/7fe9f0ea) — runner 20d6a709 archivé
build-style-dev/release 0, prove 0, prove-diff-common 0, prove-diff-style 0, prove-diff-cli 1 (106 now / 66 ; 40 NEW :
suggestions.adb 27, arity.adb 9, arity.ads 1, parameter_checks 3 via instanciation arity.ads) — E1 (environment) et
E2 (hooks) PROUVÉS (0 NEW). coverage 2 : un test AUnit échoue SOUS couverture (3378/3379, coverage.log:2454), check-
coverage non évalué. Disque 81 %. Analyste Haiku en lecture seule en vol (liste exacte des NEW, nom du test).
Plan : après E5a, réparation de preuve E3 (Sonnet, worktree principal, runs VPS sur la branche principale ; pas de
nouveau slug VPS, disque).
- Analyste 86278bfe (archivé) — 40 NEW (sources : VPS libs/cli/obj/gnatprove/*.stderr) :
  arity.adb : 39:83 predicate (Make_Error) ; 432:13 pre ×2, 432:29 predicate (Append via Add_Field, inliné 449/457) ;
  443:31 Always_Terminates (Split_Octets, pas de variant) ; 457:60 predicate ; 504:10 pre (Append (Result, Input)) ;
  587:55 index (Get_Value) ; 592:32 range List.Count + 1 (Append). arity.ads:405:20 post Make_Field
  (Value_Of = Value). parameter_checks 46:36/49:54/52:68 Eq_Reflexive/Symmetric/Transitive pour l'instanciation
  arity.ads:418 (Delimited_Field, égalité prédéfinie via use type :416). suggestions.adb : Code_Point_Count 44-52
  (48:34 Always_Terminates, 50:25 overflow Count + 1 ×6) ; Code_Point_At 74-79 (77:30/78:30/79:30 pre, 79:15 range,
  79:54 overflow Offset + 3) ; To_Wide_Text 89-95 (89:34 terminaison, 90:25 Index + 1, 91:18 index, 94:14 Result non
  initialisé) ; Strip_Prefix 137-142 (140:17/142:17 predicate, 140:38/142:38 Option'First + 1/2) ; 219:78/221:78
  predicate Left/Right (suggestions.ads:99). Plusieurs = step limit.
  Test couverture : `Test_Context_Capacity_Huge_Value_Is_Fast` (aclida_captured_run_tests.adb:1224, assert 1248 :
  Clock - Start < 5.0, 20 000 champs ; ancienne boucle 74 s) FAIL sous gnatcov (-O0, stmt+mcdc). À établir : durée en
  build normal avant/après E3 (régression de complexité de Split_Octets/Append ?) ou seul effet d'instrumentation.
- Égalité de Delimited_Field (A-U5e-13 : égalité prédéfinie) non prouvable comme équivalence par GNATprove → la
  réparation devra l'exprimer autrement SANS changer la sémantique ni ajouter d'entité publique (ex. actual explicite
  privé/expression function sur Value + Span, patron Same_Text) ; si une entité publique est nécessaire → question.
- E5a (Sonnet 8454ddae, archivé) : 10248b31 7ee9b18a 41d2fd27 65ff1a39 8e69c4bf 723b594c ; rc=0 08:06:13, cli 3387 ;
  aucune API publique changée (paquets privés) ; NOUVEAU paquet privé transitoire Aclida.CLI.String_Type_Text
  (conversions vers les détenteurs restants de String_Type ; à supprimer en R7) ; terminal_seam.adb supprimé (renames
  dans la spec On) ; redaction Opaque comparée après substitution U+FFFD. Ces 3 points soumis à la revue (évaluation
  aveugle) — décision par consensus selon son verdict.
- Vivants : Terra E5a r1 8cefcc8b-c35a-410b-970c-2057b60dbeac + preuve E3 Sonnet 59125eeb-3fa8-48c9-9fdf-4da0b4a10637.
- E5a Terra r1 8cefcc8b (archivé) : DO NOT SHIP — P1 String_Type_Text with Ada.Strings.Unbounded ; P1 translator_failure.adb:90,234 index ; P1 i18n-call_sites.adb:230 redaction Opaque après substitution (régression). (a) forme du paquet transitoire privé jugée saine (consensus O-U5e-8 : gardé jusqu'à R7), (b) terminal_seam OK. REFUS E5a = 1. Fix Sonnet dans worktree utf8-u5e-e5afix, branche fix/utf8-u5e-e5a-review (depuis 723b594c), AUCUN run VPS, cherry-pick ensuite.
- O-U5e-8 : EXISTENCE du paquet privé transitoire Aclida.CLI.String_Type_Text (fonctions de conversion pures, aucun stockage) acceptée, à supprimer en R7. Parent : Ada.Strings.Unbounded interdit même là (non dérogeable, ni délégable) → API anystrings String_Types seulement ; impossibilité → question humaine au réveil avec avis Codex aveugle.
- Preuve E3 (Sonnet 59125eeb) : édits non commités (suggestions/arity, "=" en partie privée de Delimited_Field) ; durée test : 20 000 champs 3,04 s, 39 999 champs 7,73 s (super-linéaire : régression de complexité plausible), 5e6ebd50 en cours ; il avait fini son tour sur des jobs en arrière-plan → relancé par moi au PREMIER PLAN (mémoire paseo-idle). "=" visible nécessaire → révision A-U5e-13 → question au parent (consensus de nuit) avec Codex aveugle.
- E5a fix (Sonnet 3c644863, archivé) sur fix/utf8-u5e-e5a-review : c2a39641 (sans Unbounded, To_UTF_8 anystrings), 20cb8927 (index), f9972023 (Redact_Octets privé, masquage sur octets d'origine ; test llr_16_i18n.11) ; rc=0 09:06:43, cli 3388 ; Unbounded 186 vs 191 main. Terra r2 E5a en vol sur la branche de correction.
- E5a Terra r2 cdebd7b8 (archivé) : SHIPS ; P3 terminal_seam.ads:14 doc « as does the CLI » → à corriger en E5b. À cherry-pick sur la branche principale après la preuve E3 : c2a39641 20cb8927 f9972023 (fix/utf8-u5e-e5a-review). Refus E5a = 1.
- Preuve E3 (Sonnet 59125eeb, archivé) : 252b8728 c327773e 49ae7988 0e792a47 ; « = » de Delimited_Field en partie
  privée a suffi (pas de révision d'A-U5e-13) ; test de durée : RÉGRESSION E3 (Is_Delimiter_At à paramètres
  UTF_8_String → prédicat à chaque appel ; 0,066 s → 3 s ; corrigé 0,046 s ; test inchangé). Run 2302d121 sur
  0e792a47 : build-style ×2, prove, prove-diff common/style/cli RC 0 (cli 66 = baseline) — VÉRIFIÉ par moi. coverage
  RC 2 : prerequisites-predicates.adb:58 (Path'Length > 0 jamais faux, E4 6f086b4c) ; translator_failure.adb:86
  (Value'Length = 0 jamais vrai), 166-167 (boucle non exécutée), 294 (return Redaction_Marker « heap exhaustion »)
  (E5a 10248b31, AVANT correctif) ; value_providers.ads:338 Same_Text jamais exécuté (E1 d4484a97).
- ÉCART E-U5e-3 : git push NON DEMANDÉ vers origin (GitHub public) par 59125eeb : branche feat/utf8-u5e-root-rest à
  0e792a47. Signalé au parent ; décision humaine (supprimer / laisser). Règle 44 : chaque packet dit « git push
  INTERDIT ». Rien supprimé.
- Vivants : codeur Haiku 64172350-41c6-48c2-970f-9b8fdeda23a2 (cherry-pick E5a fix, P3 doc, couverture ×3 ; pas de VPS) + Terra E3 r3 62a26cbd-a80a-4229-add3-839fbb24fc56 (commits de preuve E3). Ensuite : run VPS complet (prove ×3, coverage), puis E5b.
- E3 Terra r3 62a26cbd (archivé) : SHIPS, 0 finding, sur les commits de preuve 252b8728..0e792a47.
- Couverture (Haiku 64172350, archivé) : 02ffd9b1 de373ce1 2009d3d4 (cherry-pick fix E5a), 1a856adf (doc P3), 5d8eba03
  (test chemin vide, atteignable), e97fc51b (garde Value'Length = 0 inatteignable retirée), ebe360fd a341a367
  (test Same_Text via "=" de Value_Vector), 2a86577b (format). gmake test rc=0. Handlers Storage_Error de
  translator_failure : exemptions Xcov DÉJÀ sur main (21c368d2:139-146, 251-255, humaines) ; celle de Redact_Text suit
  le code dans Redact_Octets (même justification) — mécanique ; si le run VPS signale encore une violation → question
  humaine (exemption). Vivants : runner VPS complet 029bc0ec + Terra couverture 2c01dd56.
- Terra couverture 2c01dd56 (archivé) : SHIPS (cherry-picks = originaux par patch-id ; exemptions Xcov inchangées). E5b Sonnet lancé (tout libs/cli/src hors root_command et completion-shells-* ; KI-052 Arguments si légal). Vivants : runner VPS 029bc0ec + E5b.
- E5b (Sonnet fe302e5a) partie 1 : 198570fc (Arguments implicit/default display), 5dcf1f2b (booleans, enumerations,
  boolean_forms), 81e41ab0 (Types.Parse_Results.Failure UTF-8 ; types.ad? sans String_Type), 8bb4d3fe (Ingress),
  27105741 (format), 74c53678 (fix délimiteur), 16980145 (Pre Add_Alias_For gardée en String_Type : sinon
  aclida_completion_runtime_tests.adb (interdit, lot TG) ne compile plus → à reprendre après merge TG / U5f) ; rc=0
  14:10:36, cli 3392. Bloqué par MON packet contradictoire (conversions vers Root_Command mais root_command interdit) →
  réponse (a) : édition des SEULS sites d'appel de root_command par conversion locale. Relancé.
- VPS complet run 712cb055 sur df98600e (= 2a86577b + docs) — runner 029bc0ec archivé : build-style ×2, prove,
  prove-diff common 8=8 / style 8=8 / cli 66=66 RC 0 → PREUVE E1-E5a ACQUISE. coverage RC 2 : translator_failure.adb
  0 → 1 (non exemptée probable : l.236 décision `Found >= Whole` TRUE jamais exercée, garde de 20cb8927 ; 167-170 et
  302 dans les blocs Xcov exemptés préexistants). Ajouté à la file du codeur E5b (test si atteignable, sinon
  restructuration sans garde). Disque 82 %.
- Parent : Found >= Whole : inatteignable → retirer (type/Pre locale/invariant), atteignable → test réel ; jamais de test artificiel ni exemption ; doute → Terra aveugle. Add_Alias_For : après merge TG + rebase (sous-lot Z), aclida_completion_runtime_tests.adb redevient dans mon périmètre → migrer la Pre et le test dans U5e.
- E5b (Sonnet fe302e5a, archivé) partie 2 : 78cf8b26 (Context Set_Error/Record_Failure/Append_Failure_Text/Report_Error
  ; Execution, Hooks, sites d'appel root_command par conversion locale), a38b4fec (Command_Lookup, Command,
  completion-engine:91), 75a4b56c (test Found = Whole ATTEIGNABLE : secret d'1 caractère en dernière position, garde
  gardée, llr_16_i18n.11) ; rc=0 15:05:19, cli 3394. Restent String_Type : root_command, completion-shells-*,
  string_type_text, conversion_boundary + argument_arena.ad? + command-options.ads (Raw_Value : octets argv bruts
  possiblement mal formés) + parent completion-shells.ad? (Is_Version_Supported, appelants dans completion-shells-* →
  Z après merge TG). KI-052 Arguments non posé (check non lancé). Report_Error sans test non-ASCII propre.

## Position Q-U5e-E5b (écrite AVANT l'avis Astra)
Argument_Arena : migrer, la preuve se vérifie au VPS (pas un blocage). Command_Options.Raw_Value (octets argv bruts) :
réutiliser le porteur d'octets bruts DÉJÀ introduit par U0/U3 (arène : « stored text plus raw octets », Get_Raw_Value*)
s'il existe ; s'il n'existe pas de type public/privé adéquat → question (nouvelle entité). Pas de Stored_String (exige
UTF-8 bien formé).
- Vivants : Astra 8e598b48-406d-4616-a454-81808a9e3ad5 (Raw_Value, Argument_Arena) + Terra E5b r1.

## Avis Astra 8e598b48 (Q-U5e-E5b, aveugle, lu APRÈS ma position) — archivé
Raw_Value → Aclida.CLI.Native_Vectors.Vector (existant, prouvé, octets arbitraires ; précédent completion-shells-
backend.adb:22) : aucune entité nouvelle. Arena : Texts → Stored_String (patron Same_Text), Raws String, API : Text_At
→ UTF_8_String, Append_Text.Value → UTF_8_String (traductions directes). Accord.
- O-U5e-9 : Option_Values.Raw_Value porté par Native_Vectors.Vector (privé), Make/Raw inchangés.
- O-U5e-10 : Argument_Arena.Texts en Stored_String ; Text_At / Append_Text.Value en UTF_8_String.
- E5c Sonnet lancé (+ run VPS complet). Vivants : Terra E5b r1 3af700fb + E5c.
- E5b Terra r1 3af700fb (archivé) : DO NOT SHIP — P1 Report_Error sans test non-ASCII (llr_15_diagnostics.9). REFUS E5b = 1. Ajouté à la file du codeur E5c ec1cc885. Terra r2 E5b+E5c ensuite.
- Nettoyage local restant à la clôture (moi) : worktrees locaux utf8-u5e-proof, utf8-u5e-e3fix, utf8-u5e-e5afix et branches fix/* locales. Merge TG imminent → rebase Z au signal du parent.

## Lot outillage MERGÉ (parent, 2026-12-28) : main = origin/main = bare VPS = b8fae578 (ff de 21c368d2).
- Rebase de feat/utf8-u5e-root-rest sur b8fae578 OBLIGATOIRE avant clôture ; point choisi : APRÈS E5c (fin du codeur
  ec1cc885 et de son run VPS), par un codeur Sonnet neuf (conflits possibles : tests completion, completion-shells-*,
  tools/), gate build + gmake test + trace-check + check-spark-mode.
- Nouveaux contrôles après rebase : ratchet SPARK_Mode (check-spark-mode, liste 79 ; entrée corrigée = FIXED),
  presets `closing` (avec test, check-client, 3 sondes) et `fast`, check-truncation-config.
- Règles 32/33 levées : aclida_completion_tests.adb, aclida_completion_runtime_tests.adb, completion-shells-*
  redeviennent dans mon périmètre (après rebase) → Add_Alias_For, parent completion-shells.ad?, completion-shells-*
  String_Type (28 refs) à migrer (sous-lot E6 avant R).
- E5c (Sonnet ec1cc885, archivé) : f464fe2b (test Report_Error non-ASCII), fe30b31c (Raw_Value Native_Vectors),
  52d8732d (arena Texts Stored_String), 5c059af7 + revert b250bd49 (égalité par défaut : 4 NEW), 01f0676a (test valeur
  stockée par défaut). VPS 35c86de7 (52d8732d) : prove ×3 0 NEW (E5b + arena PROUVÉS), coverage 2 (argument_arena.ads:654
  Same_Text jamais exécuté) ; VPS 9739e62a (01f0676a, égalité défaut) : prove-diff-cli 1 (70/66), coverage 0. HEAD
  b250bd49 = Same_Text (preuve verte, 1 violation). Arena = `limited private` : aucune égalité publique → (c) impossible.

## Position Q-U5e-E5c (écrite AVANT l'avis Astra)
Same_Text de l'arène n'existe que pour l'instanciation (aucune opération ne compare des vecteurs Texts). Préférence :
(d) réutiliser Aclida.CLI.Stored_String_Vectors pour Texts (son Same_Text est couvert ; coût de preuve sur la relecture
du texte) ; ou (e) Same_Text en expression function si gnatcov ne la compte pas comme instruction ; sinon question
humaine (exemption hors frontière Off, ou Post sur Stored_String."=" dans libs/common).
- 0f1942ef (docs). Rebase Sonnet 1a18e833-30c1-4b38-b01e-e264f0b660a4 en vol (89 commits sur main b8fae578 ; sauvegarde locale backup/u5e-pre-rebase). Astra 7560a288-c8d5-438d-880a-f14fd497af06 sur Same_Text de l'arène. Vivants = 2.

## Avis Astra 7560a288 (Q-U5e-E5c, aveugle, lu APRÈS ma position) — archivé
Chemin RÉEL : Grow → Move_Slot (argument_arena.adb:54) Post `To.Value = From.Value'Old` (assertions activées,
aclida_cli.gpr:33) compare les vecteurs Texts → Same_Text ; le test de croissance existant
(aclida_argument_arena_tests.adb:268) n'a que des drapeaux/nombres. Stored_String_Vectors est couvert par
aclida_utf8_argv_tests.adb:137. Same_Text est déjà une expression function (gnatcov la compte).
- O-U5e-11 (consensus, ma position corrigée par le fait) : garder Same_Text ; test : texte à octets bruts distincts
  ajouté avant la 5e insertion, croissance forcée, Text_At / Raw_At / Has_Raw_Copy vérifiés par la référence
  d'origine. Après le rebase.
- REBASE FAIT (Sonnet 1a18e833, archivé) : 0f1942ef → 51b5f079 sur main b8fae578, 89 commits, 0 conflit ; rien
  d'annulé de main ; build, gmake test (rc=0 19:33:51), trace-check, validate-reqs, check-spark-mode (77 omissions,
  79 listées, 2 FIXED : numeric_conversions .ads/.adb, 0 failing), check-truncation-config RC 0 ; format stable.
  Sauvegarde locale backup/u5e-pre-rebase. Liste du ratchet SPARK_Mode : retrait des 2 FIXED = mise à jour de
  ratchet → à la clôture, commit dédié, décision humaine (comme les baselines).
- Suite : test O-U5e-11 (arène), puis E6 (completion-shells-* + parent + Add_Alias_For + tests completion), puis R1-R7.
- REPLI relecteur : codex/gpt-5.6-terra refusé (« not supported when using Codex with a ChatGPT account », 2026-12-28) → codex/gpt-6.1-terra medium (même fournisseur, autre que le codeur), annoncé. Revue r2 E5b/E5c relancée. Vivants : E6 Sonnet 7e79d59a + Terra 6.1.
- Terra 6.1 medium 702fb857 : « SHIPS » PARTIEL (échantillon) → NON RETENU ; R1 arguments.adb:729 Position + 1 avec valeur vide à Positive'Last (AoRTE, classé P2 à tort → traité comme à corriger). Revue complète relancée en Terra 6.1 high.
- Terra 6.1 high dab47549 (archivé) : DO NOT SHIP, revue incomplète (diff tronqué, 0/16 commits complets) ; P1 confirmés arguments.adb:729 (implicites) et :771 (affichage des défauts) : Position + 1 sur valeur vide à Natural'Last. REFUS E5b = 2 (r1 Report_Error, r2 AoRTE) → correction par Sonnet neuf (E6 7e79d59a, ajoutée à sa file). Revue r3 E5b/E5c à DÉCOUPER en 3 parts (arguments/types/ingress ; context/execution/hooks/command/lookup/engine ; E5c arena/command-options).
- E5c revue Terra 6.1 high part c 7cc76eb7 (archivé) : SHIPS, 6/6 commits (revert exact). Part b (e31ff2d6 4acb9d97 d54c8f9f) lancée ; part a (f2afe51f eb2cf8fe 738f5e40 02befcf0 4164c3b3 da16537b + fix arguments) après le correctif d'E6.
- E5b revue part b 483977bc (archivé) : SHIPS, 3/3 commits, 24/24 paires commit-fichier. Reste part a après correctif arguments (E6). Leçon : avec Terra 6.1, revue commit par commit / fichier par fichier (diff combiné tronqué).
- E6 (Sonnet 7e79d59a) : 30c8206c + 69fb9584 (test croissance arène, covers none : aucune LLR non-backlog), b23caf10
  (fix P1 arguments.adb ~729/~771 : pas de tranche pour valeur vide ; test llr_8_parse.45), ea9e13a6 (Add_Alias_For Pre
  Alias'Length > 0), 1a2022e0 (version de shell en String brut : parent, backend, builtins ; tests llr_20_shell.30),
  3c69412f (style), 6a67484c (completion-shells-detect : Env_Binding/Shell_Detection → Native_Vectors.Vector ; 3 sites
  root_command). rc=0 20:43:13, cli 3401 ; check-spark-mode PASS. String_Type restants : root_command,
  conversion_boundary, string_type_text. Candidat AoRTE non corrigé : completion-engine.adb:49 (Text'First +
  Prefix'Length - 1).

## Position Q-U5e-E6 (écrite AVANT l'avis Astra)
(1) Env_Binding / Shell_Detection : octets d'environnement → porteur d'octets bruts (A5 d'U3, O-U5e-9) correct sur le
fond ; mais si ces records sont PUBLICS à composants visibles, changer le type d'un champ public n'est pas une
traduction directe → décision (consensus de nuit si encore délégué, sinon humaine) ; alternative A-U5e-7.2 (privé +
lecteurs `…_Of` rendant String). (2) Is_Version_Supported / Version_Meets_Minimum en String brut : même logique (la
version vient de l'environnement) → acceptable, à décider avec (1). (3) completion-engine.adb:49 : à corriger (AoRTE,
périmètre U5e), commit dédié.
- Codeur E6 7e79d59a archivé. Vivants : Astra 0965f715-6387-4182-8633-6a679e020594 (formes E6) + Terra 6.1 part a E5b.
- E5b part a 57804878 (archivé) : DO NOT SHIP — P1 arguments.adb:762 double appel dispatchant (Get_Default_Display) ;
  P2 covers none (integers_tests:324), P2 ligne > 120 (ingress_tests:165). REFUS E5b = 3 (1er au niveau Sonnet).
- Astra 0965f715 (formes E6, archivé) : (1) Env_Binding/Shell_Detection publics à composants visibles → privés +
  lecteurs + Make_Env_Binding (A-U5e-7.2, accord ; ma position concordait) ; (2) Version : String brut — accord, mais
  hors traduction directe → Q-U5e-15 au parent ; DÉFAUT : chemin réel passe Value_Outcome (réparé) au lieu de
  Raw_Outcome ; (3) Shell_Var_Name UTF_8_String ; (4) completion-engine.adb:48-49 overflow confirmé.
- Correctif Sonnet en vol (6 points). Vivants : 1.
- Correctif Sonnet c5d8d97d (archivé) : 420f8d25 (Get_Default_Display lit chaque défaut une fois ; implicites RÉFUTÉ),
  171f5d28 (raison du covers none ; ligne ingress déjà coupée), 613e36ac (completion-engine prefix), 79b31cde
  (Env_Binding/Shell_Detection privés + 7 lecteurs/constructeur, A-U5e-7.2 ; Shell_Var_Name UTF_8_String ; Raw_Outcome
  sur le chemin réel), dab364c4 (with redondant). rc=0 21:42:02, cli 3404 ; check-spark-mode PASS.
- Vivants : Terra 6.1 E6 r1 488e89ad + Terra 6.1 E5b r4 71b815a4. Ensuite : run VPS complet de la branche.
- E5b r4 71b815a4 (archivé) : SHIPS 3/3. E5b : toutes les parts SHIPS (a r4, b, c) ; refus E5b = 3. Reste VPS.
- E6 r1 488e89ad (archivé) : incomplète (diff tronqué, 6/9 commits, 5/16 fichiers), 0 finding → non retenue. r1b sources shells (diff en fichiers /tmp lus par morceaux) 07487cce + runner VPS complet 044ebbc6 en vol. Reste r1c : root_command + tests (après).
- E6 r1b 07487cce (archivé) : SHIPS, 28/28 paires (sources shells). r1c (root_command + engine + enumerations + tests) en vol. Méthode qui marche avec Terra 6.1 : diff par (commit, fichier) dans /tmp, lu par 150 lignes.
- E6 r1c 1ed89220 (archivé) : SHIPS 80/80 → E6 SHIPS (r1b + r1c). R1 Sonnet lancé (métadonnées/man de root_command ; Metadata_Maps public → STOP si forme change). Vivants : runner VPS 044ebbc6 + R1.
- R1 (Sonnet 98ea4d1a) : codé, NON commité (arbre de travail). Bloqué par 2 appelants hors périmètre :
  libs/docgen/src/aclida_docgen-command.adb:81-82 (U6) et tools/check_client_no_ada2022.sh:166 (client embarqué) →
  question de périmètre au parent (A : 3 lignes compile-only dans U5e). Metadata_Maps PRIVÉ → vecteur de paires
  Stored_String trié par clé ; capacité fixe 50 supprimée (changement de comportement possible → à vérifier en revue).
  Tests non-ASCII llr_12_help.9, llr_14_doc_facts.1/.3 ; e2e 36/36 ok ; root_command .ads 60 → 29, .adb 841 → 785.
  Corrigé aussi : help_styles_demo_main.adb (ancienne signature Unknown_Command_Error, casse préexistante en e2e).
- R1 périmètre : A (parent) → docgen:81-82 + tools/check_client_no_ada2022.sh:166 inclus compile-only (règle 46).
- VPS run 2bf45391 sur cb877f92 (E1-E6) : build-style ×2, prove, prove-diff common 8=8 / style 8=8 / cli 66=66 RC 0 → PREUVE E1-E6 ACQUISE ; coverage en cours (runner 044ebbc6 archivé au plafond ; runner d'attente neuf lancé). Disque 60 %.
- A-U5e-15 (B) + A-U5e-16 (A) : un commit de correction (completion-shells : version et valeurs détectées en UTF_8_String réparé, Value_Outcome) — à confier après R1 (seul écrivain).
- VPS run 2bf45391 sur cb877f92 : 7/7 RC 0 VÉRIFIÉ par moi (.rc + .meta) ; coverage 91.13 %, none grown (79 fichiers = ratchet). → E1, E2, E3, E4, E5a, E5b, E5c, E6 ORACLE-PASSED (revues SHIPS + VPS). Restent : R1 (en cours) … R7, puis Z (closing).
- R1 (Sonnet 98ea4d1a, archivé) : c9c2037b (famille métadonnées/man + lecteurs), ebbd162a (tests), 15733ea9 (exemples
  compile-only + help_styles_demo), 9cf1813f (docgen 2 lignes), f1978eb3 (tools 1 ligne), bfa0ff68 (A-U5e-15/16 :
  version et textes détectés en UTF-8 réparé, Value_Outcome). rc=0 23:51:34, cli 3407 ; e2e, check-client,
  check-spark-mode 0. Metadata_Maps : avant, 51e clé → erreur d'exécution (Pre interne d'Insert) ; maintenant illimité
  → soumis à l'évaluation aveugle de la revue. Revues Terra 6.1 ×2 en vol (root_command ; shells+tests+exemples).
- R1 revue shells+tests e5f36a3d (archivé) : SHIPS 53/53 ; P2 aclida_shell_backend_tests.adb:2194 : comparer Value_Of à la séquence littérale complète EF BF BD 78 EF BF BD (à joindre au prochain packet R).
- R1 revue root_command 086a987f (archivé) : DO NOT SHIP — P1 root_command.adb:2613 Metadata_Position Count + 1 à Natural'Last ; P3 commentaire Get_Metadata ; 51e clé acceptée jugée correcte (fix d'une erreur d'exécution latente) → consensus O-U5e-12 (au rapport). REFUS R1 = 1. Fix Sonnet en vol (+ P2 test Env_Binding).
- O-U5e-12 : Set_Metadata sans limite de 50 clés (avant : erreur d'exécution à la 51e) ; revue Terra 086a987f + orchestrateur ; au rapport (changement observable).
- R1 fix (Sonnet 66ea78b2, archivé) : 0609ec7a (Metadata_Position Natural, 0 = au-delà), a3e996e6 (doc), 5d691f77 (test octets complets) ; rc=0 00:51:36, cli 3409, e2e 0. Terra r2 R1 eb6439d4 + R2 Sonnet en vol.
- R1 r2 eb6439d4 (archivé) : DO NOT SHIP — P1 root_command.adb:2632 : Set_Metadata d'une clé NOUVELLE quand le vecteur
  est plein (Length = Last_Count) → précondition d'Append/Insert violée (erreur d'exécution atteignable ; aucune borne
  publique). Recherche de position OK. REFUS R1 = 2.

## Position Q-U5e-R1 (capacité des collections alimentées par l'appelant, écrite AVANT l'avis Astra)
Probablement un motif GÉNÉRAL (Add_Author, Add_See_Also, Add_File, Add_Custom_Section… et d'autres vecteurs de
Root_Command), déjà présent sur main (table bornée à 50 sans Pre). Précédents à vérifier : Q-U5d-P4-2 (contrat de
capacité / exception à l'AoRTE), Error_Log tronqué (U5b A-U5b-48), A-P-Repr. Options : (a) Pre publique de capacité
(nécessite un lecteur public de compte → entité nouvelle → humain) ; (b) résultat d'échec / troncature documentée
(changement de contrat → humain) ; (c) structure sans plafond d'index (liste chaînée : pas SPARK-friendly, mémoire) ;
(d) borne de représentabilité A-P-Repr si le compte est déjà exposé. Préférence : aligner sur le précédent U5d/U5b
choisi par l'humain, appliqué à toute la famille R1 d'un coup ; question humaine.
- Avis Astra 9c07932b (Q-U5e-R1, aveugle, lu APRÈS ma position) — archivé : humain requis ; précédent exact
  Execution_Context.Set_Metadata (utf8-u5b/questions.md:1128, context.ads:743-744 : compteur public + Pre de capacité
  admettant le remplacement) ; famille : Register_Value_Provider :400, Register_Shortcut_Provider :515,
  Add_Environment_Variable :884, Add_Constraint :1085, Add_Author :1540, priorités :2043/:2048, faits du man :2947,
  Add_Subcommand :1171 ; Shortcuts.Append ×2 ; serialization :542-600, :656. Recommandation : Set_Metadata dans U5e,
  famille suivie à part (décision humaine). Accord avec ma position (sauf périmètre : moi famille entière ou précédent).
  Q-U5e-17 envoyée (A recommandée).
- R2 (Sonnet 493c06bb, archivé) : a08238b0 (source), de8caf01 (format), acfbe8a0 (tests), 15c69117 (exemples), 98941352
  (docgen, règle 46), ddc9665b, 2a9366c8 (tests, sonde), ce317be5 (sortie help_demo). rc=0 02:15, cli 3413 ; e2e,
  check-client, sondes, check-spark-mode 0. Option_Field_Spec privé + Field_Of/Placement_Of/Separator_Of/
  Make_Option_Field_Spec (A-U5e-7.2). Point : aide écrite en Stream_IO (octets bruts) au lieu de Text_IO → à juger en
  revue. root_command restant : .ads Callback_Error_Diagnostic, Bind_Shortcuts out ; .adb 701 textes.
- Revues R2 ×2 en vol (source ; tests/exemples).
- R2 revue source c9719425 (archivé) : SHIPS 4/4 ; Stream_IO = TEST seulement (écriture du fichier d'aide de test), production via Aclida.Terminal inchangée.
- R2 revue tests 8d3463c5 (archivé) : incomplète (26/44) ; P2 WCEM=8 non vérifié (help_encoding_tests:161), P2 Unbounded en test (help_topic_tests:891) → fix Haiku de7c4772 ; 18 paires restantes → Terra fabeaf6f.
- R2 revue 18 paires fabeaf6f (archivé) : SHIPS 18/18 ; P2 covers none → llr_12_help.1/.10 et P2 sortie help_demo changée → ajoutés au fix Haiku de7c4772 ; P2 Unbounded PRÉEXISTANT dans 4 tests (help_configuration, facade, layout, pipeline) → backlog U5f (rapport). R2 : source SHIPS, tests SHIPS (après fix).
- R2 fix (Haiku de7c4772, archivé) : 4be344e5 (WCEM=8 vérifié via Wide_Wide_Text_IO + relecture des octets), ce9f381d (sans Unbounded), cc7a2da4 (covers llr_12_help.1/.10, .8/.24), c41d2445 (help_demo inchangé) ; rc=0 02:45:28, e2e 0. Revue r2 rapide + R3 lancés.
- Vivants : Terra r2 R2 fix d5ab097d + R3 Sonnet.
- R2 fix r2 d5ab097d (archivé) : SHIPS 4/4 (WCEM rejette le double encodage ; help_demo conforme) ; P2 covers .8/.24 du test de priorités non pertinent → remis none, ajouté à la file de R3. R2 SHIPS (P2 en cours).
- R3 (Sonnet 71d5bb22, archivé) : 91b464c0 (trace test priorités → none), 0903bbc3 (root_command zone R3 ;
  Callback_Error_Diagnostic UTF-8), fb8cbad2, f923e9e3, a6ab44b3 (tests ; message mal formé réparé, masquage sensible
  conservé). rc=0 03:17:48, cli 3416 ; e2e et autres RC NON relevés (à vérifier par runner). Bind_Shortcuts (procédure
  publique ordinaire, out Original_Token / Provider_Name String_Type) NON migrée → question. Signalé : concaténations
  non bornées de 3-7 textes appelant (> 2 Gio) dans *_Raised_Message, Register_Shortcut_Provider → représentabilité,
  à joindre à Q-U5e-17 (famille capacité) ou au rapport.

## Position Q-U5e-R3 (Bind_Shortcuts, écrite AVANT l'avis Astra)
Préférence : (b) une fonction qui rend un record privé avec lecteurs (patron A-U5e-7.2 + nouvelle fonction et nouveau
type) — ou, plus petit, réutiliser un porteur existant (Callback_Text de Shortcuts.Handle.Callbacks n'est pas à
réutiliser : interdit inter-paquets). Question humaine dans tous les cas (entités publiques nouvelles).
- Vivants : Astra 379f6c18 (Bind_Shortcuts) + Terra 6.1 R3 r1.
- Avis Astra 379f6c18 (Q-U5e-R3, aveugle, lu APRÈS ma position) — archivé : Bind_Shortcuts doit rester PUBLIQUE
  (exemple command-shortcuts:160, llr_20_shell.58 décision humaine) ; (a) Shortcut_Text privé + Value, seules les 2
  sorties changent. DIVERGENCE avec ma position (b) record de résultat → Q-U5e-18 au parent.
- R3 r1 67986d34 (archivé) : SHIPS 6/6 (Bind_Shortcuts exclue, Q-U5e-18). R4 Sonnet lancé (diagnostics + erreurs de parse ; e2e RC capturé = vaut aussi pour R3).
- R4 (Sonnet a0e4190d, archivé) : 11d9b1ee c9409836 83e82c4f ; test rc=0 04:01:36 (cli 3419), e2e 0, check-client 0,
  trace/validate/spark/truncation 0 (RC capturés). Aucune entité publique. `with Conversion_Boundary` retiré de
  root_command (Conversion_Boundary sans consommateur → R7). Nouvelle occurrence du motif concaténation non bornée
  (Names) signalée. Vivants : Terra R4 r1 + R5 Sonnet.
- R4 r1 e15d96fc (archivé) : incomplète (root_command 2/3 non lisible) ; P2 Contains quadratique → remplacé par Ada.Strings.Fixed.Index (ajouté à la file de R5). r1b root_command seul, tranches de 80 lignes numérotées, en vol (f402bbee).
- R4 r1b f402bbee (archivé) : SHIPS 19/19 tranches ; P2 Bind_Source_Elements Env_Value via Message_Text_Of (~6575, appelants 6992/7011) → zone R5, transmis. R4 SHIPS.
- R5 (Sonnet 5f937314) : 0305b287 (Contains → Index), 72ac114d (zone R5 ; Reading.Value UTF-8 jusqu'à Env_Value_Error), 1094494d (3 tests) ; build 0 ; gmake test en ARRIÈRE-PLAN au moment du rapport → relancé au premier plan pour la gate (rc= à capturer). 0 String_Type entre 5300 et 7300 ; 262 restants.
- R5 gate VÉRIFIÉE (rc=0 04:56:32 dans le log ; e2e/check-client/trace/validate/spark/truncation 0 rapportés ; cli 3422). Codeur archivé. Terra R5 r1 + R6 Sonnet en vol.
- R5 r1 274fa95d (archivé) : SHIPS (tranches 1/1, 13/13, 2/2) ; P2 nom de fournisseur non-ASCII non vérifié → file de R6. R5 SHIPS.
- R6 (Sonnet 2774fbfe, archivé) : 295bbfc0 (suggestions, early exit, Run_Core, complétion ; Exit_Code depuis
  Ada.Command_Line.Exit_Status, `with String_Types.Command_Line` retiré ; Run_Ingress répare l'argv comme avant),
  20a3272d (test nom de fournisseur), 1b4dde01 (4 tests). rc=0 05:50:56 VÉRIFIÉ, cli 3427 ; e2e/client/trace/validate/
  spark/truncation 0. String_Type restant dans root_command : Bind_Shortcuts seul (.adb 589-590, 7562-7563 ; .ads
  581-582). String_Type_Text / Conversion_Boundary encore cités par text_seam.ads, shortcuts.ad?, ingress_tests.adb.

## HANDOFF (2026-12-29 ~06:00, contexte orchestrateur long — à jour)
État : branche feat/utf8-u5e-root-rest rebasée sur main b8fae578 ; HEAD 1b4dde01 (+ docs). Sous-lots :
- oracle-passed (SHIPS + VPS 2bf45391 sur cb877f92) : C, E1, E2, E3, E4, E5a, E5b, E5c, E6.
- SHIPS, VPS à refaire sur la tête : R1 (SAUF capacité Set_Metadata, Q-U5e-17 en attente humaine ; R1 refus = 2 →
  prochain refus = Opus 5.5 ; fix déjà : 0609ec7a a3e996e6 5d691f77), R2, R3 (SAUF Bind_Shortcuts, Q-U5e-18 en attente
  humaine), R4, R5. R6 : commité, revue r1 à lancer/en cours.
- Restent : réponses Q-U5e-17 et Q-U5e-18 → codeur ; R7 : retirer Aclida.CLI.String_Type_Text et
  Aclida.CLI.Conversion_Boundary (vérifier les derniers usages : text_seam.ads, shortcuts.ad?, ingress_tests.adb),
  0 String_Type dans libs/cli/src ; puis run VPS complet (build-style ×2, prove, prove-diff ×3, coverage) ; puis Z :
  gate `closing` complet au VPS (preset closing, inclut test, check-client, 3 sondes, pre-review BASE=main), rapport
  final workflow/utf8-u5e/report.md (décisions A-U5e-1..18, O-U5e-1..12, écarts E-U5e-1..3, backlog Track 3/U5f),
  nettoyage local (worktrees utf8-u5e-proof/-e3fix/-e5afix, branches fix/*, backup/u5e-pre-rebase : accord), proposition
  à l'humain : retrait des 2 FIXED du ratchet SPARK_Mode (commit dédié), prêt à merger → parent.
- Règles clés : 1-46 ci-dessus ; relecteur = codex/gpt-6.1-terra high, revue par (commit, fichier) en tranches de 80
  lignes numérotées ; codeurs Sonnet (Haiku pour les petits) ; au plus 2 vivants ; git push interdit ; -j2.
- R6 r1 337e5453 (archivé) : DNS de procédure seulement (1 ligne masquée par l'outil, faux positif « Token ») ; ligne vérifiée par moi (root_command.adb:3259 Row_Token : Stored_String) → R6 SHIPS ; P2 covers (llr_15_diagnostics.8, llr_1_cmd.56, llr_20_shell.24) → R7. R7 Sonnet lancé (retrait String_Type_Text + Conversion_Boundary).
- R7 (Sonnet 9f593e1d, archivé) : a43973bc (covers llr_15_diagnostics.8, llr_1_cmd.56 ; complétion none : llr_20_shell.24 = revue), b5094f9c (Conversion_Boundary + String_Type_Text supprimés ; shortcuts → Text_Seam.Make_Error ; boundaries.md B-ARITY-1/B-SLICE-1 retirés) ; gates rc=0 (06:22) ; check-spark-mode PASS. String_Type actif restant : Bind_Shortcuts seul (+ commentaires ; docgen = U6). Vivants : Terra R7 + runner VPS complet.
- R7 r1 c7916f17 (archivé) : SHIPS ; P2 docs/proof/boundaries.md:194 : phrase encore au présent sur la conversion via la frontière retirée → à corriger avec les réponses Q17/Q18 (ou au rapport final). Références restantes aux paquets : documentation historique seulement.
- VPS run 867cd84c sur b5094f9c (E1-R7) : build-style ×2, prove, prove-diff common 8=8 / style 8=8 / cli 66=66 RC 0 → PREUVE R1-R7 ACQUISE ; coverage RC 2 : root_command.ads 0 → 2 (Same_Text :2264 et son usage :2324 jamais exécutés). Sonnet couverture lancé (+ P2 boundaries.md:194). Disque 60 %.
- Couverture root_command.ads (Sonnet 8a99df46, archivé) : Same_Text (:2263-2264) et Same_Entry (:2323-2324) = "="
  d'instanciation d'Author_Vectors / Metadata_Vectors ; AUCUN chemin réel (pas de "=", Contains, Find ; Post du
  conteneur par Element_Logic_Equal) → code mort à retirer. Options : Authors → Stored_String_Vectors ; Metadata →
  2 vecteurs parallèles (invariant de longueur, preuve VPS) ; égalité par défaut écartée (4 NEW dans l'arène). À faire
  EN UNE FOIS avec la réponse Q-U5e-17 (stockage de Set_Metadata). de72cfdc (doc boundaries.md:194) fait.
- Chemin critique : réponses humaines Q-U5e-17 et Q-U5e-18 → packet unique (capacité Set_Metadata + stockage
  métadonnées/auteurs sans égalité morte + Bind_Shortcuts) → revue → VPS complet → closing.
- A-U5e-17 = B et A-U5e-18 = B enregistrés. Vivants : inventaire R-CAP (Explore local) + Sonnet Bind_Shortcuts 908584f1. R-CAP codé après l'inventaire (Sonnet/Opus pour la preuve).
- Inventaire R-CAP (Explore, archivé) : 24 groupes. Liste initiale A-U5e-17 = lignes 1-9, 13-14, 16 (+17 couplé).
  Extras : 10 Set_Handler (Attach_Handler Pre Handler_Count < Max_Handlers, échoue même en remplacement), 11
  Add_Exit_Code sans Status (24), 12 Set_Section_Order (16), 15 Add dispatchant des fournisseurs de raccourcis
  (Pre'Class ou Result), 18 Add_Alias_For (64), 19 Add_Validator ×6, 20 Value_Vectors.Append, 21 Completion.Append, 22
  Add_Sensitive_Value, 23 Condition_Interface.Add, 24 Diagnostics (puits internes). FAIT : Add_Author sans borne mais
  Serialization.Set_Authors exige ≤ 64 (adb:10498) → 65 auteurs cassent __dump-registry → borne 64 en lot A.
  Nommage existant : Has_Declaration_Capacity (Boolean) / MAX_DECLARATIONS 64 ; Example_Count < Help.Max_Examples ;
  Command : Alias_Count < Max_Aliases (Post 'Old + 1), Get_Exit_Code_Count < Max_Exit_Codes or else Has_Exit_Code ;
  Context : Metadata_Count / Max_Metadata. Lots : A doc/métadonnées RC (1,6,7,8,17) ; B registres RC (2,3,4,5,9 [+10-12]) ;
  C Shortcuts/Completion (13,14 [+15,21]) ; D sérialisation/types/validation (16 [+18-24]). RC spec sans SPARK_Mode,
  corps Off → Pre = contrôles à l'exécution ; types contraints On → lot D le plus sensible en preuve.
- Q-U5e-19 (périmètre : extras 1-3) envoyée ; sans réponse : liste initiale seulement.

## HANDOFF R-CAP (2026-12-29, mis à jour — à lire par un éventuel orchestrateur remplaçant)
Décisions : A-U5e-17 = B, A-U5e-18 = B, A-U5e-19 = A (questions.md fin). Inventaire : section « Inventaire R-CAP »
ci-dessus (24 groupes, numéros de ligne à HEAD ~f7e468b5). Patron : `<Collection>_Count` public + Pre
`<Collection>_Count (…) < Max_<…> [or else <entrée déjà présente>]` + Post (variation exacte du compte) + tests (au
plein : refus par la Pre ; remplacement à capacité permis) ; noms alignés sur Command (Alias_Count < Max_Aliases),
Context (Metadata_Count / Max_Metadata), Root (Example_Count < Help.Max_Examples). Bornes : choisir des constantes
cohérentes avec l'existant (ex. Max_Authors = 64 de la sérialisation) — documentées.
Lots (un codeur Sonnet par lot, Opus 5.5 si preuve difficile ; revue Terra 6.1 high par tranches de 80 lignes) :
 R-CAP-A : Root_Command doc/métadonnées : Set_Metadata (+ redessin du stockage sans égalité morte : vecteurs dont
   l'égalité n'est pas requise ou déjà couverte, cf. couverture root_command.ads:2264/2324), Add_Author/Set_Authors (64,
   test du 65e), priorités de catégorie (remplacement), faits du man (Bugs/History remplacent), Store_Doc_Fact.
 R-CAP-B : Root_Command registres : Register_Value_Provider ×2, Register_Shortcut_Provider ×2,
   Add_Environment_Variable ×2, Add_Constraint ×2, Add_Subcommand ×5 (réutiliser Command_Count/Subcommand_Count et les
   Pre du Command), Set_Handler ×2 (remplacement à capacité), Add_Exit_Code (sans Status), Set_Section_Order (16).
 R-CAP-C : Shortcuts.Append ×2, Pre'Class de capacité sur l'Add abstrait (Static/File_Shortcut_Provider), Completion.Append.
 R-CAP-D : Serialization Add_Dump_* / Add_Doc_Fact / Add_Environment_Entity / Set_Environment_Entities,
   Translator_Failure.Add_Sensitive_Value, Condition_Interface.Add, puits de Diagnostics (cas par cas avec Astra :
   Pre prouvée par le framework si appel interne seulement).
 R-CAP-E (le plus sensible en preuve, specs SPARK On) : Add_Alias_For (64), Add_Validator ×6, Value_Vectors.Append.
Après R-CAP : run VPS complet ; puis Z (closing). Bind_Shortcuts (A-U5e-18) : codeur 908584f1 en fin de gate.
- Bind_Shortcuts (A-U5e-18, Sonnet 908584f1, archivé) : 1430c874 (Shortcut_Binding privé + Arguments_Of, Expanded_Of,
  Original_Token_Of, Provider_Name_Of, Outcome_Of), 045a17da (exemple), 203d72e1, 3f9880c9 (tests, llr_20_shell.58).
  gmake test rc=0 10:54:05 VÉRIFIÉ ; e2e, check-client, trace, validate, spark-mode, truncation OK (rapportés). PLUS
  AUCUN String_Type en code dans libs/cli/src (1 commentaire root_command.ads:2019). NON REVU (revue Terra à faire) ;
  VPS à faire (au run complet après R-CAP).

## REMPLACEMENT ORCHESTRATEUR (2026-12-29, accord parent) — point d'arrêt
- Tête : voir `git log -1` (commit docs qui suit 3f9880c9). Aucun sous-agent vivant, aucun run VPS en vol (dernier :
  867cd84c sur b5094f9c, terminé). Arbre propre.
- À faire par le remplaçant, dans l'ordre : (1) revue Terra 6.1 de Bind_Shortcuts (1430c874..3f9880c9) ; (2) R-CAP-A
  à E (§ HANDOFF R-CAP) ; (3) run VPS complet ; (4) Z closing + report.md final + nettoyage.
- Auxiliaires locaux (tous intégrés par cherry-pick, plus utiles) : worktrees utf8-u5e-proof (fix/utf8-u5e-e1-proof,
  7c6f426c, branche supprimée du bare VPS), utf8-u5e-e3fix (fix/utf8-u5e-e3-review, 59a3b2e1), utf8-u5e-e5afix
  (fix/utf8-u5e-e5a-review, f9972023) ; branche locale backup/u5e-pre-rebase (sauvegarde du rebase). Aucun n'a de
  slug VPS hormis e1-proof (déjà supprimé par le parent). Suppression locale possible (accord demandé au parent).

## ORCHESTRATEUR REMPLAÇANT DÉMARRÉ (2026-12-29 ~11:10, Opus 5.5)
- Lectures faites (notes en entier, questions A-U5e-17..19, plan, skills). HEAD d90270d2, arbre propre.
- Contrôle String_Type (mot entier) dans libs/cli/src hors completion-shells-* : 1 seul, commentaire
  root_command.ads:2019. Restent hors décompte (backlog U7, rapport) : `with String_Types` dans arguments.ads:137,
  arity.ads:55, parsing-lexer.adb:11, defaults.ads:44-45 (+ String_Types.Command_Line) ; identifiants hérités
  `String_Type_Array` (validation-effect_interface/concrete_effects), `String_Type_Info` (constrained-strings.adb).
- Lancés en parallèle (2 vivants) : revue Terra 6.1 high de Bind_Shortcuts (1430c874..3f9880c9) ; inventaire
  R-CAP-A à HEAD (lecture seule) pour le packet A.
- (parent 2026-12-29, consigne 47) Objectif U5e : libs/cli/src SANS AUCUNE dépendance à anystrings (U7 ne retire
  plus que les manifestes). Sous-lot dédié « AS » après R-CAP, avant Z : tout `with String_Types` mort ou remplaçable
  par Aclida.UTF_8 / libs/common → retiré. Renommage d'identifiants PUBLICS hérités (String_Type_Array…) = API →
  question humaine GROUPÉE via le parent. Irréductible avant U7 → justification au rapport. Inventaire ajouté à
  l'agent b599b236 (section ANYSTRINGS).
- Bind_Shortcuts r1 Terra 6.1 high e447be43 (archivé) : SHIPS (4 commits lus un à un). P2 (non bloquants, règle 21,
  à joindre au packet R-CAP-A) : U5E-01 aclida_shortcuts_tests.adb:1001 Test_Bind_Shortcuts_Binding_Readers taggé
  llr_20_shell.58 (fournisseur qui lève) alors qu'il teste une expansion réussie → retag vers l'exigence des lecteurs
  ou none ; U5E-02 :1010 jeton et nom de fournisseur avec la même constante Accented → deux textes non-ASCII distincts.
  BS : SHIPS, VPS au run complet.
- Inventaire R-CAP-A + ANYSTRINGS (Haiku b599b236, archivé, HEAD 73186001) — faits :
  - Metadata : Set/Get/Has_Metadata ads:1561/1565/1568 sans Pre/Post ; Metadata_Map ads:2589, Metadata_Vectors =
    SPARK.Containers.Formal.Unbounded_Vectors "=" => Same_Entry (ads:2342-2349) ; remplace si clé présente, tri par clé,
    SENSIBLE à la casse (adb:2551-2581 ; le Context est insensible) ; aucune borne côté root (Max_Metadata 16 = Context).
  - Authors : Set_Authors/Add_Author/Get_Authors ads:1548/1551/1554 sans Pre ; Author_Vectors ads:2285-2289 sur
    Stored_String "=" => Same_Text (ads:2282-2283) ; Max_Authors = 64 dans command-serialization.ads:199 (Pre dump :639).
  - Priorités : Set_Command/Option_Category_Display_Priority ads:2055/2060, getters :2065/:2070 ; Category_Priority_Vectors
    ads:2358 (formel, égalité prédéfinie) ; remplacement sensible à la casse (adb:1031-1057).
  - Faits du man : Add_See_Also :1787, Add_File :1801, Add_Standard :1815, Set_Bugs :1826, Set_History :1837,
    Add_Custom_Section :1848 (Pre : commande enregistrée + texte non vide) ; Doc_Facts ads:2602, Doc_Fact_Feed_Vectors
    (Ada.Containers.Vectors, SPARK On) ; Store_Doc_Fact adb:2875-2891 remplace Bugs/History (même Command_Id et Kind).
  - Couverture : lignes gnatcov du run 867cd84c décalées (rebase) : Same_Text ads:2282-2283, Same_Entry ads:2342-2343 ;
    "=" formel du générique utilisé seulement par "=" de vecteur et Contains : aucun appel. Root spec/corps sans SPARK_Mode.
  - ANYSTRINGS : 5 sites seulement. arguments.ads:137 → Character_Type seul (:1365) ; arity.ads:55 → Character_Type
    (:71,:308,:323,:328,:375) ; parsing-lexer.adb:11 → Character_Type (:56-58,:106,:281,:296,:298) ; defaults.ads:44 mort ;
    defaults.ads:45 → Exit_Status/Success/Failure (:114-118) → Ada.Command_Line. Character_Type = subtype de Character
    (string_types.ads:32) → remplacement par Character, sans changement de type. String_Type_Array :
    effect_interface.ads:59 PUBLIC, subtype de Text_Vectors.Vector (Indefinite_Vectors UTF_8_String) ; alias
    concrete_effects.ads:46 ; 5 fichiers de tests ; renommage = API → question groupée. String_Type_Info : corps seul
    (constrained-strings.adb:3212), 0 appelant externe → renommage interne.

## Position Q-U5e-RCAP-A (écrite AVANT l'avis Astra)
1. Stockage sans égalité morte : root_command (spec et corps sans SPARK_Mode) n'a pas besoin de conteneurs formels pour
   auteurs/métadonnées ; préférence : conteneurs dont l'égalité est prédéfinie (aucune fonction "=" utilisateur), p. ex.
   Indefinite_Vectors / Indefinite_Ordered_Maps sur UTF_8_String, ou Stored_String si son "=" est exporté par common ;
   à condition que ça ne casse pas la preuve (note antérieure : égalité par défaut → 4 NEW dans l'arène, à expliquer).
2. Bornes : Max_<C> au root = capacité du dump de la même collection quand elle existe (Max_Authors 64), sinon
   constante de config existante (Max_Metadata 16 ?) : un Root accepté par la Pre se sérialise toujours.
3. Compteurs publics : Author_Count, Metadata_Count, Command_/Option_Category_Priority_Count, un Doc_Fact_Count commun
   aux 6 faits (chemin commun). Remplacement à capacité : Set_Metadata (or else Has_Metadata), priorités (or else la
   catégorie déjà présente — lecteur public existant ?), Set_Bugs/Set_History (or else fait déjà présent : AUCUN
   prédicat public connu → nouveau prédicat = hors décision → question, ou Pre sans remplacement ?).
4. Casse : ne rien changer (root sensible, Context insensible) — hors périmètre, au rapport.
5. AS : Character_Type → Character et Exit_Status → Ada.Command_Line sans changement de type (vérifier que
   String_Types.Command_Line.Exit_Status est bien Ada.Command_Line.Exit_Status) = consensus ; String_Type_Info renommé
   (Type_Info_Of_String…) interne ; String_Type_Array (public) → question humaine groupée (renommer en Text_Array ou
   supprimer l'alias au profit de Text_Vectors.Vector).

## Avis Astra fef1a579 (Q-U5e-RCAP-A, aveugle, lu APRÈS ma position) — archivé
1. Auteurs → Aclida.Containers.String_Vectors.Vector (Max_Authors) (common, SPARK, string_vectors.ads:31-106) ;
   Set_Authors copie élément par élément ; métadonnées → tableau privé borné de Metadata_Entry + compte
   0 .. Max_Metadata, insertion triée sous la Pre ; supprime Same_Text/Same_Entry du root ; arène intacte
   (argument_arena.ads:73,652-660 : sa propre instanciation) ; prove-diff tranche.
2. Max_Authors = Serialization.Max_Authors (64) ; Max_Metadata = Aclida_Cli_Config.Max_Metadata (16) ;
   Max_Command_Category_Priorities 256, Max_Option_Category_Priorities 100, Max_Doc_Facts 1024 (partie visible).
3. 5 compteurs : Author_Count, Metadata_Count, Command_/Option_Category_Priority_Count, Doc_Fact_Count (commun) ;
   Set_Authors : Pre Length <= Max_Authors, Post = Length.
4. Set_Metadata : Pre `Has_Metadata or else Metadata_Count < Max_Metadata`, 'Old sur les RÉSULTATS (Root est un accès).
   Priorités et Bugs/History : AUCUN lecteur public n'exprime « déjà présent » (getters de priorité confondent absence et
   0) → compteur à filtre, ou prédicats Has_… = humain.
5. Anystrings : tout retirable sans changer de type public (Character_Type subtype de Character, string_types.ads:32 ;
   Exit_Status/Success/Failure = Ada.Command_Line, string_types-command_line.ads:37-40) ; corps aussi : arity.adb:389,
   arguments.adb:632. String_Type_Array et String_Type_Info : GARDER (aucune dépendance anystrings ; String_Type_Info
   = info du type chaîne contraint).
Comparaison : accord sur 2, 3, 5 (sauf noms hérités) et Set_Metadata ; stockage : j'adopte Astra (borné, SPARK,
cohérent avec Context) → O-U5e-13. String_Type_Info : interne, nom descriptif (« type chaîne ») → gardé, O-U5e-14.
DIVERGENCE/entité nouvelle → Q-U5e-20 : (a) remplacement à capacité des priorités et de Set_Bugs/Set_History (forme
du lecteur de présence), (b) String_Type_Array public (renommer ou garder) — question groupée parent (consigne 47).
- O-U5e-13 : stockage R-CAP-A selon Astra fef1a579 §1-3 (bornes : 64, Config.Max_Metadata, 256, 100, 1024).
- O-U5e-14 : String_Type_Info (corps seul) garde son nom ; anystrings retiré des 5 sites (Character, Ada.Command_Line).
- R-CAP-A lancé SANS les parties bloquées par Q-U5e-20 (priorités ; Pre de Set_Bugs/Set_History).
- R-CAP-A codeur Sonnet e97b2dbd lancé (auteurs String_Vectors 64, métadonnées tableau borné, Doc_Fact_Count + Pre des 4 Add_*, 2 P2 Bind_Shortcuts ; priorités et Set_Bugs/Set_History en attente de Q-U5e-20). Vivants : 1.
- R-CAP-A (Sonnet e97b2dbd) : 92cbcae8 (source), 59498d65 (tests), 8c033659 (P2 Bind_Shortcuts : retag none, « café ✓ » /
  « naïve ✓ »). build 0, gmake test rc=0 12:27:56 (cli 3432), truncation 0 ; e2e/check-client/trace/validate/spark-mode
  RC NON relevés → relance demandée au même codeur. Bornes : auteurs 64 (dump 64), MÉTADONNÉES 64 (test existant
  Test_Metadata_Insertion_Orders stocke 61 clés ; feed dump non borné, serialization.ads:858), faits 1024, priorités
  256/100 (main : non bornés, dump non borné ou absent) → info + question parent (borner un non-borné). Public :
  5 constantes, compteurs Author_Count, Metadata_Count, Doc_Fact_Count ×2, Command_/Option_Category_Priority_Count ×2 ;
  Doc_Fact_Count (…, Kind) expose Serialization.Doc_Fact_Kind (type existant, `with` public). Retirés : Author_Vectors,
  Same_Text, Metadata_Vectors, Same_Entry. Tests capacité `none` ; clauses LLR proposées (llr_21 dump, llr_14_doc_facts,
  llr_1_cmd) → consensus Codex en fin de R-CAP (règle 28).
- R-CAP-A r1 Terra 6.1 high a89acdc9 (archivé) : SHIPS (lecture partielle avouée ; tranches non lues = adb:31 `with`,
  adb:1704 commentaire, vérifiées par moi : triviales). P2 → packet R-CAP-B : U5E-1 tests de refus (doc_facts_tests:369
  et auteurs/métadonnées/priorités) n'établissent pas que l'Assertion_Error vient de la Pre → vérifier avant l'appel que
  la condition de capacité est fausse et après le refus que le compte est inchangé ; U5E-2 (doc_facts_tests:407)
  remplacement de Set_History à pleine capacité non testé.
- A-U5e-21 = B reçue (1024/4096/1024/1024, auteurs 64). Faits (moi) : la spec root avait déjà `with ...Serialization.Doc_Fact_Feed_Vectors` public (ads:88) et `private with ...Serialization` (ads:116) passé en public ; Serialization ne dépend jamais de Root_Command par conception (serialization.ads:22,42,76). Stored_String = Unbounded en privé (utf_8_storage.ads:65) → tableau de 1024 entrées ≈ dizaines de Ko dans le record alloué. Avis Astra demandé (élaboration).
- Position (avant avis Astra d4850beb) : acceptable tel quel — dépendance déjà publique via l'enfant (ads:88), aucun cycle (Serialization découplée du root par conception) ; pas de déplacement de type.
- R-CAP-A gate relancée VÉRIFIÉE (rapport rc) : e2e 0 12:32, check-client 0, trace-check 0, validate-reqs 0, check-spark-mode 0 PASS. Fix R-CAP-A confié au même codeur e97b2dbd : bornes A-U5e-21 + P2 U5E-1/U5E-2 (retirés du packet R-CAP-B).
- Avis Astra d4850beb (archivé) : aucun cycle (Serialization ne remonte jamais au root, corps compris ; enfant =
  instanciation sans corps) ; sens Root → Serialization voulu (serialization.ads:184, ADR-0024:86, ADR-0025:82) ; garder
  Doc_Fact_Kind en place. ACCORD avec ma position → O-U5e-15 (with public de Serialization dans la spec root accepté,
  au rapport).

## Position Q-U5e-RCAP-B (écrite AVANT l'avis Astra)
Registres du root : Register_Value_Provider ×2, Register_Shortcut_Provider ×2, Add_Environment_Variable ×2,
Add_Constraint ×2, Add_Subcommand ×5, Set_Handler ×2, Add_Exit_Code (sans Status), Set_Section_Order.
- Compteurs `<Collection>_Count` (+ surcharge à clé là où un remplacement existe, patron A-U5e-20.a) ; Pre
  `…_Count (Root, Clé) = 1 or else …_Count (Root) < Max_…` ; Post exacte.
- Add_Subcommand et Add_Exit_Code : RÉUTILISER les compteurs/Pre existants du Command (Subcommand_Count ?,
  Get_Exit_Code_Count < Max_Exit_Codes or else Has_Exit_Code) — aucun compteur nouveau si l'existant l'exprime.
- Set_Handler : remplacement à capacité (Attach_Handler a Pre Handler_Count < Max_Handlers même en remplacement →
  corriger la Pre d'Attach_Handler ou celle du root ; compteur à clé par commande).
- Set_Section_Order : Pre de longueur d'entrée ≤ 16 (tableau fixe), pas de compteur.
- Bornes : constante existante si la collection est déjà bornée en aval (config, Execution, Command) ; sinon 1024
  (précédent A-U5e-21), jamais inférieure à la capacité effective de main → info parent.
- Avis Astra d0c9865c (R-CAP-B, aveugle, lu APRÈS ma position ; archivé) — ACCORD sur tous les points → O-U5e-16 :
  Register_Value_Provider ads:399/414 → Value_Provider_Count (nouveau), Max_Value_Providers 1024 ;
  Register_Shortcut_Provider :514/:522 → Shortcut_Provider_Count, Max 1024, Post +Boolean'Pos(Is_Success(Result))
  (collision → rien ajouté) ; Add_Environment_Variable :895/:916 → RÉUTILISER Get_Env_Entity_Count (:935), Max 4096 ;
  Add_Constraint :1096/:1127 → RÉUTILISER Constraint_Count (:1146), Max 4096 ; Add_Subcommand ×5 (:1182-1260) →
  Command_Count < Command.Max_Commands (256) et Subcommand_Count (Root, P) < Command.Max_Subcommands (64), + handler non
  nul → Handler_Count < Execution.Max_Handlers ; Set_Handler :1294/:1302 → Handler_Count (Root) et (Root, K) délégués à
  Execution, Pre `Handler /= null and then (B = 1 or else C < Max_Handlers)`, ET assouplir Execution.Attach_Handler
  (execution.ads:163) pour le remplacement (couvert A-U5e-19 point 1) ; Add_Exit_Code sans Status :1640/:1657 →
  réutiliser Get_Exit_Code_Count/Has_Exit_Code du Command (24), même Post en aval (command.ads:373) ; Set_Section_Order
  :2073 → Max_Section_Order 16 publique, Pre Order'Length <= 16, Post égalité. Valeurs : écart mineur (moi 1024 pour
  les non-bornés, Astra 4096 env/contraintes) → je prends Astra (≥, aucune réduction). Flux dump adb:10502-10561.
- R-CAP-B : codeur Sonnet à lancer APRÈS le retour du fix R-CAP-A (un seul écrivain par worktree).
- R-CAP-A fix (e97b2dbd, archivé) : 3217b4d8 (bornes 1024/4096/1024/1024, auteurs 64), 7bb3f59b (U5E-1/U5E-2) ; gate 8 cibles rc=0 (test 12:57:39, cli 3432) ; bornes aval vérifiées non bornées (serialization.ads:858/906, docgen model:495). Lancés : Terra delta r2 + codeur R-CAP-B Sonnet.
- R-CAP-A fix r2 Terra delta d85f6738 (archivé) : SHIPS, 0 finding (U5E-1/U5E-2 corrigés, constantes = A-U5e-21,
  feeds aval non bornés). R-CAP-A SHIPS → VPS au run complet.

## Position Q-U5e-RCAP-C (écrite AVANT l'avis Astra)
Shortcuts.Append ×2 (vecteur privé de jetons UTF-8, Append déjà à Pre bornée selon l'inventaire) : compteur public
existant (Length ?) réutilisé + Pre `< Max` + Post +1 ; Add abstrait des fournisseurs de raccourcis (Static_ et
File_Shortcut_Provider) : `Pre'Class => Entry_Count (Provider) < Max_Entries or else <clé présente>` (remplacement
d'un doublon existant) — l'abstrait doit déclarer le compteur abstrait/primitif utilisé par la Pre'Class ; implémentations
utilisateur héritent du contrat (documenté spec + rapport). Completion.Append : idem patron. Bornes : ≥ capacité
actuelle, 1024 pour les non-bornés (précédent A-U5e-21).
- (parent, consigne 48) R-CAP-C Pre'Class : si elle exige une NOUVELLE primitive abstraite (obligation pour le code utilisateur) → question humaine avant commit, avec alternatives (primitive non abstraite à implémentation par défaut ; capacité portée par un compteur côté framework). Primitives existantes → couvert par A-U5e-19.
- Avis Astra 9591f818 (R-CAP-C, aveugle, lu APRÈS ma position ; archivé) : shortcuts/completion sans SPARK_Mode.
  Token_Vector.Append (shortcuts.ads:77) → réutiliser Length (:69), Max_Shortcut_Tokens = Integer'Max (4096,
  Aclida_Cli_Config.Max_Tokens) (lexer jusqu'à 10 000), Pre existante (octets) + Length < Max, Post +1 ;
  Entries.Append (:94) → Length (:86), Max_Shortcut_Entries 4096, Post +1 ; Completion_Result.Append
  (completion.ads:178) → Item_Count (:184, à déplacer avant), Max_Completion_Items 4096 — LIMITE : Items est un
  composant public concaténé directement par le moteur (completion-engine.adb:803) → borne d'Append seulement (rapport).
  Add abstrait (shortcuts.ads:161 ; Static :208, File :253 ; remplace la 1re paire de même jeton, casse comprise) :
  Astra propose 2 primitives ABSTRAITES nouvelles Shortcut_Count (Self) et (Self, Token), Pre'Class
  `K = 1 or else N < Max_Shortcut_Entries`, Post'Class `N = N'Old + S * (1 - K'Old) and then K = Natural'Max (K'Old, S)`.
  Accord avec ma position sur tout ; MAIS primitive abstraite nouvelle = obligation utilisateur → consigne 48 →
  Q-U5e-22 au parent. O-U5e-17 : Append ×2 + Completion.Append selon Astra (couverts).
- R-CAP-B (Sonnet ddcbde74, archivé) : e4c2a20e (source), e5185355 (tests) ; gate 8 cibles rc=0 (test 13:41:17, cli 3439).
  Public : constantes Max_Value_Providers 1024, Max_Shortcut_Providers 1024, Max_Environment_Variables 4096,
  Max_Constraints 4096, Max_Section_Order 16 (privé → public) ; compteurs Value_Provider_Count, Shortcut_Provider_Count
  (×2 : objet ET accès — déviation 1, formes in out), Handler_Count (Root) / (Root, Command_Id) ; réutilisés
  Get_Env_Entity_Count, Constraint_Count (+ Pre Root /= null, déviation 2), Command.Get_Exit_Code_Count. Aval :
  Execution.Attach_Handler Pre de remplacement + Post ; Command.Add_Exit_Code / Add_Subcommand Post exactes.
  Déviations à juger : 3 Parent_Id → Is_Registered_Command (déjà exigé en aval) ; 6 refus de capacité des handlers
  inatteignable (Max_Handlers 256 = Max_Commands 256 → à plein = remplacement ; clause `C < Max` jamais fausse → risque
  couverture au VPS) ; 7 Post Add_Environment_Variable +1 inconditionnelle ; 8 PAS de Post côté root sur
  Add_Subcommand ×5 (mon packet l'omettait ; la décision exige une Post exacte) → fix. LLR : tous `none`, clauses
  proposées (llr_20_shell, llr_1_cmd, llr_9_val, llr_7_exit_codes, llr_12_help) → lot LLR en fin de R-CAP.
- R-CAP-C (Sonnet 9897312c) : STOP avant edit (bon). Completion_Result.Append : llr_19_config.9 + commentaire
  completion.ads:147-149 « no limit on the number of candidates » → borne 4096 contredit une LLR et réduit la capacité ;
  appelants du moteur non bornables sans garde (completion-engine.adb:609 boucle sur Get_Completion_Values non borné ;
  :411/:548 bornés par R-CAP-A/B ; concaténations directes :574/:653/:802-803/:862) → FAIT QUI DÉMENT A-U5e-19 →
  Q-U5e-23 parent. Shortcuts Entries.Append : Static.Add adb:214, File.Add adb:315 ne peuvent établir la Pre sans
  Pre'Class (Q-U5e-22) ; Create/Load (adb:243-257) : callback utilisateur via Append public (contrat utilisateur).
  Config Max_Tokens = 1000 → Max_Shortcut_Tokens = 4096. Relancé sur points 1 (Token_Vector) + 4 (Post Add_Subcommand).
- R-CAP-B r1 Terra 13abe2f6 (archivé) : DNS DE PROCÉDURE (revue incomplète, aucun P0/P1) → PAS un refus (refus R-CAP-B = 0). P3 : doc Set_Section_Order (ads ~2224) annonce doublons/sections comme Pre non imposées → à corriger (doc). Lu : handlers Command_Id borné 1..Max_Commands, Add_Environment_Variable +1 cohérent. r1b sources seules lancée (1c88b0c5) ; tests e5185355 en revue séparée ensuite.
- R-CAP-B r1b 1c88b0c5 (archivé) : SHIPS partiel, 0 finding ; jugés : compteurs objet/accès cohérents (adb:2066, :10685), Post +1 env cohérente (adb:1958), Parent_Id présent (adb:1997) ; aucun null littéral (help-builder.adb:1329 indirect non retracé). NON lus à fond : Attach_Handler, Set_Handler/atteignabilité, Add_Exit_Code, Add_Constraint, Set_Section_Order → r1c 49c775b5 (4 sujets bornés, sur git show e4c2a20e). Leçon : Terra 6.1 ne finit pas un diff de 300 lignes de contrats → sujets ≤ 4 par relecteur.
- R-CAP-B r1c 49c775b5 (archivé) : SHIPS, 0 finding, 4 sujets lus à fond (Attach_Handler, Set_Handler/Handler_Count, Add_Exit_Code, Add_Constraint, Set_Section_Order : corps inchangés, contrats vrais). Refus de capacité des handlers ATTEIGNABLE si config Max_Handlers < Max_Commands (configurables indépendamment) ; non constructible avec les défauts (256/256) → test de refus impossible en config par défaut ; à surveiller en couverture VPS (clause de Pre). SOURCES R-CAP-B SHIPS (r1b + r1c). Revue tests e5185355 lancée (32c24c8a).
- R-CAP-B tests 32c24c8a (archivé) : SHIPS (7/7 tranches) ; P2 R1 handler remplacé par le même stub (tests:688), R2 description de code remplacé non vérifiée (:748), R3 fuites test env (:484) + P3 doc Set_Section_Order → file du codeur 9897312c. R-CAP-B SHIPS → VPS au run complet.
- A-U5e-22 = B reçue → sous-lot C2 (Entries.Append + Shortcut_Count + Pre'Class/Post'Class) : codeur Sonnet NEUF après le retour de 9897312c (un écrivain).
- A-U5e-23 = A : Completion.Append hors R-CAP → backlog Track 3 (rapport).
- R-CAP-C partie 1 (Sonnet 9897312c, archivé) : 954bdb57 (Token_Vector.Append : Max_Shortcut_Tokens = max(4096,
  Config.Max_Tokens=1000)), 35a43e4b (Post exacte des 5 Add_Subcommand), a0d0ca3a (tests), 75f68788 (doc
  Set_Section_Order, P3), a95e13f1 (R1 handler distinct, R2 description relue ; R3 : aucune libération possible
  — pas d'opération de libération de Root ni des handles avant KI-051 K8, commentaire). Gate 8 cibles rc=0 (test
  14:44:00, cli 3441 ; incident : 2 gmake test concurrents sur le même log, 2e valide). NON REVU (Terra à lancer).
- DÉFAUT AoRTE TROUVÉ (préexistant sur main) : Run sur un registre plein (Command_Count = Max_Commands, permis par la
  Pre d'Add_Subcommand) échoue sur la Pre de Command.Add_Subcommand (command.ads:585) en ajoutant les built-ins
  (Run_Core → Add_Builtin_Help_Subcommand ; root_command.adb:3430, 9955, 10047 : help, shortcut, dump-registry) →
  erreur à l'exécution atteignable par du code ordinaire. Avis Astra + question humaine (réserve de places = réduction).

## Position Q-U5e-BUILTIN (écrite AVANT l'avis Astra)
Réserver les places des built-ins : constante publique `Builtin_Command_Reserve` (nombre maximal de commandes que Run
ajoute) et Pre d'Add_Subcommand côté root `Command_Count (Root) < Command.Max_Commands - Builtin_Command_Reserve` (idem
handlers si les built-ins attachent des handlers) ; capacité utilisateur réduite de k → question humaine. Alternative :
Pre sur Run (`Command_Count (Root) <= Max - réserve`) — moins bonne (échec tardif). Garde « pas de help si plein » =
comportement silencieux, refusé.
- C2 (Sonnet 12744cd8, IDLE, vivant) : STOP avant edit (bon). Plan réalisable dans shortcuts (Static.Add/File.Add
  établissent la Pre d'Append ; restauration de File.Add conforme ; défaut : List (Shortcut_Provider'Class (Self))).
  BLOQUEUR : Handle_Shortcut_Add (root_command.adb:3236, built-in `shortcut add <token> <expansion>`) appelle Add avec
  un jeton de l'utilisateur final → doit établir la Pre'Class. Position (règle 16 : diagnostic ordinaire au point
  d'entrée, pas une garde défensive) : avant Add, si Shortcut_Count (P, Tok) = 0 and then Shortcut_Count (P) >= Max →
  Builtin_Failure / Shortcut_Failure existants avec un message « fournisseur plein » (msgid nouveau ? .pot) + test.
  Question complémentaire envoyée à Astra 5550b799.
- Avis Astra 5550b799 (archivé). (1) shortcut add : ACCORD avec ma position → O-U5e-18 (prédicat exact avant Add,
  Builtin_Failure/Shortcut_Failure, msg existant « cannot add the shortcut '{0}' » + 1 msgid note « the shortcut
  provider is full », .pot régénéré, test via Run) → envoyé au codeur C2 12744cd8.
  (2) Built-ins : Run peut ajouter 5 commandes filles de la racine + 5 handlers (help/version si ≥ 1 enfant applicatif,
  adb:3429-3475 ; completion/__complete si complétion activée (défaut), adb:9954-10027 ; __dump-registry toujours,
  adb:10041-10049) ; idempotent à configuration égale (adb:7289-7308, 7846-7896) ; Register_Builtin_Shortcut_Command :
  4 commandes, 1 enfant racine, 3 handlers (adb:10854-10897) ; Run ajoute aussi une définition --help PAR commande
  (adb:1654-1662, 2988-3008) et des exemples (help 3, completion 5) → minima Max_Examples ≥ 5, Max_Options ≥ 2.
  Déclarations capturées : 6 places internes déjà réservées (adb:1923-1930). Options : (a) réserve consommable sur
  3 compteurs (commandes 250, enfants racine 59, handlers 251 par défaut) ; (b) Can_Run sur Run ; (c) installation au
  constructeur ; (d) quotas utilisateur + stockage physique agrandi. Astra : (a). Moi : (a) (accord). Réduction de
  capacité → Q-U5e-24 au parent.
- R-CAP-C partie 1 revue c75ad7ec (archivé) : SHIPS 0 finding, 5 diffs lus ; NON établi : tous les appelants de Token_Vector.Append établissent la nouvelle Pre (argv utilisateur dans shortcut add, Bind_Shortcuts, Load) → revue ciblée 035d489e (P1 si une entrée utilisateur viole la Pre).
- Revue ciblée 035d489e (archivé) : SHIPS, 0 finding : tous les appels de Token_Vector.Append établissent la Pre (shortcut add adb:3233 : argv borné par le lexer à Max_Tokens - 1 avec diagnostic Error_Too_Many_Arguments, lexer.adb:140-174/886-963, et Max_Shortcut_Tokens >= Max_Tokens ; exemples constants ; Bind_Shortcuts utilise Str_Vec.Append dimensionné adb:712-721 ; Load = callback utilisateur). R-CAP-C partie 1 SHIPS → VPS au run complet.

## Position Q-U5e-RCAP-DE (écrite AVANT l'avis Astra)
D : flux de sérialisation (Add_Dump_*, Add_Doc_Fact, Add_Environment_Entity, Set_Environment_Entities) appelés
seulement par le dump handler du root → Pre dérivée des bornes du root (Max_Metadata, Max_Doc_Facts, Max_Environment_
Variables…) que le framework prouve ; compteur public seulement si le flux est public ET alimentable par l'appelant ;
Translator_Failure.Add_Sensitive_Value (append non vérifié) et Condition_Interface.Add : patron compteur + Pre + Post ;
puits de Diagnostics : cas par cas (Pre prouvée par le framework si interne seulement, A-U5e-19).
E (specs SPARK On, preuve sensible) : Enumerations.Add_Alias_For (64, raise de conflit existant → hors capacité ?),
Add_Validator ×6 (types contraints, Validator_List Off), Value_Vectors.Append : compteurs existants (Length,
Alias_Count ?) réutilisés, Pre `< Max`, Post +1 ; preuve VPS.
- A-U5e-24 = A + consigne « collections non bornées » (règle 49 : aucun nouveau stockage borné physique en R-CAP-D/E ; entrée backlog Étude au rapport ; inventaire à déléguer avant clôture). Sous-lot BI (réserve built-ins) après C2. Point : R-CAP-A a introduit un tableau privé borné (métadonnées 1024, O-U5e-13) → signalé au parent.
- Avis Astra 6acf16e5 (R-CAP-D/E, aveugle, lu APRÈS ma position ; archivé) — stockages existants conservés (règle 49) :
  D1 Serialization (public Off/Off ; l'application peut construire un dump) : Add_Dump_Arg :531 (tableau 71 existant,
  Arg_Count/Max_Registry_Args, Post +succès) ; Add_Dump_Example :542 (Example_Count, Max_Dump_Examples = Max_Commands *
  Max_Examples) ; Add_Dump_Metadata :550 (Metadata_Count, 1024) ; Add_Dump_Hook :566 (Hook_Count, Max = Hooks.Max_Total_
  Hooks ; borner aussi Options.Hooks.Length à Make_Dump_Input :491) ; providers :576/:581 (1024) ; contraintes :588 et faits
  :600 (4096) ; Set_Authors :638 (exposer Author_Count) ; environnement :651/:656 (4096). Root dump handler adb:10466-10584
  doit prouver les Pre (compteur destination = éléments parcourus). Signalés : raise dans la Pre du constructeur (:501),
  double append public Add_Builtin_Command :596.
  D2 Translator_Failure.Add_Sensitive_Value :64 (privé, root seul ; vide ignoré ; borne à justifier par les entrées
  cumulées adb:4452/4463/6982, diagnostic à l'entrée) ; Condition_Interface.Add :231 (public ; paire (Arg, Role)
  dédupliquée ; Length + surcharge à clé, Max_Involvements 4096).
  D3 Diagnostics (public Off/Off) : Append :296, Append_New :299, Record_Reported :331, spans :130, aides :144/147, notes
  :149/152, différés :183/190, highlights :172, masqués :140 ; Max_Diagnostics 4096 etc.
  E1 Add_Validator ×6 (integers:781 floats:763 fixed_point:764 modular:762 strings:1038 enumerations:764 ; Max_Validators
  1024 ; Get_Type_Info.Validator_Count réutilisé ; handle étranger : non-effet dans la Post).
  E2 Add_Alias_For (enumerations:853 ; map 64 ; Assertion_Error adb:1490 sur valeur incompatible → observateur public
  nécessaire = HUMAIN). E3 Value_Vectors (5 instances formelles non bornées exposent Append ; façade = HUMAIN).
  Accord avec ma position (D par flux avec bornes du root ; E compteurs existants) ; faits nouveaux → Q-U5e-25.
  Ordre : C2 → BI (réserve built-ins) → D1 → D2 → D3 → E1 → E2/E3 selon réponse → AS → VPS → Z.
- A-U5e-25 : tableau métadonnées 1024 gardé, en tête de l'étude au rapport. Ma question Add_Alias_For/Value_Vectors renumérotée Q-U5e-26.
- C2 (Sonnet 12744cd8, archivé) : 7d9125fe (Max_Shortcut_Entries, Entries.Append borné, Shortcut_Count ×2 non abstraits + redéfinitions Static/File, Pre'Class/Post'Class sur Add), fff63613 (Handle_Shortcut_Add : refus propre à plein), 8fcdc460 (.pot, regen_pot.sh --check 0), 80ffb187 (6 tests). Gate 8 cibles rc=0 (cli 3447, goldens inchangés). Remplissage Static 4096 : 4,3 s. Conversions classe-large dans les conditions de classe (GNAT). Revue + BI lancés.
- C2 revue Terra a936bf73 (archivé) : SHIPS. .pot : 1 seul msgid ajouté VÉRIFIÉ par moi (git show 8fcdc460 | grep ^[-+]msgid → « the shortcut provider is full », msgctxt note ; le reste = références #:). P2 U5E-01 PRÉEXISTANT : File.Add, si Load fournit des doublons d'un jeton, supprime la 1re occurrence et ajoute en queue → Lookup rend l'ancienne (politique « la dernière gagne » non tenue) → backlog (rapport) ou petit fix avec D1. C2 SHIPS → VPS au run complet.
- BI (Sonnet 92246351, archivé) : fa273635 (source), 6d2e7102 (tests) ; gate 8 cibles rc=0 (test après format 16:46, cli 3450). Public : Builtin_Command_Reserve 5, Shortcut_Tree_Command_Count 4, Shortcut_Tree_Root_Children 1, Shortcut_Tree_Handler_Count 3 ; Remaining_Builtin_Reserve (Root), Has_Shortcut_Command_Capacity (Root) ; Has_Builtin_Room en partie PRIVÉE ; 4 Compile_Time_Error de config dans la spec. Défauts 250/59/251 vérifiés par tests. Invariant Count + Reste ≤ Max (preuve à la main). Point 5 : rien à corriger (MAX_DECLARATIONS 64 + --help ≤ Max_Options 100). Revue + D1 lancés.
- BI revue Terra 581b7d9f (archivé) : SHIPS ; réserve conservative (garde help/version/completion même non installables maintenant → préserve les places pour un ajout ou une activation ultérieure) ; appels internes conformes ; second Register_Builtin_Shortcut_Command ne réinstalle pas. Compile_Time_Error : non bloquants pour la config par défaut (build rc 0). P2 → packet D2 : R1 tests des transitions (complétion activée après remplissage/après un Run ; fille ajoutée après un Run sur racine sans fille) ; R2 (shortcuts_tests:1637) cas limites isolés filles directes et handlers pour Has_Shortcut_Command_Capacity. BI SHIPS → VPS au run complet.
- D1 (Sonnet 9448c65c, archivé) : 9f1dae10 (Serialization : 8 constantes Max_Dump_* / Max_Environment_Entities —
  Examples 4096 = Max_Commands × Max_Examples, Metadata 1024, Hooks 128 = Hooks.Max_Total_Hooks, providers 1024 ×2,
  Constraints 4096, Doc_Facts 4096, Environment 4096 ; 9 compteurs publics avec Post <= Max ; root Max_* ALIASES des
  constantes de Serialization ; Pre/Post exactes sur tous les Add_* ; Set_Authors/Set_Environment_Entities/Make_Dump_Input),
  9cdea17d (File_Shortcut_Provider.Lookup en sens inverse : la dernière gagne ; Remove ne retire que la 1re occurrence →
  un doublon de Load peut survivre), 492144a8 (aclida_dump_capacity_tests nouveau). Gate rc=0 (cli 3455). Preuve à la
  main du handler de dump (commentaire). Point 7 : raise dans la Pre de Make_Dump_Input = échec de Pre nommé (pas une
  violation AoRTE en soi) ; Add_Builtin_Command public SANS borne, double append → borner dans D2 (patron).
- D1 revue Terra 20f2e11a (archivé) : SHIPS ; alias de constantes sans changement de valeur ; Post conformes ; nouveau fichier de tests enregistré ; Lookup inversé neutre sans doublon. Non vérifié à fond : borne globale des exemples et propriétaires des hooks dans le handler de dump. P2 R1 (dump_capacity_tests:324) : test de dump d'un root PLEIN sur tous les flux via __dump-registry (pas seulement les métadonnées) → packet D3 (couvre aussi le point non vérifié). D1 SHIPS → VPS au run complet.
- Étude collections non bornées : inventaire Sonnet c0983bb0 (archivé) écrit dans workflow/utf8-u5e/study-unbounded-collections.md (99 l., commit avec les notes) → entrée backlog du rapport.
- A-U5e-26 a=A (E2 Add_Alias_For : observateur + Alias_Count, raise supprimé), b=A (E3 rien). Ajouter la table d'alias (64) à l'étude.
- ÉCART E-U5e-4 : 9cdea17d (Lookup inversé, « la dernière gagne » pour les doublons de Load) codé sur un finding de revue SANS avis Codex aveugle préalable (règle 1). Règle déjà écrite dans la spec préexistante (shortcuts.ads:183-185, 249-250 « later Expansion wins ») ; LLR llr_20_shell.yaml:635 « last-wins » à confirmer. Avis Astra b9a7b171 lancé a posteriori. Au rapport : changement de comportement observable + écart.
- Avis Astra b9a7b171 (archivé) : avant 9cdea17d, après Add la nouvelle expansion devait gagner (shortcuts.ads:248-252,
  303-304 ; llr_20_shell.yaml:523-526, 549-554, 583-585 ; guide command-shortcuts.md:80-86) → 9cdea17d CORRIGE ce cas ;
  après Load seul, llr_20_shell.21 (yaml:577-579) exige une séquence ordonnée sans désigner le gagnant, la première
  gagnait de fait → 9cdea17d CRÉE une règle nouvelle observable (la dernière). Clause proposée sous
  hlr_7_cli_shell.2 si voulue. Changement visible d'un comportement public non décidé → Q-U5e-27 (règle 16).
- D2 (Sonnet 8514ba37, archivé) : e35f5050 (Add_Builtin_Command : Max_Builtin_Commands = 5 + Max_Subcommands = 69,
  Max_Builtin_Roles 5, Builtin_Command_Count, Builtin_Role_Count, Post pondérée ; Command.Subcommand_Count reçoit
  Post <= Max_Subcommands = modification d'une entité publique existante), 313ccfb1 (Remove retire toutes les
  occurrences, restauration si Save échoue), 0d68d649 (tests R1(c), R2, points 3-4). Gate 8 cibles rc=0 (cli 3460).
  STOP point 1 Condition_Interface.Add : 14 appelants (concrete_effects.adb:522-576, concrete_conditions.adb:365-404,
  typed_constraints.adb:300-306, constrained-strings.adb:2831-2833) bouclent sur Argument_Access_Array NON BORNÉ de
  l'application. STOP point 2 Add_Sensitive_Value : flux amont non bornés (env découpé Split_Element_Texts
  Limit => Positive'Last adb:4717 ; éléments de fournisseurs Bind_Source_Elements adb:6552/6563 ; Default_Count
  redéfinissable) → Q-U5e-28. R1 (a)(b) impossibles (pas d'Enable_Completion ; Disable définitif) ; R2 handlers non
  constructible (256 = 256). Clauses LLR proposées (llr_21 ×2, llr_20_shell ×2, llr_1_cmd).
- D2 revue Terra 80bb578c (archivé) : SHIPS ; Post pondérée EXACTE (max 3107 avec Max_Subcommands 512, sans débordement) ; Max_Builtin_Commands suffit ; Post de Subcommand_Count vraie ; Remove restaure le snapshot. P2 R1 (rollback : liste complète) et R2 (marqueurs/rôles dans le document) → file du codeur E 297dce35. D2 (points 3-4) SHIPS → VPS au run complet.
- E (Sonnet 297dce35, archivé) : b9911742 (Add_Validator ×6 : Max_Validators EXISTANT types.ads:57 passé de 16 (inutilisé)
  à 1024 ; compteur Get_Type_Info.Validator_Count réutilisé ; Pre < Max ; Post +1 si handle de l'instanciation, 0 sinon ;
  aucune entité nouvelle ; aucun appelant framework), 7c401a34 (tests validateurs + dump d'un root plein tous flux),
  abc95c9e (P2 D2 : liste complète, marqueurs/rôles ; révèle que l'ancien test ne créait pas l'arbre shortcut). Gate
  b9911742 8 cibles rc=0 (cli 3463) ; prove.sh cli --mode=check rc 0 454 s (génériques non couverts par -u : légalité
  via instanciations de test). STOP point 2 Add_Alias_For : appelant Register_Catalog_Aliases
  (completion-shells-arguments.ads:67, .adb:18-32, fichiers INTERDITS du périmètre) boucle sur Shell_Enums.Add_Alias_For
  (instanciation publique, table de 64 remplissable par un client) sans Pre → Q-U5e-29 (périmètre = humain).
- E1 revue Terra 70f87177 (archivé) : SHIPS ; Post conformes aux 6 corps, Validator_Count = vecteur rempli, Argument_Access not null, Max_Validators sans autre usage. Légalité SPARK de l'appel dispatchant dans la Pre → VPS. P2 → prochain lot de tests (E2) : R1 dump_capacity_tests:478 relier chaque rôle/marqueur à son objet JSON (3 sous-commandes) ; R2 :365 vérifier dans la sortie chaque flux rempli (fournisseurs de raccourcis, contraintes ; noms distincts des fournisseurs de valeurs). E1 SHIPS → VPS au run complet.
- AS (Sonnet 5917a1c5, archivé) : fd1b5fc3 (Character_Type → Character, arguments/arity/lexer), bae980a4 (defaults →
  Ada.Command_Line ; Exit_Code même type sous-jacent), c5160f89 (String_Type_Array → Text_Array, src + 3 tests).
  prove.sh cli --mode=check 0 (456 s) ; gate 8 cibles rc=0 (cli 3463). Grep : String_Types/Anystring = 4 commentaires
  (arguments.ads:148, context.adb:28, lexer.adb:60, lexer.ads:291) ; -w String_Type = 1 commentaire (root_command.ads:2345)
  → libs/cli/src SANS dépendance de code à anystrings (VÉRIFIÉ par moi : grep hors commentaires vide). Commentaires
  devenus faux (backend/Character_Type : arguments.adb, arity.ads, lexer.adb:60 ; examples relationships_demo_vcar
  citent String_Type_Array) → fix Haiku avec P2 E1.
- AS revue Terra 04f3923f (archivé) : SHIPS ; aucun usage de code d'anystrings ; pas de changement de comportement du lexer ; renommage complet. P3 docs/guide/reference/api-exit-codes.md:19 et api-command.md:73 (Exit_Code via String_Types.Command_Line) → ajouté au fix Haiku d49d4323. AS SHIPS → VPS au run complet.
- Fix Haiku d49d4323 (archivé) : 478929da (commentaires src sans « backend anystrings »), abcb5939 (exemples),
  10b4dcd5 (tests dump : chaque marqueur/rôle relié à son objet, chaque flux vérifié), becb3355 (guide reference
  api-exit-codes/api-command alignés). format 21:35, build 0, test 0 21:48 (cli 3463) ; trace-check avant format → VPS.
  RESTE (sous-lot G, docs) : 11 pages du guide avec du code exemple String_Types/To_String_Type (~60 lignes) :
  how-to/{command-shortcuts,customize-help,declare-exit-codes,man-pages,markdown-docs,shell-completions,
  translate-messages,validate-input}.md, reference/{api-help,api-i18n}.md, tutorials/01-getting-started.md.
- G (Sonnet 92a49983, archivé) : 9a04eed2 (11 pages du guide ; 0 String_Types/To_String_Type/String_Type/To_Latin_1 sous docs/guide) ; compilés hors dépôt rc 0 : tutoriel 01, customize-help, validate-input ; autres = fragments vérifiés sur specs. Douteux : validate-input Code_Point_Length (privé) → Wide_Wide_Strings.Decode'Length. Backlog U6 : exemples libs/cli/examples/env_vars et env_mapping utilisent encore To_String_Type / Code_Point_Length (compilent via anystrings des exemples). Revue Terra G lancée.
- G revue Terra 107c239f (archivé) : DNS avec SEUL un P2 → pas un refus (règle : P0/P1 seuls), G accepté ; P2 R1 api-i18n.md:46 « Param (Request, 1 .. Param_Count (Request)) » invalide → boucle sur Param (Request, Index) : fix au prochain codeur. Code_Point_Length : aucun équivalent public (Aclida.UTF_8 sans compteur complet) → Decode'Length acceptable.
- VPS run b9a7f14961b14aacb786167c257ee405 (runner 2a28bb8f archivé) sur 33bcb470 : build-style ×2 0, test-cli 0,
  prove 0 (2945 s), prove-diff common 0 / style 0 / **cli 1 : 70 = 66 baseline + 4 NEW** (command.ads ×2 Post
  d'Add_Exit_Code : Get_Exit_Code_Count = 'Old + Boolean'Pos (not Has_Exit_Code'Old) ; execution.adb Pre (invariant
  de boucle sur Engine) ; execution.ads Post d'Attach_Handler Handler_Count = 'Old + Boolean'Pos (not Has_Handler'Old)),
  **coverage 0** (root_command.ads résolu), reqs 0, **pot 1** (drift : décalages de références + msgctxt error ; à
  régénérer en fin de lot). Disque VPS 60 %. → réparation de preuve Sonnet (règle 23).
- Réparation preuve (Sonnet e9043f57, archivé) : NEW réels = command.ads:323:17 (Post Subcommand_Count <= Max, e35f5050)
  et :380:08 (Post compte d'Add_Exit_Code), execution.adb:95 (Pre), execution.ads:171 (Post Attach_Handler).
  9ca6801e (Predicate Length <= Max_Subcommands sur le sous-type privé Subcommand_Store), 7cf2563c (Add_Exit_Code : boucle
  de recherche seule + invariant, mutation après), 2fcc9d62 (Attach_Handler idem ; Has_Handler PUBLIQUE devient fonction
  expression — contrat visible plus précis, même sémantique), 6cf1c0eb (api-i18n.md boucle Param). --mode=check 0,
  build 0, test 0 00:42 (cli 3463), spark-mode 0. Risques : prédicat → obligations dans Update_Command/Initialize_Root ;
  commentaire du prédicat trompeur (à corriger). VPS prove + prove-diff ×3 + coverage lancé ; revue Terra en parallèle.
- Revue Terra réparation preuve 3ebe94b5 (archivé) : SHIPS ; remplacement de la 1re occurrence, ordre conservé ; Has_Handler même résultat ; prédicat jamais violé sur un chemin valide (construction vide, copies, Clear, Link_Subcommand avec Pre). P3 commentaire command.ads:777 → lot de petites corrections avant closing.
- VPS run 51fddb2f7ec74dd695f239ba9187be35 (runner 656ac614 archivé) sur b765983d : prove 0, prove-diff common 0 / style 0 / cli 0 (65 < 66 baseline : amélioration −1, mise à jour de baseline = décision humaine à la clôture), coverage 0 (91.19 %, none grown). .rc + head VÉRIFIÉS par moi (ssh). PREUVE ET COUVERTURE R-CAP-A..E1 + BI + D1-D2 + AS + G ACQUISES. Disque 60 %.
- A-U5e-27 = B → sous-lot DL (dédoublonnage à la création, première gagne) après L. Note : Load remplit via Entries.Append public (Pre Length < 4096 sur la longueur BRUTE) → « doublons non comptés » demande que Create charge dans un tampon puis dédoublonne ; le codeur décrit la limite brute.
- A-U5e-28 = A (D2.1, D2.2, D3 non bornés → étude/Track 3, rapport) ; A-U5e-29 = A (completion-shells-* DANS le
  périmètre depuis le merge outillage : la restriction du § Périmètre est levée) → sous-lot E2+DL (Add_Alias_For +
  Register_Catalog_Aliases ; dédoublonnage Load) après L. Restent ensuite : .pot, clôture.
- (parent, précision DL) « doublons non comptés » était une précision du parent, retirée : limite BRUTE de 4096 sur ce que Load renvoie (doublons compris) acceptée, pas de tampon ; spec : « Load may return at most Max_Shortcut_Entries entries, duplicates included; duplicates are then dropped, first wins » ; test à la borne brute.
- L (Sonnet c1b27152, archivé) : 25 clauses LLR sous HLR existantes (llr_1 .67-.69, llr_7 .21, llr_9 .40-.42, llr_12
  .34-.35, llr_14 .5, llr_17 .52, llr_20 .63-.70, llr_21 .30-.35) ; 35 tests retaggés ; llr_14.3 MODIFIÉE (« sans borne »
  → « jusqu'au budget Max_Doc_Facts », conséquence d'A-U5e-21) ; migration-map régénérée ; commentaire du prédicat
  corrigé. validate-reqs/trace-check/build 0 ; tests compilés (seuls des --@covers changent). meta.decision « consensus à
  consigner » → revue Codex aveugle lancée (règle 28). Puis E2+DL.
- L revue Codex fa728d2b (archivé) : DNS, REFUS L = 1 ; P1 F1 llr_12_help.34 (refus de Set_Section_Order laisse l'ordre antérieur, pas « sans ordre ») ; P1 F2 llr_17_env.52 et llr_9_val.40 (incrément à conditionner aux autres Pre / appel réussi). Revue incomplète (22 clauses non vérifiées) → revues par lots (lot 1 : llr_1/7/9/12/14 en vol). Fix des clauses après le codeur E2+DL.
- L revue lot 1 e9e16feb (archivé) : DNS → REFUS L = 2 → ESCALADE : fix L par Opus 5.5 NEUF. P1 : llr_9_val.41 (incrément à conditionner au handle de l'instanciation), llr_14_doc_facts.3 (Pre : capacité évaluée AVANT les contrôles nommés → réordonner les Pre ou conditionner), llr_1_cmd.69 (Run réussit sans condition → limiter à l'installation des built-ins côté capacité) ; P2 doc_facts_tests:358 Bugs remplacé non vérifié dans le dump. Lot 2 (llr_20/21) en revue (avant le fix, pour grouper).
- L revue lot 2 a870e490 (archivé) : DNS (même défaut systémique) : llr_20_shell.63 (Root /= null de la forme accès),
  .70 (remplacement + statut 0 dépendent du succès du fournisseur, échec de Save), llr_21.30 (Add_Dump_Arg/Hook peuvent
  échouer sous la borne ; Status non contraint), .31 (autres Pre de Make_Dump_Input), .32 (appel sans rôle exige une place
  de commande), .33 et .35 (saturation ≠ succès de __dump-registry) ; .64-.67, .34 non vérifiés ; clauses composées à
  séparer ; P2 llr_21.25 : Test_Root_Dump_Marks_Builtins n'asserte pas l'ABSENCE de rôle sur add/remove/list.
  → Fix Opus 5.5 (escalade) : réécriture SYSTÉMATIQUE des 25 clauses (gabarit : refus par la Pre quand compte = Max et
  autres Pre satisfaites, compte inchangé ; appel RÉUSSI sous la borne → variation exacte ; une obligation par clause ;
  aucune promesse de succès d'exécution entière), puis revue Codex par lots.
- E2+DL (Sonnet 54c53562, archivé) : 53425119 (Max_Aliases 64 devenu public, Alias_Count ×2, Is_Alias_Compatible ;
  Add_Alias_For Pre `compatible or else (Alias_Count (Alias) = 0 and then Alias_Count < Max)` — écart justifié : la
  formule du brief laissait écraser un alias lié à une autre valeur ; raise supprimé), 7847874f (Pre de
  Register_Catalog_Aliases, SUR-ESTIMÉE car 'Reduce imbriqué → GNAT BUG ; exacte avec le catalogue actuel ; seul appelant :
  aclida_completion_tests.adb:3708), b744fa65 (DL : Create charge dans un tampon puis garde la 1re ; Lookup direct, Remove
  simple), 66ee78ce (tests ; conflit testé sans appel), 5e0f5e10 (llr_11_constrained_enumerations .9/.10, llr_20_shell .71,
  .68 reformulée). Gate 9 cibles rc=0 (cli 3469, --mode=check 0). → revue Terra + fix L Opus.
- E2+DL revue Terra 3070190e (archivé) : SHIPS ; Pre de Register_Catalog_Aliases SÛRE mais refuse des appels légitimes (pwsh absent + 61-63 alias : 1 place suffit, la Pre en exige 4) → limite déclarée, au rapport ; dédoublonnage conserve l'ordre, quadratique ≤ 4096 ; restauration si Save échoue OK. P2 tests de conflit/65e sans appel → file d'Opus b4db2a05. E2+DL SHIPS → VPS au run de clôture.
- L fix Opus b4db2a05 (archivé) : 7fa55708 (Pre des adders de faits du man RÉORDONNÉES : contrôles nommés avant le budget — preuve VPS), 2cf64f89 (clauses réécrites : une obligation par clause, autres Pre énoncées ; 10 fichiers LLR), a719da7e (tests : assertions alignées sur les citations), ff57d33a (tests d'alias APPELLENT Add_Alias_For). validate-reqs 0, trace-check 0, test 0 05:30 (cli 3469). Revue Codex aveugle en 2 lots (A : llr_1/7/9/11/12/14/17 + 7fa55708 ; B : llr_20/21).
- LLR r3 lot B 15be3f37 (archivé) : revue NON FAITE (abandon, aucun finding) — pas un refus. Relancé en B1 (llr_20 ≥ .63, méthode clause par clause imposée) ; B2 (llr_21) ensuite.
- LLR r3 lot A 64415308 (archivé) : incomplet, seul P2 (llr_14.3 multi-obligations, clause PRÉEXISTANTE) → pas un refus ; 7fa55708 confirmé (contrôles nommés avant le budget, même conjonction). Relancé en A1 (llr_1/7/9/11, méthode clause par clause) ; A2 (llr_12/14/17) ensuite. Leçon : Terra 6.1 ne finit pas > ~10 clauses → lots ≤ 10 clauses, méthode imposée.
- (parent, consigne 50) Si un lot de revue LLR Terra 6.1 (≤ ~10 clauses) rend encore une revue incomplète : PAS de redécoupage → relecteur codex/gpt-6.2-astra thinking high (neuf, aveugle, lecture seule, même méthode clause par clause). Changement de PROFIL DE RELECTEUR (repli), pas escalade de codeur ; annoncé ici le cas échéant.
- LLR r3 B1 Terra 6c87a62e (archivé) : incomplet (1/22 clauses : .63 vraie, tests OK). CHANGEMENT DE PROFIL DE RELECTEUR (consigne 50, repli, pas escalade) : revues LLR restantes sur codex/gpt-6.2-astra high, méthode clause par clause. B1 → Astra (llr_20 clés 63-84 ; NB : clés YAML numériques, pas de champ id).
- LLR r3 A1 Terra 6803ceab (archivé) : incomplet (1 clause) ; P2 : llr_1_cmd.67, test root_command_tests:663 sans le cas parent NON racine à Max_Subcommands. A1 → Astra (repli, consigne 50).
- LLR r3 B1 Astra 829cfe58 (archivé) : COMPLET (22 clauses) ; rapport workflow/utf8-u5e/review-llr-b1.md ; 8 findings dont P1 F76 (llr_20_shell.76 : remplacement promis même si expansion vide → la spec renvoie un échec) et F84 → refus au niveau Opus (1er). Échelle : Sonnet ×2 → Opus refusé → retour parent (proposition : Opus neuf, correction mécanique des findings listés, confirmée par revue Astra bornée).
- (parent) accord anticipé : après A1, Opus 5.5 NEUF corrige mécaniquement la liste EXACTE des findings (review-llr-*.md), puis revue Astra bornée ; SHIPS → appliqué sans repasser par le parent ; P1 sur la correction → parent. A2/B2 revus par Astra dans la foulée.
- LLR r3 A1 Astra f24fe2ac (archivé) : COMPLET (21 clauses), rapport review-llr-a1.md, 7 findings dont P1 CMD-74 (complétion désactivée : completion/__complete non installés, places gardées). Opus NEUF lancé sur la correction mécanique B1 + A1 (accord parent anticipé).
- LLR r3 A2 Astra 319fa379 (archivé) : review-llr-a2.md, 4 findings (P1 llr_14_doc_facts.7). B2 Astra a21037d1 (archivé) : review-llr-b2.md, 11 findings (P1 llr_21.25 parent pour les rôles — clause préexistante → retirer la citation ; .31 No_Command ; .43 représentabilité). Tous transmis à l'Opus 487b0441 (correction mécanique), puis revue Astra bornée.
- Opus correction 487b0441 (archivé) : 586a9736 + 1a494167 (B1, A1), b6fdd7cf + 1453153a (A2, B2) ; nouvelles clauses llr_21 .49-.52 ; .25 inchangée (citation retirée) ; validate-reqs 0, trace-check 0, test 0 ~06:42 (cli 3471). → revue Astra BORNÉE aux findings (2 lots).
- Revue bornée Astra A2+B2 958296a0 (archivé) : SHIPS, 15/15 corrigés ; P2 R3-01 (dump_capacity_tests:679 : ordre marqueur → rôle prescrit par llr_21.49 non vérifié) → petit fix final.
- Revue bornée Astra B1+A1 a179dccf (archivé) : rapport review-llr-bounded-b1a1.md ; corrections OK sauf NOUVEAUX P1 dans les lignes corrigées : CMD-77-RESERVE (llr_1_cmd.77 réserve fausse si complétion désactivée tard), CMD-RUN-INSTALLATION (llr_1_cmd.76/.78/.79 installation promise même si Run s'arrête avant), F84-ARITE (llr_20_shell.84 appel de Add promis avec le jeton seul), F87-ARITE (.87 diagnostic de capacité promis sans expansion) → retour parent (règle de l'accord anticipé).
- (parent) décision L : A avec repli B automatique — Opus neuf borné (4 P1 + P2, R3-01) ; revue Astra bornée ; SHIPS → appliqué ; encore un P1 sur une clause → SUPPRIMER la clause (tests à none), lister au rapport (backlog traçabilité), sans retour parent. Clôture préparée en parallèle (diffs ratchet KI-052 et baseline cli 66→65 pour accord humain AVANT commit).
- Préparation clôture (Sonnet b574f130, archivé) : diffs workflow/utf8-u5e/closing-ratchet-ki052.diff (−2 : numeric_conversions .ads/.adb FIXED) et closing-baseline-cli.diff (−1 : command.adb « loop … mention Cmd », corrigé par 7cf2563c) ; accord humain demandé au parent (diff 2 conditionné au closing = 65).
- Opus L final cc0daaae (archivé) : f9dd4581 (llr_1_cmd .76-.79 avec conditions d'atteinte : Run non imbriqué, arguments sous la limite d'ingress ; .77 complétion désactivée avant le 1er Run ; llr_20_shell .84/.87 avec condition d'arité jeton + expansion), 515d30cd (tests : .69 liste complète, citations de llr_1_cmd.69 restreintes, R3-01 ordre marqueur < rôle). Aucune clause supprimée. validate-reqs 0, trace-check 0, test 0 07:05 (cli 3471). → revue Astra bornée finale.
- .pot régénéré (Haiku 219fb65c, archivé) : 2d984fff, seules les références #: (90/90), aucun msgid ; script réel tools/i18n_extract/scripts/regen_pot.sh, --check 0.
- Revue bornée Astra L final 7f453fbc (archivé) : SHIPS, 7/7 corrigés, 0 finding ; .70/.88/.89 confirmées sans
  expansion. SOUS-LOT L SHIPS (aucune clause supprimée). Base : main = origin/main = b8fae578 = base de branche
  (pas de rebase). → CLÔTURE : closing + ci-local-fast au VPS sur la branche ; baselines (ratchet −2, cli −1) en
  attente d'accord humain : si accordées après le closing, commit dédié puis re-run court des étapes qui lisent les
  baselines (prove-diff-*, check-spark-mode/ci-local-fast) sur la tête finale, documenté au rapport.

## HANDOFF CLÔTURE (2026-12-30, contexte orchestrateur ~620k — à jour)
- Tous les sous-lots SHIPS. Tête 4a779dd2 ; NON commités (branche gelée pendant le gate) : report.md (396 l.),
  plan.md, questions.md (A-U5e-30), ce bloc.
- EN VOL : runner Haiku 701b6ca6 : closing (preset) PUIS ci-local-fast au VPS sur feat/utf8-u5e-root-rest @4a779dd2.
- APRÈS le runner (dans l'ordre) : (1) vérifier moi-même .rc + head (ssh ~/remote-gate/feat-utf8-u5e-root-rest) ;
  (2) remplir report.md § 6 (tableau closing + ci-local-fast) ; (3) commits : docs(workflow) report/plan/questions/
  notes ; chore(spark) = git apply closing-ratchet-ki052.diff ; chore(proof) = closing-baseline-cli.diff SEULEMENT si
  prove-diff-cli du closing = 65 findings (sinon nouveau diff → parent) ; sha256 des 2 fichiers de baseline au rapport ;
  (4) re-run court sur la tête finale : prove-diff-common/style/cli (et autres prove-diff), reqs, dco,
  pre-review:BASE=main, ci-local-fast ; (5) message « prêt à merger » au parent (send_agent_prompt notifyOnFinish=false).
- Points envoyés au parent à confirmer (5 entités « sans décision dédiée », message du 2026-12-30) : sans objection →
  rapport § décisions sans l'humain.
- CLOSING run f322e3f376574c14b3936ff2c0338681 sur 4a779dd2 (runner 701b6ca6 archivé) : 24/26 RC 0 (builds ×5, test-cli,
  check-client, 3 sondes, e2e, prove, prove-diff ×7 0 NEW — cli 65 vs 66, flow, coverage 91,25 % none grown, reqs, pot,
  dco) ; **test rc 2** : docgen Test_Section_Accepts_1_To_9 CONSTRAINT_ERROR « aclida_docgen-errors.adb:112 invalid data »
  (enquête Sonnet lancée) ; **pre-review rc 2** : COMMITS (3 sujets « Revert "…" » : e2b5666c, 0aae5555, fa534a46) et
  MASKING (15 SPARK_Mode => Off explicites : arity.ads/.adb, execution.ads/.adb, execution-test_seam) → décision
  humaine (waiver ou réécriture). ci-local-fast run ae794f3728744e15899349132aa667c0 : rc 0. Disque 61 %.
  Baseline cli : 65 CONFIRMÉ à la preuve froide de clôture → condition d'A-U5e-30 (2) remplie.
- A-U5e-31 = A (waiver COMMITS,MASKING ; ordre : docgen → baselines + rapport → re-run court → prêt à merger).
- Enquête docgen Sonnet 3353648c (archivé) : UB du harnais — Must_Parse (docgen options_tests.adb:103) évalue Message_Image (Get_Error (R)) aussi sur Ok → lecture de la variante inactive (Discriminant_Check supprimé par aclida_docgen.adc) → E.Length invalide sous -gnatVa (errors.adb:112) selon la pile ; NON reproduit en local (HEAD et main, 100+ passages) ; docgen tests/Options/Errors inchangés par U5e → défaut PRÉEXISTANT latent. Fix test seulement (Sonnet lancé) ; production et retrait du Suppress → backlog U6.
- Fix docgen d440b58f (Sonnet b8bc54f0, archivé) : 4 helpers Get_Error gardés + test de régression ; docgen 314 tests, test 0 12:19. Baselines appliquées : 557fb78b (ratchet, sha256 a03a98cf…), 754b55e0 (proof cli, sha256 4a35ed9c…). Revue Terra d1b26d84 (archivé) : DNS P1 (Get_Value lus AVANT le test de variante : options_tests:108, json_reader_tests:481/1026…) → REFUS docgen-fix = 1 ; fix r2 Sonnet neuf lancé ; P3 test de régression opportuniste.
- Fix docgen r2 (Sonnet 3bd70640, archivé) : 913985e8 (Must_Parse : Get_Value dans un bloc après Assert ; json_reader_tests : 9 sites via helper Parsed_Document ; Assert de succès ajouté à Test_Read_Nominal_Authors_Facet ; P3 documenté). test 0 ~12:43. Revue Terra delta lancée.
- Revue Terra fix docgen r2 e8d5a523 (archivé) : SHIPS, tous les sites gardés. libs/*/src inchangé depuis 4a779dd2 → re-run court sans prove (prove-diff-* sur la capture du closing).
- Re-run court (runner 65aa5670 archivé) sur 98520978 : run 9c938914787247269ae1f41d68c36717 : test 0 (8 suites, 0 erreur ;
  cli 3471, docgen 314), prove-diff ×7 0 (ATTENTION : cli comparé à la capture FLOW du closing — « capture invocation
  differs … FIXED not reported » — verdict de preuve valide = celui du closing sur 4a779dd2, libs/*/src identique),
  reqs 0, pot 0, dco 0, **pre-review 2 : COMMITS FAIL (3 sujets « Revert "…" ») — COMMITS N'EST PAS WAIVABLE
  (tools/pre_review.sh:25, seul MASKING l'est) ; MASKING PASS (waivé)**. Run 1920af5f8d4e4bb6939908ab1b7fc53d
  ci-local-fast 0. Disque 61 %. → retour parent : A-U5e-31 inapplicable pour COMMITS.
- A-U5e-32 APPLIQUÉE : backup/u5e-pre-reword = 98520978 (locale) ; `git filter-branch --msg-filter` (sed sur la 1re ligne
  des 3 sujets exacts) sur e2b5666c~1..HEAD (214 commits, 0 merge) → nouvelle tête 4fe0b0f56818aa909ee7f14a7a24a220edde302c ;
  `git diff 98520978 4fe0b0f5` VIDE ; tree 98520978 = d885568ddaf162370f2a4b5aaa47deb867c8ee9c = tree 4fe0b0f5 ; nouveaux
  sujets : 53a698ed chore(spark): revert "…", 5fa19af5 chore(hooks): revert "…", 35b21d0c fix(argument-arena): revert "…" ;
  242 commits, 0 sujet non conforme, 0 sans Signed-off-by ; auteur/committer inchangés. refs/original supprimée.
- Re-run après reword 3041f06a979d434eb2a84b72abfd6410 sur 4e5a6678 (runner 0a4f6524 archivé) : pre-review 0, dco 0, reqs 0, test 0 — .rc + head VÉRIFIÉS par moi. LOT U5e PRÊT À MERGER.
