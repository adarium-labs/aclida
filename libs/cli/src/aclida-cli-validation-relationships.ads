-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Relationships - Inter-Argument Validation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Constraint system for expressing relationships between CLI arguments.
--
--  @description
--  This package implements a hybrid constraint system based on formal
--  specification (see existing/argument-constraints-feature/ directory).
--  It combines:
--  - **Expressive AST**: Compositional conditions and effects (AND/OR/NOT)
--  - **Ergonomic helpers**: Functions for common patterns
--  - **Type-safe API**: Compile-time guarantees where possible
--
--  The system supports:
--  - Presence constraints (present/absent)
--  - Value constraints (equals, in set, comparisons)
--  - Logical composition (and, or, not)
--  - Effects (require, forbid, fail)
--  - Pattern helpers (Mutually_Exclusive, Requires, Co_Occurring, etc.)
--
--  == Architecture ==
--
--  The constraint language consists of three layers:
--
--  1. **Conditions** (L_C): Boolean expressions over argument state
--     - Atomic: Present, Absent, Equals, In_Set, Less_Than, etc.
--     - Composite: And, Or, Not
--
--  2. **Effects** (L_E): Required actions when condition is true
--     - Must_Have: All specified arguments required
--     - Must_Have_One: At least one required
--     - Must_Not_Have: All specified arguments forbidden
--     - Fail: Unconditional violation
--
--  3. **Rules**: Condition → Effect mappings
--     - Semantics: If condition holds, effect must be satisfied
--
--  == Usage Examples ==
--
--     use Aclida.CLI.Validation.Relationships;
--
--     Constraints : Constraint_System;
--
--     --  Simple patterns with helpers
--     Add (Constraints, Mutually_Exclusive (("verbose", "quiet")));
--     Add (Constraints, Requires ("compress", "output"));
--     Add (Constraints, Co_Occurring (("username", "password")));
--
--     --  Value-based constraints
--     Add (Constraints,
--       When_Value_Requires ("auth", "basic", ("username", "password")));
--
--     --  Complex conditions using DSL
--     Add (Constraints,
--       Rule (Condition => Present ("age") and Less_Than ("age", "18"),
--             Effect    => Must_Not_Have (("alcohol",)),
--             Message   => "Must be 18+ for alcohol"));
--
--     --  Validate
--     Result : constant Aggregate_Result :=
--       Validate (Constraints, Is_Present'Access, Get_Value'Access);

package Aclida.CLI.Validation.Relationships with SPARK_Mode is

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of constraint rules
   Max_Rules : constant := 64;

   --  Maximum number of arguments in a constraint
   Max_Args_Per_Constraint : constant := 8;

   ---------------------------------------------------------------------------
   --  Evaluation Context Functions
   ---------------------------------------------------------------------------

   --  Checks if an argument is present in the parsed command line
   type Argument_Present_Function is
     access function (Name : String) return Boolean;

   --  Gets the value of an argument (returns "" if not present)
   type Argument_Value_Function is
     access function (Name : String) return String;

   ---------------------------------------------------------------------------
   --  Condition Language (L_C)
   ---------------------------------------------------------------------------

   --  Opaque type representing a condition (boolean expression)
   type Condition is private;

   --  === Atomic Conditions ===

   --  present(arg): True if argument was provided
   function Present (Name : String) return Condition;

   --  absent(arg): True if argument was NOT provided
   function Absent (Name : String) return Condition;

   --  val(arg) = value: True if argument equals value
   function Equals (Name : String; Value : String) return Condition;

   --  val(arg) ≠ value: True if argument does not equal value
   function Not_Equals (Name : String; Value : String) return Condition;

   --  val(arg) ∈ {values}: True if argument is in set
   type String_Array is array (Positive range <>) of Ops.Unbounded_String;

   function In_Set (Name : String; Values : String_Array) return Condition;

   --  val(arg) < value: True if argument is less than value
   function Less_Than (Name : String; Value : String) return Condition;

   --  val(arg) ≤ value: True if argument is less than or equal to value
   function Less_Or_Equal (Name : String; Value : String) return Condition;

   --  val(arg) > value: True if argument is greater than value
   function Greater_Than (Name : String; Value : String) return Condition;

   --  val(arg) ≥ value: True if argument is greater than or equal to value
   function Greater_Or_Equal (Name : String; Value : String) return Condition;

   --  === Composite Conditions ===

   --  c1 ∧ c2: True if both conditions are true
   function "and" (Left, Right : Condition) return Condition;

   --  c1 ∨ c2: True if either condition is true
   function "or" (Left, Right : Condition) return Condition;

   --  ¬c: True if condition is false
   function "not" (C : Condition) return Condition;

   --  === Special Conditions ===

   --  ⊤: Always true
   function Always return Condition;

   --  ⊥: Always false (immediate violation)
   function Never return Condition;

   --  === Helper Conditions ===

   --  True if ANY of the arguments are present
   function Any_Present (Args : String_Array) return Condition;

   --  True if ALL of the arguments are present
   function All_Present (Args : String_Array) return Condition;

   --  True if NONE of the arguments are present
   function None_Present (Args : String_Array) return Condition;

   --  True if EXACTLY N of the arguments are present
   function Exactly_N_Present (Args : String_Array; N : Natural) return Condition;

   --  True if AT LEAST N of the arguments are present
   function At_Least_N_Present (Args : String_Array; N : Natural) return Condition;

   --  True if AT MOST N of the arguments are present
   function At_Most_N_Present (Args : String_Array; N : Natural) return Condition;

   ---------------------------------------------------------------------------
   --  Effect Language (L_E)
   ---------------------------------------------------------------------------

   --  Opaque type representing an effect (requirement)
   type Effect is private;

   --  === Basic Effects ===

   --  require({args}): All specified arguments must be present
   function Must_Have (Args : String_Array) return Effect;

   --  require_any({args}): At least one specified argument must be present
   function Must_Have_One (Args : String_Array) return Effect;

   --  forbid({args}): All specified arguments must NOT be present
   function Must_Not_Have (Args : String_Array) return Effect;

   --  ⊥: Unconditional failure (for implementing mutual exclusion)
   function Fail return Effect;

   --  === Composite Effects ===

   --  e1 ∧ e2: Both effects must be satisfied
   function "and" (Left, Right : Effect) return Effect;

   ---------------------------------------------------------------------------
   --  Constraint Rules
   ---------------------------------------------------------------------------

   --  Opaque type representing a constraint rule
   type Constraint_Rule is private;

   --  Creates a rule: condition → effect
   --  Semantics: If condition evaluates to true, effect must be satisfied
   function Rule
     (Cond    : Condition;
      Eff     : Effect;
      Message : String := "") return Constraint_Rule;

   --  Creates a rule with implicit Always condition
   function Rule
     (Eff     : Effect;
      Message : String := "") return Constraint_Rule;

   --  === Rule Customization (Fluent API) ===

   --  Sets a custom identifier for the rule
   function With_Id (R : Constraint_Rule; Id : String) return Constraint_Rule;

   --  Sets or updates the error message
   function With_Message (R : Constraint_Rule; Msg : String) return Constraint_Rule;

   --  Marks the rule as a warning instead of an error
   function As_Warning (R : Constraint_Rule) return Constraint_Rule;

   ---------------------------------------------------------------------------
   --  Pattern Helpers (Common Constraints)
   ---------------------------------------------------------------------------

   --  === Group Patterns ===

   --  Mutually exclusive: At most one of the arguments can be present
   --  Equivalent to: At_Most_N_Present(args, 1) → success
   function Mutually_Exclusive (Args : String_Array) return Constraint_Rule;

   --  At least one: At least one of the arguments must be present
   --  Equivalent to: Always → Must_Have_One(args)
   function At_Least_One (Args : String_Array) return Constraint_Rule;

   --  Exactly one: Exactly one of the arguments must be present
   --  Equivalent to: Mutually_Exclusive AND At_Least_One
   function Exactly_One (Args : String_Array) return Constraint_Rule;

   --  Co-occurring: All or none of the arguments must be present
   --  Equivalent to: Any_Present(args) → Must_Have(args)
   function Co_Occurring (Args : String_Array) return Constraint_Rule;

   --  === Binary Dependencies ===

   --  Requires: If source is present, target must be present
   --  Equivalent to: Present(source) → Must_Have({target})
   function Requires (Source : String; Target : String) return Constraint_Rule;

   --  Requires (multi-target): If source is present, all targets must be present
   function Requires (Source : String; Targets : String_Array) return Constraint_Rule;

   --  Conflicts: If source is present, target must NOT be present
   --  Equivalent to: Present(source) → Must_Not_Have({target})
   function Conflicts (Arg1 : String; Arg2 : String) return Constraint_Rule;

   --  === Value-Based Dependencies ===

   --  When_Value_Requires: If arg=value, then targets must be present
   --  Equivalent to: Equals(arg, value) → Must_Have(targets)
   function When_Value_Requires
     (Arg     : String;
      Value   : String;
      Targets : String_Array) return Constraint_Rule;

   --  When_Value_Forbids: If arg=value, then targets must NOT be present
   --  Equivalent to: Equals(arg, value) → Must_Not_Have(targets)
   function When_Value_Forbids
     (Arg     : String;
      Value   : String;
      Targets : String_Array) return Constraint_Rule;

   ---------------------------------------------------------------------------
   --  Constraint System
   ---------------------------------------------------------------------------

   --  Container for all constraint rules
   type Constraint_System is tagged private;

   --  Creates an empty constraint system
   function Create return Constraint_System;

   --  Adds a constraint rule to the system
   procedure Add (Sys : in out Constraint_System; R : Constraint_Rule);

   --  Validates all constraints against the current argument state
   --  Returns aggregate result with all violations (if any)
   function Validate
     (Sys        : Constraint_System;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
      return Aggregate_Result;

   --  === Query Functions ===

   --  Returns the number of rules in the system
   function Rule_Count (Sys : Constraint_System) return Natural;

   --  Returns true if the system has no rules
   function Is_Empty (Sys : Constraint_System) return Boolean;

   ---------------------------------------------------------------------------
   --  Backwards Compatibility (Deprecated - Use new API above)
   ---------------------------------------------------------------------------

   --  Legacy type aliases for backwards compatibility
   subtype Relationship_Registry is Constraint_System;
   subtype Target_Array is String_Array;

   --  Legacy function aliases (cannot use renames in SPARK, so we declare functions)
   function Create_Registry return Relationship_Registry;
   function Validate_Relationships
     (Registry   : Relationship_Registry;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
      return Aggregate_Result;

   --  Legacy helper for converting strings to Target_Array
   function To_Targets (S1 : String) return Target_Array;
   function To_Targets (S1, S2 : String) return Target_Array;
   function To_Targets (S1, S2, S3 : String) return Target_Array;
   function To_Targets (S1, S2, S3, S4 : String) return Target_Array;

   --  Legacy procedures using old API style
   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String);

   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String);

   procedure Add_One_Required
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String);

   procedure Add_One_Required
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String);

   procedure Add_Co_Occurring
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String);

   procedure Add_Co_Occurring
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String);

   procedure Add_Requires
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String);

   procedure Add_Requires
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target1  : String;
      Target2  : String);

   procedure Add_Requires_If
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String);

   procedure Add_Conflicts
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String);

   procedure Add_Requires_If_All
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Targets      : Target_Array);

   procedure Add_Conflicts_If
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String);

   type Custom_Validator_Function is
     access procedure
       (Is_Present : not null Argument_Present_Function;
        Get_Value  : Argument_Value_Function;
        Result     : in out Aggregate_Result);

   procedure Add_Custom_Validator
     (Registry  : in out Relationship_Registry;
      Validator : Custom_Validator_Function);

   procedure Set_Group_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String);

   procedure Set_Rule_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String);

   procedure Set_Extended_Rule_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String);

   function Group_Count (Registry : Relationship_Registry) return Natural;
   function Rule_Count_Legacy (Registry : Relationship_Registry) return Natural;
   function Extended_Rule_Count (Registry : Relationship_Registry) return Natural;
   function Validator_Count (Registry : Relationship_Registry) return Natural;

private

   ---------------------------------------------------------------------------
   --  Internal Representation
   ---------------------------------------------------------------------------

   --  Condition kinds (internal AST nodes)
   type Condition_Kind is
     (Cond_Always,           --  ⊤
      Cond_Never,            --  ⊥
      Cond_Present,          --  present(a)
      Cond_Absent,           --  absent(a)
      Cond_Equals,           --  val(a) = v
      Cond_Not_Equals,       --  val(a) ≠ v
      Cond_In_Set,           --  val(a) ∈ S
      Cond_Less_Than,        --  val(a) < v
      Cond_Less_Or_Equal,    --  val(a) ≤ v
      Cond_Greater_Than,     --  val(a) > v
      Cond_Greater_Or_Equal, --  val(a) ≥ v
      Cond_And,              --  c1 ∧ c2
      Cond_Or,               --  c1 ∨ c2
      Cond_Not,              --  ¬c
      Cond_Count_Present);   --  Helper for cardinality checks

   --  Comparison operators for count-based conditions
   type Count_Op is (Eq, Neq, Lt, Le, Gt, Ge);

   --  Forward declaration for recursive structure
   type Condition_Node;
   type Condition_Ref is access Condition_Node;

   --  Internal condition representation
   type Condition_Node (Kind : Condition_Kind) is record
      case Kind is
         when Cond_Always | Cond_Never =>
            null;

         when Cond_Present | Cond_Absent =>
            Arg_Name : Ops.Unbounded_String;

         when Cond_Equals | Cond_Not_Equals | Cond_Less_Than |
              Cond_Less_Or_Equal | Cond_Greater_Than | Cond_Greater_Or_Equal =>
            Cmp_Arg   : Ops.Unbounded_String;
            Cmp_Value : Ops.Unbounded_String;

         when Cond_In_Set =>
            Set_Arg : Ops.Unbounded_String;
            Values  : String_Array (1 .. Max_Args_Per_Constraint);
            Value_Count : Natural;

         when Cond_And | Cond_Or =>
            Left, Right : Condition_Ref;

         when Cond_Not =>
            Inner : Condition_Ref;

         when Cond_Count_Present =>
            Count_Args : String_Array (1 .. Max_Args_Per_Constraint);
            Count_Arg_Count : Natural;
            Op : Count_Op;
            Target_Count : Natural;
      end case;
   end record;

   type Condition is record
      Root : Condition_Ref;
   end record;

   --  Effect kinds (internal AST nodes)
   type Effect_Kind is
     (Eff_Must_Have,      --  require({args})
      Eff_Must_Have_One,  --  require_any({args})
      Eff_Must_Not_Have,  --  forbid({args})
      Eff_Fail,           --  ⊥
      Eff_And);           --  e1 ∧ e2

   --  Forward declaration for recursive structure
   type Effect_Node;
   type Effect_Ref is access Effect_Node;

   --  Internal effect representation
   type Effect_Node (Kind : Effect_Kind) is record
      case Kind is
         when Eff_Fail =>
            null;

         when Eff_Must_Have | Eff_Must_Have_One | Eff_Must_Not_Have =>
            Targets : String_Array (1 .. Max_Args_Per_Constraint);
            Target_Count : Natural;

         when Eff_And =>
            Left_Eff, Right_Eff : Effect_Ref;
      end case;
   end record;

   type Effect is record
      Root : Effect_Ref;
   end record;

   --  Severity level for constraint violations
   type Severity_Level is (Error, Warning);

   --  Internal rule representation
   type Constraint_Rule is record
      Id        : Ops.Unbounded_String;
      Condition : Relationships.Condition;
      Effect    : Relationships.Effect;
      Message   : Ops.Unbounded_String;
      Severity  : Severity_Level := Error;
   end record;

   --  Rule storage
   type Rule_Array is array (1 .. Max_Rules) of Constraint_Rule;

   --  Constraint system implementation
   type Constraint_System is tagged record
      Rules              : Rule_Array;
      Rule_Count         : Natural := 0;
      Custom_Validator   : Custom_Validator_Function := null;
   end record;

end Aclida.CLI.Validation.Relationships;
