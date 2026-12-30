# Relecture indépendante à `54ca6635`

Les références abrégées renvoient à `requirements/llr/` pour L, à `requirements/hlr/` pour H, à `libs/cli/src/` pour les contrats et à `libs/cli/tests/src/` pour les tests. R désigne `aclida-cli-commands-root_command.ads`, TR désigne `aclida_root_command_tests.adb`. Vérification statique des assertions.

| Clause | Vraie ? | Parent ? | Une obligation ? | Tests OK ? |
|---|---|---|---|---|
| llr_12_help.34 (L:963) | Oui. R:2324 exclut un ordre de longueur > 16 avant toute mutation. | Oui, hlr_4_cli_help.yaml:26, ordre des sections. | Oui, refus sans mutation. | Oui. TR:987–1008 vérifie les deux états initiaux, le refus et la conservation. |
| llr_12_help.35 (L:981) | Oui. R:2395,2410, pour chaque famille les deux branches de la Pre sont fausses à 1024 si la clé est absente. | Oui, hlr_4_cli_help.yaml:68, présentation des catégories. | Oui, refus de créer une catégorie de plus. | Partiel. TR:1018–1051,1068–1074 vérifie les deux refus et leurs comptes. Seule la famille commande est interrogée avec une casse différente (F1). |
| llr_12_help.36 (L:1003) | Oui, R:2324 donne les deux observations du même ordre enregistré. | Oui, hlr_4_cli_help.yaml:26. | Oui, stockage fidèle. | Partiel. TR:997–999 compare le tableau entier, mais ses 16 éléments sont identiques (TR:982–983). Une permutation est indétectable (F2). |
| llr_12_help.37 (L:1021) | Oui, R:2395,2410. Le total augmente de 1 moins le compte antérieur de la clé (0 ou 1), puis cette clé a un compte de 1. | Oui, hlr_4_cli_help.yaml:68. | Oui, effet comptable de l’affectation. | Oui. TR:1054–1065 vérifie chaque incrément. TR:1074–1089 vérifie la présence et les remplacements à total constant. |
| llr_12_help.38 (L:1041) | Oui. R:2395,2410 autorise une clé présente à saturation. La Post garantit la présence, la valeur se vérifie par les getters R:2424,2429. | Oui, hlr_4_cli_help.yaml:68. | Oui, remplacement à capacité. | Oui. TR:1077–1089 relit 0 pour les deux familles et 9 pour la commande accentuée. |
| llr_14_doc_facts.3 (L:58) | Oui sur la modification. Pour une racine donnée, les six Pre contrôlent l’identifiant et chaque texte requis avant le budget partagé (R:2069,2086,2103,2117,2135,2153). | Oui, hlr_4_cli_help.yaml:125, faits documentaires par commande. | Multiple, préexistante et exclue des constats. | Oui. aclida_doc_facts_tests.adb:350–351,433–441,568–580 vérifie les messages, notamment les treize cas à saturation. Les lignes 166–197,234–242,595–597 vérifient la projection et l’aide. |
| llr_14_doc_facts.5 (L:113) | Oui. R:2069,2086,2103,2153 et R:2117,2135 excluent tout ajout à 4096, y compris un setter sans fait remplaçable. Les autres préconditions sont supposées vraies. | Oui, hlr_4_cli_help.yaml:125. | Oui, refus sans mutation du registre partagé. | Partiel. aclida_doc_facts_tests.adb:379–389,560–566 couvre les six appels, mais après chaque refus compare seulement le total et un couple (commande, genre). La clause dit « each kind » (F3). |
| llr_14_doc_facts.6 (L:137) | Oui, les quatre Post des adders donnent +1, les deux Post des setters donnent +1 ou 0 selon la présence antérieure (R:2069,2086,2103,2153,2117,2135). | Oui, hlr_4_cli_help.yaml:125. | Oui, variation du total à la terminaison de l’appel. | Oui. aclida_doc_facts_tests.adb:515,528–549 compare les six variations et les deux remplacements. |
| llr_14_doc_facts.7 (L:160) | Non telle qu’écrite. R:2117,2135 accepte un texte non vide identique au précédent. L’exigence impose alors simultanément sa présence et son absence dans la description (F4). | Oui, hlr_4_cli_help.yaml:125. | Oui, remplacement à saturation observable dans la description. | Partiel. aclida_doc_facts_tests.adb:544–558 utilise deux textes distincts et vérifie l’absence de l’ancien dans tout le dump. |
| llr_17_env.52 (L:1054) | Oui, R:998,1022 exigent un compte strictement inférieur à 4096 pour les deux surcharges. | Oui, hlr_6_cli_env_config.yaml:11, déclaration des variables autonomes. | Oui, refus sans changement de compte. | Oui. TR:486–515,518–527 emploie la racine enregistrée et ENV_0, absent des entrées 1 à 4096, puis vérifie le refus et le compte pour chaque surcharge. |
| llr_17_env.53 (L:1072) | Oui, R:998,1022 donne exactement +1 au retour normal des deux procédures. | Oui, hlr_6_cli_env_config.yaml:11. | Oui, variation du compte. | Oui. TR:517–525 part de zéro, alterne les surcharges et compare le compte à chaque itération. |

Les quatre parents cités existent et sont rattachés au CONOPS, sans marqueur `derived: true`.

VERDICT: DO NOT SHIP

```json
{
  "verdict": "DO NOT SHIP",
  "findings": [
    {
      "id": "F4",
      "severity": "P1",
      "location": "requirements/llr/llr_14_doc_facts.yaml:165",
      "claim": "La disparition du texte précédent de la description entière ne peut pas être garantie.",
      "evidence": "aclida-cli-commands-root_command.ads:2117 et :2135 autorisent de réaffecter le même texte. Même si la valeur change, un autre fait peut conserver l’ancienne. aclida_doc_facts_tests.adb:553–558 cherche les anciennes valeurs dans tout le dump.",
      "suggested_fix": "Exiger que le champ BUGS ou HISTORY de la commande visée porte la valeur fournie. Vérifier ce champ à saturation, y compris pour un texte réaffecté à l’identique ou partagé avec une autre commande."
    },
    {
      "id": "F1",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:1073",
      "claim": "La trace de .35 laisse passer une comparaison insensible à la casse pour les catégories d’options.",
      "evidence": "Les deux refus emploient « one too many ». La recherche de « CATEGORY 2 » après insertion de « category 2 » ne porte que sur les commandes.",
      "suggested_fix": "À saturation, vérifier l’absence de la variante en majuscules pour les options et le refus de l’insérer."
    },
    {
      "id": "F2",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_root_command_tests.adb:982",
      "claim": "Le test qui cite .36 ne détecte pas une inversion de l’ordre fourni.",
      "evidence": "Les 16 éléments valent Section_Custom. L’égalité à la ligne 999 reste vraie après inversion.",
      "suggested_fix": "Conserver la longueur maximale et employer au moins deux valeurs distinctes dans une séquence asymétrique."
    },
    {
      "id": "F3",
      "severity": "P2",
      "location": "libs/cli/tests/src/aclida_doc_facts_tests.adb:389",
      "claim": "Le test qui cite .5 ne vérifie pas la conservation du compte de chaque genre après chaque refus.",
      "evidence": "Les lignes 377–389 mémorisent un seul compte par clé et contrôlent également le total. Un transfert entre deux autres genres préserverait les deux observations.",
      "suggested_fix": "Dans Refused, relever les six comptes pour les commandes du scénario avant l’appel et comparer le tableau complet après l’exception."
    }
  ]
}
```
