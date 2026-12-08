# utf8-u4 — questions (ajout seul)

Format : Q-U4-n (question), B<n> (réponse humaine), O-U4-n (décision orchestrateur).

## 2026-12-08 — avis aveugle Astra a46268a8 (high, lecture seule) sur les points #4-#10 de plan.md

O-U4-1 (orchestrateur, planification) — Frontière libs/cli ↔ pile terminal jusqu'à U5 : adaptateur transitoire CÔTÉ
CLI (enfant privé de `Aclida.CLI` reprenant les profils `String_Type` actuels et appelant la vraie API ; renames
locaux redirigés), plus une façade test-support pour les tests ; identité `To_String_Type (String) return String`
pour les littéraux ; chaque unité passe à la vraie API dans son lot U5 et l'adaptateur disparaît avec son dernier
utilisateur. Conversions préservant les octets (pas de `Text_Seam.To_UTF_8_Text` sur les sorties volumineuses : sa
précondition de taille). Aucune API publique ajoutée (enfant privé, support de test). Consensus : c'est l'option
recommandée par Astra, parmi les deux listées dans plan.md (conversions à chaque site / adaptateur) ; pas d'option
nouvelle.

O-U4-2 (orchestrateur, application d'une décision existante) — Offsets des spans de `Terminal_Buffer` : restent en
points de code (scalaires), base 1, comme promis par ADR-0019:80. Astra relève que `Styled`, `Concat`, `Indent`
calculent aujourd'hui en unités de stockage (donc octets sur le backend standard) : écart corrigé dans U4-T (comptage
en scalaires, curseur UTF-8 monotone dans `Walk_Buffer`, test multi-octets autour d'un LF). Consensus (Astra
indépendamment arrivé à la même lecture d'ADR-0019).

O-U4-3 (orchestrateur, hors périmètre) — `Write_Failure_Message` (terminal.adb:527) rend `String` (octets OS bruts,
tampon 256 octets pouvant couper un scalaire) : pas un `String_Type`, hors migration U4. Signalé au parent pour U5e
(seul appelant : root_command.adb:9377). Astra le classe « décision humaine » si le getter change ; il ne change pas.

O-U4-4 (orchestrateur, planification) — U4-R démarre sans attendre Q-U4-1 : tout reflow sauf la forme de
`Wrap_Options` (indents provisoirement en `String_Type`, convertis dans le corps) ; le dernier pas suit la réponse.
Ordre ensuite : U4-T (+ adaptateur cli) puis U4-S. Consensus avec l'ordre proposé par Astra (reflow indépendant).

### Q-U4-1 — forme privée des records publics qui portent du texte (Terminal_Buffer, Wrap_Options)
(texte complet de la question : rapport au parent du 2026-12-08, section QUESTION 1)
### Q-U4-2 — résultat de Try_Hyperlink (Hyperlink_Result)
(rapport au parent du 2026-12-08, section QUESTION 2)
### Q-U4-3 — Repeat_Plain et nom de Render_To_String_Type
(rapport au parent du 2026-12-08, section QUESTION 3)
