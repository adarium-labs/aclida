Revue statique des **21 clauses** au commit `54ca6635`. Un contre-exemple bloque la livraison de `llr_1_cmd.74` : sur une racine sans commande applicative dont la complétion est désactivée, `Run` conserve les deux places de `completion` et `__complete`. La clause exige leur installation. La réserve de cinq places reste cohérente avec ce comportement. [Spécification de la réserve](/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5e/libs/cli/src/aclida-cli-commands-root_command.ads:294)

Les références `R`, `S`, `V` et `E` désignent respectivement [aclida_root_command_tests.adb](/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5e/libs/cli/tests/src/aclida_root_command_tests.adb), [aclida_shortcuts_tests.adb](/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5e/libs/cli/tests/src/aclida_shortcuts_tests.adb), [aclida_validator_capacity_tests.adb](/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5e/libs/cli/tests/src/aclida_validator_capacity_tests.adb) et [aclida_constrained_enum_alias_tests.adb](/home/heziode/.paseo/worktrees/2sulhz1d/utf8-u5e/libs/cli/tests/src/aclida_constrained_enum_alias_tests.adb). Dans la colonne parent, `C` désigne `hlr_1_cli_commands` et `V` désigne `hlr_3_cli_validation`. Tous les parents indiqués existent et sont sans `derived: true`. La colonne tests porte sur les assertions lues, sans exécution.

| Clause | Vraie ? | Parent ? | Une obligation ? | Tests OK ? |
|---|---|---|---|---|
| `llr_1_cmd.67` | Oui | Oui, C.1 | Oui | Non, écart déjà connu (`R:663`). |
| `llr_1_cmd.68` | Oui | Oui, C.1 | Oui, effet d’une insertion | Oui. Les surcharges sont appelées et les compteurs du registre, du parent et de la racine sont distingués (`R:868`, `R:876`, `R:883`). |
| `llr_1_cmd.69` | Oui | Oui, C.2 | Oui, borne de croissance pendant l’installation | Non. Le scénario qui remplit les trois ressources contrôle le registre et les handlers après `Run` (`R:731`), mais omet les enfants directs. Leur assertion figure dans un scénario où les handlers étaient libres (`R:778`). |
| `llr_1_cmd.70` | Oui | Oui, C.1 | Oui | Non. Le registre plein est isolé avec un parent explicite vide (`R:692`, `R:696`). Les appels sans `Parent_Id` sont refusés plus tôt à cause des enfants directs (`R:672`). |
| `llr_1_cmd.71` | Oui | Oui, C.1 | Oui, variation du compte selon l’état antérieur | Non. La première affectation utilise toujours la surcharge avec identifiant (`R:702`). La surcharge sans identifiant intervient après affectation du handler racine (`R:717`). |
| `llr_1_cmd.72` | Oui, pour le dispatch de la commande concernée | Oui, C.1 | Oui, remplacement observable | Oui. Les deux remplacements à capacité conservent les comptes, puis le compteur du nouveau handler avance lors de chacun des deux dispatchs (`R:714`, `R:719`, `R:726`, `R:730`). |
| `llr_1_cmd.73` | Oui pour la réserve des built-ins encore non installés, y compris ceux désactivés | Oui, C.2 | Non. Le calcul de la réserve et l’absence d’installation au `Run` suivant sont observables séparément. | Non pour toutes les citations. `R:743`, `R:752` et `R:758` vérifient les trois états. `S:1668` cite aussi la clause, mais `S:1692` réalise un seul `Run`. |
| `llr_1_cmd.74` | **Non**, complétion désactivée | Oui, C.2 | Non. Installation sur racine vide et installation différée après ajout applicatif. | Non. `R:829`, `R:831` et `R:846` vérifient des nombres. Les noms figurent dans les messages d’assertion. |
| `llr_7_exit_codes.21` | Oui | Oui, C.9 | Oui | Non. Le test vérifie le refus, le compte et l’absence du code supplémentaire sur les deux commandes. Il ne compare pas l’ensemble des codes déjà déclarés (`R:947`, `R:960`, `R:962`, `R:974`). |
| `llr_7_exit_codes.22` | Oui | Oui, C.9 | Oui, effet d’une déclaration | Oui. Incrément à chaque ajout, présence du premier code ajouté, puis présence et compte stable après redéclaration, sur racine et sous-commande (`R:939`, `R:962`, `R:968`, `R:974`). |
| `llr_7_exit_codes.23` | Oui | Oui, C.9 | Oui | Oui. La description est relue par code dans la liste publique pour les deux surcharges à capacité (`R:916`, `R:947`, `R:970`, `R:974`). |
| `llr_9_val.40` | Oui | Oui, V.5 | Oui | Oui. Le membre de la règle est enregistré, les deux appels sont refusés à capacité et le compte est relu (`R:541`, `R:549`, `R:562`, `R:572`). |
| `llr_9_val.41` | Oui | Oui, V.4 | Oui | Oui. Les six instanciations passent par le contrôle de borne, l’appel refusé et la relecture du compte (`V:144`, `V:153`, `V:181`). |
| `llr_9_val.42` | Oui | Oui, V.4 | Oui | Oui. Un validateur chaîne est installé, l’ajout entier reçoit ce même handle, puis le compte vaut toujours un (`V:194`). |
| `llr_9_val.43` | Oui | Oui, V.5 | Oui | Oui. La boucle alterne les deux surcharges et vérifie le compte immédiatement après chaque appel (`R:564`, `R:570`). |
| `llr_9_val.44` | Oui | Oui, V.4 | Oui | Non. Les six fabriques créent une option (`V:113` à `V:129`). L’assertion exacte `+1` (`V:142`) ne porte donc sur aucun argument positionnel ni aucune variable d’environnement. |
| `llr_11_constrained_enumerations.9` | Oui | Oui, V.3 | Oui | Oui. Alias neuf, table pleine, condition d’admission fausse, refus et compte inchangé (`E:391`, `E:400`, `E:417`). |
| `llr_11_constrained_enumerations.10` | Oui | Oui, V.3 | Oui, enregistrement idempotent du catalogue | Oui. Le test parcourt chaque alias de chaque shell, vérifie sa liaison et compare le compte après le deuxième appel (`E:455`, `E:461`, `E:469`). |
| `llr_11_constrained_enumerations.11` | Oui | Oui, V.3 | Oui | Oui. Le test refuse les deux casses et vérifie le compte, la liaison initiale et l’absence de liaison à la valeur concurrente (`E:363`, `E:377`, `E:382`). |
| `llr_11_constrained_enumerations.12` | Oui | Oui, V.3 | Oui, effet d’une liaison | Oui. Incrément à l’insertion, compatibilité, redéclaration à compte stable et variante de casse (`E:346`, `E:348`, `E:414`, `E:438`, `E:440`). |
| `llr_11_constrained_enumerations.13` | Oui | Oui, V.3 | Oui | Oui. La table est pleine, le premier alias est encore lié à `Trace` et sa redéclaration retourne normalement (`E:403`, `E:416`, `E:424`). |

VERDICT: DO NOT SHIP

```json
{
  "verdict": "DO NOT SHIP",
  "findings": [
    {
      "id": "CMD-74",
      "severity": "P1",
      "location": "requirements/llr/llr_1_cmd.yaml:1504",
      "claim": "llr_1_cmd.74 exige completion et __complete sur toute racine sans commande applicative, y compris lorsque la complétion est désactivée.",
      "evidence": "aclida-cli-commands-root_command.ads:295 conditionne ces deux installations à l’activation de la complétion. La ligne 313 précise que leurs places restent réservées en cas de désactivation.",
      "suggested_fix": "Qualifier le cas de la complétion activée. Séparer l’installation initiale de l’installation différée de help et version. Vérifier les noms présents et absents après chaque phase, ainsi que la réserve avec la complétion désactivée."
    },
    {
      "id": "CMD-69-TEST",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:731",
      "claim": "Le scénario aux trois plafonds ne vérifie que deux des trois compteurs finaux de llr_1_cmd.69.",
      "evidence": "Les lignes 731 à 734 contrôlent Command_Count, Handler_Count et la réserve. Le contrôle de Subcommand_Count à la ligne 778 appartient à une autre racine.",
      "suggested_fix": "Sur la racine aux trois plafonds, relever les trois compteurs avant le premier Run puis contrôler chacun immédiatement après l’installation."
    },
    {
      "id": "CMD-70-TEST",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:696",
      "claim": "La borne du registre n’est pas isolée pour les surcharges sans Parent_Id.",
      "evidence": "Les lignes 696 et 697 appellent les surcharges à parent explicite. Aux lignes 672 à 674, le registre a encore de la place.",
      "suggested_fix": "Remplir le registre par des descendants en gardant une place parmi les enfants directs, puis tenter chaque surcharge sans Parent_Id."
    },
    {
      "id": "CMD-71-TEST",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:703",
      "claim": "Le cas de première affectation n’est pas vérifié pour Set_Handler sans identifiant.",
      "evidence": "La boucle utilise Set_Handler(R, Id, ...), y compris pour la racine. À la ligne 717, cette dernière possède déjà son handler.",
      "suggested_fix": "Sur une racine sans handler, appeler la surcharge sans identifiant, puis vérifier le compte local à un et le compte total augmenté de un."
    },
    {
      "id": "CMD-73-TRACE",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_shortcuts_tests.adb:1668",
      "claim": "La citation de llr_1_cmd.73 englobe une propriété du Run suivant que ce test de raccourcis n’asserte pas.",
      "evidence": "Les lignes 1686 et 1694 constatent la consommation de la réserve. Le second appel de la ligne 1688 est une réinscription du fournisseur. Le seul Run figure à la ligne 1692.",
      "suggested_fix": "Séparer la valeur de réserve et l’idempotence du Run suivant. Citer la première clause dans ce test et les deux dans le test qui compare effectivement les deux exécutions."
    },
    {
      "id": "EXIT-21-TEST",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:960",
      "claim": "Le refus est vérifié sans établir que tous les codes antérieurs sont conservés.",
      "evidence": "Les lignes 960 à 962 contrôlent le nombre, l’absence de Extra et la présence de First. Une substitution entre deux autres codes laisserait ces assertions vraies.",
      "suggested_fix": "Relever les codes déclarés avant l’appel refusé et comparer leur ensemble après le refus pour les deux surcharges."
    },
    {
      "id": "VAL-44-TEST",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_validator_capacity_tests.adb:178",
      "claim": "La citation de llr_9_val.44 laisse sans assertion deux des trois catégories de handles nommées.",
      "evidence": "Les six fabriques aux lignes 113 à 129 appellent Create_Option. Le contrat distingue les trois catégories, par exemple dans aclida-cli-types-constrained-integers.ads:790.",
      "suggested_fix": "Appliquer l’assertion du delta exact à un argument positionnel et à une variable d’environnement de l’instanciation concernée. Un appel sous la borne suffit pour vérifier cette clause."
    }
  ]
}
```
