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

### Texte complet des questions Q-U4-1 à Q-U4-3 (2026-12-08)
Contexte commun : projet Aclida (framework CLI Ada/SPARK, pré-version, ruptures d'API permises), chantier « une seule
chaîne UTF-8 » (ADR-0045), lot U4 = retirer la bibliothèque anystrings de la pile terminal (aclida_terminal, style,
reflow, layout). Déjà décidé, non rouvert : tout texte public devient `UTF_8_String` (un `String` Ada contenant de
l'UTF-8 valide, de taille variable) ; le texte stocké passe par un type privé `Stored_String` que seul le code
Aclida peut nommer ; décision A9 de l'ADR : un record public qui expose du texte devient privé ou passe par des
accesseurs. Ces questions portent sur la FORME exacte, nouvelle API publique. Avis indépendant (Astra, à l'aveugle) :
recommande les options A ci-dessous.

Q-U4-1. `Terminal_Buffer` (texte + liste de spans de style, record visible) et `Reflow.Wrap_Options` (largeur,
indentations `Initial_Indent`/`Subsequent_Indent`, etc., record visible construit par agrégat). Un `UTF_8_String`
ne peut pas être composant d'un record visible (taille variable). Ex. aujourd'hui :
`(Width => 40, Initial_Indent => To_String_Type ("  "), others => <>)`.
 A (recommandée) : les deux deviennent privés. Terminal_Buffer : `Text (B) return UTF_8_String`, `Span_Count (B)`,
   `Span_At (B, I)` + `Empty_Buffer`. Wrap_Options : `Make_Wrap_Options (Width => 80, Initial_Indent => "",
   Subsequent_Indent => "", Tab_Width => 8, …)` avec tous les défauts actuels + `Default_Wrap_Options`. Appelant :
   `Make_Wrap_Options (Width => 40, Initial_Indent => "  ")`. Coût : réécriture des agrégats (tests reflow,
   paragraph_demo) et des lectures directes de `.Text`/`.Spans` (cli, quelques sites). Réversible.
 B : rendre public un porteur de texte `Aclida.UTF_8.Holders` (repli prévu par l'ADR §3) et le garder comme type de
   composant visible. Coût moindre aux sites d'appel ; ajoute un 2e type texte public (contraire à l'esprit « un seul
   type » de l'ADR).
 Sans réponse : reflow avance sur tout le reste (indents provisoirement en ancien type) ; terminal bloqué.

Q-U4-2. `Style.Try_Hyperlink` rend aujourd'hui `Hyperlink_Results.Result`, instance publique du générique
`Aclida.Results` sur `String_Type` ; ce générique exige un type de taille fixe, ce que `UTF_8_String` n'est pas.
 A (recommandée) : `type Hyperlink_Result is private` avec `Is_Ok`, `Get_Value return UTF_8_String`
   (Pre Is_Ok), `Get_Error return Hyperlink_Error_Record` (Pre not Is_Ok) ; l'instance du générique devient privée
   (modèle déjà présent : `Color_Profile_Result`). Coût : ~13 sites de tests (cli) sur les accesseurs. Réversible.
 B : garder le générique public, instancié sur le porteur public de Q-U4-1 B.
 Sans réponse : style bloqué (dernier sous-lot, pas avant ~1 j).

Q-U4-3. (a) `Terminal.Repeat_Plain (C : Character_Type; N)` : `Character_Type` (anystrings) disparaît.
 A (recommandée) : `Repeat_Plain (C : UTF_8_String; N)` avec `Pre` « C est exactement un scalaire » ; les appels
   `'-'` deviennent `"-"`. Permet `"─"`. B : `C : Character` (ASCII seul ; perd les traits de boîte Unicode).
 (b) `Render_To_String_Type` rend désormais `UTF_8_String`. A (recommandée) : renommer `Render_To_Text`
   (~11 sites cli). B : garder le nom (trompeur après U7).
 Sans réponse : terminal bloqué.

## Réponses humaines 2026-12-08 (relayées par le parent)
B1 (Q-U4-1) = A : Terminal_Buffer et Wrap_Options privés. Terminal_Buffer : `Text (B) return UTF_8_String`,
`Span_Count (B)`, `Span_At (B, I)` (Pre I <= Span_Count) + `Empty_Buffer`. Wrap_Options : `Make_Wrap_Options` avec
tous les défauts actuels + `Default_Wrap_Options`.
B2 (Q-U4-2) = A : `type Hyperlink_Result is private` ; `Is_Ok` ; `Get_Value return UTF_8_String` (Pre Is_Ok) ;
`Get_Error return Hyperlink_Error_Record` (Pre not Is_Ok) ; instance du générique en partie privée.
B3 (Q-U4-3) = A : `Repeat_Plain (C : UTF_8_String; N : Natural)` avec Pre « exactement un scalaire » ;
`Render_To_String_Type` renommé `Render_To_Text`.
Signatures exactes à donner au rapport final (diffs). O-U4-1..4 approuvées.

### Q-U4-4 (2026-12-08) — accesseurs publics de Wrap_Options
Contexte : projet Aclida (framework CLI Ada/SPARK, pré-version), lot U4 (pile terminal sans anystrings). B1 a décidé :
`Wrap_Options` privé, `Make_Wrap_Options` (tous les défauts actuels) et `Default_Wrap_Options`. Un record privé ne se
lit plus par `Options.Width` : le codeur a ajouté 8 accesseurs publics nommés comme les anciens composants
(`Width`, `Initial_Indent`, `Subsequent_Indent`, `Tab_Width`, `Break_On_Hyphens`, `Preserve_Ansi`, `Ambiguous_Wide`,
`Long_Word_Policy`), non couverts par B1. Classification aveugle (Terra a88201ce) : `Width` est NÉCESSAIRE (Pre de
`Wrap`/`Fill`, aclida-reflow.ads:212, :248) ; les 7 autres ne servent qu'aux tests de valeurs par défaut
(aclida_reflow_options_tests.adb:196-274, exigences llr_31_reflow_options.1-.5) ; la plupart des exigences sont
vérifiables par le comportement de `Wrap` (sortie), pas toutes exactement (.3 = type de l'indentation, .1 = énumération).
 A (recommandée) : garder les 8 accesseurs (lecture seule, symétriques du constructeur, pratique courante pour un
   type d'options privé ; tests et exigences inchangés). Coût nul (déjà fait, gate vert). Réversible.
 B : garder seulement `Width` ; réécrire 7 tests par le comportement de `Wrap` et ajuster le texte de vérification
   de llr_31_reflow_options.1/.3. Coût ~½ j codeur + revue. Réversible.
 Sans réponse : rien n'est bloqué ; terminal et style avancent ; la réponse s'applique avant la clôture.

## Réponse humaine 2026-12-08 (relayée par le parent)
B4 (Q-U4-4) = A : garder les 8 accesseurs publics en lecture seule de `Wrap_Options` (`Width`, `Initial_Indent`,
`Subsequent_Indent`, `Tab_Width`, `Break_On_Hyphens`, `Preserve_Ansi`, `Ambiguous_Wide`, `Long_Word_Policy`) ;
à lister au rapport final.

### Q-U4-5 (2026-12-08) — plafond de capacité des concaténations (Style.Hyperlink/Render, Terminal.Concat/Indent,
Reflow.Wrap/Fill au-delà de Natural'Last) ; préexistant sur main (Unbounded d'anystrings). Options : A lot transverse
après U4 (Pre de longueur en octets par opération, LLR alignées dont llr_27_style_hyperlink) ; B dans U4 ; C stratégie
totale (Result / flux). Avis aveugle Astra fd9fbc2a : A.
## Réponse humaine 2026-12-08 (relayée par le parent)
B5 (Q-U4-5) = A : lot transverse APRÈS U4 (préconditions de longueur en octets par opération, alignement des LLR dont
llr_27_style_hyperlink, propagation aux appelants, tests de seuil sans grosse allocation). Rien dans U4 ; le rapport
final le signale comme obligation ouverte et décrit le lot. Le rebase à 1 (O-U4-10) reste dans U4.

### O-U4-11 (2026-12-09, orchestrateur) — frontière SPARK des adaptateurs U4
Gate de clôture 8210754a (preuve fraîche) : 8 erreurs SPARK cli (Style_Seam.Visible_Width appelée depuis
aclida-cli-help-list_layout.adb:390 ; Terminal_Ptr sur Terminal_Seam.Terminal, root_command.adb:261) et MASKING 14
emplacements `SPARK_Mode => Off` (spec + corps de Aclida.CLI.Style_Seam, Aclida.CLI.Terminal_Seam,
Aclida.CLI.Terminal_Text_Test_Seam, Aclida_Test_Style, Aclida_Test_Terminal, Aclida.Style.Environment_Key,
Aclida.Style.Environment_Key_Test_Seam). Classement aveugle Terra e897773b : régressions U4. Avis aveugle Astra high
cf31f9ff : aucun Off imposé par une construction non SPARK (choix d'implémentation) ; options : spec cli en SPARK
(12 Off), 7 unités en SPARK (0 visé), appels directs (14 Off) ; recommande 7 unités en SPARK.
Décision (consensus) : passer les 7 unités en SPARK_Mode On (spec et corps), en commençant par les deux specs cli ;
aucune API publique, baseline ni exemption. Toute unité non prouvable sans Off → arrêt et question humaine (aucun Off
ne reste sans décision humaine).

### Q-U4-6 (2026-12-09) — nom du paramètre de `Aclida.Terminal.Styled` (changement d'API publique non décidé)
Constat (rédaction du rapport final, faits Terra aveugle 81d4913c) : 4bcc200d a renommé le formel `Text` de la
fonction publique `Styled` en `Content` (752ef03f aclida-terminal.ads:169 → HEAD :189), sans décision ni motif écrit.
Garder `Text` est légal Ada 2022/GNATprove malgré la fonction publique `Text (B)` de B1 (le formel la masque dans
`Styled` ; il faut écrire `Aclida.Terminal.Text (B)` dans le corps/Pre/Post ; mini-test prouvé). Aucun appel nommé
de `Styled` dans le dépôt ; un client externe `Styled (Style => …, Text => …)` ne compile plus. Les autres API
publiques gardent `Text` (Style.Render ×2, Reflow.Wrap/Fill/Indent/Dedent/Truncate).
Options : A revenir à `Text` (recommandée : API inchangée vs main, cohérence avec style/reflow ; coût : spec+corps
terminal, revue Terra, gate partiel build/test/prove-diff-terminal frais) ; B garder `Content` (coût nul ; écart à
consigner au CHANGELOG). Sans réponse : lot prêt pour le reste, merge suspendu sur ce point.
## Réponse humaine 2026-12-09 (relayée par le parent)
B6 (Q-U4-6) = A : revenir au nom de paramètre `Text` dans `Aclida.Terminal.Styled` (spec + corps + appels internes),
aucun autre changement. Codeur Haiku neuf, revue Terra aveugle, gate partiel (build-dev/release, test-cli,
prove-diff-aclida-terminal + prove frais terminal et cli sur la tour, pre-review), puis report.md à jour.
