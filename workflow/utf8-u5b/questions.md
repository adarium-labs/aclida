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
