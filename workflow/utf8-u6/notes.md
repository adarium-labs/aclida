# utf8-u6 — notes de passation

Orchestrateur : Opus 5.5 (session Claude Code, worktree `/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u6`).
Parent : agent `2ccd117a-0b0c-4bbe-9d4a-63a877b453f6` (serveur `srv_tKppX7rQUaTw`). Messages au parent :
`send_agent_prompt` avec `notifyOnFinish: false`, toujours.

## Périmètre (brief parent 2026-12-30, ne se rouvre pas)
- Possédé : `libs/cli/examples/**`, `libs/docgen/**` (src, tests, manifestes docgen), `README.md` (quickstart),
  `tools/check_readme_example.sh`, goldens e2e, extraits de code de `docs/` (guide).
- INTERDIT : `libs/*/src` hors docgen ; tests des autres bibliothèques (U5f en parallèle). Un exemple qui exige un
  changement de `libs/cli/src` → STOP, question au parent.
- anystrings reste dans les `alire.toml` des exemples (U7) ; exemple sans usage → le proposer au parent.

## Règles permanentes (U5e notes § Règles 1-46, reconduites ; points propres à U6)
- Règles 1-46 de `workflow/utf8-u5e/notes.md` l. 27-148 s'appliquent (avis Codex aveugle avant décision, position
  écrite avant ; P0/P1 seuls = refus ; Haiku neuf par tâche + Serena ; escalade 2 refus → Sonnet → 2 → Opus → parent ;
  ≤ 2 sous-agents vivants ; je ne code jamais ; flock + -j2 ; push interdit aux codeurs ; preuve au VPS seulement ;
  nouveau public → question avant commit ; hôtes : aucune suppression sans accord humain ; disque VPS > 85 % → parent).
- U6 : exécuter les binaires d'exemples (pas seulement compiler) ; sortie visible changée → golden mis à jour +
  justification au rapport.
- Avis : Astra `codex/gpt-6.2-astra` thinking high. Relecteur : `codex/gpt-6.1-terra` (parent 2026-12-30 : le profil
  Reviewer `codex/gpt-5.6-terra` est INDISPONIBLE sur ce compte) ; revue commit par commit si le diff est gros ; repli
  `codex/gpt-6.2-astra` high si la revue revient incomplète.
- Si U5f merge avant la clôture : rebase avant le gate final.
- Remplacement vers ~800k de contexte : HANDOFF ici.

## Journal
- 2026-12-30 : lectures faites ; fichiers d'état créés ; comptage rapide (grep) : ~130 lignes concernées, 12 crates
  d'exemples + docgen (showcase_app 27, docgen 17, telemetry_hook 16, help_demo 10, value-provider-dotenv 9,
  command-shortcuts 8, hook_points 6, positional_args 5, custom_shell 5, relationships 4, env_vars 2, env_mapping 2) ;
  guide : `use-aclida-in-a-crate.md` (4), `design-philosophy.md` (1). Inventaire I0 délégué.

## Agents en vol
- S1 codeur : Haiku `51c1f375-1554-48db-86bc-b60bd0502ed8` (showcase_app, telemetry_hook, help_demo, hook_points), lancé 2026-12-30. Refus S1 : 0.

## Décisions
- P-1 (parent, planification, 2026-12-30) : `docs/tech-specs` et `docs/requirements` (StrictDoc historique) hors U6 →
  U7 (docs projet). Découpage S1-S4 + C validé. Comptage réel (~130 lignes à c95effdc) remplace l'estimation du plan
  de migration (848 enveloppes / 119 refs) : à noter au rapport.
- P-2 (parent, 2026-12-30) : mentions anystrings du guide (pin, tableau des siblings) → U7 ; S4 peut être vide (le
  dire au rapport). `Aclida_Docgen.Command.Generate_Help` → `UTF_8_String` : traduction directe ADR-0045, OK, listée
  au rapport comme changement de spec publique de docgen. Commentaires `String_Types` de
  `libs/cli/src/aclida-cli-context.adb:28` et `libs/common/src/aclida-utf_8.ads:18` → backlog U7.

## Inventaire I0 (Haiku 0710e0f4, archivé) — faits clés
- 11 crates à migrer (showcase_app 27, help_demo 16, telemetry_hook 16, value-provider-dotenv 9, command-shortcuts 8
  [Callback_Outcome, accesseurs Shortcut_Binding : API U5e], relationships_demo 6, hook_points 6, custom_shell 5,
  positional_args_demo 5, env_vars 2, env_mapping 2) ; 18 à 0. Aucun manifeste d'exemple ne cite anystrings.
- docgen : `Generate_Help return String_Types.String_Type` (command.ads:42,110 ; command.adb:14,322,331 ;
  options.adb:43,588,590) ; commentaire faux alire.toml:15-16 ; `pragma Suppress (Discriminant_Check)` adc:21.
- README/readme_quickstart/check_readme_example.sh : 0 site. Guide : mentions seulement (design-philosophy.md:71,
  use-aclida-in-a-crate.md:10,21,28,54) → proposé U7 (anystrings encore dépendance). Goldens : tests/*.md par crate.
- Commentaires hors périmètre : libs/cli/src/aclida-cli-context.adb:28, libs/common/src/aclida-utf_8.ads:18 → U7.

## S1 (Haiku 51c1f375, archivé) — commits 21090d22 showcase_app, d4518ce1 telemetry_hook, 7d9d0555 help_demo,
4b3a1c38 hook_points. Vérifié : 4 commits signés, sans trailer IA, tree propre (hors workflow/utf8-u6), 9 fichiers
+121/−142. RC annoncés : builds 0×4 (avant et après), e2e `tools/run_e2e.sh --no-build <4 crates>` 0, grep gate vide
(exclure obj/ : `obj/b__*.ads` générés). Sorties identiques sauf help_demo (libellé « String_Type » → « UTF-8 », scénario
7, golden 4 lignes). Écarts : showcase_app catalogue → fonction `Catalog_Text` (record à composants non contraints
illégal) ; telemetry_hook constante `declare`. Serena non utilisé (outils différés non chargés : préciser
« ToolSearch select:mcp__serena__… » dans les packets suivants). Reste : commentaires String_Type dans
`help_demo/alire.toml:4,12` → S2.

## Position Q-U6-1 (libellé help_demo, écrite AVANT l'avis Astra)
Accepter « UTF-8 » : le scénario 7 montre le résultat de `Generate_Help`, qui rend désormais `UTF_8_String` ; garder
« String_Type » serait faux après U5e et contredirait la gate 0 référence. Changement de sortie d'un exemple (pas de
la bibliothèque), golden mis à jour, justification au rapport.

## Prochaine action
Avis Astra Q-U6-1 + revue Terra 6.1 S1 (en parallèle) → S2.
