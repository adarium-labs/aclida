# Relecture indépendante du dump JSON à `54ca6635`

**VERDICT — DO NOT SHIP.** Trois P1 concernent le parent des rôles intégrés (.25), la description du domaine de `Make_Dump_Input` (.31) et la garantie de sérialisation sans condition de représentabilité (.43). Les bornes décidées sont respectées.

Relecture statique des 20 clés. Le diff indenté de `1ef665c7` introduit 30 à 35. Celui de `2cf64f89` réécrit ces clauses et introduit 36 à 48. Les références ci-dessous désignent les fichiers de l’objet Git, avec leur numéro de ligne. Les cinq parents examinés sont des HLR synthétisées rattachées au CONOPS, sans `derived: true`.

- **L** — `requirements/llr/llr_21_command_ir_json_dump.yaml`
- **H** — `requirements/hlr/hlr_8_cli_ir_dump.yaml`
- **S** — `libs/cli/src/aclida-cli-command-serialization.ads`
- **SB** — `libs/cli/src/aclida-cli-command-serialization.adb`
- **R** — `libs/cli/src/aclida-cli-commands-root_command.ads`
- **B** — `libs/cli/src/aclida-cli-commands-root_command.adb`
- **C** — `libs/cli/tests/src/aclida_dump_capacity_tests.adb`
- **T** — `libs/cli/tests/src/aclida_root_command_tests.adb`
- **D** — `libs/cli/tests/src/aclida_command_serialization_aclida2_tests.adb`
- **I** — `libs/cli/tests/src/aclida_command_serialization_tests.adb`

| Clause YAML et implemented_by (noms locaux) | Vraie ? | Parent adapté ? | Une obligation ? | Tests OK ? |
|---|---|---|---|---|
| **25** (L:1144)<br>`Serialization`, `Add_Doc_Fact` | Oui pour les faits documentaires et les rôles. S:702, SB:2128,2167,2228–2232 et B:10568–10580. | H.10 (H:139). Partiel. H:141 traite des faits déclarés par l’application. Les rôles générés relèvent de H:127. | Non. Forme, ordre, omission de plusieurs objets et rôles sont dissociables. | Partiel. C:628–663 asserte bien le dernier alinéa et le marqueur de .23. D:1639–1647,1673–1683 et I:545 vérifient d’autres alinéas. |
| **30** (L:1310)<br>`Add_Dump_Example`, `Add_Dump_Metadata`, `Add_Dump_Value_Provider`, `Add_Dump_Shortcut_Provider`, `Add_Dump_Constraint`, `Add_Doc_Fact`, `Add_Environment_Entity`, `Add_Dump_Arg`, `Add_Dump_Hook` | Oui. S:605,615,622,645,653,661,674,704,766. À égalité, chaque comparaison stricte est fausse. Status est non contraint pour les deux appels concernés. | H.13 (H:180). Oui | Oui, même refus pour neuf points d’entrée. | Oui. C:293,301–406 remplit chaque flux, présente un argument valide puis vérifie le refus et le compteur. |
| **31** (L:1339)<br>`Make_Dump_Input`, `Max_Dump_Hooks` | Refus vrai mais description des autres Pre inexacte. S:497–504,533–541 accepte aussi No_Command. | H.13 (H:180). Oui | Oui, refus du constructeur. | Non pour le scénario littéral. C:441,446,449–453 fournit exclusivement le propriétaire global 0. |
| **32** (L:1358)<br>`Add_Builtin_Command`, `Builtin_Command_Count`, `Builtin_Role_Count` | Oui. S:689–693. Le premier terme faux suffit pour tout Role. No_Role isole la borne des commandes. | H.9 (H:125). Oui | Oui, refus. | Oui. C:601–615, appel sans rôle à 69 et vérification des deux comptes. |
| **33** (L:1376)<br>`Add_Builtin_Dump_Subcommand`, `Add_Dump_Metadata`, `Add_Dump_Example`, `Add_Dump_Value_Provider`, `Add_Dump_Shortcut_Provider`, `Add_Dump_Constraint`, `Add_Environment_Entity`, `Set_Authors` | Oui pour le transfert. R:3059 est l’installateur. B:10100 branche le handler. B:10542,10591–10660 parcourt les collections et transmet les auteurs en bloc. R:426,558,977,1186,1760,1789 et S:209 alignent les maxima. | H.3 (H:46). Oui | Oui, acheminer les entrées dans le respect des Pre. | Partiel. C:483–490,532–563 observe le dernier élément de six flux, tous les éléments du seul flux de contraintes. C:501,510 ne remplit les exemples que d’une commande. |
| **34** (L:1402)<br>`Add_Author`, `Author_Count` | Oui. R:1774–1777. Avec Root non nul, la comparaison stricte est fausse à 64. | H.8 (H:113). Oui | Oui, refus. | Oui pour le refus. T:401–409 constate la saturation, l’exception et le compte inchangé. |
| **35** (L:1419)<br>`Set_Metadata`, `Metadata_Count`, `Has_Metadata` | Oui. R:1795–1806. À 1024, une clé absente rend la disjonction fausse. | H.9 (H:125). Oui | Oui, refus. | Oui. T:449–470 vérifie absence, refus, compte et variante de casse. |
| **36** (L:1438)<br>`Add_Dump_Example`, `Add_Dump_Metadata`, `Add_Dump_Value_Provider`, `Add_Dump_Shortcut_Provider`, `Add_Dump_Constraint`, `Add_Doc_Fact`, `Add_Environment_Entity` | Oui. Les sept Post imposent ancien + 1. S:615,623,654,662,675,705,767. | H.13 (H:180). Oui | Oui, même variation pour sept opérations. | Oui. C:217–224,233–248,253–259,301 compare à l’indice après chaque ajout. |
| **37** (L:1461)<br>`Add_Dump_Arg`, `Add_Dump_Hook` | Oui. S:605–606,645–646 donne ancien + Boolean’Pos(Is_Ok(Status)). | H.13 (H:180). Oui | Oui, une variation déterminée par Status. | Oui. C:209–216,225–232,301 vérifie le statut et le compte dans les deux branches pour les deux procédures. |
| **38** (L:1479)<br>`Set_Environment_Entities`, `Set_Authors` | Oui. S:745,759 compare la taille entrante au maximum inclus. | H.13 (H:180). Oui | Oui, refus. | Oui. C:295–297,407–427 essaie maximum + 1 et vérifie les comptes après refus. |
| **39** (L:1496)<br>`Set_Environment_Entities`, `Set_Authors` | Oui. S:746,759 pour la longueur et SB:464–469,475–478 pour la copie. | H.13 (H:180). Oui | Oui si exprimée comme remplacement de séquence. | Partiel. C:249–256,301 distingue un remplacement d’un ajout par le compte, mais ne lit aucune entrée remplacée. |
| **40** (L:1513)<br>`Make_Dump_Input`, `Hook_Count` | Oui. S:529–541 permet l’égalité. SB:263,285–286 affecte le vecteur entier et en lit la longueur. | H.13 (H:180). Oui | Oui, copie du flux. | Partiel. C:440–444 compare le nombre. Les priorités distinctes ne sont jamais relues. |
| **41** (L:1531)<br>`Add_Builtin_Command`, `Builtin_Command_Count`, `Builtin_Role_Count` | Oui. S:691–693. Commandes en dessous de 69, rôle présent, 5 rôles occupés. | H.9 (H:125). Oui | Oui, refus. | Oui. C:579–594 isole la borne des rôles et contrôle les deux compteurs après le refus. |
| **42** (L:1550)<br>`Add_Builtin_Command`, `Builtin_Command_Count`, `Builtin_Role_Count` | Oui. S:694–698 encode la paire de compteurs en base Max_Builtin_Commands + 1. | H.9 (H:125). Oui | Deux résultats observables, compte des commandes et compte des rôles. | Oui pour les deux branches. C:579–583 vérifie les deux totaux après les ajouts avec rôle. C:595–599 isole un ajout sans rôle. |
| **43** (L:1569)<br>`Serialize_To_JSON` | Non en général. S:820–825 limite la totalité aux documents représentables. S:881 impose une longueur maximale par chaîne échappée. Le nombre d’entrées ne borne pas leurs octets. | H.3 (H:46). Oui | Oui, issue de sérialisation avec document. | Non. C:467–472 asserte Ok et non-vacuité. C:191–261 ne remplit ni exclusions ni commandes intégrées ni rôles. |
| **44** (L:1585)<br>`Add_Author`, `Author_Count` | Oui. R:1776–1777 donne exactement ancien + 1. | H.8 (H:113). Oui | Oui. | Oui. T:396–400 vérifie chaque appel jusqu’à 64 inclus. |
| **45** (L:1601)<br>`Set_Authors`, `Author_Count` | Oui. R:1768–1771. Pour Root non nul, 65 auteurs excèdent la borne. | H.8 (H:113). Oui | Oui, refus. | Oui pour le refus. T:423–435 vérifie le dépassement avant l’appel, l’exception et le compte final. |
| **46** (L:1618)<br>`Set_Authors`, `Author_Count`, `Get_Authors` | Oui. R:1768–1771 spécifie la longueur. B:2497–2504 efface puis recopie chaque élément en ordre. | H.8 (H:113). Oui | Oui comme égalité de listes ordonnées, longueur et octets compris. | Partiel. T:401,412–421 remplace 64 auteurs par 64, relit seulement le premier et le dernier. |
| **47** (L:1636)<br>`Set_Metadata`, `Metadata_Count`, `Has_Metadata` | Oui. R:1803–1806 impose les deux postconditions. | H.9 (H:125). Oui | Non. Présence de la clé et variation de la cardinalité sont indépendamment falsifiables. | Partiel. T:444–447 vérifie le compte des insertions. T:451,460,461,469 appelle Has_Metadata uniquement en négatif. T:472–477 contrôle la valeur et le compte des remplacements. |
| **48** (L:1654)<br>`Set_Metadata`, `Get_Metadata` | Oui. R:1798–1809 autorise la clé existante à saturation. B:2616–2617 réécrit uniquement sa position. | H.9 (H:125). Oui | Oui, mise à jour ponctuelle avec conservation du reste. | Oui. T:472–478 relit les deux valeurs remplacées, le nombre et une entrée témoin. |

La saturation est jugée avec les autres termes de la précondition satisfaits. Le refus et l’absence de mutation qui en découle constituent une seule obligation. Pour .33, les tests observent le handler à travers son document de sortie. Le succès de la commande complète dans cette fixture ne constitue pas une garantie générale de la clause.

## Constats

```json
{
  "verdict": "DO NOT SHIP",
  "findings": [
    {
      "id": "B2-01",
      "severity": "P1",
      "location": "requirements/llr/llr_21_command_ir_json_dump.yaml:1170",
      "claim": "Le seul parent de .25 couvre les faits documentaires déclarés mais pas les rôles générés par le framework.",
      "evidence": "L:1164–1169 exige les cinq rôles et les trois enfants sans rôle. H:141–145 parle des faits déclarés par l’application. H:127–130 porte explicitement les marqueurs intégrés.",
      "suggested_fix": "Extraire le dernier alinéa dans une clause sous H.9. Garder les faits documentaires sous H.10 et séparer leurs règles vérifiables."
    },
    {
      "id": "B2-02",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_dump_capacity_tests.adb:620",
      "claim": "La trace du test de la racine omet la règle sur le marqueur built-in qu’il asserte directement.",
      "evidence": "C:631,652–663 vérifie le marqueur des commandes générées et son absence pour install. L:1023–1031 (.23) définit le marqueur. L:1164–1169 (.25) définit les rôles, effectivement vérifiés en C:633–639.",
      "suggested_fix": "Citer .23 ainsi que la clause des rôles. Vérifier aussi qu’Object_Of trouve install avant l’assertion négative (C:101–103)."
    },
    {
      "id": "B2-03",
      "severity": "P1",
      "location": "requirements/llr/llr_21_command_ir_json_dump.yaml:1341–1344",
      "claim": "L’énumération présentée comme celle des autres préconditions de .31 exclut les propriétaires globaux admis. Le refus à maximum + 1 reste vrai.",
      "evidence": "S:497–504,538–540 accepte No_Command ou un propriétaire du sous-arbre. Le seul test annoté utilise précisément No_Command (C:441,446). Il ne satisfait pas la restriction textuelle.",
      "suggested_fix": "Renvoyer à Is_Dump_Owner pour chaque propriétaire ou inclure explicitement No_Command."
    },
    {
      "id": "B2-04",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_dump_capacity_tests.adb:546–563",
      "claim": "L’oracle de .33 laisse passer la perte d’entrées intermédiaires dans six flux.",
      "evidence": "Seul C:556 compare un total en sortie. Les autres assertions cherchent la dernière entrée. C:483,532–537 comptent la source avant transfert.",
      "suggested_fix": "Vérifier le nombre et l’identité des entrées reçues pour chacun des sept flux. Répartir les exemples sur plusieurs commandes pour exercer leur borne cumulée."
    },
    {
      "id": "B2-05",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_dump_capacity_tests.adb:249–256",
      "claim": "Le test de .39 asserte la longueur, alors que le texte promet également de remplacer les entrées par celles fournies.",
      "evidence": "S:746,759 garantit le compte. C:250,252,256 accepte une implémentation qui conserverait de vieilles valeurs en ajustant la taille.",
      "suggested_fix": "Limiter la clause au compte attendu, ou donner des entrées distinctes avant/après et relire le contenu."
    },
    {
      "id": "B2-06",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_dump_capacity_tests.adb:444",
      "claim": "Le test de .40 ne détecte pas une altération des hooks pendant la copie.",
      "evidence": "Les priorités varient en C:441, mais C:444 accepte tout vecteur de même longueur. SB:263 copie effectivement le vecteur.",
      "suggested_fix": "Si l’obligation porte sur Hook_Count, le dire seul. Pour une copie intégrale, comparer les hooks et leur ordre dans le document."
    },
    {
      "id": "B2-07",
      "severity": "P2",
      "location": "requirements/llr/llr_21_command_ir_json_dump.yaml:1552–1555",
      "claim": "La clause .42 réunit deux comptes observables indépendamment.",
      "evidence": "S:694–698 encode les deux effets dans une égalité arithmétique. C:582–583 vérifie chacun séparément.",
      "suggested_fix": "Séparer le +1 des commandes et le delta conditionnel des rôles. Tracer les deux depuis le test commun."
    },
    {
      "id": "B2-08",
      "severity": "P1",
      "location": "requirements/llr/llr_21_command_ir_json_dump.yaml:1571–1573",
      "claim": "La clause .43 garantit un document même si les données dépassent la taille représentable.",
      "evidence": "S:820–823 précise la limite de totalité. S:881 requiert Value’Length <= Natural’Last / 6 pour To_Json_String, appelé par SB:1172. Une seule valeur de métadonnée dépassant cette limite suffit, même avec tous les compteurs à leur borne et sans exception d’un fournisseur.",
      "suggested_fix": "Ajouter la condition de représentabilité du document et des chaînes à échapper. Garder la garantie locale à Serialize_To_JSON."
    },
    {
      "id": "B2-09",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_dump_capacity_tests.adb:469",
      "claim": "La fixture de .43 ne réalise pas « every feed holds the bound of that feed ».",
      "evidence": "C:191–261 ne fait aucun Add_Excluded_Command ni Add_Builtin_Command. S:194,341,344,689,722 définit leurs bornes et builders. C:471–472 teste uniquement la sortie.",
      "suggested_fix": "Énumérer les flux visés par la clause ou saturer aussi exclusions, built-ins et rôles, puis vérifier les comptes avant Serialize_To_JSON."
    },
    {
      "id": "B2-10",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:412–421",
      "claim": "Le cas de .46 ne distingue pas la conservation de la longueur précédente du remplacement par la longueur fournie.",
      "evidence": "T:401,412–413 garde 64 avant et après. T:418–421 ne compare que deux entrées.",
      "suggested_fix": "Partir d’une longueur différente, puis comparer toute la séquence à la liste fournie, octets et ordre compris."
    },
    {
      "id": "B2-11",
      "severity": "P2",
      "location": "requirements/llr/llr_21_command_ir_json_dump.yaml:1638–1640",
      "claim": "La clause .47 réunit la variation du compte et la présence de la clé. Le test ne vérifie pas cette présence après chaque insertion.",
      "evidence": "R:1805–1806 sépare les deux prédicats. T:444–447 vérifie le compte seul. Les requêtes Has_Metadata en T:451–469 concernent des clés absentes.",
      "suggested_fix": "Séparer présence et cardinalité. Vérifier Has_Metadata sur la clé immédiatement après son insertion et son remplacement."
    }
  ]
}
```
