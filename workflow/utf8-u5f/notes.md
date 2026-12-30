# utf8-u5f — notes de passation

Lot U5f (ADR-0045 ; `workflow/utf8-string-type/migration-plan.md` ligne U5f ; décision humaine A-U5e-1 = A,
`workflow/utf8-u5e/questions.md`) : retirer tout import/usage d'anystrings des suites de test, pour qu'U7 retire
anystrings des manifestes.

Worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5f`, branche `feat/utf8-u5f-tests`, base main = origin/main =
`c95effdc`. Orchestrateur : Opus 5.5 (cette session). Parent : agent `2ccd117a-0b0c-4bbe-9d4a-63a877b453f6`
(serverId `srv_tKppX7rQUaTw`). `.proof-cache` copié. Lot U6 (exemples + docgen) en parallèle, autre worktree.

## Périmètre (humain, ne se rouvre pas)
- Possédé : arbres de tests de toutes les bibliothèques (`libs/*/tests/**`) SAUF `libs/docgen/tests` (U6).
- INTERDIT : `libs/*/src`, `libs/cli/examples`, `libs/docgen`, `docs/` guide (U6). Test exigeant un changement de
  `libs/*/src` (seam, API) → STOP, question au parent.
- Manifestes `alire.toml` des crates de test : anystrings NON retiré (U7) sauf accord parent.
- Texte fixe en `String`/`UTF_8_String` ; fixtures variables : `Aclida.Containers` / `Stored_String` via seams
  existantes ; JAMAIS `Ada.Strings.Unbounded` (même en test) ; assertions sur octets bruts conservées ; écrivain
  Text_IO et adaptateur d'environnement remplacés à comportement égal ; enveloppes restantes →
  `Aclida_UTF8_Test_Text.To_String_Type` (supprimées par KI-051 K6).
- GATE DU LOT : 0 référence anystrings dans les tests (grep scripté) + `gmake test` vert + aucune régression
  couverture/preuve. Clôture : preset `closing` + `ci-local-fast` au VPS. U6 mergé avant moi → rebase avant clôture.

## Règles permanentes
Règles 1-50 de `workflow/utf8-u5e/notes.md` § Règles permanentes, U5e → U5f, s'appliquent. Rappels du brief U5f :
- avis Codex aveugle (Astra `codex/gpt-6.2-astra` high ; relecteur Terra profil Reviewer, repli Astra si revue
  incomplète) AVANT toute décision non purement de planification, ma position écrite ici avant ;
- seuls P0/P1 = refus ; codeur Haiku 5.5 neuf par tâche (Serena), Sonnet si difficile ; escalade 2 refus → Sonnet →
  2 refus → Opus → parent ; ≤ 2 sous-agents vivants ; je ne code jamais ; git push INTERDIT aux codeurs ;
  un seul écrivain dans le worktree ;
- builds locaux `flock /tmp/aclida-heavy.lock` -j2 (U6 partage la machine) ; `gmake test` via ctx_shell
  timeout_ms 3600000 au premier plan, RC daté ; preuve seulement au VPS (remote-gate DETACH=1 sur la BRANCHE) ;
- tout type/sous-programme public nouveau → question avant commit ; hôtes partagés : aucune suppression sans
  accord humain ; disque VPS > 85 % → prévenir ;
- messages au parent : send_agent_prompt notifyOnFinish=false ; agent muet → .rc, git log, ps, relance ;
- HANDOFF dans ce fichier vers ~800k de contexte.

- (parent 2026-12-30) Relecteur = `codex/gpt-6.1-terra`, mode `auto-review`, thinking `medium` (le profil Reviewer
  `codex/gpt-5.6-terra` est indisponible avec le compte ChatGPT) ; revue commit par commit si le diff est gros ;
  repli `codex/gpt-6.2-astra` high si la revue revient incomplète.

## Journal
- 2026-12-30 : session ouverte, lectures faites, fichiers d'état créés, inventaire délégué (lecture seule).

## Agents en vol
- 8ac037fb (Haiku, lecture seule) : inventaire anystrings des tests.

## Prochaine action
Inventaire → plan par familles de suites → envoi au parent → premier sous-lot.
