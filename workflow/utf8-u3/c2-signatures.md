# utf8-u3 — signatures des miroirs bruts (sous-lots C et C2)

Source : exploration lecture seule 2026-12-04 (HEAD 43c95630). Brut = `String`, `Post => Result'First = 1`
(modèle `aclida-cli-types-constrained-strings.ads:909-930`).

## C (décidé ADR-0045 §4 / A5)
- Argument simple (`aclida-cli-arguments.ads:1377`) : `function Get_Raw_Value (Argument_Instance : Argument_Access)
  return String with Post => Get_Raw_Value'Result'First = 1;` — stockage : `Values : Stored_Vectors.Vector`
  (`:1620-1629`) sans brut ; surcharger `Add_Value_From_Ingress` (`.adb:341` ignore `Raw`).
- Génériques integers / modular / floats / fixed_point / enumerations (SPARK On) :
  `Get_Raw_Value (Arg) return String with Pre => Has_Value (Arg), Post => …'First = 1;`
  `Get_Raw_Value_At (Arg; Index : Positive) return String with Pre => Index <= Value_Count (Arg), Post => …'First = 1;`
  Stockage : seuls `Typed_Values : Value_Vectors.Vector` de `T` (ex. `integers.ads:959-961`) → ajouter le jeton reçu
  (texte + brut) et une surcharge ingress. Brut garde l'orthographe (`001`, `0x2A`).
- Valeurs non issues de l'ingress (défaut typé, provider) : brut = UTF-8 du texte que rend `Get_Value` (règle ADR §4
  « otherwise UTF-8 of the text ») — décision orchestrateur 2026-12-04, pas de texte de défaut supplémentaire stocké.

## C2 (décidé A1, option B)
- `Get_Raw_Values` sur argument simple (`:1383`) et chaque générique (`Get_Values` : strings `:896`, integers `:730`,
  modular `:712`, floats `:713`, fixed `:714`, enumerations `:713`) → **type de retour en question** (Native_Vectors
  n'est pas SPARK ; avis Astra en cours).
- `Extended_Option` (`aclida-cli-command-options.ads`, SPARK On, record **visible** `:153`) :
  `function Get_Raw_Value (Opt : Extended_Option) return String with Pre => not Is_Flag (Opt), Post => …'First = 1;`
  (sans valeur → brut du `Default_Value`) ;
  `function Get_Raw_Value_At (Opt : Extended_Option; Index : Positive) return String with Pre => Index <= Value_Count
  (Opt), Post => …'First = 1;`. Stockage : composant parallèle `Raw_Values` (vecteur borné, même capacité
  `Max_Stored_Values`, record définie car élément des vecteurs bornés `:434`, `:480`) — ajout de composant dans un
  record visible = conséquence directe de A1 (décision orchestrateur) ; `Add_Value` (`:417`) + surcharge avec `Raw`.
- Contexte `Option_Result` (privé, `aclida-cli-context.ads:421`) : `function Get_Raw_Value (Result : Option_Result)
  return String with Pre => Has_Bound_Value (Result), Post => …'First = 1;`. Provenance : `Record_Occurrence`
  (`:581`, appel `root_command.adb:5443`) et `Make_Occurrence` (`options.ads:511`) prennent `Raw`; `To_Option_Result`
  (`context.adb:93`) copie le brut ; invariant `:690` étendu. Flags : brut = `"true"`/`"false"`.
- `Get_Option_Chain` (`:511`, texte) : hors A1 (pas de miroir), signalé.
