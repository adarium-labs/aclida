## Analyse de l'implémentation actuelle

L'implémentation actuelle dans aclida-cli-validation-relationships.ads utilise des types énumérés fixes (Group\_Kind, Relationship\_Kind, Extended\_Rule\_Kind) avec des procédures spécifiques pour chaque type de contrainte. Cela fonctionne mais présente quelques limitations :

1. **Rigidité** : Ajouter un nouveau type de contrainte nécessite de modifier plusieurs endroits
2. **Fragmentation de l'API** : Add\_Mutually\_Exclusive, Add\_Requires, Add\_Requires\_If\_All, etc. sont des procédures séparées
3. **Pas de composition** : Impossible d'exprimer des conditions complexes (AND/OR/NOT)
4. **Capacités figées** : 16 groupes, 32 règles, etc.

---

## Idée 1 : Architecture avec AST explicite (fidèle à la spec)

Cette approche suit exactement la spécification formelle avec un AST explicite pour les conditions ($\\mathcal{L}\_C$) et les effets ($\\mathcal{L}\_E$).

```ada
-- === CONDITIONS (Langage L_C) ===

type Condition_Kind is
  (-- Atomiques
   Cond_Present,        -- present(a)
   Cond_Absent,         -- absent(a)
   Cond_Val_Eq,         -- val(a) = v
   Cond_Val_Neq,        -- val(a) ≠ v
   Cond_Val_In,         -- val(a) ∈ S
   Cond_Val_Not_In,     -- val(a) ∉ S
   Cond_Val_Lt,         -- val(a) < n
   Cond_Val_Le,         -- val(a) ≤ n
   Cond_Val_Gt,         -- val(a) > n
   Cond_Val_Ge,         -- val(a) ≥ n
   -- Composées
   Cond_And,            -- c1 ∧ c2
   Cond_Or,             -- c1 ∨ c2
   Cond_Not,            -- ¬c
   Cond_True,           -- ⊤
   Cond_False);         -- ⊥

type Condition;
type Condition_Access is access all Condition;

type Condition (Kind : Condition_Kind) is record
   case Kind is
      when Cond_Present | Cond_Absent =>
         Arg_Name : Unbounded_String;
      when Cond_Val_Eq | Cond_Val_Neq | Cond_Val_Lt | Cond_Val_Le | 
           Cond_Val_Gt | Cond_Val_Ge =>
         Cmp_Arg   : Unbounded_String;
         Cmp_Value : Unbounded_String;
      when Cond_Val_In | Cond_Val_Not_In =>
         Set_Arg    : Unbounded_String;
         Value_Set  : String_Sets.Set;
      when Cond_And | Cond_Or =>
         Left, Right : Condition_Access;
      when Cond_Not =>
         Inner : Condition_Access;
      when Cond_True | Cond_False =>
         null;
   end case;
end record;

-- === EFFETS (Langage L_E) ===

type Effect_Kind is
  (Eff_Require,         -- require({a1,...,an}) - tous requis
   Eff_Require_Any,     -- require_any({a1,...,an}) - au moins un
   Eff_Forbid,          -- forbid({a1,...,an}) - tous interdits
   Eff_Forbid_Any,      -- forbid_any - au moins un interdit (équiv. at_most n-1)
   Eff_And);            -- e1 ∧ e2

type Effect;
type Effect_Access is access all Effect;

type Effect (Kind : Effect_Kind) is record
   case Kind is
      when Eff_Require | Eff_Require_Any | Eff_Forbid | Eff_Forbid_Any =>
         Targets : String_Vectors.Vector;
      when Eff_And =>
         Left_Eff, Right_Eff : Effect_Access;
   end case;
end record;

-- === RÈGLES ===

type Constraint_Rule is record
   Id        : Unbounded_String;
   Condition : Condition_Access;  -- null équivaut à ⊤
   Effect    : Effect_Access;
   Message   : Unbounded_String;  -- Message d'erreur personnalisé
   Severity  : Severity_Level := Error;  -- Error ou Warning (Q5 de la spec)
end record;

```

**Évaluation (sémantique dénotationnelle)** :

```ada
function Evaluate (C : Condition_Access; Ctx : Evaluation_Context) return Boolean is
begin
   if C = null then return True; end if;  -- ⊤
   
   case C.Kind is
      when Cond_True => return True;
      when Cond_False => return False;
      when Cond_Present => return Ctx.Is_Present (C.Arg_Name);
      when Cond_Absent => return not Ctx.Is_Present (C.Arg_Name);
      when Cond_Val_Eq => 
         return Ctx.Is_Present (C.Cmp_Arg) 
                and then Ctx.Get_Value (C.Cmp_Arg) = C.Cmp_Value;
      when Cond_And => 
         return Evaluate (C.Left, Ctx) and then Evaluate (C.Right, Ctx);
      when Cond_Or => 
         return Evaluate (C.Left, Ctx) or else Evaluate (C.Right, Ctx);
      when Cond_Not => 
         return not Evaluate (C.Inner, Ctx);
      -- ... autres cas
   end case;
end Evaluate;

```

**Avantages** :

* Fidèle à la spécification formelle (isomorphisme direct)
* Permet l'introspection (génération d'aide, détection de contradictions)
* Extensible (ajouter un nouveau noeud AST)

**Inconvénients** :

* Syntaxe verbeuse pour construire l'AST
* Allocation dynamique (accès)

---

## Idée 2 : DSL embarqué avec opérateurs Ada

Cette approche utilise les surcharges d'opérateurs Ada pour créer un mini-DSL :

```ada
-- === CONSTRUCTEURS DE CONDITIONS ===

function Present (Name : String) return Condition;
function Absent (Name : String) return Condition;
function Val (Name : String) return Value_Ref;  -- Pour chaînage

function "=" (Left : Value_Ref; Right : String) return Condition;   -- val(a) = v
function "/=" (Left : Value_Ref; Right : String) return Condition;  -- val(a) ≠ v
function "<" (Left : Value_Ref; Right : String) return Condition;   -- val(a) < n
-- etc.

function In_Set (V : Value_Ref; S : String_Array) return Condition;

-- Composition avec opérateurs
function "and" (Left, Right : Condition) return Condition;
function "or" (Left, Right : Condition) return Condition;
function "not" (C : Condition) return Condition;

-- === CONSTRUCTEURS D'EFFETS ===

function Require (Args : String_Array) return Effect;
function Require (Arg : String) return Effect;  -- Cas unitaire
function Require_Any (Args : String_Array) return Effect;
function Forbid (Args : String_Array) return Effect;

function "and" (Left, Right : Effect) return Effect;  -- Composition d'effets

-- === CONSTRUCTEUR DE RÈGLES ===

type Rule_Builder is tagged private;

function When_True return Rule_Builder;  -- Condition ⊤
function When (C : Condition) return Rule_Builder;

function Then_Effect (B : Rule_Builder; E : Effect) return Constraint_Rule;
-- Ou avec opérateur :
function "=>" (B : Rule_Builder; E : Effect) return Constraint_Rule;

function With_Message (R : Constraint_Rule; Msg : String) return Constraint_Rule;
function With_Id (R : Constraint_Rule; Id : String) return Constraint_Rule;

```

**Usage** :

```ada
-- Exclusion mutuelle verbose/quiet
Registry.Add 
  (When (Present ("verbose") and Present ("quiet"))
   => Forbid ("verbose")  -- Ou juste lever une erreur
   .With_Message ("Cannot use both --verbose and --quiet"));

-- Authentification basic
Registry.Add
  (When (Val ("auth-method") = "basic")
   => Require (("username", "password"))
   .With_Message ("Basic authentication requires credentials"));

-- Condition complexe
Registry.Add
  (When (Present ("compress") and (Val ("level") > "5" or Present ("fast")))
   => Require ("output-file")
   .With_Message ("High compression requires output file"));

-- Patterns communs en une ligne
Registry.Add (Mutually_Exclusive ("verbose", "quiet"));  -- Helper
Registry.Add (Co_Occurring ("encrypt", "sign", "key-file"));

```

**Implémentation des helpers** :

```ada
function Mutually_Exclusive (Args : String_Array) return Constraint_Rule is
   -- Génère : present(a1) ∧ present(a2) => ⊥ pour chaque paire
   -- Ou utilise un effet spécial At_Most_One
begin
   return When (At_Least_Two_Present (Args))
          => Fail
          .With_Message ("Only one of " & Join (Args, ", ") & " can be specified");
end Mutually_Exclusive;

function Co_Occurring (Args : String_Array) return Constraint_Rule is
begin
   -- Si au moins un présent, alors tous requis
   return When (Any_Present (Args))
          => Require (Args)
          .With_Message ("Options " & Join (Args, ", ") & " must be used together");
end Co_Occurring;

```

**Avantages** :

* Syntaxe très lisible et proche de la notation mathématique
* Utilise les fonctionnalités Ada (surcharge d'opérateurs)
* Les patterns courants sont faciles à écrire

**Inconvénients** :

* La surcharge de "=" peut être ambiguë
* Nécessite des parenthèses pour la précédence

---

## Idée 3 : Approche basée sur les prédicats (fonctionnelle)

Cette approche utilise des fonctions de prédicat directement :

```ada
type Predicate is access function (Ctx : Evaluation_Context) return Boolean;
type Validator is access function (Ctx : Evaluation_Context) return Validation_Result;

-- === CONSTRUCTEURS DE PRÉDICATS ===

function Is_Present (Name : String) return Predicate;
function Is_Absent (Name : String) return Predicate;
function Has_Value (Name : String; Value : String) return Predicate;
function Value_In (Name : String; Values : String_Array) return Predicate;

-- Combinateurs
function "and" (Left, Right : Predicate) return Predicate;
function "or" (Left, Right : Predicate) return Predicate;
function "not" (P : Predicate) return Predicate;

function All_Present (Names : String_Array) return Predicate;
function Any_Present (Names : String_Array) return Predicate;
function None_Present (Names : String_Array) return Predicate;
function Count_Present (Names : String_Array; Op : Comparison; N : Natural) return Predicate;

-- === CONSTRUCTION DE RÈGLES ===

function Implies (Condition : Predicate; Requirement : Predicate) return Validator;
-- Sémantique : condition = false OR requirement = true

function When_Then_Else 
  (Condition : Predicate; 
   Then_Part : Validator; 
   Else_Part : Validator := Always_Valid) return Validator;

-- === REGISTRE ===

type Constraint_Registry is tagged limited private;

procedure Add_Validator 
  (R : in out Constraint_Registry; 
   V : Validator; 
   Message : String := "";
   Id : String := "");

function Validate_All 
  (R : Constraint_Registry; 
   Ctx : Evaluation_Context) return Aggregate_Result;

```

**Usage** :

```ada
-- Exclusion mutuelle
Registry.Add_Validator
  (Implies 
     (Is_Present ("verbose"), 
      Is_Absent ("quiet")),
   Message => "--verbose and --quiet are mutually exclusive");

-- Ou avec le combinateur Count_Present
Registry.Add_Validator
  (Implies
     (Always_True,  -- Toujours vérifier
      Count_Present (("verbose", "quiet"), At_Most, 1)),
   Message => "--verbose and --quiet are mutually exclusive");

-- Authentification
Registry.Add_Validator
  (Implies
     (Has_Value ("auth-method", "basic"),
      All_Present (("username", "password"))),
   Message => "Basic auth requires username and password");

```

**Avantages** :

* Très flexible et composable
* Pas d'AST explicite à maintenir
* Les prédicats sont des first-class values

**Inconvénients** :

* Pas d'introspection possible (les fonctions sont opaques)
* Plus difficile de générer de l'aide automatique

---

## Idée 4 : Système déclaratif avec records discriminants

Cette approche privilégie la simplicité et utilise des records discriminants pour représenter toutes les contraintes de manière uniforme :

```ada
-- === TYPE UNIFIÉ DE CONTRAINTE ===

type Constraint_Pattern is
  (-- Patterns de groupe
   Pattern_Mutually_Exclusive,  -- Au plus un présent
   Pattern_At_Least_One,        -- Au moins un présent
   Pattern_Exactly_One,         -- Exactement un présent
   Pattern_Co_Occurring,        -- Tous ou aucun
   Pattern_At_Most_N,           -- Au plus N présents
   Pattern_At_Least_N,          -- Au moins N présents
   -- Patterns de dépendance
   Pattern_Requires,            -- A présent => B présent
   Pattern_Conflicts,           -- A présent => B absent
   Pattern_Requires_If_Value,   -- A = v => B présent
   Pattern_Conflicts_If_Value,  -- A = v => B absent
   -- Pattern générique
   Pattern_Custom);             -- Validateur personnalisé

type Constraint_Def (Pattern : Constraint_Pattern) is record
   Id      : Unbounded_String;
   Message : Unbounded_String;
   
   case Pattern is
      when Pattern_Mutually_Exclusive | Pattern_At_Least_One | 
           Pattern_Exactly_One | Pattern_Co_Occurring =>
         Group_Members : String_Vectors.Vector;
         
      when Pattern_At_Most_N | Pattern_At_Least_N =>
         Counted_Members : String_Vectors.Vector;
         Count_Bound     : Natural;
         
      when Pattern_Requires | Pattern_Conflicts =>
         Source : Unbounded_String;
         Target : Unbounded_String;
         
      when Pattern_Requires_If_Value | Pattern_Conflicts_If_Value =>
         Cond_Arg     : Unbounded_String;
         Cond_Value   : Unbounded_String;
         Cond_Targets : String_Vectors.Vector;
         
      when Pattern_Custom =>
         Custom_Validator : Custom_Validator_Access;
   end case;
end record;

-- === REGISTRE AVEC CAPACITÉ DYNAMIQUE ===

type Constraint_Registry is tagged limited private;

procedure Add (R : in out Constraint_Registry; C : Constraint_Def);

-- Helpers pour les patterns courants
procedure Add_Mutually_Exclusive 
  (R : in out Constraint_Registry; Args : String_Array; Message : String := "");
procedure Add_Requires
  (R : in out Constraint_Registry; Source, Target : String; Message : String := "");
-- etc.

```

**Avantages** :

* Structure de données claire et efficace
* Pas d'allocation dynamique pour les patterns courants
* Facilite l'introspection et la sérialisation
* Compatible avec la génération d'aide

**Inconvénients** :

* Moins flexible pour les conditions complexes
* Le Pattern\_Custom est une "trappe de secours"

---

## Idée 5 : Approche hybride (recommandée)

Combiner les meilleures idées : un AST léger pour l'expressivité, avec des helpers ergonomiques et un système de patterns optimisés pour les cas courants.

```ada
-- === NOYAU : AST LÉGER ===

-- Conditions (représentation compacte)
type Condition is private;

-- Constructeurs atomiques
function Present (Name : String) return Condition;
function Absent (Name : String) return Condition;
function Equals (Name : String; Value : String) return Condition;
function Not_Equals (Name : String; Value : String) return Condition;
function In_Set (Name : String; Values : String_Array) return Condition;
function Less_Than (Name : String; Value : String) return Condition;
function Greater_Than (Name : String; Value : String) return Condition;
-- ... autres comparaisons

-- Combinateurs
function "and" (Left, Right : Condition) return Condition;
function "or" (Left, Right : Condition) return Condition;
function "not" (C : Condition) return Condition;
function Always return Condition;  -- ⊤
function Never return Condition;   -- ⊥

-- Helpers fréquents
function Any_Present (Args : String_Array) return Condition;
function All_Present (Args : String_Array) return Condition;
function None_Present (Args : String_Array) return Condition;

-- Effets
type Effect is private;

function Must_Have (Args : String_Array) return Effect;      -- Tous requis
function Must_Have_One (Args : String_Array) return Effect;  -- Au moins un
function Must_Not_Have (Args : String_Array) return Effect;  -- Tous interdits
function Fail return Effect;  -- Violation inconditionnelle

function "and" (Left, Right : Effect) return Effect;

-- === RÈGLES ===

type Constraint_Rule is tagged private;

function Rule 
  (Condition : Condition; 
   Effect    : Effect;
   Message   : String := "") return Constraint_Rule;

function Rule 
  (Effect  : Effect;  -- Condition implicite = Always
   Message : String := "") return Constraint_Rule;

-- Fluent API pour personnalisation
function With_Id (R : Constraint_Rule; Id : String) return Constraint_Rule;
function With_Message (R : Constraint_Rule; Msg : String) return Constraint_Rule;
function As_Warning (R : Constraint_Rule) return Constraint_Rule;

-- === PATTERNS PRÉDÉFINIS (optimisés) ===

function Mutually_Exclusive (Args : String_Array) return Constraint_Rule;
function At_Least_One (Args : String_Array) return Constraint_Rule;
function Exactly_One (Args : String_Array) return Constraint_Rule;
function Co_Occurring (Args : String_Array) return Constraint_Rule;

function Requires (Source : String; Target : String) return Constraint_Rule;
function Requires (Source : String; Targets : String_Array) return Constraint_Rule;
function Conflicts (Arg1 : String; Arg2 : String) return Constraint_Rule;

function When_Value_Requires 
  (Arg : String; Value : String; Requires : String_Array) return Constraint_Rule;
function When_Value_Forbids
  (Arg : String; Value : String; Forbids : String_Array) return Constraint_Rule;

-- === REGISTRE ===

type Constraint_System is tagged limited private;

procedure Add (Sys : in out Constraint_System; R : Constraint_Rule);
procedure Add (Sys : in out Constraint_System; Rules : Constraint_Rule_Array);

-- Validation
function Validate 
  (Sys : Constraint_System;
   Ctx : Evaluation_Context) return Validation_Result;

-- Introspection (pour génération d'aide)
function Get_Rules (Sys : Constraint_System) return Constraint_Rule_Array;
function Get_Related_Args (Sys : Constraint_System; Arg : String) return String_Array;
function Explain_Rule (R : Constraint_Rule) return String;

```

**Exemples d'usage** :

```ada
Constraints : Constraint_System;

-- Cas simples avec helpers
Constraints.Add (Mutually_Exclusive (("verbose", "quiet")));
Constraints.Add (At_Least_One (("input-file", "stdin")));
Constraints.Add (Co_Occurring (("encrypt", "key-file")));
Constraints.Add (Requires ("compress", "output"));

-- Avec valeurs
Constraints.Add (When_Value_Requires ("auth", "basic", ("username", "password")));
Constraints.Add (When_Value_Forbids ("mode", "readonly", ("write", "delete")));

-- Cas complexes avec DSL
Constraints.Add 
  (Rule (Condition => Present ("age") and Less_Than ("age", "18") 
                     and Present ("alcohol"),
         Effect    => Fail,
         Message   => "Must be 18+ to purchase alcohol"));

Constraints.Add
  (Rule (Condition => Equals ("format", "json") and Present ("pretty"),
         Effect    => Must_Not_Have (("compact", "minify")),
         Message   => "Pretty JSON is incompatible with compact/minify"));

-- Composition d'effets
Constraints.Add
  (Rule (Condition => Present ("production"),
         Effect    => Must_Have (("config-file",)) 
                      and Must_Not_Have (("debug", "verbose")),
         Message   => "Production mode requires config and forbids debug"));

```

---

## Comparaison des approches

| Critère              | Idée 1 (AST) | Idée 2 (DSL) | Idée 3 (Prédicats) | Idée 4 (Patterns) | Idée 5 (Hybride) |
| -------------------- | ------------ | ------------ | ------------------ | ----------------- | ---------------- |
| **Expressivité**     | ★★★★★        | ★★★★☆        | ★★★★★              | ★★★☆☆             | ★★★★★            |
| **Ergonomie**        | ★★☆☆☆        | ★★★★☆        | ★★★☆☆              | ★★★★☆             | ★★★★★            |
| **Introspection**    | ★★★★★        | ★★★★☆        | ★☆☆☆☆              | ★★★★★             | ★★★★☆            |
| **Performance**      | ★★★☆☆        | ★★★☆☆        | ★★★★☆              | ★★★★★             | ★★★★☆            |
| **Simplicité impl.** | ★★★☆☆        | ★★★☆☆        | ★★★★☆              | ★★★★★             | ★★★☆☆            |

---

## Ma recommandation

Je recommande l'**Idée 5 (hybride)** car elle offre :

1. **Simplicité pour les cas courants** : Mutually\_Exclusive, Requires, etc.
2. **Expressivité pour les cas complexes** : Combinaison AND/OR/NOT
3. **Introspection possible** : Génération d'aide, détection de contradictions
4. **API cohérente** : Un seul point d'entrée (Add)
5. **Évolutivité** : Facile d'ajouter de nouveaux patterns
