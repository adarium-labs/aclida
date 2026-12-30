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
- (parent 2026-12-30, OOM constaté par U5f) Tout build/test LOCAL via gmake : `ACLIDA_CI_BUILD_SWITCHES="-s -m -m2 -j2"`
  + flock (le Makefile passe -j0 à gprbuild) ; builds d'exemples `alr build -- -j2` sous flock. À mettre dans chaque packet.
- Si U5f merge avant la clôture : rebase avant le gate final.
- Remplacement vers ~800k de contexte : HANDOFF ici.

## Journal
- 2026-12-30 : lectures faites ; fichiers d'état créés ; comptage rapide (grep) : ~130 lignes concernées, 12 crates
  d'exemples + docgen (showcase_app 27, docgen 17, telemetry_hook 16, help_demo 10, value-provider-dotenv 9,
  command-shortcuts 8, hook_points 6, positional_args 5, custom_shell 5, relationships 4, env_vars 2, env_mapping 2) ;
  guide : `use-aclida-in-a-crate.md` (4), `design-philosophy.md` (1). Inventaire I0 délégué.

## Agents en vol
- Revue groupée S2-fix + S3-fix : Terra 6.1, lancée 2026-12-30 (9fb8105c..1a3cbf73).
- Runner VPS preuve : Haiku `9aa90057-3af7-4ad5-9eb7-66368899c8f3` (prove + prove-diff-docgen + prove-diff-cli, branche).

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

## Avis Astra 3c5e9186 (Q-U6-1, aveugle, lu APRÈS ma position) — archivé
Identique : garder « UTF-8 » (Generate_Help rend `Aclida.UTF_8.UTF_8_String`, root_command.ads:2280-2282 ; N = points
de code, golden garde N variable). Ajoute : corriger les commentaires `help_demo/alire.toml:4,12` (dont un décrit le
scénario 7) ; `docs/tech-specs/help-extension-contract-v2.md:551` → U7 (P-1).
→ **O-U6-1** (consensus) : libellé help_demo « UTF-8 », golden 4 lignes (7d9d0555) ; commentaires alire.toml en S2.

## Revue S1 r1 (Terra 6.1 c7b2b1aa, archivé) : SHIPS. Catalogue i18n identique (ASCII), Hook_Context inchangé.
P2 U6-01 : `telemetry_hooks.adb:94` payload deploy écrit les octets UTF-8 de la valeur d'environnement (avant :
`To_Latin_1`) → sortie différente pour une valeur non ASCII, sans golden.
→ **O-U6-2** (consensus orchestrateur + fix proposé par le relecteur Codex) : correction UTF-8 voulue (ADR-0045),
documentée au rapport + scénario bbt non ASCII ; corrigée en S2 sans bloquer (règle 21). S1 = oracle-passed.

## S2 (Haiku 7b9d53f8, archivé) — 5b382b3e dotenv, 1a248062 command-shortcuts, a165329a positional_args,
5dec62c7 custom_shell, 8437432c relationships, 1d6e86ce env_vars, 3ce8cd9c env_mapping, 81c52e35 help_demo manifeste
(commentaires), 349964a6 telemetry bbt `préprod` (C3 A9), d94b4944 README des exemples. Vérifié : 10 commits signés,
sans trailer IA, grep gate sur tout `libs/cli/examples` vide (vérifié moi-même). RC annoncés : builds 0 (7/7 avant et
après), diff captures vide (9 crates), e2e --no-build 9 crates 0. Choix à revoir : dotenv `access constant
UTF_8_String` alloué ; `To_Upper` sur octets ; récursion pour accumulateurs (Joined, Format_Output) ; `[1 => …]`.
Ancienne sortie `préprod` à c95effdc non mesurée (source : `To_Latin_1`) : non nécessaire.

## Revue S2 r1 (Terra 6.1 8c29b02d, archivé) : SHIPS, 4 P2 (non bloquants, règle 21) → correctif S2-fix après S3 :
- U6-01 `dotenv_provider.adb:17` `To_Upper` sur octets corrompt le non-ASCII (C3 A9 → E3 A9).
- U6-02 `dotenv_provider.adb:46` copie allouée dans `Make` jamais libérée.
- U6-03 `dotenv_provider.ads:74` provider par défaut : `Content` null déréférencé dans `Lookup` (« Never raises »).
- U6-04 `custom_shell_handler.adb:97` + `command_shortcuts` `Joined_From` : récursion par élément (pile ∝ n).
→ **O-U6-3** (consensus orchestrateur + fixes proposés par le relecteur) : U6-01 = (consigne parent 2026-12-30, remplace la stdlib) reproduire la dérivation
de nom d'environnement du FRAMEWORK : en priorité `Aclida.CLI.Environment.Derive_Env_Name` si sa sémantique (préfixe
vide, casse + '-'→'_') correspond, sinon `Aclida.UTF_8.Case_Mapping.Case_Map (S, Upper => True)` (public, libs/common,
SPARK, majuscule Unicode complète, llr_18 : « straße » → « STRASSE ») ; stdlib seulement à défaut, avec commentaire
de la différence ; scénario/test non ASCII (ex. straße). À c95effdc : `To_Latin_1 (To_Upper (To_String_Type …))`,
même corruption d'octets; U6-02/03 = record à discriminant de longueur, composant
`UTF_8_String (1 .. Length)` contraint (pas d'accès, pas d'état par défaut invalide) ; U6-04 = longueur totale puis
remplissage itératif d'une chaîne locale. S2 = oracle-passed.

## S3 (Haiku 8302bdaa, archivé) — 7afb08e9 refactor Generate_Help → `Aclida.UTF_8.UTF_8_String` ; aa7ed957 docs
(commentaires, README, alire.toml) ; 2cbd62ac build : `aclida_docgen.adc` supprimé + 2 `Local_Configuration_Pragmas`.
RC annoncés : build 0 avant/après ; tests 314/314 avant (binaire d'avant édition) et après ; `tools/run_e2e.sh docgen`
0 ; grep gate vide ; `+Unbounded` = 0. Suppress (b1b0c6db) = contournement du harnais AUnit (Assert évalue ses
messages), aucune variante inactive révélée. `gnatprove --mode=check -P aclida_docgen.gpr` direct : RC 1 sur
`vss-strings.ads:489` (dépendance transitive via anystrings ; non vérifié à c95effdc ; probablement l'appel direct
hors `tools/prove.sh`) → verdict = VPS prove + prove-diff-docgen. AGENTS.md dit 310 tests docgen, réel 314 (U7 docs).
Unbounded docgen : P-3 (parent) HORS U6, backlog après U7 ; aucune nouvelle référence dans U6 (gate).

## Revue S3 r1 (Terra 6.1 41847af8, archivé) : SHIPS. `.adc` ne contenait que le pragma ; `-gnatVa` gardé ; appels de
Generate_Help directs ; aucune lecture de variante non gardée. 3 P2 (commentaires) → S3-fix après S2-fix :
DOCGEN-1 `aclida_docgen.gpr:42` + `src/aclida_docgen-errors.adb:108` (explication périmée des lectures de Get_Error ;
justifier à part le non-`-gnata`) ; DOCGEN-2 `README.md:145` + `alire.toml:15` (dépendances Aclida inexactes :
aclida_common + interfaces CLI) ; DOCGEN-3 `src/aclida_docgen-unicode.ads:48`, `.adb:11` (Character_Type). S3 =
oracle-passed (preuve VPS en cours).

## S2-fix (Haiku 9b19f150, archivé) — 159f5d21 U6-01 `Derive_Env_Name (Long_Name, "")` (corps vérifié par le
codeur : Case_Map + '-'→'_', préfixe vide = identité ; pas de with/manifeste) ; 72b9788d U6-02/03 discriminant
`Content_Length : Natural := 0`, `Content : UTF_8_String (1 .. Content_Length)` ; `dotenv_app.ads` contraint
`Provider` à `Sample_Env'Length` (-gnatwe « too large object ») ; ea0da4c4 U6-04 remplissage en place (custom_shell,
command-shortcuts). Vérifié : 3 commits signés sans trailer, 5 fichiers. RC annoncés : builds 0, e2e 3 crates 0
avant/après, grep vide. Non exécuté : U6-01 non ASCII (options de l'exemple toutes ASCII : pas de bbt) ;
U6-04 `Format_Output` non exercé par un golden (`__complete` 0 candidat) ; défaut `Content_Length = 0`.
Position (avant revue) : U6-01 sans test (inatteignable sans changer la démo, commentaire suffit) ; U6-04 : ajouter
un scénario bbt qui exerce Format_Output SI une invocation donne des candidats → question d'atteignabilité au
relecteur (Terra) à l'aveugle.

## S3-fix (Haiku 163e839b, archivé) — 1a3cbf73 docs(docgen) : 51 lignes, commentaires seulement (vérif. script du
codeur), build 0, grep vide. `-gnata` : aucune raison écrite hors ancienne note → commentaire historique, backlog
(rapport). `aclida_terminal` non déclaré dans docgen/alire.toml → backlog U7 (rapport).

## Prochaine action
runner VPS → revue groupée S2-fix + S3-fix (Terra neuf, + atteignabilité Format_Output) → S4 → C → runner VPS (prove + prove-diff-docgen + prove-diff-cli) → revue S2-fix → revue S3 + runner VPS (prove + prove-diff-docgen, prove-diff-cli) → S4 (vide ?) → C.
