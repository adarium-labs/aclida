| Finding | Corrigé ? Preuve à `dbec0bd1` | Nouveau défaut dans les lignes touchées ? |
|---|---|---|
| F76 | **Oui.** `.76` exige un jeton détenu non vide, une expansion non vide et, pour `File`, un `Save` réussi. Le test relit toute l’expansion après remplacement. `llr_20_shell.yaml:1840`, `aclida-cli-shortcuts.ads:248,302`, `aclida_shortcuts_tests.adb:1603–1612` | Aucun relevé. |
| F84 | **Oui** pour le défaut signalé. `.84` porte sur l’appel de `Add` et `.96` sur les écritures du handler. Le test compte un appel et relit l’expansion pour le jeton demandé. `llr_20_shell.yaml:1992,2206`, `aclida_shortcuts_tests.adb:2039–2046` | **P1.** `.84` promet aussi cet appel lorsque l’utilisateur fournit le jeton seul. |
| F67 | **Oui.** Les deux appels sur `Full` et `Full.all` exercent le refus, chacun suivi d’une assertion sur le compte. `aclida-cli-commands-root_command.ads:626,634`, `aclida_shortcuts_tests.adb:1725–1742` | Aucun relevé. |
| F65-78 | **Oui.** Après chaque refus, les tests vérifient la longueur et chaque position. Pour les paires, ils vérifient aussi chaque expansion, dernière paire comprise. `aclida_shortcuts_tests.adb:871–876,1980–1990` | Aucun relevé. |
| F68-79 | **Oui.** `Is_One_Word` exige une longueur de un et le mot attendu. Le contrôle porte sur le résultat de `Lookup` pour `.85` et sur l’expansion de la dernière paire pour `.93`. `aclida_shortcuts_tests.adb:1579–1586,1920–1924,1970–1973` | Aucun relevé. |
| F69 | **Oui.** Pour `Remove` et `Add`, le test exige `Failure` puis compare le message rendu à celui de `Test_Save`. `aclida-cli-shortcuts.ads:302–305`, `aclida_shortcuts_tests.adb:318–321,1840–1843,1890–1892` | La citation de la restauration complète reste trop large dans le test de `Add`, voir F-ATOMICITE. |
| F75 | **Oui.** L’annotation cite désormais `.75` au-dessus du scénario d’échec de `Save` à table pleine. L’assertion contrôle le compte total après l’échec. `aclida_shortcuts_tests.adb:1881,1887–1895` | Aucun relevé pour `.75`. |
| F-ATOMICITE | **Non, partiellement.** Les obligations sont réparties entre `.68/.85`, `.69/.86`, `.70/.87–.89`, `.74/.90`, `.75/.91`, `.77/.92`, `.79/.93`, `.81/.94/.95` et `.84/.96`. L’alignement des citations reste incomplet pour `.69`. `llr_20_shell.yaml:1718–1720`, `aclida_shortcuts_tests.adb:1881,1893–1896` | **P1.** `.87` promet le diagnostic de capacité même sans expansion. |
| CMD-74 | **Oui** pour le cas initial. Les noms sont vérifiés après le premier `Run`, puis après l’ajout applicatif. Le nouveau scénario désactive la complétion avant le premier `Run` et vérifie les deux absences ainsi que la réserve. `aclida_root_command_tests.adb:923–930,944–948,959–972` | **P1.** `.77` donne une réserve fausse après une désactivation tardive. **P1.** `.76`, `.78` et `.79` promettent une installation même si `Run` retourne avant cette étape. |
| CMD-69-TEST | **Oui.** Le scénario aux trois plafonds relève les trois compteurs et la réserve avant le premier `Run`, puis compare chaque compteur à sa borne de croissance et à son maximum. `aclida_root_command_tests.adb:759–778` | Une citation trop large de `.69` subsiste sur des lignes d’annotation réécrites dans d’autres scénarios. |
| CMD-70-TEST | **Oui.** Le registre est plein et la racine conserve une place d’enfant. Les trois surcharges sans `Parent_Id` passent par le contrôle de refus et des deux comptes inchangés. `aclida_root_command_tests.adb:842–877,901–906` | Aucun relevé. |
| CMD-71-TEST | **Oui.** La boucle constate zéro handler local, appelle la surcharge sans identifiant pour la racine, puis vérifie un handler local et le compte total attendu. `aclida_root_command_tests.adb:731–740` | Aucun relevé. |
| CMD-73-TRACE | **Oui.** Le test de raccourcis cite la réserve `.73` et vérifie ses valeurs avant et après `Run`. Les tests qui citent `.75` passent par le helper qui exécute un `Run` supplémentaire et compare le compte. `aclida_shortcuts_tests.adb:1688,1714–1723`, `aclida_root_command_tests.adb:804–810,829,907,944` | Aucun relevé pour `.73/.75`. |
| EXIT-21-TEST | **Oui.** Pour chaque surcharge, le test copie la liste avant le refus, vérifie ensuite chaque code et sa description, puis contrôle le cardinal et l’absence du code refusé. `aclida_root_command_tests.adb:1078–1100` | Aucun relevé. |
| VAL-44-TEST | **Oui.** Les six familles passent désormais un argument positionnel et une variable d’environnement au contrôle `Count = Before + 1`, en complément des options. `aclida_validator_capacity_tests.adb:138–145,193–216` | Aucun relevé. |

VERDICT: DO NOT SHIP

```json
{
  "verdict": "DO NOT SHIP",
  "findings": [
    {
      "id": "CMD-77-RESERVE",
      "severity": "P1",
      "location": "requirements/llr/llr_1_cmd.yaml:1555",
      "claim": "Désactiver la complétion après son installation ne remet pas ses deux places en réserve.",
      "evidence": "Un premier Run avec complétion active installe la paire. Disable_Completion change seulement Completion_Enabled, et la réserve dépend de Completion_Installed. Au Run suivant, la paire contribue toujours zéro à la réserve. Voir aclida-cli-commands-root_command.ads:2580 et aclida-cli-commands-root_command.adb:1820,7931,9977–9980,10079. Le test à aclida_root_command_tests.adb:959 désactive avant la première installation.",
      "suggested_fix": "Qualifier .77 par une complétion désactivée alors que la paire n’a pas encore été installée."
    },
    {
      "id": "CMD-RUN-INSTALLATION",
      "severity": "P1",
      "location": "requirements/llr/llr_1_cmd.yaml:1538,1573,1590",
      "claim": "Les nouvelles clauses .76, .78 et .79 promettent une installation dès l’appel de Run, y compris si l’entrée est refusée avant l’installation.",
      "evidence": "Sur une racine neuve avec complétion active et un enfant applicatif, les trois antécédents sont vrais. Avec un argument OS trop long, Run retourne à aclida-cli-commands-root_command.adb:9856–9858 avant l’appel du pipeline à la ligne 9863. Les installations sont dans ce pipeline aux lignes 7920–7941.",
      "suggested_fix": "Faire porter les trois clauses sur un Run qui atteint la phase d’installation des commandes intégrées."
    },
    {
      "id": "F84-ARITE",
      "severity": "P1",
      "location": "requirements/llr/llr_20_shell.yaml:1992",
      "claim": "À capacité, fournir un jeton détenu ne suffit pas à provoquer l’appel unique de Add.",
      "evidence": "Avec « shortcut add t1 » et t1 détenu, le handler reçoit un seul argument. Il rend le diagnostic d’usage et retourne à aclida-cli-commands-root_command.adb:3246–3256. L’appel de Add est à la ligne 3273. Le test à aclida_shortcuts_tests.adb:2040 fournit toujours une expansion.",
      "suggested_fix": "Exiger dans l’antécédent un jeton détenu accompagné d’au moins un argument d’expansion admissible."
    },
    {
      "id": "F87-ARITE",
      "severity": "P1",
      "location": "requirements/llr/llr_20_shell.yaml:2042",
      "claim": "À capacité, un jeton absent fourni sans expansion ne déclenche pas le diagnostic « provider is full » annoncé par .87.",
      "evidence": "Avec « shortcut add brand-new » seul, le handler retourne sur l’erreur d’usage avant de consulter le fournisseur. Le diagnostic de capacité appartient à la branche ultérieure. Voir aclida-cli-commands-root_command.adb:3246–3256,3264,3297–3306.",
      "suggested_fix": "Conditionner .87 à une invocation qui fournit aussi l’expansion requise et atteint le contrôle de capacité."
    },
    {
      "id": "F-ATOMICITE",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1881",
      "claim": "Le test de rollback de Add à table pleine cite encore .69, qui impose la restauration de toutes les paires dans leur ordre.",
      "evidence": "llr_20_shell.yaml:1718–1720 porte sur toute la collection. Après l’échec, aclida_shortcuts_tests.adb:1893–1896 vérifie le compte et le premier mot d’une seule expansion. L’échange de deux autres paires passerait ces assertions.",
      "suggested_fix": "Comparer la liste ordonnée complète avant et après le refus, expansions comprises, pour conserver cette citation."
    },
    {
      "id": "CMD-69-CITATIONS",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1688 et libs/cli/tests/src/aclida_root_command_tests.adb:816,835,912",
      "claim": "Les annotations réécrites conservent .69 dans des scénarios qui n’exercent pas les trois plafonds simultanément.",
      "evidence": "llr_1_cmd.yaml:1412–1417 exige la saturation simultanée et borne les trois compteurs. Par exemple, aclida_shortcuts_tests.adb:1720–1723 vérifie après Run le registre et la réserve. Le scénario dédié vérifie effectivement les trois compteurs à aclida_root_command_tests.adb:759–778.",
      "suggested_fix": "Conserver .69 sur le scénario aux trois plafonds et retirer cette référence des annotations des scénarios partiels."
    }
  ]
}
```
