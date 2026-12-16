# gate-detach — notes d'orchestration

## Règles permanentes (recopiées du packet parent, 2026-12-16)
1. Délégation (humain 2026-12-14) : revue Codex à l'aveugle avant toute décision (Astra `codex/gpt-6.2-astra`
   thinking high pour la conception ; Terra, profil Reviewer `codex/gpt-5.6-terra`, pour la classification),
   problème donné sans options ni recommandation. Avis identique au mien → je décide, en O-Detach-n, listé dans
   report.md § « Décisions prises sans l'humain ». Question OBLIGATOIRE via le parent seulement pour : merge ou
   push ;
   baseline ou exemption ; API publique non décidée ; CONOPS / nouvelle ADR ; fait démenti après une décision
   humaine ; toute DIVERGENCE. Échelle épuisée : une revue Codex bornée qui confirme la correction suffit.
2. Questions en français, autoportantes (projet, lot et objet, comportement actuel avec exemple, acquis, options avec
   coût/réversibilité, recommandation, conséquence sans réponse ; aucun sigle seul).
3. Rôles : codeur Haiku 5.5 neuf par tâche (profil Codeur) ; relecteur Terra neuf par round, à l'aveugle ; seuls
   P0/P1 bloquent ; escalade 2 refus → Sonnet 5.5 neuf → 2 refus → Opus 5.5 → parent. Au plus 2 sous-agents
   vivants ;
   un seul écrivain par worktree ; archive tout agent fini.
4. Builds locaux éventuels sous `flock /tmp/aclida-heavy.lock` et `-j2`. Avant chaque commit : `awk 'length > 120'`
   vide sur les fichiers modifiés ; shellcheck sur les scripts touchés.
5. Gates distants : `gmake remote-gate REMOTE_ARGS="<hôte> <BRANCHE> <étapes|preset>"`, toujours sur la BRANCHE
   poussée, jamais un hash ; vérifier moi-même chaque .rc et le head= des .meta. Runners selon
   engine/workflow/runner.md ; jamais `pgrep -f` sur un motif contenu dans sa propre commande ; pas de `timeout`
   autour du client ; pas de tâche de fond lancée par l'agent.
6. Attente : codeurs/runners attendent au premier plan en boucles bornées (< 100 s par appel), ne rendent jamais la
   main pendant un gate. Moi : pas de polling ; agent muet → vérifier .rc, git log, ps, puis relancer par
   send_agent_prompt.
7. Hôtes partagés (VPS paseo-agents, tour pc-amd-wsl) : rien ne se supprime sans accord humain ; pas de
   `alr toolchain --select` ; pas de modif persistante hors worktree/état de lot.
8. Commits Conventional Commits, `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par
   fichier. Ni merge ni push vers main/origin. Pousser la branche vers les bares VPS/tour pour les gates est permis.
9. Pas de handoff à 120k tokens ; garder notes.md à jour (décisions, agents en vol, verdicts, compteurs de refus,
   prochaine action).

## Acquis (non rouverts)
- Gates seulement via `gmake remote-gate` / `gmake local-gate` ; aucune exception d'allowlist (setsid/nohup bloqués
  pour les agents) ; jamais de tâche de fond lancée par l'AGENT qui survit à son tour.
- A-Detach-1 (humain 2026-12-16) : client auto-détaché côté script ; mode premier plan inchangé ; interface exacte
  validée par avis aveugle Astra high avant code.
- U5b (feat/utf8-u5b-arguments-command) utilise les scripts en parallèle : défaut rétrocompatible, mêmes noms
  d'étapes et de .rc.
- Validation : tests scripts faux hôte + démo VPS réelle (étape > 110 s attendue sans reprise) + ligne VPS rapide
  (pre-review, dco, ci-local-fast). Closing tour seulement si jugé nécessaire → créneau demandé au parent.

## Observation utile (tooling-gates report.md:125)
`ctx_shell` auto-détache un appel > 110 s en job ; le runner C2 a vu que `kill -0` du PID client local ne voit pas
ce job → suivi par `.owner`/pid hôte. À vérifier en spike : un processus en nouvelle session lancé par le script
survit-il à la coupure de ctx_shell et à la fin du tour de l'agent (cgroup paseo.service) ?

## Mon avis propre T0 (écrit AVANT lecture d'Astra)
1. `DETACH=1` → option script `--detach` ; au premier plan : usage seulement (exit 2), puis pilote = client normal
   inchangé lancé en nouvelle session, journal local ; imprime id + commande d'attente ; exit 0. Push/préparation
   dans le pilote.
2. État local `~/.cache/aclida-remote-gate/<slug>/` (pid, args, log, rc final) ; id = slug (+ run token).
3. `remote-gate-wait`, borne défaut 90 s ; codes : 0 fini OK, 1 fini échec, autre code distinct « en cours » et
   « pilote mort », 2 id inconnu ; rejeu du tableau après la fin.
4. Mort : pid + ligne de commande + absence de rc final.
5. local-gate : oui (closing local aussi long), même mécanisme.
6. run_detached.py nouveau mode sans attente.

## Agents en vol
- T2 codeur Haiku 21f75d0f-47df-4bcc-82c2-87cf7bccb117 : livré ff299d23..d5ed59fd, gates 1-7 RC 0 (pre-review dans
  le worktree) ; gardé vivant pour correctifs.
- T2 r1 Terra 5adb8578 (archivé) : DO NOT SHIP — F1 P1 TOCTOU $STATE/.lock au lancement, F2 P1 quoting
  de la commande de reprise. Classif F1 Terra c7a9dcf0 : P1 (étape exécutée deux fois si le 1er run finit avant
  que le 2e pilote verrouille) ; mon avis initial P2 (je n'avais vu que l'échec propre) → ralliement sur preuve.
- T2 r2 : correctifs d2ea1925 (F2), 2f679909 + 3c04926e (F1, flock au lancement + --lock-fd) ; relecteur Terra
  c3bd966c-7236-47ee-bb28-f73d844e5d59.
- F2b (codeur) : make développe `$(shell …)` dans REMOTE_ARGS/LOCAL_ARGS — propriété de make, préexistante,
  argv déjà validés (hôte, ref, étapes) → P3 accepté, à documenter (limite).
- Archivés : Astra 2f0fd0e4, codeur T1 9707c9f2, Terra ca9a33f0 / 3003925b, runner démo 49259c2f.

## Démo précoce VPS (runner 49259c2f, archivé)
Run 782fe91c14c34688a1885a5c3d9a755e, `build-dev` détaché @f7922ad7 : pilote 09:22:05 → 09:24:53 UTC (168 s,
vérifié sur les mtimes de l'état local), 2 appels remote-gate-wait (running, puis ok gate_rc=0), 0 --resume ;
build-dev RC 0 en 147 s ; head= du .meta = sha du request.json = f7922ad7. Écart « 102 s » du runner : heures prises
au début des appels.

## Verdicts
- T1 : r1 DO NOT SHIP (F1 P1 env EXPECT_SHA, F2 P2 tests) ; r2 SHIPS (Terra 3003925b) @24a160a0.

## Décisions
- O-Detach-1 (interface, consensus Astra 2f0fd0e4 + moi ; ralliement argumenté sur 3 détails) :
  - `gmake remote-gate DETACH=1 REMOTE_ARGS=…` → `--detach` ; `gmake local-gate DETACH=1 LOCAL_ARGS=…` idem.
    Lancement : validation d'usage locale (exit 2, sans ssh), SHA figé, puis pilote détaché ; imprime
    `state=accepted run=<id>` + commande d'attente ; exit 0 ; échec d'amorçage exit 1. `--dry-run` reste synchrone.
  - Id = uuid4 hex par tentative (ralliement : mon id par slug confondait les tentatives) ; état
    `${ACLIDA_GATE_RUNS:-~/.cache/aclida-gate/runs}/<id>/` (700, création exclusive) : request.json, pid,
    driver.log (stderr), report (stdout), final.rc (renommage atomique). `--resume` = nouvelle tentative, nouvel id.
  - `gmake remote-gate-wait RUN=<id> [WAIT_SECONDS=90]` (0..90, échéance monotone ; `local-gate-wait` = même
    lecteur) ; ligne stable `state=<ok|failed|running|dead|unknown> run=<id> [gate_rc=<n>]` ; codes lecteur
    0/1/10/11/12, usage 2 ; recette make : running → 0 (make ramène toute erreur à 2) ; l'agent décide sur
    `state=`.
    Rejeu identique du rapport à chaque attente terminale. Aucun ssh pendant l'attente.
  - Vivacité : verrou fcntl tenu par le pilote (ralliement : plus sûr que pid + ligne de commande contre la
    réutilisation de pid et le redémarrage) ; verrou libre sans final.rc (relu sous verrou) → `dead` + message
    « une étape distante peut encore tourner » + commande `DETACH=1` `--resume` d'origine.
  - Lanceur Python dédié (ralliement : run_detached.py garde son rôle d'attente/relai de signaux).
  - Rétention/purge des états terminaux (Astra : 30 j) → backlog (planification, YAGNI ; disque local).

- Parent 2026-12-16 : O-Detach-1 accepté. Fait : agents et builds dans le cgroup de paseo.service ; un
  redémarrage du démon (OOM) tue tout le cgroup, pilote détaché compris → couvert par `dead` + `--resume` ;
  la doc (T3) doit le dire (étapes distantes survivent sur l'hôte). Interdit sans question : sortir du cgroup
  (systemd-run --user, etc.).

## Découpage
- T1 : tools/gate_detach.py (lanceur + pilote + lecteur) + remote_gate.sh `--detach` + Makefile + tests.
- T2 : local_gate.sh `--detach` + `local-gate-wait` + tests.
- T3 : doc (runner.md § WAIT, AGENTS.md, aide).

## Compteurs de refus
- T1 : 1 (Haiku) — clos SHIPS
- T2 : 1 (Haiku)

## Prochaine action
Backlog : même course théorique en distant (2 lancements détachés, 1er fini pendant le démarrage du 2e) ;
verif fd par /proc Linux seulement.
Revue T2 → T3 (doc, dont cgroup) → T5 ligne VPS rapide détachée sur le commit final (démo longue ci-local-fast).
Leçon : committer notes.md aussitôt après chaque édition (pre-review TREE des codeurs).
