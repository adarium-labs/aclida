# gate-detach — rapport : EN COURS

## Décisions prises sans l'humain
| Id | Décision | Avis Codex | Note |
|---|---|---|---|
| O-Detach-1 | interface : `DETACH=1` → `--detach`, id uuid par tentative, `*-gate-wait RUN= WAIT_SECONDS≤90`, états ok/failed/running/dead/unknown (0/1/10/11/12), verrou fcntl du pilote, local inclus | Astra 2f0fd0e4, consensus (ralliement sur id, verrou, lanceur dédié) | rétention → backlog |
