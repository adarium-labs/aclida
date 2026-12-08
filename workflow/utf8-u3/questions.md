# utf8-u3 — questions (ajout seul)

## Q-U3-1 — 2026-12-04 — orchestrateur U3 — portée des getters « valeur brute »

**Projet / lot.** Aclida (framework CLI Ada/SPARK), chantier « un seul type chaîne UTF-8 » (ADR-0045), sous-lot U3
« ingress et octets bruts partout » : chaque valeur d'argument reçue de argv ou de l'environnement doit pouvoir être
relue telle que reçue (octets bruts), à côté du texte UTF-8 où les octets invalides sont remplacés par U+FFFD.

**Aujourd'hui.** Seul le type chaîne contrainte a les getters bruts : `Get_Raw_Value (Arg)` et
`Get_Raw_Value_At (Arg, Index)` (`aclida-cli-types-constrained-strings.ads:919,927`). Exemple : `prog --name=`
suivi des octets `C3 28` → `Get_Value` = `"�("` (texte), `Get_Raw_Value` = octets `C3 28`. Pour un entier
`--count=001`, aucun getter brut : on n'obtient que `1`.

**Déjà décidé (ne se rouvre pas).** ADR-0045 §4 et décision A5 (« octets bruts pour argv et valeurs issues de
l'environnement ») : en U3 on ajoute `Get_Raw_Value` / `Get_Raw_Value_At` sur **chaque** générique typé (entiers,
modulaires, flottants, virgule fixe, énumérations, booléens par héritage) et `Get_Raw_Value (Arg : Argument_Access)`
sur l'argument simple. Le brut garde l'orthographe reçue (`--count=001` → brut `001`, valeur `1`).

**Reste à trancher : trois getters non nommés par l'ADR.**
1. Un pluriel `Get_Raw_Values` (miroir de `Get_Values`, qui rend un vecteur de textes). Il rendrait un vecteur
   d'octets natifs (`Aclida.CLI.Native_Vectors.Vector`, le type déjà public utilisé par `Run (Root, Argv)`).
2. Des miroirs sur les getters de `Extended_Option` (`aclida-cli-command-options.ads:393-401`, accès par
   enregistrement d'option).
3. Un miroir sur `Option_Result.Get_Value` du contexte (`aclida-cli-context.ads:446`) : lecture « par niveau » de
   l'historique des occurrences d'une option dans les commandes parentes, documentée dans le guide
   (`api-command.md:409-411`).

**Options.**
- **A (recommandée) — handles seulement.** U3 livre uniquement les getters décidés (singulier + indexé). Pluriel : on
  boucle `for I in 1 .. Value_Count (Arg) loop … Get_Raw_Value_At (Arg, I)`. Conséquence : un handler qui lit une
  occurrence historique d'un parent via le contexte (`Option_Result`) n'a que le texte. API publique : +2 fonctions
  par générique typé, +1 sur l'argument simple. Coût U3 : ~1,5 j. Réversible : ajouter un getter plus tard ne casse
  rien.
- **B — tout miroir.** A + `Get_Raw_Values` + miroirs `Extended_Option` + `Option_Result`. Il faut alors conserver
  la provenance brute dans chaque occurrence enregistrée du contexte (sinon la lecture par le handle final peut rendre
  une autre occurrence). API publique : ~+12 fonctions supplémentaires. Coût : +1,5 à 2 j, plus de surface à prouver.
  Réversible difficilement (surface publique à maintenir avant 1.0.0).
- **C — A + pluriel seulement.** A + `Get_Raw_Values` rendant `Native_Vectors.Vector`. +0,3 j. Copie de vecteur, pas
  de besoin mesuré.

**Pratique des références.** clap : getters bruts sur les correspondances (`get_raw`, itérateur) ; picocli :
`originalStringValues` ; click : chaînes Python seulement ; commander/cliffy : `rawArgs` global. Pas de majorité pour
un vecteur pluriel d'octets ni pour un accès brut par niveau.

**Avis second modèle (Codex Astra, indépendant).** « Keep the approved handle getters… Value_Count +
Get_Raw_Value_At… avoids a vector copy and a new public signature… recommend limiting U3 mirrors to handles. »

**Sans réponse.** Le travail continue sur l'option A (seule la partie décidée est codée) ; B ou C s'ajoutent ensuite
sans rien casser.

A1 — 2026-12-04 — humain (relayé par le parent 49ac91b2) : **B — tous les miroirs.** En U3 : getters décidés
(singulier + indexé sur chaque générique typé, `Get_Raw_Value` sur l'argument simple) + `Get_Raw_Values` pluriel
(`Native_Vectors.Vector`) + miroirs bruts des getters `Extended_Option` + miroir brut sur `Option_Result` (provenance
brute conservée dans chaque occurrence enregistrée du contexte ; la lecture rend l'occurrence exacte). Tous prouvés
comme les autres getters bruts. Si une signature précise soulève un vrai choix non trivial (type de retour, sémantique
d'index), le remonter avant de coder cette partie. Traçabilité : l'amendement ADR §4 (règle du brut par position,
option C d'A-U2-7) est accepté comme application d'une décision existante ; l'ajout de B dans l'ADR §4 se fait au
sous-lot E avec `meta.decision` A1. Dépassement d'estimation noté par le parent, pas de blocage.

Q-U3-A1 — 2026-12-04 — sub-lot A (seam + env readers) — **valeur d'environnement au-delà de `Argv_Limit`**.

Projet : Aclida, lot U3 (ingress brut), sous-lot A : les huit lecteurs `String_Types.Environment` de `libs/cli/src`
passent par le nouveau seam privé `Aclida.OS_Ingress` (commits `d7798c77`, `70a62e0b`, argv déjà fait).

But du sous-lot : chaque valeur d'environnement arrive en octets bruts (`Aclida.OS_Ingress.Environment_Raw`), son
texte est `Algorithm R` de ces octets, et le lecteur ne doit plus passer par anystrings.

Comportement actuel : `String_Types.Environment.Get_Env` renvoie déjà le texte remplacé (anystrings,
`Replace_Ill_Formed`) ; `Aclida.CLI.Environment.Read` (`aclida-cli-environment.adb`) ne contrôle aucune longueur.

Pourquoi bloqué : le texte passe par `Aclida.UTF_8.Substitution.To_Well_Formed`, dont la précondition exige
`Length <= MAX_INPUT_LENGTH`. Pour une valeur d'environnement, la longueur est une donnée externe : le preuve ne peut
pas la garantir sans garde. Or la règle existante (`aclida-cli-ingress.ads`, A-U2-5) dit qu'une valeur de
l'environnement dont la longueur dépasse `Argv_Limit` est **rejetée** avec `Oversized_Message`, mais le rejet n'est
émis aujourd'hui que pour argv (`Run_Ingress` → `Ingress_Rejection.Reject_Oversized`) et pour les valeurs typées
(`Validation_Failure`). `Read` n'a pas de canal de diagnostic ni de code de sortie. Il n'existe donc aucune règle
d'émission pour un lecteur d'environnement.

Exemple : `ACLIDA_X` = 1 000 000 octets (sur Linux la limite réelle est 128 KiB par chaîne, donc inatteignable en
pratique, mais la précondition doit quand même être prouvée). Aujourd'hui : la valeur passe telle quelle, puis une
valeur typée la rejette. Après le seam sans règle : impossible d'écrire `Read` sans garde ou sans `Assume`.

Options.
- **A (recommandée) — variante `Oversized` dans `Env_Reading`.** `Read` renvoie `Source => Oversized` au-delà de
  `Argv_Limit` (sans texte). Chaque appelant émet `Oversized_Message` par `Ingress_Rejection` (code d'usage, comme argv),
  ou traite la valeur comme rejetée. Coût : 8 sites + tests, un cas de plus dans `Env_Reading`. Réversible.
- **B — rejet central dans `Read`.** `Read` remonte un `Result` d'erreur avec `Oversized_Message`. Coût : changement
  de signature de `Read` et de ses appelants ; aucun site n'a de canal d'erreur propre. Plus invasif que A.
- **C — borne par l'OS.** Déclarer la précondition `Environment_Raw` sur la longueur, en s'appuyant sur les limites
  système (128 KiB Linux, 32767 caractères Windows). Non prouvable (donnée externe) : supposerait une précondition non
  vérifiée, interdit par ADR-0003 (`pragma Assume`). Je ne le recommande pas.

Effet si pas de réponse : les huit lecteurs d'environnement restent sur anystrings ; `String_Types.Environment` reste
dans `libs/cli/src` ; sous-lot A incomplet. Le seam, son POSIX body, la sélection par `ALIRE_HOST_OS`, le passage
argv de `Run` et les tests (142 tests communs, cli 3017 et suites suivantes sans échec dans `gmake test`) restent
valides et committés.

## Q-U3-2 — 2026-12-04 — orchestrateur U3 — type rendu par `Get_Raw_Values` (pluriel brut)

**Projet / lot.** Aclida (framework CLI Ada/SPARK), chantier « un seul type chaîne UTF-8 » (ADR-0045), sous-lot U3
« octets bruts partout ». La réponse A1 (option B) demande un getter pluriel `Get_Raw_Values` rendant
`Aclida.CLI.Native_Vectors.Vector`, **prouvé comme les autres getters bruts**.

**Le conflit.** `Native_Vectors.Vector` est aujourd'hui une instance d'`Ada.Containers.Indefinite_Vectors`
(`aclida-cli-native_vectors.ads:27`), type **non SPARK** ; c'est aussi le paramètre public des `Run (Root, Argv)`
explicites (décision A-U2-Q2 : argv injecté = octets natifs). Les specs des génériques typés sont en SPARK : un getter
rendant ce type devrait y être déclaré `SPARK_Mode => Off`, donc ni prouvé ni appelable depuis du code client SPARK.
Les deux parties de A1 ne tiennent donc pas ensemble telles quelles.

**Déjà décidé.** Le pluriel existe (A1) ; `Run (Root, Argv)` prend des octets natifs (A-U2-Q2) ; chaque getter brut
rend des `String` à borne basse 1.

**Options.**
- **A (recommandée) — `Native_Vectors.Vector` devient un type privé SPARK.** Même nom de paquet et de type ; derrière,
  un vecteur formel SPARKlib de `String` (motif déjà utilisé, `aclida-cli-stored_string_vectors.ads:122`). Opérations
  publiques : `Empty_Vector`, `Append`, `Length`, `Element (V, I)` avec `Post => Element'Result'First = 1`. Chaque
  `Get_Raw_Values` est prouvé : longueur = `Value_Count`, `Element (R, I) = Get_Raw_Value_At (Arg, I)` pour tout I,
  bornes 1. Impact appelants : 429 appels `Run (Root, Argv)` dans 28 corps (tests, docgen, sonde) → **0 modification**
  (ils n'utilisent que `Append`). Perdu pour un utilisateur externe : curseurs, `for E of V`, indexation `V (I)`,
  références mutables (il passe par `Element`/`Length`). Guide et CHANGELOG : l'exemple `Append` reste valable.
  Coût : 2 à 4 j (enveloppe + 7 getters + tests + preuves). Réversible (on peut rouvrir l'interface conteneur).
- **B — littéral : `Native_Vectors` inchangé, `Get_Raw_Values` en `SPARK_Mode => Off`.** Pas prouvé, pas appelable
  depuis SPARK ; contredit « prouvés ». Coût : ~0,5 j. Réversible.
- **C — second type public SPARK pour le seul pluriel** (ex. `Raw_Value_Vectors.Vector`). Deux types « vecteur
  d'octets » dans l'API, la signature demandée change. Coût : ~2 j. Peu lisible.

**Avis second modèle (Codex Astra, indépendant).** Recommande A : « Keep the public name … put a SPARKlib formal
unbounded vector of String behind a private type … satisfies both human decisions … zero call-expression edits. » Risque
signalé : copies répétées du vecteur si le pluriel appelle le getter indexé en boucle (à éviter dans le corps).

**Sans réponse.** Les sous-lots A, B, C et la partie `Extended_Option` / `Option_Result` de C2 avancent ; seul
`Get_Raw_Values` attend.

## Q-U3-3 — 2026-12-04 — orchestrateur U3 — valeur d'environnement trop longue (reprend Q-U3-A1 du codeur)

**Projet / lot.** Aclida (framework CLI Ada/SPARK), chantier UTF-8 (ADR-0045), sous-lot U3 « octets bruts partout » :
les lecteurs de variables d'environnement passent par un seam d'ingress privé qui rend les octets bruts ; leur texte
est obtenu par substitution U+FFFD (Algorithm R), une fonction prouvée qui exige une longueur d'entrée bornée.

**Problème.** Une valeur d'environnement est une donnée externe sans borne prouvable. Pour argv, la décision A-U2-5
(lot U2) rejette déjà un argument trop long avant l'analyse (code d'usage, message « argument value exceeds the length
limit » ; curseur de complétion trop long → curseur par défaut). Rien d'équivalent pour l'environnement. Exemple :
`APP_NAME` = 1 000 000 octets (inatteignable sous Linux au lancement, 128 Kio par chaîne, mais un `setenv` en cours de
processus peut le faire) → aujourd'hui la valeur passe telle quelle par anystrings ; après migration, impossible
d'écrire le lecteur sans garde ni hypothèse non prouvée.

**Déjà décidé.** Pas de `pragma Assume` ni de code défensif (ADR-0003, règle « SPARK way ») ; même limite que argv
(`Ingress.Argv_Limit`, A-U2-5).

**Options.**
- **A (recommandée) — nouvelle valeur `Oversized` dans l'énumération publique `Env_Source`** (`Unset | Empty |
  Present` → `+ Oversized`, `Value` vide), classée une fois sur les octets bruts avant conversion, testée à `Limit` et
  `Limit + 1` via une limite injectée. API publique : signature de `Read` et forme du record inchangées ; un `case`
  exhaustif externe sur `Env_Source` doit ajouter un bras (aucun dans les exemples ni le guide ; 4 tests unitaires
  appellent `Read`). Comportement par lecteur :
  - liaison env → argument : rejet avant découpage/conversion, message « argument value exceeds the length limit »
    une fois, code d'usage, pas de substitution du défaut ;
  - liaison « présence seule » (flag) : trop long = présent et non vide ;
  - surlignage du diagnostic `Env_Value_Error` : réutilise la valeur déjà lue (supprime une 2ᵉ lecture), pas de
    surlignage si trop long ;
  - locale (LC_ALL/LC_MESSAGES/LANG) et détection du shell : candidat ignoré, on passe au suivant ;
  - prérequis : « présente » vrai, « égale à » faux (chemin d'échec existant) ;
  - `ACLIDA_COMP_CWORD` : curseur par défaut (comme A-U2-5) ; `ACLIDA_COMPLETE_SHELL` : premier backend enregistré.
  Coût : ~1 j (8 sites + tests). Réversible.
- **B — `Read` rend un `Result` d'erreur.** Change la signature publique de `Read` et tous ses appelants ; aucun
  lecteur hors liaison n'a de canal d'erreur. Coût ~1,5 j. Plus invasif.
- **C — postcondition de longueur « de confiance » sur la liaison OS.** Non vraie (`setenv` en cours de processus) :
  prémisse non justifiée pour le prouveur, équivalente à un `Assume`. Écartée.

**Avis second modèle (Codex Astra, indépendant).** Recommande A avec le tableau par lecteur ci-dessus ; rejette C
(« Linux's launch-time limit supplies no invariant over later in-process environment updates »).

**Sans réponse.** Les 7 lecteurs qui ont besoin du texte restent sur anystrings ; le reste du sous-lot A (seam, argv,
HOME/XDG_* bruts) et les sous-lots C et C2 (hors `Get_Raw_Values` et stockage `Extended_Option`) avancent.

## Q-U3-4 — 2026-12-04 — orchestrateur U3 — où stocker le brut des valeurs d'`Extended_Option`

**Projet / lot.** Aclida (framework CLI Ada/SPARK), chantier UTF-8 (ADR-0045), sous-lot U3 « octets bruts partout ».
La réponse A1 (option B) demande des getters bruts sur `Extended_Option` (`Get_Raw_Value (Opt)`,
`Get_Raw_Value_At (Opt, Index)`) et sur `Option_Result` du contexte, l'occurrence lue devant être exacte. A1 ne dit
pas **où** stocker les octets bruts.

**Aujourd'hui.** `Extended_Option` est un **record public visible** (`aclida-cli-command-options.ads:142-178`) ; ses
valeurs sont un composant `Values` (vecteur borné de textes). Le contexte enregistre chaque occurrence d'option comme
un `Extended_Option`. Exemple : `--tag=` + octets `C3 28` → `Values (1)` = texte `"�("` ; les octets `C3 28` ne sont
gardés nulle part. Usage relevé (HEAD `4211e7fb`) : aucun agrégat complet hors du paquet ; aucun usage dans les
exemples, docgen ni le guide (qui enseigne les handles) ; 13 lignes d'accès direct aux composants dans un corps de
production (contexte) et 15 dans 5 corps de tests (dont des `Append` directs sur `Values`).

**Déjà décidé.** Les getters bruts eux-mêmes (A1) ; brut d'un défaut = UTF-8 du texte (ADR-0045 §4).

**Options.**
- **A (recommandée) — élément stocké privé.** Le record reste visible ; seul le **type du composant `Values`**
  change : vecteur borné d'un type privé « valeur stockée » qui possède ses octets bruts et projette son texte. Un
  seul index désigne texte et brut, même après copie de l'option. `Get_Option_Chain` garde son vecteur de textes
  public. API publique : type d'un composant change (les accès directs `Values` / `Append` des tests et du contexte
  passent par des opérations) ; preuve : une seule borne couvre les deux getters. Coût : 2 à 4 j. Réversible.
- **B — composant visible `Raw_Values` à côté de `Values`.** Change la forme du record (agrégats) ; deux vecteurs
  modifiables indépendamment : longueurs divergentes ou octets périmés possibles, la précondition d'index ne borne
  que `Values`. Coût : 2 à 4 j. Plus fragile.
- **C — `Extended_Option` entièrement privé.** Encapsulation complète ; migrer tous les accès aux composants, les
  contrats publics fondés sur les champs et les tests d'enregistrements malformés. Coût : 4 à 7 j.
- **D — stockage annexe dans le contexte ou la racine.** Ne peut pas servir `Get_Raw_Value (Opt)` sur une copie
  détachée sans registre global (identité, durée de vie, état global SPARK). Écartée.

**Avis second modèle (Codex Astra, indépendant).** Recommande A (« change only `Values` to a bounded vector of private
stored values … one index then identifies both views … changes the type of one public component »).

**Sans réponse.** Les getters `Extended_Option` / `Option_Result` attendent ; le reste avance.

A2 — 2026-12-04 — humain (relayé par le parent 49ac91b2) à Q-U3-2 : **A**. `Native_Vectors.Vector` devient un type
privé SPARK, même nom (`Empty_Vector`, `Append`, `Length`, `Element` à borne basse 1) ; `Run` et ses 429 appels
inchangés ; perte des curseurs / `for … of` / `V (I)` acceptée.

A3 — 2026-12-04 — humain (relayé par le parent) à Q-U3-3 (et Q-U3-A1) : **A**. Variante `Oversized` ajoutée à
`Env_Source`, comportement par lecteur tel que proposé : liaison env→argument = rejet d'usage « argument value exceeds
the length limit » ; présence seule = présente ; locale / shell = candidat suivant ; prérequis égal = faux (présent =
vrai) ; `ACLIDA_COMP_CWORD` = curseur par défaut ; `ACLIDA_COMPLETE_SHELL` = premier backend enregistré.

A4 — 2026-12-04 — humain (relayé par le parent) à Q-U3-4 : **A**. Seul le type des éléments de
`Extended_Option.Values` change, en un type privé qui garde le brut et rend le texte (un seul index pour les deux, y
compris sur une copie).

Ces changements d'API sont décidés ; tout écart de signature à l'implémentation → nouvelle question. Traçabilité :
`meta.decision` « utf8-u3 A1…A4 2026-12-04 » dans les exigences touchées (sous-lot E).

Q-U3-5 — 2026-12-04 — orchestrateur U3 — gate pre-review : MASKING FAIL (SPARK_Mode Off ajoutés)

**Projet / lot.** Aclida, sous-lot U3 A-3 (valeurs d'environnement trop longues, réponse A3). Tous les autres points de
la porte passent : `alr build` (dev et release) sans message pour common, style, cli ; `gmake test` RC 0 (cli 3028,
suites communes sans échec) ; `prove-unit` sans check non prouvé pour `aclida-os_ingress_decoding.adb` et
`aclida-cli-i18n.adb` ; `gmake e2e` RC 0 (36 ok) ; `gmake format` propre ; commits signés (5 commits d'A-3).

**Problème.** `gmake pre-review` rend RC 2 : `MASKING FAIL — 5 location(s)`. Le contrôle rejette toute construction
`SPARK_Mode => Off` ajoutée dans `libs/`. Les cinq emplacements :
1. `libs/common/src/posix/aclida-os_ingress.adb:18` : corps POSIX du seam (liaison mince vers `Ada.Command_Line` et
   `Ada.Environment_Variables`). Ajouté en A-1/A-2, donc déjà présent dans ce constat.
2. `libs/cli/src/aclida-cli-env_text.ads:30` et `.adb:11` : classification d'une variable d'environnement sur ses octets
   bruts. Appelle des conversions anystrings non prouvées (`String_Types.To_String_Type`, `To_UTF_8`).
3. `libs/cli/src/aclida-cli-environment-internal.ads:24` et `.adb:13` : `Read_With_Limit` (seam de test à limite
   injectée, sur le modèle de `Root_Command.Internal`) et les décisions de liaison (`Binding`, `Cursor_From_Env`,
   `Shell_Name_From_Env`, `Oversized_Diagnostic`).

Règle du projet : les exemptions sont réservées aux frontières `SPARK_Mode Off`, décidées par un humain ; `pragma Assume`
et `Annotate (GNATprove, …)` restent interdits (ADR-0003). Le contrôle ne distingue pas une frontière d'une exemption.

**Ce qui est déjà vrai.** Aucune preuve n'est contournée : les unités 2 et 3 n'ont aucun check GNATprove (elles ne sont pas
en SPARK), et leurs contrats sont explicites (`Pre`/`Post`, `Global`). Le corps POSIX n'a qu'un appel par sous-programme.

**Options.**
- **A (recommandée) — dérogation humaine.** `PRE_REVIEW_ALLOW="MASKING"` pour ce constat, avec `meta.decision` « utf8-u3
  A3 2026-12-04 » tracé à la fin du sous-lot E. Coût : nul. Réversible (on retire la dérogation dès qu'une option B aboutit).
- **B — tout passer en SPARK On pour `Env_Text` et `Environment.Internal`.** Il faut vérifier que les conversions
  anystrings (`To_String_Type`, `To_UTF_8`, égalité sur `String_Type`) sont analysables par GNATprove dans ce projet ; si
  elles ne le sont pas, il faut un wrapper non-SPARK, donc retour à A. Le corps POSIX reste une frontière : il faudrait
  quand même A pour lui. Coût estimé : 1 à 2 j (preuves, contrats `Global`), incertain.
- **C — isoler les décisions purement.** Garder en SPARK On les fonctions pures `Classify (Present, Length, Limit)`,
  `Binding`, `Cursor_From_Env`, `Shell_Name_From_Env`, et réduire les `Off` à deux liaisons minces. Il reste deux
  `Off` (la liaison anystrings et le corps POSIX) : même constat, moins de lignes. Coût : ~0,5 j.

**Sans réponse.** Le sous-lot reste sur HEAD `d0eed7b7`, porte pre-review en échec (RC 2) : la branche n'est pas prête
à la revue. Le reste d'A-3 est fait et vérifié.

**Écart à signaler (non bloquant).** L'émission du rejet d'une liaison oversized (code de sortie d'usage, « une fois »)
est vérifiée par la décision `Binding` et par le diagnostic `Oversized_Diagnostic` (tests unitaires), pas de bout en bout :
`Run` lit toujours la limite constante `Argv_Limit`. Un test de bout en bout demanderait une limite injectée dans le
chemin `Run` (sous-lot à planifier).

O-U3-1 (Q-U3-5) — 2026-12-04 — orchestrateur (application de la règle « SPARK way » et d'ADR-0045 §4.1) : option A
(dérogation globale MASKING) refusée. Seul le corps POSIX d'`Aclida.OS_Ingress` reste `SPARK_Mode => Off` (liaison OS
décidée par ADR-0045 §4.1) ; ce hit MASKING unique est remonté à l'humain avec la référence, aucun `PRE_REVIEW_ALLOW`
posé par un agent. `Aclida.CLI.Env_Text` et `Aclida.CLI.Environment.Internal` passent en SPARK On et prouvés (round A-4).

Note 2026-12-04 (parent) : la décision orchestrateur sur Q-U3-5 est renommée O-U3-1 (et non A5, qui désigne la décision
humaine A5 de l ADR-0045 : octets bruts pour env et HOME/XDG_*). Décisions humaines de ce lot : A1 à A4 ; décisions
orchestrateur : O-U3-n.

O-U3-2 — 2026-12-05 — orchestrateur (demande du parent ; application d'O-U3-1 et de l'objectif 1.0.0 « libs/cli
prouvé ») : l'écart « `Aclida.CLI.Env_Reader` hors SPARK car son record porte un `String_Type` » est **refusé**.
`String_Type` est utilisé dans des specs SPARK de libs/cli (ex. `aclida-cli-callback_outcome.ads`). La vraie cause est
`pragma SPARK_Mode (Off)` sur la spec publique `aclida-cli-environment.ads:52`, justifiée par « the underlying env
operations are Off » (`:33-35`), justification devenue fausse : l'environnement passe désormais par le seam SPARK
`Aclida.OS_Ingress`. Correctif : spec `Aclida.CLI.Environment` en SPARK On (types publics inchangés) et
`Env_Reader` en SPARK On et prouvé (ou fusionné dans un corps SPARK), tout reste hors SPARK isolé et justifié site par
site. Constat outillage : `gmake pre-review` (MASKING) ne détecte que `SPARK_Mode Off` explicite, pas une unité
nouvelle sans aspect SPARK → suivi pour le lot outillage (parent).

## Q-U3-C1 — 2026-12-05 — codeur sous-lot C — `Get_Raw_Value (Argument_Access)` rend le texte pour les valeurs typées et chaînes

**Projet / lot.** Aclida (CLI Ada/SPARK), sous-lot C de U3 (miroirs `Get_Raw_Value*`, ADR-0045 §4).

**Ce qui est livré.** `Aclida.CLI.Arguments.Get_Raw_Value (Argument_Access) return String` (signature de c2-signatures.md
§C, argument simple) rend les octets reçus quand la valeur est stockée dans `Argument.Values` par l'ingress. Les
arguments typés (entiers, modulaires, flottants, virgule fixe, énumérations, booléens) et chaînes ont leur propre store
brut : leur `Get_Raw_Value` (défini dans chaque instance générique) rend le brut exact. Mais la fonction
`Aclida.CLI.Arguments.Get_Raw_Value (Argument_Access)`, elle, lit le store texte de la base `Argument` : pour un handle
typé ou chaîne, elle rend le **texte** (`007` → `007`, pas `007` brut si la valeur est `1`; pour une chaîne non
ASCII mal formée, le texte U+FFFD et non les octets).

**Pourquoi ce n'est pas trivial.** Le store de la base reçoit son brut par `Set_Last_Raw` seulement quand la surcharge
ingress `Argument` est appelée ; un dérivé typé ou chaîne appelle son propre `Add_Value_From_String` (et donc la base
en texte) sans passer le brut à la base. Faire passer le brut jusqu'à la base demande une primitive « store avec
brut » non publique, appelable depuis les génériques enfants (ou une écriture directe du store, interdite hors
`Argument`).

**Options.**
- **A (recommandée, en place) — documenter.** Le brut au niveau `Argument` n'est exact que pour les valeurs d'un
  `Argument` nu ; un handle typé ou chaîne lit son brut via son instance (`Int_Args.Get_Raw_Value`, etc.). Pas de
  surface publique ajoutée. Risque : un appelant qui prend un `Argument_Access` d'une chaîne et appelle
  `Aclida.CLI.Arguments.Get_Raw_Value` reçoit le texte sans erreur. Pour éviter l'ambiguïté, la fonction a le même
  profil que `String_Args.Get_Raw_Value` : un client qui fait `use` des deux paquets obtient une erreur de
  compilation (pas un choix silencieux).
- **B — brut complet au niveau base.** Une primitive privée de store-avec-brut, appelée par les génériques enfants et
  les chaînes. Coût : ~0,5 j, tests et preuve de `arguments.adb` à refaire. Aucune nouvelle API publique.

**Recommandation.** A pour ce sous-lot (rien de publique ajouté, pas de faux brut visible en test), B si le parent
veut que `Argument_Access` soit exact pour tout handle avant la clôture U3. Réponse attendue : A ou B.

Effet si pas de réponse : A reste en place ; tout le reste du sous-lot C (génériques, tests, preuves) est livré.

**O-U3-4 (orchestrateur, 2026-12-05) — réponse : option B.** ADR-0045 §4, portée A5 (l.262) : `Get_Raw_Value (Arg :
Argument_Access)` couvre « every value-carrying argument, string or typed ». L'option A rendrait le texte pour un
handle typé ou chaîne, contre une décision humaine déjà prise. B n'ajoute aucune API publique (primitive privée de
stockage avec brut). Pas de question à l'humain. Renvoi au codeur du sous-lot C.

## Q-U3-C2 — 2026-12-05 — codeur sous-lot C — contrat public `Add_Value_From_Ingress` : brut ≠ texte

**Projet / lot.** Aclida (CLI Ada/SPARK), sous-lot C de U3. O-U3-5 exige : brut d'une valeur reçue = ses octets reçus
(alias `yes` → brut `yes`, texte observable `true` inchangé) ; brut d'une valeur non issue de l'ingress = texte rendu
par `Get_Value`, octet pour octet.

**Blocage.** Le contrat public de `Aclida.CLI.Arguments.Add_Value_From_Ingress` (`libs/cli/src/aclida-cli-arguments.ads`,
l.822-833) impose `Raw` ≡ `Value` (`WF(Raw) = WF(To_UTF_8 (Value))`) :

```
    procedure Add_Value_From_Ingress
      (Argument_Instance : in out Abstract_Argument;
       Value             : String_Type;
       Raw               : String;
       Outcome           : out Aclida.CLI.Types.Validation_Result)
    with
      Pre'Class =>
        (if To_UTF_8 (Value)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
         then
           Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
           and then Aclida.UTF_8.Substitution.To_Well_Formed (Raw)
                    = Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Value)));
```

Un alias traduit (`yes` → `true`) ou un provider (`007` → rendu `7`) viole cette égalité : le brut ≠ le texte. Le codeur ne peut
donc ni garder `yes` comme brut avec `true` comme texte, ni garder le texte d'entrée (`007`) pour un provider avec le
rendu (`7`) comme brut. Le stockage (`Stored_String_Vectors.Append_Ingress`) n'a pas besoin de l'égalité (il stocke
`Raw` et `Text` séparément ; `Raw` vide ⇒ `Text` vide seulement).

**État actuel (écart à résorber par la réponse).**
1. Alias booléen (`--flag=yes`, env `X=1`) : brut = `true` (texte canonique) au lieu de `yes` / `1`.
2. Provider typé (`Add_Value_From_String`) : texte observable de la base (`Argument.Get_Value`) = rendu (`7`) au lieu de
   l'entrée (`007`) ; depuis `5f348b2a`. L'instance `Get_Value` (type T) ne change pas.
3. Rendus non-ingress alignés sur `Get_Default_Value` de chaque famille (entiers/modulaires `Numeric.Image`, flottants et
   virgule fixe `Display_Image`, énumérations et Boolean_Forms `Representation`) : fait, testé.

**Diff proposé (à valider).** Assouplir le contrat public en « Raw = octets reçus, Value = leur substitution pour une
valeur de l'ingress, ou texte canonique pour une valeur traduite / non issue de l'ingress » :

```
-    with
-      Pre'Class =>
-        (if To_UTF_8 (Value)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
-         then
-           Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH
-           and then Aclida.UTF_8.Substitution.To_Well_Formed (Raw)
-                    = Aclida.UTF_8.Substitution.To_Well_Formed (To_UTF_8 (Value)));
+    with
+      Pre'Class => Raw'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;
```

(et retrait des `Pre` miroirs de `Store_Typed` / `Add_Raw` dans `aclida-cli-types-constrained-*.ads|adb`, mêmes
conditions). Conséquence : `Get_Value` de la base = `Value` (texte observable rétabli pour 2 ; alias = `true`), brut =
`Raw` (octets pour 1 ; rendu pour 2).

**Options.** (A) assouplir le contrat comme ci-dessus (recommandé : une seule surface, aucune API nouvelle, brut =
provenance). (B) garder le contrat et accepter les écarts 1-2 (documentés). Réponse attendue : A ou B.

**Effet si pas de réponse.** Écarts 1-2 restent en place (documentés) ; tout le reste du sous-lot C est livré et prouvé.

**Arbitrage orchestrateur (2026-12-05, avis Codex Astra 10d85f39).**
- Écart 2 = régression (main 43c95630 : `Add_Value_From_String ("007")` → texte de base "007") → **O-U3-6** : texte
  de base = celui de main ; brut non-ingress avec chaîne d'origine = cette chaîne (texte = brut, contrat inchangé) ;
  rendu seulement pour un défaut typé sans chaîne. Corrigé par le codeur, pas de question.
- Option `--flag=yes` (Boolean_Forms) : brut "yes" déjà correct (root_command.adb:5549 → boolean_forms.adb:384).
- Reste un seul cas : variable d'environnement liée à un booléen, valeur traduite (`X=1` → texte "true"). Brut "1"
  exige d'affaiblir le `Pre'Class` public → **question humaine Q-U3-C2bis** (relayée au parent), options :
  A corrigée (Astra) : `(if To_UTF_8 (Value)'Length <= MAX then Raw'Length <= MAX)` (garde l'implication, retire
  l'égalité WF) ; D : garder le contrat, brut "true" pour ce seul cas, documenté. Sans réponse : D en place.

**A5 (humain, 2026-12-05) — réponse à Q-U3-C2bis : option A.** Distincte de la décision « A5 » citée par
l'ADR-0045 (octets bruts argv/env, HOME/XDG). `Add_Value_From_Ingress` `Pre'Class` devient
`(if To_UTF_8 (Value)'Length <= MAX_INPUT_LENGTH then Raw'Length <= MAX_INPUT_LENGTH)` (retrait de l'égalité
`To_Well_Formed`). Env booléen `X=1` → brut "1", texte "true". Preuves des familles typées refaites (prove-unit, 0 non
prouvé), test octets exacts, `meta.decision` tracé (sous-lot E). Listé au rapport prêt-à-merger, section « changements
de contrat public », comme décidé.

## Q-U3-C3 — 2026-12-05 — codeur sous-lot C — env booléen traduit `X=1` : brut "1" impossible sans un ingress enum visible

**Projet / lot.** Aclida (CLI Ada/SPARK), sous-lot C de U3, décision A5 (Pre'Class assoupli, appliqué). Demande :
env booléen `X=1` → texte base `true` (inchangé), brut `1` (base et instance).

**Blocage.** Le booléen d'environnement traduit est `Boolean_Value_Env_Var` (`aclida-cli-types-constrained-booleans.adb`),
dérivé de `Enumeration_Environment_Variable` (instance `Bool_Enums`). Son ingress doit appeler l'ingress de l'énumération
environnement, qui parse la valeur, stocke le texte `true` et le brut `1` (`Store_Typed`). Cet ingress est déclaré en partie
PRIVÉE de `aclida-cli-types-constrained-enumerations.ads` (l.1215, après `private` l.960). Le paquet `Booleans` n'est pas enfant
de `Enumerations` : il ne voit pas cette partie privée. Aucun autre chemin ne donne accès au brut de l'instance (champ `Raws`
privé). Le codeur n'ajoute donc aucune API ; le brut `true` reste en place (écart ouvert).

**Diff proposé (une seule déclaration publique, surcharge d'un primitif existant).** Dans `aclida-cli-types-constrained-enumerations.ads`,
partie publique, juste après la déclaration de `Enumeration_Environment_Variable` (l.~1120), ajouter :

```
+   overriding
+   procedure Add_Value_From_Ingress
+     (Arg     : in out Enumeration_Environment_Variable;
+      Value   : String_Type;
+      Raw     : String;
+      Outcome : out Aclida.CLI.Types.Validation_Result);
```

et dans `aclida-cli-types-constrained-booleans.adb`, `Boolean_Value_Env_Var.Add_Value_From_Ingress` : après la traduction
(`Translated`), appeler `Aclida.CLI.Arguments.Add_Value_From_Ingress (Bool_Enums.Enumeration_Environment_Variable (Arg), Translated, Raw, Outcome)`
(brut = octets reçus `1`, texte = `true`). Le `Pre'Class` nouveau (sans égalité) rend cet appel valide.

**Effet.** Une déclaration publique de plus (override, pas de nouveau nom). Sinon : aucune modification de l'API, brut `true`
pour les alias traduits (écart documenté).

**Options.** (A) accepter la déclaration publique ci-dessus (recommandé : seule façon de tenir la règle de provenance) ;
(B) garder le brut `true` pour les alias traduits (écart permanent). Réponse attendue : A ou B.

**Q-U3-C3 — résolue sans API (O-U3-7).** Le corps `Boolean_Value_Env_Var.Add_Value_From_Ingress` (booleans.adb) appelle
`Bool_Enums.Add_Value_From_Ingress (Bool_Enums.Enumeration_Environment_Variable (Arg), Translated, Raw, Outcome)` : le nom
est celui de la primitive héritée, visible via la vue du type parent ; l'appel est statique (conversion de vue, pas de
'Class) et exécute le corps redéfini en partie privée de `Enumerations`. Compilation sans avertissement. Test
`Test_Env_Alias_Keeps_Received_Octets` : `X=1` → valeur typée `True`, brut `1` (argument-level et instance). Aucune
déclaration publique ajoutée. Le texte de base `true` n'est pas observable pour un handle environnement (Get_Value de la
base ne lit que les arguments) ; il est vérifié par le corps de l'énumération (`Store_Typed`).

## Q-U3-6 — 2026-12-05 — codeur C2b — type privé d'élément de `Extended_Option.Values` (A4) : instanciation impossible

**Projet / lot.** Aclida, sous-lot U3 C2b (A4) : le type des éléments de `Extended_Option.Values` doit devenir un type privé qui garde le brut et rend le texte. Fichier : `libs/cli/src/aclida-cli-command-options.ads`.

**Blocage constaté.** Avec `type Stored_Value is private;` dans la partie visible, `Value_Vectors` (SPARK.Containers.Formal.Vectors) instancié sur `Stored_Value` (l.143-144), et le composant `Values : Value_Vector (Max_Stored_Values)` du record visible (l.178), `alr build` (dev) échoue :
`aclida-cli-command-options.ads:152:04: error: type "Element_Type" must be frozen before this point`, suivi d'une cinquantaine d'erreurs `premature use of private type` / `instantiation error at spark-containers-formal-vectors.ads` et `functional-vectors.ads`. Le conteneur SPARK exige la vue complète de l'élément au gel de l'enregistrement visible. Un type privé dont la vue complète est en partie privée ne peut donc pas être élément de `Value_Vectors` déclaré en partie visible.
Vérifié : arbre revenu à HEAD `79f46a9b`, aucun changement gardé, aucun commit de code.

**Conséquence.** Toute la partie C2b dépend de ce point : `Get_Raw_Value` / `Get_Raw_Value_At` sur `Extended_Option`, surcharge `Add_Value` avec `Raw`, et la provenance brute de `Option_Result` (`Record_Occurrence` context.ads:581, `Make_Occurrence`, `To_Option_Result` context.adb:93, type `Option_Result` context.ads:683). Cette provenance passe par l'entrée enregistrée (`Recorded_Option`, sous-type d'`Extended_Option`, l.478) : le brut doit donc être stocké dans `Values` ou dans le record. Rien de C2b n'est codé.

**Options.**
- (A) `Stored_Value` = record visible à deux composants publics `Text` et `Raw` (`String_Type`). `Value_Vectors` reste inchangé. Coût ~0,5 j. Écart : deux composants publics au lieu d'un type privé ; pas d'accesseur ajouté.
- (B) `Value_Vector` devient un type privé avec discriminant de capacité dans la partie visible (`type Value_Vector (Capacity : Count_Type) is private`) ; le paquetage `Value_Vectors` passe en partie privée ; `Stored_Value` reste privé avec un accesseur `Value_Text`. Les sites à adapter sont ceux qui lisent `Values` (grep : `command-options.adb`, `command-serialization.adb`, `completion-shells-registry.adb`, `context.adb`, `root_command.adb`, un test `VP.Empty_Values`). Coût ~1,5 à 2 j. Écart : le paquetage visible `Value_Vectors` disparaît (même schéma que `Native_Vectors`, A2) ; les opérations exposées sont à lister.
- (C) Brut dans un composant parallèle de `Extended_Option` (un `String_Type` par valeur, hors `Values`). Interdit par A4 (« pas de composant parallèle »), listé pour mémoire.

**Recommandation codeur.** (B) : seule option qui garde `Stored_Value` privé comme A4 le demande. (A) si l'humain préfère livrer plus vite au prix de deux composants publics. Réponse attendue : A ou B.

**Effet.** Arrêt de C2b (aucun commit de code). Aucun accesseur public ajouté. Tests, gate et revue attendent la réponse.

## Q-U3-6 bis — 2026-12-05 — orchestrateur (session 3) — question humaine consolidée (remplace la forme « A ou B » ci-dessus)

**Projet / lot.** Aclida (framework CLI Ada 2022/SPARK), lot U3 « octets bruts à l'entrée » : chaque valeur reçue
d'argv ou de l'environnement garde ses octets d'origine (`Get_Raw_Value`) à côté de son texte UTF-8 réparé. Sous-lot
C2b : la même chose pour l'ancienne API d'options `Extended_Option` (record public de
`libs/cli/src/aclida-cli-command-options.ads`) et pour le résultat d'option du contexte d'exécution (`Option_Result`).

**Déjà décidé (ne se rouvre pas).** Miroirs bruts des getters d'`Extended_Option` et d'`Option_Result`, brut gardé
pour chaque occurrence enregistrée (décision humaine du 2026-12-04, « tous les miroirs ») ; le brut est stocké dans les
éléments de `Extended_Option.Values`, devenus un type privé qui garde texte et brut sous un seul index, sans composant
parallèle (décision humaine du 2026-12-04 sur le stockage) ; `Get_Option_Chain` reste textuel.

**Problème 1 — le type privé décidé ne compile pas tel quel.** Déclarer `type Stored_Value is private` dans
`Command.Options` puis l'utiliser comme élément du vecteur borné public `Value_Vectors` dans la même partie visible est
illégal en Ada (gel d'un type privé avant sa vue complète, RM 13.14). Build dev : `aclida-cli-command-options.ads:152:04:
error: type "Element_Type" must be frozen before this point`.
- (A) Élément = record visible à deux champs publics `Text`, `Raw`. 0,5 j. Contraire à « type privé » ; masquer plus
  tard casse les clients qui lisent les champs (peu réversible).
- (B) Le vecteur lui-même devient privé (`Value_Vectors` passe en partie privée, opérations ré-exposées). 1,5–2 j. Va
  au-delà de la décision (seul l'élément devait changer) ; les clients qui manipulent `Value_Vectors` migrent.
- (D, recommandée) Le type privé est déclaré dans un nouveau petit paquetage public frère,
  `Aclida.CLI.Command.Option_Values` : `type Stored_Value is private` + `function Make (Text : String_Type; Raw :
  String) return Stored_Value`, `function Text (V) return String_Type`, `function Raw (V) return String` (Post
  `'First = 1`), égalité sur les deux. Légal (le paquetage est complet quand `Command.Options` instancie le vecteur). Une
  nouvelle instance de vecteur borné sur `Stored_Value` sert au seul composant `Values` ; l'instance textuelle
  `Value_Vectors` reste pour `Get_Option_Chain` (aucun appelant cassé, ex. test
  `aclida_execution_context_narrow_tests.adb:323`). Visible pour l'utilisateur : le type déclaré du composant `Values`
  change (lecture directe `Opt.Values` → passer par `Text`/`Raw` ou les getters), + ce paquetage et ses 3 fonctions.
  0,5–1 j. Représentation privée modifiable ensuite (réversible).

**Problème 2 — comment le brut arrive jusqu'à l'occurrence enregistrée.** Le chemin réel est
`root_command.adb:5480` `Mirror` → `Context.Record_Occurrence` (public, `aclida-cli-context.ads:581`) →
`Command.Options.Make_Occurrence` (public, `aclida-cli-command-options.ads:511`) → ajout dans `Values`. Les deux
appelés sont publics et ne prennent que le texte ; aucun n'est dans une unité enfant de l'appelant, donc pas de voie
privée.
- (P, recommandée) Ajouter un paramètre `Raw : String` à `Record_Occurrence` et `Make_Occurrence` (changement de
  signature publique ; appelants : root_command + 5 fichiers de tests). Pas de surcharge publique de `Add_Value` :
  `Add_Value (Opt, Value)` garde sa signature et stocke brut = octets du texte (règle déjà décidée pour une valeur non
  reçue) ; une routine locale commune aux deux chemins. +0,25 j.
- (Q) Comme P, plus une surcharge publique `Add_Value (Opt, Value, Raw)` pour les utilisateurs qui remplissent
  `Extended_Option` à la main. +0,1 j ; une API de plus à maintenir, aucun appelant en production.
- Sans paramètre `Raw` : le miroir brut d'`Option_Result` rendrait toujours les octets du texte, ce qui contredit la
  décision « brut gardé pour chaque occurrence ».

**Avis indépendant (Codex Astra 6.2, high, lecture seule).** D légal en Ada 2022 et recommandé ; garder `Add_Value`
inchangé, transporter `Raw` jusqu'à `Make_Occurrence` (= P). Compilation et preuve GNATprove à confirmer par le codeur.

**Recommandation orchestrateur.** D + P.

**Sans réponse.** C2b reste bloqué ; le sous-lot D (brut par provenance pour les arguments, indépendant) avance ; E et
la clôture G attendent C2b.

## Q-U3-E1 — 2026-12-05 — orchestrateur U3 (sub-lot E) — règle de longueur maximale de l'ingress sans exigence

**Projet / lot.** Aclida (framework CLI Ada 2022/SPARK), lot U3 « octets bruts à l'entrée », sub-lot E (exigences et
traçabilité). Décidé et implémenté : une valeur d'argument trop longue (A-U2-5, argv) et une valeur d'environnement
trop longue (A3, par lecteur `Oversized`) est rejetée par un seul diagnostic d'usage, non convertie.

**Problème.** Cette règle n'est énoncée par aucune exigence : ni dans `requirements/llr/` (llr_8_parse, llr_17_env),
ni dans les backlogs. Les 24 tests qui la vérifient ne peuvent donc citer aucune LLR ; ils portent
`--@covers none: TAG-GAP … (length rule, Q-U3-E1)`. Fichiers : `aclida-cli-environment-oversized_tests.adb` (12),
`aclida-cli-ingress_tests.adb` (6), `aclida_typed_ingress_limit_tests.adb` (4), `aclida_argv_ingress_tests.adb` (2).
Les anciennes citations `llr_17_env_backlog.1` et `llr_8_parse_backlog.1` étaient fausses : ce texte ne dit rien de la
longueur.

**Exemple.** `ACLIDA_X=<valeur de 5 000 caractères>` avec une limite de 4 096 : aucune conversion, un seul message
d'usage, pas de handler, et le défaut n'est pas appliqué.

**Options.**
- (a) Ajouter deux exigences traçées : `llr_8_parse.61` (argv : une valeur au-delà de la limite est rejetée, un seul
  diagnostic, pas de handler) et `llr_17_env.36` (environnement : même règle par lecteur, la présence compte). Coût :
  environ 0,25 j de rédaction, puis relancer validate-reqs et trace-check ; les 24 tests citent alors ces identifiants.
- (b) Garder TAG-GAP et accepter, jusqu'à la version 1.0, que la règle de longueur reste sans exigence tracée.

**Recommandation.** (a). La règle est décidée et observable : sans exigence, elle est la seule garantie de
l'ingress qui n'est pas traçable.

**Effet sans réponse.** La validation passe (les tests restent exécutés, la règle reste testée) mais la règle reste
hors traçabilité. Aucune action bloquante.

## Q-U3-E2 — 2026-12-05 — orchestrateur U3 (sub-lot E) — clauses testées sans exigence tracée

**Projet / lot.** Même lot U3 ; ces clauses sont testées et implémentées mais aucune LLR tracée ne les énonce. Les
tests portent `--@covers none: TAG-GAP …` (aucune citation de faux positif).

**Clauses concernées (fichier:ligne des tests).**
1. Conteneur `Native_Vectors` (A2) : vide, ajout et élément — `aclida_raw_values_tests.adb:118`, `:127`.
2. Argument sans valeur, sans défaut : brut — `aclida_raw_values_tests.adb:149`, `:246`.
3. Chemins `HOME` / `XDG_*` bâtis depuis les octets bruts (hlr_6.6 le dit, aucune LLR) :
   `aclida_completion_tests.adb:4038`, `:4075` (valeur vide = non définie pour le chemin d'installation).
4. Env : découpage par champ avec octets bruts par champ (provenance) — `aclida_env_raw_tests.adb:140` ;
   argv gagne sur l'env, brut = octets argv — `:182`.
5. Lecture unique par recherche (instantané) — `aclida-os_ingress_tests.adb:240`.
6. Seam sur chaîne contrainte mal formée, hors chemin argv — `aclida_types_constrained_strings_tests.adb:571`.

**Options.**
- (a) Ajouter une LLR par groupe (1 : conteneur ; 2 : valeur sans défaut ; 3 : chemins HOME/XDG ; 4 : provenance par
  champ et précédence argv/env ; 5 : instantané ; 6 : seam). Coût : environ 0,5 j, puis recalcul des citations.
- (b) Accepter ces clauses en TAG-GAP. Les clauses 3 et 4 touchent des exigences déjà décidées (hlr_6.6, ADR-0045 § 4) :
  seule la clause 1 et la clause 5 sont des détails d'API.
- (c) Mixte : (a) pour 3 et 4 (décidées), (b) pour 1, 2, 5, 6.

**Recommandation.** (c).

**Effet sans réponse.** Validation et trace-check passent avec ces clauses en TAG-GAP ; la traçabilité de hlr_6.6 se
limite à llr_17_env.35 (POSIX).

O-U3-11 — 2026-12-05 — orchestrateur, réponse à Q-U3-E1 et Q-U3-E2 (application de décisions déjà prises) : E1 → (a)
`llr_8_parse.61`, `llr_17_env.36` ; E2 → (a) pour les groupes 2, 3, 4 (`llr_8_parse.62`, `llr_17_env.37`–`.39`),
TAG-GAP pour 1, 5, 6. Commits 3880af4e, c3e7dd0f, 475d253f, 9bf1a9cf.

A6 — 2026-12-05 — humain (relayé par le parent 49ac91b2), point 2 de Q-U3-6 bis : **P**. Paramètre `Raw : String`
ajouté à `Context.Record_Occurrence` et `Command.Options.Make_Occurrence` ; `Add_Value (Opt, Value)` inchangé (brut =
octets du texte) ; pas de surcharge publique `Add_Value`. Changement de contrat public à lister au rapport final.

Point 1 de Q-U3-6 bis — 2026-12-05 — non tranché ; variante demandée par l'humain vérifiée par l'orchestrateur : paquet
IMBRIQUÉ `Option_Values` (type privé `Stored_Value`, `Make`/`Text`/`Raw`) dans la partie visible de
`Command.Options`, instance `SPARK.Containers.Formal.Vectors` déclarée après lui → légal (GNAT 16.1 gprbuild RC 0),
SPARK (gnatprove check RC 0 ; silver level 1 : 145 checks prouvés). Différence avec le frère : nom
`Command.Options.Option_Values.Stored_Value`, pas d'unité nouvelle, corps dans `command-options.adb`. Recommandation
orchestrateur : imbriqué. Réponse attendue = A7.

A7 — 2026-12-05 — humain (relayé par le parent 49ac91b2), point 1 de Q-U3-6 bis : **paquet imbriqué**. Dans la partie
visible de `Aclida.CLI.Command.Options` : `package Option_Values` (type privé `Stored_Value`, `Make`, `Text`, `Raw`),
`Equal` avec `Global => null`, puis instance `SPARK.Containers.Formal.Vectors` sur `Stored_Value` pour le seul
composant `Values` ; `Value_Vectors` (textuel) et `Get_Option_Chain` inchangés. Changement de contrat public à lister
au rapport final.

## Q-U3-C2b-1 — 2026-12-05 — codeur C2b (orchestrateur parent) — `Stored_Value` avec invariant de type : GNATprove refuse l'instanciation du vecteur

**Projet / lot.** Aclida (CLI Ada 2022/SPARK), lot U3, sous-lot C2b (décision A7) : chaque valeur stockée par une option
(`Extended_Option.Values`, `libs/cli/src/aclida-cli-command-options.ads`) garde son texte et les octets reçus. Le
paquet imbriqué `Option_Values` porte le type privé `Stored_Value`.

**Constat.** `Stored_Value` est un record `Text_Value : String_Type` + `Raw_Value : Native_Vectors.Vector`, avec
l'invariant `Length (Raw_Value) = 1`, qui rend `Raw` total (sans précondition). Build dev et release, `gmake test`
(3078 tests, 0 échec) et `gmake e2e` passent. Mais `gmake prove-unit UNIT=libs/cli/src/aclida-cli-command-options.adb`
échoue : `aclida-cli-command-options.ads:191:04: access to incomplete or private type which needs an invariant check is
not yet supported` (instanciation de `SPARK.Containers.Formal.Vectors` sur `Stored_Value`). Sans invariant,
`Native_Vectors.Element (Raw_Value, 1)` n'est pas prouvable ; une précondition publique sur `Raw` ne se transmet pas
aux appelants prouvés. Le commit 3c16f383 (`feat(cli): keep the octets received for option values`) est donc rouge
sur le gate prove.

**Options.**
- (a) (recommandée) Stockage discriminé : `Stored_Value (Raw_Length : Natural)` avec `Raw_Value : String (1 .. Raw_Length)`.
  `Raw` devient total, sans invariant. Conséquence : le type devient indéfini (`type Stored_Value (<>) is private`, pas
  `is private` strict) ; `Values` ne peut plus être un vecteur borné `SPARK.Containers.Formal.Vectors` de cet élément,
  il faut un conteneur à éléments indéfinis (`Unbounded_Vectors`), et `Max_Stored_Values` est tenu par la précondition
  de `Add_Value` et `Make_Occurrence`. Écart de contrat public : `Extended_Option.Values` change de type. Coût : 2 à 3 j.
  Réversible tant que `Extended_Option` n'est pas publié.
- (b) Garder l'invariant et sortir `Option_Values` de SPARK (`SPARK_Mode => Off`) : exception permise seulement aux
  frontières `Off`, décision humaine (AGENTS.md). Coût : 0,5 j. `Extended_Option` perd alors sa preuve sur `Values`.
- (c) Un accesseur total `Octets_Of` dans `Native_Vectors` (API publique non listée). Ne résout pas la preuve tant que
  l'invariant n'est pas supporté : écarté.

**Effet sans réponse.** Le commit 3c16f383 reste rouge sur `prove-unit` (command-options). Le test argv
`Test_Option_Result_Keeps_Octets_From_Argv` (`aclida_argv_ingress_tests.adb`) est écrit mais non compilé ni commité.
`gmake pre-review` n'est pas lancé. Rien d'autre du lot n'est bloqué.

## Q-U3-C2b-2 — 2026-12-05 — orchestrateur session 4 — prouver « brut restitué » de `Stored_Value` sans Unbounded_String

**Projet / lot.** Aclida, lot U3 (octets bruts argv/env), sous-lot C2b : chaque valeur d'option garde texte + octets
reçus dans le type privé `Option_Values.Stored_Value` (API A7, inchangée).
**Constat.** Brut stocké en `String_Type` (règle projet), sans invariant : erreur GNATprove « invariant check not yet
supported » levée ; build, 3080 tests, e2e verts ; reste 1 non prouvé NOUVEAU :
`aclida-cli-command-options.ads:168:56: postcondition might fail, cannot prove Raw (Make'Result) = Octets`.
Cause : anystrings ne promet que la longueur de `To_String_Type`, pas l'aller-retour octets → String_Type → octets.
Exemple : `Make (Text, Octets => (C3, 28))` puis `Raw` rend bien `(C3, 28)` (test vert) mais ce n'est pas prouvé.
**Déjà décidé.** API A7 ; pas d'invariant ; pas d'Unbounded_String ; pas de SPARK Off ; pas d'Assume.
**Options.** (1, recommandée) Contrat dans anystrings (lib sœur, backend standard) : Post d'aller-retour
`To_UTF_8 (To_String_Type (S)) = S` (ou lemme ghost) ; worktree anystrings, bump de pin, push à autoriser ; ~0,5 j ;
précédent : postconditions de longueur ajoutées 2026-11-09 ; jetable à U7 (retrait d'anystrings). (2) Retirer
`and then Raw (Make'Result) = Octets` de la Post publique de `Make` (garder `Text (Make'Result) = Value`) : 0 j,
comportement inchangé et testé, perte de la garantie prouvée pour les appelants SPARK ; à rétablir à U7. (3) Exception
à la règle String_Type : `Unbounded_String` privé (essai Astra : 123 checks, 0 non prouvé) ; 0,2 j.
**Sans réponse.** C2b reste non commité (travail dans l'arbre) ; E, puis G bloqués derrière C2b.

A8 — 2026-12-05 — humain (relayé par le parent 49ac91b2), Q-U3-C2b-2 : **option 1, contrat dans anystrings** : Post
d'aller-retour des octets sur le backend standard (`To_UTF_8 (To_String_Type (S)) = S` ou lemme ghost équivalent),
prouvée dans anystrings, sans Assume ; si ça ne prouve pas côté anystrings → retour humain avec le message exact. Post
de `Make` intacte. Procédure lib sœur : worktree anystring dédié, codeur neuf n'écrivant que là, aucun push ni
changement du checkout partagé sans accord explicite (diff montré).
A9 — 2026-12-05 — humain : pas de commit WIP ; finir C2b, puis E.

## Q-U3-NV-1 — 2026-12-05 — orchestrateur session 4 — second repli de `Native_Value` (root_command.adb:169-176)

**Projet / lot.** Aclida, lot U3 (octets bruts argv/env). `Native_Value` rend le texte UTF-8 au lieu des octets reçus
si ceux-ci ne redonnent pas le texte ou dépassent `Substitution.MAX_INPUT_LENGTH` ; aucun test ne l'exécute.
Atteignable : (i) par longueur via `Run (App, Argv)` (≥ 238 609 295 octets ill-formés ; `Argv_Limit` = 715 827 861 >
borne de la garde 715 827 882 / 3 d'expansion) ; (ii) par un défaut de localisation (argv `2D 3D 80` = `-=` + `80`,
jeton unique → élément entier, brut `EF BF BD` au lieu de `80` ; avis Astra adcf938f, déduit du code).
**Options.** (1) prouver la cohérence octets↔texte entre frontières de décodage (lemmes OS_Ingress_Decoding,
AoRTE), `Native_Value` rend toujours `Candidate`, lignes 169-176 retirées ; ~2–3 j ; API et seuil inchangés.
(2) abaisser le seuil Oversized (A3) à 238 609 294 ; branche d'égalité restante. (3) documenter ; rouge de couverture.

A10 — 2026-12-05 — humain (relayé par le parent 49ac91b2) : **option 1**. Lemmes `Aclida.OS_Ingress_Decoding` +
indices de tranche, AoRTE, sans Assume/Annotate ; `Native_Value` rend toujours `Candidate`, lignes 169-176 retirées ;
API et seuil Oversized (A3) inchangés. Ordre : E → correctif localisation `-=` (test 3 octets d'abord) → sous-lot A10
(codeur neuf ; si la preuve bute : retour avec message GNATprove exact, escalade normale). Tests de longueur
uniquement par limite injectée. Trace `meta.decision` A10.

## Q-U3-E-1 — 2026-12-06 — codeur E r5 (Opus 5.5) — quelle HLR porte la limite de longueur d'ingress ?

**Projet / lot.** Aclida (framework CLI Ada 2022/SPARK), lot U3 (octets bruts argv/env), sous-lot E (exigences). La
revue r4 (DO NOT SHIP) relève que les LLR `llr_17_env.41` à `.44` (requirements/llr/llr_17_env.yaml:860-927 :
lecteurs de complétion, chaîne de locale, prérequis d'environnement, détection du shell, chacun face à une valeur
d'environnement plus longue que la limite d'ingress) raffinent `hlr_6_cli_env_config.6`
(requirements/hlr/hlr_6_cli_env_config.yaml:103-117), qui ne parle que d'UTF-8 mal formé et d'octets natifs, jamais
d'une limite de longueur. La limite est celle décidée par A3 (2026-12-04, variante `Oversized` par lecteur) et par
utf8-string-type A-U2-5 (argv) : seuil `Argv_Limit` = 715 827 861 octets, borne au-delà de laquelle le décodage
(expansion ×3 en U+FFFD) ne tient plus dans `Natural` ; elle sert l'absence d'erreur à l'exécution.

**Constat.** Aucune HLR de requirements/hlr/ ne mentionne une limite de longueur d'ingress (recherche « limit »,
« length », « ingress », « Argv_Limit », « octet » : seules `hlr_6_cli_env_config.6` et `hlr_2_cli_parsing.11`,
toutes deux sur l'UTF-8 mal formé). Le même défaut touche `llr_17_env.36` et `.40` (même parent) et
`llr_8_parse.61` (rejet d'une valeur argv trop longue, parent `hlr_2_cli_parsing.11`, llr_8_parse.yaml:1232-1246).
Le packet interdit à un agent de créer une HLR : arrêt, rien n'est modifié.

**Feuilles CONOPS existantes qui couvriraient** (aucune feuille nouvelle requise) : §3.5 (« Text crosses the
framework's interface as well-formed UTF-8 … command-line or environment-variable value … reaches the handler »,
conops.md:130-136) et §7.1 (« free of run-time errors by design … every parse … failure is a result value »,
conops.md:183-189).

**HLR proposées (EARS, une seule « shall »).**
- `hlr_6_cli_env_config.7` (source CONOPS §3.5, §7.1) : « When an environment-variable value is longer than the
  framework's ingress length limit, the framework shall count the variable as present and decode no text from it,
  each reader of the variable then applying its documented rejection or fallback. »
- `hlr_2_cli_parsing.12` (source CONOPS §3.5, §7.1) : « When a command-line value is longer than the framework's
  ingress length limit, the framework shall reject it with one usage diagnostic without decoding it. »

**Options.**
- **A (recommandée)** — créer ces deux HLR (meta.decision « utf8-u3 A3 2026-12-04, utf8-string-type A-U2-5 ; revue E
  r4 P1 ») ; re-parenter `llr_17_env.36`, `.40`–`.44` (+ la nouvelle LLR issue de la scission de `.42`) vers
  `hlr_6_cli_env_config.7`, et `llr_8_parse.61` vers `hlr_2_cli_parsing.12`. Coût : ~0,5 h. Traçabilité exacte.
- **B** — amender `hlr_6_cli_env_config.6` et `hlr_2_cli_parsing.11` pour y ajouter la limite. Elles deviendraient
  composées (deux comportements, risque RS.3 / W-RS3 sur la HLR). Déconseillé.
- **C** — garder le parent actuel avec une justification `meta.decision`. Ne lève pas P1 ; la revue refusera.

**Indépendant de la réponse.** P2 (scinder `.42` en deux LLR, une « shall » chacune, citations `--@covers` mises à
jour) est prêt à faire dans la même passe dès la réponse.

**Sans réponse.** Sous-lot E bloqué (aucun fichier modifié hors cette question).

Avis Astra (codex/gpt-6.2-astra high, a199a2e9, 2026-12-06) sur Q-U3-E-1 : aucune HLR existante ne couvre la longueur
(hlr_6:77 et hlr_3_cli_validation:87 = dimensionnement de conteneurs / politique applicative). **A**, avec : (a) textes
resserrés — env : « When an environment-variable value exceeds the ingress limit in octets, the framework shall treat
it as a present variable whose text is unavailable. » ; argv : « When a command-line value exceeds the ingress limit in
octets, the framework shall reject that value with exactly one usage diagnostic. » (effets par lecteur en LLR ;
« without decoding » non observable) ; (b) préciser dans hlr_6.6 et hlr_2.11 que la livraison UTF-8 vaut jusqu'au
seuil inclus (sinon valeur mal formée ET trop longue = deux réponses incompatibles) ; (c) re-parenter aussi les deux
LLR issues de la scission de `.42`. Sources CONOPS §3.5 + §7.1 suffisantes ; seuil et A3/A-U2-5 dans meta.decision.
Recommandation orchestrateur U3 : A + (a)(b)(c).

A11 — 2026-12-06 — humain (relayé par le parent 49ac91b2) : **A.** Créer deux HLR à une seule « shall », sources CONOPS
§3.5 et §7.1, formulations exactes : env « When an environment-variable value exceeds the ingress limit in octets, the
framework shall treat it as a present variable whose text is unavailable. » ; argv « When a command-line value exceeds
the ingress limit in octets, the framework shall reject that value with exactly one usage diagnostic. » Re-parenter
les 8 LLR (llr_17_env.36, .40–.44, les deux issues de la scission de .42 ; llr_8_parse.61 côté argv). Préciser « jusqu'au
seuil inclus » sur hlr_6_cli_env_config.6 et hlr_2_cli_parsing.11. meta.decision A11. Agent Opus d54ebdcc autorisé à
créer ces HLR dans ce cadre exact et rien d'autre ; puis revue r6 Terra neuve.

## Q-U3-A10-1 — 2026-12-06 — orchestrateur session 5 — `Native_Value` n'est pas analysé par GNATprove : comment tenir A10 ?

**Projet / lot.** Aclida, lot U3 (octets bruts argv/env). A10 (option 1) : prouver, par des lemmes dans le paquet privé
`Aclida.OS_Ingress_Decoding`, que les octets entre deux frontières de décodage redonnent la tranche du texte, prouver
les indices de tranche de `Native_Value` (root_command.adb:154), puis retirer son repli (lignes 169-176).
**Fait nouveau.** `Native_Value` est hors SPARK : gnatprove.out:696 « unit root_command, 5 … out of 1216 analyzed »,
:1418 « Native_Value … skipped; SPARK_Mode => Off ». Retirer le repli donne un prove-unit vert mais vide (codeur A10
891b272b, arrêt sans commit). Le lien « texte du jeton = tranche de l'élément argv » vient de l'invariant du lexer et
n'est porté par aucun type ; il reste testé, pas prouvé, quelle que soit l'option.
**Déjà décidé.** Pas d'Assume/Annotate, pas de code défensif, seuil A3 inchangé, API publique inchangée.
**Options.**
- (a, recommandée, Astra 22324d35) Fonction SPARK prouvée dans le paquet privé (aucune API publique) :
  `function Raw_Slice (Raw : String; Before, Through : Natural) return String with Pre => Raw'Length <=
  Substitution.MAX_INPUT_LENGTH and then Before <= Through and then Through <= Scalar_Count (Raw);` Post : octets entre
  `Octets_Before (Before)` et `Octets_Before (Through)`, et leur décodage = tranche [Before, Through) du décodage de Raw
  (lemmes de monotonie et de conservation). `Native_Value` (Off) rend toujours `Raw_Slice`, repli retiré ; le cas
  « expansion ×3 » ne déclenche plus de repli (on ne redécode plus le texte). Prouvé : la tranche et ses indices.
  Testé : préconditions à l'appel Off et lien lexer. 3 à 5 j (A10 annonçait 2-3). Réversible localement.
- (b) Passer `Native_Value` seul en SPARK : 1 à 3 j d'investigation en plus de (a), issue incertaine, lien lexer
  toujours testé. Corps entier de root_command : plusieurs semaines (hors lot, Track 3).
- (c) Réviser A10 : garder le repli, le couvrir par limite injectée (seuil privé), documenter. 0,5-1 j. Aucune preuve
  de cohérence ; une valeur très mal formée peut encore perdre ses octets natifs.
**Sans réponse.** A10 en attente ; le reste du lot avance (E, complément E). G reste bloqué (tour éteinte).

A12 — 2026-12-06 — humain (relayé par le parent 49ac91b2), Q-U3-A10-1 : **(b)** = (a) + Native_Value en SPARK.
`Raw_Slice` SPARK prouvé dans le paquet privé `Aclida.OS_Ingress_Decoding` (Pre : Raw'Length ≤
Substitution.MAX_INPUT_LENGTH, Before ≤ Through ≤ Scalar_Count (Raw) ; Post : décodage du résultat = tranche du décodage
de Raw), repli root_command.adb:169-176 retiré, PLUS `Native_Value` seule en SPARK_Mode On et prouvée (reste de
root_command hors SPARK). Aucune API publique, ni Assume/Annotate, ni code défensif. Lien lexer documenté comme testé.
Deux étapes commitées séparément : (1) Raw_Slice prouvé + appel depuis Native_Value + repli retiré + tests ;
(2) Native_Value en SPARK. Si (2) bute après l'escalade normale (message GNATprove exact) → parent ; (1) reste acquis.

A13 — 2026-12-06 — humain (relayé par le parent 49ac91b2), E r7 P1 : **(i)** Opus d54ebdcc applique le correctif de
llr_17_env.44 (« use no text from it and proceed as for an empty candidate », comportement et tests inchangés), APRÈS
l'étape 1 d'A12 (un seul écrivain), puis relecteur Terra neuf r8. Exception humaine à l'échelle épuisée pour ce seul
correctif ; si r8 refuse encore → retour au parent avec l'état.

## Q-U3-A14 — 2026-12-06 — orchestrateur session 5 — la preuve de `Raw_Slice` (A12) bute deux fois : quelle suite ?

**Projet / lot.** Aclida, lot U3 (octets bruts argv/env). A12 : `Raw_Slice` prouvé dans un paquet privé (Post : octets
entre deux frontières ET décodage du résultat = tranche du décodage), appelé par `Native_Value` dont le repli
root_command.adb:169-176 (texte rendu au lieu des octets) est retiré ; puis `Native_Value` en SPARK.
**Constat.** Étape 1a livrée et SHIPS (2b7471b1, lemmes UTF-8 en paquet privé). 1b : Haiku bute (23 VCs « step
limit »), Sonnet bute après 4 architectures (22 VCs « step limit » restantes dans 4 nouvelles unités ; WIP sur la
branche locale wip/u3-a12-raw-slice @e278ad21). Défaut de conception du WIP : `-gnata` est actif (aclida_common.gpr:32,
aclida_cli.gpr:59) donc le ghost s'exécute (replay O(n²)), et `Decode` construit une table non ghost `Boundaries`
d'une entrée par octet : 5,33 Gio au seuil d'ingress 715 827 861 octets. Inacceptable (pas de grosse allocation).
**Déjà décidé.** Pas d'Assume/Annotate, pas de code défensif, budget --steps 11200 fixe, aucune API publique, seuil
A3 inchangé ; un seul décodeur (To_Well_Formed délègue) ; lien « texte du jeton = tranche » testé, non prouvé.
**Options** (avis Astra 5f4d25ae, estimations en jours) :
- (d, recommandée) Opus 5.5 neuf, tentative BORNÉE à 2 j : prouver le pas local et sa composition sur le décodeur
  effectif, parcours à deux curseurs en espace O(1), aucune table ni ghost coûteux à l'exécution. Réussite → suite
  de (a) ; échec → (b) sans nouvelle question. Rien de livré pendant l'essai.
- (a) A12 intégral : 4-8 j (Raw_Slice) + 1-3 j (Native_Value SPARK), risque élevé. Octets ET décodage prouvés.
- (b) Réviser A12 : Post de Raw_Slice sur les octets seuls (bornes + copie exacte prouvées), décodage testé.
  1-3 j + 1-3 j. Perte : rien ne prouve qu'une sous-partie tronquée `E2 82` reste groupée en UN seul U+FFFD après
  découpe ; contrat renforçable plus tard.
- (c) Revenir sur A10/A12 : garder le repli, couvert par test à limite injectée ; 0,5-1 j. Aucune preuve de
  cohérence ; texte expansé au-delà du seuil → texte rendu, octets natifs perdus.
- Variante transverse « ghost désactivé à l'exécution » : `pragma Assertion_Policy (Ghost => Ignore)` local aux
  unités concernées (précédent aclida-utf_8-case_mapping.ads:38), sans toucher Global_Configuration_Pragmas. Valable
  pour supprimer le coût du ghost ; GNATprove garde les obligations ; ne supprime PAS une allocation non ghost ;
  effet tests : les Post/assertions qui citent du ghost ne sont plus vérifiées à l'exécution des tests (la preuve
  les couvre). Recommandée en complément de (d)/(a)/(b) si un ghost coûteux reste nécessaire.
**Sans réponse.** A12 en attente (rien de livré au-delà de 1a). Le reste avance (E r8, puis complément E). G bloqué
derrière A12 et le push anystring.

A14 — 2026-12-06 — humain (relayé par le parent 49ac91b2), Q-U3-A14 : **(d)** Opus 5.5 NEUF, tentative bornée à 2 jours
(depuis son lancement) : pas de décodage + composition sur le décodeur réel, deux curseurs, mémoire constante, ni table
par octet ni ghost coûteux à l'exécution. Réussite → A12 continue (retrait du repli, puis Native_Value SPARK). Échec à
2 j ou blocage avéré avant → bascule automatique sur (b) Post octets seuls (bornes + copie exacte), décodage testé, sans
nouvelle question ; signaler la bascule au parent.
A15 — 2026-12-06 — humain : **oui**, `pragma Assertion_Policy (Ghost => Ignore)` limité aux unités concernées
(précédent aclida-utf_8-case_mapping.ads:38), sans toucher Global_Configuration_Pragmas ; GNATprove garde les obligations.

## Q-U3-A16 — 2026-12-06 — orchestrateur session 6 — état SPARK de la façade privée `Aclida.OS_Ingress`
Lot U3 (ingress UTF-8 : argv/env gardent leurs octets bruts). La façade privée `Aclida.OS_Ingress` (libs/common, corps
POSIX SPARK_Mode Off) déclare l'état de l'OS. Une preuve complète sans cache de common a révélé deux défauts introduits
par U3 (absents de main, masqués par l'incrémental) : (1) 42 E0006 (fonctions non volatiles lisant un état
Async_Writers) — CORRIGÉ par 5f353505 (O-U3-18 : OS_State = environnement Async_Writers, Argument_State = argv
Async_Readers + Initializes ; signatures/Pre/Post inchangées ; tests verts) ; (2) RESTE 2 erreurs de légalité
« OS_State / Argument_State needs to be a constituent of some state abstraction » (SPARK RM 7.2.6(3) : l'état d'un
enfant PRIVÉ exige Part_Of vers un état du parent ou d'un descendant PUBLIC ; `Aclida` est Pure, sans état) →
prove-diff common = 2 NEW, clôture exige 0.
Options : (A, recommandée, avis Astra e97dda80) nouvel enfant PUBLIC `Aclida.OS_State` portant seulement les deux états
(aucune opération, corps vide Off, modèle aclida-cli-user_code.ads:34) ; OS_Ingress le cite dans ses Global ; aucun
appelant cli modifié ; ~30 lignes, réversible. (B) accepter 2 NEW en baseline (violation de légalité subsiste). (C)
Abstract_State sur `Aclida` (spec racine publique, lever Pure ; déconseillé).
Sans réponse : Native_Value SPARK (A12 étape 2) et complément E continuent ; seule la clôture G est bloquée.
A16 — 2026-12-06 — humain (relayé par le parent 49ac91b2), Q-U3-A16 : **(A)**. Nouvel enfant public `Aclida.OS_State`
ne déclarant QUE les deux états abstraits (aucune opération, aucun type), corps vide SPARK Off (modèle
aclida-cli-user_code.ads:34) ; OS_Ingress y rattache ses états (Part_Of) et le cite dans ses Global ; aucun appelant
libs/cli modifié ; note dans plan.md (pas de révision d'ADR). Gate : preuve complète common sans cache, prove-diff
common NEW = 0, build, test. À lister au rapport final (nouveau nom public).

## Q-U3-G1 — 2026-12-06 — orchestrateur session 7 — prérequis de clôture G : publier le correctif anystring
Lot U3 (ingress UTF-8 : argv/env gardent leurs octets bruts). La preuve U3 s'appuie sur une Post ajoutée à anystring
(backend standard) : `To_String_Type (Raw)` puis `To_UTF_8` rendent exactement les octets de `Raw`, borne basse 1.
Branche anystring `feat/octet-round-trip` = cd06b17 + f824ed8 sur 914f551 (pin actuel d'Aclida), NON poussée,
relue SHIPS deux fois. Runner 2abd0d4f, 2026-12-06 : run_all_backends RC 0 (5 backends × 143/143), preuve standard
RC 0 (594 checks, 0 non prouvé ; client 625, 0 non prouvé). 8 fichiers, +112/−3 ; specs : Post de
`Standard_String_Operations.To_UTF_8` (= To_String (Source), 'First = 1) et de `String_Types.To_String_Type`
(+ To_UTF_8 (Result) = Source) ; nouvelle sonde de test + 1 test. Journaux : /tmp/u3-anystring-runner/.
Constat nouveau : origin/master d'anystring = d13a3ef (12 commits après 914f551 : String_Type privé sur vss, Post de
"=" sur les backends non standard ; un lot Aclida « anystring pin bump » vers d13a3ef est gelé). Merge à blanc
d13a3ef + f824ed8 : sans conflit. Pas de fast-forward possible.
Options : (A, recommandée) rebaser feat/octet-round-trip sur d13a3ef, re-runner (backends + preuve), push + ff master ;
pin U3 → nouveau HEAD master (embarque les 12 commits, testés par le gate G). (B) pousser la branche telle quelle et
merger (commit de merge) sur master ; pin U3 = ce merge (mêmes 12 commits embarqués). (C) pousser la branche seule,
pin U3 = f824ed8 (hors master, sans les 12 commits ; master à merger plus tard). Toutes réversibles avant merge U3.
Étapes après accord : push + master (humain, ou runner sur accord explicite) ; MAJ checkouts partagés
~/workspaces/anystring local (détaché 914f551, `.serena/project.yml` modifié localement), tour pc-amd-wsl, VPS
paseo-agents (runner via ssh, sur accord) ; bump tools/ci/siblings.txt (commit dédié, codeur Haiku) ; restauration
symlink 2sulhz1d/anystring → ~/workspaces/anystring et des 44 alire.lock (orchestrateur via runner).
Sans réponse : clôture G bloquée ; rien d'autre en cours (A16 SHIPS r1 48a0f836, 0 finding bloquant).
A17 — 2026-12-06 — humain (relayé par le parent 49ac91b2), Q-U3-G1 : **(A)**. Rebaser feat/octet-round-trip sur
origin/master d13a3ef (worktree anystring-u3-a8), runner neuf run_all_backends + preuve standard (mêmes totaux). Vert →
accord pour push de la branche + fast-forward master sur ce commit (clé id_rsa_github), puis vérifier la CI GitHub
d'anystring (gh run list). Rouge → stop, rapport.
A18 — 2026-12-06 — humain (relayé par le parent 49ac91b2) : checkout partagé local ~/workspaces/anystring : git stash
(.serena/project.yml), checkout du nouveau master, stash pop ; tour et VPS : ~/workspaces/anystring au même commit
(ssh, runner). Accord pour ces trois mises à jour. Puis bump tools/ci/siblings.txt (commit dédié), restauration
symlink + 44 alire.lock, vérification de compilation U3 contre le checkout partagé ; ne pas toucher le worktree gelé
anystring-pin-d13a3ef (partiellement obsolète : pin d13a3ef absorbé par U3) ; puis G sur la tour.
A19 — 2026-12-06 — humain (relayé par le parent 49ac91b2) : oui, sur la tour et le VPS, mettre à jour les bare
~/git/anystring.git : fast-forward de master (ou création) vers c5ca8f6, sans force ni réécriture ; divergence → arrêt.

## Q-U3-A20 — 2026-12-06 — orchestrateur session 8 — clôture couverture/pre-review du lot U3 : 3 décisions
QUESTION: Lot U3 du chantier « une seule représentation de chaîne UTF-8 » (ADR-0045) : les arguments de ligne de
commande et variables d'environnement gardent leurs octets bruts (raw) ; le texte UTF-8 en est dérivé, chaque octet
invalide devenant U+FFFD (3 octets de texte par octet brut). Gate de clôture G r2 (tour, 64a3cc36) : 18/20 verts ;
rouges = couverture (check-coverage) et pre-review (règle MASKING). Déjà décidé, non rouvert : A1–A19 ; preuves
prove-diff NEW 0 sur les 7 crates ; aucune exemption Xcov hors SPARK_Mode Off ; ni Assume ni Annotate GNATprove.
Tests ajoutés pour toutes les lignes atteignables à coût normal (lots G1a fait, G1b et G2 en cours).

**1. Gardes de stockage jamais exécutées (introduites par U3).** `Store_Ingress` (corps privé
libs/cli/src/aclida-cli-arguments.adb:351-366) refuse un texte > Natural'Last/3 (≈ 715 Mo). Avis Codex Astra (high),
vérifié dans le code : le refus est un VRAI chemin d'erreur, pas du code mort. Exemple : argv explicite de 238 609 295
octets 0xFF → raw accepté (limite d'ingress Argv_Limit = Natural'Last/3 sur le raw, aclida-cli-ingress.ads:36) → texte
715 827 885 octets → refusé. Le commentaire « no gap » aclida-cli-ingress.ads:20-24 est faux (il raisonne sur la borne de
conversion, pas de substitution). Lignes concernées : arguments.adb 360-362, strings.adb 2720-2722 (chemins simples) ;
enumerations.adb 1156/1175/1194 et boolean_forms.adb 280/303/365/385 (un alias peut dépasser la borne) ; et, pour
integers/modular/floats/fixed_point (3 lignes chacun : 513/527/541, 670/684/698, 743/757/771, 721/735/749), des
`Is_Ok` faux après un contrôle de texte réussi, réellement inatteignables. Le tester tel quel exige > 227 Mio d'entrée
(interdit : aucune grosse allocation).
- (A, recommandée, avis Astra) Numériques : restructuration PRIVÉE (procédure de stockage interne sans résultat, Pre
  bornant texte et brut), 12 gardes supprimées, aucun changement d'API ni de comportement. Chemins simples, énumérations,
  booléens : refus conservé ; borne rendue injectable en privé (même principe que l'existant
  `Root_Command.Internal.Run_With_Limit`, root_command.ads:2210) pour tester la frontière avec quelques octets ;
  commentaire « no gap » corrigé. Coût : 2 lots codeur + revue, src change → preuve SANS cache au gate G r3 (~10 min
  tour). Réversible.
- (B) Resserrer la borne d'ingress (raw ≤ Natural'Last/9, donc texte ≤ Natural'Last/3 partout) : Pre prouvable,
  toutes les gardes simples supprimées. Changement de comportement : argv/env entre ≈ 238 Mo et ≈ 715 Mo refusés à
  l'ingress (hors limites réelles Linux, 128 Kio par argument). Les alias d'énumération/booléen exigent en plus une Pre
  de longueur à l'enregistrement de l'alias = API publique. Coût supérieur, preuve plus large.
- (C) Tout garder, lignes non couvertes acceptées : baseline de couverture relevée de ≈ 24 lignes sur 8 fichiers
  (diff exact fourni sur demande). Contredit la règle « pas de code défensif » pour les 12 gardes numériques.
Sans réponse : G1b/G2 continuent (tests) ; aucune modification de src ; gate G r3 bloqué.

**2. Baseline de couverture des rouges antérieurs à U3.** tools/coverage_baseline.json:48 : booleans.adb = 20 ;
boolean_forms.adb ABSENT (= 0 pour le ratchet, check_coverage.py:127). Dernier ratchet 6d2ea86b (2026-11-27) ;
boolean_forms.adb créé et booleans.adb modifié par 11899547 (2026-11-30, sur main) APRÈS ce ratchet. Preuve : les 22
violations « base » de booleans (21 lignes) et les 10 de boolean_forms sont, au texte près, identiques sur main 43c95630
(script de correspondance des lignes hors hunks U3). Mesure de main sur la tour impossible (pin anystring différent).
Diff proposé (appliqué à la main, PAS via coverage-baseline-update qui réécrirait d'autres champs et exige RESET=1) :
```diff
-    "aclida-cli-types-constrained-booleans.adb": 20,
+    "aclida-cli-types-constrained-booleans.adb": 22,
+    "aclida-cli-types-constrained-enumerations-boolean_forms.adb": 10,
     "aclida-cli-types-constrained-enumerations.adb": 98,
```
- (A, recommandée) Accepter ce diff (commit dédié à la clôture du lot). (B) Refuser : écrire les tests manquants des
  lignes héritées de main dans U3 (hors périmètre, + 1 lot). Sans réponse : check-coverage reste rouge.

**3. Pre-review MASKING.** La règle (tools/pre_review.sh:23-42) refuse toute ligne AJOUTÉE contenant
`SPARK_Mode => Off`. U3 en ajoute deux : libs/common/src/aclida-os_state.adb:13 (corps vide de l'état abstrait de la
façade OS, décision A16) et libs/common/src/posix/aclida-os_ingress.adb:30 (corps POSIX appelant Ada.Command_Line /
Ada.Environment_Variables, hors SPARK par nature). Aucun marqueur ni allowlist n'existe ; seul mécanisme :
`PRE_REVIEW_ALLOW="MASKING"` (pre_review.sh:55-56), qui liste les emplacements.
- (A, recommandée) Autoriser `PRE_REVIEW_ALLOW="MASKING"` pour ces deux emplacements, au gate G r3 et dans le rapport.
- (B) Tenter un corps SPARK On pour aclida-os_state.adb (Refined_State à ajouter, non vérifié), dérogation pour
  os_ingress seul. + 1 lot codeur + preuve.
Sans réponse : pre-review reste rouge, gate bloqué.

Info (décidé par l'orchestrateur, O-U3-22) : PAS d'exemption Xcov dans posix/aclida-os_ingress.adb. Ses 5 violations
(l.74-94) ne sont pas des échecs OS : le binaire de tests common tourne sans argument, donc les boucles
`1 .. Argument_Count` des tests (aclida-os_ingress_tests.adb:344-355, 419) ne s'exécutent pas ; corrigé côté tests (G2).
A20 — 2026-12-06 — humain (relayé par le parent 49ac91b2), Q-U3-A20 point 1 : **(A)**. Restructuration PRIVÉE des
types numériques (procédure de stockage interne avec Pre de longueur, suppression des 12 gardes Is_Ok inatteignables) ;
autres refus conservés et testés à la frontière par une borne injectée en privé (quelques octets, aucune grosse
allocation) ; commentaire « no gap » aclida-cli-ingress.ads:20-24 corrigé. Aucune API publique (écart → question).
Preuve à établir ; gate r3 avec preuve sans cache.
A21 — 2026-12-06 — humain (relayé par le parent), point 2 : **oui**. tools/coverage_baseline.json : booleans 20→22,
boolean_forms ajouté à 10, exactement ce diff, commit dédié citant A21. Rien d'autre dans la baseline.
A22 — 2026-12-06 — humain (relayé par le parent), point 3 : **oui**. PRE_REVIEW_ALLOW="MASKING" pour ce lot, limité aux
deux sites aclida-os_state.adb:13 et posix/aclida-os_ingress.adb:30 ; les lister dans docs/proof/boundaries.md avec
justification (A16, ADR-0045 §4.1). Tout autre site MASKING signalé → stop.
O-U3-22 (pas d'exemption Xcov os_ingress ; tests avec argv) : approuvé par l'humain. Ordre : G1b, A20 (codeur neuf après
G1b), G2, A21/A22, gate r3, ci-local-fast, rapport.
A23 — 2026-12-06 — humain (relayé par le parent 49ac91b2), défaut O-U3-25 (fixed_point/modular, variable
d'environnement autonome : Value_Count 0, Get_Value lève Constraint_Error ; préexistant sur main) : **corriger dans U3**.
Premier commit du lot A20 = branche environnement dans les lecteurs typés de fixed_point et modular (corps privés),
vérification floats/enumerations ; les deux assertions G1b restent comme tests de non-régression. Rapport final : « défaut
préexistant sur main corrigé dans U3 » + entrée CHANGELOG fix.

QUESTION: Q-U3-A24 — 2026-12-06 — orchestrateur U3 session 9 (pour l'humain, via le parent)
**Projet / lot.** Aclida, chantier « une seule représentation UTF-8 », lot U3 (branche feat/utf8-u3-ingress-raw) : chaque
valeur reçue (argv, variable d'environnement) est stockée deux fois, octets natifs reçus (« raw ») et texte UTF-8.

**Problème.** Votre décision A20 (A) demandait de supprimer, en PRIVÉ, 12 gardes `if not Is_Ok (Outcome)` dans les corps
des familles numériques (integers, floats, modular, fixed_point ; ex. aclida-cli-types-constrained-integers.adb:512, 526,
540, 560). Ces gardes testent le résultat du stockage parent (Add_Value_From_Ingress des types Argument et
Environment_Variable d'Aclida.CLI.Arguments), qui rejette un texte de plus de MAX_INPUT_LENGTH (Natural'Last/3) octets.
Jamais exécutées par les tests → 12 violations de couverture. Le codeur s'est arrêté : impossible sans toucher une API.
Revue aveugle Astra (problème posé sans options) : **divergence** avec l'hypothèse d'A20 :
1. l'inatteignabilité n'est PAS établie par contrat : la longueur UTF-8 du texte n'a pas de Post (aclida-cli-text_seam.ads:24, 80) ;
2. ces corps sont `SPARK_Mode => Off` : aucune preuve ne serait obtenue, seulement des contrats vérifiés à l'exécution ;
3. une solution entièrement privée est impossible : le stockage parent est dans la partie privée d'Arguments, que les
   familles (sous Aclida.CLI.Types) ne voient pas.

**Déjà décidé, non rouvert.** A20 pour le reste (borne injectée privée et tests de frontière, commentaire « no gap ») ;
A21, A22, A23.

**Options.**
- (A, recommandée par Astra) Post publique **spécifique** (pas 'Class) sur les deux Add_Value_From_Ingress concrets
  d'Argument et d'Environment_Variable, aujourd'hui déclarés en partie privée (aclida-cli-arguments.ads:1642, 1771) :
  `Post => (if To_UTF_8 (Value)'Length <= MAX_INPUT_LENGTH then Is_Ok (Outcome))`. Les gardes deviennent des appels sans
  test. Coût : API publique enrichie (contrat plus fort, compatible pour les appelants), ½ j codeur ; vérifié à
  l'exécution seulement (corps hors SPARK). Réversible.
- (B) Nouvelle opération publique dans Aclida.CLI.Arguments, stockage sans Outcome avec Pre de longueur, réservée aux
  familles typées. Coût : nouvelle API publique « interne » documentée, ~1 j. Réversible.
- (C) Garder les 12 gardes (vrais chemins d'erreur au sens d'Astra) : baseline de couverture relevée de 12 lignes sur
  4 fichiers (diff exact fourni au moment du commit). Aucun changement d'API ; contraire à l'esprit « pas de code défensif ».

**Sans réponse.** Le lot continue (Append_Ingress, Raws_Of, borne injectée, CHANGELOG) ; le gate de couverture reste
rouge sur ces 4 fichiers ; merge bloqué.

A24 — 2026-12-06 — humain (relayé par le parent) : **A**. Post publique spécifique (pas 'Class) sur les deux
Add_Value_From_Ingress concrets d'Argument et d'Environment_Variable, rendus visibles :
`Post => (if To_UTF_8 (Value)'Length <= MAX_INPUT_LENGTH then Is_Ok (Outcome))` ; les 12 gardes Is_Ok numériques →
appels sans test. Aucune autre déclaration publique (écart → question). Rapport final : diff exact du contrat public.
A25 — 2026-12-06 — humain : trash umwi/lib/gnatprove (fait) ; relance prove. Réapparu (source obj/release/gnatprove
15:18, en-tête GNAT Lib v15) → demande A25-bis au parent (trash obj/release/gnatprove).

QUESTION: Q-U3-A26 — 2026-12-06 — orchestrateur U3 session 9 (envoyée au parent, avec correction de l'option A)
boolean_forms : 4 gardes Is_Ok (l. 280, 303, 365, 385, SPARK Off) après Arguments.Add_Value_From_Ingress concret
d'Argument ; atteignables (Terra aveugle 550c72cc) par un alias booléen > Natural'Last/3 octets (Add_Alias_For,
enumerations.ads:850, n'exige qu'un alias non vide) ; la Post A24 ne couvre pas ce cas → couverture 14 au lieu de 10 (A21).
(A, recommandée) contrôle explicite de longueur dans le corps de boolean_forms avant l'appel (même refus), borne
injectable en partie privée de boolean_forms, tests de quelques octets ; les 4 gardes deviennent des appels (Post A24) ;
aucune API publique ; baseline A21 inchangée. (B) Pre publique de longueur sur Add_Alias_For. (C) baseline 14.
Sans réponse : (A).

A26 — 2026-12-06 — humain (relayé par le parent) : **A**. 4 gardes boolean_forms (l. 280, 303, 365, 385) couvertes par
une borne injectée privée, tests de quelques octets, aucune API publique, baseline A21 inchangée (boolean_forms = 10).
Note orchestrateur : le texte relayé cite la borne d9a4a44e (partie privée d'Aclida.CLI.Arguments, invisible depuis
boolean_forms) ; c'est l'option A CORRIGÉE qui est livrée (O-U3-28, a89e0564 : borne privée propre à Boolean_Forms,
Parse_And_Store) ; même effet, conforme à A26 (privé, quelques octets, boolean_forms mesuré 10). Revue A24 SHIPS.

A25-bis — 2026-12-07 — humain (relayé par le parent) : **oui**. Sous `flock /tmp/aclida-heavy.lock`, `trash`
/home/heziode/workspaces/umwi/obj/release/gnatprove (artefact ignoré par git, en-tête « GNAT Lib v15 », 2026-12-06 15:18 ;
aucune source umwi touchée ; config/umwi_config.* non touché). Puis runner neuf : prove + prove-diff des 7 crates ;
confirmer si les 6 NEW de style (aclida-os_ingress_decoding) disparaissent. Si « Corrupted ali » réapparaît : chercher
l'écrivain (ps, PATH, crontab, autres worktrees/agents) et rapporter.

## Q-U3-A27 (2026-12-07, session 11) — appel de stockage des variables d'environnement typées illégal pour GNATprove
QUESTION: depuis A24 (42b26b53, overrides concrets `Add_Value_From_Ingress` publics avec Post), GNATprove rejette 6 appels
statiques `Arguments.Add_Value_From_Ingress (Environment_Variable (Arg), …)` dans les corps des 6 familles contraintes
(RM 6.1.1(18.2/5) : appel non dispatchant d'une primitive d'un type abstrait avec Pre'Class non statique, borne A5).
Appel dispatchant exclu (récursion : les familles redéfinissent la primitive). Options : A procédure publique non
primitive sur `Environment_Variable'Class` (Pre = borne A5, Post = Post A24), appelée par l'override et les 6 familles ;
B reprivatiser les overrides + gardes Is_Ok (divergence Terra/Astra sur sa légalité) ; C paquet enfant public ; D rendre
Environment_Variable concret. Avis aveugles : Terra 1dd9cef6 (diagnostic, liste sans recommandation), Astra 5cbbc92a
(recommande A) — consensus sur la cause, divergence sur B.
A27 (humain, 2026-12-07) : **A**. Une seule procédure publique NON primitive (ex. `Store_Environment_Ingress (Arg : in out
Environment_Variable'Class; …)`), Pre spécifique = borne A5, Post spécifique = Post A24 ; l'override public et les 6 familles
l'appellent ; comportement inchangé ; gardes toujours retirées. Aucune autre déclaration publique (écart → question). Nom et
signature exacts choisis avec le codeur, listés au rapport final (diff exact). Codeur neuf après G2-bis ; prove-unit des 6
familles + cli/docgen doivent analyser ; revue Terra aveugle.

## Q-U3-A28 (2026-12-07, session 11) — flag nié lu « true » dans le contexte d'exécution
QUESTION: `--no-color` (flag New_Flag) : Args.Get_Flag = False (correct) mais Context.Get_Local_Option = texte « true »
(et brut « true » depuis U3). Cause préexistante (4f6f6f2c, blame sur 43c95630) : Make_Occurrence
(command-options.adb:435) construit tout flag « présent, non nié » ; context.adb:109/116 en déduit « true » ;
llr_8_parse.66 prescrit littéralement « true ». Branche « faux » de context inatteignable → couverture context 16/15.
Options : A corriger dans U3 (Is_Negated de Bind_Flag → Mirror → Record_Occurrence → Make_Occurrence, Flag_Negatable ;
2 déclarations publiques changent ; llr_8_parse.66 alignée ; test Root.Run 2 polarités) ; B lot séparé, baseline context
15→16 acceptée ; C polarité déduite de Raw (aucune déclaration publique, contrat « Raw ignored for a flag » changé en
silence). Avis aveugle Astra 850f593d : recommande A ; préexistence confirmée par blame. Codeur Sonnet eec7a8c3 : test
rouge d4b84ee6 (reproduction).
A28 (humain, 2026-12-07) : **A**. Paramètre `Is_Negated : Boolean` de Bind_Flag → Mirror → Record_Occurrence →
Make_Occurrence (occurrence niée en Flag_Negatable existant) ; les 2 déclarations publiques gagnent ce seul paramètre (aucune
autre) ; texte et brut « false » pour `--no-x` ; llr_8_parse.66 réécrite (« la valeur booléenne de cette occurrence »,
meta.decision A28) ; test Root.Run dans les deux polarités ; CHANGELOG « fix » (défaut préexistant 4f6f6f2c) ; diff exact au
rapport final. O-U3-31 (Raws_Of) approuvé par l'humain. Sonnet neuf puis revue Terra aveugle.

## Q-U3-A29/A30/A31 (2026-12-08, rapport « prêt à merger ») — points de validation humaine
A29 (humain, 2026-12-08) : **valider tels quels** la Pre de longueur env (Derive_Env_Name, Resolve_Effective_Name,
Decode_Multi_Value) et `Read` volatile (issus d'O-U3-2 ; ready-to-merge.md §1.1, §1.2).
A30 (humain, 2026-12-08) : **accepter** la suppression complète de waiver:3.5 (8d5e0b5f) et retirer l'entrée
orpheline requirements/signoffs.yaml:17-19 dans un commit dédié `docs(reqs): drop the orphan waiver 3.5 signoff`
(rien d'autre dans signoffs.yaml).
A31 (humain, 2026-12-08) : **merger + pousser** ; HLR/LLR de ready-to-merge.md §4 validées telles quelles. Merge
fast-forward et push faits par le parent, pas par l'orchestrateur du lot.
