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
31. (brief U5e) Pas de branche-repère avec worktree VPS sans la signaler ; disque VPS > 85 % → prévenir le parent ;
    rien ne se supprime sur les hôtes sans accord humain (sauf corbeille > 85 %).

## Journal
- 2026-12-27 : lancement. Lectures (CLAUDE.md, AGENTS.md, migration-plan, reports U5c/U5d, questions U5d fin,
  notes U5d règles, KI-052, handoff parent 2026-12-27, mémoire). Fichiers d'état créés. Inventaire délégué.

## Agents en vol
- C : commit aca84da4 (codeur 9e9956dd archivé ; build/test 3348/3348/trace/reqs RC 0). Make_Example reste public
  (constructeur vivant : Root_Command.Add_Example, root_command.adb:3433,10250) — hors décision C, pas de question.
  Revue Terra r1 247fd27b SHIPS (archivé). Runner 5e1e38e9 (archivé) : run 0887d839, 1a64196d, prove/prove-diff-cli/coverage RC 0 vérifiés par moi (ssh .rc+.meta). C ORACLE-PASSED. Disque VPS 52 %.
- E1 : b6baa2cd + fix 3f6be959 ; r2 SHIPS. VPS run 94b110ac (3f6be959) : prove 0, coverage 0 (91.08 %), prove-diff-cli FAIL 19 NEW (environment.adb ×16, parameter_checks via value_providers.ads ×3). Réparation : Sonnet c568b411-a2b6-4722-869f-f0818f58b054 dans worktree utf8-u5e-proof, branche fix/utf8-u5e-e1-proof (depuis 3f6be959), à cherry-pick ; signalé au parent (worktree hôte aclida-fix-utf8-u5e-e1-proof à retirer plus tard, accord humain).
- E2 : e65feb1d..50bea18b. r1 DO NOT SHIP (test Raised_Text), r2 5c1fce41 DO NOT SHIP (tests non-ASCII des autres lecteurs : Outcome, Callback_Text ×5, Hook_Context covers none) → REFUS E2 = 2 → ESCALADE Sonnet d08eb469 (archivé) : bfbf679f, 7 tests non-ASCII (cli 3358). Terra r3 7be4a2a1 SHIPS (archivé). Run VPS E2 détaché cd0be5df11ab43cdb325c47761bc8f31 sur bfbf679f (runner 8c44c7f2 archivé ; à relire par un runner neuf : remote-gate-wait RUN=cd0be5df11ab43cdb325c47761bc8f31). VPS : clôture TG en cours → AUCUN nouveau run avant feu vert parent. Leçon : la règle « test non-ASCII par lecteur public » doit être DANS le packet codeur dès le départ.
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
