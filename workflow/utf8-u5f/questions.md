# utf8-u5f — questions (ajout seul)

Format : `Q-U5f-n` (question autoportante, auteur, date) puis `A-U5f-n` (réponse, source, date).

## Q-U5f-3 (orchestrateur U5f, 2026-12-31, envoyée au parent)
libs/style/tests/src/aclida_style_hyperlink_tests.adb (préexistant sur main) construit deux
`Termicap.XTVERSION.XTVERSION_Result` avec des Unbounded_String non vides imposés par la lib sœur termicap
("xterm"/"400", "NotAKnownTerminal"/"1"). Consigne : jamais Unbounded en test. Options : (a, Astra) parseur public
`Parse_XTVERSION_Response` sur octets constants + assertion `Status = Success` ; (b, ma position initiale) dérogation
nommée pour ce fichier ; (c) constructeur dans termicap (lib sœur, humain). Sans réponse : (a).
