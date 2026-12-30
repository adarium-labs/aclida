| Clé `llr_20_shell` | Vraie ? | Parent ? | Une obligation ? | Tests OK ? | Preuve à `54ca6635` |
|---|---|---|---|---|---|
| .63 | Oui¹ | Oui, H1 | Oui¹ | Oui¹ | `hlr_7_cli_shell.yaml:10` prévoit l’interface des fournisseurs externes de valeurs. |
| .64 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:826,834,840` exerce les deux surcharges à capacité et vérifie le compte après chaque refus. |
| .65 | Oui | Oui, H2 | Oui | Non | `aclida_shortcuts_tests.adb:863,868–870` utilise un jeton de longueur admissible et constate le refus, mais ne relit que le dernier élément du vecteur. |
| .66 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:1597–1608` vérifie la condition de `Pre'Class`, le refus et le compte inchangé. Le même contrôle sert aux trois fournisseurs. |
| .67 | Oui | Oui, H2 | Oui | Non | `aclida-cli-commands-root_command.ads:626,634` porte les deux préconditions. `aclida_shortcuts_tests.adb:1699` appelle seulement la surcharge d’accès sur la racine sans capacité. |
| .68 | Oui | Oui, H2 | Non | Non | `aclida_shortcuts_tests.adb:1875–1877` vérifie l’unicité et le premier mot retourné. `First_Word` ne lit que l’élément 1 à la ligne 1569. |
| .69 | Oui | Oui, H2 | Non | Non | `aclida_shortcuts_tests.adb:1803,1807–1812,1849` vérifie l’ordre restauré et `Is_Failure`, sans distinguer l’erreur de `Save` d’une autre erreur. |
| .70 | Oui | Oui, H2 | Non | Oui | `aclida_shortcuts_tests.adb:1969–1977` vérifie séparément le code 1, stdout vide, les deux éléments du diagnostic sur stderr et zéro appel à `Add`. |
| .71 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:1796–1798,1907–1910` distingue la première valeur de la suivante dès la création, y compris au plafond d’entrées brutes. |
| .72 | Oui | Oui, H1 | Oui | Oui | `aclida-cli-commands-root_command.ads:466,485` impose `Old + 1`. `aclida_value_providers_tests.adb:419–420` vérifie le compte après chaque inscription. |
| .73 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:815–822` vérifie les deux valeurs de la même variation du compte, zéro après collision et un après succès. |
| .74 | Oui | Oui, H2 | Non | Oui | `aclida_shortcuts_tests.adb:852,858–860` vérifie la croissance exacte et, séparément, les octets du dernier jeton. |
| .75 | Oui | Oui, H2 | Non | Non | `aclida-cli-shortcuts.ads:192` distingue compte total et présence du jeton. `aclida_shortcuts_tests.adb:1840,1849–1850` asserte le compte après échec de `Add`, mais cite seulement `.69`. |
| .76 | **Non** | Oui, H2 | Oui | Non | `aclida-cli-shortcuts.ads:248–250,303–307` prévoit un échec si l’expansion est vide, même pour un jeton détenu. `aclida_shortcuts_tests.adb:1586` donne une expansion non vide. |
| .77 | Oui | Oui, H2 | Non | Oui | `aclida_shortcuts_tests.adb:1580–1584` distingue le nombre total de paires et l’appartenance exacte d’un jeton, casse comprise. |
| .78 | Oui | Oui, H2 | Oui | Non | `aclida_shortcuts_tests.adb:1927–1934` vérifie le refus et la longueur finale. Aucune paire n’est comparée après le refus. |
| .79 | Oui | Oui, H2 | Non | Non | `aclida_shortcuts_tests.adb:1923–1925` vérifie la longueur et le jeton de la dernière paire, sans lire son expansion. |
| .80 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:1687,1744–1752,1762–1771` couvre l’arbre présent et les deux seuils isolables. Les lignes 1710–1711 expliquent pourquoi les handlers ne peuvent manquer seuls. |
| .81 | Oui | Oui, H2 | Non | Oui | `aclida_shortcuts_tests.adb:1684–1686` vérifie les quatre commandes, les trois handlers et la réserve inchangée avant tout appel à `Run`. |
| .82 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:1684,1688–1689` vérifie le même `Command_Count` après la première et la deuxième inscription. |
| .83 | Oui | Oui, H2 | Oui | Oui | `aclida_shortcuts_tests.adb:1816–1819` constate le succès de `Remove`, puis zéro occurrence de la cible alors qu’une autre entrée subsiste. |
| .84 | **Non** | Oui, H2 | Non | Non | `aclida_shortcuts_tests.adb:1982–1987` observe un appel et un run réussi pour un fournisseur donné. Le succès de `Add` ne garantit ni le silence de toute l’exécution sur stderr ni son code final. |

H1 et H2 désignent `hlr_7_cli_shell.1` et `.2`. Les deux existent, sont adaptés et ne portent pas `derived: true`. H1 couvre les fournisseurs de valeurs et H2 l’expansion des raccourcis enregistrés (`hlr_7_cli_shell.yaml:10,27`). ¹ Pour `.63`, seul le parent a été revérifié, conformément au périmètre. « Tests OK » porte sur les assertions lues au commit indiqué. Aucun build ni test n’a été exécuté.

VERDICT: DO NOT SHIP

```json
{
  "verdict": "DO NOT SHIP",
  "findings": [
    {
      "id": "F76",
      "severity": "P1",
      "location": "requirements/llr/llr_20_shell.yaml:1843",
      "claim": "La clause .76 promet un remplacement pour une expansion vide.",
      "evidence": "Pour Static, un jeton détenu à capacité satisfait Pre'Class, mais une expansion vide produit Failure. Pour File, le même cas échoue avant Save. Voir aclida-cli-shortcuts.ads:192,248–250,303–307.",
      "suggested_fix": "Qualifier le remplacement par un jeton et une expansion non vides et conserver la condition de succès de Save pour File. Garder ce cas distinct de l’ajout d’un nouveau jeton."
    },
    {
      "id": "F84",
      "severity": "P1",
      "location": "requirements/llr/llr_20_shell.yaml:1997",
      "claim": "La clause .84 étend le succès local de Add au code final et à stderr de toute l’exécution.",
      "evidence": "aclida-cli-commands-root_command.ads:621–636 définit le branchement du fournisseur. aclida_shortcuts_tests.adb:1982–1987 observe un seul run avec le fournisseur de test. Un fournisseur peut écrire sur stderr puis rendre un succès.",
      "suggested_fix": "Spécifier l’appel unique du handler avec le jeton et l’expansion donnés. Si une obligation de diagnostic est nécessaire, la limiter aux écritures du handler."
    },
    {
      "id": "F67",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1699",
      "claim": "Le test de .67 laisse la surcharge in-out sans assertion de refus.",
      "evidence": "Le seul appel refusé passe Full. Le contrat distinct de la surcharge in-out figure à aclida-cli-commands-root_command.ads:626.",
      "suggested_fix": "Répéter le refus avec Full.all et vérifier le compte juste après."
    },
    {
      "id": "F65-78",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:869",
      "claim": "Les tests de .65 et .78 ne vérifient pas toute la collection annoncée inchangée.",
      "evidence": "Les lignes 869–870 comparent la longueur et le dernier jeton. La ligne 1933 compare seulement la longueur des entrées.",
      "suggested_fix": "Comparer le contenu ordonné avant et après le refus, expansions comprises pour Entries."
    },
    {
      "id": "F68-79",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1877",
      "claim": "Les citations de .68 et .79 ne vérifient pas l’expansion entière.",
      "evidence": "First_Word lit uniquement l’élément 1 à la ligne 1569. Pour .79, la ligne 1925 lit uniquement le jeton. Une expansion avec un mot parasite passerait les deux contrôles.",
      "suggested_fix": "Comparer la longueur et chaque jeton de l’expansion relue par Lookup pour .68 et dans la dernière paire pour .79."
    },
    {
      "id": "F69",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1803",
      "claim": "La propagation de l’erreur précise de Save reste sans assertion.",
      "evidence": "Les lignes 1803 et 1849 acceptent tout Result tel que Is_Failure soit vrai.",
      "suggested_fix": "Faire rendre une erreur reconnaissable par Save et comparer le détail observable du Result de Remove et de Add à cette erreur."
    },
    {
      "id": "F75",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1840",
      "claim": "Le test qui vérifie la branche échec du compte de .75 omet la référence correspondante.",
      "evidence": "Les lignes 1849–1850 vérifient Failure et le compte restauré. L’annotation de la ligne 1840 cite seulement .69. Le refus par précondition dans Check_Full_Provider ne produit pas de Result.",
      "suggested_fix": "Tracer l’assertion de la ligne 1850 vers l’obligation de compte total après échec."
    },
    {
      "id": "F-ATOMICITE",
      "severity": "P2",
      "location": "requirements/llr/llr_20_shell.yaml:1700,1717,1735,1805,1822,1863,1899,1939,1997",
      "claim": "Les clauses .68, .69, .70, .74, .75, .77, .79, .81 et .84 réunissent des observations qui peuvent échouer indépendamment.",
      "evidence": "Les observations distinctes sont l’unicité et le contenu retourné (.68), la restauration et l’erreur rendue (.69), l’appel fournisseur et les sorties CLI (.70, .84), la longueur et le contenu ajouté (.74, .79), le compte global et la présence par jeton (.75, .77), ainsi que les commandes, les handlers et la réserve (.81).",
      "suggested_fix": "Donner une clé à chaque obligation vérifiable séparément et aligner chaque @covers sur les assertions correspondantes."
    }
  ]
}
```
