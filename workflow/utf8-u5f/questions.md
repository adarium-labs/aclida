# utf8-u5f — questions (ajout seul)

Format : `Q-U5f-n` (question autoportante, auteur, date) puis `A-U5f-n` (réponse, source, date).

## Q-U5f-3 (orchestrateur U5f, 2026-12-31, envoyée au parent)
libs/style/tests/src/aclida_style_hyperlink_tests.adb (préexistant sur main) construit deux
`Termicap.XTVERSION.XTVERSION_Result` avec des Unbounded_String non vides imposés par la lib sœur termicap
("xterm"/"400", "NotAKnownTerminal"/"1"). Consigne : jamais Unbounded en test. Options : (a, Astra) parseur public
`Parse_XTVERSION_Response` sur octets constants + assertion `Status = Success` ; (b, ma position initiale) dérogation
nommée pour ce fichier ; (c) constructeur dans termicap (lib sœur, humain). Sans réponse : (a).

## Q-U5f-4 (orchestrateur U5f, 2026-12-31, envoyée au parent)
Clôture U5f : seule l'étape `coverage` échoue (ratchet aclida_docgen-errors.adb 20 → 21 : L112-L113, branche
« message trop long » de Message_Image plus atteinte). Cause : commits de main b77c6e5d / 76f29159 (clôture U5e),
pas U5f (diff libs/docgen vide). Options : (1) un test docgen qui atteint L113, écrit par U6 (périmètre docgen) ;
(2) U5f autorisé à l'écrire dans libs/docgen/tests ; (3) baseline ajustée (humain). Sans réponse : U5f attend.

## A-U5f-3 (parent, 2026-12-31)
(a) accepté : fixtures XTVERSION construites par `Parse_XTVERSION_Response` + `Status = Success` (consensus
orchestrateur + Astra), aucune dérogation, test seulement. Exclusion d'`Ada.Strings.Unbounded` sous
libs/docgen/tests acceptée, au backlog avec le lot docgen dédié.

## A-U5f-4 (parent, 2026-12-31)
Résolue par les faits : U6 mergé (main 9c3d355b) contient le test docgen qui restaure Message_Image. Rebase sur
9c3d355b, `closing` complet tour + `ci-local-fast` VPS sur la tête rebasée, aucune baseline. Vérifié : coverage
RC 0 au run 48f0f5ec195944ca860253fd4f89b50c.
