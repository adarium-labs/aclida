-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Relationships - Inter-Argument Validation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Relationship validators for inter-argument dependencies and conflicts.
--
--  @description
--  This package provides validators for relationships between CLI arguments,
--  organized into two categories:
--
--  **Groups** - Collections of arguments with group-level constraints:
--  - **Mutually Exclusive**: Only one of the group can be present
--  - **One Required**: At least one of the group must be present
--  - **Co-Occurring**: All or none of the group must be present
--
--  **Rules** - Pairwise relationships between individual arguments:
--  - **Requires**: If A present, then B must be present
--  - **Conflicts**: If A present, then B must NOT be present (bidirectional)
--  - **Requires_If**: If A=X, then B must be present
--
--  Usage Example:
--  --------------
--     --  Create relationship registry
--     Registry : Relationship_Registry := Create_Registry;
--
--     --  Add mutually exclusive group
--     Add_Mutually_Exclusive (Registry, "verbose", "quiet");
--
--     --  Add co-occurring group (all or none)
--     Add_Co_Occurring (Registry, "user", "password");
--
--     --  Add dependency rule: --output requires --format
--     Add_Requires (Registry, "output", "format");
--
--     --  Add conditional rule: --compress=gzip requires --output
--     Add_Requires_If (Registry, "compress", "gzip", "output");
--
--     --  Validate after parsing
--     Result : Aggregate_Result := Validate_Relationships (Registry, Context);
--
--  @see Aclida.CLI.Validation for base validation framework

package Aclida.CLI.Validation.Relationships with SPARK_Mode is

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of groups
   Max_Groups : constant := 16;

   --  Maximum number of arguments in a group
   Max_Args_Per_Group : constant := 8;

   --  Maximum number of relationship rules
   Max_Rules : constant := 32;

   --  Maximum number of extended rules (Requires_If_All, Conflicts_If)
   Max_Extended_Rules : constant := 16;

   --  Maximum number of custom validators
   Max_Custom_Validators : constant := 8;

   ---------------------------------------------------------------------------
   --  Argument Presence Checking
   ---------------------------------------------------------------------------

   --  Function type to check if an argument is present
   type Argument_Present_Function is
     access function (Name : String) return Boolean;

   --  Function type to get an argument's value (for conditional checks)
   type Argument_Value_Function is
     access function (Name : String) return String;

   ---------------------------------------------------------------------------
   --  Group Types (Collection-based constraints)
   ---------------------------------------------------------------------------

   --  Kind of group constraint
   type Group_Kind is
     (Mutually_Exclusive,  --  Only one of the group can be present
      One_Required,        --  At least one of the group must be present
      Co_Occurring);       --  All or none of the group must be present

   --  Group identifier (auto-generated)
   subtype Group_Id is Positive;

   --  Argument name storage
   subtype Argument_Name is Ops.Unbounded_String;

   type Argument_Name_Array is array (1 .. Max_Args_Per_Group) of Argument_Name;

   --  A group of arguments with a constraint
   type Argument_Group is record
      Id            : Group_Id := 1;
      Kind          : Group_Kind := Mutually_Exclusive;
      Args          : Argument_Name_Array;
      Arg_Count     : Natural := 0;
      Error_Message : Argument_Name;  --  Custom error (optional)
   end record;

   ---------------------------------------------------------------------------
   --  Rule Types (Pairwise relationships)
   ---------------------------------------------------------------------------

   --  Kind of pairwise relationship
   type Relationship_Kind is
     (Requires,     --  If A present, then B must be present
      Conflicts,    --  If A present, then B must NOT be present (bidirectional)
      Requires_If); --  If A=X, then B must be present

   --  A pairwise relationship between arguments
   type Relationship_Rule is record
      Kind          : Relationship_Kind := Requires;
      Source        : Argument_Name;       --  The "if" argument
      Source_Value  : Argument_Name;       --  Value for Requires_If (optional)
      Target        : Argument_Name;       --  The target argument
      Error_Message : Argument_Name;       --  Custom error (optional)
   end record;

   ---------------------------------------------------------------------------
   --  Extended Rule Types (Multi-target conditional rules)
   ---------------------------------------------------------------------------

   --  Kind of extended rule
   type Extended_Rule_Kind is
     (Requires_If_All,  --  If A=X, then all targets must be present
      Conflicts_If);    --  If A=X, then target must NOT be present

   --  Extended rule with multiple targets
   type Extended_Rule is record
      Kind          : Extended_Rule_Kind := Requires_If_All;
      Source        : Argument_Name;       --  The "if" argument
      Source_Value  : Argument_Name;       --  The value to match
      Targets       : Argument_Name_Array; --  Target arguments
      Target_Count  : Natural := 0;        --  Number of targets
      Error_Message : Argument_Name;       --  Custom error (optional)
   end record;

   ---------------------------------------------------------------------------
   --  Custom Validator Types
   ---------------------------------------------------------------------------

   --  Custom validator function type
   --  Receives presence and value callbacks, adds errors to Result
   type Custom_Validator_Function is
     access procedure
       (Is_Present : not null Argument_Present_Function;
        Get_Value  : Argument_Value_Function;
        Result     : in out Aggregate_Result);

   ---------------------------------------------------------------------------
   --  Relationship Registry
   ---------------------------------------------------------------------------

   type Group_Array is array (1 .. Max_Groups) of Argument_Group;
   type Rule_Array is array (1 .. Max_Rules) of Relationship_Rule;
   type Extended_Rule_Array is array (1 .. Max_Extended_Rules) of Extended_Rule;
   type Custom_Validator_Array is
     array (1 .. Max_Custom_Validators) of Custom_Validator_Function;

   --  Central registry holding all groups, rules, extended rules, and validators
   type Relationship_Registry is record
      Groups              : Group_Array;
      Group_Count         : Natural := 0;
      Rules               : Rule_Array;
      Rule_Count          : Natural := 0;
      Extended_Rules      : Extended_Rule_Array;
      Extended_Rule_Count : Natural := 0;
      Custom_Validators   : Custom_Validator_Array;
      Validator_Count     : Natural := 0;
   end record;

   --  Creates an empty relationship registry
   function Create_Registry return Relationship_Registry;

   ---------------------------------------------------------------------------
   --  Group API - Adding Group Constraints
   ---------------------------------------------------------------------------

   --  Adds a mutually exclusive group (only one can be present)
   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String);

   --  Adds a mutually exclusive group of three
   procedure Add_Mutually_Exclusive
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String);

   --  Adds a "one required" group (at least one must be present)
   procedure Add_One_Required
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String);

   --  Adds a "one required" group of three
   procedure Add_One_Required
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String);

   --  Adds a co-occurring group (all or none must be present)
   procedure Add_Co_Occurring
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String);

   --  Adds a co-occurring group of three
   procedure Add_Co_Occurring
     (Registry : in out Relationship_Registry;
      Name1    : String;
      Name2    : String;
      Name3    : String);

   ---------------------------------------------------------------------------
   --  Rule API - Adding Pairwise Relationships
   ---------------------------------------------------------------------------

   --  Adds a requires relationship (if Source present, Target must be too)
   procedure Add_Requires
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String);

   --  Adds a requires relationship with multiple targets
   procedure Add_Requires
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target1  : String;
      Target2  : String);

   --  Adds a conditional requires (if Source=Value, Target required)
   procedure Add_Requires_If
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String);

   --  Adds a conflicts relationship (bidirectional: if either present, other must NOT be)
   procedure Add_Conflicts
     (Registry : in out Relationship_Registry;
      Source   : String;
      Target   : String);

   ---------------------------------------------------------------------------
   --  Extended Rule API - Conditional Multi-Target Rules
   ---------------------------------------------------------------------------

   --  Array of target option names for multi-target rules
   type Target_Array is array (Positive range <>) of Argument_Name;

   --  Helper to create Target_Array from strings
   function To_Targets (S1 : String) return Target_Array;
   function To_Targets (S1, S2 : String) return Target_Array;
   function To_Targets (S1, S2, S3 : String) return Target_Array;
   function To_Targets (S1, S2, S3, S4 : String) return Target_Array;

   --  Adds a conditional requires-all rule (if Source=Value, all targets required)
   --  Example: If --login-method=Basic, require both --username and --password
   --
   --  Usage:
   --    Add_Requires_If_All (Registry, "login-method", "basic",
   --                         To_Targets ("username", "password"));
   procedure Add_Requires_If_All
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Targets      : Target_Array);

   --  Adds a conditional conflicts rule (if Source=Value, target is forbidden)
   --  Example: If --mode=restricted, forbid --admin
   procedure Add_Conflicts_If
     (Registry     : in out Relationship_Registry;
      Source       : String;
      Source_Value : String;
      Target       : String);

   ---------------------------------------------------------------------------
   --  Custom Validator API
   ---------------------------------------------------------------------------

   --  Adds a custom validator function for complex validation logic
   --  The function receives presence/value callbacks and can add any errors.
   --  Example usage:
   --    procedure Age_Rules
   --      (Is_Present : not null Argument_Present_Function;
   --       Get_Value  : Argument_Value_Function;
   --       Result     : in out Aggregate_Result)
   --    is
   --       Age : constant Natural := Natural'Value (Get_Value ("age"));
   --    begin
   --       if Age < 18 and then Is_Present ("nightclub") then
   --          Add_Error (Result, "--nightclub forbidden when age < 18");
   --       end if;
   --    end Age_Rules;
   --
   --    Add_Custom_Validator (Registry, Age_Rules'Access);
   procedure Add_Custom_Validator
     (Registry  : in out Relationship_Registry;
      Validator : Custom_Validator_Function);

   ---------------------------------------------------------------------------
   --  Error Message Customization
   ---------------------------------------------------------------------------

   --  Sets a custom error message for the last added group
   procedure Set_Group_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String);

   --  Sets a custom error message for the last added rule
   procedure Set_Rule_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String);

   --  Sets a custom error message for the last added extended rule
   procedure Set_Extended_Rule_Error_Message
     (Registry : in out Relationship_Registry;
      Message  : String);

   ---------------------------------------------------------------------------
   --  Relationship Validation
   ---------------------------------------------------------------------------

   --  Validates all relationship groups and rules
   function Validate_Relationships
     (Registry   : Relationship_Registry;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
     return Aggregate_Result;

   --  Returns the number of groups in the registry
   function Group_Count (Registry : Relationship_Registry) return Natural;

   --  Returns the number of rules in the registry
   function Rule_Count (Registry : Relationship_Registry) return Natural;

   --  Returns the number of extended rules in the registry
   function Extended_Rule_Count (Registry : Relationship_Registry) return Natural;

   --  Returns the number of custom validators in the registry
   function Validator_Count (Registry : Relationship_Registry) return Natural;

end Aclida.CLI.Validation.Relationships;
