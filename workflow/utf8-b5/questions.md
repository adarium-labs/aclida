# utf8-b5 — questions (ajout seul)

## Q-B5-1 (2026-12-11) — forme des préconditions de longueur (API publique style/terminal/reflow)
Contexte : lot B5 d'Aclida. Le résultat de Style.Render/Hyperlink, Terminal.Concat/Indent et Reflow.Wrap/Fill peut
dépasser Natural'Last (2 147 483 647 octets) ; aucune Pre aujourd'hui. Décidé (B5 = A) : Pre en octets par opération,
LLR alignées, propagation jusqu'à preuve. Options :
- A (recommandée, consensus Astra) : Pre exacte par opération + Post de longueur ; constantes publiques
  (Max_Render_Overhead = 58, réserve lien 14/3/0 via fonction) ; Byte_Length (Terminal_Buffer) public O(1) ;
  Indent_Count/Nonblank_Count ; prédicats publics Wrap_Fits/Fill_Fits (+ Wrap_Bytes/Fill_Bytes exacts) ; périmètre
  étendu à Repeat_Plain, Append_Newline, Reflow.Indent. Style_Seam : Pre sur To_Text(Text)'Length.
- B : Pre par opération en formule fermée conservatrice (Wrap/Fill : borne pire cas sur Options, refuse des entrées
  légitimes ; ex. Preserve_Ansi facture ~4100 octets par ligne) ; Post en borne sup ; pas de prédicat Wrap_Fits.
- C : plafond uniforme public (ex. Max_Text_Bytes = 2**24 sur chaque entrée et sur indents/N) ; toutes les formules
  tiennent par construction ; limite arbitraire, rejette > 16 Mio.
Sans réponse : lot bloqué avant LLR/.ads (exploration finie).
A: A (humain, 2026-12-11, via parent ; consensus Astra 88594abe). Pre exacte par opération + Post de longueur ;
   symboles publics : Max_Render_Overhead, réserve de lien, Byte_Length O(1), Indent_Count/Nonblank_Count,
   Wrap_Fits/Fill_Fits (+ Wrap_Bytes/Fill_Bytes, cités dans la question) ; extension Repeat_Plain, Append_Newline,
   Reflow.Indent ; apports Astra inclus (Fill double LF, borne Style_Seam après conversion). Tout autre symbole
   public = nouvelle question.

## Q-B5-2 (2026-12-11) — défauts AoRTE du corps de Reflow.Wrap/Fill
Corps SPARK Off : tampons temporaires Init_Raw (1 .. 4n+4), n*(Tab_Width+1)+2, copies d'indent
(aclida-reflow.adb:543, 550, 600, 908, 1057) → Constraint_Error déjà sur texte 1 octet + indent 9 espaces ;
Tokens_Out plafonné à 65 536, Push ignore le surplus en silence (adb:251-281). Options : (1) corriger dans B5
(recommandé pour les tampons : même nature « capacité ») ; (2) reporter à U5 (registre de défauts) ;
Max_Tokens : reporter à U5 dans les deux cas (perte de contenu, autre nature).
Revue aveugle Terra 668d916b (2026-12-11, problème sans options) — CONSENSUS sur l'atteignabilité et la classe :
- tampons : CONFIRMÉ. Entrée minimale `Wrap ("x", Make_Wrap_Options (Initial_Indent => 9 espaces))` →
  Constraint_Error adb:600 (Init_Raw = String (1 .. 8)) ; Subsequent_Indent 9 espaces → adb:602 ; Fill idem.
  Débordement arithmétique : `Wrap ("x", Make_Wrap_Options (Tab_Width => Positive'Last - 2))` → adb:543.
  Classe : capacité/dimensionnement (relève de B5).
- Max_Tokens : CONFIRMÉ. 65 537 tabulations, Tab_Width => 1 → 65 536 octets rendus, 1 perdu sans erreur
  (adb:275, :691). Classe : perte silencieuse à plafond fixe (autre classe que la capacité).
- Test d'exécution (2026-12-11, worktree jetable, build debug -gnata) : CONFIRMÉ —
  Wrap ("x", Make_Wrap_Options (Initial_Indent => 9 espaces)) → « CONSTRAINT_ERROR : aclida-reflow.adb:600 range
  check failed ». Les autres cas (Subsequent_Indent, Tab_Width, Max_Tokens) : constat par lecture (Haiku, Terra).
A: 1 (humain, 2026-12-11, via parent ; consensus Terra 668d916b). Corriger dans B5 les tampons du corps Reflow
   (adb :543/:550/:600/:602/:908/:1057, dont débordement Tab_Width), sans nouvelle API, tests de régression Wrap et
   Fill indent 9 espaces + Tab_Width proche de Positive'Last. Max_Tokens → registre défauts U5 (report.md).

## Q-B5-3 (2026-12-11) — parent de traçabilité des LLR de capacité du terminal (Aclida.Terminal)
Contexte : Q-B5-1 = A impose des Pre/Post de longueur sur Terminal.Concat/"&", Append_Newline, Repeat_Plain, Indent.
Il faut des LLR pour les tracer. Faits (revue aveugle Terra cb1da841) : aucun HLR ne mentionne Aclida.Terminal ;
candidats proches forcés (hlr_4_cli_help.2 renderer d'aide, hlr_12_reflow.4 préfixe reflow, hlr_13_nfr.1
portabilité) ; aucune feuille CONOPS ne couvre un tampon terminal composé (§5.1 émission stylée, §5.2 mise en page,
§1.2 flux) ; précédent : style/reflow/docgen ont chacun leur HLR dédié ; règle README:21 : tout HLR exige une source
CONOPS, étendue uniquement par un humain.
Options :
- 1 (recommandée, consensus Terra) : l'humain ajoute une feuille CONOPS « sortie terminal composée (tampon) » ;
  l'agent crée hlr_14_terminal (1-2 items) puis llr_41_terminal_capacity. Coût : une édition CONOPS humaine.
- 2 : rattacher les LLR à hlr_12_reflow.4 ou hlr_4_cli_help.2 (couverture forcée, rejetée par Terra).
- 3 : coder les contrats sans LLR terminal (écart de trace ; waiver à signer par l'humain).
Sans réponse : le code terminal (Pre/Post décidés par Q-B5-1) avance ; seules les LLR terminal attendent.
A: 1 (humain, 2026-12-11, via parent ; consensus Terra cb1da841). Feuille CONOPS « sortie terminal composée
   (tampon) » rédigée par agent, diff validé par l'humain avant commit ; puis hlr_14_terminal puis llr_41_terminal_capacity.
   Le code terminal avance en parallèle.

Q-B5-4 (agent reflow, 2026-12-11, non bloquante pour le lot) : espaces de tabulation dont la somme dépasse Natural'Last.
Cas : Wrap ("a" & HT & HT & "b", Make_Wrap_Options (Tab_Width => Positive'Last - 2)). Le résultat tient (ligne "a", puis "b" :
les espaces intermédiaires sont des espaces en attente, jetés au retour à la ligne), donc Wrap_Fits devrait valoir True.
Or chaque tabulation s'étend en jusqu'à Tab_Width espaces (Tokenise, Expanded et Pend_Ws_W) : la somme dépasse
Natural'Last, et l'accumulation lève CONSTRAINT_ERROR (débordement) au lieu de rendre un résultat ou False.
Constat par lecture du code, non exécuté. Ce cas n'est pas couvert par le packet (les exemples Tab_Width du packet n'ont pas de tabulation).
Options : (a) représenter les espaces de tabulation et les espaces en attente par un compte (Natural) émis à l'écriture,
sans tampon d'octets, interne au corps (recommandé, sans changement d'API) ; (b) ajouter à Wrap_Fits une condition
sur l'expansion (rend la Pre non exacte, contraire à Q-B5-1).
Sans réponse : le lot livre la correction des tampons (Init/Subs, Max_Exp, table de lignes, compteurs) ; ce cas reste ouvert.
A (orchestrateur, O-B5-5, 2026-12-11) : option (a), interne au corps, sans API — revue aveugle Terra 4cc700d3
   CONSENSUS (résultat attendu "a" & LF & "b", 3 octets ; CE à adb:287/421 B_Last, :759/:793 Pend_Ws_W + W, :430
   Col + Pad ; refonte : courses de tabulations/blancs par compte et colonne modulo Tab_Width, comparaisons avant
   additions, matérialiser après mesure). Divergence : Terra propose aussi de lever Max_Tokens ; non retenu (humain :
   Q-B5-2 = 1, Max_Tokens reporté à U5). Relève du périmètre capacité B5 (Q-B5-2 = 1), pas une question humaine.

## Q-B5-5 (2026-12-12) — contrôle à l'exécution des contrats de capacité de style et reflow (switch -gnata)
Contexte : lot B5, contrats de capacité (Pre/Post de longueur) ajoutés à Style.Render/Hyperlink et Reflow.Wrap/Fill/
Indent. Le commit 16b9ad55 (décision orchestrateur O-B5-6) a ajouté -gnata aux gpr de bibliothèque et de tests de
style et reflow pour que ces contrats soient contrôlés. Mesures VPS (même hôte, charge basse) : suite cli 8-10 s sans,
105-126 s avec (test chronométré 053 rouge) ; suite reflow 76-79 s sans, > 300 s avec. Cause (mesurée + revue aveugle
Terra a3ceab76) : aclida_style.gpr compile lui-même libs/common/src ; avec -gnata, le Dynamic_Predicate de
UTF_8_String et le Type_Invariant de Stored_String rescannent tout le texte à chaque Append → O(n²). Sur main, les
unités common du binaire cli tournent donc SANS assertions, malgré -gnata dans aclida_common.gpr. Les contrats B5
eux-mêmes ne coûtent presque rien (Pre/Post ignorées dans Aclida.Style : toujours ~105 s). Mesure V8 (-gnata dans
les gpr de tests seulement) : 10 s / 76 s, tout vert, mais ni la Pre ni la Post de Reflow.Indent ne sont contrôlées
(GNAT génère le contrôle dans le corps appelé).
Options :
- 1 (recommandée, consensus Terra) : revenir à l'état de main (retirer -gnata des 4 gpr style/reflow). Les contrats B5
  de style/reflow ne sont plus contrôlés à l'exécution ; ils restent vérifiés par les tests qui assertent les longueurs
  exactes (Bytes = Length) et par la preuve chez les appelants SPARK On. Écrire une ADR (amendant ADR-0003) qui
  constate la politique effective (common sans assertions dans le binaire, jamais -gnata sur un projet qui compile
  common) et ouvre un lot ultérieur pour une cible d'assertions mesurée. Coût : faible, réversible.
- 2 : n'activer les assertions que pour aclida-style.adb / aclida-reflow.adb (switches par fichier dans les gpr).
  Non mesuré ; risque d'édition de liens sur le code ghost de common (la variante inverse a échoué ainsi). Coût : une
  mesure + un correctif, peut échouer.
- 3 : garder -gnata et rendre linéaires les contrôles de common (Append sans rescanner). Touche common et la
  politique de vérification ; lot à part, coût élevé.
Sans réponse : option 1 appliquée localement sans commit ; gate de clôture en attente.
A: 1 (humain, 2026-12-12, via parent ; consensus Terra a3ceab76). Retirer -gnata des 4 gpr style/reflow (retour main),
   O-B5-6 révisée ; ADR amendant ADR-0003 (politique effective : common sans assertions dans le binaire, jamais
   -gnata sur un projet qui compile common ; lot ultérieur pour cible d'assertions mesurée) ; vérifier que -gnata
   terminal (711eaa83) n'a pas le même effet (gpr compile-t-il common ? durée) ; gate VPS : test-cli (053) et reflow
   revenus aux durées de main ; report.md : suite à donner « common sans assertions sur main ».

## Q-B5-6 (2026-12-12) — inventaire TEST du crate aclida_terminal (Makefile TEST_CRATES)
Contexte : le gate de clôture tour @0e14882d échoue à `reqs` : E-TRACE-UNCOVERED sur llr_41_terminal_capacity.1-.5,
alors que les tests de capacité terminal portent des `--@covers` exacts. Cause : Makefile:94, TEST_CRATES n'inclut pas
libs/aclida_terminal/tests ; commentaire Makefile:91-93 : « A crate with no requirement yet (common, aclida_terminal)
stays out until it has some: every routine of a listed crate must carry a `--@covers` tag. » B5 vient de créer les
premières exigences du terminal (CONOPS §5.5, hlr_14_terminal, llr_41). Revue aveugle Terra e624ccbd : consensus.
Options :
- 1 (recommandée, consensus) : ajouter libs/aclida_terminal/tests à TEST_CRATES (+ commentaire) ; taguer les 28
  routines terminal non taguées (capture 7, buffer 14, render 7) avec l'id LLR réellement vérifié, sinon
  `--@covers none: <raison précise>` (forme acceptée par l'outil, engine/requirements/src/reqs/ada_tests.py:17-28) ;
  revoir les 11 `none:` existants (ex. Test_Append_Newline couvre llr_41.2). Coût : ~1 h d'agent, tests seulement.
- 2 : écrire aussi les LLR de composition terminal (promouvoir le HLR backlog) pour que ces routines citent des ids
  réels. Plus rigoureux, élargit le périmètre B5 (nouvelles exigences fonctionnelles).
- 3 : waiver de trace (signoff humain) : redondant (les LLR sont couvertes par des tests), retire une obligation réelle.
Rejetées par la revue : retirer `test` des LLR, ou rendre TEST partial_coverage (masquerait une preuve existante).
Sans réponse : gate reqs rouge, pas de nouveau créneau tour.
A: 1 (humain, 2026-12-12, via parent ; consensus Terra e624ccbd). TEST_CRATES + commentaire Makefile:91-93 ;
   28 routines taguées (LLR réellement vérifiée, règle de couverture partielle, sinon `none: <raison précise>`) ;
   revoir les 11 none: existants ; relecture Terra neuve à l'aveugle ; puis étapes rapides → tableau au parent.

## Q-B5-7 (2026-12-12) — fin d'échelle d'escalade sur les tags --@covers des tests terminal
Contexte : Q-B5-6 = 1 a fait entrer libs/aclida_terminal/tests dans l'inventaire TEST ; chaque routine (55) doit porter
`--@covers <llr>` (clause exactement assertée) ou `none: <raison vraie>`. Cinq revues Terra neuves ont refusé
successivement (Haiku ×2, Sonnet ×2, Opus ×1 : échelle épuisée), chaque round trouvant d'autres raisons inexactes.
Dernier refus (r5 cb59b55d), 2 P1 : (a) raisons « no LLR states the in-memory capture » fausses (llr_39_nfr.4, l.82,
exige la capture) — 6 tests capture + high_bounds:67 ; (b) Test_Platform_Classifies_The_Errno (sink:328) asserte
l'OS_Error sauvegardée après EPIPE/EBADF → doit citer llr_39_nfr.10 (r2 l'avait jugé hors .8/.9, sans statuer sur .10).
r5 valide tout le reste (55 tags placés, Makefile, Text'Length = clause de longueur, égalités de texte en none:).
Gates verts sur be0512c4 (VPS 7/7) et en local sur 80da2360 (trace-check 0, pre-review 0).
Options :
- 1 (recommandée) : appliquer exactement les 2 corrections r5 (Opus ou Sonnet neuf), puis une revue Terra neuve
  bornée à vérifier ces 2 points et la non-régression des 53 autres ; si SHIPS → étapes rapides VPS → créneau tour.
- 2 : l'humain tranche les tags lui-même (tableau /tmp/b5-tags-final.md + findings r5).
- 3 : sortir les tags non-LLR du lot : tags none: génériques assumés + suite à donner (contredit Q-B5-6 « raison précise »).
Sans réponse : rien ne bouge sur les tags ; gate de clôture en attente.
A: 1 (humain, 2026-12-12, via parent). Agent neuf : (a) capture ×6 + high_bounds:67 → llr_39_nfr.4 si la capture en
   mémoire est assertée, sinon raison exacte ; (b) Test_Platform_Classifies_The_Errno → llr_39_nfr.10. Puis UNE revue
   Terra neuve bornée (2 points + non-régression des 53 autres, diff 80da2360..HEAD). SHIPS → étapes rapides VPS →
   demande de créneau ; refus → parent.
