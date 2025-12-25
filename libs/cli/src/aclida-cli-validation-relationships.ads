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
--  This package provides validators for relationships between CLI arguments:
--
--  - **Mutually Exclusive**: Arguments that cannot be used together
--  - **Requires**: Arguments that require other arguments to be present
--  - **Conditional Requirements**: If A is present with value X, then B required
--
--  Usage Example:
--  --------------
--     --  Create relationship validators
--     Rules : Relationship_Set := Create_Set;
--
--     --  Add mutually exclusive options
--     Add_Mutually_Exclusive (Rules, "verbose", "quiet");
--
--     --  Add dependency: --output requires --format
--     Add_Requires (Rules, "output", "format");
--
--     --  Validate after parsing
--     Result : Aggregate_Result := Validate_Relationships (Rules, Context);
--
--  @see Aclida.CLI.Validation for base validation framework

package Aclida.CLI.Validation.Relationships with SPARK_Mode is

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of relationship rules
   Max_Relationships : constant := 32;

   --  Maximum number of arguments in a group
   Max_Group_Size : constant := 8;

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
   --  Relationship Types
   ---------------------------------------------------------------------------

   type Relationship_Kind is
     (Mutually_Exclusive,   --  Only one of the group can be present
      One_Required,         --  At least one of the group must be present
      Requires,             --  If A present, then B must be present
      Conditional_Requires, --  If A=X, then B must be present
      Conflicts_With);      --  If A present, then B must NOT be present

   ---------------------------------------------------------------------------
   --  Argument Name Storage
   ---------------------------------------------------------------------------

   subtype Argument_Name is Ops.Unbounded_String;

   type Argument_Name_Array is array (1 .. Max_Group_Size) of Argument_Name;

   type Argument_Group is record
      Names : Argument_Name_Array;
      Count : Natural := 0;
   end record;

   ---------------------------------------------------------------------------
   --  Relationship Rule
   ---------------------------------------------------------------------------

   type Relationship_Rule is record
      Kind           : Relationship_Kind := Mutually_Exclusive;
      Source         : Argument_Name;      --  The "if" argument
      Source_Value   : Argument_Name;      --  Value for conditional (optional)
      Target_Group   : Argument_Group;     --  Target argument(s)
      Error_Message  : Argument_Name;      --  Custom error (optional)
   end record;

   ---------------------------------------------------------------------------
   --  Relationship Set
   ---------------------------------------------------------------------------

   type Rule_Array is array (1 .. Max_Relationships) of Relationship_Rule;

   type Relationship_Set is record
      Rules      : Rule_Array;
      Rule_Count : Natural := 0;
   end record;

   --  Creates an empty relationship set
   function Create_Set return Relationship_Set;

   ---------------------------------------------------------------------------
   --  Adding Relationship Rules
   ---------------------------------------------------------------------------

   --  Adds a mutually exclusive group (only one can be present)
   procedure Add_Mutually_Exclusive
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String);

   --  Adds a mutually exclusive group of three
   procedure Add_Mutually_Exclusive
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String;
      Name3 : String);

   --  Adds a "one required" group (at least one must be present)
   procedure Add_One_Required
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String);

   --  Adds a "one required" group of three
   procedure Add_One_Required
     (Set   : in out Relationship_Set;
      Name1 : String;
      Name2 : String;
      Name3 : String);

   --  Adds a requires relationship (if Source present, Target must be too)
   procedure Add_Requires
     (Set    : in out Relationship_Set;
      Source : String;
      Target : String);

   --  Adds a requires relationship with multiple targets
   procedure Add_Requires
     (Set     : in out Relationship_Set;
      Source  : String;
      Target1 : String;
      Target2 : String);

   --  Adds a conditional requires (if Source=Value, Target required)
   procedure Add_Conditional_Requires
     (Set          : in out Relationship_Set;
      Source       : String;
      Source_Value : String;
      Target       : String);

   --  Adds a conflicts relationship (if Source present, Target must NOT be)
   procedure Add_Conflicts
     (Set    : in out Relationship_Set;
      Source : String;
      Target : String);

   --  Adds a custom error message to the last added rule
   procedure Set_Error_Message
     (Set     : in out Relationship_Set;
      Message : String);

   ---------------------------------------------------------------------------
   --  Relationship Validation
   ---------------------------------------------------------------------------

   --  Validates all relationship rules
   function Validate_Relationships
     (Set          : Relationship_Set;
      Is_Present   : not null Argument_Present_Function;
      Get_Value    : Argument_Value_Function := null)
     return Aggregate_Result;

   --  Returns the number of rules in the set
   function Rule_Count (Set : Relationship_Set) return Natural;

end Aclida.CLI.Validation.Relationships;
