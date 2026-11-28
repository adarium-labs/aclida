# KI-049 du brief — durée de vie d'une racine

Étude indépendante sur la base 01032d41. Dans le registre du dépôt, KI-049 désigne déjà la collision de
`shortcut add` (`docs/known-issues.md:25`). Employer le slug `root-ownership` en attendant un identifiant libre.
Les chemins Ada abrégés ci-dessous sont relatifs à `libs/cli/src/`, les chemins de frameworks à
`/home/heziode/workspaces/aclida-next/existing/frameworks/`.

## 1. Contrat de construction et d'exécution

Le problème commence avant la destruction. Aujourd'hui on crée un flag sur le tas, on en garde l'accès, puis on
l'enregistre sur une racine qui a elle-même été allouée par une fabrique. Rien dans les types ne distingue deux
enregistrements du même objet. Voir `aclida-cli-arguments.adb:614`, `aclida-cli-arguments.ads:154`,
`aclida-cli-commands-root_command.ads:127` et `aclida-cli-commands-root_command.adb:1479`.
Faire de l'enregistrement le point de création de l'entité mutable. Un descriptif est une valeur réutilisable.
Deux ajouts du même descriptif créent deux cellules indépendantes, même sur deux racines différentes.

Esquisse de spécification, avec les prédicats d'observation et les types métier
abrégés. La vue privée de la racine
est un petit record limité initialement vide. Aucun discriminant de capacité public. Les observations des contrats
lisent des scalaires ou des modèles abstraits, sans copier la racine avec `'Old`.

```ada
type Root_Command is limited private;
type Command_Handle is private;
type Flag_Handle is private;
type Execution_Context is limited private;

procedure Initialize (Root : in out Root_Command; Name : String_Type)
with Pre  => Is_Empty (Root) and then Identity_Available,
     Post => Is_Ready (Root) and then Contains (Root, Root_Node (Root));

procedure Add_Command
  (Root : in out Root_Command; Parent : Command_Handle; Name : String_Type; Child : out Command_Handle)
with Pre  => Is_Ready (Root) and then Contains (Root, Parent) and then Can_Add_Command (Root, Parent),
     Post => Contains (Root, Child) and then Parent_Of (Root, Child) = Parent;

procedure Add_Flag
  (Root : in out Root_Command; Parent : Command_Handle; Spec : Flag_Description; Flag : out Flag_Handle)
with Pre  => Is_Ready (Root) and then Contains (Root, Parent) and then Can_Add_Flag (Root, Parent),
     Post => Contains (Root, Flag) and then Declared_On (Root, Flag) = Parent;

function Is_Set (Context : Execution_Context; Flag : Flag_Handle) return Boolean
with Pre => Contains (Context, Flag);

procedure Run (Root : in out Root_Command; Argv : Argument_Vector; Code : out Exit_Code)
with Pre => Is_Live (Root), Post => Is_Live (Root);

procedure Destroy (Root : in out Root_Command)
with Pre => Is_Ready (Root), Post => Is_Empty (Root) and then Owned_Count (Root) = 0;
```

`in out` à l'initialisation rend observable l'obligation de partir d'un objet vide. Le second `Destroy` ne satisfait
pas son contrat. Le propriétaire appelle `Destroy` sur chaque sortie après initialisation, y compris les retours
d'erreur. Le client SPARK doit aussi passer le contrôle de fuite en sortie de portée.
Vérifier ce diagnostic à travers
la vue privée dans le spike. Côté Ada, prévoir un bloc d'exécution qui converge sur le nettoyage et, pour les
exceptions propagées par du code étranger, un gestionnaire qui nettoie puis relance. Initialiser les flags intégrés
par le même chemin que les flags utilisateur et publier la racine prête à la fin seulement.

Même schéma pour `Add_Argument` et `Add_Option` dans les génériques typés. Construire sur place le payload du type
concret. Le générique retourne sa propre capacité et expose `Has_Value (Context, Key)` puis
`Get_Value (Context, Key)` sous précondition de présence. Conserver provenance et occurrences pour le dernier run
selon ADR-0043, y compris via des observateurs de la racine après exécution. Le
prochain run réinitialise les valeurs.
Un handler reçoit le contexte limité de l'invocation et son environnement enregistré, par exemple une valeur privée
contenant `Verbose : Flag_Handle`. Son code appelle `Is_Set (Context, Verbose)`. Garder les entrées argv explicite,
argv processus et sinks explicites (`aclida-cli-commands-root_command.ads:1845,1862,1884`).

La racine possède les inscriptions de handlers, hooks ordonnés par priorité et portée, middleware, règles et
traducteur. Un callback de code de durée bibliothèque est copiable. Son environnement de données est construit dans
la racine par une fabrique typée, avec des captures par valeur. Pour les validateurs, stocker règle et paramètres
par valeur, les opérandes étant des capacités de la même racine. Pour les providers à
état et backends d'extension,
construire une instance privée depuis la configuration, ou transférer un propriétaire exclusif en le vidant.
Le montage inclut le provider d'écriture des raccourcis, qui peut désigner une inscription par capacité interne.
Remplacer un traducteur libère son ancien environnement. Le code d'une extension, les fichiers et les sinks fournis à
`Run` ont leur durée propre. Inventorier les accès transitifs (p. ex. `Category_Access`) avant de déclarer un
descriptif copiable. Voir `aclida-cli-commands-root_command.ads:321,378,422,532,1469,2195,2541` et
`aclida-cli-arguments.ads:193`.

## 2. Identité et modèle des handles

Capacité privée ordinaire = (identité d'incarnation, numéro d'inscription). Types distincts pour commande, option
typée et flag. Valeur par défaut invalide. Un seul espace de numéros par famille et par incarnation. Numéros
append-only, sans réemploi entre deux mutations du même arbre. La clé reste stable quand le stockage grandit.
`Contains` signifie racine vivante, même incarnation, numéro dans le préfixe effectivement construit de sa famille,
et type de cellule compatible. Le contexte de lecture porte l'incarnation et la vue de ces mêmes cellules.
La visibilité dans la commande active et la présence d'une valeur sont des prédicats distincts de l'appartenance.
L'enregistrement du handler valide l'appartenance de ses captures déclarées. Sa convention d'appel doit transmettre
cette garantie au corps (paramètre d'environnement typé et précondition de dispatch) pour prouver la lecture.

Un émetteur privé unique au niveau bibliothèque remet un entier strictement croissant à chaque initialisation.
Spécifier son état abstrait, la progression et l'absence de remise à zéro. L'ancienne racine peut être au même
endroit, avoir le même nom et le même premier numéro. Une incarnation fraîche suffit à exclure ce cas et celui de
deux racines vivantes. Comparer les identités avant de consulter une cellule. Les copies de clés peuvent survivre
à `Destroy` sans contenir d'adresse à déréférencer. Formaliser la fraîcheur au moyen de l'ancien compteur maximal,
avec une loi de conservation de l'identité de chaque racine vivante. Un compteur modulaire, l'adresse de la racine
ou un compteur local remis à zéro à chaque construction ne satisfont pas cette loi.

Modèle minimal séquentiel avec plage finie et précondition d'incrément. Pour des créations concurrentes, regrouper
test et émission dans une seule opération sérialisée retournant un résultat « épuisé
». Une observation publique
`Identity_Available` séparée ne suffit alors plus. Même traitement si un hôte sans borne de créations doit pouvoir
réagir à l'épuisement. Un indice seul conviendrait à une instance générique Ada par arbre à vie unique, mais rend
difficile le stockage de racines homogènes dans un hôte. Aucune clé numérique ni constructeur de clé dans l'API.
L'indexation privée implémente la lecture directe. ADR-0015:43 conserve séparément les requêtes historiques de
niveau par nom jusqu'à la fonctionnalité déjà prévue.

## 3. Arbre logique et propriété physique en SPARK

Conserver la topologie du registre. Son invariant fait déjà précéder le fils par son parent
(`aclida-cli-command.ads:848`). Le parent, les relations de validation, le dispatch et les hooks portent des IDs.
Une seule structure physique possède chaque cellule. L'arbre des propriétaires peut avoir une profondeur bien
moindre que l'arbre des commandes. Un pointeur propriétaire par arête physique, privé, de type nommé
`access Node` spécifique au pool. Déplacement vers un emplacement vide, puis remise à null de la source si elle
reste visible. Le contrôle d'ownership de GNATprove doit interdire la lecture de la source déplacée. Interdire
l'écrasement d'un propriétaire vivant. Pour muter une cellule, emprunt local exclusif pendant l'opération.
Pour lire, observation constante limitée à l'appel. Aucun parent pointeur, cache d'adresses, retour d'emprunt dans
une clé ou conversion par `System.Address`. La mise à jour d'une valeur de parsing finit avant le prêt au handler.

Réalisation candidate concrète pour stockage creux et accès direct par clé privée : pages de branchement fixe
(par exemple 16) indexées par les chiffres du numéro moins un. Feuilles distinctes ne contenant que les cellules
occupées, via des liens propriétaires optionnels. Profondeur fonction de la plage d'ID de la famille. Une petite
racine vide ne réserve aucune page de descendants. Ajouter crée les seuls préfixes manquants. Invariants :
chemin unique pour tout ID du préfixe publié, niveau strictement décroissant, feuilles seulement au niveau zéro,
compteur égal au nombre de cellules publiées. Garder le répertoire à pages comme option de repli si un vecteur
formel d'éléments *peu profonds* et son stockage privé satisfont les mêmes oracles avec moins de code. Ne jamais
instancier un vecteur qui copie un élément propriétaire lors d'un agrandissement sans démontrer le transfert.

Pour `Clear (Link : in out Node_Ptr; Level : Natural)`, contrat de forme à l'entrée et `Link = null` en sortie.
Si le lien est présent, libérer d'abord chaque composant propriétaire de sa feuille ou appeler `Clear` sur chacun
des liens fils au niveau précédent. Invariant de boucle : tous les fils déjà visités sont nuls, les suivants
satisfont encore le contrat de forme. Variante de sous-programme décroissante sur le niveau (le variant structurel
sur le chemin est une alternative à essayer). À la fin seulement, instance privée typée de
`Ada.Unchecked_Deallocation` sur le lien lui-même. Au sommet, même opération pour chaque famille, y compris les
built-ins et environnements, puis invalidation de l'incarnation. La déallocation Ada d'un record n'appelle pas
automatiquement cette opération sur ses champs de type accès. Prouver la consommation de chaque propriétaire,
la terminaison et l'absence de fuite sur tous les chemins, en plus du simple postulat de sortie « lien nul ».

Viser `SPARK_Mode => On` pour émission séquentielle, contrat et représentation des clés, registre et ses pages,
ajout et destruction, projections typées, contexte de lecture, règles et préparation du dispatch. Séparer appel
effectif du callback et I/O dans les adaptateurs documentés. Un environnement d'extension à destruction arbitraire
exige une politique explicite : déplacer vers des données possédées de type connu et un callback bibliothèque,
ou isoler le destructeur étranger et justifier son contrat. Ne pas déclarer la destruction de tout l'arbre prouvée
si ce dernier cas subsiste. Les chaînes restent des `String_Type` obtenues par l'API anystrings. Laisser la
finalisation normale du champ au backend, utiliser `Null_String_Value` pour les faits de longueur, éviter toute
conversion de représentation (`CLAUDE.md`, section « Sibling checkouts »). La preuve du propriétaire est relative
aux contrats des dépendances. Vérifier séparément la récupération effective de leur
stockage sur les cinq backends.

## 4. Empreinte et pile

Le brief mesure 2,7 Mio par racine standard et 8,8 Mio sous vss ; libérer après chaque test borne le cumul mais
laisse ce coût à chaque construction. Le produit des capacités commande × options explique pourquoi les modifier
séparément donne un mauvais indicateur. Voir `aclida-cli-command.ads:699,822` et
`aclida-cli-commands-root_command.ads:2276,2413`. Sortir successivement du record le tableau de commandes,
les options par commande puis les arguments et indicateurs parallèles. Conserver les bornes métier publiées comme
préconditions d'enregistrement de la déclaration. La longueur d'un argv externe ne peut pas constituer une telle
précondition de dimensionnement interne (KI-045). Aucun changement de défaut nécessaire pour réaliser le gain.

Mesurer séparément une racine vide prête, des arbres creux puis pleins, et 500 cycles init/destroy en processus
unique (mêmes profils et backends que le brief). Relever octets et blocs vivants après chaque cycle et pic RSS.
L'allocateur peut conserver des pages déjà libres : le RSS seul ne prouve aucune fuite. Critère : retour des
allocations possédées au niveau initial, pic stabilisé après échauffement, coût vide indépendant de
`Max_Commands * Max_Options`, suite vss complète sous 6 Gio. Rejouer aide, dump IR, complétions et e2e sur pile
de 8 Mio. Remplacer la copie de registre par une visite en lecture seule, y compris la couture privée
(`aclida-cli-commands-root_command-internal.adb:10`). KI-037 est corrigé ; surveiller les temporaires de fonction,
les frames récursives et les holders résiduels (`docs/known-issues.md:335`).

## 5. Lots de migration proposés

Tailles en jours développeur, estimations par tranche. Chaque ligne récurrente correspond à plusieurs petites
livraisons. Maintenir la nouvelle représentation dans des unités internes compilables avant la bascule publique.
Une fixture de test temporaire peut adapter les appels durant la migration, avec un nettoyage sur chaque sortie.

| Lot | Dépend de | Périmètre par tranche | Gate de sortie | Taille |
|---|---|---|---|---|
| A | accord | ID libre, ADR de propriété, renvois ADR-0015/0043, exigences | revue humaine, validate-reqs | 1 |
| B | A | émetteur, clés, modèle de cycle de vie, spike minimal | oracles § 7 | 1–2 |
| C | B | stockage privé, insertion puis destruction | preuves unitaires, contrôle de fuite | 1 par étape |
| D | C | parenté, flags, arguments/options | arbre, occurrences, tests typés | 1 par famille |
| E | D | règles puis callbacks et captures, providers | remplacement, ordre et portée | 1 par famille |
| F | D,E | contexte, lecture et Run, puis sinks et chemins d'erreur | tests captures et A15 | 1–2 par tranche |
| G | F | New_App, teardown, 3–5 fichiers | suites affectées, test standard | 0,5–1 par groupe |
| H | F | 3–5 exemples, clients docgen, aide/IR, scénarios et scripts e2e | examples + e2e, goldens | 1 par groupe |
| I | G,H | retirer anciennes entrées et copies, guide, CHANGELOG | trace, audit accès, cinq backends | 1–2 |
| J | I | mesures heap/pile et preuve intégrée, boundaries, rapport | § 4, prove-diff, couverture, revue | 1–2 |

Pour A : tracer jusqu'à la feuille CONOPS existante si elle couvre le cycle d'une application embarquée. Si elle
manque, proposer son texte au propriétaire avant de dériver les HLR. Exemples d'EARS : « When the owner destroys a
ready root, the framework shall release every registration owned by that root. » « While a root is ready, the
framework shall preserve the identity of each registration across subsequent additions. » Décomposer en LLR de
création, appartenance, libération, provenance et réutilisation. Renseigner parent, verification, implemented_by et
`meta.decision` datée pour les énoncés révisés ou retirés (`requirements/README.md:68,104`). Actualiser les tags
CODE/TEST/PROOF et exécuter les gates trace correspondants. Signoffs réservés à l'humain.

Pour G : inventorier les quelque 750 appels directs et via aides du brief, les allocations hors fabrique, variables
globales et usages après run. Les tranches G/H peuvent être préparées sur une branche d'intégration. Basculer
atomiquement les clients restants avec la suppression finale de l'ancien accès. Tester deux clés de même rang,
deux racines simultanées, destruction puis réinitialisation au même emplacement, erreur de parsing, remplacement
d'une extension et échec d'un handler. Le test `libs/cli/tests/src/aclida_captured_run_tests.adb:3376` utilise
`Nested_App` global. Employer une seconde racine limitée de fixture pour le chemin public any-root, et exercer le
refus même-racine à la frontière d'appel Ada avec une racine bibliothèque de test. Garder le contrôle global
avant la consultation de Root ou des sinks : code Exit_Internal, ligne fixe sur stderr externe, aucune mutation
de l'exécution en cours (`requirements/llr/llr_1_cmd.yaml:418`). Le prêt SPARK du contexte ne doit pas transmettre
un accès mutable à la racine pour fabriquer ce test.

## 6. Ordonnancement 1.0.0

Lancer B expérimental dès l'étude si autorisé. Placer le changement du contrat des validateurs T3-13 avant E,
et intégrer la bascule de Run après la stabilisation des types de présentation du lot 2b. Le split déplace le
writer et les types publics de CLI ; il n'est pas propriétaire des handles CLI
(`workflow/lib-split-study/SYNTHESIS.md:24`).
Je placerais la livraison de root-ownership juste après 2b et avant KI-045 et les preuves parser/lexer.
Les parties purement internes B–D sont indépendantes du writer. La correction du cumul permet de rétablir le signal
des suites vss. Conserver le lot 3b des raccourcis distinct. KI-045 traite les capacités dérivées d'argv, T3-6a2
et T3-1 prouvent ensuite les représentations stabilisées. T3-4 ferme le périmètre de preuve avant tag
(`docs/plans/2026-11-22-road-to-1.0.0.md:9,39`). Le classement après 2b est une proposition de planification.

## 7. Expérience GNATprove à exiger

Protocole proposé à l'auteur du spike, depuis sa crate Alire (nom de projet proposé `ownership.gpr`) :

```sh
alr exec -- gnatprove -P ownership.gpr --mode=flow --report=all --checks-as-errors=on
alr exec -- gnatprove -P ownership.gpr --mode=prove --level=2 --report=all --checks-as-errors=on
```

Preuves positives : initialiser deux propriétaires, construire au moins deux niveaux et deux frères dont une
feuille à chaîne, capturer avant extension, lire après extension, détruire entièrement dans les deux ordres.
Prouver `not Contains` sur autre racine, après destruction et après réinitialisation, et sur clé par défaut.
Prouver le client typé qui sait que sa capture appartient au contexte sans tester le prédicat à chaque lecture.
Tester un émetteur miniature jusqu'à sa dernière identité. Demander terminaison, AoRTE, zéro avertissement
ownership/flow, zéro fuite, et examiner les unités effectivement analysées (aucune
hypothèse ajoutée ni suppression).
Instancier d'abord avec un scalaire, puis avec les véritables wrappers anystrings sur uxstring et wide_wide_string.
Une preuve avec un entier ne couvre ni la finalisation d'une chaîne ni les captures des extensions.

Témoins négatifs dans des unités isolées : omettre la libération d'un fils, réutiliser
un propriétaire déplacé,
omettre Destroy en sortie d'un client et appeler le getter avec une clé de l'autre propriétaire. Attendre
respectivement fuite, violation d'ownership, fuite en sortie et précondition non prouvée. Retirer chaque mutation
avant le run positif. Archiver commande exacte, projet, versions, backend, code de sortie, résumé et emplacement
des diagnostics. Résultat de cette étude documentaire : aucune exécution. Ces commandes sont un protocole,
pas un compte rendu de preuve. La faisabilité du payload profond, du dispatch typé et de la récursion reste ouverte.

## 8. Risques et arbitrages

Le risque le plus coûteux est de prouver un arbre jouet puis de découvrir qu'un provider, une règle polymorphe
ou une closure possède encore un accès prêté par l'appelant. Exiger un véritable adaptateur avec état et un
remplacement avant la bascule des 750 sites. Deuxième risque : coût constant élevé des pages sur les petites CLI.
Comparer le prototype au registre courant à cardinalité identique. Troisième risque : confondre AoRTE et
disponibilité illimitée du tas. Publier le compteur d'allocations sous charge et traiter séparément la politique
d'erreur des ressources système. La preuve de destruction porte sur les arbres dont la construction a abouti ;
pour une fabrique pouvant échouer à mi-chemin, construire sous propriétaire temporaire et annuler avant publication.

Deux choix de produit subsistent pour la revue humaine :

1. Un hôte doit-il pouvoir créer des racines depuis plusieurs tâches en 1.0.0 ? Options : émission séquentielle
   sous contrat d'exclusion, ou émetteur sérialisé avec résultat d'épuisement. Je recommande la première pour
   la cible actuelle. Le refus des runs imbriqués est déjà global ; il ne constitue pas une protection de création.
   Les références créent des commandes indépendantes sans émetteur commun : clap possède un `Vec<Command>`
   (`clap/clap_builder/src/builder/command.rs:101,527`), Click inscrit un objet dans un dictionnaire
   (`click/src/click/core.py:1622,1630`). Elles n'imposent donc pas de choix de synchronisation au modèle SPARK.
2. Une même extension mutable doit-elle pouvoir partager son état entre plusieurs racines ? Options : instance
   distincte par racine, ou ressource externe partagée explicitement derrière un adaptateur bibliothèque, chaque
   racine possédant seulement son inscription. Je recommande l'instance distincte par défaut et l'adaptateur
   uniquement pour les ressources externes effectivement requises. Click conserve la référence et Cobra reçoit des
   pointeurs (`cobra/command.go:1342`) ; clap reçoit la sous-commande par valeur. L'avis Terra du brief motive
   l'identité privée, celui d'Astra identifie les alias globaux à migrer (`BRIEF.md:32`). Aucun des deux ne
   démontre la sûreté d'une extension mutable partagée.
