# utf8-b5 — plan

Lot B5 (décision humaine B5 = A, 2026-12-08) : capacité des opérations de texte croissantes au-delà de
`Natural'Last` (2 147 483 647 octets). Sources : explorations A/B du 2026-12-11 (notes.md).

| Étape | Statut |
|---|---|
| E1 exploration (lecture seule) : delta API + appelants | oracle-passed (rapports A, B) |
| E2 avis aveugle Astra high sur la forme des Pre | oracle-passed (88594abe) |
| E3 questions : Q-B5-1 = A ; Q-B5-2, Q-B5-3 en attente humain | in-progress |
| E4 LLR + CONOPS §5.5 + hlr_14 + llr_41 | oracle-passed |
| E5a style + Style_Seam | oracle-passed (SHIPS r3, a02336a1) |
| E5b terminal | oracle-passed (SHIPS r3, cd09f052 ; escalade Sonnet) |
| E5c reflow | oracle-passed (SHIPS r3, b4101d76 ; escalade Sonnet) |
| E5e politique -gnata (Q-B5-5 = 1) + ADR-0046 | oracle-passed (d54c5175 ; ADR SHIPS r3, 9c044159) |
| E5d régression cli (Received_Octets local ; 053 perf) | oracle-passed (VPS @eb343263 test-cli 0 / e2e 0) |
| E6 tests de seuil (sans grosse allocation) | oracle-passed (dans chaque sous-lot) |
| E7 revue Terra | oracle-passed (par sous-lot) |
| E8 gate clôture tour + ci-local-fast VPS (créneau parent) | oracle-passed (voir détail ci-dessous) |
| E9 report.md | oracle-passed (ce rapport, commit « docs(workflow): report B5 ready to merge ») |

E8 : tour #1 @0e14882d 17/20 ; tour #2 @387c1bd2 20/20 ; ci-local-fast @387c1bd2 RC 2 (warnings reflow,
corrigés) ; gate partiel @972dfcab vert (report § g).

## Faits (état main d81296ab)

Aucune des opérations n'a de Pre de longueur. Seul `Aclida.UTF_8_Storage.Append` porte
`Item'Length <= Natural'Last - Length (Target)` (`libs/common/src/aclida-utf_8_storage.ads:57-61`).

Longueur max du résultat et débordement, par opération :

- `Style.Render` (2 surcharges), `libs/style/src/aclida-style.ads:569, 635` : `|Text| + 58` (ouverture SGR
  ≤ 54, reset 4) ; `|Text|` sans style. Débordement : `Open & Text & Sgr_Reset` (`aclida-style.adb` ~913).
- `Style.Hyperlink` / `Try_Hyperlink`, `aclida-style.ads:666, 682` : OSC 8 `|Url| + |Label| + 14` ;
  `Text_Then_URL` `+3` ; `Plain_Text` `|Label|`. Débordement : `adb` ~985-989, ~1230.
- `Terminal.Concat` / `"&"`, `libs/aclida_terminal/src/aclida-terminal.ads:201-204` : `|L| + |R|`.
  Débordement : `Storage.Append` (`aclida-terminal.adb` ~287).
- `Terminal.Indent`, `aclida-terminal.ads:224` : `By·(1+k) + n`, k = LF internes (≤ n−1). Débordement :
  `Pad : [1..By]` + `Append` (`adb:314-345`).
- `Reflow.Wrap`, `libs/reflow/src/aclida-reflow.ads:211` (Pre `Width >= 1`) : `n·T + P_i + (ℓ−1)·(1 + P_s + R)`
  (T tab, ℓ ≤ n lignes, P_i/P_s indents, R ≤ 4100 si Preserve_Ansi). Débordement : indents non bornés ;
  `Init_Raw (1 .. 4n+4)` (`adb:550`).
- `Reflow.Fill`, `aclida-reflow.ads:247` : famille Wrap, par paragraphe. Même défaut.
- Hors liste, même défaut : `Terminal.Repeat_Plain` (`N·|C|`), `Terminal.Append_Newline` (`+1`),
  `Reflow.Indent` (`n + P·k'`).

SPARK : corps `aclida-terminal.adb` Off (l.26), `aclida-reflow.adb` Off (Phase 3, `.ads:62`), `aclida-style.adb`
sans analyse des corps concernés → les Pre ajoutées sont vérifiées à l'exécution dans les corps, prouvées
seulement chez les appelants SPARK On.

LLR : `llr_26_style_render` (aucune limite), `llr_27_style_hyperlink` item 7 l.180 « no length cap »
(à réviser), `llr_32_reflow_wrap`, `llr_33_reflow_fill`, `llr_34_reflow_indent_dedent` ; aucune LLR pour
`Terminal.Concat/Indent`.

## Appelants (hors tests)

- `Aclida.CLI.Style_Seam.Render` (`libs/cli/src/aclida-cli-style_seam.adb:23`), SPARK On : oui, seul appelant
  prouvé. `Text : String_Type` non borné → Pre à ajouter au seam (package privé cli).
- `Terminal_Seam.Concat/Indent` (renames, `aclida-cli-terminal_seam.ads:71,77`), SPARK On : héritent de la
  Pre, aucun appelant.
- ~60 appels `Style_Seam.Render` (help-renderer, help-builder, list_layout îlots, help.adb îlots), Off :
  non prouvés ; Pre vérifiée à l'exécution (debug `-gnata`).
- ~15 `Terminal."&"` dans `aclida-cli-diagnostics-rendering.adb` (dont boucle `Render_All`), Off : non.
- Exemples style/reflow/cli (~35 sites, littéraux) : aucune obligation (constantes).
- `Reflow.Wrap/Fill`, `Terminal.Indent`, `Style.Hyperlink` dans cli/layout/docgen : aucun appelant.

## Delta d'API publique — tranché (Q-B5-1 = A)

Pre exacte par opération + Post de longueur ; symboles publics listés dans `questions.md` (Q-B5-1).

## Hors périmètre relevés (à classer)

- `Reflow.Wrap` : `Tokens_Out` borné à `Max_Tokens = 65 536`, `Push` ignore silencieusement au-delà
  (`aclida-reflow.adb:251-281`) : perte de contenu silencieuse. Renvoyé à U5 (Q-B5-2 = 1).
- `Reflow.Wrap` : `Init_Raw : String (1 .. Raw'Length*4+4)` vs indent initial plus long (`adb:550-602`) :
  Constraint_Error possible. Corrigé dans B5 (Q-B5-2 = 1).
