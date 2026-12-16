# gate-detach — rapport : PRÊT À MERGER

Branche `chore/gate-detach`, base `main` = `origin/main` = d6ae9d44 (fast-forward possible). Code et doc gelés et
testés à **8a3acd5e** ; les commits postérieurs ne touchent que `workflow/gate-detach/`. Rien poussé vers origin,
rien fusionné (branche poussée seulement vers le bare du VPS par le gate). 14 fichiers, +1872/−176 ; tous les
commits `-s`, sans trailer IA, Conventional Commits (pre-review COMMITS PASS).

Décision humaine mise en œuvre : A-Detach-1 (client auto-détaché). Le mode premier plan reste inchangé.

## Interface livrée
- `gmake remote-gate DETACH=1 REMOTE_ARGS="<user@host> <branche> <étapes|closing>"` et
  `gmake local-gate DETACH=1 LOCAL_ARGS="<étapes|closing>"` : validation au premier plan (exit 2 sans état), commit
  figé, pilote détaché (`tools/gate_detach.py`, nouvelle session, verrou fcntl), sortie `state=accepted run=<id>`.
- `gmake remote-gate-wait|local-gate-wait RUN=<id> [WAIT_SECONDS=0..90]` : aucun ssh, réentrant, ligne
  `state=<ok|failed|running|dead|unknown> run=<id> [gate_rc=n]` ; tableau rejoué à l'identique en fin de run ;
  `dead` → message + commande de reprise (distant) ou règle de relance des étapes sans `.rc` (local).
- État par run : `~/.cache/aclida-gate/runs/<id>/` (request.json, pid, lock, report, driver.log, final.rc).
- Doc : `engine/workflow/runner.md` (packet runner : lancement détaché, attente répétée, relais HANDOFF au
  plafond),
  `AGENTS.md` § Remote hosts, `engine/workflow/README.md` (l'orchestrateur attend la notification), aide Makefile.

## Commits de code et de doc
| Sous-lot | Commits |
|---|---|
| T1 lanceur/pilote/lecteur + remote `--detach` | 20b79007, 8a085f9b, 55e2cdb3, 5566b8b6, 6c51a82a, 9b7958a1, 24a160a0 |
| T2 local `--detach` + verrou atomique | ff299d23, badb79b3, d5ed59fd, d2ea1925, 2f679909, 3c04926e |
| T3 doc | 0c9825ad, 3301586e, 5eee8b48, 41b55bf3, 7f18a2ab, 44607197 |

## Correctifs → test → revue
| Défaut | Correctif | Test (RC 0) | Revue |
|---|---|---|---|
| `DETACH :=` préexistant du Makefile cassait `gmake remote-gate` | 6c51a82a (`DETACH_CMD`) | test M | T1 r2 SHIPS |
| T1 F1 P1 : SHA figé lu de l'env aussi en mode défaut | 24a160a0 (`--expect-sha`) | remote bloc D | T1 r2 SHIPS |
| T1 F2 P2 : pannes non testées (verrou, 127, ack, signaux) | 24a160a0 | detach cas 12-16 | T1 r2 SHIPS |
| T2 F1 P1 : TOCTOU du verrou local (étape exécutée 2×) | 2f679909, 3c04926e | lancements parallèles | T2 r2 SHIPS |
| T2 F2 P1 : commande de reprise injectable `$(…)` | d2ea1925 (`shlex.quote`) | argv hostile | T2 r2 SHIPS |
| T3 r1 : dernière ligne, LOCAL_GATE_STATE, `$(…)`, lectures | 5eee8b48, 41b55bf3 | sortie réelle | T3 r2 |
| T3 r2 : plafond contradictoire, « Rerun the gate » | 7f18a2ab (Sonnet) | check-workflow | T3 r3 SHIPS |
| T3 r3 P2 : README orchestrateur « poll » | 44607197 | check-workflow | Terra borné SHIPS |

Tests de scripts (codeurs, re-joués par chaque relecteur) : `test-gate-detach` 98/98, `test-local-gate` 219/219,
`test-remote-gate` 261/261, `test_run_detached.sh`, shellcheck, py_compile : RC 0.

## Démonstrations réelles (aucune reprise)
| Run | Où | Étapes | RC | Pilote | Attentes | Reprises | HEAD |
|---|---|---|---|---|---|---|---|
| 782fe91c | VPS | build-dev (147 s) | 0 | 168 s | 2 | 0 | f7922ad7 |
| a4d6e90d | VPS | pre-review, dco, ci-local-fast (2260 s) | 0 ×3 | 38 min 41 s | 26 | 0 | 8a3acd5e |
| c07a617a | local | dco, pre-review | 0 ×2 | 1 s | 1 | 0 | 8a3acd5e |

Vérifié par moi : `.rc` = 0 et `head=` = 8a3acd5e sur l'hôte (3 étapes) et en local (2 étapes) ; `final.rc` = 0 des
deux runs ; mtimes request.json → final.rc 11:15:23 → 11:54:04 (heure locale). Le pilote a survécu à la fin de
l'appel shell qui l'a lancé et à 26 appels d'attente successifs (≤ 92 s chacun). Ligne VPS rapide verte → pas de
closing tour demandé (seuls scripts et doc changent).

## Décisions prises sans l'humain
| Id | Décision | Avis Codex | Note |
|---|---|---|---|
| O-Detach-1 | interface détachée (notes.md § Décisions) | Astra 2f0fd0e4, consensus | rétention : backlog |
| O-Detach-2 | plafond d'attente du runner = relais HANDOFF (même id) | Terra ce59314b, consensus | doc seule |

Arbitrages : T2 F1 classé P2 par moi, P1 par la classification Terra c7a9dcf0 (preuve d'exécution double) →
ralliement. F2b (`make` évalue `$(…)` dans REMOTE_ARGS/LOCAL_ARGS, propriété de make) → P3, documenté.
Parent : O-Detach-1 accepté ; fait cgroup paseo.service intégré à la doc (`dead` + reprise).

## Ruptures pour U5b (à prendre au rebase)
- Mode par défaut inchangé : mêmes étapes, mêmes `.rc/.meta/.log/.pid/.runner`, mêmes codes 0/1/2/3.
- Makefile : la variable interne `DETACH` (lanceur run_detached des tests style) devient `DETACH_CMD` ; `DETACH`
  est désormais l'interrupteur `DETACH=1` des cibles gate (autre valeur non vide → erreur).
- `engine/workflow/runner.md` réécrit : les runners lancent en `DETACH=1` et attendent par `*-gate-wait` ; l'ancienne
  boucle pid/ssh + `--resume` n'existe plus que pour `dead`.
- Options internes nouvelles (posées par le pilote, refusées sinon) : `--expect-sha` (remote et local), `--lock-fd`
  (local). En local détaché, HEAD bougé avant le pilote → gate_rc 3 (nouveau code, seulement via `--expect-sha`).

## Écarts des runners (consignés)
- Démo 1 (49259c2f) : heures relevées au début des appels (durée apparente 102 s, réelle 168 s) ; HEAD de la
  branche bougé par mes commits pendant le lancement → corrigé par message, sans effet (SHA figé).
- Ligne VPS (59c3f177) : a pris « lire » (texte du message `dead` local, en français, gate_detach.py:433) pour une
  coquille ; question ouverte sur le décompte de l'appel terminal dans le plafond (sans effet : 26 ≪ 150).

## Backlog
- Purge/rétention des états `~/.cache/aclida-gate/runs/` (aucune purge automatique ; manuelle avec `trash`).
- Course théorique en distant : deux lancements détachés simultanés sur un slug, le premier fini pendant le
  démarrage du second → le second relance les étapes (équivalent à deux runs successifs ; non corrigé).
- `--lock-fd` : vérification du fichier par `/proc` sous Linux seulement ; macOS non testé.
- Plafonds d'appels d'attente (60 étape / 150 closing) estimés ; closing VPS > 150 × 90 s possible → relais
  HANDOFF ; à recalibrer sur une vraie clôture VPS. Préciser si l'appel terminal compte.
- Message `dead` local en français dans une doc anglaise (cohérent avec le message distant ; à uniformiser).
- CLAUDE.md du checkout principal (non versionné) : mentionner `DETACH=1` / `*-gate-wait` (action humaine).

## Actions humaines
- Merge / push : décision humaine.
