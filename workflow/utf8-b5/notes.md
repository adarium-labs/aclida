# utf8-b5 — notes (passation)

Lot transverse B5 du chantier utf8-string-type (décision humaine B5 = A du 2026-12-08, workflow/utf8-u4/report.md
§c-§f) : capacité des opérations de texte croissantes au-delà de Natural'Last — préconditions de longueur en octets
(Style.Hyperlink/Render, Terminal.Concat/Indent, Reflow.Wrap/Fill), alignement LLR (llr_27_style_hyperlink…),
propagation aux appelants libs/cli jusqu'à preuve, tests de seuil sans grosse allocation.
Branche `feat/utf8-b5-capacity`, base main d81296ab. Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-b5 ;
Paseo workspace wks_0bd40eeafe1294be. Décisions : Q-B5-n (humain), O-B5-n (orchestrateur). Rapport au parent.
Concurrence : lot U5a en parallèle (worktree utf8-u5a) ; B5 merge EN PREMIER. .proof-cache copié, obj/ absent
(reprouver common puis style d'abord).

## Règles permanentes (humain) — s'appliquent à toutes les sessions
- 2026-12-06 — Revue aveugle préalable de TOUT questionnement : question humaine ET arbitrage O-U4 tranché par
  l'orchestrateur (refus/acceptation d'écart, réfutation de finding, choix de représentation ; aucune exception pour les
  petits arbitrages). D'abord, revue indépendante de la problématique : Codex Astra high (choix de conception) ou Terra
  (classification, atteignabilité). Le problème lui est donné À L'AVEUGLE (code + faits, sans options ni
  recommandation). Puis comparer ; la décision ou la question indique « consensus » ou « divergence » et cite toute
  option nouvelle proposée par le relecteur.
- 2026-12-06 — Jamais `Ada.Strings.Unbounded` (ni appel ni nom) dans le code Aclida pour stocker des données (seule
  exception : la vue complète privée de `Aclida.UTF_8_Storage`, ADR-0045 §3). Si une preuve l'exige → le codeur
  s'arrête, question humaine.
- 2026-12-06 — (parent) Tout packet codeur exige, AVANT chaque commit et chaque gate : `awk 'length > 120'` sur les
  fichiers modifiés (sortie vide) et compilation des tests (build côté tests). Un gate complet ne sert jamais à trouver
  une ligne trop longue.
- 2026-12-07 — (parent) Le démon Paseo collecte l'exécution d'un agent resté IDLE : un agent qui rend la main pendant
  qu'un gate détaché tourne n'est jamais réveillé. Tout packet codeur/runner : ne JAMAIS rendre la main pendant un
  gate ; attendre au premier plan en boucle courte bornée (`tail --pid` ou `for i in $(seq 1 N); do test -f <étape>.rc
  && break; …; done`, chaque appel < 10 min, répété jusqu'au .rc), puis rapporter. Orchestrateur : agent sans
  notification dans le délai attendu → vérifier .rc/git log et relancer par send_agent_prompt.
- 2026-12-08 (parent, lancement U4) — Toute modif d'API Ada publique NON déjà décidée (plan, ADR-0045) → question
  avant de coder. Aucune modification de baseline preuve/couverture ni d'exemption sans accord humain explicite (diff
  exact). Ni code défensif, ni Assume, ni Annotate ; code inatteignable → humain. Codeurs : gates via
  `gmake local-gate LOCAL_ARGS="…"` uniquement. Clôture : `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl
  feat/utf8-b5-capacity closing"` (preuve sans cache) puis `ci-local-fast` sur le VPS ; vérifier chaque .rc
  soi-même. Un seul agent écrivain par worktree ; codeur Haiku 5.5 neuf par tâche ; relecteur Terra neuf par round,
  à l'aveugle ; escalade 2 refus → Sonnet 5.5 → 2 refus → Opus 5.5 → parent. Serena dans chaque prompt.
  Commits Conventional `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par fichier.
  Ni merge ni push. Handoff à ~120k tokens. Coordination jobs lourds : `flock /tmp/aclida-heavy.lock` (lot CI-W
  en parallèle).
- 2026-12-11 (parent) — Mémoire locale (16 Gio, ~14 pris ; gnat1 de U5a tué par OOM) : (1) tout build/test local
  sous `flock /tmp/aclida-heavy.lock` et limité à `-j2` (`alr build -- -j2` ou équivalent gmake) ; (2) gates complets
  (gmake test, e2e, prove multi-unités) sur le VPS via remote-gate ; en local seulement compilation et tests ciblés ;
  (3) au plus 2 sous-agents vivants à la fois dans le lot ; archiver tout agent fini (libère Serena/ALS).

## Session 1 (2026-12-11, orchestrateur Opus 5.5)
- Skills chargés ; état versionné créé. Étape 1 : exploration déléguée (lecture seule) → plan.md (delta API) ;
  avis aveugle Astra high ; rapport au parent avec question d'API. Aucun code d'API publique avant réponse humaine.
- Explorateurs lecture seule (Haiku 5.5, srv_tKppX7rQUaTw) : A e2c47bd8-1e1e-4261-b692-ceb47370f4de (formules octets +
  contrats + LLR), B caa9f5a3-a40a-48ae-b2d2-ac5d4c20afba (appelants hors crate, classes a/b/c). En attente.
- Explo A finie : formules octets (Render |T|+58 ; Hyperlink |U|+|L|+14 ; Concat |L|+|R| ; Terminal.Indent By·(1+k)+n ;
  Wrap non borné via Options (P_s répété) ; Repeat_Plain N·|C| ; Reflow.Indent n+P·k'). Aucune Pre de longueur
  aujourd'hui. aclida-terminal.adb SPARK_Mode Off ; reflow.adb sans pragma (contradiction avec .ads). llr_27 item 7
  dit « no length cap ». Points annexes : Wrap Init_Raw 4n+4 (CE possible), Tokens_Out Max_Tokens 65536 perte
  silencieuse (à classer : défaut hors périmètre ?).
- Explo B finie : seul appelant SPARK On = Style_Seam.Render (+ renames Terminal_Seam) ; ~75 appelants dans corps Off
  (help-renderer, help-builder, diagnostics-rendering) ; ~35 exemples littéraux ; aucun appelant cli de Wrap/Fill/
  Indent/Hyperlink. plan.md rédigé (faits + appelants).
- Avis aveugle Astra high lancé : 88594abe-84c5-493d-a789-699a19a674d3 (forme des Pre, problème sans options).
- Astra fini (consensus avec la piste orchestrateur « Pre exacte + Post ») ; apports nouveaux : Byte_Length public,
  Indent_Count/Nonblank_Count, Wrap_Fits/Fill_Fits (Fill double LF ⇒ formule Wrap ne couvre pas Fill), Style_Seam
  expansion ×3 des octets invalides (Message_Text), tampons temporaires du corps Wrap (CE dès 1 octet + indent 9).
- Q-B5-1 / Q-B5-2 écrites dans questions.md, rapport au parent. BLOQUÉ en attente. Prochaine action : sur réponse,
  packet LLR (Haiku) puis .ads.
- 2026-12-11 parent : Q-B5-1 transmise à l'humain. Q-B5-2 renvoyée faute de revue aveugle → Terra neuf
  668d916b-1a9b-4bf5-989c-9628dcc126be (a/b/c sur aclida-reflow.adb, sans options). Si entrée minimale fournie :
  test de confirmation par Haiku dans un worktree jetable, sans commit sur la branche du lot.
- Brouillons LLR + tests de seuil (hypothèse A, sans commit) : Haiku 82639771-9511-4312-85ed-fc048857e1b3 →
  workflow/utf8-b5/draft-{llr,tests}.md.
- 2026-12-11 : Q-B5-1 = A (humain). Feu vert LLR + .ads + implémentation pour cette partie. Wrap_Bytes/Fill_Bytes
  considérés couverts (cités dans la question A). Tout autre symbole public = nouvelle question.
- Terra 668d916b fini : (a) CONFIRMÉ CE Init_Raw/Subs_Raw (Wrap("x", Initial_Indent => 9 espaces) → adb:600 ; Subs
  → :602 ; Fill idem) et débordement Tab_Width => Positive'Last-2 (adb:543) ; (b) CONFIRMÉ troncature Max_Tokens à
  65 537 HT (1 octet perdu) ; (c) a = capacité/dimensionnement, b = perte silencieuse à plafond fixe (autre classe).
  Consensus avec ma classification initiale. Sonde jetable Haiku 3a353fce-fed8-41fe-8e37-d1e4638ec94a dans worktree
  utf8-b5-probe (wks_d1726ec448473877, branche scratch/b5-reflow-probe, à archiver après).
- Brouillons committés fac79596 (draft-llr 26 tests proposés). T1 LLR : Haiku 473d14b1-39e9-489b-8cca-f1873db398ca
  (gate validate-reqs ; terminal sans HLR évidente → Q-B5-3 possible). Refus revue T1 : 0.
- 16:10 : sonde 3a353fce et T1 LLR 473d14b1 FERMÉS (appels ToolSearch/ctx_search refusés « attendre instructions ») ;
  aucun commit, worktree lot propre. Processus orphelin `flock … alr build` de la sonde tué (pid 1793122).
  T1 a lu sans écrire : aucune HLR ne couvre Aclida.Terminal (draft parent hlr_11_style.1 = placeholder) → Q-B5-3
  à poser (revue aveugle d'abord). Q-B5-2 mise à jour (consensus Terra, entrée minimale, test non exécuté).
- Parent : fermeture 16:10 non voulue. Relances : T1 LLR (hors terminal) Haiku ce5fdeda-5494-48bb-868f-774295c5b021 ;
  sonde jetable Haiku 79e59b2f-1a4a-4ca6-a5a1-e14a285236ad (1 cas, bon marché sinon abandon) → puis trash
  utf8-b5-probe + archiver wks_d1726ec448473877 + supprimer branche scratch/b5-reflow-probe ; revue aveugle Q-B5-3
  Terra cb1da841-e8ba-492b-9615-03ad020024cf. Q-B5-2 posée à l'humain par le parent. Ordre : style, terminal, reflow.
- Sonde 79e59b2f : CONFIRMÉ par exécution — Wrap ("x", Initial_Indent => 9 espaces) → CONSTRAINT_ERROR
  aclida-reflow.adb:600 range check failed (build RC=0, run RC=0). Worktree jetable nettoyé (trash), workspace archivé,
  branche scratch/b5-reflow-probe supprimée.
- Terra cb1da841 fini : aucun HLR/CONOPS ne couvre Aclida.Terminal ; précédent HLR dédié par lib → Q-B5-3 écrite
  (option 1 : extension CONOPS humaine + hlr_14_terminal + llr_41). Envoyée au parent.
- T1 ce5fdeda fini : commit 0210ddee (llr_26.10, llr_27.7/.9/.10, llr_32.9, llr_33.6, llr_34.5), validate-reqs RC 0
  (vérifié : 5 fichiers). Map de migration régénérée committée à part. Render : Pre uniforme 58 (= texte de Q-B5-1 A ;
  le raffinement H=0 d'Astra exigerait un symbole hors liste → non retenu, pas de nouvelle question).
  Nom choisi : Link_Reserve. Style_Seam : aucune LLR (seam privé cli) → Pre sans LLR propre.
  Défaut préexistant relevé, hors périmètre → registre U5 : Fill sur entrée blanche non vide renvoie des LF,
  contredit llr_33.5 (« returns empty »). Push_Style tronque une séquence ANSI > 64 octets (à classer U5).
- Lancés : revue Terra r1 des LLR (dc335b4b-d198-4fbe-a380-95ab54251053) ; T2 style+Style_Seam Haiku
  7170410c-d9a0-40bb-96ab-0292fc46ccf3 (seul écrivain). Refus : T1 0, T2 0.
- Revue r1 LLR (dc335b4b) : DO NOT SHIP. P1 statut draft dans conteneur tracé (README:43) ; P2 Link_Reserve ambigu
  pour Try_Hyperlink Err. Refus E4 : 1. O-B5-1 : correction = passer les items à `implemented` dans le commit qui
  livre leur code (style : T2, suite queue ; reflow : E5c) plutôt que déplacer en backlog puis revenir ; P2 corrigé
  par T2. Revue r2 LLR (Terra neuve) à la fin de E5a jugera (à l'aveugle) — tient lieu de revue de l'arbitrage.
  Les items llr_32.9/33.6/34.5 restent draft jusqu'à E5c : à NE PAS merger avant.
- Q-B5-2 = 1 (humain) : tampons Reflow corrigés dans E5c, tests régression (indent 9 Wrap/Fill, Tab_Width ~Positive'Last).
  Défauts reportés U5 (report.md §f) : Max_Tokens troncature silencieuse ; Fill entrée blanche ≠ llr_33.5 ;
  Push_Style tronque ANSI > 64 octets (à confirmer).
- Q-B5-3 = 1 (humain). Brouillon feuille CONOPS (diff non committé, workflow/utf8-b5/conops-leaf.diff) : Haiku
  99ba4ddc-3bea-4941-b905-efccf75c8d83 → diff au parent pour validation humaine, puis hlr_14_terminal, llr_41.
- Brouillon CONOPS §5.5 fini (99ba4ddc) : workflow/utf8-b5/conops-leaf.diff, git apply --check rc 0 ; signoffs.yaml
  digest CONOPS à re-signer par l'humain. Revue aveugle Terra préalable à l'envoi : e799ce7c-9179-4222-b4ed-64e1acf7f3e8.
- Revue CONOPS e799ce7c : DO NOT SHIP P1 (« never places escape sequences » trop absolu : Plain/Styled acceptent ESC ;
  Render_To_Text matérialise sans écriture). Texte corrigé = proposition Terra (consensus), diff réécrit, apply ok.
  P2 : re-signature humaine du CONOPS ; pas de waiver si hlr_14 + llr_41 livrés dans B5 avant merge.
- T2 7170410c fini : c29fc9f5 feat(style) (Max_Render_Overhead, Link_Reserve ; Render Pre'Class/Post'Class car
  Style_Type tagué ; seam Pre sur To_Text) + 06cbd877 LLR style implemented + item 9 limité à Ok. Gate codeur :
  style tests 207/207, cli build 0, cli tests en -j2 RC 0 (alr -j0 OOM x3 à cause de U5a), prove common style all
  proved, prove_diff 0/0, prove-unit style_seam 0 unproved. Restes : commentaire spec Link_Reserve périmé ;
  miroir de test cli aclida_test_style.adb (SPARK On) sans Pre. Vérifié git log.
- Lancés : T3 terminal Haiku afeb54eb-27ce-4818-a650-b40481f787e2 (seul écrivain) ; revue Terra style+LLR r2
  22d3609f-c09f-4747-8f54-4e5356e9bdc6. Refus : E4 LLR 1 ; E5a 0.
- CONOPS §5.5 validé tel quel par l'humain (2026-12-11) ; appliqué et committé 8c530ddf. Action humaine post-merge
  (report.md) : re-signature conops (`gmake signoff`). hlr_14_terminal + llr_41 : agent lancé APRÈS la fin de T3
  (un seul écrivain/commit à la fois).
- Revue r2 style+LLR (22d3609f) : DO NOT SHIP. P1 libs/cli/tests/src/aclida_test_style.ads:24/.adb:22 (façade test
  SPARK On sans Pre de capacité) ; P2 tests Try_Hyperlink Ok Text_Then_URL/Plain_Text manquants ; P3 llr_27:257
  lignes > 120. Refus E5a : 1 (E4 LLR : r2 n'a plus de bloquant LLR hormis P3). File d'attente après T3 : fix style
  (Haiku neuf : P1-P3 + commentaire Link_Reserve), puis hlr_14/llr_41.
- T3 afeb54eb fini : 711eaa83 feat(terminal) (Byte_Length O(1), Indent_Count O(N) ; Pre/Post ; -gnata ajouté à
  aclida_terminal.gpr + tests, comme cli/common → à juger en revue = revue aveugle de l'arbitrage O-B5-2).
  Gate codeur : terminal tests 55/55, prove aclida_terminal all proved, prove-unit terminal_seam 0 unproved ; tests
  cli 3136 OK + 1 ERROR Test_Context_Get_Raw_Value_Of_Received_Octets (CE invalid data context.adb:239) après build
  tué par OOM ; ce test passait en U4 (local-gate u4 : 3137/3137) → revérification confiée à T4.
- Lancés : T4 Haiku b21de99a-636a-4b96-b984-f1824e2395a8 (fix style r2 P1-P3 + commentaire + recheck cli test,
  puis hlr_14_terminal + llr_41) ; revue Terra r1 terminal c8594811-314a-4695-b13a-b4f4e7691763.
- Revue r1 terminal (c8594811) : DO NOT SHIP. P1 Pre Concat/Append_Newline non testées (correction : vérification
  par analyse dans llr_41 + commentaire, pas de seam public) ; P2 Indent_Count copie O(N) (parcours sans copie si
  Storage le permet, sinon justification, pas de symbole common) ; P3 commentaire gpr périmé. -gnata jugé cohérent
  avec cli/common (O-B5-2 : consensus). Refus E5b : 1. Corrections mises en file pour T4 (partie 3).
- Parent : « vérification par analyse » de la Pre Concat/Append_Newline = arbitrage O-B5-3 → revue aveugle Terra
  fd2d571f-62ec-49be-8e0c-ca848a54262b (faits seuls). P1 suspendu chez T4 (amendement en file). Si seule voie =
  exemption ou seam public → question humaine Q-B5-4.
- O-B5-3 (consensus Terra fd2d571f) : Pre capacité Concat/Append_Newline vérifiée par `review` avec justification
  (≈2 Gio ; inspection du contrat -gnata) ; Post par test ; ni exemption ni symbole public → pas de question humaine.
  Transmis à T4 (lève la suspension).
- T4 b21de99a fini : 3751062d fix(style) tests Try_Hyperlink + doc Link_Reserve ; ba2aa9a9 rewrap llr_27 ;
  da58c438 fix(cli) façade test style Pre (prouvée 2/2) ; 4c3d1f7b hlr_14_terminal.1 (capacité, tracé) +
  backlog hlr_14_terminal_backlog.1 (composition, draft, sans LLR) + llr_41.1-4 implemented ; 5724702e map ;
  834dbf7f fix(terminal) P1 (verification test+review), P2 (coût justifié, Storage sans accès élément), P3.
  Gates : style 208/208, terminal 55/55, prove style/terminal 0 nouveau, validate-reqs 0, trace-check-code 2
  (seulement llr_32.9/33.6/34.5). Test cli Received_Octets toujours ERROR (3136/3137) après recompilation.
- Lancés : T5 reflow Haiku e2b69047-037f-4276-b447-0f4bd83aee2c (seul écrivain) ; revue Terra style r3 + terminal
  r2 (+ jugement aveugle du HLR composition en backlog = O-B5-4) a02336a1-99f4-403a-b2cc-00344011cc4e ; sonde
  test cli sur main dans worktree jetable utf8-b5-clibase (wks_d0aa7202f9f343dc) Haiku b5d9e46e-02ad-42e2-ae6f-ea505967ac69.
- Revue a02336a1 : (A) style SHIPS (E5a clos, refus 1) ; (B) terminal DO NOT SHIP — refus E5b = 2 → ESCALADE :
  prochain correctif terminal par Sonnet 5.5 neuf. P1 Byte_Length sans LLR (créer item dédié, review O(1), test
  rattaché) ; P2 lignes > 120 dans docs/requirements-migration-map.md (généré ; déjà nombreuses sur main → réfutation
  envisagée, à soumettre au relecteur r3 à l'aveugle). O-B5-4 (HLR composition en backlog) : consensus.
- Sonde main b5d9e46e : main d81296ab → cli tests 3137/3137 ×2, test Received_Octets OK, pas d'OOM ⇒ RÉGRESSION B5.
  Bisection confiée à la même sonde (worktree jetable utf8-b5-clibase) : 834dbf7f, c29fc9f5, da58c438, 711eaa83.
- T5 e2b69047 fini (archivé) : 8a02994a fix(reflow) (Wrap/Fill_Fits/Bytes via Out_Sink compteur, Nonblank_Count,
  tampons exacts) + 3303b5c3 LLR reflow implemented. Gate : reflow 102/102, cli build 0, paragraph_demo 0/0, prove
  reflow 0 non prouvé, validate-reqs 0, trace-check-code 0. Signalé : Q-B5-4 (agent) tabs cumulées > Natural'Last alors
  que résultat tient → CE ; style/reflow sans -gnata (Pre/Post jamais contrôlées dans leurs tests).
  Revue aveugle des deux points : Terra (agent suivant). Q-B5-4 (option a interne) probablement O-B5-5, pas humain.
- Revue aveugle 4cc700d3 : (1) tabs → O-B5-5 option (a) interne (consensus ; divergence Max_Tokens non retenue,
  U5). (2) -gnata absent de style/reflow (lib + tests) : Pre contrôlées au site d'appel des clients -gnata (cli),
  Post seulement si le corps est compilé -gnata → O-B5-6 : ajouter -gnata aux 4 gpr style/reflow (consensus,
  précédent terminal accepté en revue). Ordre : attendre bisection cli (confondant possible -gnata terminal), puis
  Sonnet neuf (escalade E5b) terminal P1 + -gnata style/reflow, puis Haiku reflow tabs (O-B5-5).
- T6 terminal P1 (escalade Sonnet 5.5, refus E5b = 2) : a2c15fc8-8bf1-45da-ab1b-77bfd51fd6fc. Vivants : sonde bisection + T6.
- T6 Sonnet fini (archivé) : ed8ef834 llr_41.5 Byte_Length (test + review), eb12b55f test cite .5, c215640e map.
  P1 confirmé (Byte_Length), réfuté pour Indent_Count (spécifié dans .3). Gate : terminal 55/55, validate-reqs 0,
  trace-check-code 0. Revue terminal r3 (Terra neuve, + jugement aveugle P2 map générée) : cd09f052-e8d2-4090-9068-4c529e04e263.
- Revue terminal r3 cd09f052 : SHIPS (E5b clos, après escalade). P2 map générée : réfutation consensus (445 lignes
  > 120 sur main, fichier généré « ne pas éditer » ; O-B5-7). Restent : bisection régression cli (sonde b5d9e46e),
  -gnata style/reflow (O-B5-6), refonte tabs reflow (O-B5-5), revue reflow, gate de clôture.
- T7 Haiku 201cd8db-5ce0-4c47-9a1f-88b473950f0a : A -gnata style/reflow (O-B5-6), B tabs par compte (O-B5-5). Vivants : sonde + T7.
- Bisection b5d9e46e : à 834dbf7f (code B5 complet terminal+style), worktree propre, -j2, sans OOM : cli tests
  3137/3137 ×2, test Received_Octets OK. ⇒ PAS une régression du code B5 ; échec propre aux objets du worktree du lot
  (builds -j0 tués par OOM, objets mêlés). Vérité : test-cli de la clôture tour (worktree neuf). Worktree jetable
  utf8-b5-clibase archivé, branche scratch supprimée. E5d : clos sous réserve de la clôture.
- Parent : hypothèse objets corrompus non vérifiée, 834dbf7f ne couvre pas reflow ni commits terminal suivants. Après
  commit T7 : runner remote-gate VPS (heziode@paseo-agents) test-cli + e2e sur HEAD exact (worktree neuf) ; si vert →
  trash obj/ et lib/ du worktree du lot. Tableau étape | RC | HEAD au parent.
- T7 201cd8db fini (archivé) : 16b9ad55 build -gnata style/reflow (aucun défaut révélé) ; de31134f fix(reflow) tabs
  et blancs en attente comptés (Long_Long_Integer ; blancs de tête encore matérialisés dans Line_Buf → CE possible,
  signalé par le codeur). Gate : style 208/208, reflow 104/104, cli + tests build 0, prove reflow/style 0 nouveau,
  validate-reqs 0, trace-check-code 0.
- Lancés : runner VPS test-cli+e2e @de31134f Haiku 07168ea3-458b-458f-bb84-d5abeb8d8da6 ; revue reflow r1 Terra
  d732900a-3567-4a46-a5ea-763e3f82a0e3. (Notes non committées tant que le runner n'a pas vérifié HEAD.)
- Revue reflow r1 d732900a : DO NOT SHIP (refus E5c = 1). P1-a blancs de tête matérialisés (HT HT "a", TW énorme :
  Fits lève au lieu de False, adb ~789-793) ; P1-b table de lignes de Fill sur la pile ∝ LF (adb ~985-987). Fix :
  Haiku neuf T8 4b9a6918-703c-4c36-9e8f-0485d03d7138. Vivants : runner VPS 07168ea3 + T8.
- Runner VPS @de31134f (slug remote-gate-de31134f2039, .rc vérifiés moi-même) : test-cli RC 1 (3136/3137 ; échec
  053 « huge delimited value… » = assertion de durée < 5 s, aclida_captured_run_tests.adb:1242), e2e RC 0.
  Test_Context_Get_Raw_Value_Of_Received_Octets OK sur VPS ⇒ l'échec local venait des objets du worktree.
  Relance test-cli seule (même runner) pour trancher l'instabilité de durée.
- Parent : 053 (durée < 5 s, 20 000 champs, erreur d'usage rendue) ne pas classer « charge » : U5a vert sur VPS sans
  B5. Hypothèse régression perf (coût des contrats -gnata : Indent_Count/Fits copient/parcourent, possible O(n²) en
  boucle). Runner 07168ea3 : A/B 053 sur VPS de31134f vs d81296ab, même charge. Limite 5 s : intouchable sans parent.
- A/B VPS (runner 07168ea3, flock, load ~1) : main d81296ab test-cli RC 0 (342 s gate) ; suite complète 9-10 s, 053 OK
  ×3 ; B5 de31134f : 105-109 s, 053 FAIL ×3 ⇒ RÉGRESSION PERF B5 (×10 sur toute la suite). Recherche de cause :
  profil perf sur l'hôte puis bissection (16b9ad55, 8a02994a, 711eaa83, c29fc9f5).
- Bissection VPS : 9f21cd1a 8 s / 16b9ad55 106 s (seul changement : -gnata style/reflow gpr) ⇒ cause = -gnata.
  Hypothèse orchestrateur : Dynamic_Predicate Is_Well_Formed de UTF_8_String (aclida-utf_8.ads:115) vérifié en O(n)
  dans les boucles du corps style. perf indisponible sur VPS. O-B5-6 à réviser : revue aveugle Terra
  81daff6c-7e47-40e1-91ee-e717137ec1fc (mécanisme + voies). Runner archivé. Vivants : T8 + Terra.
- Parent : revue Terra 81daff6c NON aveugle (voies listées) → annulée/archivée. Règle : mesurer le mécanisme avant tout
  arbitrage ; switches d'assertion des libs = politique projet → question humaine sauf correction locale au code
  style/reflow sans changer les switches. Mesure VPS (variantes V1-V5 sur copie jetable) : Haiku
  c7dd700c-4864-47cd-85f3-807fad0e6b0c. Ensuite revue aveugle Terra (mesures + diff + code, sans voies).
- T8 4b9a6918 fini (archivé) : 2aaf4f6b fix(reflow) blancs de tête comptés (P1-a CONFIRMÉ), Fill en flux (P1-b
  partiellement réfuté : débordement seulement à Natural'Last ; défaut réel = Append quadratique par ligne vide).
  Tests reflow : 109, 108 verts ; Test_Wrap_Fits_Rejects_Overlong_Output (indent 150 000) bloque à 100 % CPU (HEAD
  aussi). Cause avancée : Loop_Invariant/ghost de libs/common/src/aclida-utf_8.adb (Lemma_Concatenation O(n²))
  exécutés sous -gnata — style/reflow compilent common/src eux-mêmes (aclida_style.gpr:14/16). Même mécanisme
  probable pour le ×13 de test-cli. Changement de sémantique signalé : ANSI après blancs de tête suit le mot
  ("  ESC[31m  x" → "    ESC[31mx") — à juger en revue. Mesure VPS étendue V6 (switches par fichier) / V7 (Ghost
  Ignore) / V5 bis (compte Lemma_Concatenation).
- Parent : (1) test reflow bloquant = échec à résoudre (pas de report) ; il n'existe pas sur main (ajouté 8a02994a) →
  mesure 8a02994a / 16b9ad55 / 2aaf4f6b+V6/V7 confiée au mesureur. (2) ANSI après blancs de tête : si LLR/golden ou
  visible → question humaine après revue aveugle ; sinon restaurer l'ancien comportement (défaut retenu). (3) Remède
  -gnata touchant common (Ghost/Loop_Invariant Ignore, switches par fichier) = question humaine, sauf remède local
  style/reflow.
- Mesure VPS c7dd700c (archivé) : cli V0 ~105 s FAIL 053 ; V1 -gnata retiré de style lib → 8-13 s, 3137/3137 ; V2
  (reflow) no-op pour cli ; V3B Dynamic_Predicate Ignore dans corps style → ~105 s ; V4B Pre/Post Ignore style → ~105 s ;
  V5bis Lemma_Concatenation 10 appels, ≤ 60 octets (pas la cause) ; Run_Captured 053 ≈ 34 s ; V6 link KO (ghost) ;
  V7 KO (politiques ghost incompatibles). reflow : 8a02994a 78,6 s 102/102 ; 16b9ad55 et 2aaf4f6b > 300 s.
  Lecture : coût hors contrats B5 et hors corps style : assertions des sources common/src compilées par le projet
  style (aclida_style.gpr Source_Dirs) — sur main, common tourne donc SANS assertions malgré -gnata dans
  aclida_common.gpr. Remède = politique d'assertions → question humaine (Q-B5-5) après revue aveugle + mesure de
  l'option « -gnata dans les gpr de tests seulement ».
- Lancés : revue aveugle Terra a3ceab76-bb7a-4078-a720-a8b9aa20c907 (mesures + code, sans options) ; mesure V8 (-gnata tests seulement) Haiku 442a9713-fea5-43bf-8eb1-d9008bdcca06.
- Terra a3ceab76 (aveugle, archivé) : mécanisme = Dynamic_Predicate UTF_8_String (utf_8.ads:104-115) + Type_Invariant
  Stored_String (utf_8_storage.ads:65-68) rescannés à chaque Append → O(n²) ; common embarqué via aclida_style.gpr
  (Source_Dirs), son -gnata propre ne s'applique pas ; sur main common tourne sans assertions. Reco : retirer -gnata
  des gpr de libs style/reflow ; ADR amendant ADR-0003 (politique d'assertions d'exécution) ; jamais -gnata sur une
  lib qui compile common. Attente V8 avant Q-B5-5.
- Parent : index Alire VPS avancé par U5a (stable-1.4.0, gnatprove/ des sœurs à la corbeille) → vérifier dans tout log de gate VPS gnat_native/gnatprove/sparklib = 16.1.0, sinon arrêt + parent. Transmis au mesureur V8.
- Mesure V8 442a9713 (archivé ; versions 16.1.0 vérifiées) : V0 cli 106-126 s FAIL 053, reflow > 300 s ; V8 cli 8-11 s
  vert, reflow 76 s 111/111, style 208/208 ; en V8 ni Pre ni Post de Reflow.Indent contrôlées. Q-B5-5 écrite et envoyée.
- T9 Haiku 953cb287-938f-4836-a923-e66b44bc8d5e : restaurer placement ANSI après blancs de tête (gpr libs sans -gnata en local seulement, restaurés avant commit).
- T9 953cb287 fini (archivé) : 15ec54dc fix(reflow) ordre SGR après blancs de tête restauré (728 cas, 0 divergence
  avec main ; test Ansi-047, échoue avant/passe après). Gate (libs sans -gnata en local) : reflow 110/110, style
  208/208, cli build 0, demo 0/0, prove reflow all proved, prove-diff 0, validate-reqs 0, trace-check-code 0.
  Revue reflow r2 Terra lancée (refus E5c = 1).
- Revue reflow r2 c41d112b : DO NOT SHIP — refus E5c = 2 → ESCALADE Sonnet. P1 ESC seul → N_Tok = 0 → Positive (0)
  CE (adb ~739) dans Wrap_Fits/Fill_Fits ; P2 llr_33:132 > 120. Refus précédents corrigés (confirmé). T10 Sonnet lancé.
- Q-B5-5 = 1 (humain 2026-12-12). O-B5-6 révisée : -gnata retiré de style/reflow (après T10). À faire : ADR amendant
  ADR-0003 ; vérif terminal ; gate VPS durées ; report.md suite à donner.
- Vérif terminal : aclida_terminal.gpr Source_Dirs ("src") seulement, ne compile pas common ; mesure : 9f21cd1a
  (contient 711eaa83 -gnata terminal + 834dbf7f) → suite cli 8 s ⇒ pas d'effet. Retrait -gnata style/reflow confié
  à T10 (commit séparé, gpr = main). ADR : après T10.
- T10 Sonnet fini (archivé) : d4ee1dda fix(reflow) ESC seul (défaut préexistant sur main, corrigé), f384eb8f llr_33
  replié, d54c5175 build retrait -gnata style/reflow (gpr = main, vérifié). Gate final : reflow 111/111, style 208/208,
  cli build 0, demo 0/0, prove reflow 0, prove-diff 0, validate-reqs 0, trace-check-code 0.
- Lancés : revue reflow r3 Terra b4101d76-1845-496b-992a-4964dcb89e37 ; ADR T11 Haiku 9652ec3d-c875-4a41-91ed-723dc6bb39a9.
- T11 fini (archivé) : 4dee500c ADR-0046 (assertion policy common), Amended by sur 0003, index. Revue ADR Terra lancée.
- Revue reflow r3 b4101d76 : SHIPS (E5c clos après escalade Sonnet).
- Runner VPS @eb343263 (test-cli, e2e, durées cli/reflow, versions) : 066693c8-825b-484b-98ba-fdf5b13c490d. origin/main = main = d81296ab (pas de rebase nécessaire à ce jour).
- Revue ADR 37f2a6cc : DO NOT SHIP (refus ADR = 1) P1-a règle -gnata absolue contradictoire avec aclida_common.gpr ; P1-b alternatives ≠ options Q-B5-5. Fix Haiku T12 lancé.
- T12 fini (archivé) : b98e73b0 ADR-0046 corrigée (P1-a/P1-b CONFIRMÉS). Revue ADR r2 Terra lancée.
- Revue ADR r2 070318f2 : DO NOT SHIP (refus ADR = 2) options ≠ Q-B5-5 → ESCALADE Sonnet T13 (texte des options fourni).
- T13 Sonnet fini (archivé) : bb5db465 options = Q-B5-5. Revue ADR r3 Terra lancée.
- Revue ADR r3 9c044159 : SHIPS. P2 non bloquant : ligne d'index README 166 car. — convention existante (25 lignes > 120 déjà), laissé tel quel.
- Runner VPS 066693c8 @eb343263 (.rc vérifiés moi-même, ~/remote-gate/remote-gate-eb34326313c8) : test-cli 0
  (3137/3137, 053 OK), e2e 0 ; versions gnat_native/gnatprove/sparklib 16.1.0 ; durées cli 7,8 s (run 2), reflow
  77 s ×2 = main ⇒ régression -gnata levée. obj/ et lib/ locaux (15 dossiers, non suivis) mis à la corbeille.
  Tous les sous-lots SHIPS (style, terminal, reflow, ADR). Prochaine étape : créneau tour (parent) → closing + VPS ci-local-fast.
- Créneau tour accordé (parent). Runner clôture tour @0e14882d (preuve sans cache, sauvegarde ~/remote-gate/b5-proof-cache-backup/) : 477b034b-0b92-4f9f-9685-b80179f05df4. Brouillon report.md (non committé) : bfa7d0c0-0f91-4acb-99d9-6aab595e3a29.
- Clôture tour @0e14882d (slug remote-gate-0e14882d3195, .rc vérifiés moi-même) : 17/20 verts ; ROUGES :
  build-style-dev 1 (-gnatyl aclida-style.adb 1213/1223/1236), reqs 2 (E-TRACE-UNCOVERED llr_41.1-.5 : tests
  terminal non inventoriés ?), pre-review 2 (FORMAT seul). Preuve fraîche (527 s, 7 crates all proved ; cache
  déplacé : termicap/obj/gnatprove → ~/remote-gate/b5-proof-cache-backup/20261212-113918/ sur la tour), prove-diff 0
  partout, test-cli 3137/3137, coverage OK 89,71 % (baseline 87,34), versions crates 16.1.0 ; ada_tracer gnat 15.1.2
  = pin d'outil, identique au gate U4 (pas d'écart). Fix T14 Haiku 2a74bba2-53a6-4022-be00-293ce37e667c.
- Parent : avant nouveau créneau tour, runner sur commit candidat : build-dev, build-release, build-style-dev, reqs, pre-review BASE=main (FORMAT), pot — tous verts (local flock ou VPS) ; tableau RC/HEAD au parent. Cache termicap sauvegardé sur la tour gardé jusqu'au merge.
- T14 fini (archivé) : 76acb4ff (gnatyl Link_Reserve), fd231d03 (gnatformat 11 fichiers du diff). Local : style-dev 0,
  cli build 0, terminal 55 / style 208, pre-review BASE=main 0, trace-check 2. Cause reqs = OUTILLAGE : Makefile:94
  TEST_CRATES n'inclut pas libs/aclida_terminal/tests (commentaire l.91-93 : « stays out until it has [requirements] ;
  every routine of a listed crate must carry a --@covers tag »). Tags terminal corrects. Revue aveugle Terra lancée
  avant question Q-B5-6 au parent.
- Revue aveugle e624ccbd : consensus → Q-B5-6 (Makefile TEST_CRATES + tags) envoyée au parent.
- Q-B5-6 = 1 (humain). T15 Haiku : Makefile + tags terminal.
- T15 fini (archivé) : 8b6e5366 build (TEST_CRATES + commentaire), 9f5a1bb5 test(terminal) tags (2 LLR nouvelles :
  Append_Newline → llr_41.2, Repeat_Plain_Zero → llr_41.4 ; sink chunked .8 → .10 ; 37 none précis). Local :
  trace-check 0, validate-reqs 0, terminal 55/55, pre-review 0. Point humain : 37 routines composition sans LLR
  (HLR backlog) — à mettre en suite à donner du report.
- Runner VPS @e2d4de2c (.rc vérifiés moi-même) : build-dev/release, build-style-dev/release, reqs (55 files 0 error), pre-review (tous PASS), pot = 0. Versions crates 16.1.0 ; outils ada_tracer 15.1.2 / i18n_extract 15.2.1 (épinglés). Reste : commentaire sink:234 (T18) → à repasser pre-review/reqs sur le commit final.
- T18 Sonnet fini (archivé) : be0512c4 raison none: sink:234 corrigée (Write_Chunk_Size 4096). Lancés : revue tags r4 Terra + runner VPS étapes rapides @be0512c4.
- Revue tags r4 f87de89a : DO NOT SHIP (2e refus niveau Sonnet) : raisons none: « no LLR yet » fausses (llr_41.1/.3/.4 gouvernent Concat/Indent/Repeat_Plain) buffer + high_bounds. ESCALADE Opus 5.5 T19 (dernière tentative ; ensuite humain).
- T19 Opus fini (archivé) : 80da2360 (42 tags revus, Concat_Empty_Empty → llr_41.1 ; tableau /tmp/b5-tags-final.md) ; trace-check 0, pre-review 0, terminal 55/55. Revue tags r5 Terra cb59b55d lancée. Runner be0512c4 (ecff1b84) encore en cours — commit dépassé ; repasser étapes rapides sur commit final.
- Runner VPS @be0512c4 (archivé) : 7/7 RC 0 (reqs 55 files 0 error ; pre-review 6/6). Commit dépassé par 80da2360 (tags seuls) : à repasser après revue r5.
- Revue tags r5 cb59b55d : DO NOT SHIP — échelle épuisée (Opus refusé) → Q-B5-7 au parent/humain.
- Q-B5-7 = 1 (humain). T20 (Sonnet neuf) : 2 corrections r5.
- T20 Sonnet fini (archivé) : 685dad71 (sink:329 → llr_39_nfr.10 ; capture ×6 + high_bounds:67 → none: vrais car llr_39_nfr.4 verification: review → tag direct E-TRACE-METHOD). trace-check 0, pre-review 0. Revue bornée Terra lancée.
- Revue bornée 80da2d7f : SHIPS (tags clos).
- Étapes rapides VPS @0a09b82e (.rc vérifiés moi-même) : 7/7 RC 0. Demande de créneau tour envoyée.
- Créneau tour #2 accordé. Runner clôture #2 @387c1bd2 : 1a0e2bd4-9633-4a45-a6d9-75ac4cb8ed0c (notes non committées tant qu'il tourne : HEAD figé pour la vérification).
- CLOTURE TOUR #2 @387c1bd2 (slug remote-gate-387c1bd2e483) : 20/20 RC 0, verifie moi-meme (20 .rc). prove 764 s,
  7 crates all proved, prove-diff aucun nouveau (common 8/8, style 8/8, cli 112/112, autres 0) ; test-cli 3137/3137
  (053 OK) ; coverage 89,71 % (baseline 87,34) ; reqs 55 files 0 error ; pre-review PASS. Versions lues dans prove.log :
  prouveur 16.1.0, sparklib 16.1.0 ; gnat_native 16.1.0. Cache deplace : 7 obj/<prouveur> des soeurs vers
  ~/remote-gate/b5-proof-cache-backup/20261212-165816/ (tour). Tour libre (parent prevenu). ci-local-fast VPS lance.
- ci-local-fast VPS @387c1bd2 : RC 2 (vérifié) — job act « build every crate (dev + release) » : aclida-reflow.adb warnings -gnatwj (547, 589 agrégats ()) et -gnatwr (822, 846 conversions redondantes) traités en erreur. La clôture tour ne construit pas reflow seul. Fix T21 Haiku lancé.
- Parent : pas de 3e clôture complète (précédent B6 U4). Sur commit corrigé : VPS ci-local-fast + test-cli + e2e + étapes rapides + coverage ; tour : build-dev, build-release, prove sans cache, prove-diff-reflow, prove-diff-cli. report.md : diff --stat + diff exact 387c1bd2..HEAD ; backlog outillage : closing ne compile pas reflow seul en -gnatwe.
- T21 fini (archivé) : 972dfcab, diff 387c1bd2..972dfcab = aclida-reflow.adb 4+/7- (2 agrégats () → [], 2 conversions redondantes retirées + reformat) — syntaxe seule, vérifié. build_all_crates dev/release 7 crates 0, reflow 111/111. Runners gate partiel lancés : VPS (11 étapes dont ci-local-fast) + tour (build-dev/release, prove sans cache, prove-diff reflow/cli).
- Tour partiel @972dfcab (slug remote-gate-972dfcab0e95, .rc vérifiés) : build-dev 0, build-release 0, prove 0 (565 s, sans cache ; backup 20261212-175012), prove-diff-reflow 0 (0/0), prove-diff-cli 0 (112/112). Versions 16.1.0. « all proved » = verdict relatif aux baselines (même lecture qu'aux clôtures #1/#2). Tour libre.
- VPS partiel @972dfcab (slug remote-gate-972dfcab0e95, 11 .rc vérifiés moi-même) : build-dev/release,
  build-style-dev/release, test-cli (3137/3137, 053 « huge delimited value » OK — vérifié dans le log, le runner
  s'était trompé), e2e, coverage (89,71 % / 87,34), reqs (55 files 0 error), pre-review PASS, pot, ci-local-fast
  (workflow-push PASS) = 0. Gate partiel complet ⇒ finalisation report.md.
- a8bad0f8 report.md finalisé (412 l. ; 2 lignes du diff verbatim à 121 car., gardées verbatim). plan.md E3 corrigé.
  LOT PRÊT À MERGER ; rapport au parent. Prochaine session éventuelle : rien en vol, aucun agent vivant.
