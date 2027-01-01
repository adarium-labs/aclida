# lot3b-rebased — notes

Lot 3b (décision humaine A7, 2026-12-01) : raccourcis KI-049/KI-050 + couverture des booléens typés T0, rebasés après
U7 (UTF_8_String seul, ADR-0045), à merger AVANT KI-051 K3.

- Base : main `287c7281` (= origin/main)
- Worktree : `/home/heziode/.paseo/worktrees/2sulhz1d/lot3b-rebased` (workspace wks_ac9d244245013628)
- Branche : `feat/lot3b-shortcuts-rebased`
- Sources lecture seule : `~/.paseo/worktrees/2sulhz1d/lot3b-shortcuts` (branche `lot3b-ki-049-050-shortcuts`,
  HEAD `bc718530`, base `ef352ec7`, état `workflow/lot3b-shortcuts/`) ; `~/.paseo/worktrees/2sulhz1d/lot3b-t0-coverage`
  (branche `lot3b-t0-booleans-coverage`, HEAD `03656608`). `.serena/project.yml` modifié = bruit.
- Parent : agent `f11b8c10-a373-497d-bbb0-5f52db897d2f` (serveur `srv_tKppX7rQUaTw`)
- Ouverture : 2027-01-01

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

## § Inventaire

Rapport Haiku c29e38df (2027-01-01), lecture seule, base 287c7281 vs source A bc718530 :
- 20 commits A : aucun absorbé par main ; 9 docs/plan, T1 (b8dfb16f bind ignore argv(1) = sous-commande ; d613ad5e
  built-ins installés avant le bind ; 36ff69ca tests), T2a (60384614, 01d69a99, 723a3c3b, 2f4c5d8c : reqs, décl.
  `Add_Shortcut`, CHANGELOG), T2b (617cdd1a, 8bec1ace tests ; 37d1440c corps `Add_Shortcut` + `shortcut add` routé ;
  2191e283 WIP `Try_Add`), T0 (7c95b147, 1f611dc2, 4ea45392 : 6 tests booléens typés).
- `git merge-tree 287c7281 bc718530` : 9 fichiers en conflit (CHANGELOG, migration-map, root_command.adb,
  handle-callbacks.ads, shortcuts.ads, shortcuts_tests.adb, typed_booleans_tests.adb, llr_8_parse_backlog (add/add),
  llr_20_shell).
- String_Type résiduel dans A : root_command.adb 615 occurrences, .ads 84, shortcuts.ads 27, callbacks 41, tests 50.
- Collision d'ID : A crée `llr_20_shell.62` (Add_Shortcut) ; sur main .62 = protocole `__complete` (9 refs tests).
- Main : `Shortcut_Binding` + lecteurs (A-U5e-18) déjà là (root_command.ads:640-691) ; KI-049 encore ouvert
  (Bind_Shortcuts adb:585-727 sans test sous-commande ; bind adb:7679 avant installation built-ins adb:7912-7940).
- API publique A : `Root_Command.Add_Shortcut` ×2 (prévu plan A1 + LLR) ; `Try_Add` public dans callbacks (WIP, non
  prévu).
- Source B (3 commits) = mêmes commits que T0 de A (hashes différents) → obsolète comme lot séparé.
- T2b restant : réécriture WIP F1/F2, prove-unit, validate-reqs, pre-review, format, revue r2. T3 : test `--`, aide
  `<token> [--] <expansion…>`, how-to, entrées KI-049/050.

### Position orchestrateur (écrite AVANT l'avis Codex)
Ré-application par tâche sur main neuve, pas de rebase commit par commit : 9 conflits dont le cœur (root_command.adb)
en String_Type sur ~600 lignes, un WIP à réécrire, collision d'ID ; un rebase produirait des commits intermédiaires
non compilables et une résolution de conflits équivalente à une réécriture. Sous-lots : R1 exigences (nouvel ID libre
llr_20_shell, meta.decision) ; R2 T1 fixes + tests ; R3 Add_Shortcut (UTF_8_String) + `shortcut add` + tests, Try_Add
gardé privé au corps (pas de nouvelle API publique) ; R4 tests T0 portés ; R5 T3 docs/aide/KI ; closing. Branche B
fermée (contenu dans R4). Provenance : chaque commit cite le hash source.

## § Décisions (O-n)
Avis Codex aveugle : codex/gpt-6.2-astra high, agent 102553cf (2027-01-01) — ré-application par tâche, aucun P0 ;
range-diff confirme B ≡ T0 de A ; garder .62 (__complete), nouvel ID libre (.97 si libre) ; backlog parse clé 1 occupée,
même traitement ; P1 `Try_Add` public = décision humaine, repli interne.
- O-1 (consensus) : ré-application par tâche sur main 287c7281, pas de rebase commit par commit ; chaque commit compile
  et cite le hash source ; aucune réintroduction de String_Type.
- O-2 (consensus) : branche B (lot3b-t0-booleans-coverage) non mergée à part ; contenu porté une fois en R1 ; branche
  gardée comme référence jusqu'à la clôture, son sort proposé au rapport (aucune suppression sans humain).
- O-3 (consensus) : `llr_20_shell.62` reste à `__complete` ; Add_Shortcut prend le prochain ID libre de llr_20_shell ;
  entrée backlog parse sur la prochaine clé libre ; meta.decision cite l'ancien ID qualifié par branche (bc718530).
- O-4 (consensus, ordre Codex retenu) : R1 T0 tests booléens typés ; R2 KI-049 (garde sous-commande/alias + built-ins
  avant bind + tests first-run, adaptés à Shortcut_Binding) ; R3 Add_Shortcut (spec+corps+routage `shortcut add`+
  exigences+tests en commit(s) compilables ; garder llr_20_shell.70 refus à capacité max avant Add, .84 remplacement
  même provider) ; R4 T3/KI-050 (test `--`, aide, exemple, guide, entrées KI) ; closing.
- O-5 (consensus codeur + Terra c5ee06be + orchestrateur) : F1 (diagnostic sur exception à l'installation/bind) reste
  sans test : aucun point d'injection sans nouvelle seam publique (= API non prévue → humain) ; risque couverture
  (gestionnaire non exercé) à traiter au closing (check-coverage), jamais par exemption sans humain.
- O-6 (consensus orch + Astra 5058062a) : Add_Shortcut refuse lui-même le token nouveau à capacité pleine AVANT Add
  (diagnostic du built-in préservé, .70), testé sur l'API à saturation (0 Add) ; pas de Pre de capacité publique.
- O-7 (consensus) : statut `approved` transitoire sur branche (engine/workflow/tasks/llr.md:47, D-3b-4) ; .20/.22/.23/.97
  passent à `implemented` (carte régénérée) dans le dernier commit avant le closing ; backlog KI-050 reste approved.
- O-8 (consensus) : nouveau format des collisions à l'enregistrement conservé (D-3b-2, spec § 8.3).
- O-9 ANNULÉE (fait démenti par une exigence existante) : « collisions avant capacité » violait llr_20_shell.87
  (main 287c7281, implemented : note « provider is full » quand cible pleine + token nouveau, sans exception pour
  collision). Leçon (rappel parent) : l'avis Codex doit être aveugle ET antérieur ; le relecteur d'un round ne compte pas.
- O-9' (consensus orch + Astra aveugle 4536c98d, accepté par le parent 2027-01-01, À LISTER AU RAPPORT DE MERGE) :
  ordre des refus de Add_Shortcut = capacité d'abord, puis nom/alias de sous-commande (cachées et built-ins compris),
  puis token d'un autre provider ; tout refus sans Add ni sauvegarde ; .97 l'énonce et cite .87 ; tout dispatch vers un
  provider protégé (Try_* ou helper interne).
- O-10 (consensus orch + Terra aveugle 36b217be, À LISTER AU RAPPORT DE MERGE) : synopsis `--help` de `shortcut add`
  = option A : exemple d'usage via `Add_Example` existant (`shortcut add ci -- commit --amend -x`) + description du rôle
  de `--` ; synopsis généré inchangé (`[ARGUMENTS]...`) ; écart au libellé du plan source (« help/usage `<token> [--]
  <expansion…>` ») : satisfait par le diagnostic d'usage et l'exemple, pas par le synopsis ; un synopsis personnalisé
  générique = API future, décision humaine hors lot. Goldens/dump docgen régénérés par libs/docgen/scripts/regen_fixtures.sh
  seulement ; deux chemins d'aide vérifiés à l'exécution.
- A-3b-1 (humain 2027-01-01, réponse Q1) : `Try_Add` = helper interne au corps de Root_Command, aucune API publique ; appliqué en R3.

## § Tâches en vol

## § Verdicts / refus
- R1 : codeur Haiku a6056bce → 758d15bb (3482 tests 0 échec, trace-check-code 0, pre-review TREE rouge à cause du run
  state non commité de l'orchestrateur, autres PASS). Revue Terra 6.1 34a9af8c : SHIPS, 0 finding. Refus 0.
- R2 : codeur Haiku 0d27250e → 9925b6dd + f158b35f (3490 tests 0 échec lancés depuis libs/cli/tests ; validate-reqs 0,
  trace-check-code 0, pre-review 0). Aucun changement d'exigence (.23 sur main couvre déjà précédence + ordre).
  Revue Astra 3f64ad28 : SHIPS, F1 P2 (diagnostic internal-error perdu si exception pendant installation/bind),
  F2 P2 (tests __complete/completion acceptaient une erreur), F3 P3 (covers .23 trop large). Fix Haiku 5ceccbed →
  8a2e4f2b + d227bdfb (3490/0, pre-review 0). Revue delta Terra 6.1 c5ee06be : SHIPS, F1-F3 FIXED. Refus 0.

- R3 : codeur Haiku 46002baa → 516df62e..1584086b (3502/0, validate-reqs 0, trace-check-code 0, exemples 0, pre-review 0).
  API publique : Add_Shortcut ×2 (Self in out / Root not null access ; Token UTF_8_String) ; internes Owning_Subcommand,
  Shadow_Message, Try_Add. Exigences : llr_20_shell.97 (ex .62 @bc718530), backlog llr_8_parse_backlog.5 (KI-050),
  .20/.22/.23 amendés (statut → approved). Revue Astra 5058062a en vol.
  Position orchestrateur AVANT avis (Q-a provider plein) : Add_Shortcut doit refuser le token nouveau quand
  Shortcut_Count = Max_Shortcut_Entries AVANT Add, même message que le built-in (.70) ; s'appuyer sur la conversion
  d'une violation de Pre'Class en échec = masquage, non AoRTE. Q-b : statut implemented → approved douteux si le code
  est livré (à vérifier contre requirements/README.md). Q-c : changement de message acceptable seulement s'il est exigé.
  Revue Astra 5058062a : DO NOT SHIP (refus R3 n° 1). F1 P1 provider plein → Add_Shortcut viole Pre'Class de Add ;
  F2 P2 assertion exacte du message de collision d'enregistrement perdue (test l.1665, covers none → .23) ; F3 P2 test
  de remplacement revendique .84 sans l'exercer (l.2933) ; F4 P2 sorties d'erreur sans oracle (adb 10881, 11041, 11046,
  token/expansion vides) ; P3 doc § 8.3 formats distincts.
  Fix Haiku e3e0b69f → 11f1c966, 4a36a23f, 037a6692 (3509/0, gates 0). Revue r2 Astra 62a09d61 : DO NOT SHIP (refus R3
  n° 2) : F1-F5 FIXED ; nouveau P1 la garde de capacité appelle Shortcut_Count (dispatch List de la cible) hors Try_* →
  exception propagée par l'API publique ; P2 priorité des diagnostics (cible pleine + token alias) ambiguë dans .97.
  → Escalade Sonnet 5.5 (règle c : 2 refus). Sonnet 2be9b209 → 7fa1cace, cb58ef9a, b508c3ba (helper interne
  Try_Refuse_Full ; 3513/0 ; gates 0 ; suite non relancée après format, pre-review FORMAT PASS). Revue r3 Astra
  a8226cfd : SHIPS, N1/N2 FIXED, 0 finding ; table des dispatchs tous protégés. R3 clos (refus 2, escalade Sonnet).

- R4 : codeur Haiku d028c73b → 4c4b5f8f..d01b6657 (7 commits ; 3516/0 ; validate-reqs 0 ; trace-check-code 0 ;
  pre-review 0 ; e2e non lancé, aucun golden concerné). `--` déjà géré par le parseur (adb:8283) ; diagnostic d'usage
  donne `[--]` ; .22 énonce `--` ; KI-049/KI-050 fermés. QUESTION codeur : synopsis `--help` de `shortcut add` reste
  `[ARGUMENTS]...` (généré des arguments déclarés). Statuts O-7 pas encore passés.
  Position orchestrateur AVANT avis : option A (Add_Example existant `shortcut add ci -- commit --amend -x`, synopsis
  inchangé, goldens/dumps docgen régénérés par l'outil du projet) ; B (positionnels token + expansion) change l'arbre
  du built-in et le parsing, hors portée d'un lot de portage ; C (cas spécial moteur d'aide) = dette.

- R4 suite (O-10) : même codeur → 81e14d85..17325595 (exemple built-in, goldens docgen par regen_fixtures.sh, O-7
  statuts implemented ; 3518/0, docgen 316/0, e2e 0, pre-review 0). Revue Astra 8e099bdc : DO NOT SHIP (refus R4 n° 1) :
  P1 llr_20_shell.20 (texte porté du source) promet Static_Shortcut_Provider.Add avec expansion UTF_8_String découpée
  aux espaces, alors que l'API de main prend un Token_Vector → statut implemented faux ; P2 test `--` ne vérifie pas
  les frontières des mots ; P2 covers .97/.22 trop larges (tests l.2554-2569) ; P3 KI-050 sans hash + présent
  historique ; P3 .22 dit Add_Example alors que le code fait Command_Example_Vectors.Append.
  Fix Haiku 76e857ae → 6a8c2a63..0762b8b1 (3524/0, gates 0 ; .20 réécrit sur Token_Vector, main avait la même erreur).
  Revue r2 Astra 797b26b8 : SHIPS, F1-F5 FIXED ; P2 tests --amend/--help peu discriminants (suite:2700, :2717) ; P2 test
  .20 sans sous-commande homonyme (suite:920) ; P3 known-issues:1223 trop absolu. Clause négative .23 identique à main,
  W-RS3 .22 préexistant (README:104 une obligation par énoncé) → backlog, non bloquant. Fix mineur + Terra delta.
  Fix Haiku a056aa56 → 9acaf519 + 956cdeca (3524/0, pre-review 0). Revue Terra 5700072b : SHIPS ; G2/G3 FIXED ; G1
  P2 résiduel (le test sans `--` utilise `ci --amend`, pas `ci commit --amend`) : ACCEPTÉ (O-11), listé au rapport.
  R4 clos (refus 1).
- O-11 (orchestrateur + Terra SHIPS) : résiduels P2/P3 non bloquants listés au rapport de merge, pas de nouveau round :
  G1 (forme `ci commit --amend` non testée telle quelle), test .20 ne couvre pas un provider déjà enregistré, W-RS3 .22
  (préexistant, backlog), F1 R2 sans test (O-5).

- Closing (runner Haiku 3d887669, tour injoignable → VPS heziode@paseo-agents, HEAD 2de6d97b) : run
  1eb79470b1464b0d8d1e892c848bce60 `failed gate_rc=1` : 25/26 étapes RC 0 (builds ×5, test-cli, test, check-client,
  probes ×3, e2e, prove cold, prove-diff ×7, flow, coverage, reqs, dco, pre-review sans waiver), pot RC 1 (références
  `#:` décalées). ci-local-fast run f4a8aa0a9bd94c0ea1f2976aa6ccbb40 ok (4457 s). Disque VPS 47 % → 53 %.
  Fix Haiku da5bb11f → 6edbdb37 (.pot seul, 89 lignes `#:`, 0 msgid changé ; toolchain 15.2.1 ; pas de .po).
- O-12 (orchestrateur, proposé au parent) : delta 2de6d97b..HEAD = libs/cli/po/aclida_cli.pot + workflow/ seulement →
  relance ciblée pot, reqs, dco, pre-review sur le HEAD final au lieu d'un closing complet.

- Relance ciblée (runner c36b5cc9) run c3d34d9df8364074991d7c09e76f3945 sur f4f8f3fb : pot, reqs, dco, pre-review
  RC 0, state=ok. Rapport READY-TO-MERGE : workflow/lot3b-rebased/report.md.

## § Pièges
- Run state modifié non commité pendant qu'un codeur travaille → pre-review TREE rouge : commiter notes/plan AVANT de
  lancer un codeur.
- Binaire de tests à lancer depuis libs/cli/tests (goldens en chemin relatif) ; ctx_shell détaché peut mourir sans RC
  → Bash au premier plan.

## § HANDOFF

### Journal
- 2027-01-01 : R1-R4 SHIPS, closing + relance ciblée verts, READY-TO-MERGE envoyé au parent.
- 2027-01-01 : ouverture, run state créé ; inventaire ; O-1..O-4 ; Q1 au parent ; R1 lancé.
