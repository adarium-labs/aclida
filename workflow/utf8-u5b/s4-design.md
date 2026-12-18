# utf8-u5b — S4 : forme de la migration de Context et Prerequisites.Predicates

Source : avis aveugle Astra `70af048e` (2026-12-18), adopté par consensus orchestrateur → O-U5b-20 (report.md § c).
Base de lecture : HEAD de code 346805fa. Les numéros de ligne sont indicatifs (revérifier avec Serena).

## Surface publique

| Élément | Migration et provenance |
|---|---|
| `Metadata_Entry` | Paire privée : constructeur, lecteurs clé/valeur UTF-8, égalité par contenu ; paquet imbriqué pour garder l'instance de vecteur. `Set_Metadata`, `Get_Metadata`, `Has_Metadata` en UTF-8 ; comparaison actuelle par minuscules simples préservée. Clés des prérequis déjà typées. La valeur interne `argument-vector` assemble plusieurs arguments : une borne par argument ne borne pas la somme → la construire depuis le texte typé, sans nouvelle borne ni rejet ni substitution observable. (`aclida-cli-context.ads:141`, `aclida-cli-context.adb:26`, `:399`, `aclida-cli-prerequisites-predicates.adb:244`, `aclida-cli-commands-root_command.adb:958`, `:7625`) |
| `Execution_Context`, `Execution_State` | Restent des records publics. Nom et textes d'erreur dans des composants de types privés contenant des `Stored_String`. Identifiants, chemin, définition, vecteurs, phase, compteurs, booléens et stratégie restent accessibles. Lecteurs et mutateurs textuels migrés (y compris `Report_Error`) ; la capacité d'écriture des anciens champs textuels est préservée par accesseurs. Le registre fournit déjà le nom UTF-8. `Observation` projette des faits sans texte. (`aclida-cli-context.ads:227`, `:287`, `:349`, `:681`, `aclida-cli-commands-root_command.adb:7845`, `aclida-cli-context-observation.ads:68`) |
| `Prerequisite_State` | `Mode`, `Last_Index`, `Failed` gardés. `Failure_Message` masqué derrière lecture/écriture UTF-8. Écritures externes : remise à vide et copie de `Error_Message_Of` (déjà UTF-8), stockée directement SANS la borne de `Failure_Text` (seul l'enregistrement de l'erreur d'exécution tronque). (`aclida-cli-context.ads:263`, `aclida-cli-prerequisites.ads:154`, `aclida-cli-execution.adb:489`, `:516`, `:533`) |
| `Prerequisites.Predicates` | Profils publics déjà migrés. Textes déclarés transmis directement aux comparaisons de métadonnées et d'environnement. Conversion sortante gardée aux interfaces répertoire/i18n. Diagnostic traduit, nom et message d'exception : chemin total `Text_Seam.Message_Text` (A-U5b-23) au point de production. (`aclida-cli-prerequisites-predicates.ads:41`, `:59`, `.adb:79`, `:211`, `:293`, `:342`, `aclida-cli-text_seam.ads:95`) |

## Troncature et preuve (A-U5b-2)

`Failure_Text` et `Reported_Key` rebasés sur `UTF_8_String`, maxima 65 536 et 262 144 octets, portés dans les contrats
du stockage privé et de ses lecteurs. Entrée qui tient : identité garantie par la Post. Sinon, avec
`B = MAX − longueur (marqueur)`, plus grand `p ≤ B` terminant un préfixe UTF-8 complet ; Post : résultat = ce préfixe
& marqueur, et aucune frontière dans `p+1 .. B`. Même règle pour la seconde découpe d'`Append_Failure_Text`, en
conservant `Later_Truncated`, la priorité au premier échec et la déduplication encadrée de NUL.
(`aclida-cli-context.ads:199`, `:210`, `aclida-cli-context.adb:442`, `:469`, `:485`)

Blocage concret : `Value_Slices.Cut` exige `S'First = 1` et une longueur maximale que le profil public ne garantit
pas. Prouver la découpe sur un préfixe borné avec déplacements relatifs, sans copier ni concaténer toute l'entrée.
Messages de `Diagnostics` et des hooks : conversion totale avant troncature. A-U5b-22 ne couvre QUE le déplacement
`Command_Lookup` (aucune autre ligne de baseline). (`aclida-cli-value_slices.ads:76`, `aclida-cli-context.adb:596`,
`aclida-cli-execution.adb:303`)

## Champs 2 et suivants de `Get_Option_Chain`

Chaque champ délimité a son `Field_Origin`, son texte réparé `Lexed_Text` et ses octets `Native_Value` ; valeurs
implicites depuis leur déclaration UTF-8 ; `Mirror` transmet chaque paire. Le deuxième champ peut contenir des octets
incomplets (`E2 82`). `Max_Stored_Values` borne le NOMBRE de résultats. Garder `Opt.Value_Vector` et ses accès
`Text`/`Raw`. Pour `Option_Result`, migrer seulement `Value_Text` et `Get_Value`, en conservant l'invariant et
`Get_Raw_Value`. (`aclida-cli-commands-root_command.adb:5723`, `:5804`, `:5847`, `:5869`,
`aclida_argv_ingress_tests.adb:508`, `aclida-cli-context.adb:291`, `aclida-cli-command-options.ads:145`,
`aclida-cli-context.ads:699`)

## Découpage (un écrivain à la fois, dans l'ordre)

| Sous-lot | Contenu | Consommateurs (comptage statique) |
|---|---|---|
| S4a | Nom de commande du contexte + `Option_Result` (`Value_Text`, `Get_Value`) | 9 consommateurs du nom, 3 tests |
| S4b | Métadonnées (`Metadata_Entry`, `Set/Get/Has_Metadata`, `argument-vector`) | 9 (dont `Root_Command`, `Predicates`) |
| S4c | `Prerequisite_State.Failure_Message` + `Prerequisites.Predicates` | 1 externe (`Execution`) |
| S4d | `Failure_Text`/`Reported_Key`, `Bounded_Failure_Text` (A-U5b-2), diagnostics, hooks, `Report_Error` | 15 ; primitive de troncature d'abord, propagation ensuite |

## Points qui deviendraient une question humaine (ne pas trancher seul)
- Supprimer la capacité publique d'écrire individuellement un ancien champ textuel.
- Imposer une nouvelle borne, un rejet ou une substitution observable aux métadonnées applicatives.
- Toute ligne de baseline de preuve autre que A-U5b-22.
