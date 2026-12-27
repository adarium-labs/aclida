# utf8-u5b — questions (ajout seul)

Format : `## Q-U5b-n — <date> — <agent> — <tâche>`, puis `A-U5b-n — <date> — humain|orchestrateur : <réponse> (source)`.

## Q-U5b-1 — 2026-12-15 — orchestrateur (fait soulevé par Astra ffb0372b, vérifié) — S1a, contrat Pre'Class des valeurs d'argument

Projet Aclida, lot U5b : passage de l'API publique des arguments, commandes, options, contexte, prérequis et validation
de `String_Type` à `UTF_8_String`. Le lot reprend aussi un report du lot U5a.

Décision humaine A-U5a-9 (2026-12-13) : la garde de longueur des valeurs d'argument reste un rejet interne en U5a, et
U5b pose sur les primitives `Add_Value_From_String` et `Add_Value_From_Ingress` le contrat
`Pre'Class => Length (Value) <= Argv_Limit`. Les appelants doivent alors le respecter, et la garde défensive disparaît.

Fait nouveau : `aclida-cli-ingress.ads:33-36` borne l'argv BRUT à `Argv_Limit` (715 827 861 octets). La réparation
UTF-8 remplace chaque octet invalide par U+FFFD (3 octets). Le texte `Value` peut donc atteindre 3 × `Argv_Limit`.
Exemple : un argument brut de 300 Mo d'octets invalides passe la borne de l'argv, mais devient 900 Mo de texte. Avec le
contrat tel que décidé, aucun appelant ne le prouve. Ces appelants sont root_command.adb:5454, 5631, 5747, 6000, 6051,
6076, 6272, 6274, plus les fournisseurs de valeurs et les défauts.

Déjà décidé, sans réouverture : l'API passe à `UTF_8_String` (ADR-0045) ; pas de code défensif ; pas de baseline de
preuve.

Options :
- (a) Garder la borne `Argv_Limit` sur le texte et faire contrôler chaque appelant avant le dispatch, avec un
  diagnostic ordinaire en cas de dépassement. Coût moyen-élevé : environ 8 sites dans root_command (unité du lot U5e,
  modifiée ici pour une raison qui n'est pas mécanique), nouveaux diagnostics et nouveaux tests. Comportement : un
  argument dont le texte réparé dépasse 715 Mo est rejeté plus tôt. Réversible.
- (b) Prendre pour borne du `Pre'Class` ce que l'ingress garantit déjà sur le texte réparé
  (`Aclida.Conversion.MAX_INPUT_LENGTH`, soit 3 × `Argv_Limit`). Les corps n'appellent alors plus de conversion qui
  triple la taille : avec `Value : UTF_8_String`, le texte est déjà bien formé. Les surcharges privées
  `*_Within_Limit` et leurs seams de test sont retirées. Aucun nouveau contrôle chez les appelants. Coût moyen,
  concentré sur la preuve des corps typés. Réversible. Si la preuve échoue, on retombe sur (c).
- (c) Ne pas poser de `Pre'Class` et garder le rejet interne d'U5a. Coût nul. La garde défensive reste, contraire à
  la règle « pas de code défensif ».

Recommandation de l'orchestrateur : (b), avec repli (c) si la preuve des corps échoue (constaté par `prove-diff` cli au
VPS). Sans réponse : S1a (primitives d'`Abstract_Argument`) attend ; les autres sous-lots avancent.

## Q-U5b-2 — 2026-12-15 — orchestrateur (consensus Astra ffb0372b) — S4, contrat public de Bounded_Failure_Text

Projet Aclida, lot U5b (même lot que Q-U5b-1). `Aclida.CLI.Context.Bounded_Failure_Text` (context.ads:216-224) coupe un
message d'échec trop long et y ajoute `" [truncated]"`. Sa postcondition publique promet aujourd'hui une longueur
EXACTE de `MAX_FAILURE_TEXT_LENGTH`. En UTF-8, couper au milieu d'un caractère multi-octet produit un texte invalide.
Il faut donc couper à la frontière du dernier caractère complet, ce qui peut laisser 1 à 3 octets libres. Exemple : un
message de « é » répétés (2 octets chacun), coupé à une limite impaire.

Déjà décidé : texte en `UTF_8_String` (ADR-0045).

Options :
- (a) Postcondition « longueur ≤ MAX, marqueur présent, préfixe = plus long préfixe UTF-8 complet ». Coût faible :
  contrat et tests à adapter. Réversible.
- (b) Garder la longueur exacte en complétant par des espaces. Ajoute des espaces parasites aux messages.

Recommandation : (a) (orchestrateur et Astra d'accord). C'est un changement de contrat public, d'où la question. Sans
réponse : S4 attend sur ce point ; les autres sous-lots avancent.

## Q-U5b-3 — 2026-12-15 — codeur S2 — périmètre de S2 trop large pour un seul passage
Projet Aclida, lot U5b, sous-lot S2 (options, prérequis, observation). Aucun code modifié à ce stade.

Constat mesuré (grep sur libs/, .adb et .ads) :
- Les `Make_*` de `command-options.ads` (Make_Option, Make_Flag, Make_Long_Option, Make_Multi_Option, Make_Negatable_Flag,
  Make_Version_Flag, Make_Help_Flag) : 23 fichiers, 324 lignes qui les citent.
- Les champs publics de `Extended_Option` (Long_Name, Description, Default_Value, Deprecated_Msg, Long_Aliases) : 67 fichiers, 560 lignes.
- `Stored_Value`, `Option_Values`, `.Values` : 32 fichiers, 149 lignes.
- Les primitives Get_Value, Add_Value, First_Text, Find_By_*, Matches_*, Add_Long_Alias, Set_Deprecated : 198 fichiers, 2 105 lignes.
- Au total, environ 221 fichiers de `libs/cli/src` et des tests/exemples.

Cause : sur le backend standard, `String_Type` est `Unbounded_String` (anystring, `strings/standard/string_types.ads:31`),
pas un sous-type de `String`. `UTF_8_String` (`aclida-utf_8.ads:115`) est un sous-type de `String`. Chaque signature
migrée oblige donc une conversion explicite à chaque site d'appel. Le changement n'est pas mécanique au sens de O-U5b-1.

Pourquoi je m'arrête : un seul passage, sans compilation intermédiaire ni gate VPS, ne peut pas tenir sur ~220 fichiers.
Un commit à moitié migré casserait le build.

Options :
- (a) Découper S2 en sous-lots, chacun compilable, testé et passé au gate VPS :
  S2a stockage interne de `Option_Values` (Text/Make, octets Raw inchangés, API publique inchangée) ;
  S2b `Make_*` et primitives publiques de `command-options.ads`, avec les appelants de la liste ci-dessus ;
  S2c `Extended_Option` (champs → privés + accesseurs) ;
  S2d `prerequisites.ads` (records → privés + constructeurs + accesseurs) ;
  S2e `context-observation` (vérification seule, 0 String_Type attendu).
  Recommandation : (a). Coût : plusieurs gates VPS au lieu d'un. Sans réponse : rien n'est modifié, S2 reste bloqué.
- (b) Garder S2 en un seul lot et accepter un passage sur plusieurs sessions avec commits intermédiaires non
  bouclés (le build serait cassé entre deux commits) : déconseillé.
- (c) Ne migrer que le stockage interne (variante a/S2a) et reporter les signatures publiques : moins conforme à la
  spécification du lot, qui demande l'API publique migrée.

Effet sans réponse : S2 reste bloqué, aucun commit de code n'est créé. Je n'ai pas commencé la migration.

A-U5b-3 — 2026-12-15 — orchestrateur (planification pure, Règle 7 : décidée sans question) : option (a) retenue,
S2 découpé en S2a (stockage interne `Option_Values`, API publique inchangée, octets `Raw` exacts), S2b (`Make_*` et
primitives publiques + appelants), S2c (`Extended_Option` → privé + accesseurs ; arbitrage à faire AVANT S2c :
`Short_Name` est un champ de ce record, gelé pour U5c), S2d (records de `prerequisites.ads` → privés), S2e
(`context-observation`, vérification). Précision sur O-U5b-1 : une conversion explicite au site d'appel
(`To_String_Type (…)`, `To_UTF_8 (…)`, `String'(…)`) EST une adaptation mécanique autorisée.

## Q-U5b-4 — 2026-12-15 — codeur S2a — précondition de bonne formation sur Make/Add_Value impose de modifier des appelants hors périmètre

Sous-lot S2a (stockage interne de `Option_Values`). Aucun code modifié : arrêt avant édition.

Constat (lecture seule) :
- Le composant texte passe en `Aclida.UTF_8_Storage.Stored_String`, dont l'invariant exige des octets UTF-8 bien
  formés. `Option_Values.Make (Value : String_Type; Octets : String)` accepte un `String_Type` sans invariant.
- Le contrat public actuel de `Make` est `Post => Text (Make'Result) = Value and then Raw (Make'Result) = Octets`.
  Pour une `Value` mal formée, `Stored_String` ne peut pas représenter le texte : ce contrat ne peut donc tenir que
  si `Make` reçoit une précondition `Aclida.UTF_8.Is_Well_Formed (To_UTF_8 (Value))`.
- Ajouter cette précondition à `Make` oblige `Add_Value` (public, `command-options.ads:474`) et `Make_Occurrence`
  (`command-options.ads:569`, appelé par `Record_Occurrence` de `aclida-cli-context.adb:340`) à la prouver. Leur
  `Value` vient d'un `String_Type` sans preuve de bonne formation ; la preuve remonte donc à l'appelant de
  `Record_Occurrence` (chaîne parser / ingress, plusieurs fichiers hors `command-options.ads`).
- Les autres voies (substitution `To_Well_Formed` dans le corps de `Make`) changent `Text` pour les valeurs mal formées
  et affaiblissent le contrat `Text (Make'Result) = Value` : écarté.

Options :
- (a) Précondition bonne formation sur `Make` et `Add_Value` ; `Make_Occurrence` et `Record_Occurrence` (et leurs
  appelants) reçoivent la même précondition ou une preuve de bonne formation de l'ingress. Périmètre : plusieurs
  fichiers src ; un passage de S2a devient S2a + sous-lot ingress.
- (b) Substitution `To_Well_Formed` dans `Make` : aucun appelant touché, mais `Text` ≠ `Value` pour une valeur mal
  formée (contrat affaibli, comportement modifié).
- (c) Garder `Text_Value` en `String_Type` pour S2a et reporter le passage à `Stored_String` après une décision
  sur la chaîne ingress.

Recommandation du codeur : (a), en précisant que la bonne formation est garantie à l'ingress (`Text` substitué par
`Aclida.UTF_8.Substitution.To_Well_Formed` avant `Append_Ingress`, cf. `aclida-cli-stored_string_vectors.adb:36-44`).
Le codeur ne peut pas prouver cette garantie depuis `String_Type` seul sans ce sous-lot.

Question : laquelle des options (a), (b), (c) retenir pour S2a ? Sans réponse : aucune modification de S2a, S2a reste
bloqué. Le fichier `workflow/utf8-u5b/notes.md` (modifié dans le worktree avant ce lot) n'est pas inclus dans ce commit.

A-U5b-4 — 2026-12-15 — orchestrateur : S2a n'existe plus. Le stockage et les signatures qui l'alimentent migrent ensemble,
car un stockage `Stored_String` derrière une API `String_Type` est impossible sans affaiblir `Make`. Consensus avec
Astra `ba8b658d`. Le choix de la frontière pour les valeurs issues du parsing passe à Q-U5b-5 (divergence).

## Q-U5b-5 — 2026-12-15 — orchestrateur (DIVERGENCE avec Astra ba8b658d) — chaîne des valeurs parsées

Projet Aclida, lot U5b. Le lot fait passer de `String_Type` à `UTF_8_String` l'API publique des arguments, des
commandes, des options, du contexte, des prérequis et de la validation. Le parsing (lexer, parser, AST) ne migre qu'au
lot suivant, U5c ; root_command migre en U5e.

Problème. Le texte d'une valeur d'option est bien formé à l'ingress : l'argv est réparé avec U+FFFD. Mais le lexer le
repasse en `String_Type` (parsing-lexer.adb:443-448) et le découpe (valeur attachée `--opt=é`). root_command le
transmet ensuite en `String_Type` :
`Mirror → Context.Record_Occurrence → Option_Values.Make_Occurrence → Make`
(root_command.adb:5557-5704, context.adb:355). Quand le stockage et `Make` passent à `UTF_8_String`, le type ne prouve
plus que chaque tranche est bien formée.
Exemple : `--name=é` donne la tranche `é`. Elle est bien formée, car on a coupé sur `=` (ASCII). Mais aucun contrat
ne le dit.
Mêmes sources pour `Add_Value_From_String` et `Add_Value_From_Ingress` d'`Abstract_Argument` (voir Q-U5b-1).

Déjà décidé : `Make`, `Text`, `Add_Value`, `Make_Occurrence` et `Record_Occurrence` passent à `UTF_8_String` ; le
stockage passe à `Stored_String` ; les octets bruts sont conservés. Pas de code défensif, pas d'Assume, pas de nouveau
finding de preuve.

Options :
- (a) Anticiper en U5b un fragment d'U5c : un pont privé dans root_command reprend le texte UTF-8 de l'argument
  d'origine et en extrait la tranche aux frontières de caractère, avec la preuve que la tranche est identique (avis
  d'Astra). Coût élevé et non mécanique, dans une unité d'U5e. U5b s'allonge. Réversible.
- (b) Reporter à U5c toute la chaîne des valeurs parsées : stockage et API de `Option_Values`, `Add_Value`,
  `Make_Occurrence`, `Record_Occurrence`, et les primitives d'entrée d'`Abstract_Argument` (sous-lot S1a avec
  Q-U5b-1). Le lexer et l'AST y rendront du texte typé, et la preuve de découpage rejoint les contrats du lexer
  qu'U5c doit déjà reprendre. U5b migre tout le côté déclaration : noms, descriptions, messages, records, validation,
  prérequis, commandes. Coût : U5b plus petit, U5c plus gros ; un îlot `String_Type` reste jusqu'à U5c. Le report de
  S1a déplace l'échéance de la décision humaine A-U5a-9 (contrat Pre'Class prévu « en U5b »). Réversible.
- (c) Ma première position, écartée par Astra avec des faits vérifiables : convertir au site d'appel par le pont U5a
  `Text_Seam.To_UTF_8_Text`, qui substitue. Le pont exige `Length ≤ Substitution.MAX_INPUT_LENGTH`
  (text_seam.ads:74-80). Le texte déjà réparé peut atteindre 3 × `Argv_Limit` et dépasser cette borne. Il faudrait
  donc une garde défensive ou une nouvelle chaîne de préconditions.

Recommandation de l'orchestrateur : (b). Astra ne tranche pas entre (a) et (b) et demande un arbitrage humain.
Sans réponse : S2b, S1a et le stockage d'`Option_Values` attendent. Les sous-lots côté déclaration avancent : S2d,
S3, S5, et S1b sans les primitives d'entrée.

A-U5b-1 — 2026-12-15 — humain (via parent) : (b). `Pre'Class` borné à 3 × `Argv_Limit`
(`Aclida.Conversion.MAX_INPUT_LENGTH`) ; surcharges `*_Within_Limit` et seams `*-ingress_access` retirées ; aucun
contrôle ajouté chez les appelants. Repli (c) seulement si `prove-diff` cli au VPS/tour échoue ; le repli ne demande
pas de nouvelle question, mais il doit être constaté et figurer au rapport.

A-U5b-2 — 2026-12-15 — humain (via parent) : (a). Post de `Bounded_Failure_Text` : « longueur ≤ MAX, marqueur
présent, préfixe = plus long préfixe UTF-8 complet ».

A-U5b-5 — 2026-12-15 — humain (via parent) : (a). Pont PRIVÉ dans root_command, en U5b. Il reprend le texte UTF-8 de
l'argument d'origine et en extrait la tranche aux frontières de caractère, avec la preuve que la tranche est identique
(piste Astra ba8b658d).
Conséquences :
- toute la chaîne des valeurs parsées migre en U5b : stockage et API d'`Option_Values`, `Add_Value`,
  `Make_Occurrence`, `Record_Occurrence` ;
- S1a reste en U5b avec A-U5b-1, et l'échéance de A-U5a-9 est tenue ;
- périmètre étendu à root_command (unité d'U5e) pour CE pont et les seuls sites d'appel qu'il alimente. Pas de
  migration de fond de root_command, pas d'API publique hors plan ; lexer et AST inchangés (U5c). Chaque fichier
  touché va dans report.md § Hors périmètre ;
- conception du pont : avis aveugle Astra high avant tout code ; preuve par `prove-diff` cli, crate entière, au VPS ;
  mêmes interdits (pas de code défensif, d'Assume, de budget, de baseline) ;
- si la preuve du pont échoue après une escalade complète, le rapporter au parent (fait nouveau → humain).

## Q-U5b-6 — 2026-12-15 — orchestrateur (faits établis par Astra 417faa72, vérifiés) — S2b, ce que le pont de tranches peut prouver

Projet Aclida, lot U5b. Le lot fait passer de `String_Type` à `UTF_8_String` la chaîne des valeurs d'option parsées.
A-U5b-5 a décidé un pont privé dans root_command : il reprend le texte UTF-8 de l'argument d'origine, en extrait la
tranche de la valeur aux frontières de caractère, « avec la preuve que la tranche est identique ».

Fait 1, qui limite ce que la preuve peut couvrir. Le pont prouve que sa tranche est une sous-chaîne exacte et bien
formée de l'argument d'origine. Exemple : `--name=é` donne la tranche `é` d'`--name=é`, prouvée. Le pont NE PEUT PAS
prouver que cette tranche égale la valeur rendue par le lexer et l'AST. La raison : `Assign_Locations` est en
`SPARK_Mode Off` (parsing-lexer.adb:599), et ni le lexer ni le parser ne relient valeur et position
(parsing-parser.ads:312). Ces unités sont exclues du lot (U5c). Il existe un précédent humain, la décision A12 du lot
U3 (2026-12-06) : pour les octets bruts, `Native_Value` (root_command.adb:150-175) pose ce lien en précondition, testé
par 8 tests nommés, non prouvé.

Fait 2. Les fournisseurs de valeurs (`Value_Providers`, value_providers.ads:146-157) rendent un `String_Type` sans
garantie de bonne formation ni borne de longueur. Ils sont stockés tels quels (value_providers.adb:45, puis
root_command.adb:6467). Le pont ne s'y applique pas : ces valeurs n'ont pas d'argument d'origine.

Déjà décidé : A-U5b-1, A-U5b-5 ; pas de code défensif, pas d'Assume, aucun nouveau finding de preuve ; lexer et AST
inchangés.

Question 1, lien entre la tranche et la valeur de l'AST :
- (a) Suivre le précédent A12 : la tranche typée est prouvée (sous-chaîne exacte, bien formée). Son égalité avec la
  valeur de l'AST est une précondition du pont, tenue par des tests nommés (`--clé=é`, `-o=`, `-o é`, délimiteur
  multi-octet avec champs vides, raccourci qui décale les indices, octets invalides → U+FFFD). La valeur transmise en
  aval est la tranche typée. Coût ~4 j (estimation Astra). La preuve complète du lien se fera en U5c avec les contrats
  du lexer.
- (b) Prouver aussi le lien en U5b, avec des contrats de position dans le lexer et le parser. Cela touche des unités
  d'U5c exclues par A-U5b-5. Coût élevé (plusieurs jours de preuve sur le lexer), recoupe U5c.

Recommandation : (a). Sans réponse, le cœur du pont (unité `Value_Slices` : coupe aux frontières, conversion
caractère → octet, tests, preuve) avance, car il sert dans les deux cas. Le branchement sur l'AST attend.

Question 2, valeurs des fournisseurs :
- (a) Traiter les fournisseurs comme une source d'entrée externe au point de liaison (root_command, avant
  `Bind_Source_Elements`). Le texte est réparé (U+FFFD) comme à l'ingress de l'argv ; une valeur trop longue est
  rejetée par un diagnostic ordinaire. C'est une validation d'entrée atteignable, pas une garde défensive. L'API
  publique des fournisseurs est inchangée. Coût ~0,5 j.
- (b) Changer dès U5b le contrat public des fournisseurs : éléments `UTF_8_String` bornés. API publique hors plan,
  prévue en U5e. Coût ~1 j, plus les exemples.

Recommandation : (a). Astra signale le point sans trancher. Sans réponse, la liaison des fournisseurs attend ; le
reste avance.

A-U5b-6.1 — 2026-12-15 — humain (via parent) : (a), selon le précédent A12. La tranche typée est prouvée (sous-chaîne
exacte, bien formée). Son égalité avec la valeur de l'AST est une précondition du pont, tenue par les tests nommés
listés. C'est la tranche qui est transmise en aval. La preuve complète du lien est faite en U5c : à inscrire au
backlog de report.md pour U5c.

A-U5b-6.2 — 2026-12-15 — humain (via parent) : (a). Les fournisseurs sont traités comme une entrée externe au point de
liaison dans root_command : réparation U+FFFD, valeur trop longue → diagnostic ordinaire. L'API publique des
fournisseurs est inchangée. Tout nouveau msgid .pot est donné verbatim dans report.md, et le pot est régénéré au
gate.

## Q-U5b-7 — 2026-12-16 — codeur S2d-fix — preuve de l'égalité des prérequis : 2 checks medium restants (step limit) sur le VPS, une seule piste exige un changement d'API publique

Contexte. Commits : `b1f6df83` (lemmes fantômes `Aclida.CLI.Prerequisites.Equivalence`, passés comme `Eq_Reflexive`,
`Eq_Symmetric`, `Eq_Transitive` à l'instance `Aclida.CLI.Prerequisites.Vectors`) et `9dceb773` (mise en forme). Build dev et release
RC 0, `test-cli` RC 0 (3162 réussis, 0 échec, 0 erreur inattendue) sur le VPS. La gate
VPS à `b1f6df83` (sans le reformatage `9dceb773`) : `e2e` RC 0, `prove` RC 0, `prove-diff-common` et `prove-diff-style` RC 0.

Résultat VPS à `b1f6df83` (`prove-diff-cli`, RC 1) : 5 NEW → 2 NEW. Les 3 `medium` du formal vector (`Container_Aggregates`,
`Append`, `Get`) ont disparu. Les 2 restants :
  + spark-containers-parameter_checks.ads:99:50 | postcondition might fail, cannot prove Predicate_Name_Of (Left) = Predicate_Name_Of (Right),
    in instantiation at spark-containers-functional-vectors.ads:389, … aclida-cli-prerequisites-vectors.ads:29
    [provers reached step limit before completing the proof]
  + spark-containers-parameter_checks.ads:99:50 | in inlined expression function body at aclida-cli-prerequisites.ads:133
    [step limit] — ligne 133 = `and then Predicate_Name_Of (Left) = Predicate_Name_Of (Right)` de `Prerequisites_Equal`, branche `Custom_Predicate`.
Le lemme binaire `Eq_Reflexive (X, Y)` de `Equivalence_Checks_Eq` (Pre `X = Y`, Post `Eq (X, Y)`) est généré par SPARK.Containers.Parameter_Checks ;
`Equivalent_Elements` des vecteurs fonctionnels est `"="`, donc le but est identique à la précondition, mais le prouveur atteint sa limite
de pas en dépliant `Prerequisites_Equal` (dont la branche Custom_Predicate dépend du discriminant `Right.Kind`).

Ce qui est établi. Les checks ne sont pas des contre-exemples : la raison est « step limit ». Localement (GNAT/gnatprove 16.x, prove.sh
cli --clean après style) le crate passe à 112 findings, tous dans la baseline, sans NEW : ce run ne reproduit donc pas le VPS, la
chaîne d'outils diffère (le VPS est la référence de la gate).

Pistes essayées ou évaluées :
  (1) faite : lemmes fantômes avec corps découpés par `Kind` (Equivalence.adb) : les 3 lemmes unaires sont prouvés localement (29/32/32 checks).
  (2) à faire : isoler la branche Custom_Predicate dans une fonction à précondition `Left.Kind = Custom_Predicate and Right.Kind = Custom_Predicate`,
      pour réduire le contexte du prouveur. Cette fonction doit être visible depuis l'expression publique `"="` : elle devrait donc être
      DÉCLARÉE DANS LA PARTIE PUBLIQUE d'Aclida.CLI.Prerequisites, ce qui ajoute un sous-programme public (API nouvelle, interdite sans accord).
  (3) rejetée : `--steps`, `Proof_Switches`, `pragma Assume`, exemptions — interdits.
  (4) rejetée : instance dans la partie privée du parent (retire le nom public `Prerequisites.Vectors`) — changement d'API.

Question. Acceptez-vous (2) — une fonction publique supplémentaire `Aclida.CLI.Prerequisites.Custom_Predicates_Equal` (ou un nom
choisi par vous) dans la partie publique, sans autre changement public — ? Sinon, quelle alternative : (a) garder les 2 checks NEW et
ajouter une entrée `prove-baseline` (décision humaine, interdite à l'agent sans votre accord) ; (b) accepter une API publique différente ;
(c) autre. Sans réponse, le lot S2d reste à `b1f6df83`/`9dceb773` avec 2 NEW ; rien d'autre n'est bloqué.

Écart d'API à trancher (ajouté après revue). Le commit `b1f6df83` ajoute une unité enfant PUBLIQUE `Aclida.CLI.Prerequisites.Equivalence`
(spec `aclida-cli-prerequisites-equivalence.ads`, lemmes fantômes seulement). Elle n'est pas dans la surface de 155906d9. Tenter de la rendre
`private package` échoue en build : l'enfant public `Prerequisites.Vectors` ne peut pas la `with`. Les options sont : (i) déclarer les lemmes
en sous-programmes séparés (`is separate`) dans le corps de `Aclida.CLI.Prerequisites` (retouche de `aclida-cli-prerequisites.adb`, sans nouvelle
unité publique) ; (ii) garder l'unité publique et l'acter ; (iii) autre. Recommandation : (i), à valider avant toute nouvelle gate VPS.

A-U5b-7 — 2026-12-16 — orchestrateur (pas une question humaine à ce stade, Règle 7 : « je n'ai pas fini la preuve »
n'est pas un choix) :
- (1) Pas de helper public `Custom_Predicates_Equal`. Le livrable n'ajoute aucune API publique non décidée.
- (2) L'unité enfant PUBLIQUE `Aclida.CLI.Prerequisites.Equivalence` ne reste pas en l'état : lemmes privés (`is
  separate`, partie privée ou corps).
Escalade : 2 échecs de gate du codeur Haiku sur S2d → codeur Sonnet 5.5 neuf. Il est libre de la technique de preuve
(lemmes privés, égalité restructurée, instance avec l'égalité prédéfinie si aucun client n'a besoin de l'égalité
métier). S'il conclut à un changement d'API publique inévitable, il pose une question avec les faits mesurés au VPS.

## Q-U5b-8 — 2026-12-16 — codeur S2b-1 fix — F3 (Lemma_Back_Covered) : preuve bloquée au step limit après retrait de la branche `Assert (False)`

Contexte. Revue Terra r1 sur `Aclida.CLI.Value_Slices` (commit de référence `36b4bf09`). Trois findings à corriger.

Ce qui est fait et prouvé localement (`gmake prove-unit UNIT=libs/cli/src/aclida-cli-value_slices.adb` : 0 finding, RC 0) :
  F1 — `Scalar_Slice` : Post de contenu ajoutée (`aclida-cli-value_slices.ads`, bloc `(if Octets_Before (S, Before) < Octets_Before (S, Through) then Scalar_Slice'Result = S (Octets_Before (S, Before) + 1 .. Octets_Before (S, Through)))`).
  F2 — `Octets_Before_Scalars` : Post d'égalité exacte `Octets_Before_Scalars'Result = Aclida.OS_Ingress_Decoding.Octets_Before (S, Scalars)` (`aclida-cli-value_slices.ads`). Implémentation inchangée (le corps renvoyait déjà cette valeur).
  Build dev `alr build -- -j2` sous flock : RC 0.

Ce qui bloque (F3). Dans `aclida-cli-value_slices-lemmas.ads`, la Pre de `Lemma_Back_Covered` reçoit `Back <= Position` (F3), et le corps de `aclida-cli-value_slices-lemmas.adb` perd la branche `if Position < Back ... pragma Assert (False)`. Pour le faire passer, les appels de `Lemma_Covered` ont été gardés par `Position >= k` (et `Low + Position >= 1` pour k = 1), avec une branche `Lemma_Straddle` quand `Position < k` (contradiction avec la frontière Low). Résultat, `gmake prove-unit UNIT=libs/cli/src/aclida-cli-value_slices-lemmas.adb` : RC 2, 3 checks unproved, tous « provers reached step limit » :
  + aclida-cli-value_slices-lemmas.ads:116:21 — overflow sur `Low + Position` (conjoint `Low + Position >= Back` que j'ai ajouté après un premier essai : 5 unproved sans lui, dont 129:51 borne basse de `Low + Position - Back` dans le corps)
  + aclida-cli-value_slices-lemmas.ads:117:17 — precondition might fail à l'appel
  + aclida-cli-value_slices-lemmas.ads:117:54 — overflow sur `Low + Position - Back` dans `Sequence_Width_At`
Avant mes changements (commit `a73f6634`, avec la branche `Assert (False)`), l'unité lemmes était à 0 finding.

Ce qui est établi. Ce ne sont pas des contre-exemples : la preuve est présente mais dépasse la limite de pas des prouveurs. La branche `Position < Back` servait de découpage de cas qui aidait le prouveur ; la retirer sans autre lemme fait exploser le contexte (Pre avec `Sequence_Width_At` déplié).

Pistes évaluées, non tentées car elles changent la structure hors F3 :
  (1) isoler l'arithmétique des décalages dans un lemme fantôme privé (`Lemma_Offset_Bounds`, Post `Low + Position - Back >= Low` et `Low + Position < High`) appelé avant chaque `Lemma_Back_Covered` ;
  (2) remplacer la Pre `Sequence_Width_At (S, Low + Position - Back) > Back` par une forme qui prend `Offset` en paramètre séparé ;
  (3) garder le découpage `if Position < Back` (preuve connue à 0 finding) et ne pas supprimer le `Assert (False)`, ce qui contredit F3.
  Interdits et non utilisés : `--steps`, `Proof_Switches`, `pragma Assume`, exemptions, baseline.

Question. Quelle option : (1), (2), ou (3) avec une dérogation explicite à F3 ? Recommandation de l'agent codeur : (1), qui tient F3 à la lettre (pas d'`Assert (False)`, Pre `Back <= Position`) et n'ajoute aucun sous-programme public. Sans réponse, rien n'est commité pour S2b-1 : le diff reste non commité dans le worktree (F1, F2 prouvés ; F3 à 3 unproved), la gate VPS n'est pas lancée (elle échouerait à `prove`).

Fichiers touchés (non commités) : `libs/cli/src/aclida-cli-value_slices.ads`, `libs/cli/src/aclida-cli-value_slices-lemmas.ads`, `libs/cli/src/aclida-cli-value_slices-lemmas.adb`.

A-U5b-8 — 2026-12-16 — orchestrateur (protocole de revue : seuls P0/P1 bloquent) : option (3). F3 est un P3, non
bloquant. La revue Terra r1 a établi que la branche `Assert (False)` est fantôme : `Lemma_Back_Covered` est `Ghost`,
avec la politique `Ghost => Ignore` dans la spec et le corps. Elle n'a donc aucun effet à l'exécution et n'entre pas
dans la couverture. C'est le cas que le parent juge acceptable sans question humaine.
Les lemmes reviennent à leur état prouvé d'e3d196a6. F1 et F2 sont gardés. F3 n'est pas appliqué et figure au rapport
comme P3 refusé, avec la cause : step limit quand la précondition est renforcée.

## Q-U5b-9 — 2026-12-16 — codeur S2b-2 fix — F1 : les valeurs implicites ne peuvent pas passer en UTF-8 dans ce sous-lot sans une migration de six paquets types-constrained et un lemme nouveau

Contexte. Le finding F1 (Terra r1, DO NOT SHIP) demande que `Get_Implicit_Value` retourne un `UTF_8_String` sans conversion
non prouvée `String_Type` → UTF-8, et que `Lexed_Text` ne contienne plus `Text_Seam.To_UTF_8_Text` pour le flux des
implicites. J'ai vérifié la faisabilité. Ce n'est pas un changement mécanique dans ce sous-lot. Je ne l'ai pas commencé.

Faits mesurés (worktree utf8-u5b, HEAD 0e28464e, avant ce fix) :
1. Aucun lemme ASCII → bien formé n'existe. `libs/common/src/aclida-utf_8.ads` (140 lignes) ne fournit que `Octet_At`,
   `Is_Covered`, `Is_Well_Formed`, le sous-type `UTF_8_String` (prédicat dynamique, l.115) et un lemme d'append (l.132).
   Il faudrait un lemme privé neuf (chaîne dont tous les octets < 128 ⇒ `Is_Well_Formed`), preuve par boucle.
2. Les images d'implicites viennent de `Display_Image` des six paquets `types-constrained-{integers,modular,floats,
   fixed_point,enumerations,strings}`. Ils renvoient `String_Type` (ex. `floats.adb:45`, `fixed_point.adb:182`), et la même
   fonction sert aux bornes de l'aide (`floats.adb:605`, `:1633`). Il faudrait donc des variantes UTF-8 en plus, pas un remplacement.
3. Stockage et setter : `Set_Optional_Value` (`arguments.adb:501`) prend `String_Type_Vectors`, `Implicit_Values` est en
   `String_Type_Vectors.Vector` (`arguments.ads:1741`), et `Get_Implicit_Value_As_String` (`arguments.adb:529`) doit rester `String_Type`
   pour la sérialisation (`command-serialization.adb:1384`).
4. Fabriques des chaînes contraintes : `Implicit_Value : String_Type` (`types-constrained-strings.ads`, 22 occurrences).
   Il faudrait `UTF_8_String`, ce qui est prévu par le brief mais touche l'API publique des chaînes contraintes.
5. Périmètre estimé : environ 18 fichiers `src` (arguments.ads/adb, command.ads/adb, root_command.adb, serialization.adb,
   six paquets types × ads/adb), 12 fichiers de tests, 13 exemples. Chaque cycle build + tests coûte environ 7 min,
   et chaque paquet `types` est en SPARK : un lemme ou une variante prouvée peut retomber au step limit (cf. Q-U5b-7, Q-U5b-8).

Fait annexe pour F2 : le contexte public n'expose pas le brut des champs multiples. `Get_Option_Chain` renvoie des
`String_Type` (le texte seul), `Option_Result` ne porte qu'une valeur. Le test du délimiteur (champs vides) lit donc le
texte des trois champs dans le contexte, et le brut des champs est vérifié sur le handle (test existant). Le brut des
champs 2+ dans le contexte demanderait un accesseur public nouveau.

Ce qui est fait dans ce fix : F3 (type seul de `Consistent_Occurrence`), F2 texte et brut lus dans le contexte pour les cas
d'un seul champ, raccourci qui décale argv, délimiteur multi-octet (texte seul dans le contexte). Build lib et tests verts
(3178 réussis, 0 échec, 0 erreur).

Question. Pour F1, quelle voie retenir ?
(A) Faire F1 dans ce lot : lemme privé ASCII + variantes UTF-8 des six paquets types + migration des stockages et
    fabriques + ~43 fichiers d'appelants. Le VPS risque le step limit sur les nouveaux lemmes.
(B) Sortir F1 dans un sous-lot dédié S2b-3, après ce commit, avec ce périmètre mesuré. Ce commit reste DO NOT SHIP sur F1.
(C) Garder le pont String_Type → UTF-8 à l'arrivée des implicites, documenté comme transitoire (exception à A-U5b-6.2).
    C'est une dérogation à la consigne du brief : il faut votre accord explicite.
Recommandation : (B). Le brief dit « s'arrêter si la preuve échoue » ; le coût mesuré justifie un sous-lot isolé.

A-U5b-9 — 2026-12-16 — orchestrateur (planification pure, Règle 7) : (B). F1 devient le sous-lot S2b-3 : migration
UTF-8 de la chaîne des valeurs implicites. Elle couvre les fabriques `Implicit_Value` des types contraints, le
stockage et le setter dans Arguments, et `Get_Implicit_Value`. Les images UTF-8 sont produites sans conversion non
prouvée : lemme privé ASCII ⇒ bien formé, ou représentations UTF-8 de U5a. Le pont `Text_Seam` disparaît de
`Lexed_Text` pour les implicites. S2b-2 et S2b-3 sont relus ensemble : la revue r2 porte sur les deux, et F1 reste
ouvert jusque-là. (C) est écarté.
Le brut des champs 2+ absent de l'API publique du contexte (`Get_Option_Chain`) est noté pour S4 (migration de
Context), sans accesseur nouveau.

## Q-U5b-10 — 2026-12-17 — orchestrateur (cadre parent ; revue Terra 4384737d : « conforme ») — politique d'assertions locale de Value_Slices

Projet Aclida, lot U5b : migration UTF-8 de l'API des arguments, commandes, options, contexte, prérequis et validation.
Le sous-lot S1a-3 corrige une erreur d'exécution possible, exigence AoRTE (décision O-U5b-9). L'unité privée
`Aclida.CLI.Value_Slices` découpe les textes UTF-8 réparés. Elle accepte désormais jusqu'à
`Aclida.Conversion.MAX_INPUT_LENGTH` octets, grâce à un parcours privé prouvé. Ses postconditions décrivent le
résultat au moyen d'un modèle fantôme récursif, `Boundary_After` : l'octet qui suit N caractères.

Fait. Le commit bccbf2a6 ajoute dans cette unité des politiques d'assertions locales :
- spec : `pragma Assertion_Policy (Ghost => Ignore, Post => Ignore)` (value_slices.ads:41) ;
- corps : `(Ghost => Ignore, Loop_Invariant => Ignore)` (value_slices.adb:13) ;
- lemmes : `Ghost => Ignore`, plus `Assert => Ignore` dans le corps des lemmes.
Le crate libs/cli est compilé avec `-gnata` (aclida_cli.gpr:59-62). Ces pragmas retirent donc, dans cette unité, la
VÉRIFICATION À L'EXÉCUTION des postconditions et des invariants de boucle. Ces contrats sont non fantômes pour `Cut`,
`Scalar_Slice` et `Octets_Before_Scalars`.
Rien ne change pour la preuve : GNATprove les prouve tous (0 non prouvé, revue Terra). Les préconditions restent
contrôlées à l'exécution.
Raison technique : une postcondition qui nomme une entité fantôme ignorée doit elle-même être ignorée (règle de
cohérence des politiques). Garder `Ghost => Check` évaluerait le modèle récursif à chaque appel, en O(n) par
évaluation et O(n²) dans les invariants de boucle. Ce coût n'a pas été mesuré.
Précédent : `libs/common/src/aclida-os_ingress_decoding.ads:44` porte le même pragma (commit ef4d840e, lot U3). Aucune
décision humaine ne le couvre. L'ADR-0046 (décision Q-B5-5) ne traite que des sources de libs/common.

Déjà décidé, sans réouverture : la correction AoRTE elle-même (O-U5b-9) ; pas d'Assume/Annotate ; pas de baseline.

Options :
- (a) Accepter la politique locale, sur le modèle d'os_ingress_decoding. Les contrats sont prouvés, non vérifiés à
  l'exécution ; la vérification à l'exécution reste active dans le reste de libs/cli. Coût nul, réversible.
  L'écart est consigné au rapport, et proposé pour l'ADR-0046 ou un ADR qui l'amende au lot U7.
- (b) Exécuter aussi ces contrats : `Ghost => Check`, plus aucun `Ignore` local. Le coût d'exécution n'est pas mesuré :
  O(n²) dans les boucles de découpage, sur des arguments qui peuvent atteindre ~2 Go. Ajouter d'abord une mesure,
  environ 0,5 j, et peut-être des tests de temps rouges comme au lot B5.
- (c) Réécrire les postconditions sans le modèle fantôme, avec des expressions non fantômes linéaires, pour garder
  `Post => Check`. Il faut re-prouver l'unité ; coût d'environ 1 à 2 j, au risque d'atteindre la limite de preuve
  (déjà vue en Q-U5b-7 et Q-U5b-8).

Recommandation de l'orchestrateur : (a), cohérente avec le choix humain de Q-B5-5 (contrats prouvés non vérifiés à
l'exécution quand leur coût est quadratique) et avec le précédent d'os_ingress_decoding. La revue Terra juge (a)
conforme. Sans réponse : le gate de S1a-3 se termine, rien n'est fusionné ; les sous-lots suivants avancent, et seul
ce point reste ouvert jusqu'à la clôture.

## Q-U5b-11 — 2026-12-17 — codeur S2c — O-U5b-10 appliqué : forme imbriquée des textes et 71 vérifications de preuve nouvelles sur command-options.adb

Contexte : O-U5b-10 est appliqué dans `libs/cli/src/aclida-cli-command-options.ads/.adb` (build debug et release OK, 3175 tests verts). `Extended_Option` reste un record public ; `Short_Name` et `Get_Short` sont inchangés ; les quatre textes et les deux collections d'alias sont dans un composant `Texts` de type privé, lu par des accesseurs `UTF_8_String`.

Deux points demandent une décision.

1. Forme du type privé. Le type est déclaré dans un paquet imbriqué `Option_Text` de la partie visible (même motif que `Option_Values.Stored_Value`), et non dans la partie privée du paquet. Raison : avec un type privé défini dans la partie privée, les instances `Extended_Option_Vectors` et `Recorded_Option_Vectors` (partie visible, command-options.ads:505 et :547) échouent avec « premature use of type with private component ». Extended_Option reste public. Faut-il ratifier cette forme ?

2. Preuve. `gmake prove-unit UNIT=libs/cli/src/aclida-cli-command-options.adb` rend 77 vérifications non prouvées, dont 71 hors baseline (baseline : 6 pour cette unité). Causes observées : les accesseurs de texte sont maintenant des fonctions à corps (GNATprove ne les développe pas), donc les prédicats `Recorded_Option` / `Is_Recorded` (via `First_Text = ""`) et les préconditions `Element` ne se prouvent plus ; l'instance `Value_Vectors` et les `Stored_String_Vectors` ajoutent des limites de pas (« provers reached step limit »). Le verdict prove-diff cli n'a pas pu être obtenu : le VPS paseo-agents a son disque plein (`/` 100 %, 0 Go libres), donc le gate n'a pas été lancé.

Options :
(a) ratifier la forme, ouvrir un lot de preuve dédié aux 71 vérifications, et ne mettre à jour la baseline qu'à la clôture du lot (recommandé, selon la règle « mise à jour de baseline en commit dédié ») ;
(b) revenir à `Extended_Option` avec un composant privé défini en partie privée, comme `Prerequisite_Definition` (S2d) : cela casse les accès publics aux composants de texte et `Short_Name` avec eux, donc contraire à O-U5b-10 ;
(c) garder des accesseurs de texte transparents pour GNATprove (fonctions-expression visibles) : impossible tant que le texte est privé.

Autres écarts, mécaniques et listés :
- `Value_Vector` (Get_Option_Chain) : les éléments deviennent `Option_Values.Stored_Value` (texte via `Opt.Option_Values.Text`), et non plus `String_Type`.
- `Short_Aliases` garde ses éléments `String_Type` d'un octet (pas de changement de sémantique).
- `Context` : les paramètres `Name`/`Long` des fonctions qui passent aux options passent en `UTF_8_String` (adaptation mécanique imposée, O-U5b-1). Les champs `Value_Text` restent `String_Type`.
- `root_command.adb` : cinq sites adaptés via `Text_Seam.To_UTF_8_Text` (pas de migration de fond).
- Tests : adaptations mécaniques (littéraux, `Option_Values.Text`) ; aucun test ajouté ; aucun `--@covers` modifié.
- Exemples : aucun n'est modifié (ils n'utilisent que `Local_Priority`).

LLR qui citent une signature changée (aucune édition, `requirements/` non touché) : `requirements/llr/llr_8_parse.yaml`, `llr_10_constrained_strings.yaml`, `llr_13_help_topics.yaml`, `llr_21_command_ir_json_dump.yaml`, et `requirements/backlog/llr/llr_4_handler_captured_arg_access_backlog.yaml`.

Réponse attendue : (a), (b) ou (c), et la forme Option_Text (ratifiée ou non).

A-U5b-11 — 2026-12-17 — orchestrateur :
- (1) Forme : le paquet imbriqué visible `Option_Text`, dont le type est privé et défini dans sa partie privée, est
  RATIFIÉ. C'est une conséquence des règles de gel d'Ada (instanciations de vecteurs sur `Extended_Option`), sur le
  modèle d'`Option_Values`. Aucun texte n'est visible, donc A9 et O-U5b-10 sont tenus.
- (2) Régression de preuve : (a) est REFUSÉ. Une mise à jour de baseline relève de l'humain, et une régression de
  71 checks n'est pas acceptable. La correction est demandée dans ce sous-lot : chaque accesseur garde sa déclaration
  visible et reçoit sa complétion comme FONCTION-EXPRESSION dans la partie privée d'`Option_Text`. C'est la forme de
  `Prerequisites_Equal` en S2d (d15886f6). GNATprove voit alors la structure. Les Post nécessaires sont
  ajoutées : longueurs des vecteurs, `'First = 1`, et lien entre `Has_Long` et `Get_Long`. Les prédicats
  `Is_Recorded` / `First_Text` et les préconditions `Element` doivent revenir à la baseline. Les step limits de
  l'instance `Value_Vectors` se traitent par des égalités plates (leçon de S2d).

## Q-U5b-12 — 2026-12-17 — codeur S2c fix — preuve de command-options : 1 vérification nouvelle restante (débordement sur Name'First + 2 dans Matches_Negated)

Contexte : commit 2364b695 (refactor(cli): prove option text accessors as expression functions). Build debug et release OK ; suite AUnit 3175/3175 verte. Les accesseurs de texte sont des fonctions-expression complétées dans les parties privées de `Option_Values`, `Option_Text` et `Command.Options`, comme décidé en A-U5b-11. `Extended_Options_Equal` est une conjonction plate. `Matches_Negated` compare des `String` repliés, sans découpe UTF-8 contrôlée.

État de `gmake prove-unit UNIT=libs/cli/src/aclida-cli-command-options.adb` : 77 vérifications non prouvées avant, 7 après. Les 6 de la baseline sont inchangées (2 « should mention Options », 4 « loop should mention Result »). Il reste 1 nouvelle : `aclida-cli-command-options.adb:339` (avant format), « overflow check might fail, cannot prove upper bound for Name'First + 2 », prouveurs à la limite de pas. Cinq tentatives de preuve ont été faites après les changements (prouvées sur la forme du fichier avant `gmake format`).

Pistes essayées, sans succès ou bloquées :
- Concaténation `"no-" & Simple_Lower (X)` : borne de la concaténation non prouvée (low) ; le lemme `Aclida.UTF_8.Lemma_Concatenation` est fantôme et son appel depuis du code exécutable exige une `pragma Assertion_Policy (Ghost => Ignore)` (interdite, Q-U5b-10 ouverte).
- Découpe `Name (Name'First + 3 ..)` : prédicat UTF-8 sur la tranche (`Cut` exige `Boundary`, donc un lemme de frontière ASCII absent de la bibliothèque).
- Tranche d'une constante `Folded` : borne de tranche non prouvée.
- Forme retenue : `Simple_Lower (Name (Name'First .. Name'First + 2)) /= "no-"`, puis reste en `String`. Seule la borne `Name'First + 2` reste en échec.

Options :
(a) Accepter ce commit en l'état : 1 vérification nouvelle, consignée au message de commit. Le verdict prove-diff reste rouge jusqu'à la clôture ; la baseline n'est pas touchée.
(b) Autoriser un essai ciblé : reformuler la garde `Name'Length <= 3` en tête et remplacer `Name'First + 2` par une borne relative prouvable, ou ajouter une précondition privée de `Matches_Negated` (sans API publique nouvelle). Je peux le faire au prochain tour, avec 5 nouvelles tentatives au maximum.
(c) Ajouter un lemme privé de borne d'index, dans une unité privée de libs/cli. Coût estimé : plusieurs jours de preuve.

Recommandation du codeur : (b), puis (a) si (b) échoue. Pas de pragma d'assertion ni d'Assume dans ce cas. La réponse à Q-U5b-10 reste nécessaire avant tout lemme fantôme appelé depuis du code exécutable (option c).

A-U5b-12 — 2026-12-17 — orchestrateur : (b) par court-circuit sur la longueur.
- La garde `Name'Length > 3` (strict, comme avant eae3d213 : `Length (Name) > 3`) passe en tête de la même condition que la découpe du préfixe. Ce n'est pas une garde défensive : un nom de trois octets ou moins n'a pas de nom long après son préfixe.
- Résultat : `gmake prove-unit` sur command-options.adb rend exactement les 6 lignes de la baseline (le débordement `Name'First + 2` disparaît ; le step limit sur l'alias est réglé par une borne `Option_Text.Long_Alias_Count (Opt.Texts)`). 77 → 6 ; aucun nouveau.
- Test `Test_Matches_Negated_Exact_Values` (valeurs exactes : "no-x", "NO-X", "no-", "no", "nox", "x", "no-xx", "no-" & é (UTF-8), alias vide avec "no-"). Suite AUnit : 3176/3176.
- Commit ee2a831b (code + test). Pas de lemme, pas de pragma, pas de gate VPS.

## Q-U5b-13 — 2026-12-17 — codeur S2c fix r2 — F1 écarté (pas de régression de sémantique) ; F2 : la conversion de Mirror ne peut pas tomber sans changer le stockage ou borner les noms

F1 (revue Terra r1, `Matches_*` en `Simple_Lower`). Pas de régression, vérifiée par lecture :
- Le `Simple_To_Lower` d'anystrings (backend standard, `anystring/src/strings/standard/string_types.ads:353-365`, dépôt à c5ca8f6, en place depuis le 2026-12-06) garde la longueur : « Length is the byte length ... A code point whose simple lower-case form has a different UTF-8 length is kept unchanged ». U+0130 reste U+0130. Le post-condition `Length (Simple_To_Lower'Result) = Length (Source)` le dit aussi.
- `Simple_Lower` d'anystrings (`anystrings_utf_8_case.adb:189`) et celui de common (`aclida-utf_8-case_mapping.adb:221-225`) gardent le mapping seulement si la taille UTF-8 ne change pas. Les tables `Simple_Lower_Table` sont générées par le même outil et contiennent les mêmes paires (0130→0069, 1E9E→00DF, 212A→006B).
- Donc `Equal_Case_Insensitive` et la version d'avant donnent le même résultat. Dans l'exemple de la revue, « İx » n'est pas apparié par « ix » (ni avant ni après) ; il est apparié par « İX ».
- Le test `Test_Matches_Length_Changing_Case` (commit 107060b0) fixe ces valeurs exactes : Matches_Long, Matches_Negated, Matches_Any sur « İx ». 3177/3177 OK. Pas de changement de code.

F2 (root_command.adb:5656 `Mirror`, :6002 `Remove_Option_Entries`). Le blocage est réel :
- `Mirror` passe `Long : String_Type` (`Args.Get_Name`, non borné) à `Context.Record_Occurrence`, qui prend `UTF_8_String` et le stocke dans `Recorded_Option` via `Opt.Make_Occurrence` (`aclida-cli-context.adb:340-371`). Le stockage des options enregistrées est UTF-8. Retirer la conversion sans toucher au stockage demande `String_Type -> UTF-8`, le sens qui n'est pas sûr (borne MAX_INPUT_LENGTH non prouvée). Une surcharge privée ne change pas le stockage.
- `Remove_Option_Entries` (`aclida-cli-context.adb:373-396`) ne fait qu'une comparaison : `Opt.Get_Long (Candidate) = Long`. Il peut passer en `String_Type` avec `To_String_Type (Opt.Get_Long (Candidate)) = Long` (sens UTF-8 -> String_Type, sûr). Je ne l'ai pas fait : il change la signature publique de `Context.Remove_Option_Entries` et ses appelants de test (`aclida_execution_context_narrow_tests.adb:677, 860`). Ton accord suffit, je le fais au prochain tour.

Options pour `Mirror` (le nom long vient d'`Args.Get_Name`) :
(a) Le nom long de chaque `Opt.Recorded_Option` reste UTF-8, et `Mirror` reçoit le nom UTF-8 depuis l'option déclarée (`Extended_Option`, stockage borné) au lieu de `Args.Get_Name`. Pas de conversion sur un nom non borné. Coût : établir la correspondance argument -> option dans le binder de `Sync_AST_To_Handles`. Je recommande (a) si la correspondance existe déjà ; je ne l'ai pas vérifiée.
(b) Borner les noms déclarés : précondition `Length (Name) <= MAX_INPUT_LENGTH` sur les créations d'arguments (`aclida-cli-arguments.ads`). C'est un contrat public plus strict ; chaque appelant doit alors prouver la borne.
(c) Stocker le nom long des options enregistrées en `String_Type` (`Recorded_Option`, `Get_Option_Chain`, `Find_By_*`, `Remove_Option_Entries`). C'est le chantier le plus large, à mon avis plutôt S1b.

Je n'ai pas touché `Mirror` ni `root_command.adb`. Le verdict P1 F2 reste ouvert. Question : quelle option pour `Mirror` (a, b ou c) ? Je n'ajoute pas de conversion de type dans l'intervalle.

A-U5b-13 — 2026-12-17 — orchestrateur (planification : une partie de S1b avancée ; type décidé par ADR-0045, forme
décidée par O-U5b-4) : option (d), nouvelle. Le nom des arguments migre MAINTENANT en UTF-8 :
- `Arguments.Get_Name` / `Set_Name` / `Get_Long_Name` / `Get_Display_Name` passent en `UTF_8_String`, avec un
  stockage privé `Stored_String` ;
- `Declarable_Name` est rebasé sur `UTF_8_String`, en gardant son prédicat métier ;
- les ponts U5a `To_String_Type (Long_Name)` des Pre `Is_Declarable_Option_Name` sont retirés.
`Mirror` reçoit alors un nom déjà typé : aucune conversion, ni non prouvée ni défensive. `Remove_Option_Entries` suit.
Les options (a), lier l'argument à l'option déclarée, et (b), borner les noms (contrat public plus strict), sont
écartées : (d) est le travail prévu de S1b, sans contrat nouveau. L'option (c), revenir à un stockage `String_Type`,
est écartée aussi, car elle contredit S2b.
F1 de la revue r1 : réfuté par le codeur. `String_Types.Simple_To_Lower` d'anystrings garde aussi la longueur
(string_types.ads:353-365). La revue r2 doit le confirmer.

A-U5b-10 — 2026-12-17 — humain (via parent) : (a). La politique d'assertions locale de `Value_Slices` est acceptée :
`Ghost`, `Post` et `Loop_Invariant => Ignore` dans cette unité seulement. Ses contrats sont prouvés mais non vérifiés
à l'exécution ; le reste de libs/cli garde `-gnata`. Backlog U7 : une règle proposée pour l'ADR-0046, ou un
amendement, qui couvre ces pragmas locaux et régularise le précédent libs/common/src/aclida-os_ingress_decoding.ads:44.
Aucune autre unité ne prend ce pragma sans nouvelle question.

## Q-U5b-14 — 2026-12-17 — codeur S3 — `Resolution_Result.Error_Name` : record public porteur de texte, hors liste d'API prévue

Contexte : en migrant `Aclida.CLI.Command` (sous-lot S3), `Resolution_Result` (command.ads, record public, l. 654-660)
contient `Error_Name : String_Type`. Le texte ne peut pas rester visible (critère « 0 String_Type dans la partie
visible »). Les changements déjà décidés (O-U5b-2 / A9, O-U5b-3, O-U5b-10) couvrent les records `Extended_Option`,
`Exit_Code_Entry` (rendu privé, déjà préparé) et la collection d'alias (`Alias_Vector` = `String_Vectors.Vector`),
mais `Resolution_Result` n'est pas dans le rapport (« Changements d'API publique »).

Ce que la forme A9 impose : `Resolution_Result` privé, avec accesseurs pour `Status`, `Path`, `Remaining_Args`,
`Error_Position` et `Error_Name`. Empreinte mesurée : ~236 accès `.Status`/`.Path`/`.Remaining_Args`/`.Error_Position`/
`.Error_Name` (dont 16 dans aclida_command_tests.adb, 9 dans aclida_integration_tests.adb, 4 dans
aclida_delimiter_dispatch_tests.adb, 1 dans root_command.adb, `Error_Name` seul dans aclida_typed_env_vars_tests.adb),
sans compter les appels à `Resolve_Command`/`Resolve_Arguments` dans les exemples.

Options :
  (a) privatiser `Resolution_Result` avec accesseurs (A9 pur ; ~236 sites mécaniques, hors lot annoncé) ;
  (b) garder `Error_Name` dans le record sous une forme publique non textuelle, `Aclida.Containers.String_Vectors.Vector (1)`
      (0 ou 1 texte ; pas de String_Type visible ; contournement, relecture difficile) ;
  (c) sortir le nom inconnu du record (fonction distincte qui le relit depuis l'argv/AST) : changement de comportement
      de `Resolution_Error_Result`, à valider.

Question : quelle option ? Ma recommandation : (a), décidée comme conséquence d'A9 ; elle est la seule sans contournement.

État : travail partiel non commité ; le diff de command.ads est sauvé dans /tmp/u5b-s3-partial-command-ads.patch
(Exit_Code_Entry privé, Alias_Vector = String_Vectors.Vector, signatures UTF-8 ; command.adb non touché). Le fichier
est restauré à HEAD. Aucun autre fichier modifié.

## Q-U5b-15 — 2026-12-17 — orchestrateur (consensus Astra 94164fb1, report hors lot → humain) — nom de commande inconnu

Projet Aclida, lot U5b : migration UTF-8 de l'API des arguments, commandes, options, contexte, prérequis et validation
(ADR-0045). Sous-lot S3 : `Aclida.CLI.Command`.

Comportement actuel. `Resolution_Result` (command.ads:651-657) est un enregistrement PUBLIC. Il porte
`Error_Name : String_Type`, le nom de commande inconnu, que `Resolution_Error_Result` remplit (l.664-666).
Exemple : `app frobnicate` sans commande « frobnicate » → `Status` d'erreur, `Error_Name` = « frobnicate ». La règle
A9 de l'ADR-0045 impose qu'aucun texte `String_Type` ne reste visible dans un record public.
Mesure (Astra) : 85 lectures externes des autres champs, aucune lecture externe d'`Error_Name`, aucun exemple. Le nom
vient de deux sources :
- `Resolve_Arguments` : l'élément d'un vecteur déjà migré en UTF-8 ; typé, sans problème.
- `Resolve_Command` : le premier positionnel de l'AST. Ce texte est l'argv réparé ; il peut atteindre 2 147 483 583
  octets, alors que la conversion disponible exige au plus 715 827 882 octets. L'AST peut aussi être construit
  directement, sans origine argv. Le profil public de `Resolve_Command` (un AST seul) ne donne pas accès au pont typé
  `Lexed_Text`. Convertir ce nom en UTF-8 maintenant serait une conversion non prouvée, interdite par l'exigence AoRTE.

Déjà décidé : la forme, par consensus orchestrateur + Astra et par le précédent O-U5b-10. `Resolution_Result` reste
public et seul `Error_Name` passe dans un composant de type privé. Les 85 lectures restent intactes ; les autres
textes de `Command` migrent en S3 sans attendre.

Question : où et quand typer le nom issu de l'AST ?
- (a) Report ciblé à U5c, recommandé par Astra et par l'orchestrateur. En U5b, le composant privé conserve les octets
  exacts (`String_Type` interne, invisible), et la valeur n'est pas convertie. Aucun accesseur de lecture n'est ajouté,
  puisque personne ne lit ce nom aujourd'hui. U5c, qui migre l'AST, typera le nom et ajoutera l'accesseur UTF-8.
  Coût faible, aucune API publique nouvelle, réversible. Inconvénient : un `String_Type` reste à l'intérieur de
  `Command` jusqu'à U5c, mais n'est plus visible, donc A9 est tenu.
- (b) Typer dès S3 : changer le profil public de `Resolve_Command` pour qu'il reçoive l'argv typé et l'origine du
  jeton. C'est un changement d'API publique hors ADR-0045, qui touche les appelants et les tests. Coût moyen.
- (c) Exposer les octets bruts par un accesseur `return String`. C'est une API nouvelle qui présente le nom comme des
  octets et non comme un texte, et elle change le contrat textuel.

Sans réponse : S3 avance sur tout le reste, et `Error_Name` reste dans le composant privé sous la forme de l'option
(a), sans accesseur, en attendant.

## Q-U5b-16 — 2026-12-17 — codeur S3 — forme du composant privé `Error_Name` : un nom de type visible est-il acceptable ?

Projet Aclida, lot U5b, sous-lot S3 (`Aclida.CLI.Command`). Question bloquante pour la suite de S3. Elle précise
Q-U5b-14 et O-U5b-14, qui demandent que `Error_Name` soit dans un composant de type privé sans nouvelle API publique.

Constat. Un composant de record ne peut être de type privé qu'à travers un nom de type déclaré en partie visible de
`Aclida.CLI.Command`. J'ai vérifié les candidats existants pour porter les octets exacts du nom inconnu :
- `String_Type` (anystrings, standard) = `Unbounded_String` : type privé, mais sans invariant UTF-8 ; c'est le type
  interne qu'O-U5b-14 prévoit, mais il n'est pas privé de la forme demandée et reste « String_Type ».
- `Aclida.UTF_8_Storage.Stored_String` : invariant `Is_Well_Formed`. Stocker le premier positionnel de l'AST (argv
  réparé, pouvant être invalide UTF-8) exige une conversion non prouvée, interdite (AoRTE).
- `Aclida.Containers.String_Vectors.Vector (1)` : même invariant UTF-8 ; rejeté, c'est le contournement de l'option (b).
Aucune de ces formes ne satisfait à la fois « octets exacts, sans conversion » et « aucun nom visible ». Impossible
sans nom visible : je suis donc dans le cas « Si c'est impossible : QUESTION ».

Forme que j'ai construite et testée à la compilation (WIP sauvé dans `/tmp/u5b-s3-wip-command-ads.patch`, non commité) :
- partie visible : `type Unknown_Command_Name is private;` avant `Resolution_Result`, documenté « octets exacts, aucune
  opération, aucun accesseur (O-U5b-14, Q-U5b-15) » ; le champ `Error_Name` a ce type ;
- partie privée : `type Unknown_Command_Name is new String_Types.String_Type;` (clause `private with String_Types;`) ;
- `Resolution_Error_Result` garde un paramètre public `Aclida.UTF_8.UTF_8_String` (converti en octets via
  `To_String_Type`, sens sûr) ; le chemin AST de `Resolve_Command` passe par un helper de corps non déclaré, pour éviter
  la conversion non prouvée.

Question 1 : acceptez-vous ce nom de type visible, sans opération ni accesseur, comme « composant privé » au sens
d'O-U5b-14 ? C'est ma recommandation : c'est le seul moyen de rester sans conversion non prouvée et sans accesseur.
Alternatives :
  (a) accepter le nom visible `Unknown_Command_Name` (recommandé) ;
  (b) reporter le champ hors de `Resolution_Result` (changement de comportement de `Resolution_Error_Result`, à valider) ;
  (c) ouvrir un accesseur `return UTF_8_String` pour le nom (API nouvelle, interdit par O-U5b-14 sans décision).

Question 2 (écart d'API publique hors liste) : l'instance publique `Exit_Code_Vectors` (partie visible de command.ads)
ne compile pas avec `Exit_Code_Entry` devenu privé, et elle n'a aucun usage hors de command.ads (vérifié par grep sur
libs). Je propose de la supprimer, sans remplacement. Acceptez-vous cette suppression ?

Ce qui est fait et vérifié : le patch partiel de `/tmp/u5b-s3-partial-command-ads.patch` s'applique (`git apply --check`
OK) mais contient deux erreurs, corrigées dans le WIP : `Error_Name` en UTF-8 (contraire à O-U5b-14) et partie privée de
`Exit_Code_Entry` absente. Le build dev de libs/cli, lancé sous flock, remonte aussi `Alias_Store`, `Command.Name`,
`Description`, `Deprecated_Msg` (composants non contraints en UTF-8, remplacés par `Stored_String`) et des erreurs de
`aclida-cli-command-options.ads` (`Alias_Vectors`, `String_Type` non visible). Ce sont des adaptations mécaniques.

État du dépôt : `command.ads` remis à HEAD (aucun code commité, aucun build cassé) ; le WIP est dans
`/tmp/u5b-s3-wip-command-ads.patch`. Le travail S3 reprendra dès la réponse.

A-U5b-16 — 2026-12-17 — orchestrateur, par application des décisions O-U5b-14 et O-U5b-10. Ce n'est pas une
API nouvelle au-delà de la forme décidée.
- (1) `type Unknown_Command_Name is private;` est accepté : un nom de type visible, sans opération ni accesseur, avec
  une complétion privée qui garde les octets exacts. C'est la forme décidée par O-U5b-14, et le même motif que
  `Option_Text.Texts` (O-U5b-10). La revue Terra le vérifiera à l'aveugle.
- (2) Suppression de l'instance publique `Exit_Code_Vectors` : acceptée. C'est une conséquence d'A9, puisque
  `Exit_Code_Entry` devient privé. Le précédent est la suppression d'`Option_Alias_Vectors`, classée A9 par
  Terra r1 S2c. Elle n'a aucun usage hors de command.ads. Elle sera listée dans report.md § « Changements d'API
  publique ».

## Q-U5b-17 — 2026-12-17 — codeur S3 — alias courts d'option (`Option_Text.Short_Aliases`) et `Alias_Vector` UTF-8

Projet Aclida, lot U5b, sous-lot S3. Suite de A-U5b-16 (accepté). Question bloquante : elle touche un contrat public.

Constat. Dans `aclida-cli-command-options.ads` (`Option_Text.Texts`, l. 278), `Short_Aliases : Alias_Vector (Max_Option_Aliases)`
stocke les alias courts, un caractère (`Character`) chacun. À HEAD, `Alias_Vector` est un vecteur de `String_Type` :
il accepte tout octet, y compris 128..255. Avec la décision acceptée, `Alias_Vector` devient
`Aclida.Containers.String_Vectors.Vector`, dont chaque élément doit être du UTF-8 bien formé. Or `From_Character (C)`
pour `C >= Character'Val (128)` produit un octet seul invalide en UTF-8. Le stocker exige donc une conversion non
prouvée (interdite par AoRTE). `Add_Short_Alias (Item, Alias : Character_Type)` est public (`command-options.ads`,
l. 266) ; `Has_Short_Alias` (adb l. 43) compare le premier caractère.

Options :
  (a) recommandée : une précondition `Character'Pos (Alias) < 128` sur `Add_Short_Alias` (et sur les appels qui
      mènent à `Has_Short_Alias`). Un alias court non ASCII ne tient pas dans un argv UTF-8 ; le contrat devient
      prouvable. Changement public : le test `Test_Add_Short_Alias` (aclida_command_options_tests.adb:491..521) n'utilise
      que `'d'` et `'?'`, donc sans effet sur les tests connus. Il faut confirmer qu'aucun appelant n'en passe ≥ 128.
  (b) encoder un alias court en UTF-8 du point de code Latin-1 (un octet pour l'ASCII, deux pour 128..255) et décoder
      dans `Has_Short_Alias`. Sémantique ASCII inchangée, mais nouvelle preuve de codage/décodage à produire.
  (c) garder les octets bruts dans un composant privé de type `String_Type`, avec un nom de type visible sans opération,
      comme A-U5b-16. Ça ajoute un nom visible dans `Option_Text`.

Recommandation : (a). Accord demandé.

État : `command.ads` et `command.adb` sont remis à HEAD. Le WIP complet (ads + adb, 760 lignes) est dans
`/tmp/u5b-s3-wip2-command.patch` ; il compile jusqu'à `command-options.ads`, qui manque encore les qualifications
`String_Types.` (visibilité héritée de `Command`), `Character_Type` → `Character`, et `Alias_Vectors` → `String_Vectors`.
Reste après cette décision : `command-options.adb` (mécanique), les appelants (tests, `root_command`), `gmake format`,
le gate et le test `-qV`.

A-U5b-17 — 2026-12-17 — orchestrateur. Aucune précondition nouvelle, aucun changement de contrat public. Les alias
COURTS d'option sont des caractères (`Character_Type`), du domaine du nom court, gelé pour U5c. Ce ne sont pas des
textes. Ils ne doivent donc pas utiliser `Command.Alias_Vector`, qui devient un vecteur de texte UTF-8.
Dans la partie privée d'`Option_Text` (command-options.ads ~l.278), `Short_Aliases` devient un vecteur privé de
`Character_Type`, par exemple une instance de vecteur formel sur `Character_Type` ; ce n'est pas un `Alias_Vector`.
Les profils publics `Add_Short_Alias (Alias : Character_Type)`, `Has_Short_Alias` et `Short_Alias_Count` sont
inchangés. Le comportement est identique : tout `Character` reste admis, sans conversion. U5c migrera ces caractères
avec `Short_Name`. La revue Terra vérifiera ce point à l'aveugle.

## Q-U5b-18 — 2026-12-17 — codeur S3 — API `String_Type` des wrappers de `Aclida.CLI.Commands.Root_Command` : que migre-t-on ?

Projet Aclida, lot U5b, sous-lot S3. Suite de A-U5b-17. Question bloquante : elle décide d'une conversion ou d'une API.

Constat. Le bloc `Command` (command.ads/adb, command-options, sérialisation, aide, contexte, prérequis, middleware, moteur
de complétion) compile avec les décisions acceptées (A-U5b-16 pour `Unknown_Command_Name`, A-U5b-17 pour les alias courts).
Il reste `libs/cli/src/aclida-cli-commands-root_command.adb` (88 erreurs), hors périmètre à migrer. Deux familles :

1. Mécanique, sans décision : `String_Type` → UTF-8 au retour des accesseurs (`To_String_Type`), littéraux enveloppés
   dans `To_String_Type` passés aux constructeurs UTF-8 (enlever l'enveloppe), `Exit_Code_Entry.Code/.Description`
   (`Entry_Code`, `Entry_Description`). Je les fais sans demander.

2. Décision : les wrappers PUBLICS de `root_command` reçoivent un `String_Type` et le passent à `Command` (UTF-8) sans
   conversion prouvée :
   - `Find_Subcommand (…; Name : String_Type)` (root_command.adb:2358, 2364) → `Cmd.Find_Subcommand` ;
   - `Make_Root_Command (Name, Description : String_Type)` (root_command.adb:1659, et ses homologues) ;
   - le reste des entrées publiques `String_Type` de l'API racine (cf. root_command.ads, ~l.73-75 dans les exemples).
   Une conversion String_Type → UTF-8 n'est pas prouvable sans garde ; le sens inverse est sûr.

Options :
  (a) migrer les paramètres publics de root_command en UTF-8 (`UTF_8_String`) : changement d'API publique de root_command,
      avec des appelants à corriger (tests, exemples, docs). Conforme à ADR-0045 (A9) ; c'est ma recommandation, mais le
      changement dépasse le texte du lot S3 et touche l'API racine.
  (b) garder le `String_Type` en entrée et ajouter une précondition `Is_Well_Formed (To_UTF_8 (Name))` sur chaque wrapper,
      avec conversion prouvée dans le corps. Contrat public nouveau (précondition), appelants inchangés.
  (c) ajouter une surcharge `Find_Subcommand (…; Name : String_Type)` dans `command.ads` : viole « plus aucun String_Type
      visible dans command.ads ». Déconseillé.

Question : quelle option (a, b ou c) ? Sans réponse, S3 ne peut pas être gaté ni committé.

Ajout non prévu, à valider aussi : dans `aclida-cli-completion-engine.adb` (~l.150, `Find_Subcommand` sur un mot de
complétion `String_Type`), j'ai mis une garde `Aclida.UTF_8.Is_Well_Formed (To_UTF_8 (Word))` : un mot mal formé ne nomme
aucune sous-commande (les noms de commandes sont bien formés), donc le résultat est inchangé, et la conversion est prouvée
par la garde. Confirmez-vous cette garde (hors lot, dans un module hors périmètre) ?

État : aucun fichier modifié n'est commité (`git status` propre après restauration à HEAD). Le WIP complet est dans
`/tmp/u5b-s3-wip3.patch` (1 428 lignes). Pas de gate, pas de tests, pas de format sur ce WIP.

A-U5b-18 (partielle) — 2026-12-17 — orchestrateur, en consensus avec Terra d5c12308 :
- (1) Les wrappers publics de `Root_Command` passent en `UTF_8_String` : `New_Root_Command (Name, Description)`
  (root_command.ads:180), et les deux `Find_Subcommand` (:1255, :1265). C'est une propagation MÉCANIQUE du profil de
  `Command`, sur le précédent de S1b-1 (`Create_Selector`, `New_Flag`). L'option (b), une précondition publique plus
  restrictive, relèverait d'une décision humaine ; elle est écartée. L'option (c), une surcharge `String_Type`, est
  interdite.
- (2) La garde `Is_Well_Formed` ajoutée dans completion-engine.adb (~150) est REFUSÉE : défensive, sans borne de
  longueur, et pas un changement mécanique. Le correctif sera conçu après l'avis aveugle d'Astra (en cours).

A-U5b-18 (suite) — 2026-12-17 — orchestrateur, en consensus avec Astra e022ae69 :
- (2) Le mot de complétion reste en `String_Type` dans le moteur, qui est un sujet d'U5d. La recherche par octets
  (`Find_Text`, `Matches_Text`, que le WIP met dans le corps de command.adb) est déplacée dans un ENFANT PRIVÉ
  d'`Aclida.CLI`, par exemple `Aclida.CLI.Command_Lookup`, avec SPARK_Mode explicite dans la spec et le corps.
  - Le corps de `Command` et celui de `Completion.Engine` délèguent tous deux à ce même parcours : même ordre, même
    comparaison insensible à la casse.
  - Seuls les noms et alias déclarés passent en `String_Type` (sens sûr) ; le mot recherché n'est pas converti, et
    aucune garde n'est ajoutée.
  - Dans completion-engine.adb, seuls le `with` et la cible de l'appel (~150) changent : adaptation mécanique,
    ligne ~337 préservée.
  - Aucune API publique nouvelle.
  - La propagation UTF-8 jusqu'au moteur est écartée : elle avancerait une partie d'U5d et demanderait un arbitrage
    humain.

## Q-U5b-19 — 2026-12-17 — codeur S3 — API publique `Root_Command.Add_Exit_Code` : texte `String_Type` vers `Command` UTF-8

Projet Aclida, lot U5b, sous-lot S3. Question bloquante : elle décide d'une API publique ou d'une conversion non prouvée.

Constat. Le bloc `Command` compile avec les décisions A-U5b-14 à 18 (`Command_Lookup` créé, alias courts privés, garde
refusée et retirée). Le build de `libs/cli` échoue dans `aclida-cli-commands-root_command.adb` (90 erreurs, 42 lignes
distinctes). La plupart sont mécaniques (accesseurs `Command` qui renvoient désormais UTF-8, à reconvertir par
`To_String_Type` ; littéraux ; `Exit_Code_Entry` privé). Une famille n'est pas couverte par A-U5b-18.

Fait nouveau. Quatre surcharges PUBLIQUES de `Root_Command.Add_Exit_Code` (`aclida-cli-commands-root_command.ads`, l.1596,
1603, 1613, 1620) prennent `Description : String_Type` et la transmettent à `Command.Add_Exit_Code`, qui prend désormais
`Aclida.UTF_8.UTF_8_String`. Dans le corps, passer un `String_Type` vers UTF-8 exige une conversion non prouvée
(`String_Types.To_UTF_8` n'est prouvable qu'avec une garde `Is_Well_Formed`, refusée par A-U5b-18 (2)). A-U5b-18 (1)
ne migre que trois wrappers : `New_Root_Command`, et les deux `Find_Subcommand`. Les quatre `Add_Exit_Code` n'y figurent pas.

Options :
  (a) migrer `Description` des quatre surcharges publiques de `Root_Command.Add_Exit_Code` en `UTF_8_String` : même
      forme que `New_Root_Command` ; changement d'API publique racine, appelants à corriger (tests, exemples, docs). Ma
      recommandation : c'est la propagation du profil de `Command`, sur le précédent de A-U5b-18 (1).
  (b) garder `String_Type` et ajouter une précondition `Aclida.UTF_8.Is_Well_Formed (String_Types.To_UTF_8 (Description))`
      sur les quatre surcharges : contrat public nouveau, appelants inchangés. Écarté par A-U5b-18 (1) pour les wrappers.
  (c) reporter `Add_Exit_Code` hors de S3 (déclarations `Root_Command` inchangées, conversion non faite) : le build ne
      passe pas sans un contrat de substitution ; non viable seul.

Autres sites hors de cette famille, traités mécaniquement sauf mention : les recherches de sous-commandes à partir d'un
`String_Type` (root_command.adb l.3019 et l.4036) passeraient par la même instance de `Command_Lookup` que `Command`
(aucune API nouvelle, aucune conversion) ; c'est ce que je ferai, sauf objection.

Question : quelle option (a, b ou c) pour `Root_Command.Add_Exit_Code` ? Sans réponse, S3 ne peut pas être gaté ni commité.

État : aucun code commité ; le WIP (ads/adb de `Command`, `Command_Lookup`, `root_command.ads`) est dans
`/tmp/u5b-s3-wip4.patch` (non commité, non gaté). Build dev de `libs/cli` : rouge sur `root_command.adb` uniquement (les
unités `Command`, `Command_Lookup`, `Completion.Engine` compilent).

A-U5b-19 — 2026-12-17 — orchestrateur. Extension d'O-U5b-15, même règle de classification que Terra d5c12308 :
option (a).
- Les quatre surcharges publiques `Root_Command.Add_Exit_Code` (root_command.ads:1596, 1603, 1613, 1620) passent
  leur `Description` en `UTF_8_String`. C'est une propagation mécanique du profil de `Command.Add_Exit_Code`.
- Règle générale pour la suite de S3 : tout wrapper public de `Root_Command` qui TRANSMET un texte à `Command` sans le
  transformer suit le type de l'appelé. Ce cas est couvert, il ne justifie plus d'arrêt, mais chaque wrapper doit être
  listé au rapport.
- Une précondition ou un report reste exclu.
- Un wrapper qui TRANSFORME le texte, ou qui crée une API nouvelle, reste un fait nouveau qui justifie une question.

## Q-U5b-20 — 2026-12-17 — codeur S3 — gate prove-unit : findings NEW sur command.ads/adb et Command_Lookup

Projet Aclida, lot U5b, sous-lot S3. Suite de A-U5b-19 (option a appliquée). Question bloquante : le critère de preuve du
packet n'est pas atteint, et la correction demande une décision de contrat ou de baseline.

Constat. Tout le reste du gate est vert : build dev de libs/cli 0 ; build release 0 ; tests 3186 exécutés, 3186 réussis,
0 échec (dont les 6 tests neufs : nom/alias/description non ASCII, message de code de sortie, commande inconnue
Status/Position, sous-commande non ASCII trouvée, complétion d'une sous-commande non ASCII, argv groupé -qV) ; agrégat
d'exemples 0 ; docgen (lib et tests) 0 ; aucune ligne > 120 ; gmake format après la dernière modification.

Preuve (gmake prove-unit, puis prove-diff) :
  - aclida-cli-command-options.adb : 6 findings = baseline. OK.
  - aclida-cli-command.adb (et command.ads) : 19 findings, dont 4 NEW (baseline 16 + 1, les 4 neufs ne sont pas dans la
    baseline) : (1) command.ads, postcondition de Make_Topic : Get_Description (Make_Topic'Result) = Description ;
    (2 à 4) trois postconditions de spark-containers-parameter_checks.ads, en instanciation de
    SPARK.Containers.Formal.Unbounded_Vectors à command.ads (instances des vecteurs à élément Stored_String).
  - aclida-cli-command_lookup.adb (unité neuve, baseline attendue 0) : 2 findings NEW, préconditions de Get_Command :
    l.24 (Named_Like, identifiant de sous-commande) et l.42 (Find_Subcommand_Text, parent). Is_Tree (command.ads, ghost)
    borne la chaîne des parents, pas les identifiants listés dans Subcommands : la preuve n'a aucune hypothèse pour eux.
  - Tentative : ajout de Get_Description (Make_Command'Result) = Description au Post de Make_Command. Résout (1) mais fait
    apparaître Get_Long_Description (Make_Topic'Result) = Long_Description (+1). Annulée (fichier rétabli).

Options :
  (a) Accepter les 6 findings (4 + 2) comme baseline : mise à jour de tools/proof_baseline (commit dédié, décision de
      l'orchestrateur). Le lot respecte alors la règle baseline, mais une unité neuve porte 2 findings.
  (b) Contrat : ajouter à Is_Tree (ou à Add_Subcommand) l'invariant « tout identifiant de sous-commande est dans
      1..Command_Count », et des postconditions Make_Command/Make_Topic complètes. Changement de spécification de Command,
      à arbitrer. Résout les 2 findings du lookup si l'invariant est prouvé ; les 3 parameter_checks restent à traiter
      (égalité de Stored_String sans postcondition dans libs/common, hors lot).
  (c) Replacer Find_Subcommand_Text dans command.adb : findings déjà connus, mais abandonne l'enfant privé décidé en
      A-U5b-18.

Recommandation : (b) pour le lookup et Make_Topic, puis (a) pour les 3 parameter_checks si la preuve ne tient pas.

Question : quelle option ? Sans réponse, S3 ne peut pas être gaté ni commité. Le WIP complet (diff depuis HEAD et les deux
fichiers neufs) est dans /tmp/u5b-s3-wip5.patch et /tmp/u5b-wip5/ (non commité).

A-U5b-20 — 2026-12-17 — orchestrateur :
- Mettre à jour la baseline est REFUSÉ : cela relève de l'humain, et une régression n'est pas admise.
- Replacer la recherche dans command.adb est REFUSÉ aussi, car A-U5b-18 / O-U5b-16 l'interdit.
- Correction de preuve demandée, sans interdit :
  - (1) `Command_Lookup` : établir que les identifiants listés dans `Subcommands` sont valides. Le moyen reste
    ouvert : précondition sur `Find_Child`, invariant de registre exprimé par une fonction fantôme (Ghost), lemme
    privé, ou formel de générique muni d'une précondition plus forte. La précondition doit être tenue par les trois
    appelants.
  - (2) `Make_Topic` et `Get_Description` : compléter les postconditions de `Make_*` de façon cohérente, en
    comprenant `Get_Long_Description`.
  - (3) Vecteurs à éléments `Stored_String` (parameter_checks) : égalité plate, sur la leçon de S2d.
- Le critère est inchangé : exactement les lignes de baseline. La preuve se refait sur un codeur neuf.

## Q-U5b-21 — 2026-12-17 — codeur S3 preuve — Command_Lookup : la précondition sur les identifiants de sous-commandes ne peut pas être tenue par les appelants sans changer leurs contrats publics

Projet Aclida, lot U5b, sous-lot S3 (Aclida.CLI.Command, en UTF-8). Suite de Q-U5b-20 / A-U5b-20. Trois corrections
faites (point 2 et point 3 de A-U5b-20, plus un finding hors liste). Le point 1 est bloqué : aucune forme de
précondition ne peut être tenue par les trois appelants sans changer leurs contrats publics. Je ne commite pas de code.

Constat, `gmake prove-unit` (3 passages, dont le dernier sur le WIP courant) :
- `aclida-cli-command.adb` (+ `.ads`) : 14 findings, tous « known » (`findings = baseline`). Zéro NEW. La baseline
  en compte 17 : 3 lignes ne sont plus reproduites (le finding `Make_Topic` de `.ads`, et 2 lignes de `.adb`). Ces 3
  lignes disparues sont une amélioration, pas une régression, mais le critère « exactement les 17 lignes » n'est pas
  atteint. À confirmer par `gmake prove-diff` ; la mise à jour de baseline reste une décision humaine.
- `aclida-cli-command_lookup.adb` : 2 findings NEW, toujours là (baseline 0) :
  - l.24:40, `Named_Like`, `Get_Command (Registry, Sub_Id)` : `precondition might fail` (Element hors bornes) ;
  - l.42:43, `Find_Subcommand_Text`, `Get_Command (Registry, Parent_Id)` : `precondition might fail`.
- `command-options.adb` : non relancé dans cette session (6 findings = baseline au passage précédent).

Corrections faites :
- (2) `Make_Command` : postcondition `Get_Description (Make_Command'Result) = Description`. `Get_Long_Description`
  passe de fonction à corps seul à fonction-expression visible en partie privée (comme `Get_Name`), car une fonction
  à corps seul est opaque pour le prouveur. Le finding `Make_Topic` (`.ads`) disparaît.
- (3) `Exit_Code_Store_Vectors` : formel `"=" => Exit_Code_Entries_Equal` (égalité plate sur le code, déjà déclarée
  dans `.ads`) au lieu de l'égalité prédéfinie de `Exit_Code_Entry`, qui compare les textes privés. Les 3
  `parameter_checks` (Eq_Reflexive/Symmetric/Transitive) disparaissent. Note : ce formel ne compare que le code ;
  le commentaire de l'instance le dit déjà. Aucun autre usage de `=` sur ce vecteur n'a été trouvé.
- Hors liste : `Resolution_Error_Result` (`.ads:674`, postcondition `Status`) échouait car `Error_Result_Text` était
  une fonction à corps sans contrat. Elle devient une fonction-expression (même usage, l.685). Finding disparu.

Blocage du point (1) : `Find_Subcommand_Text` doit savoir que les identifiants listés dans `Subcommands` sont dans
`1..Command_Count`. Seul un invariant de registre peut le donner : étendre `Is_Tree` (ghost, `aclida-cli-command.ads`
~l.551 et l.1038) avec la clause « chaque `Subcommands` d'un identifiant 1..Count pointe dans 1..Count », puis la
maintenir dans `Initialize_Root`, `Add_Subcommand`, `Update_Command` (Post Is_Tree). Cela ne suffit pas : pour que la
précondition `Is_Tree (Registry)` de `Find_Subcommand_Text` soit tenue, il faut la poser sur ses appelants :
- `Aclida.CLI.Command.Resolve_Command` (`aclida-cli-command.ads:692`, public) : `Pre => Has_Root (Registry)` seul.
  Il faudrait ajouter `Is_Tree (Registry)` à son Pre (public, et ses appelants devraient le prouver).
- `Aclida.CLI.Completion.Engine` (`aclida-cli-completion-engine.adb:34`, fonctions publiques à paramètre `Registry`) :
  même propagation.
- `Aclida.CLI.Commands.Root_Command.Find_Subcommand` (`aclida-cli-commands-root_command.ads:1255` et `:1265`, prend un
  `Root_Command_Access`) : le registre est dans un objet accédé sans invariant. Aucun contrat ne donne `Is_Tree`.
Donc la précondition n'est pas tenable par les trois appelants sans changer leurs contrats publics (Pre) ou le type.

Options (choix humain, car elles touchent des contrats publics) :
  (a) Invariant de type sur `Command_Registry` (`with Type_Invariant => Is_Tree`), donc tenu partout sans précondition.
      Changement de contrat du type public ; toutes les opérations doivent le prouver. Coût élevé, le plus propre.
  (b) Ajouter `Is_Tree (Registry)` au Pre de `Resolve_Command`, des fonctions publiques du Completion.Engine et de
      `Root_Command.Find_Subcommand`, puis l'établir dans Root_Command. Changement d'API publique (renforcement de Pre),
      propagation dans trois unités.
  (c) Accepter les 2 findings de `command_lookup.adb` comme baseline (commit dédié, décision de l'orchestrateur). Le
      point (1) est alors abandonné sans changer de contrat. Le critère « 0 NEW » n'est pas tenu.

Pistes non essayées : l'extension d'`Is_Tree` seule (je ne l'ai pas tentée, car sans précondition côté appelants elle
ne ferme pas les 2 findings de `command_lookup.adb`). Le lemme privé et la fonction ghost ne résolvent pas le problème
d'appelants : la preuve de la validité d'un identifiant doit venir d'un invariant accessible à l'appelant.

État : WIP non commité dans le worktree, diff sauvegardé dans `/tmp/u5b-s3-wip6.patch` (les 2 fichiers neufs dans
`/tmp/u5b-s3-wip6-new/`). Aucun build dev/release, tests ou format après ces corrections : le gate s'arrête sur la
preuve rouge. 3 passages de preuve utilisés sur 6. Baseline intacte.

## Q-U5b-22 — 2026-12-17 — orchestrateur (fait établi par Terra 3a6675ef ; baseline → humain) — deux findings de preuve déplacés

Projet Aclida, lot U5b : migration UTF-8 de l'API des arguments, commandes, options, contexte, prérequis et validation
(ADR-0045). Sous-lot S3 : `Aclida.CLI.Command`.

Contexte. Pour ne pas convertir en UTF-8, sans preuve, un mot de complétion venu de l'extérieur (exigence AoRTE), la
recherche de sous-commande par nom a quitté le corps de `Command`. Elle est maintenant dans l'enfant privé
`Aclida.CLI.Command_Lookup`, partagé par `Command`, `Completion.Engine` et `Root_Command` (décision O-U5b-16,
consensus Terra et Astra).

Fait. La recherche lit le parent, puis chaque identifiant de `Subcommands`, par `Get_Command`. Rien ne prouve que ces
identifiants sont valides : `Is_Tree` borne les liens vers les parents, pas la liste des enfants. Ces 2 obligations
étaient déjà non prouvées à la base, dans la baseline, sous `aclida-cli-command.adb` (« precondition might fail
[provers reached step limit…] », ancien command.adb:567 et :573). Elles portent maintenant le nom de fichier
`aclida-cli-command_lookup.adb` (l.24 et l.42). `prove-diff` compare fichier par fichier : il les verra comme
NOUVELLES, et le gate de fusion sera rouge.
Bilan net, vérifié par Terra : 17 obligations non prouvées → 16. Trois lignes disparaissent (la Post de `Make_Topic`
et deux lignes de command.adb), deux sont déplacées. Aucune régression.

Déjà décidé : pas d'Assume ni d'Annotate, pas de garde défensive. Terra ne voit aucune voie propre sans API publique ni
baseline : parcourir tous les identifiants valides reviendrait à une garde défensive déguisée.

Options :
- (a) Mettre à jour la baseline pour ce déplacement, à la clôture, par `gmake prove-baseline-update` dans un commit
  dédié. Diff exact attendu, à te montrer avant le commit :
  - retirer de cli.txt 2 des 4 lignes « cli|aclida-cli-command.adb|…|precondition might fail [provers reached step
    limit before completing the proof] » ;
  - ajouter les 2 lignes équivalentes sous « aclida-cli-command_lookup.adb » ;
  - retirer aussi les lignes devenues prouvées : la Post de `Make_Topic` et une ligne de command.adb.
  Coût nul, réversible. Le risque non prouvé, qui existait déjà, reste à prouver par les lots de preuve (Track 3).
- (b) Prouver maintenant, par un invariant de type `Is_Tree` étendu aux enfants sur `Command_Registry`, type public.
  C'est un changement du contrat public, qui touche les registres construits par les clients. Coût élevé, sujet de
  preuve (Track 3).
- (c) Prouver maintenant, en ajoutant `Is_Tree` en précondition des trois appelants publics (`Resolve_Command`,
  fonctions publiques de `Completion.Engine`, `Root_Command.Find_Subcommand`). C'est un changement de contrat public
  dans trois unités, dont deux hors du lot. Coût élevé.

Recommandation de l'orchestrateur : (a), avec un diff de baseline exact présenté au parent avant le commit. Sans
réponse : S3 est commité avec cette précision, les autres sous-lots avancent, et seule la clôture (`prove-diff-cli`)
attend la réponse.

Q-U5b-22, complément du 2026-12-17 (mesure VPS, run 8ba4e3e1, head 75cce41f). Toutes les étapes sont à RC 0, sauf
prove-diff-cli, qui rend RC 1. Le résultat mot pour mot : « 111 finding(s) now, 112 in the baseline ».
- Les 3 FIXED (prouvés désormais) :
  - `aclida-cli-command.adb` « precondition might fail [… Current_Id in a loop invariant] » ;
  - `aclida-cli-command.adb` « precondition might fail [… Sub_Id in a loop invariant] » ;
  - `aclida-cli-command.ads` « postcondition might fail, cannot prove Get_Description (Make_Topic'Result) = Description ».
- Les 2 NEW :
  - `cli|aclida-cli-command_lookup.adb|check|medium|precondition might fail [possible fix: subprogram at
    aclida-cli-command_lookup.ads:N should mention Parent_Id and Registry in a precondition]` ;
  - `cli|aclida-cli-command_lookup.adb|check|medium|precondition might fail [possible fix: subprogram at line N
    should mention Registry and Sub_Id in a precondition]`.
- Diff exact de baseline pour l'option (a) : retirer ces 3 lignes FIXED et ajouter ces 2 lignes NEW dans
  tools/proof_baseline/cli.txt. La baseline passe de 112 à 111 lignes.

## Q-U5b-23 — 2026-12-17 — codeur S1b-2a — encodage Wide_Wide_String → UTF-8 prouvé pour les constructeurs `To_Hint_Text` / `To_Delimiter_Set`

**Contexte.** Le sous-lot S1b-2a migre `Hint`, `Hint_String`, `Delimiters`, `Delimiter_String` en UTF-8 (O-U5b-4). Les constructeurs à paramètre `Wide_Wide_String` (aspect `String_Literal`) restent, comme décidé. Mais leur corps doit produire un `UTF_8_String` prouvé. Or aucun encodeur `Wide_Wide_String` → UTF-8 prouvé n'est accessible depuis `libs/cli` : l'encodeur vendu de SPARKlib (`Encode_One`) est privé à `Aclida.UTF_8`, et `Aclida.UTF_8` n'expose pas d'encodeur. Le WIP compile aujourd'hui avec `Aclida.CLI.Text_Seam.To_UTF_8_Text (From_Wide_Wide_String (S))`, dont la précondition (longueur ≤ `MAX_INPUT_LENGTH`) n'est pas prouvée. Je ne peux pas le committer en l'état.

**Options.**
- A (recommandée) : un encodeur `Wide_Wide_String` → `UTF_8_String` prouvé, ajouté dans `libs/common` (`Aclida.UTF_8`). Hors de ce lot (`libs/common` est interdit ici) et c'est une API nouvelle.
- B : une frontière `SPARK_Mode => Off` dédiée, sur le modèle de `Aclida.CLI.Conversion_Boundary`, avec exemption humaine par bloc.
- C : garder `From_Wide_Wide_String` + `To_UTF_8_Text` avec une précondition non prouvée. Je ne le fais pas (règle AoRTE du lot).
- D : supprimer les constructeurs `Wide_Wide_String`. Cela contredit O-U5b-4.

Quelle option ?

## Q-U5b-24 — 2026-12-17 — codeur S1b-2a — conversions String_Type → UTF-8 aux frontières de complétion et d'énumération (non prouvées)

**Contexte.** Trois sites convertissent du `String_Type` en UTF-8 sans précondition prouvée :
1. `Shell_Backend.Name` et `Shell_Backend.Description` (fonctions `String_Type` abstraites de `completion-shells-backend`) alimentent `Create_Selector`, `Allowed_Value_Detail` et `Enumeration_Value_Info` (`completion-shells-registry`). Le WIP passe par `Text_Seam.To_UTF_8_Text`, précondition non prouvée.
2. `Enumeration_Value_Info.Image` reçoit `T'Image (E)` (`Standard.String`, identifiant Ada). Rien ne prouve que la sortie est UTF-8 bien formé.
3. `Fixed_Point.Delta_Image` (tampon ASCII converti en `String_Type`, puis en UTF-8) : même problème.

**Options pour 1.** (a) Migrer `Name`/`Description` des backends de complétion en UTF-8. C'est la surface de complétion, que le lot interdit de migrer. (b) Garder `Text_Seam` avec précondition non prouvée (refusé par la règle du lot). Pour 2 et 3 : une preuve de bien-formation ASCII (lemme) ou une conversion explicite. Quelle option pour 1, et quelle preuve pour 2 et 3 ?

## Q-U5b-25 — 2026-12-17 — codeur S1b-2a — périmètre et formes choisies : `Type_Info`, contraintes chaîne, records déclaratifs

**Contexte.** Trois choix que je ne peux pas valider seul.
1. **`Type_Info` reste public** (ses champs non texte sont lus par l'aide et la sérialisation). Ses neuf champs texte (`Minimum`, `Maximum`, `Modulus`, `Delta_Image`, `Charset`, `Forbidden_Charset`, `Prefix`, `Suffix`, `Contains`) passent dans un composant privé `Texts` d'un paquet imbriqué `Type_Info_Text` (accesseurs `Text`, `Set_Text`, constructeur `Make`), sur le modèle de `Option_Text` (O-U5b-10). `Allowed_Values`, `Forbidden_Values` et `Values` restent des collections (S1b-2b).
2. **Contraintes chaîne** : les cinq champs de `String_Constraint_Set` (`Allowed_Characters`, `Forbidden_Characters`, `Required_Prefix`, `Required_Suffix`, `Required_Substring`) passent de `String_Type` à `Stored_String` dans la partie privée de `Constrained.Strings` (environ 30 sites dans le `.adb`, sources UTF-8, pas de conversion inverse). Ce n'est pas une adaptation purement mécanique du lot `types-*` : confirmer ou refuser.
3. **Records déclaratifs** : `Category_Description`, `Allowed_Value_Detail`, `Enumeration_Value_Info` deviennent privés, avec `Make_Category`, `Make_Allowed_Value_Detail`, `Make_Enumeration_Value_Info` et les accesseurs `Name_Of`, `Description_Of`, `Label_Of`, `Value_Of`, `Image_Of`, `Aliases_Of`. `Allowed_Value_Detail` et `Enumeration_Value_Info` vivent dans un paquet imbriqué `Value_Texts` (précédent `Option_Values`) pour que leurs instances de vecteurs restent visibles. Ces noms sont une conséquence d'A9 mais une API nouvelle. Les noms conviennent-ils ?

**Hors de cette question, déjà décidé.** `Get_Implicit_Value_As_String` et `Get_Default_Display` restent en `String_Type` (rendu d'affichage, hors liste de S1b-2a).

**État du WIP** (non committé, à reprendre après réponse) : `libs/cli` compile en développement (`alr build` RC 0). Restent : environ 370 erreurs dans une trentaine de fichiers de tests, les exemples, `libs/docgen`, la release, `prove-unit`. Patch de sauvegarde : `/tmp/u5b_s1b2a/wip-s1b2a.patch`.

A-U5b-23/24/25 — 2026-12-17 — orchestrateur. Ces réponses appliquent des précédents déjà revus ; elles n'ont pas eu d'avis
Codex préalable, et la revue Terra de S1b-2a les vérifiera à l'aveugle.
- A-U5b-23 et A-U5b-24 :
  - Aucune option A, B ou D. Le chemin TOTAL existe déjà :
    `Aclida.CLI.Text_Seam.Message_Text (String_Types.To_UTF_8 (…), Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)`
    (text_seam.ads:102-111).
  - Sa seule précondition porte sur `Limit` ; elle tient avec la constante. Le résultat est toujours un
    `UTF_8_String`. Ses `Contract_Cases` garantissent les octets EXACTS quand l'entrée est bien formée, quelle que
    soit sa longueur. C'est le chemin de `Numeric.Image` (types-numeric_conversions.adb:19-27) et de
    `Implicit_Image` des flottants (S2b-3, a5c8cfd6, vérifié par Terra r3 S2b-3).
  - À employer pour les 3 cas suivants, avec `To_UTF_8_Text` RETIRÉ partout :
    - `To_Hint_Text` / `To_Delimiter_Set` : `Wide_Wide_String` → `From_Wide_Wide_String`, puis `Message_Text` ;
    - `T'Image` d'énumération : ou `Numeric.Image`, ou équivalent ;
    - `Delta_Image` : texte ASCII.
  - `Shell_Backend.Name` et `Description` (hors lot, U5d) passent par le même chemin total. Pour des noms constants
    bien formés, les octets restent identiques. Aucune migration des backends.
- A-U5b-25 :
  - (1) `Type_Info` reste public, ses 9 textes vont dans un composant privé `Type_Info_Text` : accepté (motif
    O-U5b-10).
  - (2) Les 5 contraintes de `String_Constraint_Set` passent en `Stored_String` dans la partie privée : accepté. C'est
    un stockage interne, sans API, avec des sources déjà en UTF-8 et sans conversion inverse.
  - (3) `Category_Description`, `Allowed_Value_Detail` et `Enumeration_Value_Info` deviennent privés, avec
    `Make_*`, `Name_Of`, `Description_Of`, `Label_Of`, `Value_Of`, `Image_Of`, `Aliases_Of`, et le paquet
    imbriqué `Value_Texts` : accepté. Ce sont des conséquences d'A9, à lister dans report.md.

## Q-U5b-26 — 2026-12-17 — codeur S1b-2a — régression de preuve : `Category_Access` (accès vers un type privé à invariant) dans `Command`

**Constat.** Le WIP de S1b-2a (non committé) passe : `libs/cli` en développement et en release, la suite de tests (3186 tests, 0 échec, 0 erreur inattendue), les exemples (agrégat) et `libs/docgen`. `prove-unit` sur `aclida-cli-arguments.adb` donne 0 finding. Sur les 23 unités modifiées de `libs/cli/src`, 18 donnent 0 finding. Cinq échouent avec 7 erreurs chacune : `aclida-cli-commands-root_command.adb` et `.ads`, `aclida-cli-completion-engine.adb`, `aclida-cli-help-builder.adb`, `aclida-cli-help-renderer.adb`. La cause est la même pour les cinq :
- `aclida-cli-command.ads:1004` (instance de `Command_Vectors`, élément `Command`) ;
- `Command` contient `Category : Category_Access` (`command.ads:803`) ;
- `Category_Access` est un `access constant Category_Description` ;
- `Category_Description` est désormais privé, avec des composants `Stored_String` (invariant de type UTF-8).

GNATprove refuse : « access to incomplete or private type which needs an invariant check is not yet supported » et « "Category_Access" cannot be used in SPARK ». Aucun de ces cinq fichiers n'a de baseline, donc ce sont des findings NEW, et le gate `prove-unit` ne passe pas.

**Options.**
- A. `Category_Access` devient `access all` : les constantes `aliased constant` de 54 fichiers deviennent des variables `aliased`. Changement d'API public large, et la preuve de l'instance reste à vérifier.
- B. `Command` garde la catégorie par valeur (sans accès) : `Category_Description` est copié dans `Command`, et `Get_Category` / `Set_Category` gardent leur signature publique. Pas d'accès dans l'instance de `Command_Vectors`. Changement interne à `command.ads` ; preuve à vérifier.
- C. Rendre le stockage des catégories sans invariant : refusé, car il contredit ADR-0045 (texte stocké en `Stored_String`).
- D. Frontière `SPARK_Mode => Off` : exemption humaine par bloc, non demandée ici.

Je recommande B, à tester avant de trancher. Laquelle des options retenez-vous ?

**Point à valider au passage (changement de comportement de test).** `aclida_help_facade_tests.adb`, `Test_Help_Malformed_Description_Renders` : ce test faisait passer des octets mal formés par l'ancienne API `String_Type` et vérifiait le rendu U+FFFD. Avec `Set_Description (…; UTF_8_String)`, l'entrée est refusée au bord par le prédicat de type (`Assertion_Error`). Je l'ai réécrit pour asserter ce refus, et l'aide rend la ligne d'option avec une description vide. Confirmez-vous ce rendu ?

**État.** WIP non committé dans le worktree (106 fichiers) ; sauvegarde à reprendre après décision.

A-U5b-26 — 2026-12-17 — orchestrateur (consensus Astra 43ae1e5a ; forme A9 déjà validée par O-U5b-10). Point 3 de
A-U5b-25 RÉVISÉ pour `Category_Description` seul. Le record reste PUBLIC, sa vue complète est déclarée AVANT
`Category_Access`, et ses deux textes vont dans un composant de type PRIVÉ (motif `Option_Text`). `Make_Category`,
`Name_Of`, `Description_Of` et `Category_Access` sont conservés.
Cause du refus, documentée par GNATprove (limitation `unsupported-type-inv-access-type`) : un type accès dont le
désigné est privé et contient un sous-composant à invariant. Aucun texte ne devient visible, donc A9 reste tenu.
L'identité d'accès est préservée (tests `Get_Category` = accès fourni, et `null`).
Les autres options sont écartées :
- copie par valeur : casse l'identité d'accès ;
- index : API changée ;
- `access all` : la limite subsiste ;
- `SPARK_Mode Off` : ce serait une exemption, réservée à l'humain.
Changement de test `Test_Help_Malformed_Description_Renders` : à juger par la revue (conséquence du prédicat
`UTF_8_String`, ADR-0045).

A-U5b-15 — 2026-12-17 — humain (via parent) : (a), report ciblé à U5c. En U5b, `Error_Name` garde ses octets exacts
dans le composant privé (`Unknown_Command_Name`), sans conversion ni accesseur. U5c, qui migre l'AST, le typera en
UTF-8 et ajoutera l'accesseur.

## Q-U5b-27 — 2026-12-17 — codeur S1b-2b — preuve bloquée : `Environment.Decode_Multi_Value` (sortie en collection UTF-8)

**Contexte.** S1b-2b migre les collections publiques de chaînes de `Aclida.CLI.Arguments` en `Aclida.Containers.String_Vectors.Vector` (O-U5b-3). `Aclida.CLI.Environment.Decode_Multi_Value (Raw : String_Type; Delimiter : Character_Type)` renvoyait `Arguments.String_Type_Vectors.Vector` ; il renvoie désormais des segments UTF-8 par le chemin total `Text_Seam.Message_Text`. Son corps est une boucle `while` sur `Index`, avec des appels `Append` dont la précondition exige que la longueur du vecteur soit strictement inférieure à la capacité (ou à `Positive'Last` pour `Text_Lists.Append`).

**Constat.**
- Build dev et release : RC 0. Suite de tests : 3190 réussis, 0 échec, 0 erreur inattendue (sous-agent de migration des tests, vérifié par moi). Exemples (agrégat) et `libs/docgen` : RC 0.
- `gmake prove-unit UNIT=libs/cli/src/aclida-cli-arguments.adb` : 0 finding (OK).
- `gmake prove-unit UNIT=libs/cli/src/aclida-cli-environment.adb` : 4 vérifications non prouvées, toutes dans `Decode_Multi_Value`, « provers reached step limit » :
  1. variante `Decreases => N + 1 - Index` et invariants `Index <= N + 1`, `Start in 1 .. Index` : invariant `Length (Result) < Index` non prouvé (vecteur `Aclida.Containers.String_Vectors`) ; précondition des `Append` non prouvée ;
  2. `pragma Assert (Length (Result) = 0)` juste après la création : non prouvée (le `Empty_Vector` de `libs/common` n'a pas de postcondition sur la longueur) ;
  3. accumulation dans `Arguments.Text_Lists.List` puis `To_Vector` en sortie : précondition `Length < Count_Type (Positive'Last)` de `Text_Lists.Append` non prouvée (aucune borne de longueur connue du vecteur formel non borné dans la boucle).
- Aucune baseline pour `aclida-cli-environment.adb` : 0 finding exigé. Les autres unités modifiées (`command-serialization`, `root_command`, `completion-engine`, `help-builder`, `types-constrained-*`, `completion-shells-registry`) n'ont pas encore été prouvées.

**Options.**
- (A) Recommandée : `Decode_Multi_Value` garde sa forme de stub et n'est pas migrée (retour `String_Type`, via un type local de vecteur `String_Type` dans `environment.ads`). Écart avec O-U5b-3 à valider : c'est une API publique qui reste en `String_Type`.
- (B) Retirer la fonction publique `Decode_Multi_Value` (aucun usage hors tests de `Environment`, stub). Suppression non imposée par A9 : à valider.
- (C) Relâcher les contrats de `Aclida.Containers.String_Vectors` (`libs/common`, hors lot : une postcondition `Length (Empty_Vector (C)) = 0` et une borne de longueur) : interdit dans ce lot (libs/common).
- (D) Exemption `SPARK_Mode Off` sur le corps de `Decode_Multi_Value` : exemption humaine par bloc, non demandée ici.

**Question.** Quelle option pour `Decode_Multi_Value` ? Mon défaut si rien n'est tranché : (A), puis je poursuis les autres preuves et je clôture le lot.

**État.** 39 fichiers modifiés non commités (libs/cli/src 21, libs/cli/tests/src 17+, examples `doc_producer_demo`) ; rien n'est commité hors ce fichier de question.

A-U5b-27 — 2026-12-17 — orchestrateur : (A). `Aclida.CLI.Environment` est une unité du lot U5e, HORS du lot U5b.
`Decode_Multi_Value` ne migre pas. Elle garde `String_Type` et reçoit, dans environment.ads, un type local de
vecteur `String_Type` qui remplace `Arguments.String_Type_Vectors`, supprimé par O-U5b-3. C'est une adaptation
MÉCANIQUE au sens d'O-U5b-1 : le type du retour change de nom, sa nature reste la même. Elle sera listée au rapport,
et la migration se fera en U5e. Les options (B) suppression, (C) common et (D) exemption sont écartées.
ÉCART DE MÉTHODE : le codeur a lancé son propre sous-agent de migration des tests dans le même worktree, soit deux
écrivains. C'est interdit : les packets suivants l'interdiront explicitement.

## Q-U5b-28 — 2026-12-17 — codeur S1b-2b — preuve bloquée : `Aclida.CLI.Environment.Decode_Multi_Value` après la forme de base (A-U5b-27)

**Contexte.** A-U5b-27 demande de remettre le corps de `Decode_Multi_Value` sur `String_Type`, dans la forme de la base (`git show 86640c81:libs/cli/src/aclida-cli-environment.adb`), avec un type local `String_Type_Vectors` dans `environment.ads`. C'est fait : spec et corps restaurés, `Aclida.CLI.Arguments` retiré des `with` de `environment.ads` (plus aucune référence), tests `aclida_environment_tests.adb` remis sur `Env.String_Type_Vectors`.

**Constat.**
- Build dev, release, tests, exemples (agrégat) et `libs/docgen` : RC 0. Suite de tests : 3190 réussis, 0 échec, 0 erreur inattendue.
- `gmake prove-unit` sur les 11 unités `libs/cli/src` modifiées : 0 finding pour 10 d'entre elles (arguments, command-serialization, commands-root_command, completion-engine, help-builder, completion-shells-registry, types-constrained-booleans, types-constrained-enumerations-boolean_forms, types-constrained-enumerations, types-constrained-strings).
- `aclida-cli-environment.adb` : 6 vérifications non prouvées, toutes dans `Decode_Multi_Value`, « provers reached step limit » : lignes 86:13, 86:29 (précondition de `Segment`, `From - 1 <= N`), 89:33 (invariant de boucle à la première itération), 89:49 (dépassement de `I + 1`), 90:33 (invariant non préservé), 92:23 (précondition `From - 1 <= N`). Aucune baseline pour cette unité : 0 finding exigé.
- Tentatives : 2 (prove-unit ; puis `tools/prove.sh cli -- --clean` suivi de prove-unit). Même résultat, 6 vérifications. Ce n'est pas le constat à 4 vérifications de Q-U5b-27, qui portait sur l'ancienne forme UTF-8.
- Hypothèse non vérifiée : le corps est identique à celui de la base, mais le contexte de preuve a changé (`Aclida.CLI.Arguments` n'est plus dans les `with` de la spec). Je n'ai pas prouvé la base pour trancher.

**Options.**
- (1) Exemption `SPARK_Mode Off` sur le seul corps de `Decode_Multi_Value`, par bloc (règle humaine, ADR-0003). Le lot passe, la fonction n'est plus prouvée.
- (2) Entrées dans `tools/proof_baseline/cli.txt` pour ces 6 lignes, décision humaine sur la baseline.
- (3) Je retravaille le corps de la boucle (invariants, sans code défensif) et je relance la preuve. Je ne le ferai pas sans votre accord sur ce point, car le budget de 5 tentatives est presque atteint si on ajoute une variante.

**Question.** Quelle option pour `Decode_Multi_Value` ? Mon défaut si rien n'est tranché : aucun changement de code. Je commite cette question seule et je m'arrête. Le code S1b-2b reste non commité dans le worktree.

**État.** 40 fichiers modifiés non commités, formatés (`gmake format`). Rien commité hors ce fichier de question.

A-U5b-28 — 2026-12-17 — orchestrateur : avant de choisir une option, il faut un verdict. Le corps et
l'instance (`SPARK.Containers.Formal.Unbounded_Vectors (Positive, String_Type)`) sont IDENTIQUES à la base. La base
n'a aucune ligne de baseline pour environment, et les gates VPS successifs du lot n'ont signalé aucun finding dans
cette unité. Or le local n'est pas le verdict (règle 5) : un écart de preuve entre hôtes est déjà connu.
Décision : commiter S1b-2b tel quel, puis faire trancher par `prove-diff-cli` au VPS.
- Si le VPS ne signale aucun nouveau finding dans environment.adb, rien à faire.
- Sinon, Q-U5b-28 sera posée à l'humain avec les findings du VPS. Ses options (1) exemption et (2) baseline sont des
  décisions humaines.

A-U5b-22 — 2026-12-18 — humain (via parent) : (a). Mise à jour de baseline acceptée POUR CE SEUL DÉPLACEMENT.
- Quand : à la clôture, dans un commit dédié produit par `gmake prove-baseline-update`.
- Diff exact de tools/proof_baseline/cli.txt (112 → 111 lignes) :
  - retirer les 3 lignes FIXED : 2 lignes `aclida-cli-command.adb` « … loop invariant » (Current_Id, Sub_Id) et la ligne
    `aclida-cli-command.ads` « Make_Topic » ;
  - ajouter les 2 lignes `aclida-cli-command_lookup.adb` « precondition might fail ».
- Le diff de cli.txt est montré au parent AVANT le commit. Toute autre ligne = nouvelle question.

A-U5b-28, verdict du 2026-12-18 : gate VPS au head 5b116da1 (S1b-2b commité). Toutes les étapes sont à RC 0, sauf
prove-diff-cli, dont les seules lignes sont les 3 FIXED et les 2 NEW de command_lookup (A-U5b-22). AUCUN finding
dans environment.adb : les 6 non-prouvés locaux étaient un écart propre à l'hôte. Q-U5b-28 est close sans action.

## Q-U5b-30 — 2026-12-18 — orchestrateur n°2 (QUESTION de la revue Terra 11d774d9 + point AoRTE du parent) — métadonnées du contexte (S4b, cc90debf)
Contexte : S4b passe `Set/Get/Has_Metadata` d'`Aclida.CLI.Context` en UTF-8. (A) Le commit retire de la partie
publique `Metadata_Entry`, `Metadata_Vector`, `Metadata_Vectors` (énumération, comptage, édition directe de
`Ctx.Metadata` perdus ; aucun usage dans src/exemples/tests/docgen ; le vecteur formel donnait 17 checks non prouvés →
tableau + compteur privés). (B) Capacité `Max_Metadata` (1..64, défaut 16, libs/cli/alire.toml:31) PRÉEXISTANTE : au
(Max_Metadata+1)e `Set_Metadata` d'une clé nouvelle l'appel ne fait rien, sans Pre, Result ni diagnostic
(fa46a80d context.adb:400-419) ; identique après S4b ; atteignable par tout appelant ; classé non conforme AoRTE par
Terra. Options A : (a) accepter, (b) énumération publique en lecture, (c) vecteur public. Options B : (a) report,
(b) Pre prouvable + `Metadata_Count`, (c) statut retourné, (d) magasin non borné. Reco : A(a) + B(b). Envoyée au parent.

A-U5b-30 (humain via parent, 2026-12-18) :
- A = (a) : suppression de `Metadata_Entry` / `Metadata_Vector` / `Metadata_Vectors` acceptée (A9, précédent
  `Exit_Code_Vectors`).
- B = (b) : précondition prouvable sur `Set_Metadata` : `Has_Metadata (Ctx, Key) or else Metadata_Count (Ctx) <
  Max_Metadata` + fonction publique `Metadata_Count` ; plus de perte silencieuse ; adapter les exemples hook_points et
  telemetry_hook et le test Max_Metadata+1 (qui attend désormais la violation de contrat sous -gnata). Écritures du
  framework (argument-vector) : établir la précondition (prouvée ou par construction), sans garde défensive.
- Suite : correctif S4b par un codeur neuf après S4c, puis revue Terra neuve.

## Q-U5b-31 — 2026-12-18 — codeur S4d-1 — preuve de la troncature (A-U5b-2) : lemme de préfixe à boucle, politique d'assertions

Projet Aclida, lot U5b, sous-lot S4d-1 (`Failure_Text` / `Reported_Key` rebasés sur `UTF_8_String`, `Bounded_Failure_Text`).
Aucun code commité ; rien n'est modifié dans le worktree (WIP hors arbre, voir plus bas).

Comportement actuel (inchangé pour l'ASCII) : `Bounded_Failure_Text` coupe à exactement `MAX_FAILURE_TEXT_LENGTH`
(65 536 octets) et ajoute `" [truncated]"`. Sur du texte multi-octets (« é » = 2 octets), la coupe peut tomber au milieu
d'un caractère : le résultat n'est pas UTF-8 bien formé.

Décisions déjà prises (non rediscutées) : A-U5b-2 (Post : longueur ≤ MAX ; entrée qui tient = identité ; sinon
préfixe UTF-8 complet le plus long jusqu'à `MAX − 12`, puis marqueur, sans frontière dans `p+1 .. B`) ; O-U5b-20 ;
A-U5b-10 (`Ghost`, `Post`, `Loop_Invariant => Ignore` réservé à `Aclida.CLI.Value_Slices`).

Ce qui bloque. La Post impose que `Text(1..p) & marqueur` soit bien formé (prédicat dynamique de `Failure_Text`). Pour
un texte bien formé, « le préfixe jusqu'à une frontière est bien formé » ne se démontre que par récurrence sur les
offsets : un lemme à boucle dont l'invariant est quantifié (`for all O in 0 .. Offset => Is_Covered (...)`, même forme que
`Aclida.UTF_8.Lemma_Concatenation`). Ce lemme se prouve en principe. Mais sans `Assertion_Policy` il s'exécute sous
`-gnata` (libs/cli et libs/common) : la vérification de l'invariant est O(p) à chaque tour, donc O(p²) ≈ 2·10⁹
évaluations pour p ≈ 65 524 (estimation, à mesurer). Chaque troncature d'un texte de 65 536 octets rendrait la suite de
tests inutilisable. Ce qui se prouve sans boucle : la coupe `Kept_Octets` (la frontière la plus proche de B, à trois
octets près), sauf un point d'étape de preuve (step limit) qui se résout par assertions intermédiaires.

Options :
- (a) Une nouvelle unité privée `Aclida.CLI.Failure_Cut` (SPARK On spec et corps) avec `Assertion_Policy (Ghost, Post,
  Loop_Invariant => Ignore)`, comme Value_Slices. Coût à l'exécution : nul. Exige de lever la règle « aucune autre unité »
  de A-U5b-10 (à inscrire au backlog U7 avec ADR-0046). Réversible.
- (b) Ajouter le lemme de préfixe à `Aclida.CLI.Value_Slices.Lemmas` (même famille, politique déjà acceptée, sans borne
  `MAX_INPUT_LENGTH` puisque le préfixe n'en a pas besoin). Coût : élargit une unité déjà chargée ; la politique s'applique
  par la règle de déclaration des unités enfants. Réversible.
- (c) Garder la politique par défaut (sans `Ignore`) et accepter le coût O(p²) sous `-gnata`. Mesures à faire ; probablement
  inacceptable pour les tests de troncature à 65 536 octets.

Recommandation : (b), puisque la politique de Value_Slices est déjà acceptée et que le lemme est le frère de
`Lemma_Slice_Well_Formed`. (a) si l'humain préfère une unité dédiée.

Effet sans réponse : S4d-1 reste bloqué sur la preuve de `Bounded_Failure_Text` ; S4d-2 (propagation aux diagnostics,
hooks et `Report_Error`) n'est pas commencé. Les autres sous-lots ne dépendent pas de S4d-1. État du worktree : HEAD
e9f9012b inchangé. WIP (non commité, non prouvé) : `/tmp/u5b-s4d1/aclida-cli-failure_cut.{ads,adb}` (`Kept_Octets` et
le lemme de préfixe à corps nul, qui échoue à la preuve comme prévu).

## Q-U5b-32 — 2026-12-18 — codeur S4b (fix présence) — Post « Has_Metadata (Ctx, Key) » de `Set_Metadata` : la preuve exige une propriété UTF-8 de `Simple_Lower`

Projet Aclida, lot U5b, sous-lot S4b (métadonnées du contexte, `Set_Metadata`). Constat de la revue Terra r2 (P1) : après
`Set_Metadata (Ctx, "k", v)`, un appelant ne peut pas déduire `Has_Metadata (Ctx, "k")`, donc ne peut pas établir la
précondition d'un second `Set` à pleine capacité. Le finding est fondé (CONFIRMED).

Comportement actuel (HEAD aa97c658, rien n'est commité) : la Post ne garantit que le compteur. Exemple : store plein
(`Max_Metadata` entrées), `Set_Metadata (Ctx, "Licence", "x")` sur une clé nouvelle est refusé par la précondition ; sur une
clé existante en casse différente (`"license"` présente), la Post ne dit pas que la clé est trouvée.

Ce qui a été tenté (la Post de présence est prouvée sur la Post de `Set_Metadata` et `Store_Metadata`, sans Assume, sans
budget, sans baseline) :
1. `Has_Metadata` dans la Post directement : « provers reached step limit » sur `Set_Metadata` (contexte entier).
2. Recherche sur `Metadata_Store` seul (et non sur `Execution_Context`) : `Find_Metadata (Store, Key)` ; écriture déplacée
   dans `Store_Metadata` (petite unité sur le store) : Post `Find > 0` et compteur, prouvées.
3. Comparaison par `Simple_Lower (Key)` des deux côtés : la congruence `Value (E.Key) = Key ⇒ Simple_Lower (Value (E.Key))
   = Simple_Lower (Key)` dépasse la limite de pas, même dans une petite unité.
4. Forme minuscule stockée à l'écriture (`Lower`, comparaison d'égalités de chaînes exactes, sans congruence). Seul point
   restant (ligne `aclida-cli-context.adb:344`, prédicat) : `Simple_Lower` renvoie un `String` ; stocker `Lower` exige un
   `UTF_8_String` bien formé (prédicat dynamique de `Aclida.UTF_8.UTF_8_String`), et la Post de `Simple_Lower`
   (`libs/common/src/aclida-utf_8-case_mapping.ads`) ne dit que la longueur et le premier indice. Le prouveur ne peut donc
   pas établir la validité du résultat.

Décisions déjà prises (non rediscutées) : A-U5b-30.B (précondition de capacité, `Metadata_Count` publique), A-U5b-10, ADR-0045,
interdits (Assume, budget, Assertion_Policy, baseline, code défensif).

État du WIP (hors commit) : patch `/tmp/u5b-s4b-fix2/wip-presence.patch` (2 fichiers : `aclida-cli-context.ads/.adb`).
Build libs/cli : 0. Tests : 3197 réussis, 0 échec (compte inchangé). `gmake prove-unit` sur context.adb : 1 finding (le
prédicat ci-dessus), la Post de présence de `Set_Metadata` est prouvée.

Options (le choix est à faire par l'humain) :
- (a) Ajouter à `Aclida.UTF_8.Case_Mapping.Simple_Lower` (libs/common) une Post « S bien formé ⇒ résultat bien formé » et
  prouver le corps dans common. Pas de nouvelle fonction publique ; change le contrat d'une fonction publique de common ;
  preuve à refaire dans common (la marche de casse est lourde pour le prouveur : risque de limite de pas). Coût : un sous-lot
  dédié dans common. Réversible (retirer la Post).
- (b) Ajouter dans common une fonction publique `Lower_Key (S : UTF_8_String) return UTF_8_String` avec la même Post. Même coût
  de preuve, plus d'API publique. Réversible, mais plus de surface.
- (c) Ne pas ajouter la présence à la Post : garder la Post actuelle (compteur) et faire porter la présence par les tests
  à l'exécution (ce que le code fait déjà) ; le finding P1 est alors accepté comme écart documenté. Coût nul ; le contrat
  ne prouve pas le re-Set à pleine capacité pour un appelant SPARK.
- (d) Revenir à la comparaison d'origine (`Simple_Lower` des deux côtés, sans stockage) et ne prouver que le compteur : même
  résultat que (c), plus de code à maintenir.

Recommandation : (a). C'est le plus petit changement de contrat (une Post, sans API nouvelle), et il corrige la cause (la
validité UTF-8 de la casse). Si le sous-lot dans common ne se prouve pas, (c) est le repli honnête, avec le finding P1 noté
comme écart dans le rapport de revue.

Effet sans réponse : rien n'est commité pour S4b-fix ; HEAD reste aa97c658 (code 49a35393) avec la Post de compteur seule,
le finding P1 reste ouvert. La gate VPS n'est pas lancée. Le WIP reste dans le worktree et dans le patch ci-dessus.

## Q-U5b-34 — (numéro 33 déjà pris par l'orchestrateur, renuméroté) — 2026-12-18 — codeur S4d-2 — preuve bloquée : troncature UTF-8 de `Aclida.CLI.Context` (`Failure_Text`, `Reported_Key`)

Lot : S4d-2, passage de `Failure_Text` et `Reported_Key` (`aclida-cli-context.ads`) en UTF-8, avec `Bounded_Failure_Text`
et la seconde découpe d'`Append_Failure_Text` branchés sur `Aclida.CLI.Failure_Cut` (A-U5b-2). Base : `b9ecac1a`.

Comportement actuel avec le WIP : fonctionnel. `gmake build` dev et release, les tests (3208 / 3208, dont 9 nouveaux aux valeurs
exactes : coupes de 2, 3 et 4 octets, frontière, texte déjà marqué, NUL, non-ASCII bout en bout, 300 000 octets) et
l'exemple `telemetry_hook` passent. Le blocage est la preuve de `libs/cli/src/aclida-cli-context.adb` : `gmake prove-unit`
donne 0 erreur SPARK, mais 51 vérifications non prouvées (« provers reached step limit »). Avant le lot, ce fichier n'a pas
de finding (il n'est pas dans `tools/proof_baseline/cli.txt`) : ce sont 51 NEW. `failure_cut.adb` est prouvé (0 finding).

Ce qui a été essayé (trois tentatives) :
1. Invariant de borne sur la vue partielle (`type Failure_Text is private with Type_Invariant => ...`) : rejeté par SPARK
   (« type invariant on private_type_declaration … not allowed », SPARK RM 7.3.2).
2. Invariant sur la vue complète (`record Text : Stored_String end record with Type_Invariant => Length (Text) <= MAX`),
   lecteurs à Post `<= MAX` : 0 erreur SPARK, 51 vérifications non prouvées (step limit sur `Length` de `Stored_String`,
   à l'appel de `To_Failure_Text`, au défaut des records, au retour de `Create_Context`).
3. Plus les Post des constructeurs (`Failure_Text_Length (To_Failure_Text'Result) = Octets'Length`, idem `Reported_Key`) :
   toujours 51. Les pas se consomment sur la longueur de `Unbounded_String` que `Stored_String` expose.

Décisions déjà prises (non rediscutées) : A-U5b-2 (Post de la troncature, `Failure_Cut.Cut` et `Kept_Octets` réutilisés),
O-U5b-20 (`Failure_Text` / `Reported_Key` en UTF-8, bornes dans les contrats), O-U5b-21 (lemmes `Ghost => Static` ; ici le
lemme `Lemma_Concatenation` de `libs/common` est `Ghost` non `Static` : il ne se lie pas depuis `Context`, donc la
concaténation passe par `Stored_String.Append`, sans appel ghost), conversion totale `Text_Seam.Message_Text_Of` avant
troncature (A-U5b-23, avec la rebase à la borne 1 dans le contrat). Aucun `Assume`, aucun budget, aucune baseline touchée.

Options :
(a) Longueur explicite : ajouter à `Failure_Text` et `Reported_Key` un champ `Octets : Natural` à côté du texte stocké ;
    invariant `Octets <= MAX` (entier, prouvé sans le prouveur de chaînes) ; lien `Length (Text) = Octets` dans les Post des
    constructeurs et des mutateurs. Coût : un changement de forme des deux types privés, une passe de preuve (≈ 6 min par
    tentative). Réversible (rien d'autre n'est visible du public).
(b) Tampon borné `String (1 .. MAX)` + longueur, sans `Unbounded` : preuve plus simple, mais 65 536 octets par champ et par
    copie d'`Execution_Context` (Create, `Execution_State` des middlewares) ; coût mémoire et temps ; difficile à revenir.
(c) Accepter les 51 vérifications comme écart NEW de `prove-diff` pour `context.adb` : ratchet de baseline, interdit à
    l'agent ; décision humaine.
(d) Abandonner la borne d'invariant et ne garder que les contrats : non prouvable (un lecteur ne peut pas établir `<= MAX`
    sans invariant). Écarté, cité pour complétude.

Recommandation : (a). C'est le plus petit changement qui retire la chaîne de longueurs de `Stored_String` du chemin de preuve,
et il ne touche pas au public.

Effet sans réponse : le lot S4d-2 reste WIP. Rien n'est commité (HEAD reste `b9ecac1a`) ; la gate VPS n'est pas lancée. Le
patch du WIP est `/tmp/u5b-s4d2/wip.patch` (1470 lignes, base `b9ecac1a`), les journaux de preuve sont dans `/tmp/u5b-s4d2/`.
Le worktree garde ce WIP non commité pour reprise.

## Q-U5b-33 — 2026-12-18 — orchestrateur n°2 (DIVERGENCE avec la revue Terra r3 add9194e) — S4b : preuve de la Pre de `Set_Metadata` pour une clé équivalente sans casse
Contexte : S4b (métadonnées du contexte, 7a38c757, gate VPS vert hors A-U5b-22). La Post de `Set_Metadata` garantit
compteur, `Has_Metadata (Ctx, Key)` et `Get_Metadata (Ctx, Key) = Value` (prouvés) : `Set ("ka")` puis, magasin plein,
`Set ("ka")` se prouve sans test. Terra r3 (P1, DO NOT SHIP) : avec une orthographe équivalente sans casse
(`Set ("KA")` après `Set ("ka")`, magasin plein), l'appelant ne peut pas prouver la Pre SANS test, aucun contrat
public ne liant « ka » et « KA » (comparateur privé) ; exige une frontière de preuve publique. Orchestrateur (avis
formé après lecture de Terra) : A-U5b-30.B satisfaite, la Pre se prouve en testant `Has_Metadata (Ctx, "KA")` d'abord
(exemples hook_points/telemetry_hook) ; le cas sans test exige une API publique nouvelle.
Options : (a) [reco] accepter 7a38c757 et documenter (coût 0, réversible) ; (b) fonction ghost publique
`Same_Metadata_Key` + Post quantifiée (~0,5–1 j, preuve incertaine, API ghost) ; (c) fonction publique
`Normalized_Key` + Post (~1 j, API exécutable). Envoyée au parent le 2026-12-18. S4b : 2 refus en revue → prochain
correctif éventuel : Sonnet neuf.

## Q-U5b-35 — 2026-12-19 — orchestrateur n°2 (avis Astra a657bc63) — S5 Validation : capacités et primitive obsolescente
Point 1 : chaîne de validateurs et agrégat d'erreurs à capacité configurable (défaut 16 et 32, libs/cli/alire.toml:29) ;
au dépassement l'élément est refusé mais signalé par `Is_Truncated` (tests aclida_validation_tests.adb:154, :305) ;
Validate_All peut produire plus d'erreurs que de places. (a) [reco] garder (borne documentée + diagnostic), coût 0 ;
(b) aligner sur A-U5b-30 (Pre + compteur), ~1 j.
Point 2 (DIVERGENCE Astra / orchestrateur) : `Get_Referenced_Arguments` (effect_interface.ads:143) et `String_Type_Array`
: Astra propose de supprimer ; orchestrateur : garder et migrer (vecteur UTF-8 ordonné, ~0,5 j). (a) garder [mon avis] ;
(b) supprimer. Envoyée au parent le 2026-12-19. Sans réponse : S5a/S5b démarrent ; S5c/S5e attendent.

## Q-U5b-36 — 2026-12-19 — codeur S5a — les profils UTF-8 de `Validation.Descriptions` cassent la compilation hors S5a (ESCALADE)
Lot : S5a (famille descriptions : `Description`, `Value_Vectors`, callbacks de `Walk`), forme décidée O-U5b-24.
Changement fait en WIP (non commité) : les constructeurs `Equal`, `Not_Equal`, `Less`, `Less_Or_Equal`, `Greater`,
`Greater_Or_Equal`, `In_Range`, `Length_*`, `Starts_With`, `Ends_With`, `Contains`, `Only_Characters`,
`Without_Characters`, `Fail` prennent `Aclida.UTF_8.UTF_8_String` (et non plus `String_Type`) ; les nœuds stockent les
textes en `Stored_String` ; `Value_Vectors.Vector` devient un vecteur privé UTF-8 sans plafond (`Value_Vector` = enregistrement
privé autour de `Ada.Containers.Vectors` d'éléments `Stored_String`, avec `Element`/`Append` typés) ; les callbacks de
`Walk` reçoivent UTF-8. Ces constructeurs et ces callbacks sont des profils publics : O-U5b-24 interdit de garder
`String_Type` dans les profils (pas de surcharge).
Ce qui casse : le compilateur (`alr build -- -j2 -k`) échoue dans trois unités hors S5a, sans aucune erreur dans
`Validation.Descriptions` ni dans son client de sérialisation (qui compilent) :
- `libs/cli/src/aclida-cli-validation-typed_constraints.adb` : 56 appels (lignes 366 à 388) passent des `String_Type`
  (`Value`, `Image (Self.Min_Value)`, `Image (Self.Max_Value)`) à `Dsc.Less`, `Dsc.Equal`, `Dsc.In_Range`, etc. (S5b/S5c) ;
- `libs/cli/src/aclida-cli-types-constrained-strings.adb` : 26 appels (lignes 2853 à 2919) passent `Self.Expected`,
  `Self.Pattern`, `Self.Char_Set`, `Values` à `Dsc.Equal`, `Dsc.One_Of`, `Dsc.Starts_With`, `Dsc.Only_Characters`, etc.
  (famille contraintes chaîne, hors S5a) ;
- `libs/cli/src/aclida-cli-validation-concrete_effects.adb:703` : `Dsc.Fail (Self.Custom_Message)` ; `Custom_Message`
  est un `String_Type` (concrete_effects.ads:291), que la ligne S5c rend privé en UTF-8.
Exemple de comportement actuel : `Dsc.Less (Arg, Image (Min))` stocke l'image en `String_Type` ; après le changement,
l'appelant doit fournir du UTF-8 : aucun appelant de S5a ne peut le faire sans toucher ces trois fichiers.
Décisions déjà prises : O-U5b-24 (forme S5a) ; A-U5b-23 (la conversion String_Type → UTF-8 en production passe seulement
par `Aclida.CLI.Text_Seam.Message_Text_Of`, total, sans précondition ; jamais `To_UTF_8` direct) ; A-U5b-30 (pas de
capacité nouvelle sans Pre prouvable) ; interdit de surcharges `String_Type` des profils publics.
Options :
(a) [reco] Adapter les 84 appels des trois unités dans le même sous-lot que S5a, par `Text_Seam.Message_Text_Of`
    (conversion totale, A-U5b-23), sans toucher autre chose. Coût : mécanique, environ 1 à 2 heures, plus preuve
    d'unité sur les trois fichiers. Réversible : les conversions disparaissent quand S5b, S5c, S5e migrent leurs
    appelants. Effet : un état intermédiaire compile, conforme à la règle du découpage.
(b) Réordonner : migrer les profils de S5a avec les appelants de S5b à S5e en un seul sous-lot. Coût : lot énorme,
    hors règle « chaque sous-lot compile » ; à éviter.
(c) Garder les constructeurs en `String_Type` en S5a (conversion interne vers UTF-8 dans `Descriptions`) et migrer les
    profils plus tard. Coût : faible, mais contredit le critère « plus de String_Type dans les profils publics de la
    famille descriptions » et reporte la dette.
Choix secondaire à confirmer (déjà appliqué en WIP) : le client de sérialisation garde son émetteur en `String_Type`
(sortie inchangée) et convertit à la frontière d'émission avec `To_String_Type` (String → String_Type, comme
`Emit_Image`) ; à remplacer par l'émetteur UTF-8 lors d'un lot ultérieur.
WIP : `/tmp/u5b-s5a/s5a-wip.patch` (417 lignes, base 0cd32f23) ; journal de build `/tmp/u5b-s5a/build-wip.log`. Le
worktree garde le WIP non commité (3 fichiers : descriptions.ads, descriptions.adb, command-serialization.adb) pour
reprise. Rien n'est commité ni prouvé ; les tests et `prove-unit` n'ont pas été lancés (libs/cli ne compile pas encore).
Effet sans réponse : S5a reste en WIP, aucun commit S5a ; S5b à S5e, qui dépendent de la même décision, attendent.

A-U5b-33 (humain via parent, 2026-12-19) = (c) : fonction publique EXÉCUTABLE `Normalized_Key (K : UTF_8_String)
return UTF_8_String` (même relation que le comparateur actuel O-U5b-22 : deux clés sont la même clé ssi leurs
Normalized_Key sont égales) ; Post de Set_Metadata exprimée sur la clé normalisée, de sorte qu'un appelant prouve la Pre
SANS test pour toute orthographe équivalente (Set "ka" puis, magasin plein, Set "KA"). Contraintes : prouvé sans
Assume/Annotate/budget/baseline ; AoRTE (bien-formation UTF-8 du résultat — si elle exige de toucher libs/common ou une
autre API publique : question humaine) ; tests « Été »/« été »/« ÉTÉ », réécriture à pleine capacité avec autre casse,
sans test préalable dans un programme SPARK de test si possible. Escalade : codeur Sonnet neuf (S4b : 2 refus). Avis
Astra aveugle sur la forme AVANT code.

## Q-U5b-37 — 2026-12-19 — orchestrateur n°2 (avis Astra aveugle 347a0cf3) — A-U5b-33 exige de toucher libs/common
Faits : `Simple_Lower` (libs/common/src/aclida-utf_8-case_mapping.ads:127) ne garantit que bornes et longueur, pas la
bien-formation UTF-8 du résultat → Normalized_Key en UTF_8_String exige une Post nouvelle dans libs/common
(`if Is_Well_Formed (S) then Is_Well_Formed (Simple_Lower'Result)`, 1–2 j, preuve incertaine) ; même alors, l'égalité
normalisée de deux LITTÉRAUX (« ka »/« KA ») n'est pas prouvable statiquement (table Unicode opaque) : test seulement.
Options : (a) modifier libs/common + forme Astra (~2–3 j) ; (b) Normalized_Key en octets (String) dans cli (~1 j,
écart à A-U5b-33) ; (c) [reco] revenir à 7a38c757 documenté, renforcement de Simple_Lower au backlog. Envoyée au
parent le 2026-12-19. S4b bloqué, rien codé.

## Q-U5b-38 — 2026-12-19 — codeur S4d-fix (revue Terra r1 de S4d, b993e4ae) — contrat public de la troncature et borne de la clé

Faits (commit de départ 90dde345, aucun commit créé ; WIP : /tmp/u5b-s4d-fix1/wip-libs.patch) :
- P3-S4D-03 : fait. Le test `Test_Full_Dedupe_Key_Does_Not_Raise` est renommé `Test_Long_Append_Sequence_Does_Not_Raise` et son commentaire dit ce qu'il prouve (la série remplit le message, pas la clé).
- P1-S4D-01 (contrat public) : fait côté lib. `Is_Prescribed_Cut` reste ghost public, avec une `Post` complète (préfixe, marqueur, frontière, maximalité). Un lemme privé `Failure_Cut.Lemma_Cut_Prescribed` la prouve à partir du `Post` de `Cut`. Un client SPARK public-contrat prouve le cas tronqué (`Aclida.CLI.Context_Contract_Client`, 0 finding).
- P1-S4D-02 (garde `Append_Key`) : NON résolu. La borne de la clé (K ≤ E1 + L + 4 tant que non tronqué) est un invariant d'état. Le compilateur refuse `Type_Invariant` sur `Execution_State` (type public). Il faudrait mettre `Error_Msg`, `Later_Error_Msg`, `Later_Truncated`, `Reported_Texts` dans un type privé à invariant. `State` est un composant public de `Execution_Context` (lu par `aclida-cli-context-observation`, par les tests).
- Blocage nouveau sur P1-S4D-01 : la `Post` publique de `Bounded_Failure_Text` (qui appelle `Is_Prescribed_Cut`) fait passer `aclida-cli-execution.adb:347` (précondition de `&`) en « provers reached step limit » (NEW, baseline 0). Diagnostic : sans l'atome dans cette `Post`, execution.adb passe à 0 finding. Vérifié après `tools/prove.sh cli -- --clean`.
- Tests : 3210 réussis, 0 échec, RC 0 (sur le WIP). Durée isolée du test à taille réelle non mesurée (le binaire n'accepte pas de filtre ; suite complète 3 min 15 s).
- Gate VPS non lancé : disque `/` à 0 Go libres (`df -h /` lu le 2026-12-19). Pas de commit, donc pas de gate.
- Workflow : `workflow/utf8-u5b/notes.md` est modifié dans le worktree par un autre agent (non commité par moi).

Options :
1. P1-S4D-01 / execution : (a) garder l'atome dans la `Post` de `Bounded_Failure_Text` et réécrire `Join_Failure_Message` (execution.adb:336-350) pour alléger sa VC (non testé) ; (b) sortir la forme de la `Post` publique et l'exposer par une fonction publique non ghost (ajout d'API).
2. P1-S4D-02 : (a) type privé à invariant pour les quatre champs de dédoublonnage, avec accesseurs ; le champ public `State.Error_Msg` etc. disparaît (changement de forme publique de `Execution_State`) ; (b) garder la garde de capacité comme code défensif, exception humaine explicite (contraire à la règle AoRTE « pas de garde défensive »).

Reco : 2(a) et, pour 1, tester d'abord 1(a) (petit, sans API) avant de choisir 1(b). Décision humaine requise pour 2 (forme publique de `Execution_State`). Rien n'est commité tant que execution.adb reste en NEW.

A-U5b-35 (humain via parent, 2026-12-19) : 35.1 = (b) aligner les capacités de Validation sur A-U5b-30 : Pre prouvable
sur les ajouts directs à la chaîne de validateurs et à l'agrégat d'erreurs (+ compteur public), `Is_Truncated`
conservé SEULEMENT pour la collecte interne de Validate_All, tests 154/305 adaptés ; avis Astra avant code (→ O-U5b-26).
35.2 = (a) `Get_Referenced_Arguments` et `String_Type_Array` GARDÉS et migrés (vecteur UTF-8 ordonné).
O-U5b-23, -24, -25 : pas de veto du parent.

## Q-U5b-39 — 2026-12-19 — orchestrateur n°2 (P2 bloquant de Terra r1 S5a 6680eaa0) — `Value_Vectors` réduit
S5a (2b41ecf1) : `Value_Vectors` privé n'offre que Empty_Vector, Length, Is_Empty, Element, Append (avant : instance
publique d'Ada.Containers.Vectors : curseurs, `for V of`, `&`, Clear, Replace_Element…) ; aucun usage des opérations
retirées ; s5-design.md disait de les conserver. Options : (a) [reco] accepter et corriger s5-design.md ; (b) restaurer
itération et `&` (~0,5 j) ; (c) surface complète (~1 j). Envoyée au parent.

## Q-U5b-40 — 2026-12-19 — orchestrateur n°2 (avis Astra aveugle f8af1669) — S5e : Bind_Shortcuts, 2e collecte interne
`Root_Command.Bind_Shortcuts` (root_command.ads:549, :577, :2381 ; .adb:655, :689, :7560) ajoute l'échec de chaque
fournisseur de raccourcis (nombre non borné) à un agrégat `in out` qui peut arriver plein, et doit continuer après un
échec ; la Pre de A-U5b-35.1 sur Add_Error casserait ce parcours. Options : (a) [reco] collecte interne privée comme
Validate_All (ajout si possible, sinon Is_Truncated) ; (b) Pre de dimensionnement sur Bind_Shortcuts ; (c) arrêt au
premier échec à plein. Envoyée au parent.

## Q-U5b-41 — 2026-12-19 — orchestrateur n°2 (FAIT DÉMENTI, avis Astra aveugle 8bb24480, suite de Q-U5b-38) — S4d
La garde « clé de déduplication ≤ 262 144 » d'Append_Failure_Text (72f5b85f context.adb:607-612), classée
inatteignable par Terra r1 S4d (P1-S4D-02), est ATTEIGNABLE par l'API publique (réaffecter `State.Error_Msg :=
Empty_Failure_Text` entre quatre appels de 65 536 octets → 262 152) ; au-delà la clé n'est pas allongée (perte de
déduplication silencieuse). Champs : Error_Msg, Later_Error_Msg, Later_Truncated, Reported_Texts (lus par Observation
et des tests ; initialisés par 2 agrégats de middleware_chain.ads:90-113). Options : (a) [reco Astra + moi] regrouper
les 4 champs dans un composant privé à invariant (lecteurs publics, opérations cohérentes ; perte : réaffectation
isolée), garde supprimée, borne prouvée, ~1 j ; (b) Pre publique sur Append_Failure_Text/Set_Error/Record_Failure
(~1–2 j, cascade) ; (c) garder la garde documentée (perte silencieuse). Envoyée au parent. (Q-U5b-38 du codeur
b9166ba0, ci-dessus, est la question d'origine ; son point 2 est réglé : helper Join_Bounded.)

A-U5b-37 (humain via parent, 2026-12-19) = (c) : S4b revient à l'état 7a38c757 (Post Has/Get sur la clé exacte,
prouvée ; pour une autre casse l'appelant teste Has_Metadata d'abord), documenté dans la spec de Set_Metadata ;
A-U5b-33 (Normalized_Key) ABANDONNÉE ; renforcement de Simple_Lower (Post de bien-formation + idempotence) → backlog
libs/common. Clôture de S4b par une revue Terra neuve (7a38c757 + commentaire de spec).
A-U5b-39 (humain, 2026-12-19) = (c) : Value_Vectors garde la SURFACE COMPLÈTE d'Ada.Containers.Vectors (curseurs,
for-of, &, Clear, Replace_Element, First/Last_Element, Find, Insert/Delete…) en UTF-8 sur le vecteur privé ; preuve
complète (pas d'Assume/budget/baseline) ; avis Astra sur la forme avant code.
Q-U5b-40 (humain, 2026-12-19) : pas encore de choix ; l'humain demande si l'agrégat d'erreurs (et la chaîne de
validateurs ?) peut être NON BORNÉ tout en restant prouvable → instruction par Astra aveugle, puis question
autoportante.
A-U5b-41 (humain, 2026-12-19) = (a) : Error_Msg, Later_Error_Msg, Later_Truncated, Reported_Texts regroupés dans UN
composant privé copiable à invariant (clé ≤ somme bornée des textes), lecteurs publics + opérations
initialiser/ajouter/effacer ; garde supprimée, borne prouvée ; les 2 agrégats internes de middleware_chain migrent.

## Q-U5b-43 — 2026-12-19 — codeur A-U5b-41 (fix S4d) — finding de preuve NEW sur Set_Metadata après regroupement des champs de déduplication

Fait (non commité, WIP dans /tmp/u5b-s4d-fix2/wip-A-U5b-41.patch + fichiers nouveaux copiés à côté) :
- A-U5b-41 implémenté : les quatre champs (premier texte, textes ultérieurs, indicateur de troncature, clé) sont un
  composant privé `Failure_Record` (wrapper public dans `Aclida.CLI.Context`, contenu dans la nouvelle unité privée
  `Aclida.CLI.Failure_Messages`). Invariant de type : clé ≤ somme bornée des textes hors troncature ; troncature ⇒
  premier texte non vide et clé ≤ 196 614. Garde `Append_Key` supprimée ; la borne est prouvée (unité : 0 finding).
- Lecteurs publics : `First_Failure_Text`, `Later_Failure_Text`, `Is_Later_Truncated`, `Dedupe_Key` ; opérations :
  `Empty_Failure_Record`, `Set_First_Failure`, `Add_Failure_Text`, `Clear_Failure_Record`.
- Tests : suite complète 3216 réussis, 0 échec (3215 au HEAD + un test de borne de clé par l'API publique).
  Commit d'étape 0 fait : e9014f91 (style, test de conditions/effets).

Blocage : `gmake prove-diff` (cli, capture -k) signale 1 finding NEW dans `aclida-cli-context.ads` : la Post de
`Set_Metadata` (contrat S4b, A-U5b-37, corps et contrat inchangés) `Get_Metadata (Ctx, Key) = Value` passe à
« provers reached step and memory limit » dès que `Execution_State` contient le composant `Failure`. Elle passe à HEAD.
Cause non isolée. Essais : unité privée séparée (fait) ; retrait des Post redondants ; lecteurs en String ; constante
→ fonction ; retrait des Post internes des lecteurs (fait régresser `Left'First = 1` et `Haystack'First = 1`, rétabli).
Le prouveur ne voit pas de lien direct avec le corps de Set_Metadata (il ne touche que Ctx.Metadata).

Autre point, non causé par ce lot à ma connaissance : 8 findings NEW dans `aclida-cli-command_lookup.adb` et
`aclida-cli-environment.adb`. Ces unités ne dépendent pas de Aclida.CLI.Context. À vérifier sur la gate VPS contre
HEAD (écart d'environnement de preuve ?) ; je n'ai pas pu rejouer HEAD ici dans le budget.

Options (décision humaine : le contrat S4b et la baseline ne sont pas à moi) :
(a) [reco] Reformuler la Post de Set_Metadata en deux (ou un lemme ghost) sans changer le contrat : la clé existante
    et la clé nouvelle, séparément, ce qui réduit la VC. Touche S4b, donc accord humain.
(b) Accepter le finding comme connu : mise à jour de tools/proof_baseline/cli.txt dans un commit dédié, réservé à l'humain.
(c) Exposer `Failure_Record` avec son invariant visible (type public, sans unité privée) : contredit A-U5b-41 (privé)
    et rouvre la pollution de context.adb.

Demande : choisir (a) ou (b) pour Set_Metadata ; confirmer si les 8 NEW de command_lookup/environment sont un écart
d'environnement (vérification par la gate VPS). Aucun commit du fix n'a été fait : l'état n'est pas prouvé.

A-U5b-42 (humain via parent, 2026-12-19) = (a) : Value_Vectors = sous-ensemble PROUVABLE (remplace A-U5b-39) : for-of
via Iterable (y c. reverse), curseurs First/Last/Next/Previous/Has_Element, Element (index et curseur),
Replace_Element, &, Clear, First/Last_Element, Find/Contains, Insert/Delete/Append/Prepend ; sans
Ada.Iterator_Interfaces, indexation V (I), types Reference, Generic_Sorting ; preuve complète.
A-U5b-40 (humain via parent, 2026-12-19) = (a) : agrégat BORNÉ, deux collectes internes : A-U5b-35.1 inchangée pour
les ajouts directs ; Bind_Shortcuts et Validate_All partagent un ajout interne privé qui garde les premières erreurs,
lève Is_Truncated et poursuit ; aucun changement d'API.
Réponse orchestrateur à Q-U5b-43 (codeur 781f573a) : pas de question humaine ; reformulation de preuve à contrat
public identique autorisée ; résolu par le codeur Sonnet eb87613b en sortant le magasin de métadonnées dans l'unité
privée `Aclida.CLI.Metadata_Table` (14769f76, contrats publics inchangés, 0 finding). Les 8 NEW locaux de
command_lookup/environment : écart d'environnement local (Q-U5b-28), verdict au gate VPS.

## Q-U5b-44 — 2026-12-19 — orchestrateur n°2 (codeur 672b6b6f + Terra aveugle 2ea89c28) — Value_Vectors : Find « première occurrence » inexprimable
Revue Terra r2 S5a : P1 VV-001 (cadre de Replace_Element par curseur), VV-002 (& : longueur seule), VV-003 (Next sans
succession ; Find sans première occurrence). WIP : VV-002 corrigé ; VV-003 : avec la liste fermée A-U5b-42, « première
occurrence » et « Next = position suivante » sont INEXPRIMABLES (curseur privé, aucune fonction curseur → index ;
seulement Previous (Next (P)) = P). Options : (a) [reco Terra + moi] ajouter `To_Index (Position : Cursor) return
Natural` (standard Ada.Containers.Vectors) ; (b) fonction ghost publique de position ; (c) retirer la promesse du
commentaire de Find. VV-001 : codeur Sonnet, cadre sur les curseurs de Container'Old, sans changement d'API. Envoyée au
parent ; S5a ouvert.

## Q-U5b-45 — 2026-12-19 — codeur S5e — où loger la collecte interne partagée (A-U5b-40) ? (ESCALADE, aucun code modifié)

Contexte : lot U5b, sous-lot S5e (validateurs simples, chaîne, agrégat `Aclida.CLI.Validation`, capacités de O-U5b-26).
A-U5b-40 = (a) : `Validate_All` (dans `aclida-cli-validation.adb`) et `Root_Command.Bind_Shortcuts`
(`aclida-cli-commands-root_command.adb`, collecte `Shortcut_Errors` ligne ~7560) doivent partager UN ajout INTERNE
PRIVÉ : ajouter si une place reste, sinon lever `Is_Truncated` de l'agrégat, garder les premières erreurs, poursuivre.
Aucun changement d'API publique pour ces deux opérations.

Problème : la Pre publique de `Add_Error` (Error_Count < Max_Errors, O-U5b-26) interdit l'ajout direct dans ces deux
chemins. Le partage exige une primitive accessible à `Aclida.CLI.Validation` ET à `Aclida.CLI.Commands.Root_Command`.
Or `Aggregate_Result` est PRIVÉ dans `aclida-cli-validation.ads` : une unité privée enfant de `Aclida.CLI.Validation`
ne peut pas être withée par `Root_Command` (qui n'en est pas un descendant), et son type privé n'est visible que dans
les unités descendantes de `Validation` ou dans son corps.

Options :
- (a) [reco codeur] Unité privée NON-enfant de `Validation` : `private package Aclida.CLI.Validation_Collection`
  (enfant de `Aclida.CLI`, visible par tous les descendants d'`Aclida.CLI`, précédent `Aclida.CLI.Metadata_Table` du
  A-U5b-43). Y déplacer la déclaration complète de `Aggregate_Result` (et son `Error_Storage`) ; `Aclida.CLI.Validation`
  la réexporte par type privé. Aucune API publique nouvelle. Coût : restructuration du type privé, toutes les unités qui
  lisent `Aggregate_Result` restent inchangées (opérations publiques conservées). Réversible.
- (b) Opération PUBLIQUE nouvelle dans `Aclida.CLI.Validation` (ex. `Add_Error_Or_Truncate`), appelée par
  `Bind_Shortcuts`. Simple, mais ajoute une API publique non planifiée : décision humaine selon le consensus du lot.
- (c) Boucle privée dupliquée dans `root_command.adb` (sans primitive partagée) : contraire à « UN ajout interne partagé »
  de A-U5b-40. Non recommandé.

Sans réponse : rien n'est modifié ni commité ; le lot S5e reste bloqué entier (la Pre de `Add_Error` casserait
`Bind_Shortcuts` au-delà de 32 erreurs).

## Q-U5b-46 — 2026-12-19 — codeur S6a — trace-check rouge (20 erreurs) : 15 tests Value_Vectors sans LLR, 5 tests Text_Bridge sur une LLR sans méthode test

Projet Aclida, lot U5b, sous-lot S6a (alignement des LLR sur l'API UTF-8). Les LLR de S6a sont corrigées et `gmake validate-reqs` est vert (RC 0). `gmake trace-check` reste rouge (`E-TRACE-UNTRACED` et `E-TRACE-METHOD`, 20 erreurs). Aucun de ces fichiers n'est modifié par S6a ; je n'ai pas relancé la gate sur HEAD (constat par lecture, à confirmer).

Constat :
- (1) `libs/cli/tests/src/aclida_value_vectors_tests.adb` : 15 tests sont tagués `--@covers none:` (lignes 113 à 309) et deviennent `E-TRACE-UNTRACED`. Le rapport O-U5b-27 (report.md:40) décide d'ajouter une clause LLR sous hlr_3_cli_validation.6 pour `Aclida.CLI.Value_Vectors`. Votre brief S6a demande de ne PAS créer de LLR pour Value_Vectors tant qu'une décision humaine n'est pas prise : divergence entre les deux.
- (2) `libs/cli/tests/src/aclida_argv_ingress_tests.adb` : 5 tests `Test_Text_Bridge_*` (lignes 830 à 862) couvrent `llr_8_parse.70`, dont la `verification` n'est que `method: proof` (`requirements/llr/llr_8_parse.yaml:1370-1371`) → `E-TRACE-METHOD`. Fichiers et LLR hors S6a.

Options :
- (1) Value_Vectors : (a) créer maintenant la clause LLR de O-U5b-27 (vecteur UTF-8 ordonné, bornes Pre), ce qui s'écarte du brief ; (b) garder `none:` jusqu'à décision humaine, la gate reste rouge.
- (2) Text_Bridge : (a) ajouter `- method: test` à `llr_8_parse.70` (LLR hors périmètre S6a) ; (b) corriger les `--@covers` des 5 tests (ou les retirer si la LLR n'est pas la bonne).

Recommandation du codeur : (1)(b) et (2)(a), à valider. Sans réponse : S6a est commité avec la gate `validate-reqs` verte et `trace-check` rouge pour ces 20 erreurs ; le reste de S6 (README, docs, pot) n'est pas bloqué.

A-U5b-44 (humain via parent, 2026-12-19) = (b) d'abord, (a) en repli : fonction GHOST publique de position (ex.
`Position_Index (V, Position) return Natural with Ghost`) pour exprimer Find = première occurrence, Next = index + 1
et simplifier Replace_Element ; SEULEMENT si (b) échoue (illégalité SPARK, preuve impossible sans interdit, contrat
inexploitable par un client SPARK de test) → (a) `To_Index (Position : Cursor) return Natural` exécutable, à signaler
au parent avec la raison exacte. P1 Replace_Element par curseur : codeur Sonnet comme prévu.
A-U5b-45 (humain via parent, 2026-12-19) = (a1) : même petit algorithme « ajouter s'il reste une place, sinon lever la
troncature, poursuivre » écrit dans Validation (Validate_All) et dans Root_Command (Bind_Shortcuts), documenté comme le
même algorithme et testé des deux côtés ; Root_Command lit Error_Count/Max_Errors publics et lève la troncature par une
nouvelle procédure PUBLIQUE `Mark_Truncated (A : in out Aggregate_Result)` (Post : Is_Truncated (A), compteur et
erreurs inchangés) ; ajout d'API publique listé au report. Types.Validation_Failure (types.ads:76) → backlog U5c.
Réponse orchestrateur à Q-U5b-46 (codeur S6a) : (1) la clause LLR de Value_Vectors (O-U5b-27, décidée) sera écrite
APRÈS le correctif S5a (contrats figés) ; (2) Test_Text_Bridge_* / llr_8_parse.70 (proof seule) : décision de
classification avec avis Codex avant la clôture.

## Q-U5b-47 — 2026-12-20 — orchestrateur n°2 (revue Terra r1 S5e d4a4de52, P1) — Get_All_Errors non borné
Rien ne borne la longueur d'un message d'erreur de validation ni la somme ; la concaténation de Get_All_Errors
(validation.adb:106-122) peut dépasser Natural'Last ; preuve « 0 » vide (corps SPARK_Mode Off). Risque préexistant.
Options : (a) [reco] Pre d'Add_Error `Message'Length <= MAX_ERROR_MESSAGE` (65 536) ; (b) Pre de Get_All_Errors via
une fonction publique de longueur ; (c) troncature du texte joint ; (d) backlog. Envoyée au parent.
A-U5b-47 (humain via parent, 2026-12-20) = (a) : Pre d'Add_Error `Message'Length <= MAX_ERROR_MESSAGE` (65 536 octets,
même borne que Failure_Text) ; total prouvé < Natural'Last avec Max_Errors <= 128 ; corps de Get_All_Errors en SPARK
On et prouvé (preuve non vide, vérifiée par prove-diff crate entière) ; appelants internes (Validate_All,
Bind_Shortcuts, rendus) établissent la Pre sans garde défensive ; si l'un ne le peut pas (message externe sans
borne) → question. Changement de contrat public listé au report.

## Q-U5b-48 — 2026-12-20 — codeur S5e (exécution A-U5b-47) — appelants internes sans borne établissable : ESCALADE, aucun code modifié
A-U5b-47 pose `Pre => Message'Length <= 65 536` sur les deux `Add_Error`. Je n'ai pas pu établir cette Pre dans
`Validate_All` (et donc pas écrire le correctif) : trois sources de messages ne sont pas bornées, et aucune borne
n'est disponible sans garde ni troncature (interdits).
1. Validateurs intégrés (`Not_Empty`, `Max_Length`, `Min_Length`, `Matches_Pattern`, … dans `aclida-cli-validation.adb`) :
   le texte passe par `Translated`, donc `Aclida.CLI.Text_Seam.Message_Text_Of`. Cette fonction ne borne qu'à
   `Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH` = `Natural'Last / 3` (`aclida-cli-text_seam.adb:47-53`), pas à 65 536.
   Le texte vient du catalogue I18n (`Tr` / `Tr_Template`), dont la longueur n'a pas de borne de type.
2. `Matches_Pattern` : le message contient le motif entier (`'{0}'`). `Make_Pattern_Validator` accepte un motif de
   longueur quelconque, donc le message n'est pas borné.
3. `Validation_Failure (Message)` (fonction publique, appelée par les validateurs utilisateur via
   `String_Validator_Function`) : le texte est arbitraire, écrit par le programme utilisateur. `Bind_Shortcuts`
   (fournisseurs de raccourcis) relève du même cas.
Le seul module qui borne déjà un texte d'erreur à 65 536 octets, `Aclida.CLI.Context` (`Failure_Text`), tronque
(`Bounded_Failure_Text`), ce que A-U5b-47 interdit.

Aucune preuve n'a été lancée : pas de compilation, pas de `prove-unit`, rien de commité (`git status` : seul
`workflow/utf8-u5b/questions.md` est modifié). Aucun patch n'a été écrit au-delà d'une note de conception dans
`/tmp/u5b-s5e-fix1/NOTE.md`, car la Pre n'est pas satisfiable par les appelants tels qu'ils sont.

Options :
(A) [recommandation du codeur] `Pre => Message'Length <= MAX_ERROR_MESSAGE` sur `Validation_Failure` aussi. Les
   validateurs intégrés doivent alors établir la borne : `Matches_Pattern` et `Make_Pattern_Validator` reçoivent une
   Pre sur la longueur du motif (établissable par l'appelant, avec la place du gabarit du message), et la borne du texte
   traduit devient un contrat du catalogue (à décider : Pre sur `Tr`/`Tr_Template`, ou borne de chargement du
   catalogue). Un message utilisateur trop long lève `Assertion_Error` dans `Validate_All` (défaut du programme
   utilisateur, `internal-error`, comme ADR-0041 le prévoit pour un validateur qui lève).
(B) Garder la Pre seulement sur `Add_Error` et tronquer le texte traduit ou utilisateur avant l'ajout : refusé par
   A-U5b-47 (« ni troncature »). Ne pas retenir sans nouvelle décision humaine.
(C) Borner la somme au lieu de chaque message (Get_All_Errors seul) : ne résout pas l'appelant ; `Add_Error` reste
   sans borne par message.

Question : validez-vous (A), en précisant l'origine de la borne du catalogue traduit (Pre sur `Tr`, ou borne au
chargement) et la forme de la Pre de `Make_Pattern_Validator` ? Une fois la décision donnée, l'exécution de A-U5b-47
(Add_Error, Add_Result, invariant de l'agrégat, Get_All_Errors en SPARK On, preuve) peut reprendre.
Q-U5b-48 envoyée au parent (2026-12-20) : options (A) [reco Terra 04defa53] contrats en cascade (Validation_Failure,
motif, obligation de sortie du callback I18n hôte) ; (B) [reco orchestrateur] coupe par message à l'insertion via
Failure_Cut ; (C) coupe du texte joint (insuffisant) ; (D) Try_Add_Error. DIVERGENCE Terra / orchestrateur.
A-U5b-48 (humain via parent, 2026-12-20) = (B) : à l'insertion dans l'agrégat, chaque message est coupé au plus long
préfixe UTF-8 complet + marqueur via l'unité prouvée Failure_Cut (même règle que A-U5b-2), borne 65 536 octets ;
aucun contrat durci chez les appelants, l'I18n, Validation_Failure ni les motifs ; total borné et Get_All_Errors
prouvé (SPARK On, preuve non vide). RÉVISE A-U5b-47 : la Pre « message ≤ 65 536 » d'Add_Error est remplacée par cette
coupe (signaler au parent si une Pre publique reste nécessaire). Test : message de 100 000 octets (validateur
applicatif) → coupé avec marqueur, préfixe UTF-8 complet.

## Q-U5b-49 / Q-U5b-50 — 2026-12-20 — orchestrateur n°2 (pre-review MASKING ; Post de Make_Error) : voir messages au parent
Q-U5b-49 : conflit gnatformat / pre-review MASKING sur des `SPARK_Mode => Off` préexistants reformatés ; après 5197a92b,
5 emplacements restent (arity.adb:451 ; validation.adb:175, 207, 350, 428), tous équivalents à main.
A-U5b-49 (humain via parent, 2026-12-20) = (b) : corriger l'outil d'abord, PAS de waiver ; mini-lot outillage parallèle
(branche chore/pre-review-masking-reformat) : MASKING reconnaîtra un Off préexistant reformaté ; garder la mise en page
gnatformat (une ligne) ; U5b se rebasera sur ce mini-lot avant S7 ; si le mini-lot n'est pas prêt à la clôture,
prévenir le parent (repli waiver = nouvelle question).
Q-U5b-50 : Post `Message (Make_Error (M)) = M` dans libs/common pour rétablir les Post publiques d'Add_Error /
Mark_Truncated (P1-02 de Terra r2 S5e) — en attente.
A-U5b-50 (humain via parent, 2026-12-20) = (a) : ajouter dans libs/common `Make_Error … with Post => Message
(Make_Error'Result) = <argument>` (renforcement sans casse), prouvé ; puis rétablir les Post publiques de libs/cli
(Add_Error : message relu = message coupé ; Mark_Truncated : messages inchangés) via Message (Get_Error (…)) ;
prove-diff common, style ET cli au VPS ; build libs/style dev + release après le changement de common.
Précisions parent (2026-12-20) : A-U5b-49 reste (b) ; le mini-lot outillage MASKING (orchestrateur 0ef390e8) couvre
aussi les Off sur des corps dont la spec était Off à la base (validation.adb:175, 207, 350, 428) ; rebase avant S7.
Cache VC : mini-lot outillage humain ; d'ici là TOUT verdict de preuve local avec PROOF_CACHE=off, ou au VPS.

## Q-U5b-51 — 2026-12-21 — orchestrateur n°2 — forme du commit de baseline cli.txt (A-U5b-22)
Preuve locale complète `tools/prove.sh cli -- -k` : 111 findings, baseline 112 ; prove-diff = exactement les 3 FIXED et
2 NEW de A-U5b-22 (idem VPS). Le fichier régénéré par l'outil diffère en plus sur 160 lignes de FORMAT (83 suffixes
`[provers …]` disparus ; 2 textes de aclida-cli-parsing-parser.ad? sans « (e.g. when Index = Token_Index'Last) »).
Diff complet : /tmp/u5b-baseline/cli-baseline.diff. Options : (a) [reco] commit minimal des 5 lignes, dérive de format
au backlog outillage ; (b) fichier régénéré tel quel. Envoyée au parent le 2026-12-21.
A-U5b-51 (humain via parent, 2026-12-21) = (a) : commit dédié MINIMAL de tools/proof_baseline/cli.txt, seulement les
5 lignes (−3 FIXED, +2 command_lookup), reste octet pour octet inchangé ; vérification `gmake prove-diff CRATE=cli` →
0 NEW, 0 FIXED après commit ; dérive de format de la capture (suffixes [provers …] / [gave up], 2 textes parser) →
backlog outillage du report. Puis S7 : closing tour (DETACH=1 + wait), ci-local-fast VPS, report « prêt à merger ».
Q-U5b-52 (orchestrateur n°3, 2026-12-21) : closing tour run 8d701215 @a7d7e16b = 19/21 RC 0 ; coverage RC 2 (régression du
lot : env_read_failure_tests.adb:289 `New_Flag (Long_Name => +"verbose")` après passage de Long_Name en UTF_8_String ;
crate env_read_failure non compilée par test-cli) ; pre-review RC 2 MASKING FAIL (baseline cli.txt changée par a7d7e16b,
A-U5b-51). Proposé : (a) correctif de test ; (b) waiver PRE_REVIEW_ALLOW=MASKING pour ce seul changement de baseline ;
(c) closing complet relancé avec le waiver, puis ci-local-fast VPS.
A-U5b-52 (parent, 2026-12-21) : (a) autorisé (régression du lot, pas une décision humaine) → dbbefce7 (crate compile,
13/13 tests, libs/cli/tests compile) ; backlog outillage : test-cli du closing doit compiler et lancer env_read_failure ;
(b) waiver : question posée à l'humain, réponse à suivre ; pas de closing avant.
A-U5b-52 (b) (humain via parent, 2026-12-21) : waiver `PRE_REVIEW_ALLOW=MASKING` ACCORDÉ, limité au changement de
baseline a7d7e16b (tools/proof_baseline/cli.txt). Closing complet tour au HEAD avec
`pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING` ; le seul finding MASKING couvert doit être « baseline file(s) changed:
tools/proof_baseline/cli.txt » (tout autre FAIL MASKING → question). Puis ci-local-fast VPS, report prêt à merger.
Q-U5b-53 (orchestrateur n°3, 2026-12-21) : closing r2 run 9e73fbaa @90aad76d : 20/21 RC 0, waiver MASKING appliqué au
seul cli.txt ; coverage RC 2 : violations non exemptées en hausse dans 20 fichiers libs/cli (~45 ; ex. integers.adb
79→86, root_command.adb 207→212, failure_cut.adb 0→3), jamais vérifié par un gate du lot. Proposé : (a) tâche coverage
(tests --@covers jusqu'au niveau de la baseline ; inatteignables listés ici pour décision humaine, ni exemption ni
masquage) ; (b) closing complet + ci-local-fast. Alternative déconseillée : mise à jour de coverage_baseline.json.
A-U5b-53 (parent, 2026-12-21) : (a) autorisé (ni baseline ni exemption) : tâche coverage, codeur Haiku neuf (escalade
Sonnet si bloqué), tests AUnit à valeurs exactes tracés --@covers (règle du tag partiel), retour au niveau de la baseline
sur les 20 fichiers, oracle `gmake check-coverage`. Inatteignable/défensif : ni exemption ni masquage ; préférer retirer
la branche par contrat (Pre, sous-type) ; sinon fichier:ligne + preuve → question. Revue Terra à l'aveugle des tests.
Puis (b) closing complet tour (même waiver MASKING limité à cli.txt), ci-local-fast VPS, report.

Q-U5b-53-1 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-arguments.ads:1281 — corps de base de Get_Default_Value (`is ("")`), spec PUBLIQUE. Inatteignable : Pre'Class `Index <= Default_Count (Argument_Instance)` (ads:1282) et Default_Count de base `is (0)` (ads:1267) ; un Positive n'est jamais <= 0. Preuve : arguments.ads:1266-1267 et 1281-1282. Décision humaine : retirer le corps de base ou la Pre.
Q-U5b-53-2 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-arguments.ads:184 — Same_Text, `=` du vecteur formel Stored (partie privée d'une spec PUBLIQUE). Inatteignable : aucun appel à Stored.Contains/Find/Find_Index/Delete sur l'instance Stored d'Arguments (grep libs/ : seules occurrences dans aclida-cli-value_vectors.adb, instance distincte). Preuve : arguments.ads:186-190 ; grep « Stored\.(Contains|Find|Delete) » libs/cli/src. Décision humaine : retirer Same_Text (et "=") ou prouver un appelant.
Q-U5b-53-3 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-completion-engine.adb:202 (Resolve_Partial_Command) et :283 (Analyze_Context) — wrappers dont les déclarations sont dans la spec PUBLIQUE aclida-cli-completion-engine.ads:182 et :283 (package Aclida.CLI.Completion.Engine). Aucun appelant : grep « (Resolve_Partial_Command|Analyze_Context)\s*\( » sur libs/ et examples/ = 0 occurrence hors déclarations. Décision humaine : supprimer les deux déclarations publiques et les corps (API publique : hors périmètre orchestrateur).
Q-U5b-53-4 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-validation.adb:158 (decision FALSE) et :161 (Mark_Truncated), dans Validate_All (spec PUBLIQUE aclida-cli-validation.ads:288). Inatteignable : une chaîne compte au plus Max_Chain_Validators = 16 validateurs (libs/cli/config/aclida_cli_config.ads:43), chaque échec ajoute au plus une erreur, et la capacité Max_Errors vaut Max_Collected_Errors = 32 (config ligne 103, Create_Aggregate par défaut, validation.adb:48) : Error_Count < 32 est toujours vrai. Décision humaine : retirer la branche par contrat (Pre de chaîne) ou supprimer Mark_Truncated sur ce chemin.
Q-U5b-53-5 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-types-constrained-enumerations-boolean_forms.adb:285-287 (Value'Length > Limit). Le seul appelant (Add_Value_From_String, adb:303-310 et 326-333, ainsi que 387/410) passe Limit = Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH = Natural'Last / 3 (~715 Mo, common/src/aclida-utf_8-substitution.ads:36). Une valeur plus longue n'est pas constructible en test (Argv_Limit, cf. Q U5b existantes). Décision humaine : test seam impossible ; retirer la branche si la borne est garantie par le type d'entrée, ou accepter le cas.
Q-U5b-53-6 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-bounded_stored_text.adb:24-27 (Append_Failure) — SUPPRIMÉ dans le lot (code mort, unité privée, 0 appelant : grep « Append_Failure\b » sur libs/ et examples/ = déclaration + corps seulement). Voir commit de refactor(cli).
Q-U5b-53-7 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-command-options.ads:306 — expression function Deprecated_Message (Item : Texts), déclarée dans la partie publique du paquet Aclida.CLI.Command.Options (spec PUBLIQUE). 0 appelant : grep « Deprecated_Message\b » hors Deprecation_Message/Is_Deprecated sur libs/ et examples/ ne donne que la déclaration et son double (ads:240, paquet Option_Text). Décision humaine : retirer la fonction d'accesseur publique, ou la tester par l'API publique (Option_Values) si elle doit rester.
Q-U5b-53-8 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-failure_cut.adb:37 (condition « Last >= 1 », C) et :39 (condition « Last >= 2 », C'). Atteindre C = FALSE exige que l'octet 1 soit une continuation (Is_Continuation (Text, 0) vrai) : texte mal formé. Kept_Octets n'a pas de Pre de bien-formation (ads:45-52) ; sur un tel texte le chemin conduit à `pragma Assert (Last >= 3)` (adb:45) qui échoue. Donc la condition n'a pas de paire MC/DC atteignable avec un texte valide. Preuve : failure_cut.adb:30-50 ; Lemma_Start_Not_Continuation (ads:21-30) requiert Is_Covered (bien-formation). Correction proposée (non faite, prouvable seulement avec gnatprove sur cette unité) : ajouter Pre => Is_Well_Formed (Text) à Kept_Octets et déduire Last >= 1 du lemme ; à décider (unité privée, autorisé ; mais change une preuve : prove-diff à refaire).
Q-U5b-53-9 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-validation.adb:428-429 (Validator.Function_Value = null → Validation_Success). Inatteignable : Parameterized_Validator est PRIVÉ (validation.ads:396-402) et tout chemin de création donne un Function_Value non nul (Add_String_Validator, adb:130-135, exige `not null`) ; les cases non remplies ne sont jamais appliquées (Count, adb:136-141). Décision humaine : retirer la branche et exprimer « Function_Value /= null » en Pre de Apply (partie privée d'une spec publique : à valider).
Q-U5b-53-10 (codeur coverage, 2026-12-21) : libs/cli/src/aclida-cli-value_slices.ads:46 — expression function Boundary : `(Position = S'Length) or else (Position < S'Length and then Sequence_Width_At (S, Position) > 0)`, dans la partie privée d'une unité PRIVÉE (value_slices.ads:36). La condition « Position < S'Length » n'a pas de paire MC/DC atteignable : elle n'est évaluée que si Position /= S'Length, donc vraie quand évaluée, et Position > S'Length est exclu par la précondition de Cut (ads:83, High <= S'Length) — aucun cas où elle est fausse. Garde défensive redondante. Correction proposée (non faite ; change une preuve, prove-diff requis) : Pre => Position <= S'Length sur Boundary, puis `(if Position = S'Length then True else Sequence_Width_At (S, Position) > 0)`. Décision humaine.
Q-U5b-53-11 (codeur coverage reprise, 2026-12-21) : réponse à Q-U5b-53-9 — la branche libs/cli/src/aclida-cli-validation.adb:428-429 (Function_Value = null → Validation_Success) est ATTEIGNABLE par l'API publique, donc ni retirée ni contractée. Preuve : Apply est PUBLIQUE (validation.ads:355) et prend un Parameterized_Validator, type privé dont la déclaration publique (ads:243) n'a pas de discriminant et dont l'enregistrement privé a des valeurs par défaut (ads:396-402 : Kind := Function_Kind, Function_Value := null). Un appelant écrit `V : Parameterized_Validator;` puis `Apply (V, "x")` ou `Add_String_Validator (Chain, V)` (ads:365, adb:138-142, qui recopie V sans test de nullité) ; Validate_All/Validate_First_Failure appellent alors Apply sur ce V (adb:151, 175). Un Pre « Function_Value /= null » toucherait la partie VISIBLE de la spec (Apply, ads:355) et changerait le comportement public (Constraint_Error au lieu de Validation_Success). Aucun LLR ne dit ce que donne un validateur par défaut (grep requirements/llr/llr_9_val.yaml : aucun énoncé sur Parameterized_Validator non construit par une fabrique), donc aucun test « à valeurs exactes » traçable n'est possible sans nouvelle exigence. Décision humaine : (a) ajouter un LLR « un Parameterized_Validator par défaut accepte toute valeur » puis un test, (b) ou exiger une fabrique (type limité ou invariant de non-nullité), ce qui change l'API publique.
Q-U5b-53-12 (codeur coverage reprise, 2026-12-21) : `gmake trace-check` échoue (18 E-TRACE-DANGLING) sur des tests des commits Haiku de A-U5b-53, hors de mes fichiers : libs/cli/tests/src/aclida_failure_cut_tests.adb:69,76,85,96 ; aclida_negated_flag_tests.adb:44,58 ; aclida_types_ingress_seam_tests.adb:123-333 (dont `--@covers llr_8.61`, identifiant qui ne résout à aucun LLR). Je n'y touche pas : le bon identifiant (ou `--@covers none: <motif>`) dépend de la décision sur les LLR. À corriger avant la clôture du lot (le gate trace-check de la CI les verra). `gmake validate-reqs` reste RC 0.
A-U5b-53-PUB (humain via parent, 2026-12-21) = (A) : supprimer Resolve_Partial_Command et Analyze_Context (Q-3) ;
Get_Default_Value de base abstraite (Q-1) ; retirer la branche « capacité atteinte » de Validate_All, borne par contrat
(Q-4) ; couvrir Deprecated_Message par un test d'API (Q-7). Q-2 Same_Text et Q-5 boolean_forms : forme la plus petite ;
vérifier d'abord si Q-5 est déjà mort par le Pre'Class MAX_INPUT_LENGTH de A-U5b-1 (alors simple retrait) ; si Q-2 ou
Q-5 change un contrat public au-delà de A-U5b-1 → soumis au parent avant commit. Changements d'API au report.
Q-U5b-53-11 (validation.adb:428 Parameterized_Validator sans fonction) : sans réponse à ce jour.
Q-U5b-53-13 (codeur coverage, 2026-12-21) : réponse à A-U5b-53-PUB sur Q-5 (boolean_forms.adb:285-287, `Value'Length > Limit`) — NON mort par le Pre'Class de A-U5b-1, donc non retiré. Preuve : Parse_And_Store reçoit Limit = Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH (adb:299-305, 341, 391, 410 ; Natural'Last / 3), alors que Add_Value_From_String (arguments.ads:904) et Add_Value_From_Ingress (ads:920) bornent Value à Aclida.Conversion.MAX_INPUT_LENGTH = Natural'Last - MAX_FRAME_LENGTH (conversion.ads:97), plus grand : une valeur entre les deux bornes satisfait le Pre'Class et atteint la branche. Formes les plus petites (à soumettre au parent, aucun commit) : (a) test seam : Parse_And_Store est déjà déclaré dans la partie privée du générique (boolean_forms.ads:381-389) avec un paramètre Limit, pour un enfant de test ; un enfant privé de test l'expose et un test à valeur exacte appelle Limit = 1 avec "true"/"yes" (rejet « argument value exceeds the length limit », valeur non stockée), tracé llr_8_parse.61 ; aucun changement de contrat public ; (b) ou resserrer les deux Pre'Class publics à Substitution.MAX_INPUT_LENGTH pour les types booléens, puis supprimer Limit et la branche : change un contrat public (un Pre'Class d'une surcharge ne peut pas être resserré : il faudrait resserrer celui de la base, pour tous les types).
Q-U5b-53-14 (codeur coverage, 2026-12-21) : résultat de Q-1 (Get_Default_Value abstraite, A-U5b-53-PUB) — MESURÉ puis ANNULÉ (commits b891c5b7 + 20772b48, revertés en 39ef9e94 et 8538fe51). Rendre la base abstraite oblige Argument et Flag (arguments.ads) à redéclarer l'opération, et chaque corps `("")` est aussi inatteignable que le corps de base (Pre'Class : Index <= Default_Count, 0 pour les deux) : arguments.ads passe de 1 violation (celle de la baseline, le corps de base d'origine, déjà `is (Empty_String)` à 51707a35) à 2 (lignes 1885 et 1979 non couvertes). Une extension utilisateur d'Environment_Variable ou d'Argument devrait aussi la redéclarer : changement d'API public sans gain de couverture. Le corps de base reste donc, au niveau de la baseline. Pistes si le parent veut le supprimer : sortir Default_Count / Get_Default_Value dans une interface Ada portée par les seuls types typés (le pipeline teste l'appartenance à la classe), ce qui est un changement d'API public plus large.
A-U5b-53-11 (humain via parent, 2026-12-21) = (B) : vue publique `type Parameterized_Validator (<>) is private;`
(discriminants inconnus) ; vue complète inchangée ; initialisation client par fabrique ; la branche
Function_Value = null de Apply (validation.adb:428-429) devient inatteignable par construction → retrait sans garde ;
compilation tests/exemples/docgen, prove-diff 0 NEW ; changement d'API au report.
Q-U5b-53-14 (Get_Default_Value abstraite annulée) et Q-U5b-53-15 (1af50b23 faux hors config par défaut) : sans réponse.
Q-U5b-53-16 (codeur coverage, 2026-12-21) : A-U5b-53-11 (B) ARRÊTÉ avant tout changement — l'inatteignabilité de `Function_Value = null` ne tient PAS par construction, et la fabrique demandée n'existe pas. (1) Objets Function_Kind à Function_Value nul qui existent dans le paquet : les composants par défaut de la vue complète (validation.ads:397-398 : Kind := Function_Kind, Function_Value := null) ; chaque élément du tableau interne `Validator_Array` (ads:404) ; `Validator_Chain.Validators` n'a pas de valeur par défaut propre (ads:406-408), donc tout `Chain : Validator_Chain;` (validation.adb:126 Create_Chain ; tout client) porte Max_Chain_Validators éléments Function_Kind nuls. Ils ne sont jamais appliqués aujourd'hui parce que les deux boucles s'arrêtent à Chain.Count (validation.adb:169-170 et 180-181), mais c'est un invariant de la chaîne (Count), pas une construction du type : un `(<>)` public ne change rien à ces objets internes, puisque la vue complète reste inchangée. Les autres fabriques posent un Kind non fonction, donc Function_Value nul sans lecture (adb:458-471). (2) Fabrique publique exigeant une fonction non nulle : AUCUNE. Les seules fabriques publiques retournant un Parameterized_Validator sont Make_Max_Length_Validator, Make_Min_Length_Validator et Make_Pattern_Validator (ads:378, 382, 387) ; la forme `not null String_Validator_Function` n'existe que dans Add_String_Validator (ads:278, procédure sur la chaîne, adb:132-136). Avec `(<>)`, un client ne pourrait donc plus obtenir un validateur de fonction hors chaîne : Apply (V, …) ne servirait plus que les trois kinds paramétrés, et la branche Function_Kind d'Apply ne serait atteinte que par les éléments de chaîne (jamais par un client, qui n'a pas d'accès aux éléments). Choix possibles : (a) retirer sans garde le test `= null` en acceptant l'invariant Count (le client ne peut plus fabriquer de validateur nul, `(<>)` seul suffit pour cela ; les éléments de chaîne au-delà de Count ne sont jamais appliqués) ; (b) ajouter une fabrique publique `Make_Function_Validator (Validator : not null String_Validator_Function)` (nouvelle API) pour que `(<>)` ne retire pas de capacité ; (c) typer Function_Value `not null` avec un sous-type pour les trois autres kinds, ce qui change la vue complète (exclu par la décision). À trancher par le parent.
A-U5b-53-14 (humain via parent, 2026-12-21) : Get_Default_Value de base GARDÉE non abstraite (état actuel, 1 violation déjà en baseline) ; piste « interface réservée aux types typés » → backlog U5c / Track 3.
A-U5b-53-15 (humain via parent, 2026-12-21) = (A2) : annuler 1af50b23 (chemin de troncature de Validate_All restauré) ET ajouter une petite crate de test à configuration non par défaut (Max_Collected_Errors = 1, chaîne de ≥ 2 validateurs qui échouent → résultat tronqué, valeurs exactes), sur le modèle de libs/cli/tests/env_read_failure, intégrée à COVERAGE_CRATES et à gmake test / TEST_CRATES ; baseline de couverture NON modifiée ; validation.adb ≤ 11 avec cette crate.

**Addendum à A-U5b-6.2 (2026-12-27, décision humaine A-U5e-6.1, lot U5e, workflow/utf8-u5e/questions.md).** Avec les
profils `UTF_8_String` des fournisseurs de valeurs (U5e E1), une valeur de fournisseur ne peut plus être mal formée :
la partie « réparation U+FFFD des valeurs de fournisseur, octets bruts conservés » est RETIRÉE ; un fournisseur qui
viole le contrat UTF-8 est rapporté en callback-error. La réparation reste pour argv, environnement et messages
d'exception.
