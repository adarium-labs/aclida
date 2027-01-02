# ki-051-k3 — rapport READY-TO-MERGE

Lot KI-051 K3 (workflow/ki-051-root-ownership/PLAN.md § K3) : racine de commandes limitée qui possède sa mémoire.
Branche `feat/ki-051-k3-limited-root`, base main `9e089926` (inchangé, pas de rebase), HEAD testé `d9fea4ae`
(69 commits, 38 fichiers, +2666 / −201). Ce rapport et le run state sont au-dessus, en commits de documentation
seulement.

## Livré
- `Root_Command` est un type `limited private` **non tagué** (ADR-0044 § 1.1 et § 1.1 bis, A-K3-3 et A-K3-4), avec
  DIC `not Is_Live and then Is_Reclaimed`. `Root_Command_Access` devient `access all Root_Command`.
- Cycle de vie : `Is_Live`, `Is_Reclaimed`, `Identity`, `Command_Handle`, `Owns`, `Initialize`, `Destroy`.
  - `Initialize` : son Post énonce la progression de l'émetteur, `Last_Issued = Last_Issued'Old + 1` (O-13).
  - `Destroy` est total. Il libère ce que la racine alloue (registre, moteur, flags et arguments built-in, arène), et
    détache l'état process-wide du dernier Run, les diagnostics rapportés, `Current_Root` et le seam de traduction
    installé par la racine (unité privée `Aclida.CLI.Seam_Installer`). Il ne libère jamais les objets de l'appelant.
    Il s'applique aussi aux racines legacy (O-5).
- API publique nouvelle hors ADR, approuvée par l'humain (A-K3-5) : `Has_Shortcut_Command_Capacity (Root :
  Root_Command)` avec `Pre => Is_Live (Root)` (O-14). La surcharge par accès délègue à cette forme objet. Le formel
  `Self` devient `Root` sur `Register_Builtin_Shortcut_Command`.
- Leak protocol : même racine, 500 cycles Initialize / main + 2 sous-commandes / traducteur / Generate_Help / Destroy.
  glibc `uordblks` au cycle 10 = au cycle 500 (533 942 048 o, mesure S3). Un test avec Run et un fournisseur de
  raccourcis donne 0 o d'écart entre les vies 50 et 350. Chiffres et faits connus : `docs/known-issues.md` § KI-051.
  Sur une plateforme sans glibc ≥ 2.33, les tests de fuite affichent NOT MEASURED ; ce chemin n'est pas vérifié sur
  macOS.
- Suite « hooks et handlers sur racine legacy ET nouvelle » (le middleware est hors de portée, O-12).
- Exigences :
  - promues : `hlr_1_cli_commands.10`, `llr_1_cmd.80`, `.81`, `llr_4_handler_captured_arg_access.8`, `.9`, `.10` ;
    les anciennes clés restent au backlog en `retired` ;
  - waiver de la feuille CONOPS 1.4 retiré (A-K3-1, commit bf7037c6) ;
  - `llr_4_handler_captured_arg_access.9` est vérifiée par test seul jusqu'au lot de preuve de libs/cli (A-K3-2).
- ADR-0044 amendée : § 1.1 bis et § 8 (A-K3-4, texte approuvé, commit 14a5bd95). Consigne K4 écrite dans PLAN.md
  § K4 : côté legacy de la séparation des stores (A-K3-6).

## Gates sur `d9fea4ae` (VPS heziode@paseo-agents ; la tour pc-amd-wsl est injoignable, ssh RC 255)
- Closing run `a90cb2aa54064125a55d15d9f6f48cde` : `state=ok gate_rc=0`, **26/26 étapes RC 0**.
  - build-dev, build-style-dev, build-style-release, build-release, build-all-crates ;
  - test-cli (2167 s), test (1867 s), check-client, les 3 probes, e2e ;
  - prove (2850 s), prove-diff-{common, style, reflow, layout, aclida-terminal, cli, docgen}, flow ;
  - coverage (3652 s), reqs, pot, dco, pre-review.
- Fast run `efdb675ed1d54135a45521ae52f87a83` : `state=ok gate_rc=0` ; ci-local-fast 0 (4932 s), coverage 0 (3561 s).
- Historique : le closing 1 (e045a675) était rouge sur 5 étapes, toutes corrigées par S5 et S6. Le gate limité sur
  fca6ed71 (prove, prove-diff-cli, flow, coverage, pot) était vert avant le closing 2.
- Aucune baseline modifiée (preuve, couverture). Aucune dérogation pre-review. Aucun Assume, Annotate ni
  Assertion_Policy. Aucun nouveau SPARK_Mode Off. Aucun String_Type ni Ada.Strings.Unbounded.

## Grep ratchet (démarré par K3 ; colonnes libs/cli/src | tests/src | examples | docgen)
Commande : `grep -rwE '<nom>' <dir> --include=*.ads --include=*.adb --exclude-dir=bin --exclude-dir=obj | wc -l`.

| Nom | Départ (9e089926) | Fin = baseline (d9fea4ae) |
|---|---|---|
| Root_Command_Access | 463 \| 1481 \| 42 \| 2 | 463 \| 1496 \| 42 \| 2 |
| New_Root_Command | 7 \| 391 \| 29 \| 1 | 15 \| 400 \| 29 \| 1 |
| Argument_Access | 1026 \| 1732 \| 160 \| 1 | 1026 \| 1732 \| 160 \| 1 |
| Flag_Access | 54 \| 306 \| 81 \| 1 | 55 \| 311 \| 81 \| 1 |
| Command_Id | 656 \| 714 \| 58 \| 0 | 656 \| 716 \| 58 \| 0 |

Les hausses dans libs/cli/src ne sont pas des usages legacy nouveaux en production :
- `New_Root_Command` +8 : commentaires de doc seulement ;
- `Flag_Access` +1 : l'instanciation `Free_Flag_Object`, qui sert à Destroy.

Les hausses dans tests/src viennent des nouveaux tests K3.

## Décisions à lister au merge (détail : notes.md § Décisions)
- Humain :
  - A-K3-1 : waiver CONOPS 1.4 retiré.
  - A-K3-2 : llr_4 .9 vérifiée par test seul.
  - A-K3-3 : racine non taguée.
  - A-K3-4 : amendement ADR-0044.
  - A-K3-5 : forme objet de la requête de capacité, `Self` → `Root`.
  - A-K3-6 : invariant des stores retiré, consigne K4.
- Consensus orchestrateur et Codex : O-2 (bindings et Invoke en K4), O-5 (Destroy sur racine legacy), O-6 (Destroy
  llr_1_cmd_backlog.5 reste au backlog), O-7 (Command_Handle et Owns avancés en K3), O-13 (Post d'Initialize avec
  progression).
- Orchestrateur :
  - O-9 (fusion du fix S1 dans S2) ;
  - O-10 (Current_Root détaché, non observé, supprimé en K4) ;
  - O-11 (croissance du tas pendant Run, à refaire en K4) ;
  - O-12 (middleware non enregistrable sur une racine, confirmé en revue) ;
  - O-14 (Pre `Is_Live` plutôt qu'un court-circuit False, signalé à l'humain, non contesté).
- Remplacées : O-3 (invariant privé) par A-K3-6 ; O-4 (« garder tagged ») par A-K3-3.
- Écarts plan/réalité : O-1 (backends obsolètes), O-8 (paquet de mesure supprimé). L'unité K2 `Argument_Arena.Is_Valid`
  écrit son test de slot en ligne (S6, sens inchangé, preuve de l'arène 0).

## Revues (Astra 6.2 high, sauf S3 : Terra 6.1)
- S1 : refus en r1, SHIPS en r2 (refus 1).
- S2 : refus en r1, SHIPS en r2 (refus 1).
- S3 : refus en r1, SHIPS en r2 (refus 1).
- S4 : refus en r1 et r2, escalade sur Opus, SHIPS en r3 (refus 2).
- S5 : fix du closing 1 ; ses corrections (seam, couverture, pot) ont été relues avec S6.
- S6 : refus en r1, SHIPS en r2 (refus 1).

## Suites (hors lot)
- Humain :
  - `gmake signoff` : re-signature du digest CONOPS et du waiver.
  - merge FF sur main et push.
- Après le merge : resynchroniser `.proof-cache`. La tour pc-amd-wsl est toujours injoignable : synchronisation et
  nettoyage U7 à son retour.
- Leçon pour K4+ (parent) : flow et prove-unit à froid des unités touchées dans le GATE de chaque sous-lot SPARK, et
  un remote-gate limité avant tout closing complet.
- Pour K4 :
  - côté legacy de la séparation des stores (PLAN § K4) ;
  - bindings et Invoke avec Bind ;
  - middleware sur racine ;
  - refaire le leak protocol avec arguments, bindings et Run ;
  - supprimer Current_Root ;
  - N1 P3 de S6 r2 : cas négatifs des surcharges par accès.
