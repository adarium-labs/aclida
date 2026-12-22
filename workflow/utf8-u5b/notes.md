# utf8-u5b — notes de passation

Lot U5b (ADR-0045, `workflow/utf8-string-type/migration-plan.md` l. 47) : migration UTF-8 des unités `arguments*`
(3), `command.ad?`/`command-options`/`context*`/`prerequisites*` (12), `validation*` (19) de `libs/cli`, avec tests et
exigences ; reports U5a (`workflow/utf8-u5a/report.md` § e) : `Pre'Class => Length (Value) <= Argv_Limit` sur
`Add_Value_From_String`/`Add_Value_From_Ingress` d'`Abstract_Argument`, redéfinitions restées en `String_Type`
(arguments.ads:809, 822, 903, 1060, 1084 à la base U5a). Gate : `prove-diff CRATE=cli` au merge + `closing` complet.

Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5b`, branche `feat/utf8-u5b-arguments-command`,
base main = origin/main = `86640c81`. Rend compte au parent (agent `27a76fac-e9f8-40f6-9e39-e73bfba5e71e`).

## Périmètre (O-P-1, consensus parent + Astra b99effa8)
- Possédé : ces unités cli, leurs tests Ada, les traces `requirements/` nécessaires.
- Interdit : `tools/`, `Makefile`, `.github/`, tout `.gpr`, tout `alire.toml` (besoin → question au parent).
- `Short_Name` gelé pour U5c : ne pas le basculer ; ne pas toucher help/completion/serialization.
- Lot outillage `chore/tooling-gates` en parallèle, merge avant U5b : rebase sur main contenant l'outillage avant la
  clôture ; ne jamais prendre ses scripts candidats.

## Règles permanentes (humain/parent, lancement U5b 2026-12-15)
1. Délégation (humain 2026-12-14) : revue Codex à l'aveugle avant toute décision (Astra `codex/gpt-6.2-astra`
   thinking high pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour classification/atteignabilité),
   problème donné sans options ni recommandation. Avis identique au mien → je décide sans question, en O-U5b-n (verdict
   + faits), listée dans report.md § « Décisions prises sans l'humain ». Question OBLIGATOIRE (via le parent) seulement
   pour : merge ou push ; baseline ou exemption (PRE_REVIEW_ALLOW compris) ; API publique non décidée par le plan ou
   une ADR ; CONOPS ou nouvelle ADR ; fait démenti après une décision humaine ; toute DIVERGENCE moi/Codex. Échelle
   d'escalade épuisée : si une revue Codex bornée confirme la correction, elle s'applique.
2. Questions : en français, autoportantes (projet, lot et ce qu'il fait, comportement actuel avec exemple, ce qui est
   décidé, options avec coût/réversibilité/impact, recommandation, ce qui se passe sans réponse ; aucun sigle seul).
3. Rôles : codeur Haiku 5.5 neuf par tâche (profil Codeur) ; relecteur Terra neuf par round, à l'aveugle (diff + spec
   + décisions, jamais ma conclusion) ; seuls P0/P1 bloquent ; escalade 2 refus → Sonnet 5.5 neuf → 2 refus → Opus 5.5
   → parent. Au plus 2 sous-agents vivants à la fois ; archiver tout agent fini. Chaque prompt codeur exige Serena MCP
   (symbols overview, find_symbol, références, éditions par symbole, diagnostics).
4. Builds : tout build/test local sous `flock /tmp/aclida-heavy.lock` et `-j2` ; packet codeur commence par cette
   commande imposée ; build sans flock = refus du livrable. Versions vérifiées DANS `alr exec -- bash -c` depuis le
   crate. En local : compilation et tests ciblés seulement ; gates complets (gmake test, e2e, preuve multi-unités) sur
   le VPS par `gmake remote-gate`. Avant chaque commit et gate : `awk 'length > 120'` sur les fichiers modifiés (vide)
   + compilation des tests.
5. Preuve : tout codeur qui touche une spec, un contrat ou du code fantôme passe `prove-diff` de la CRATE ENTIÈRE (cli ;
   common et style s'il touche common) SUR LE VPS ou la tour ; le local n'est pas un verdict ; une revue ne remplace
   pas la preuve. Interdits : budget (--steps/Proof_Switches), Assume/Annotate, code défensif (Pre/sous-types/not null
   à la place des gardes), baseline ou exemption sans accord humain (diff exact). Rendre opaque ou isoler un lemme dans
   une petite unité privée est permis. Code inatteignable → humain. Jamais Ada.Strings.Unbounded pour stocker (si la
   preuve l'exige → question). Verdicts de preuve après `--clean`.
6. Gates distants : `gmake remote-gate REMOTE_ARGS="<hôte> <BRANCHE> <preset>"` — toujours sur la BRANCHE poussée,
   jamais sur un hash. Clôture : rebase sur main, puis preset `closing` sur la tour (créneau à demander au parent) puis
   `ci-local-fast`, ligne complète avec TOUS les ratchets ; vérifier moi-même chaque .rc et le SHA testé. Avant une
   clôture : `mv` (jamais rm) du `.proof-cache` et des `obj/gnatprove` du worktree de slug du lot sur l'hôte vers
   `~/remote-gate/u5b-proof-cache-backup/<date>/`, puis `.proof-cache` vide (sinon remote_gate.sh:526 le réensemence) ;
   clone partagé jamais touché. Gates détachés du TTY avec `env -u COLORFGBG` (setsid).
7. Attente : codeurs/runners attendent au premier plan en boucles bornées (`tail --pid` ou boucle sur .rc, < 10 min par
   appel), jamais de moniteur en arrière-plan avant de rendre la main ; jamais `pgrep -f` sur un motif de sa propre
   commande. Moi : pas de polling ; agent muet → vérifier .rc, git log, ps, puis relancer par send_agent_prompt.
8. Hôtes partagés (VPS paseo-agents, tour pc-amd-wsl) : rien ne se supprime sans accord humain (via parent) ; pas de
   `alr toolchain --select` ; pas de modif persistante.
9. Commits Conventional Commits, `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par
   fichier. Ni merge ni push vers main/origin. Pousser la branche vers les bares VPS/tour pour les gates : permis.
10. Pas de handoff à 120k tokens (humain 2026-12-15) ; notes.md à jour (décisions, agents en vol, verdicts, refus,
    prochaine action).

11. (parent 2026-12-15) Le lot outillage fait rendre RC 1 à `gmake prove-unit` dès qu'une unité a un finding, même
    en baseline. Dans les packets : `prove-unit` = diagnostic seulement ; verdict = `prove-diff` de la crate entière
    au VPS/tour. Jamais de critère « prove-unit RC 0 » sur une unité cli ayant des findings en baseline
    (command.adb, command-options.adb, command.ads).
12. (parent 2026-12-15, outillage T5) Toute unité AJOUTÉE sous libs/<crate>/src/ déclare son SPARK_Mode, spec ET
    corps (un corps n'hérite pas du On de sa spec ; sinon pre-review MASKING échoue). Ne PAS ajouter de SPARK_Mode
    aux corps existants qui n'en ont pas (ex. completion-shells-registry.adb) : sujet séparé porté par le parent.

13. (parent 2026-12-16, outillage fusionné, main = origin/main = d6ae9d44) : prove-unit RC 1/2 dès qu'un finding
    reste (diagnostic) ; étape `prove` de remote-gate FROIDE par construction (archive du cache du slug) → la partie
    « mv du .proof-cache avant clôture » de la règle 6 est CADUQUE ; `closing` gagne build-all-crates ; MASKING :
    SPARK_Mode explicite sur toute unité ajoutée (instanciation : `pragma SPARK_Mode (On);` de configuration) ;
    dérogation seulement `pre-review:BASE=main:PRE_REVIEW_ALLOW=<CAT>` ; `--resume` = même commit ET même commande ;
    gabarit runner : engine/workflow/runner.md § WAIT (y pointer les packets runner). Rebase sur d6ae9d44 confié au
    codeur Sonnet S2d-fix2 avant son gate VPS.

14. (parent 2026-12-16, gate-detach fusionné, main = 9c53ef20) : flux runner = `gmake remote-gate DETACH=1
    REMOTE_ARGS="…"` → `state=accepted run=<id>` ; puis `gmake remote-gate-wait RUN=<id>` répété (≤ 90 s par
    appel, sans ssh) ; décider sur la ligne `state=` ; plafond d'appels → rapport HANDOFF avec l'id, attente confiée
    à un runner neuf, rien relancé ; pilote mort → commande --resume du message. Idem local-gate. Tous mes packets
    runner passent à ce flux (engine/workflow/runner.md). Rebase sur 9c53ef20 confié au codeur S2b-1 avant son VPS.

15. (parent 2026-12-16) L'orchestrateur ne code plus lui-même, même un reformatage : tout passe par un codeur. Il a
    codé 3 fois inline (formats 340c2de4, value_providers_tests, et format du 16/12) : à ne plus faire.
    Packets : `gmake format` APRÈS le dernier edit et AVANT le commit, puis `git status` vide.

16. (parent 2026-12-17, arbitrage S1a-2) (1) Changement visible dans une spec PUBLIQUE non décidé → question humaine
    même si la revue le juge justifié ; privé/interne → consensus. FAIT : `Aclida.CLI.Env_Reader` est un
    `private package` (env_reader.ads:27) → Raw_Reading interne → décision par consensus. (2) AoRTE : pas de
    « inatteignable en pratique ». Atteignabilité théorique confirmée → borne prouvée en amont (Pre/sous-type ou
    diagnostic ordinaire au point d'entrée), jamais une garde défensive ; choix d'API/comportement non décidé →
    question humaine.

17. (humain A-U5b-10, 2026-12-17) Aucune autre unité ne prend de pragma `Assertion_Policy … Ignore` sans nouvelle
    question humaine (Value_Slices seule autorisée).

18. (humain via parent, 2026-12-18, SANS EXCEPTION) Toute décision qui n'est pas de la pure planification (forme
    d'API, contrat, interdit, test, classification) passe par un avis Codex À L'AVEUGLE AVANT d'être prise ;
    « application d'un précédent » ne dispense pas. Les décisions déjà prises sans avis restent marquées au rapport
    (relues par le parent au merge). Toute question humaine est ENVOYÉE au parent (send_agent_prompt) dès qu'elle est
    posée.

19. (parent 2026-12-18) Jalons (sous-lot clos, question humaine, blocage) → message explicite au parent par
    send_agent_prompt AVEC `notifyOnFinish: false` (sinon boucle de notifications) ; par
    send_agent_prompt. Résumés du parent (sans « Parent — ») : ne pas y répondre.

20. (parent 2026-12-18) Avant de lire un avis Codex, écrire MA position dans notes.md (comparaison aveugle).
    O-U5b-20 a été formée après l'avis Astra : écart noté au rapport.

## Journal
- 2026-12-15 : démarrage. `.proof-cache` ensemencé depuis le checkout principal (1,7 Gio ; obj/ non copié → reprouver
  common et style d'abord). Skills chargés, lectures faites. CLAUDE.md et parent-handoff non versionnés : lus
  dans /home/heziode/workspaces/aclida-next/ (parent : ne pas les copier). CLAUDE.md : GNAT 16.1.0 via sparklib, tout
  `.gpr` en `-gnatwe` (dev + release), binaire de tests appelé directement, pas de `alr build` racine dans libs/cli
  avant tests ; ligne `String_Type` de CLAUDE.md périmée par ADR-0045 (UTF_8_String).

- Exploration 1 (Haiku `a1d5dd27`, archivé) → exploration.md : 34 fichiers, SS 738 ; API publique quasi toute en
  String_Type ; consommateurs hors périmètre : help/completion/serialization (~1 057 SS), root_command (594), 57
  fichiers d'exemples, 2 docgen, 101 tests. Preuve : 23 lignes baseline (command.adb 16, command-options.adb 6).
- Précédent U5a (b3bfe398..2ec2323e) : ponts minimaux dans les appelants hors périmètre (root_command, 
  completion-shells-arguments, 37 fichiers d'exemples, docgen, tests). Tension : le brief U5b interdit
  help/completion/serialization → question probable au parent (pont dans l'API U5b vs édition des appelants).

- Exploration 2 (Haiku `4fd8840c`, archivé) → exploration-2.md : casse réelle dans help-builder (~20 sites : const
  String_Type, `I18n_Calls.Tr (Msgid : String_Type)`, `Length`), completion-engine:512 (vecteur), serialization
  (`String_Types.Is_Empty`/`&`), et REDÉFINITIONS des primitives d'Abstract_Argument dans
  completion-shells-registry.adb:42-58, 344-407 (profil imposé par la base → édition obligatoire si S1a).
- Ma position AVANT l'avis Astra (non transmise) : (1) ponts minimaux dans help/completion/serialization hors lignes
  réservées U5c, comme U5a l'a fait (completion-shells-arguments, root_command) → nécessite levée de l'interdit par le
  parent ; (2) composants de records publics en `Stored_String` + accès `UTF_8_String` ; (3) vecteurs publics →
  vecteur de `Stored_String` (réutiliser Stored_String_Vectors) ; (4) Wide_Wide inchangé (hors String_Type, YAGNI),
  sous-types à prédicat rebasés sur UTF_8_String ; (5) Pre'Class Argv_Limit, retrait Within_Limit + seams, tests
  adaptés ; (6) S1a primitives, S1b reste Arguments, S2 options/prereq, S3 command, S4 context, S5 validation, S6
  exigences, S7 clôture.

- Parent (2026-12-15, conditionnel à l'absence d'opposition d'Astra ffb0372b, sinon divergence à rapporter) :
  interdit help/completion/serialization LEVÉ pour les seules adaptations MÉCANIQUES imposées par les profils changés
  par U5b (redéfinitions dans completion-shells-registry, conversions aux sites d'appel), comme U5a. Restent
  interdits : tout Short_Name (getter, Character_Type, help-builder ~:398, completion-engine ~:337,
  command-serialization.ads ~:372, tests completion ~:524), toute migration de fond (U5d), tools/, .gpr, alire.toml,
  Makefile, CI. Chaque fichier hors périmètre touché → report.md § « Hors périmètre » avec la raison.

- Astra aveugle `ffb0372b` (archivé) : consensus sur 1, 3, 4, ordre ; 2 aligné sur l'ADR A9 (ma position initiale
  illégale : UTF_8_Storage est enfant privé). Faits nouveaux : (i) le Pre'Class `Length (Value) <= Argv_Limit` n'est
  pas garanti par les appelants (texte réparé ≤ 3 × Argv_Limit, ingress.ads:33-36) → Q-U5b-1 ; (ii)
  Bounded_Failure_Text promet une longueur exacte, impossible en coupant à une frontière UTF-8 → Q-U5b-2 ; (iii)
  `Argument_Specification` n'existe pas (c'est `Category_Description`, arguments.ads:185) ; `Stored_Value` déjà privé.
  Décisions O-U5b-1..5 dans report.md § c. Q-U5b-1/2 envoyées au parent.

- A-U5b-1 = (b) Pre'Class ≤ 3×Argv_Limit, Within_Limit retirés, repli (c) si prove-diff échoue (rapporté) ;
  A-U5b-2 = (a) Post ≤ MAX (7601c64e). S1a reste lié à Q-U5b-5 (son `Value` vient de la même chaîne parsée).

- A-U5b-5 = (a) pont privé de tranches dans root_command en U5b (d54d8bab) ; plan rechiffré ~10 j (21618afa).

- 2026-12-16 01:16 (parent) : client remote_gate de S2d mort après « launched prove » ; VPS HEAD 2c5f1fcb :
  build-dev/release, test-cli, e2e, prove = 0 ; prove-diff + pre-review non lancés. Codeur interrompu, relance
  --resume des étapes manquantes avec surveillance kill -0 (/tmp/u5b-s2d/vps2.log, pid2). Méthode retenue (parent,
  2026-12-16) : gmake remote-gate AU PREMIER PLAN seulement (setsid/nohup/& bloqués par l'allowlist, interdits) ;
  appel coupé ou client mort → lire l'état hôte (~/remote-gate/<slug>/*.rc, head= des .meta, .owner run=<e>-<pid>-<r>)
  puis relancer --resume sur la branche ; réservation qui bloque → attente bornée de son expiration, une relance.

- S2d Haiku `7d07bc3a` (archivé) : 2c5f1fcb + 155906d9 ; vérifié moi-même (hôte, head 155906d9) : build-dev,
  build-release, test-cli, e2e, prove, prove-diff common/style, pre-review = 0 ; prove-diff-cli = 1 (5 NEW :
  égalité Prerequisites_Equal non prouvée équivalence dans l'instance Prerequisites.Vectors). Tests 3162/3162.
  API à faire classer par Terra à la revue : Prerequisites.Vectors (enfant public, déplacé), `=` surchargé,
  Require_Unregistered_Predicate (nouveau, remplace un agrégat No_Handle), Satisfied/Failed/Raised_Evaluation.
  Hors lot : execution.adb, command-serialization.adb, 3 tests, exemples prerequisites/doc_producer_demo/showcase_app.
  Écart : Context.Prerequisite_State.Failure_Message reste String_Type (S4).

## En vol
- S2d-fix Haiku `1cb53e49` (archivé) : b1f6df83 + 9dceb773 ; 5 NEW → 2 NEW (step limit, Predicate_Name_Of,
  branche Custom_Predicate) au VPS ; a ajouté un enfant PUBLIC `Prerequisites.Equivalence` (non décidé) ; a rendu
  la main sur un job de fond (relancé) ; pas de Serena. Q-U5b-7 → A-U5b-7 (51ea1733) : pas de helper public, lemmes
  privés. Échecs de gate S2d : 2 → ESCALADE Sonnet 5.5.
- S2d-fix2 Sonnet `0e4e258c` (archivé) : d15886f6 (record privé à plat, égalité = conjonction Same_Text,
  Equivalence supprimé, API = 155906d9), branche rebasée sur d6ae9d44. VÉRIFIÉ hôte : 9/9 RC 0, head d15886f6,
  prove-diff cli 112 = baseline 112, NEW 0. Tests 3162/3162. S2d = oracle-passed en attente de revue Terra r1.
- Revue Terra r1 S2d `16c09134` (archivé) : SHIPS, 0 finding ; API a-e = A9 → O-U5b-6 (consensus). S2d FINI.
- 2026-12-16 12:01 : expiration d'auth Claude (orchestrateur + codeur c0a1c21d). État vérifié : branche rebasée sur
  9c53ef20, commits S2b-1 513f4852 + 4398dad2, run VPS détaché 0c5e9303… accepté/running. c0a1c21d relancé pour
  reprendre l'attente (remote-gate-wait), sans relance du run.
- S2b-1 run 0c5e9303 (head 4398dad2) : FAIL (prove-diff-cli 3 NEW dans value_slices-lemmas ; pre-review MASKING
  [SPARK_Mode Off ajouté dans un seam de test] + FORMAT). Corrigé en a73f6634 + e3d196a6 (local 3170 tests, prove-unit
  0/0 sur les 2 unités). Échecs de gate S2b-1 : 1. Re-gate demandé au même codeur (DETACH=1).
- À FAIRE JUGER par la revue Terra de Value_Slices (parent, 2026-12-16) : la branche fermée par `pragma Assert (False)`
  dans Lemma_Back_Covered — (1) lemme et branche bien Ghost (hors gnatcov, sans effet à l'exécution) ; (2) la branche
  ne peut-elle pas disparaître par restructuration (Pre plus forte, case sur sous-type) ; (3) aucune branche
  inatteignable dans le code non fantôme. Si (1) faux et (2) impossible → question humaine.
- S2b-1 re-gate run 9aaa2f1d : VÉRIFIÉ hôte 6/6 RC 0, head e3d196a6, prove-diff cli NEW 0. Codeur c0a1c21d archivé.
- Terra r1 S2b-1 `ea8dddb6` (archivé) : DO NOT SHIP. F1 P1 Post de Scalar_Slice sans contenu ; F2 P1 Post
  d'Octets_Before_Scalars non déterminante ; F3 P3 Assert(False) supprimable (Pre `Back <= Position`). Points parent :
  (1) lemme Ghost + Ghost=>Ignore → pas d'effet ni de couverture ; (2) branche supprimable → à supprimer ;
  (3) aucune branche inatteignable non fantôme. Pas de question humaine. Refus revue S2b-1 : 1.
- Fix r1 Haiku `75d2612a` (archivé) : 4187f2bf (F1, F2 prouvés ; F3 non appliqué, A-U5b-8 895d561e : P3, branche
  Ghost=>Ignore ; Pre renforcée → step limit) ; test fin de chaîne 😀 ; local 3171/3171, prove-unit 0/0. HANDOFF :
  run VPS 9b43f6ef… encore running.
- Terra r2 `e9124aa5` : SHIPS, F1/F2 CONFIRMED FIXED. Runner `8b6bd20d` : run 9b43f6ef head 4187f2bf : build-dev/
  release, test-cli, prove, prove-diff-cli (112=112) = 0 ; pre-review = 2 (FORMAT value_slices.ads seul). Format fait
  inline (gmake format, 1 fichier, build 0) → 340c2de4. Choix : re-gate build-dev/build-release/pre-review seulement
  (changement d'espaces ; prove/test couverts par la clôture).
- Runner `1ab7e5af` : run 60fafd0e, head d4592d6d : build-dev/release, pre-review = 0 (vérifié hôte). S2b-1 FINI.
- S2b-2 Haiku `9db2fac7` (archivé) : 4c73569a ; local 3176 OK ; HANDOFF run 3501bb37. Écarts signalés par le codeur :
  Text_Seam.To_UTF_8_Text (Pre non prouvée) pour valeurs sans origine/vides ; tests du TEXTE stocké manquants
  (--clé=é, délimiteur multi-octet, raccourci) ; Consistent_Occurrence public (String_Type → Value_Length) ; gmake
  format non lancé.
- Terra r1 S2b-2 `92beafb7` (archivé) : DO NOT SHIP. F1 P1 Text_Seam non prouvé pour implicites (Get_Implicit_Value
  String_Type) ; F2 P1 tests ne lisent pas le texte du CONTEXTE + cas manquants ; F3 P2 Consistent_Occurrence
  (Value_Length). Décisions orchestrateur : F1 → migrer Get_Implicit_Value(+setters/stockage) en UTF-8 maintenant
  (unité du lot) ; F3 → garder `Value`, type UTF_8_String seulement (ADR-0045) = O-U5b-7. Refus revue S2b-2 : 1.
- Runner `39f02c94` (archivé) : run 3501bb37 head 4c73569a : 8/9 RC 0 (prove-diff cli 112=112, e2e 0) ; pre-review
  FORMAT FAIL (root_command.adb + 3 tests) → transmis au codeur fix.
- Fix r1 Haiku `4561a085` (archivé) : 322350ec (format), 5b55131c (F3 type seul, F2 texte lu dans le contexte ;
  brut des champs 2+ non exposé par le contexte → S4), dadd7ff6 (Q-U5b-9). F1 NON fait. HANDOFF run ba1434e0.
  Écart à relire : Post de Classify_Occurrence réécrite avec un littéral "x". A-U5b-9 (10c131b5) : F1 → S2b-3 ;
  revue r2 sur S2b-2 + S2b-3 ensemble.
- Runner `27a21f1f` (archivé) : run ba1434e0 head dadd7ff6 : 9/9 RC 0, prove-diff cli 112=112 (vérifié hôte).
- S2b-3 Haiku `af294e10` (archivé) : 62a47996 (Get_Implicit_Value UTF-8, Set_Optional_Value → Containers.String_Vectors,
  stockage Stored_String_Vectors ; floats Implicit_Image par prédicat dynamique dans corps Off ; pas de test enum
  non ASCII) ; local 3181 OK ; HANDOFF run c3b20f41.
- Vérif parent (floats) : corps `Aclida.CLI.Types.Constrained.Floats` en `SPARK_Mode => Off` PRÉEXISTANT
  (1d8ae99c:floats.adb:27, inchangé, aujourd'hui l.28) ; aucun `SPARK_Mode` ajouté par 1d8ae99c..62a47996 (grep vide) ;
  comptes Off inchangés dans les 5 autres types. MAIS code nouveau dans ce corps : `Implicit_Image` (l.48-68, ex-corps
  de Display_Image) retourne `UTF_8_String` → contrôle dynamique du prédicat au retour (peut lever en théorie ;
  image ASCII). Préférence parent : lemme ASCII prouvé en SPARK On. → à arbitrer avec Terra r2 (point b).
- Terra r2 S2b-2+3 `eaaf04f7` (archivé) : SHIPS, F1-F3 CONFIRMED FIXED ; (a) branche Text_Seam de Lexed_Text non
  atteignable sauf texte vide ; (b) floats : Off préexistant, image ASCII, « frontière acceptable » ; (c) test enum non
  bloquant ; (d) pont correct. Règle parent plus stricte sur (b) → correctif choisi : produire le texte Float_IO via
  l'encodeur UTF-8 déjà utilisé par `Numeric.Image` (Image_Of Wide_Wide → UTF_8_String, précédent U5a
  numeric_conversions.ads:39), donc aucune conversion String → UTF_8_String contrôlée dynamiquement ; + test enum
  non ASCII. (Pas de lemme possible sur la sortie de Float_IO : aucun contrat de contenu.)
- Runner `ef17b0fc` (archivé) : run c3b20f41 head 62a47996 : 8/9 RC 0 (prove-diff cli 112=112) ; pre-review TESTS
  FAIL (3 tests implicites sans --@covers). Échecs de gate S2b-3 : 1.
- S2b-3 fix Haiku `f2a73d6d` (archivé) : a5c8cfd6 (Implicit_Image via chaîne de Numeric.Image : Wide_Wide →
  String_Types → Seam.Message_Text), 82d144a9 (covers llr_8_parse.46 ×4, test enum « été »). Local 3182 OK.
  VÉRIFIÉ hôte run 74c3ff7e head 82d144a9 : 9/9 RC 0, prove-diff cli NEW 0.
- Terra r3 delta S2b-3 `125e5d92` (archivé) : DO NOT SHIP. F1 P1 --@covers llr_8_parse.46 sans clause nommée (mon
  packet n'avait pas rappelé la règle humaine du covers partiel 2026-11-23 — LEÇON : la rappeler dans CHAQUE packet
  de revue) ; F2 P2 config des représentations non restaurée. Refus revue S2b-3 : 1.
- Fix r2 Haiku `1c6b30ab` (archivé) : b4619805 (clause nommée, reset) ; VÉRIFIÉ hôte run ac5c7ada head b4619805 :
  build-dev/test-cli/pre-review 0. Terra r4 `85416085` : SHIPS (P2 : brut de l'implicite non asserté → backlog,
  à ajouter dans la tâche fournisseurs). S2b-2 + S2b-3 FINIS.
- Découpage S1a : S1a-1 = fournisseurs comme entrée externe (A-U5b-6.2, primitives inchangées) ; S1a-2 = primitives
  d'Abstract_Argument en UTF-8 + Pre'Class ≤ Conversion.MAX_INPUT_LENGTH (A-U5b-1) + retrait Within_Limit.
- S1a-1 Haiku `dc13c2f1` (archivé) : 79ab4e4b (Bind_Config_Providers : Limit + Rejected, Oversized_Message réutilisé,
  aucun msgid nouveau, réparation Text_Seam après contrôle de longueur, bruts via Element_Raws ; 3 tests none:, handle
  seul) ; local 3185 OK ; HANDOFF run 3a453402.
- Terra r1 S1a-1 `f028cc16` : SHIPS, 0 finding (Run_With_Limit = seam préexistant, none: justes). Runner `e0d13c7d` :
  run 3a453402 head 79ab4e4b : 8/9 RC 0 (prove-diff cli 112=112), pre-review FORMAT FAIL (value_providers_tests).
  Format corrigé inline (commit style en cours, build tests sous flock). LEÇON : 4e échec FORMAT de codeur → exiger
  dans chaque packet `gmake format` APRÈS le dernier edit et AVANT le commit, et vérifier `git status` vide après.
- VÉRIFIÉ moi-même : commit d2e95c70 (format seul, 1 fichier), build tests « finished successfully », arbre propre
  hors notes.md ; hôte run 5974b3f6 head d2e95c70 : build-dev/test-cli/pre-review 0. S1a-1 FINI.
- S1a-2 Haiku `1ab5438f` (archivé) : aucun code, arrêt sur la taille (69 fichiers, ~960 occurrences, changement de
  primitive abstraite atomique). Choix orchestrateur : passage à Sonnet 5.5 pour cette tâche atomique (la plupart des
  appels de tests compilent via l'identité To_String_Type) — pas un refus de revue.
- S1a-2 Sonnet `4e94c791` (archivé) : 2fcf1a12 (68 fichiers, +1037/−2665, 12 fichiers de tests retirés) ; local
  3174 OK ; HANDOFF run a34b9fdc. Points ouverts : env_reader.ads/adb (Raw_Reading + Text, hors lot, non mécanique ?) ;
  débordement possible Scalar_Slice/Cut sur texte d'env réparé > Substitution.MAX (exécution seule, root_command
  non SPARK) ; Post Add_Value_From_Ingress = Is_Ok sans condition ; tests strings réécrits.
- Terra r1 S1a-2 `f960c0d1` (archivé) : SHIPS. (a) Env_Reader private package → extension interne justifiée
  (consensus, O-U5b-8 à écrire). (b) débordement Cut/Scalar_Slice THÉORIQUEMENT atteignable (P2) → règle AoRTE du
  parent : correction obligatoire, borne prouvée en amont. (c) LLR toujours couvertes. (d) Post Is_Ok juste. (e) OK.
  Avant décision : Astra aveugle sur la correction (Value_Slices s'appuie sur common, borne Substitution.MAX).
- Runner `34c63da3` (archivé) : run a34b9fdc head 2fcf1a12 : 9/9 RC 0, prove-diff cli 112=112 (Pre'Class prouvée,
  repli (c) NON nécessaire). S1a-2 oracle-passed SAUF correction AoRTE du débordement (en attente d'Astra).
- Astra `3623667b` (archivé) : atteignable sur les 3 chemins (argv dès Run à vecteur d'octets : Pre de Lexed_Text
  quantifie sur TOUS les éléments). Reco : parcours privé dans libs/cli → O-U5b-9 (consensus, report.md § c).
- S1a-3 Haiku `ddb4254c` (archivé) : bccbf2a6 (parcours privé via Aclida.UTF_8_Steps.Step_Width, modèle ghost
  Boundary_After, bornes Conversion.MAX ; NOUVEAUX pragmas Assertion_Policy Ghost/Post/Loop_Invariant => Ignore dans
  Value_Slices — à juger) ; local 3175 OK, prove-unit 0/0 ; HANDOFF run 182c1d2e.
- Vérif Assertion_Policy (cadre parent) : ADR-0046 ne couvre que les sources de libs/common (pas de -gnata sur les
  projets qui les compilent) ; aucune décision humaine trouvée pour le pragma local d'os_ingress_decoding.ads:44
  (commit ef4d840e, fait sans question). Value_Slices.ads@4187f2bf : aucun Assertion_Policy ; bccbf2a6 ajoute
  `Post => Ignore` sur du code NON fantôme (Cut, Scalar_Slice…) → question humaine probable, après la réponse
  Terra (4) (raison technique : Post citant le modèle ghost ⇒ Ghost=>Ignore impose Post=>Ignore ?).
- Terra r1 S1a-3 `4384737d` (archivé) : SHIPS, 0 finding ; (4) Assertion_Policy « conforme » (précédent common).
  Cadre parent : Post => Ignore sur code non fantôme non couvert → Q-U5b-10 (eb70b7a6), reco (a).
- Runner `e98ad25d` (archivé) : run 182c1d2e head bccbf2a6 : build-dev/release, test-cli, e2e = 0 ; `prove` FAIL
  « No space left on device » (VPS `/` 77G 100 %), pilote crashé remote_gate.sh:690 sur prove.meta vide, prove-diff* et
  pre-review non lancés. Occupation (lecture seule) : ~/remote-gate/feat-utf8-u5b-arguments-command/proof-archive 4,7G
  (archive de cache de preuve, rétention 2), worktrees de slug u3w 4,8G, lot3 4,9G, u5b 3,5G, tooling 2,8G.
  RIEN supprimé (règle 8) → rapport au parent pour accord humain. Bug outillage : remote_gate.sh:690 plante si .meta vide.
- Astra S2c `d9b2c4a1` (archivé) : usage réel d'Extended_Option = 30 accès externes (6 unités), aucun Short_Name sur
  une ligne réservée U5c ; reco : record public + composant de type privé pour textes/alias → O-U5b-10 (consensus).
- Gate S1a-3 BLOQUÉ (disque VPS plein) : attente de l'accord humain via le parent.
- S2c Haiku `ea431083` (archivé) : eae3d213 (Option_Text imbriqué visible à type privé, profils UTF-8, Context
  adapté, 5 sites root_command via Text_Seam — À REVOIR en revue) ; local 3175 OK ; prove-unit command-options :
  77 non prouvés (71 NOUVEAUX). VPS non lancé (disque plein). Q-U5b-11 → A-U5b-11 (53c50ea7) : forme ratifiée,
  baseline refusée, correction par complétions en fonctions-expressions. Échecs S2c : 1.
- S2c fix Haiku `191cf24e` : 2364b695 (fonctions-expressions, Extended_Options_Equal plat, Matches_Negated réécrit —
  équivalence à vérifier) ; prove-unit 77 → 7 (6 baseline + 1 débordement Name'First + 2, l.339) ; Q-U5b-12 → (b) par
  court-circuit sur la longueur (relancé, même codeur, même tâche). A noté pgrep -fa (interdit) sans effet.
- S2c fix `191cf24e` (archivé) : ee2a831b (court-circuit longueur, boucle bornée par Long_Alias_Count, test
  Matches_Negated exact) ; prove-unit local = exactement les 6 baseline ; 3176 OK ; dfa4ab1b A-U5b-12.
- Terra r1 S2c `7e2d671d` (archivé) : DO NOT SHIP. F1 P1 Simple_Lower de common ne mappe pas les changements de
  longueur (İ→i) : régression Matches_Long/Negated/Any vs String_Types.Simple_To_Lower. F2 P1 root_command:5656/6002
  To_UTF_8_Text sur Args.Get_Name non borné (hors pont). Décision F2 (consensus avec la proposition Terra) : chemin du
  nom long de Context gardé en String_Type jusqu'à S1b. Refus revue S2c : 1 (+ 1 échec de preuve).
- S2c fix r2 Haiku `7d931d02` (archivé) : F1 RÉFUTÉ (anystrings Simple_To_Lower garde aussi la longueur,
  string_types.ads:353-365 ; test 107060b0 « İx ») ; F2 bloqué → Q-U5b-13 → A-U5b-13 (ce2f57e0) : migrer les noms
  d'Arguments maintenant (S1b-1). 3177 OK, preuve locale = baseline.
- S1b-1 Haiku `fd53a0e6` (archivé) : 76d4e841 (100 fichiers ; Get_Name/Long/Display, Declarable_Name, New_Flag,
  Create_Selector en UTF-8 ; 64 ponts U5a retirés ; Mirror/Remove sans conversion ; 3178 OK ; preuve locale = baseline,
  unités sans baseline à 0). Doute AoRTE : To_UTF_8_Text sur valeurs/noms AST (~5898, ~5935) — texte réparé jusqu'à
  3×Argv_Limit > Substitution.MAX → à juger.
- Terra r2 S2c+S1b-1 `20c3cd69` (archivé) : DO NOT SHIP. F1 RÉFUTÉ confirmé ; F2 CORRIGÉ ; NOUVEAU P1 AoRTE :
  root_command:5904 (AST.Get_Value) et :5941 (AST.Get_Name) → To_UTF_8_Text sans Pre établie (texte réparé jusqu'à
  2 147 483 583 > 715 827 882). (c) help-builder:397 OK ; (d) Create_Selector/New_Flag = mécanique ; (e) tests OK.
  Refus revue S2c : 2 → ESCALADE Sonnet 5.5.
- Sonnet `67fbe499` (archivé) : 1803c845 (5904 → Lexed_Text ; 5941 → littéral Builtin_*_Long ; Lexed_Text vide → "" +
  Pre origine valide ou vide) ; 3180 OK ; prove-unit root_command 0. Inventaire : 712 (Winner_Tokens raccourcis,
  avant lot) à reporter U5c/U5e. ÉCART : `-h` enregistré « help » au lieu de « h » (changement de comportement ?).
- Terra r3 S2c `d41aa30d` (archivé) : DO NOT SHIP. F3 AoRTE CORRIGÉ ; NOUVEAU P1 : régression `-h`→« help » (base :
  « h », « V ») → texte d'un caractère depuis le nœud court. (3) Pre Lexed_Text cohérente. (4) 6594 : Limit ≤
  Substitution.MAX aux appels actuels mais Run_With_Limit sans Pre de borne (backlog) ; 712 bien avant lot.
  Refus revue S2c : 3 (Haiku 2, Sonnet 1).
- Parent 2026-12-17 : disque VPS libéré (63 %, 29 Go libres) ; worktree de slug U5b intact. Run complet relancé sur la
  branche (head 4a310b9a : S1a-3 + S2c + S1b-1 + 1803c845) pendant que Sonnet corrige h→help.
- Parent : S2c, prochain refus → OPUS 5.5 (dernière tentative, puis parent).
- Sonnet `d8ba2344` (archivé) : 466cc4a8 (Builtin_Mirror_Name : littéraux help/version/h/V/? ; tests -h, --help, -?
  ; -V non observable par hook). Doute : noms courts des intégrés configurables → littéral fixe divergent ?
- Terra r4 S2c `e5cf78b4` (archivé) : SHIPS (régression résolue ; noms courts intégrés non configurables : h/?/V ;
  P2 : test -qV via hook post-parse à ajouter → glissé dans le prochain packet). S2c + S1b-1 + 1803c845 + 466cc4a8
  = revue close ; gate léger à faire sur 466cc4a8 après le run complet.
- S3 Haiku `ff030f1c` (archivé) : arrêt sur Q-U5b-14 (596d7c0a) : `Resolution_Result.Error_Name : String_Type`
  (record public) ; patch partiel /tmp/u5b-s3-partial-command-ads.patch (Exit_Code_Entry privé, Alias_Vector →
  Containers.String_Vectors, profils UTF-8). Avis Astra aveugle demandé (forme + source typée d'Error_Name, AoRTE).
- Astra `94164fb1` (archivé) : composite pour Error_Name (consensus → O-U5b-14) ; nom AST non typable sans conversion
  non prouvée → Q-U5b-15 (51c256c4) à l'humain, défaut (a) report U5c.
- S3 reprise `61857a13` : Q-U5b-16 (2edbac1e) → A-U5b-16 (b7e0bfd6) : Unknown_Command_Name privé accepté,
  Exit_Code_Vectors supprimé (A9) ; relancé (même codeur) depuis /tmp/u5b-s3-wip-command-ads.patch.
- Runner `6b678903` (archivé) : run 6fc68e4b head f82cfa1e : 9/9 RC 0 (vérifié hôte), prove-diff cli 112=112. Clôt
  les gates de S1a-3 (bccbf2a6), S2c (eae3d213..1803c845), S1b-1 (76d4e841). Reste : gate léger de 466cc4a8
  (incluse au prochain run avec S3).
- A-U5b-17 (be35786a) : alias courts = vecteur privé de Character_Type (gel U5c), sans contrat nouveau (sans avis
  Codex préalable ; revue Terra S3 vérifiera).
- S3 `61857a13` (archivé) : arrêt Q-U5b-18 (4d0baf34) : wrappers publics de root_command en String_Type → Command
  UTF-8 ; garde Is_Well_Formed ajoutée dans completion-engine (~150). WIP /tmp/u5b-s3-wip3.patch (1 428 lignes).
  Classification Terra aveugle avant décision (leçon A-U5b-11..13).
- Terra d5c12308 + Astra e022ae69 (archivés) : O-U5b-15 (wrappers Root_Command mécaniques), O-U5b-16 (lookup par
  octets dans un enfant privé d'Aclida.CLI, garde refusée) — 18cef0ee, 1531c72b.
- S3 fin Haiku `a9d17806` (archivé) : WIP complet non commité (102 fichiers + command_lookup neuf ; sauvegarde
  /tmp/u5b-s3-wip5.patch + /tmp/u5b-s3-wip5-new/) ; dev/release/tests 3186/exemples/docgen OK ; preuve : command
  4 NEW, command_lookup 2 NEW → Q-U5b-20 → A-U5b-20 (44e411eb). A-U5b-19 (b94af948) : Add_Exit_Code ×4 + règle
  générale des wrappers de transmission. Échecs de preuve S3 : 1.
- S3 preuve Haiku `ba98f79d` (archivé) : command.adb/ads 4 NEW → 0 NEW (14 ≤ baseline 17) ; command_lookup 2 NEW
  (Get_Command, ids de Subcommands) = probablement 2 lignes de baseline DÉPLACÉES de command.adb ; Q-U5b-21
  (789e87ac). WIP /tmp/u5b-s3-wip6.patch + wip6-new/. Rien de commité. Avis Terra (déplacement ? option sans API ?).
- Terra `3a6675ef` (archivé) : DÉPLACEMENT confirmé (ancien command.adb:567,573 → command_lookup.adb:24,42), 17 → 16,
  pas de régression ; (a)(b)(c) = humain ; aucune voie propre sans API/baseline → Q-U5b-22 (f250495a), reco baseline
  move avec diff exact au parent.
- S3 commit Haiku `440f0bbd` (archivé) : be1a0a63 (104 fichiers, +1734/−1700) ; dev/release/tests 3186/exemples/
  docgen 0 ; prove-unit command = baseline (14), command_lookup 2 déplacés (Q-U5b-22).
- Terra r1 S3 `f51a469a` (archivé) : DO NOT SHIP. F1 P1 command-options : Character_Type → Character dans l'API
  publique du nom court (gel U5c, A-U5b-17 violés) ; F2 P2 completion-engine:460,466 As_UTF_8 retirés (hors O-U5b-16).
  API Command / Root_Command : couverte. Aucune conversion non prouvée. Pas de régression fonctionnelle. Refus S3 : 1.
- S3 fix r1 Haiku `98cb8896` (archivé) : c035ec76 (Character_Type rétabli ; with/use String_Types dans
  command-options.ads car command.ads:55 est passé en private with ; As_UTF_8 (To_String_Type (…)) à 460/466) ;
  3186 OK ; preuve = baseline. À juger : private with de command.ads.
- Terra r2 S3 `26dadf07` (archivé) : SHIPS, F1/F2 corrigés ; private with String_Types de command.ads admissible
  (pas d'API perdue). S3 revue CLOSE ; gate VPS à jour à refaire (le run 063d92e0 ne contient pas c035ec76).
- Runner `063d92e0` (archivé) : run 8ba4e3e1 head 75cce41f : 8/9 RC 0 ; prove-diff-cli RC 1 = 2 NEW command_lookup
  (déplacés) + 3 FIXED ; 111 vs 112. Diff exact ajouté à Q-U5b-22.
- S1b-2a `bdc6163e` : arrêt Q-U5b-23/24/25 (b4ab8086) → A-U5b-23/24/25 (31887379) ; relancé (même codeur) sur WIP
  /tmp/u5b_s1b2a/wip-s1b2a.patch.
- S1b-2a `bdc6163e` : WIP complet non commité (106 fichiers ; /tmp/u5b_s1b2a/wip-s1b2a-r2.patch) ; dev/release/
  tests 3186/exemples/docgen OK ; preuve : 5 unités × 7 NEW (Category_Access vers Category_Description privé →
  Command_Vectors refusé) → Q-U5b-26 (3b4995b4). Changement de test : Test_Help_Malformed_Description_Renders
  (octets mal formés désormais refusés par le prédicat UTF_8_String). Avis Astra demandé.
- A-U5b-15 humain = (a) report U5c (inscrit). O-U5b-18 (36207d2b) : Category_Description composite, Astra 43ae1e5a.
- S1b-2a `bdc6163e` (archivé) : 2e748731 ; local 3186 OK, preuve 0 sur 25 unités ; test help mal formé réécrit
  (Assertion_Error attendu). LLR citant des signatures : llr_9, 12, 17, 18, 20, 21 (à vérifier en S6).
- Terra r1 S1b-2a `6564debc` (archivé) : SHIPS ; API toute couverte ; conversions totales ; pas de régression ; test
  mal formé légitime (P2 : renommer le test → glissé dans S1b-2b).
- Runner `12f53c98` (archivé) : run cb532856 head ff6d0041 (S3 + c035ec76 + S1b-2a) : 8/9 RC 0, prove-diff-cli = 2 NEW
  attendus (Q-U5b-22) + 3 FIXED, aucun autre. S3 et S1b-2a = gate vert hors Q-U5b-22.
- S1b-2b `942fdfba` (archivé) : WIP 40 fichiers non commité (/tmp/u5b-s1b2b/wip.patch) ; 3190 OK ; arrêt Q-U5b-27
  (6ce78e36) Decode_Multi_Value d'Environment (U5e) → A-U5b-27 (71f5d126) : reste String_Type, type local.
  ÉCART : sous-agent de tests lancé dans le même worktree (2 écrivains) → interdit dans les packets.
- S1b-2b fin `8060ed05` (archivé) : A-U5b-27 appliqué ; 10 unités à 0 ; environment.adb 6 non prouvés EN LOCAL
  (corps et instance identiques à la base) → Q-U5b-28 (b6aa831e) → A-U5b-28 (41a56ee5) : verdict VPS d'abord.
- Codeur `d2cd6a4f` (archivé, erreur : limite hebdomadaire Claude atteinte, reset 3h Europe/Paris) : avait commité
  5b116da1 (S1b-2b) et lancé le gate. VÉRIFIÉ hôte head 5b116da1 : 8/9 RC 0, prove-diff-cli = 3 FIXED + 2 NEW
  command_lookup seulement ; environment.adb 0 → Q-U5b-28 close. Delta d'API S1b-2b non mesuré (codeur coupé).
- A-U5b-22 humain (2026-12-18) : baseline move accepté pour ce seul déplacement, diff montré au parent avant commit.
- Parent : toute question humaine (baseline, API publique, divergence) doit lui être ENVOYÉE dès qu'elle est posée
  (send_agent_prompt au parent), pas seulement écrite dans questions.md.
- Contrainte : agents Claude (Haiku/Sonnet/Opus) indisponibles jusqu'au reset (limite hebdomadaire) ; Codex OK.
- Terra r1 S1b-2b `d1546250` (archivé) : DO NOT SHIP. F1 P1 deux helpers de TEST (aclida_command_serialization_authors_tests
  .adb:43, aclida_completion_tests.adb:4198) convertissent par String_Types.To_UTF_8 direct au lieu du chemin total ;
  F2 P2 test Get_Values sans doublon ni valeur vide. API publique : toute couverte (liste dans la revue) ; production
  conforme ; hors lot mécanique ; lignes réservées intactes. Refus revue S1b-2b : 1.
- Parent 2026-12-18 : limite Claude réinitialisée (humain) ; codeurs Claude seulement ; échec de limite → rapporter aussitôt.
- En vol : codeur S1b-2b fix r1 Haiku (tests helpers chemin total + doublons/vides).
- (ancien) codeur S2b-1 Value_Slices Haiku `c0a1c21d-3b7a-45f1-b1e5-d24061ca1e03` (fichiers neufs, VPS → /tmp/u5b-s2b1).
  Si S2d revient DO NOT SHIP : le correctif attend la fin de S2b-1 (un seul écrivain).
- Astra S2p `417faa72` (archivé) : unité `Value_Slices` (Boundary/Cut, intervalles semi-ouverts, Sequence_Width_At,
  Is_Covered, Lemma_Equal_Content) ; FAIT : la tranche est prouvée sous-chaîne exacte de l'argv, mais PAS égale à la
  valeur AST (Assign_Locations Off) ; fournisseurs sans garantie UTF-8/borne → Q-U5b-6 (79cf1ae8), reco (a)/(a)
  (précédent A12 de U3 : Native_Value, lien lexer en précondition testée).
- ERREUR orchestrateur corrigée : codeur S2b-1 `85222040` lancé dans le même worktree que S2d (2 écrivains,
  builds croisés sur fichiers à moitié édités) → archivé aussitôt, aucun fichier créé. Relance après S2d, en
  unité autonome `private package Aclida.CLI.Value_Slices` (pas d'enfant de root_command : petit contexte de preuve).
- S2 Haiku `6fcb9958` (archivé) : aucun code ; ripple ~220 fichiers → Q-U5b-3 (477850e7) ; A-U5b-3 orchestrateur
  (b813d925) : S2 → S2a..S2e ; conversion au site d'appel = mécanique. Avant S2c : arbitrage Extended_Option
  (record public de 67 fichiers, contient Short_Name gelé) → avis Astra.
- S2a Haiku `11c87d6f` (archivé) : aucun code ; Q-U5b-4 (2cb405f6) : Stored_String exige un texte bien formé, `Make`
  reçoit du String_Type sans preuve (chaîne Record_Occurrence → parser U5c / root_command U5e).
  Ma position AVANT Astra (non transmise) : fusionner S2a dans S2b ; `Make (Value : UTF_8_String; Octets)` (contrat
  exact conservé) ; conversion à la frontière String_Type → UTF-8 chez l'appelant hors lot par le pont U5a
  `Text_Seam.To_UTF_8_Text` (substitution, identité sur texte bien formé ; retrait U5c/U5e) ; la borne de longueur du
  pont rejoint Q-U5b-1.
- Astra `ba8b658d` (archivé) : consensus pour migrer stockage et signatures ensemble (A-U5b-4). DIVERGENCE sur la
  frontière : mon pont Text_Seam.To_UTF_8_Text est invalide (borne Substitution.MAX < texte réparé 3×Argv_Limit ;
  tranches du lexer non prouvées bien formées). Astra : pont de tranches dans root_command (coûteux) ou report à U5c
  → Q-U5b-5 (b421bb2e), reco (b) report de la chaîne des valeurs parsées (+ S1a) à U5c.
- Codeur S2d Haiku `7d07bc3a-f227-41f7-ad38-c4fc01a3bc97` (prerequisites → privé + accesseurs UTF-8 ;
  observation vérif ; VPS → /tmp/u5b-s2d). Refus S2d = 0.
- Q-U5b-1/2 relayées à l'humain par le parent (2026-12-15) ; O-U5b-1..5 acceptés par le parent.

## Prochaine action
- À la notification S2 : vérifier hash, git status/log, /tmp/u5b-s2/rc + tableau (HEAD testé) ; puis revue Terra r1 aveugle. S1a après A-U5b-1.



## HANDOFF 2026-12-18 (décision humaine : orchestrateur remplacé pour casser une boucle de notifications)

### Contexte
- Lot U5b (ADR-0045) : migration UTF-8 des unités `arguments*`, `command*`, `command-options*`, `context*`,
  `prerequisites*`, `validation*` de libs/cli + reports U5a. Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5b,
  branche feat/utf8-u5b-arguments-command, base main = origin/main = 9c53ef20 (branche rebasée dessus). Parent :
  agent 27a76fac-e9f8-40f6-9e39-e73bfba5e71e. Plan : plan.md ; décisions : report.md § c et questions.md ; API : report.md
  § « Changements d'API publique » ; hors périmètre : report.md § « Hors périmètre » ; backlog : report.md § e.
- HEAD de code : 5b116da1 (S1b-2b). HEAD branche : ce commit de handoff.

### Sous-lots (statut | commits | refus revue / échecs gate-preuve)
| Sous-lot | Statut | Commits | Refus / échecs |
|---|---|---|---|
| S2d prérequis | CLOS (Terra r1 SHIPS 16c09134 ; VPS 9/9 @d15886f6) | 2c5f1fcb, 155906d9, d15886f6 | 0 / 2 (→ Sonnet) |
| S2b-1 Value_Slices | CLOS (Terra r2 SHIPS e9124aa5) | 513f4852..340c2de4 | 1 / 2 |
| S2b-2 valeurs parsées + pont | CLOS (Terra r2 SHIPS eaaf04f7) | 4c73569a, 322350ec, 5b55131c | 1 / 1 (format) |
| S2b-3 implicites | CLOS (Terra r4 SHIPS 85416085) | 62a47996, a5c8cfd6, 82d144a9, b4619805 | 1 / 1 |
| S1a-1 fournisseurs | CLOS (Terra r1 SHIPS f028cc16) | 79ab4e4b, d2e95c70 | 0 / 1 (format) |
| S1a-2 primitives + Pre'Class | CLOS (Terra r1 SHIPS f960c0d1) | 2fcf1a12 | 0 / 0 (Haiku s'est arrêté sur la taille → Sonnet) |
| S1a-3 borne AoRTE | CLOS (Terra r1 SHIPS 4384737d ; A-U5b-10 humain) | bccbf2a6 | 0 / 1 (disque VPS) |
| S2c Extended_Option + S1b-1 noms + AoRTE AST | CLOS (Terra r4 SHIPS e5cf78b4) | eae3d213, 2364b695, ee2a831b, 107060b0, 76d4e841, 1803c845, 466cc4a8 | 3 (Haiku 2, Sonnet 1) / 1 ; prochain refus → Opus |
| S3 Command | CLOS (Terra r2 SHIPS 26dadf07 ; VPS @ff6d0041 8/9 + 2 lignes A-U5b-22) | be1a0a63, c035ec76 | 1 / 1 |
| S1b-2a textes déclaratifs | CLOS (Terra r1 SHIPS 6564debc ; VPS @ff6d0041 idem) | 2e748731 | 0 / 0 |
| S1b-2b collections | CLOS (Terra r2 SHIPS 555e4304 ; VPS @346805fa 3/3) | 5b116da1, 346805fa | 1 / 0 |
| S4 Context, Prerequisites.Predicates | À FAIRE | — | — |
| S5 Validation (19 fichiers) | À FAIRE | — | — |
| S6 exigences, docs, pot | À FAIRE | — | — |
| S7 clôture | À FAIRE | — | — |

### Agents en vol
- Codeur Haiku `3c66531d-9682-4058-829e-9f65d580bbac` — correctif S1b-2b r1 : F1 (helpers de test par le chemin total
  `Text_Seam.Message_Text` ou littéraux UTF-8 sans conversion), F2 (séquence « é », « », « é », « →😀 »), commit, puis
  gate VPS DÉTACHÉ (build-dev test-cli pre-review:BASE=main) et attente par `gmake remote-gate-wait`. À sa
  notification : vérifier hash, `git status`, `.rc` et `head=` sur l'hôte (~/remote-gate/feat-utf8-u5b-arguments-command),
  puis revue Terra r2 NEUVE à l'aveugle (rappeler la règle --@covers partiel et A-U5b-23/24).
- Aucun autre agent. Aucun run VPS lancé par l'orchestrateur ; seul le run éventuel de 3c66531d.

### Décisions humaines (questions.md)
A-U5b-1 (Pre'Class ≤ Conversion.MAX_INPUT_LENGTH, repli (c) non nécessaire), A-U5b-2 (Post de Bounded_Failure_Text :
longueur ≤ MAX, marqueur, plus long préfixe UTF-8 complet — À APPLIQUER EN S4), A-U5b-5 (pont privé de tranches dans
root_command), A-U5b-6.1 (lien tranche↔AST = précondition testée, précédent A12 ; preuve en U5c), A-U5b-6.2 (fournisseurs
= entrée externe), A-U5b-10 (Assertion_Policy locale acceptée pour Value_Slices SEULE), A-U5b-15 (Error_Name : octets
exacts privés, typage + accesseur en U5c), A-U5b-22 (baseline : retirer 3 lignes FIXED command.adb ×2 « loop invariant »
Current_Id/Sub_Id + command.ads Make_Topic, ajouter 2 lignes command_lookup.adb « precondition might fail » ; 112 → 111 ;
à la clôture, commit dédié `gmake prove-baseline-update`, diff de cli.txt MONTRÉ AU PARENT AVANT le commit ; toute autre
ligne = nouvelle question).
Questions humaines ouvertes : AUCUNE.

### Décisions orchestrateur (report.md § c ; « sans avis Codex préalable » marquées)
O-U5b-1..18 et A-U5b-3/4/9/11/12/13/16/17/18/19/20/23/24/25/26/27/28. Marquées sans avis préalable : A-U5b-11, 12, 13,
16, 17, 19 (O-U5b-17), 20, 23, 24, 25 — à relire par le parent au merge.

### Règles permanentes (voir § « Règles permanentes » plus haut pour le texte complet)
1 Codex aveugle avant décision / questions obligatoires ; 2 questions autoportantes en français ; 3 rôles (Haiku neuf,
Terra neuf par round, escalade 2 → Sonnet → 2 → Opus → parent ; ≤ 2 sous-agents ; Serena) ; 4 builds sous flock -j2 ;
5 preuve = prove-diff crate entière au VPS, interdits (budget, Assume/Annotate, défensif, baseline/exemption) ; 6 gates
distants sur la BRANCHE ; 7 attente au premier plan ; 8 hôtes partagés : rien supprimer ; 9 commits Conventional -s,
fichier par fichier, ni merge ni push origin ; 10 notes à jour ; 11 prove-unit = diagnostic ; 12 SPARK_Mode explicite
sur unité ajoutée, pas sur corps existants ; 13 outillage fusionné (prove froide, closing + build-all-crates, MASKING) ;
14 flux DETACH=1 + remote-gate-wait ; 15 l'orchestrateur ne code JAMAIS ; 16 API publique visible → humain, AoRTE sans
« inatteignable en pratique » ; 17 aucun autre Assertion_Policy Ignore que Value_Slices ; 18 avis Codex AVANT toute
décision non-planification, même par précédent ; 19 jalons envoyés au parent par send_agent_prompt avec
notifyOnFinish=false, résumés du parent ignorés.
Packets codeur : `gmake format` après le dernier edit et avant commit + `git status` propre ; aucun sous-agent lancé par
un codeur ; tests lancés depuis libs/cli/tests ; release = `alr build --release -- -j2`.

### Prochaine action
1. Notification de 3c66531d → vérifier → Terra r2 S1b-2b.
2. S4 : avant code, avis Astra aveugle sur la forme (records de Context, Failure_Text/Reported_Key, Bounded_Failure_Text
   A-U5b-2, Prerequisite_State.Failure_Message, brut des champs 2+ de Get_Option_Chain) ; puis codeur Haiku.
3. S5, S6 (LLR citant des signatures changées : llr_1, 6, 7, 8, 9, 12, 13, 17, 18, 19, 20, 21 ; traces Value_Slices,
   Command_Lookup ; `--@covers none:` à revoir), puis S7 (rebase sur main, diff baseline au parent, créneau tour au parent,
   closing + ci-local-fast, report.md « prêt à merger »).

## Orchestrateur n°2 (2026-12-18, remplace 28764692 ; mêmes règles)
- Codeur `3c66531d` (archivé) : 346805fa (F1 : Text_Seam enfant privé invisible des tests → littéraux UTF-8 directs ;
  F2 : séquence é, « », é, →😀). VÉRIFIÉ hôte : build-dev/test-cli/pre-review RC 0, head=346805fa ; 3190 tests.
  Écart signalé non traité : aclida_completion_tests.adb ~4123-4167 `To_UTF_8 (From_Env.Path)` directs (même motif F1).
- En vol : Terra r2 S1b-2b `555e4304-6a8d-4ca6-8a9f-a1f3f00c8ada` (delta 5b116da1..346805fa) ; Astra S4 forme
  `70af048e-d6be-485b-92ce-3ce5036e69cd` (aveugle, sujets de § Prochaine action 2).
- Terra r2 S1b-2b `555e4304` (archivé) : SHIPS, 0 finding. S1b-2b CLOS (revue + VPS @346805fa vérifié). Classification
  aveugle de l'écart From_Env.Path : préexistant (d72f5ee3), P1 historique hors lot → O-U5b-19, backlog report § e.
- Astra S4 `70af048e` (archivé) → s4-design.md ; O-U5b-20 (consensus). S4 = S4a nom + Option_Result, S4b métadonnées,
  S4c Prerequisite_State + Predicates, S4d Failure_Text/Reported_Key/Bounded_Failure_Text + diagnostics/hooks.
- En vol : codeur S4a Haiku `967e2462-8d3d-45b9-a87d-a5dbd07b3bbf` (nom du contexte + Option_Result ; VPS build-dev build-release build-all-crates test-cli e2e prove prove-diff-cli pre-review).
- S4a Haiku `967e2462` (archivé) : f1146a85 (Get/Set_Command_Name, Get_Value d'Option_Result en UTF-8 ; Command_Name
  dans un type privé ; 16 fichiers dont 3 exemples + 10 tests mécaniques). VÉRIFIÉ hôte run 436f6ede : 7/8 RC 0,
  prove-diff-cli = 3 FIXED + 2 NEW A-U5b-22 seulement ; head f1146a85 ; 3190 tests. Revue Terra r1 suivante.
- Terra r1 S4a `febaa4ce` (archivé) : SHIPS, 0 finding. S4a CLOS (jalon envoyé au parent).
- S4b Haiku `623c7f72` (archivé) : cc90debf (15 fichiers ; 3194 tests). VÉRIFIÉ hôte run 52136f6b : 7/8 RC 0,
  prove-diff-cli = 3 FIXED + 2 NEW A-U5b-22 seulement ; head cc90debf. Écarts : (1) tableau borné + compteur
  (Metadata_Store privé) au lieu du vecteur formel imbriqué (17 NEW dans l'instance) ; types publics Metadata_Entry,
  Metadata_Vector(s) retirés ; (2) repli de casse = Case_Mapping.Simple_Lower (équivalent au backend Simple_To_Lower) ;
  (3) Text_Seam.Message_Text_Of ajouté (privé) ; lacune : pas de test de valeur exacte d'argument-vector non ASCII.
- MA POSITION (avant la revue Terra, règle 20) : (1) retrait des types publics conforme à A9 SI aucune capacité
  publique n'est perdue ; si l'énumération des métadonnées d'un contexte était possible publiquement (itérer
  Ctx.Metadata) et ne l'est plus → API publique non décidée → question humaine (via parent) ; le stockage tableau est
  un détail privé acceptable ; (2) correct, c'est le comportement d'avant ; (3) acceptable si Message_Text_Of est total
  (substitution, sans précondition) ; la lacune argument-vector non ASCII = test à ajouter (P2, ne bloque pas seule).
- Parent : borne de capacité des métadonnées = question humaine (AoRTE). Terra 11d774d9 (archivé) : QUESTION API
  (suppression des types publics) + faits capacité (préexistante, silencieuse, atteignable). Q-U5b-30 → A-U5b-30 :
  A(a) suppression acceptée ; B(b) Pre prouvable + Metadata_Count, test Max+1 = violation de contrat, argument-vector
  établi sans garde. S4b : refus revue 0 (question, pas DO NOT SHIP) ; correctif codeur neuf.
- S4c Haiku `6a8fc739` (archivé) : f09f5990 (6 fichiers, 3197 tests). VÉRIFIÉ hôte run 13662989 : 7/8 RC 0,
  prove-diff-cli = 3 FIXED + 2 NEW A-U5b-22 seulement ; head f09f5990.
- MA POSITION S4c (avant revue Terra) : conforme à O-U5b-20 ; `Failure_Message => <>` (défaut du type privé = vide)
  acceptable ; diagnostic par défaut via Message_Text_Of = A-U5b-23 (substitution sur texte mal formé > MAX attendue) ;
  tests via Evaluate_Single suffisants (pas de test Run complet exigé) ; à vérifier : défaut vide réellement vide.
- Terra r1 S4c `4e741547` (archivé) : SHIPS, 0 finding. S4c CLOS (jalon envoyé au parent).
- Correctif S4b Haiku `f2ede821` (archivé) : 49a35393 (Pre de Set_Metadata + Metadata_Count + Post de compteur ;
  Create_Context Post Count = 0 ; argument-vector écrit en premier sur contexte frais, Pre prouvée ; exemples :
  helper qui teste la Pre, sinon message stderr ; test Max+1 attend Assertion_Error). VÉRIFIÉ hôte run 90cde7fd :
  7/8 RC 0, prove-diff-cli = 3 FIXED + 2 NEW A-U5b-22 seulement ; head 49a35393 ; 3197 tests.
  Écart 1 : Post sans `Has_Metadata (Ctx, Key)` ni `Get_Metadata = Value` (step limit sur le quantificateur de
  Find_Metadata ; Get = Value exigerait un invariant d'unicité des clés).
- MA POSITION écart 1 (avant revue Terra) : A-U5b-30.B exige une Pre que l'appelant PUISSE PROUVER ; la Post de
  compteur (+ Create_Context Count = 0) suffit pour enchaîner des Set de clés nouvelles ; mais un appelant qui
  re-Set la même clé à pleine capacité ne peut pas prouver `Has_Metadata` après le premier Set sans le conjoint Has
  → contrat incomplet. Je le classe P2 non bloquant (A-U5b-30.B satisfaite pour l'usage d'ajout), backlog Track 3 ;
  si Terra le classe P1 → codeur Sonnet pour le prouver (isoler Find_Metadata dans une petite unité / lemme), pas de
  question humaine tant que l'API ne change pas.
- Terra r2 S4b `e68f81e5` (archivé) : DO NOT SHIP, P1 : Post de Set_Metadata sans `Has_Metadata (Ctx, Key)` → re-Set
  d'une clé existante à pleine capacité non prouvable par l'appelant (A-U5b-30.B non satisfaite). Je suis Terra (ma
  position le prévoyait) : pas de divergence. Refus revue S4b : 1. Correctif : codeur Haiku neuf (Post de présence
  prouvée ; Get = Value souhaitable).
- S4d-1 Haiku `1063433a` (archivé) : RIEN commité ; Q-U5b-31 (questions.md) : bien-formation du préfixe coupé =
  récurrence → invariant quantifié O(p²) sous -gnata sans Assertion_Policy (réservée à Value_Slices, A-U5b-10).
  Options (a) unité Failure_Cut avec Ignore, (b) lemme dans Value_Slices.Lemmas, (c) coût O(p²). WIP
  /tmp/u5b-s4d1/aclida-cli-failure_cut.{ads,adb} (Kept_Octets quasi prouvé).
- MA POSITION Q-U5b-31 (avant l'avis Astra) : chercher d'abord une voie SANS nouvelle politique : réutiliser les
  lemmes EXISTANTS de Value_Slices (Lemma_Slice_Well_Formed / Cut / Boundary) sur une fenêtre bornée (copie locale
  'First = 1 d'au plus MAX + 3 octets, ou déplacements relatifs) ; si impossible, (b) est dans la lettre de A-U5b-10
  (pas de nouvelle unité) mais en étend la portée → question humaine quand même ; (a) = nouvelle unité → question
  humaine obligatoire (règle 17) ; (c) rejetée (tests inutilisables).
- Astra `871c481a` (archivé) : Q-U5b-31 → lemme privé `Ghost => Static` (précédent sparklib_bridge.adb:26), aucune
  Assertion_Policy ; concordant avec ma position → O-U5b-21 ; parent : accepté, condition : aucun code non fantôme ni
  contrat public ne dépend d'un niveau Static (Terra vérifie).
- Correctif S4b r2 Haiku `bfc3c0d5` (archivé) : RIEN commité ; Has dans la Post prouvée (recherche sur le store +
  Store_Metadata privé + clé minuscule `Lower` stockée) sauf 1 finding : Simple_Lower (libs/common) sans Post de
  bien-formation → Q-U5b-32. WIP /tmp/u5b-s4b-fix2/wip-presence.patch (vérifié = diff du worktree, puis worktree
  remis à HEAD par checkout des 2 fichiers).
- MA POSITION Q-U5b-32 (avant l'avis Codex) : chercher une voie interne à cli sans toucher common : (i) ne PAS stocker
  la minuscule comme UTF_8_String : comparer à la recherche avec une fonction de repli prouvée égale sur les deux
  côtés (lemme de congruence isolé, opaque) ; (ii) stocker la clé repliée dans un type privé d'octets non soumis au
  prédicat (pas Stored_String) — interdit ? (« jamais String pour stocker » vise le texte exposé) ; si aucune voie
  cli : (a) Post ajoutée à Simple_Lower dans common = changement de contrat public hors périmètre → question humaine
  ; (c)/(d) = laisser P1 ouvert → question humaine aussi (A-U5b-30.B non satisfaite).
- Astra `265feb34` (archivé) : Q-U5b-32 → voie interne (comparateur `Left = Right or else Simple_Lower = Simple_Lower`,
  pas de clé repliée stockée, Find = premier indice) → O-U5b-22 ; parent : accepté ; revue r3 doit vérifier relation
  identique sur test non ASCII (« Été »/« été ») et coût raisonnable.
- S4d-1 r2 Haiku `f8bb2be2` (en attente, non archivé) : unité privée Aclida.CLI.Failure_Cut (non suivie, non commitée)
  prouvée 0 finding, build OK ; Cut/Kept_Octets (exécutables) APPELLENT des lemmes Ghost Static (le précédent
  sparklib_bridge n'appelle ses lemmes Static que depuis du ghost Static). Reste : rebase Failure_Text/Reported_Key,
  Append_Failure_Text, propagation (context.ads:396, execution.adb:338, middleware_chain, observation, hooks.adb:387),
  tests, gate.
- MA POSITION (avant avis Terra) : un appel de procédure ghost dans un corps non ghost est une instruction GHOST
  (effacée quand son niveau est désactivé) ; la sémantique exécutable de Cut ne dépend pas du lemme → conforme à
  l'intention de la condition du parent (aucun comportement/contrat exécutable dépendant d'un niveau Static) ; à
  confirmer par Terra et à signaler au parent (lecture littérale différente).
- Parent : sa condition Static précisée (comportement exécutable et contrats publics indépendants de Static ; appels
  ghost conformes si Terra confirme légalité -gnata dev/release, aucune valeur non fantôme Static, Post/prédicats
  contrôlés). Terra `5740b8f9` (archivé) : CONFORME sur les 3 points (copie /tmp compilée -gnata dev et -O2 ;
  RM 6.9(4), 11.4.3(7)). Décision : Failure_Cut commitée seule par f8bb2be2, puis S4b fix (O-U5b-22), puis S4d-2.
- S4d-1 r2 Haiku `f8bb2be2` (archivé) : 053a1bf7 (Failure_Cut seule, 2 fichiers) ; local dev/tests 3197/prove-unit 0
  (avant format ; release et re-preuve après format NON faites → S4d-2). Passation : s4d-handoff.md. Pas de VPS.
- Artefact `libs/cli/ghost_static_check` (binaire laissé par Terra 5740b8f9 malgré la consigne /tmp) → trash.
- Ordre : S4b fix r3 (O-U5b-22) → revue Terra r3 → S4d-2 (s4d-handoff.md) → revue → S5.
- S4b fix r3 Haiku `ff05c905` (archivé) : 7a38c757 (Post Set_Metadata = compteur ∧ Has ∧ Get = Value ; Find (Store, Key)
  premier indice ; comparateur `L = R or else Simple_Lower` ; Get en fonction-expression ; 2 pragma Assert, sans lemme
  Static ; 2 tests : re-Set tranche 3..4 à pleine capacité, « Été »/« été »/« ÉTÉ » vs « Ete »/« Été2 » ; 3199 tests).
  VÉRIFIÉ hôte run 66f11238 : 7/8 RC 0, prove-diff-cli = 2 NEW A-U5b-22 seulement (aucun dans context ni failure_cut :
  Failure_Cut 053a1bf7 prouvée au VPS après format) ; head 7a38c757.
- MA POSITION (avant revue r3) : P1 corrigé ; Get en fonction-expression = même spec publique (corps visible ?) à
  vérifier : si l'expression est dans la partie PRIVÉE, pas de changement d'API ; coût négligeable (≤ 16 entrées).
- Terra r3 S4b `add9194e` (archivé) : DO NOT SHIP, P1 : clé équivalente sans casse (« KA » après « ka ») à pleine
  capacité non prouvable sans test (pas de contrat public d'équivalence). DIVERGENCE (mon avis formé APRÈS lecture :
  A-U5b-30.B satisfaite par test Has_Metadata) → Q-U5b-33 envoyée au parent. Refus revue S4b : 2 → Sonnet ensuite.
- S4d-2 Haiku `ab607f70` (archivé) : RIEN commité ; WIP /tmp/u5b-s4d2/wip.patch (21 fichiers, vérifié = diff, puis
  worktree remis à HEAD) ; 3208 tests OK, release OK, failure_cut 0 ; context.adb : 51 unproved « step limit »
  (longueur d'Unbounded_String exposée par Stored_String). Question du codeur renumérotée Q-U5b-34. Options : (a)
  champ `Octets : Natural` explicite + invariant entier ; (b) tampon String (1 .. MAX) ; (c) ratchet (humain).
  ÉCART DE FORME : Failure_Text/Reported_Key devenus TYPES PRIVÉS (Failure_Text_Value, To_Failure_Text,
  Append_Reported_Key) au lieu de sous-types de UTF_8_String (s4-design) → changement d'API à juger.
- MA POSITION Q-U5b-34 (avant avis Codex) : (b) rejetée (64 Kio par champ et par copie, coût mémoire) ; (c) = humain,
  à éviter ; (a) plausible mais un champ redondant peut diverger → préférer d'abord isoler la longueur dans une petite
  unité privée (stockage borné opaque avec fonction `Length` et Post de longueur sur constructeurs/Append), patron
  « atome opaque + lemmes » ; le passage en types privés est sans doute imposé (sous-type non contraint impossible
  comme composant) → couvert par A9/O-U5b-20 si aucune capacité publique n'est perdue ; sinon question humaine.
- MA POSITION S5 (forme, avant avis Astra) : même patron que S3/S4 : profils publics String_Type → UTF_8_String ;
  records publics porteurs de texte → composants privés (Stored_String) + accesseurs UTF-8, records gardés publics
  pour leurs composants non textuels ; vecteurs publics de texte → Aclida.Containers.String_Vectors (O-U5b-3) ;
  conversions String_Type → UTF-8 seulement par Text_Seam (A-U5b-23) ; messages de diagnostic : pas de borne
  nouvelle ; ordre du plan (descriptions → condition_interface → effect_interface → typed_constraints →
  concrete_conditions → concrete_effects → typed_rules → typed_relationships → constraints → validation), tranches
  Haiku ≤ ~40 fichiers ; points humains : suppression de capacité publique, borne/rejet nouveau, AdaSAT touché.
- Astra `2f925524` (archivé) : 51 = 23 diagnostics + 28 localisations ; causes : invariants des porteurs déclarés dans
  Context (12), Pre inter-unités ('First = 1 non garanti par Cut ; marqueur ; Append_Text) (4), 2 débordements réels
  (Find `Haystack'Length + 1` ; Pre d'Append_Reported_Key), 5 périphériques (pollution). Post publique de
  Bounded_Failure_Text du WIP incomplète (cas tronqué). Concordant → O-U5b-23 (report.md). S4d-2 r2 : codeur neuf.
- Astra S5 `a657bc63` (archivé) → s5-design.md ; O-U5b-24 ; Q-U5b-35 (capacités Is_Truncated ; suppression
  Get_Referenced_Arguments = divergence) envoyée au parent.
- S4d-2 r2 Haiku `1e6607ce` (archivé) : 72f5b85f (24 fichiers ; unité privée Bounded_Stored_Text ; Failure_Text/
  Reported_Key sous-types publics UTF-8 ; porteurs Stored_* privés ; Post de Bounded_Failure_Text = 'First, ≤ MAX,
  ghost public `Is_Prescribed_Cut` à définition dans le CORPS (atome opaque) ; Cut 'First = 1 ; 3208 tests).
  VÉRIFIÉ hôte run d7d614d0 : 7/8 RC 0, prove-diff-cli = 2 NEW A-U5b-22 seulement ; head 72f5b85f.
  Points : (1) Post opaque ; (2) garde `Reported_Key ≤ MAX_REPORTED` de la déduplication déclarée INATTEIGNABLE et
  laissée dans le code ; test réécrit ; (3) durée du test taille réelle non mesurée ; (4) warning -gnatc
  Option_Resultinvariant ; (5) flake de preuve Set_Metadata (1 step limit puis prouvé).
- MA POSITION (avant revue Terra S4d) : (1) Post opaque : un client ne peut rien déduire du cas tronqué → ne
  satisfait pas « Post publique A-U5b-2 complète » d'O-U5b-23 ; acceptable seulement si la définition d'Is_Prescribed_Cut
  est lisible dans la spec (fonction d'expression ghost dans la partie PRIVÉE ou visible) ; à classer par Terra, P1
  probable ; (2) garde inatteignable = code défensif / inatteignable → règle : à l'humain si confirmé (ou retirer la
  garde en prouvant la borne par Pre/invariant) ; (3) mesure exigée ; (4) à vérifier antérieur ; (5) à surveiller.
- Terra r1 S4d `b993e4ae` (archivé) : DO NOT SHIP. P1-S4D-01 Post publique de Bounded_Failure_Text opaque
  (Is_Prescribed_Cut défini dans le corps) ; P1-S4D-02 garde Reported_Key ≤ MAX_REPORTED défensive inatteignable
  (supprimer, prouver la Pre d'Append_Key par borne structurelle/invariant) ; P3 nom du test dedupe. Concordant avec
  ma position → pas de question. Refus revue S4d : 1. Correctif après S5a.
- S5a Haiku `66f83985` (EN ATTENTE, WIP dans le worktree, /tmp/u5b-s5a/s5a-wip.patch) : Q-U5b-36 : passer
  Descriptions en UTF-8 casse 84 appels hors S5a (typed_constraints.adb 366-388 : 56 ; types-constrained-strings.adb
  2853-2919 : 26 ; concrete_effects.adb:703 : 1). Options : (a) conversion au site d'appel par Message_Text_Of ;
  (b) fusion S5a..S5e ; (c) garder String_Type dans les constructeurs.
- MA POSITION Q-U5b-36 (avant avis Terra) : (a) = précédent A-U5b-3 (conversion au site d'appel = mécanique) + chemin
  total A-U5b-23 ; ponts temporaires, retirés quand S5b/S5c migrent les appelants (à lister au rapport) ; risque à
  vérifier : substitution sur octets mal formés change-t-elle un résultat OBSERVABLE (comparaison, sérialisation) ?
  si oui → pont à éviter ou question ; (b) rejetée (taille) ; (c) contredit O-U5b-24.
- Terra `744e6ee3` (archivé) : Q-U5b-36 → (a) ; Descriptions ne valident jamais ; U+FFFD seulement dans l'IR d'un texte
  mal formé du code applicatif → O-U5b-25 (consensus) ; codeur S5a 66f83985 relancé.
- A-U5b-33 (humain) = (c) Normalized_Key publique exécutable + Post de Set_Metadata sur la clé normalisée.
- MA POSITION forme A-U5b-33 (avant avis Astra) : `function Normalized_Key (Key : UTF_8_String) return UTF_8_String`
  = `Simple_Lower (Key)` rebasé à 1 ; relation : Equal_Case_Insensitive (L, R) ⇔ Normalized_Key (L) = Normalized_Key (R)
  (vrai si Simple_Lower est déterministe et indépendant des bornes : à établir) ; Has_Metadata (Ctx, K) spécifié
  publiquement par une fonction de clés normalisées (ex. `Has_Normalized (Ctx, Normalized_Key (K))` ou Post de Set :
  `for all K2 => (if Normalized_Key (K2) = Normalized_Key (Key) then Has_Metadata (Ctx, K2) and Get = Value)`) ;
  BLOCAGE ATTENDU : le résultat UTF_8_String exige la bien-formation de Simple_Lower → Post dans libs/common →
  question humaine (Q-U5b-32 option a) ; alternative sans common : Normalized_Key qui rend un String (octets) au lieu
  d'UTF_8_String — écart à la lettre de A-U5b-33 → question aussi.
- Astra `347a0cf3` (archivé) : A-U5b-33 exige une Post de bien-formation sur Simple_Lower (libs/common) ; littéraux
  non prouvables même alors → Q-U5b-37 envoyée au parent (reco c : revenir à 7a38c757).
- S5a Haiku `66f83985` (archivé) : 2b41ecf1 (17 fichiers ; 3210 tests ; 13 ponts Message_Text_Of listés :
  typed_constraints.adb 365, 395, 396 ; types-constrained-strings.adb 2855, 2858, 2880, 2882, 2908, 2911, 2914, 2925,
  2929 ; concrete_effects.adb 704 ; sérialisation To_String_Type 1728, 1739, 1740, 1749, 1764 ; Value_Vectors privé :
  plus d'itération `for V of`, ni Clear/First_Element — capacité réduite à juger). VPS run f363663b @2b41ecf1 :
  build-dev/release/all-crates/test-cli/e2e RC 0 (vérifié) ; prove : DISQUE VPS PLEIN (77G/77G, No space left),
  prove-diff-cli et pre-review non lancés. Run précédent 55d66d54 @ca3787ac (sans le test non-ASCII) : 8 étapes,
  prove-diff = A-U5b-22 seul. proof-archive du slug = 5 Go. BLOCAGE remonté au parent.
- MA POSITION S5a (avant revue Terra) : forme conforme à O-U5b-24/O-U5b-25 ; ponts listés OK ; POINT À JUGER :
  Value_Vectors privé n'offre plus que Empty_Vector/Length/Is_Empty/Element/Append (perte de `for V of`, Clear,
  First_Element…) : itération par index reste possible (Length + Element) → capacité d'énumération conservée, mais
  Clear/remplacement perdus ; si des usages publics réels existaient, ou si la perte n'est pas couverte par
  O-U5b-24 (« lecture et ajout typés ») → question humaine (API publique) ; sinon OK. Clauses with retirées hors
  périmètre = mécaniques (-gnatwu).
- Terra r1 S5a `6680eaa0` (archivé) : SHIPS + P2 bloquant (doc contredit code) : Value_Vectors perd itération/&/Clear…
  (aucun usage) → Q-U5b-39 au parent (reco : accepter).
- Réponses humaines 2026-12-19 : A-U5b-35.1 = (b) Pre prouvable sur ajouts directs (chaîne de validateurs, agrégat
  d'erreurs) + compteur public, Is_Truncated seulement pour la collecte interne de Validate_All, tests adaptés ; avis
  Astra avant code. A-U5b-35.2 = (a) Get_Referenced_Arguments/String_Type_Array gardés et migrés (vecteur UTF-8
  ordonné). O-U5b-23/24/25 : pas de veto. A-U5b-33 rappelée (Q-U5b-37 en attente).
- MA POSITION A-U5b-35.1 (avant avis Astra) : même forme que A-U5b-30.B : `function Validator_Count (Chain) return
  Natural` et `Error_Count (Aggregate)` publics, Post ≤ capacité ; Pre des ajouts directs `Count < Capacity` (pas de
  clé : pas d'équivalence) ; Post des ajouts : compteur + 1 et élément ajouté lisible (Element (Count) = Item) ;
  constructeurs Post Count = 0 ; collecte interne de Validate_All : ajout interne privé sans Pre, `Is_Truncated` levé
  au dépassement (diagnostic observable) ; tests 154/305 réécrits : violation de contrat sous -gnata pour les ajouts
  directs, Is_Truncated pour Validate_All ; question si la capacité est un discriminant/générique non visible.
- Astra `f8af1669` (archivé) : forme A-U5b-35.1 → O-U5b-26 (consensus) ; Bind_Shortcuts = 2e collecte interne →
  Q-U5b-40 au parent (reco : Is_Truncated comme Validate_All).
- Correctif S4d r1 Haiku `b9166ba0` (en vol, rien commité, WIP /tmp/u5b-s4d-fix1/) : P3 fait ; P1-S4D-01 fait
  (Is_Prescribed_Cut avec Post publique complète ; lemmes Static Lemma_Cut_Prescribed, Lemma_Room_Continuations ;
  client privé Context_Contract_Client.Deduce_Truncated_Shape prouvé) ; execution.adb:347 1 NEW step limit
  (allègement de Join_Failure_Message demandé) ; P1-S4D-02 → Q-U5b-38 (type privé à invariant pour les 4 champs de
  déduplication d'Execution_State, public → forme publique de State change).
- MA POSITION Q-U5b-38 point 1 (avant avis Codex) : même patron qu'O-U5b-20 (Execution_State reste public, textes
  déjà dans des types privés Stored_*) : regrouper les champs de déduplication (Reported_Texts, Later_Error_Msg,
  Later_Truncated…) dans UN composant de type privé à Type_Invariant (borne K ≤ E1 + L + 4 tant que non tronqué)
  avec accesseurs en lecture pour Observation ; couvert par A9/O-U5b-20 SI aucune capacité publique n'est perdue
  (lecture conservée par accesseurs ; écriture directe des champs : à vérifier qui l'utilise) ; sinon question
  humaine. Garde défensive acceptée comme exception : NON (règle AoRTE).
- Astra `8bb24480` (archivé) : garde de clé ATTEIGNABLE (fait démenti) → Q-U5b-41 au parent (reco a : composant privé).
- Correctif S4d r1 Haiku `b9166ba0` (archivé) : b178d279 (P1-S4D-01 Post publique + client de preuve ; P3 ; helper
  Join_Bounded pour execution.adb:347 ; garde conservée) ; local dev/release/3210 tests/prove-unit 0 ; PAS de VPS
  (disque plein). S4d : revue r2 après Q-U5b-41.
- État : S4a, S4c, S1b-2b clos. S4b (Q-U5b-37), S4d (Q-U5b-41), S5a (Q-U5b-39 + VPS) ouverts. Suite : S5b.
- S5b Haiku `081150c9` (archivé) : d01f8b39 (19 fichiers ; Argument_Value_Function et formel Image en UTF-8, instances
  integers/modular/enumerations/floats/fixed_point ; Image_Text/Display_Image supprimés (privés ?) ; Modulus_Image
  réécrit ; 3212 tests ; prove-unit 10 unités 0). Ponts retirés : typed_constraints.adb 365, 395, 396. Restants →
  S5c (planification, accepté) : concrete_effects.adb:704 ; types-constrained-strings.adb 2855, 2858, 2880, 2882,
  2908, 2911, 2914, 2925, 2929. PAS de VPS (disque plein, 0 libre ; .owner du run S5a f363663b).
- MA POSITION S5b (avant revue) : conforme à O-U5b-24 ; points à vérifier : Image_Text/Display_Image supprimés —
  publics ? (capacité perdue → question) ; Modulus_Image réécrit : octets identiques pour toute base/valeur ?
  `To_String` en To_String_Type « mécanique » dans typed_constraints : conversion totale ?
- Terra r1 S5b `4902b50f` (archivé) : SHIPS, 0 finding. S5b : revue close ; gate VPS en attente.
- Parent 2026-12-19 : disque VPS vidé (64 %) ; autorisation permanente humaine au PARENT de vider la corbeille VPS/tour
  > 85 % (moi : prévenir, ne rien supprimer). Run f363663b (gnatwhy3 figés 7 h 20 sur execution_machine__chain_next)
  tué par le parent (humain OK). Runner `c722b2bb` : gate complet détaché sur la branche @358cda3f (S5a + S4d fix +
  S5b). A-U5b-37 = (c) : S4b revient à 7a38c757 + commentaire de spec (autre casse → tester Has_Metadata) ; A-U5b-33
  abandonnée ; Simple_Lower (Post de bien-formation + idempotence) → backlog libs/common ; clôture S4b par Terra neuve.
  A-U5b-39 = (c) : Value_Vectors garde la SURFACE COMPLÈTE d'Ada.Containers.Vectors en UTF-8 sur le vecteur privé,
  preuve complète ; avis Astra sur la forme avant code. Q-U5b-40 : l'humain demande si l'agrégat d'erreurs (et la
  chaîne ?) peut être NON BORNÉ et prouvable → Astra aveugle, puis question autoportante. A-U5b-41 = (a) : composant
  privé copiable à invariant pour les 4 champs de déduplication ; garde supprimée ; 2 agrégats middleware migrent.
- MA POSITION A-U5b-39 (forme, avant Astra) : vecteur privé enveloppant SPARKlib `SPARK.Containers.Formal.Unbounded_
  Vectors` (ou Formal.Vectors indéfini) d'éléments Stored_String ; exposer par fonctions/procédures la surface
  d'Ada.Containers.Vectors (Cursor, First/Next/Has_Element, Element, Replace_Element, Append/Prepend/Insert/Delete,
  Clear, Find/Contains, First/Last_Element, Length, "&", "=", aspect Iterable pour `for V of`) avec profils
  UTF_8_String ; contrats tirés des modèles formels ; risque : grosse surface à prouver (≥ 1 j), pollution ; découper
  en petite unité privée.
- MA POSITION Q-U5b-40 (non borné, avant Astra) : faisable avec SPARKlib Formal Unbounded_Vectors (préc. dans le dépôt
  ? à vérifier) ; AoRTE : Append a pour Pre `Length < Capacity / Count_Type'Last` → borne résiduelle Count_Type'Last
  (non atteignable en pratique mais ATTEIGNABLE en théorie → Pre `Error_Count < Count_Type'Last` prouvable trivialement
  par l'appelant ? non : boucle non bornée…) ; allocation : Storage_Error hors du modèle SPARK (accepté par le projet ?
  à vérifier : ADR sur l'allocation) ; effet : plus de Max_Errors ni d'Is_Truncated si la borne résiduelle est prouvable,
  sinon Pre de taille Count_Type ; Bind_Shortcuts/Validate_All : plus de troncature. Coût ~1–2 j + tests.
- S5c Haiku `5e029a4d` (archivé) : 52bb69ce (conditions) + e1aeeca9 (effets) ; 3215 tests ; prove-unit : seule unité On
  touchée = types-constrained-strings.ads (0) ; autres Off/N/A. Ponts S5a retirés (strings 2855…2929, effects 704,
  Count_Image). Restants : When_Phrase, Rule_Witnesses, Validation_Failure (S5e). Render_Text interne String_Type.
- MA POSITION S5c (avant revue) : conforme O-U5b-24/A-U5b-35.2 ; à vérifier : façade Validation.Constraints.Fail_With_
  Message changée (mécanique ?) ; Text_Vectors : nouveau type public ou existant ? ordre identique ; Render_Text
  interne en String_Type + Message_Text_Of à la sortie : substitution observable sur texte mal formé (même classe
  qu'O-U5b-25 : IR/diagnostic seulement ?) ; unités Off : pas de régression de preuve.
- Runner `c722b2bb` (archivé) : run 20407626 @358cda3f : 7/8 RC 0, prove-diff = A-U5b-22 seul (VÉRIFIÉ hôte). S5b CLOS
  (jalon). S5a (A-U5b-42 à appliquer) et S4d couverts mais non clos.
- Réponses humaines : A-U5b-42 = (a) ; A-U5b-40 = (a). Mini-lot proof-archive-retention mergé : main = 1c93b4c4 →
  rebase au prochain point stable, avant le prochain gate.
- S4d fix r2 Haiku `781f573a` (archivé) : e9014f91 (style S5c) ; A-U5b-41 bloqué (Set_Metadata nouvelle clé, step
  limit) → Sonnet `eb87613b` (archivé) : 14769f76 (unités privées Failure_Messages + Metadata_Table ; 0 finding sur
  6 unités ; 3216 tests ; contrats publics inchangés).
- MA POSITION S4d r2 (avant revue) : P1-S4D-01 (b178d279) et P1-S4D-02 (14769f76) corrigés si : Post publique de
  Bounded_Failure_Text exploitable (client de preuve), garde supprimée et Pre d'Append_Key prouvée par l'invariant,
  aucune capacité perdue au-delà de A-U5b-41, contrats des métadonnées identiques (diff), Metadata_Table = délégation
  sans changement de sémantique (comparateur O-U5b-22, premier indice).
- Terra r2 S4d `e5244de0` (archivé) : SHIPS, P1-01/P1-02/P3 corrigés. Refus S4d : 1.
- Rebase Haiku `f9d8f96f` (archivé) : branche rebasée sur main 1c93b4c4 (24d2047c → 2c2c389a, sans conflit, 184
  commits à une ligne Signed-off-by) ; 3216 tests ; gate run 457aacb7 @2c2c389a VÉRIFIÉ hôte : 7/8 RC 0,
  prove-diff-cli = 3 FIXED + 2 NEW A-U5b-22 seulement. S4d CLOS, S5c CLOS (jalons au parent).
- État : clos S1b-2b, S4a, S4b, S4c, S4d, S5b, S5c. Ouverts : S5a (Value_Vectors A-U5b-42), S5d, S5e (A-U5b-35.1,
  O-U5b-26, A-U5b-40), S6, S7.
- S5a-2 Haiku `d0784dbc` (archivé) : bc1ce6ad (unité Aclida.CLI.Value_Vectors SPARK On, Formal.Unbounded_Vectors sur
  Stored_String ; surface A-U5b-42 ; 15 tests ; 3231 tests ; prove-unit 0). Écarts : (1) unité PUBLIQUE nouvelle
  (nommée par la spec publique de Descriptions) ; (2) curseurs = positions, pas de contrôle de péremption ; (3)
  Contains sans Post quantifiée ; (4) Find sans paramètre Index ; (5) Count sur Append/Prepend/Insert, Pre d'Insert
  plus stricte qu'Ada ; (6) Replace_Element (curseur) sans cadre sur les autres éléments.
- MA POSITION S5a-2 (avant revue) : (1) imposé (un enfant privé ne peut pas apparaître dans une spec publique) →
  acceptable, nom à signaler au parent ; (3)(6) contrats plus faibles que « preuve complète » : P2 si non bloquant
  pour un appelant, P1 si un usage réaliste ne se prouve plus (ex. Replace puis Element d'un autre index) ; (2)(4)(5)
  écarts mineurs à la surface Ada, acceptables (A-U5b-42 liste des opérations, pas leurs variantes).
- Terra r2 S5a `54a6ab92` (archivé) : DO NOT SHIP, 3 P1 de contrats de Value_Vectors : (VV-001) Replace_Element par
  curseur sans cadre ; (VV-002) les 4 "&" ne contractualisent que la longueur ; (VV-003) Next/Previous sans Post de
  succession, Find sans « première occurrence ». P3 acceptés : curseurs sans péremption, Contains via Find, Find sans
  Index, Count, unité publique nécessaire. Concordant avec ma position. Refus S5a : 1. Correctif après S5d.
- S5d Haiku `cf180e29` (archivé) : e8d5fe1a (Typed_Rule : Text privé Rule_Text.Texts + Id_Of/Message_Of ; Rule ×2,
  With_Id, With_Message UTF-8 ; façade ; égalité/défauts/message vide préservés ; 3235 tests ; unités hors SPARK).
  Ponts AJOUTÉS (UTF-8 → String_Type) : rule_witnesses.adb:124 (Validation_Failure, S5e), root_command (Diag.Error,
  Index), command-serialization (Emit_Str).
- MA POSITION S5d (avant revue) : conforme O-U5b-24 ; ponts vers String_Type = sens sûr (total) ; à vérifier : pas
  d'autre capacité perdue, docgen inchangé, `function "+"` supprimées dans des tests seulement.

## Positions et décisions S5a/S6 (2026-12-19, recopiées de /tmp/u5b-s6/positions.md, écrites avant les avis Codex)
MA POSITION (2026-12-19, avant avis Terra ; à verser dans notes.md) :
(a) Value_Vectors / Prerequisites.Vectors : exigences éditables avant la release (mémoire « requirements editable
prerelease », trace meta.decision) → ajouter une clause LLR sous l'HLR existante qui couvre Validation.Descriptions
(Value_Vectors, A-U5b-42) et ajouter Prerequisites.Vectors à implemented_by de llr_2 ; pas d'HLR/CONOPS nouvelle →
consensus, pas d'humain.
(b) Root_Command.Set_Epilogue : si c'est un wrapper qui TRANSMET le texte à Command (Command.Set_Epilogue déjà UTF-8),
O-U5b-17 (wrappers de transmission suivent le type de l'appelé) impose UTF-8 → oubli de S3, à corriger dans U5b ;
Root_Command.Set_Metadata a son propre magasin (Root.Metadata_Map), pas une transmission → périmètre U5e (root_command),
backlog.
Terra 111fa71e (aveugle, archivé) : concordant.
O-U5b-27 (consensus) : Value_Vectors = lacune LLR → nouvelle clause LLR synthétisée sous hlr_3_cli_validation.6, BORNÉE
aux listes UTF-8 ordonnées des descriptions One_Of/Not_One_Of et à leur lecture via Walk (implemented_by :
Aclida.CLI.Value_Vectors, Validation.Descriptions) ; Prerequisites.Vectors → ajout à implemented_by de
llr_2_cmd_prerequisites.8 ; pas d'HLR/CONOPS.
O-U5b-28 (consensus) : Root_Command.Set_Epilogue (Root.Epilogue, root_command.adb:2567) et Set_Metadata
(Root.Metadata_Map, :2540) stockent directement, pas de transmission à Command → hors O-U5b-17, périmètre U5e (backlog) ;
llr_7 ne doit pas affirmer l'identité de type avec ces deux opérations. llr_17:441 (API inexistante, hors lot) → backlog.

S5a fix r2 Haiku 672b6b6f (archivé, rien commité ; WIP /tmp/u5b-s5a-fix2/ + worktree) : VV-002 corrigé et prouvé ;
VV-001 contrat prouvé dans l'unité, client ghost non prouvé (instanciation, step limit) ; VV-003 : First/Last/Next/
Previous corrigés (Previous (Next (P)) = P ; cycle d'itération interdit), Find « première occurrence » NON exprimable
(curseur privé, pas d'index).
MA POSITION (avant avis Codex) : ajouter `To_Index (Position : Cursor) return Natural` (opération standard
d'Ada.Containers.Vectors) rend tout exprimable (Find : aucun élément égal aux index < To_Index (Result) ; Next : index
+ 1) mais sort de la liste de A-U5b-42 → API publique non décidée → question humaine, reco ajouter To_Index ; VV-001
côté client : boucle/lemme ghost à tenter par un Sonnet (escalade : Haiku bloqué) sans changer l'API.
- Terra 2ea89c28 (archivé) : concordant (Find première occurrence inexprimable ; reco To_Index) → Q-U5b-44 au parent. Worktree S5a remis à HEAD ; WIP : /tmp/u5b-s5a-fix2/ (wip-s5a-fix2.patch complet, wip-value_vectors-ads-current.patch, client .ads/.adb).
- S5e Haiku `9cf61115` (archivé) : RIEN codé ; Q-U5b-45 (questions.md, non commitée) : ajout interne partagé
  Validate_All / Bind_Shortcuts (A-U5b-40) exige une primitive visible des deux ; Aggregate_Result privé dans
  Validation ; un enfant privé de Validation n'est pas visible de Root_Command. Options : (a) unité privée
  Aclida.CLI.Validation_Collection (enfant d'Aclida.CLI) portant la représentation de l'agrégat et l'ajout interne,
  Aggregate_Result complété dessus (modèle Metadata_Table) ; (b) opération publique ; (c) boucle dupliquée.
  Signalé hors S5e : Aclida.CLI.Types.Validation_Failure (types.ads:76, String_Type) ; Text_Seam.Make_Error (String_Type).
- MA POSITION Q-U5b-45 (avant avis Codex) : (a), si légal en Ada : le CORPS de Root_Command (descendant d'Aclida.CLI)
  peut `with` un enfant privé d'Aclida.CLI ; la spec publique de Validation le nomme seulement en `private with` pour
  compléter Aggregate_Result → aucune API publique changée ; consensus suffit. (b) = humain ; (c) contredit A-U5b-40.
  Types.Validation_Failure : hors S5e tel que cadré par s5-design ? à faire classer (oubli de U5b ou autre lot).
- S6a Haiku `2500265c` (archivé) : 7239914d (llr_6, llr_7, llr_21, llr_2.8 implemented_by) + 7976f5ac (re-tag
  Test_Get_Values → llr_10_constrained_strings.4) ; validate-reqs 0 ; trace-check RC 2 : 15 E-TRACE-UNTRACED
  (tests Value_Vectors none:) + 5 E-TRACE-METHOD (Test_Text_Bridge_* → llr_8_parse.70 proof seule) — préexistants au
  diff S6a (par lecture) ; à régler avant S7 (clause Value_Vectors après S5a ; Text_Bridge : avis Codex).
- A-U5b-44 (ghost de position d'abord), A-U5b-45 (a1 : deux boucles + Mark_Truncated public) inscrites.

## Positions et décisions (suite, recopiées de /tmp/u5b-s6/positions.md)
d'Ada.Containers.Vectors) rend tout exprimable (Find : aucun élément égal aux index < To_Index (Result) ; Next : index
+ 1) mais sort de la liste de A-U5b-42 → API publique non décidée → question humaine, reco ajouter To_Index ; VV-001
côté client : boucle/lemme ghost à tenter par un Sonnet (escalade : Haiku bloqué) sans changer l'API.

MA POSITION Q-U5b-46 (2) (avant avis Terra, 2026-12-19) : si llr_8_parse.70 décrit un comportement OBSERVABLE que les
5 tests Test_Text_Bridge_* vérifient exactement, ajouter `test` à sa méthode de vérification (proof + test), précédent
de la règle --@covers partiel ; si la clause est une propriété de preuve pure (non observable), re-taguer les tests vers
la LLR observable qu'ils vérifient (ou none: avec raison). Exigences éditables avant release (A8), avec meta.decision.
Terra f98638e0 (aveugle, archivé) : llr_8_parse.70 décrit un comportement OBSERVABLE (octets bruts de la tranche
d'origine ; repli texte) ; les 5 tests le vérifient (clause « origine reçue ») → option (a) : ajouter `test` à la
méthode de .70 (proof + test), README:132-140 ; commentaires des tests : préciser qu'ils couvrent la clause d'origine
reçue (pas exhaustifs). Concordant → O-U5b-29 (consensus) ; à appliquer en S6c (avec la clause Value_Vectors).
- S5a fix r3 Sonnet `d6b32b61` (archivé) : 19b9f564 (voie (b) A-U5b-44 : ghost public `Position_Index` (Ghost =>
  True ; Static refusé car utilisé en Post) ; First/Last/Next/Previous/Element/Replace_Element (cadre par index)/Find
  (première occurrence)/« & » contractualisés ; client privé Value_Vectors_Contract_Client prouve les 4 propriétés ;
  prove-unit 0 ; 3238 tests (avant format ; build+preuve refaits après format)).
- MA POSITION S5a r3 (avant revue) : 3 P1 corrigés si le client prouvé n'utilise que le contrat public ; Position_Index
  = ajout d'API ghost décidé (A-U5b-44) ; cadre exprimé par index (pas par curseur) acceptable (Ada : curseurs =
  positions).
- Terra r3 S5a `4055e3a8` (archivé) : SHIPS, P1-VV-001/002/003 corrigés. Refus S5a : 1 (r2). Gate commun à venir.
- S5e Haiku `5d6cda9d` (archivé) : 284d4b76 (16 fichiers ; Validation tout UTF-8 ; contrats O-U5b-26 ; Is_Truncated
  (Chain) supprimé ; Mark_Truncated public AJOUTÉ ; deux boucles commentées (validation.adb, root_command.adb) ; ponts
  retirés rule_witnesses/concrete_effects (Custom_Message) ; restants : Failure_Of_Text, Tr_Template/Generate_Auto_
  Message, Arity_Result.Error_Message, exemple command-shortcuts ; 3239 tests ; prove-unit 6 unités 0 NEW).
  Écarts : (1) chemin de troncature de Validate_All non testé (inaccessible avec les capacités par défaut 16/32 ;
  Validate_All sans paramètre de capacité) ; (2) 2 surcharges d'Add_String_Validator (pas 3) ; (3) Add_Error
  (UTF_8_String) Post sans « erreur lisible » (Make_Error sans contrat, libs/common) ; (4) borne de Get_All_Errors :
  preuve 0 mais décharge de la Pre d'Append non établie.
- MA POSITION S5e (avant revue) : (1) atteignable par configuration (chaîne jusqu'à 64 > erreurs 32) → test sous
  capacités configurées impossible sans .gpr/alire → P2 couverture, à signaler ; si la troncature est INATTEIGNABLE
  dans toutes les configurations autorisées → code inatteignable = humain ; (2) OK si l'ancienne API n'avait que 2 ;
  (3) P2 acceptable (Post compteur suffit à la Pre suivante) ; (4) à vérifier : si la Pre d'Append est déchargée par un
  invariant réel, OK ; sinon AoRTE → P1.
- S6c Haiku `303b52e9` (archivé) : 877e4e8d (llr_9_val.38 Value_Vectors ; llr_8_parse.70 test+proof) + 27a23243
  (18 tags Value_Vectors → llr_9_val.38) ; validate-reqs 0 ; trace-check 0 (était 20).
- Terra r1 S5e `d4a4de52` (archivé) : DO NOT SHIP, P1 Get_All_Errors non borné (preuve vide, corps Off) →
  Q-U5b-47 → A-U5b-47 = (a). Refus S5e : 1.
- S6b Haiku `a8623b30` (archivé) : 713a281e (README, ~10 docs/guide, 2 docs/architecture ; API U5c/U5e laissées ;
  inventaire périmé sur shortcuts/shell-completions (restés String_Type)). Pas de contrôle de docs dans le Makefile.
- S5e fix r1 Haiku `8d659116` (archivé) : RIEN codé ; Q-U5b-48 (questions.md) : Validate_All ne peut pas établir la Pre
  A-U5b-47 : textes traduits des validateurs intégrés (Message_Text_Of borné à Natural'Last/3), motif de
  Matches_Pattern (longueur libre), Validation_Failure (callbacks utilisateur) ; Bind_Shortcuts idem. Note :
  /tmp/u5b-s5e-fix1/NOTE.md.
- MA POSITION Q-U5b-48 (avant avis Codex) : (A) du codeur (Pre sur Validation_Failure + motif + borne du catalogue
  I18n) cascade jusqu'à l'I18n (contrat de traduction ou rejet au chargement) → coûteux ; préférer une COUPE PAR MESSAGE
  À L'INSERTION avec marqueur, en réutilisant l'unité prouvée Failure_Cut (précédent A-U5b-2), ce qui borne le total sans
  obligation pour les appelants — mais A-U5b-47 a interdit la troncature : c'est donc une révision de décision humaine
  → question au parent avec les deux voies.

## Suite (recopiée de /tmp/u5b-s6/positions.md)
reçue (pas exhaustifs). Concordant → O-U5b-29 (consensus) ; à appliquer en S6c (avec la clause Value_Vectors).

S5e fix r3 Sonnet 9dd87ace (archivé) : A-U5b-48 non terminé ; meilleur état v11 = 3 findings (discriminant
Max_Errors non borné pour le prouveur, lien Capacity ↔ Max_Errors) ; v12 7, v13 GNAT BUG (dérivation de Log), v14 8 ;
worktree en v14 ; tout dans /tmp/u5b-s5e-fix3/. Escalade → Opus (profil Architecte), dernière tentative, puis parent.
Affaiblir la Post `Error_Count <= Max_Errors` (préexistante) = humain, non autorisé.
- Gate VPS runner `fb742028` (archivé) @e47f8c1c : 8/9 attendus (reqs VERT), pre-review RC 2 MASKING (arity.adb:451
  Off préexistant reformaté) → Q-U5b-49 (waiver) au parent. Jalon S5a + S5d clos (fond) envoyé.
- S5e : Haiku fed4e8dc (13 findings) → Sonnet 9dd87ace (meilleur 3 ; v13 GNAT BUG) → Opus `78d8b5f1` (archivé) :
  424019a5 (A-U5b-48 : coupe à l'insertion, Get_All_Errors PROUVÉ, Error_Log sans discriminant, Post Add_Error exacte
  Is_Cut_Message ; ghost publics Stored_Message/Is_Cut_Message/Errors_Preserved ; 3243 tests). CAUSE des échecs : CACHE
  VC périmé (.proof-cache/.../vc non vidé par --clean) → alerte outillage au parent. pre-review local : MASKING FAIL
  14 (1 reformatage arity ; 13 Off AJOUTÉS sur des corps de validation.adb).
- MA POSITION S5e r2 (avant revue) : P1-01 corrigé si Get_All_Errors prouvé non vide ; Post de Mark_Truncated via
  Errors_Preserved = non affaiblie si Errors_Preserved implique message par message (à vérifier) ; Off ajoutés sur les
  corps : si le corps du paquet est désormais SPARK On, un sous-programme dont la SPEC est Off exige un corps Off
  (RM SPARK) → masquage ÉQUIVALENT à main (pas de nouvelle exclusion) ; sinon superflus → à retirer ; Translated
  (fonction nouvelle) Off = nouveau masquage → à justifier.
- Terra r2 S5e `c437a065` (archivé) : DO NOT SHIP ; P1-01 CORRIGÉ ; P1-02 : Post publiques affaiblies (Add_Error (Error),
  Mark_Truncated : plus d'égalité Message (Get_Error) car Make_Error (libs/common) sans Post) → Q-U5b-50 au parent (reco :
  Post de Make_Error dans libs/common). Off : 11 corps = (a) exigés par SPARK, équivalents à main ; Count_Image (l.26) et
  Translated (l.32) = (c) nouvelles exclusions → Q-U5b-49 reformulée ; tentative de les rendre On confiée à Sonnet.
  Refus S5e : 2.
- Sonnet `dbdf8b38` (archivé) : 5197a92b (Count_Image sans aspect comme à main ; Translated supprimée → appels directs à
  Text_Seam.Message_Text_Of, frontière existante ; PROOF_CACHE=off prove-unit validation 0 ; 3243 tests). pre-review
  MASKING FAIL réduit à 5 : arity.adb:451 + validation.adb:175, 207, 350, 428 (corps de specs Off).
- A-U5b-49 : mini-lot MASKING mergé (main = origin/main = 2eb44d85) ; plus de waiver ; rebase avant le prochain gate.
  TOUR injoignable en SSH (parent 2026-12-20) → à signaler avant S7.
- S5e fix r5 Sonnet `af06a230` (archivé) : d93bab1d (common : Post de Make_Error ; Message en fonction-expression
  privée ; With_Context réordonné pour la preuve) + dbf1522e (cli : Get_Error Post = Stored_Message ; Add_Error ×2 et
  Mark_Truncated rétablis via Message (Get_Error)). common 179 tests, cli 3244. VÉRIFIÉ hôte run c1588483 @dbf1522e :
  10 étapes RC 0 sauf prove-diff-cli = 2 NEW A-U5b-22 ; prove-diff-common/style 0 NEW.
- MA POSITION S5e r3 (avant revue) : P1-02 corrigé si les Post publiques sont au moins aussi fortes qu'avant le lot
  (modulo la coupe décidée A-U5b-48) ; libs/common : Make_Error renforcé sans casse, Message fonction-expression privée
  (même sémantique), With_Context inchangé fonctionnellement → à confirmer.

## Suite (recopiée de /tmp/u5b-s6/positions.md, positions écrites avant les avis)
worktree en v14 ; tout dans /tmp/u5b-s5e-fix3/. Escalade → Opus (profil Architecte), dernière tentative, puis parent.
Affaiblir la Post `Error_Count <= Max_Errors` (préexistante) = humain, non autorisé.

(2026-12-20) Terra r3 S5e 9d1a9599 (archivé) : SHIPS, P1-02 corrigé → S5e CLOS (jalon). Rebase sur 2eb44d85 : a7b12bda
(codeur d4445d7b en vol : .pot, build, tests, pre-review).
MA POSITION S6 (avant revue Terra) : llr_6/7/21, llr_2.8, llr_9_val.38, llr_8_parse.70 conformes aux décisions
(O-U5b-27/28/29) si chaque texte est vrai au HEAD ; re-tags --@covers conformes à la règle partial clause ; docs : snippets
vrais au HEAD, API U5c/U5e non présentées comme UTF-8 ; points à vérifier : llr_9_val.38 ne promet pas un conteneur
généraliste ; docs non mises à jour après S5e (coupe 64 Kio, Mark_Truncated, Is_Truncated de la chaîne supprimé).
Terra r1 S6 30bf2cff (archivé) : DO NOT SHIP, P2-S6-01 : docs/guide/reference/api-validation.md:172-179 parle encore
de back ends anystrings multiples (standard / other back ends) — contredit ADR-0045. Correctif doc après d4445d7b ;
refus S6 : 1.
- Codeur Haiku `0ec1d3d0` (archivé) : .pot f8337bb9 (références `#:` seules, 0 msgid changé) ; rebase sur main 52ab9876
  (216 commits, Signed-off-by OK) ; e57ab641 (P2-S6-01 : api-validation.md, paragraphe « Sensitive Values » sans back
  ends ; doute du codeur : détail U+0130 / repli simple retiré sans vérification) ; pre-review local PASS (MASKING
  PASS, 24 NEEDS-EVIDENCE). VÉRIFIÉ hôte run 6272ca8f @e57ab641 : 15 étapes RC 0 sauf prove-diff-cli = 2 NEW A-U5b-22
  (common/style 0 NEW) ; test-cli 3244/3244 (le 3182 local = binaire de tests périmé). TOUR hors ligne : S7 attend.
- MA POSITION S6 r2 (avant revue) : P2 corrigé si le paragraphe décrit le comportement réel (comparaison, longueurs en
  points de code, repli de casse) ; si le détail U+0130 retiré était vrai et utile, le rétablir sans la matrice.
- S6 : Terra r2 7cf45433 et r3 fb88d081 (archivés) = DO NOT SHIP sur des P2 de doc SEULEMENT (règle rappelée par le
  parent : un DO NOT SHIP à P2 seuls n'est pas un refus ; pas d'escalade pour de la doc). Correctifs Sonnet 0df446c6
  (926b6b19 : repli de casse qui conserve la longueur, U+0130) et 1877d3d9 (789f8f7a : règle exacte du mot entier).
  Vérification bornée Terra 450e7d52 : SHIPS. S6 CLOS. Refus S6 (P1) : 0.
- État : TOUS les sous-lots de code/exigences/docs clos (S1a-S6). Reste S7 (tour hors ligne). Préparation : diff de
  baseline A-U5b-22 à montrer au parent avant commit.
- Diff de baseline (Haiku `7d109230`, archivé) : /tmp/u5b-baseline/cli-baseline.diff ; 5 lignes A-U5b-22 exactes +
  160 lignes de format → Q-U5b-51 au parent. Tour joignable de nouveau (parent 2026-12-21, MTU Tailscale contourné).
- report.md « prêt à merger » rédigé (Haiku `ab3b342d`, archivé, bdc1888f) ; « à vérifier » complétés par moi.
- (2026-12-21, n°3 13804930) n°2 archivé. Baseline a7d7e16b (codeur c4cb1942, prove-diff 111=111). Closing tour run
  8d701215 @a7d7e16b : 19/21 RC 0 (vérifié .rc/.meta) ; coverage RC 2 (régression env_read_failure:289) ; pre-review
  RC 2 MASKING (baseline). Q/A-U5b-52 : correctif dbbefce7 (codeur 2be47119) ; waiver en attente de l'humain.
  Prochaine action : sur réponse waiver, closing complet tour au HEAD (avec pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING
  si accordé), puis ci-local-fast VPS, report § b, rapport PRÊT À MERGER.
- Closing tour r2 run 9e73fbaa @90aad76d (runner 3bf38fe7) : 20/21 RC 0 (vérifié) ; pre-review RC 0, seul MASKING waivé =
  baseline cli.txt ; coverage RC 2 = ratchet : ~45 violations de plus sur 20 fichiers libs/cli (aucun check-coverage
  dans les gates du lot). Q-U5b-53 au parent (proposé : tâche coverage Haiku, inatteignables → questions.md ; pas de
  mise à jour de baseline). En attente.
- Coverage (A-U5b-53) : Haiku bb345d5c (2fc133c5..fa7e1007) puis escalade Sonnet 8a2d2f5e (407a4f61, 78636be5, fbe29568,
  a7b57984 retag 18 --@covers inventés, 461149c2 check-client, 37c1dacb P2-01). Local : 3272 tests, trace-check 0,
  validate-reqs 0, check-client 0, prove-diff 0 NEW (env_decisions.ads:69 = session périmée, 0 finding à froid à
  fa7e1007 et a7b57984). check-coverage : restent arguments.ads, command-options.ads, completion-engine.adb,
  validation.adb → Q-U5b-53-PUB + Q-U5b-53-11 au parent (en attente). Revue Terra r1 f95736d9 DO NOT SHIP P2-01 seul ;
  r2 bd412406 SHIPS. Refus P1 : 0.
- A-U5b-53-PUB appliquée (Sonnet 8a2d2f5e, 99a5e3e0..dd3eb82b) : Q-3 retrait (partie PRIVÉE, pas d'API publique), Q-2
  "=" de stockage, Q-7 test, Q-4 1af50b23 ; Q-1 abstraite mesurée puis annulée (pire couverture, casse l'API) →
  Q-U5b-53-14 au parent ; Q-5 sans objet. check-coverage local RC 0, prove-diff 0 NEW. Revue Terra r3 9e42f9de :
  DO NOT SHIP, P1-01 CONFIRMED (1af50b23 : Assertion_Error si Max_Collected_Errors < Max_Chain_Validators, config
  alire.toml non par défaut) → Q-U5b-53-15 au parent (reco : revert + baseline +1 ou crate de test config) ; P2-01
  4bc82839, P2-02 a760ab48 corrigés. Refus P1 coverage : 1. En attente de A-U5b-53-15 ; puis Terra r4 neuf (delta).
- A-U5b-53-11 (B) 76958240 ((<>), branche null d'Apply retirée) ; A-U5b-53-14 état gardé ; A-U5b-53-15 (A2) revert
  85980416 + crate libs/cli/tests/validation_truncation b9c002f5. Local : gmake test 0, check-coverage sans restriction
  RC 0 (validation.adb 11 = baseline), prove-diff 111=111. Terra r4 407d6543 (delta) : SHIPS. Refus P1 coverage : 1.
  Suite : closing tour complet (waiver MASKING cli.txt) au HEAD, puis ci-local-fast VPS, report.
- (2026-12-22, rédacteur) report.md rempli, « Prêt à merger ». Closing complet VPS vert : run 6ab5d0e2 @e9575ded, 21/21
  RC 0, state=ok (tour hors ligne, A-U5b-54) ; coverage 90,56 % (« none grown »), prove-diff-cli 111 = 111, waiver
  MASKING limité à cli.txt. Delta e9575ded..c2253c30 = 3 sondes probe_* + workflow/ : pas de closing refait (parent) ;
  run final VPS au HEAD (ci-local-fast, pre-review, dco, reqs) EN ATTENTE, lignes « à remplir » en § b.
  Historique réécrit (accord du parent) : 6 commits qui s'annulaient retirés, sauvegarde backup/u5b-pre-squash-346c5db1
  (tête 346c5db1, arbre identique) ; les hashes S7 d'avant sont à y chercher. Reste 1 « à vérifier » (§ API publique).
- (2026-12-22) Run final VPS 3565ffb9 @6cf68e32 : ci-local-fast, pre-review (waiver), dco, reqs RC 0 (vérifié). U5b PRÊT À
  MERGER ; rapport envoyé au parent. Reste humain : merge/push ; backup/u5b-pre-squash-346c5db1 à supprimer après merge.
