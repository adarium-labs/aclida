-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations - Enumeration Type Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Generic package for creating type-safe enumeration CLI arguments with
--  automatic string-to-enum conversion.
--
--  @description
--  This package provides a boilerplate-free API for creating enumeration
--  arguments/options with automatic string-to-enum conversion. Given a user-
--  defined enumeration type (e.g., `type Log_Level is (Debug, Info, Warning,
--  Error)`), this package:
--
--  - Converts string input to enumeration values (case-insensitive)
--  - Supports optional type-level and instance-level custom validators
--  - Stores multiple values using SPARK-compatible unbounded vectors
--  - Returns Argument_Access for polymorphic command registration
--
--  Usage Example:
--  --------------
--     type Log_Level is (Debug, Info, Warning, Error);
--
--     package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations
--       (T => Log_Level);
--
--     Level_Option : Argument_Access := Log_Args.Create_Option
--       (Long_Name   => To_String_Type ("log-level"),
--        Short_Name  => 'l',
--        Description => To_String_Type ("Logging verbosity level"),
--        Default     => Info);
--
--  Requirements Coverage:
--    - FUNC-VAL-001: Type-based validation (enumeration validation) @relation(FUNC-VAL-001)
--    - FUNC-VAL-002: Custom validators (type-level and instance-level) @relation(FUNC-VAL-002)
--    - FUNC-VAL-010: Typed constraint API (Constraint_Builder for Enumeration types) @relation(FUNC-VAL-010)
--
--  @see Aclida.CLI.Types for architecture overview
--  @see Aclida.CLI.Arguments for polymorphic argument types

with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;
with String_Types; use String_Types;

generic
   --  The enumeration type provided by the user.
   type T is (<>);
package Aclida.CLI.Types.Constrained.Enumerations is

   ---------------------------------------------------------------------------
   --  Re-exports for convenience
   ---------------------------------------------------------------------------

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Value Vector Type
   ---------------------------------------------------------------------------

   package Value_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => T);

   subtype Value_Vector is Value_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Parse Result Type
   ---------------------------------------------------------------------------

   package Enum_Parse_Results is new Parse_Results (Value_Type => T);
   subtype Parse_Result is Enum_Parse_Results.Result;

   ---------------------------------------------------------------------------
   --  Validator Types
   ---------------------------------------------------------------------------

   --  Type-level validator applied to all values of this type.
   type Type_Validator_Access is access function (Value : T) return Validation_Result;

   --  Instance-level validator function type.
   type Validator_Function is access function (Value : T) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Enum Argument Type (extends Argument)
   ---------------------------------------------------------------------------

   type Enum_Argument is new Aclida.CLI.Arguments.Argument with private;
   type Enum_Argument_Access is access all Enum_Argument'Class;

   ---------------------------------------------------------------------------
   --  Enum Option Type (extends Option)
   ---------------------------------------------------------------------------

   type Enum_Option is new Aclida.CLI.Arguments.Option with private;
   type Enum_Option_Access is access all Enum_Option'Class;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation (returning polymorphic Argument_Access)
   ---------------------------------------------------------------------------

   --  Creates an enumeration argument (positional) with no default value and
   --  full metadata coverage.
   function Create_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False) return Argument_Access;

   --  Creates an enumeration argument with a single default value and full
   --  metadata coverage.
   function Create_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access;

   --  Creates an enumeration argument with a default value collection and full
   --  metadata coverage.
   function Create_Argument
     (Name                : String_Type;
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Required_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access;

   --  Creates an enumeration option (named) with no default value and full
   --  metadata coverage.
   function Create_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False) return Argument_Access
   with Pre => Length (Long_Name) > 0 or else Short_Name /= Character'Val (0);

   --  Creates an enumeration option with a single default value and full
   --  metadata coverage.
   function Create_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Default             : T) return Argument_Access
   with Pre => Length (Long_Name) > 0 or else Short_Name /= Character'Val (0);

   --  Creates an enumeration option with a default value collection and full
   --  metadata coverage.
   function Create_Option
     (Long_Name           : String_Type := Empty_String;
      Short_Name          : Character_Type := Character'Val (0);
      Description         : String_Type := Empty_String;
      Arity_In            : Aclida.CLI.Arity.Arity := Aclida.CLI.Arguments.Optional_Single_Arity;
      Is_Deprecated       : Boolean := False;
      Deprecation_Message : String_Type := Empty_String;
      Group_ID            : String_Type := Empty_String;
      Category            : String_Type := Empty_String;
      Hidden              : Boolean := False;
      Inheritable         : Boolean := True;
      Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
      Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
      Env_Name            : String_Type := Empty_String;
      Env_Is_Explicit     : Boolean := False;
      Sensitive           : Boolean := False;
      Allow_Empty_Env     : Boolean := False;
      Defaults            : Value_Vector) return Argument_Access
   with Pre => Length (Long_Name) > 0 or else Short_Name /= Character'Val (0);

   ---------------------------------------------------------------------------
   --  Typed Value Access (for Argument_Access holding our types)
   ---------------------------------------------------------------------------

   --  Returns True if the argument has at least one typed value.
   function Has_Value (Arg : Argument_Access) return Boolean;

   --  Returns the number of typed values stored.
   function Value_Count (Arg : Argument_Access) return Natural;

   --  Gets the first (or only) typed value.
   function Get_Value (Arg : Argument_Access) return T
   with Pre => Has_Value (Arg);

   --  Gets all typed values as a vector.
   function Get_Values (Arg : Argument_Access) return Value_Vector;

   --  Gets a specific typed value by index (1-based).
   function Get_Value_At (Arg : Argument_Access; Index : Positive) return T
   with Pre => Index <= Value_Count (Arg);

   ---------------------------------------------------------------------------
   --  Validator Registration
   ---------------------------------------------------------------------------

   --  Adds a custom validator to this argument.
   procedure Add_Validator (Arg : Argument_Access; Validator : not null Validator_Function);

   --  Sets the type-level validator.
   procedure Set_Type_Validator (Arg : Argument_Access; Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Enumeration Representation Configuration
   ---------------------------------------------------------------------------

   DEFAULT_SEPARATOR : constant Character_Type := '-';

   --  Configures derived enum string representations for this package
   --  instantiation.
   procedure Configure_Representation
     (Prefix    : String_Type := Empty_String;
      Suffix    : String_Type := Empty_String;
      Separator : Character_Type := DEFAULT_SEPARATOR);

   --  Sets an explicit user-facing representation for a single enum value.
   --  Explicit representations override prefix/suffix/separator derivation.
   procedure Set_Value_Representation (Value : T; Representation : String_Type);

   --  Clears the explicit representation for a single enum value.
   procedure Clear_Value_Representation (Value : T);

   --  Resets all representation customization for this package instantiation.
   procedure Reset_Representation_Configuration;

   --  Returns the user-facing representation for an enum value.
   function Representation_Of (Value : T) return String_Type;

   ---------------------------------------------------------------------------
   --  Enumeration Information
   ---------------------------------------------------------------------------

   --  Returns the first enumeration literal.
   function First_Value return T
   is (T'First)
   with Inline;

   --  Returns the last enumeration literal.
   function Last_Value return T
   is (T'Last)
   with Inline;

   --  Returns a comma-separated list of valid enumeration values.
   function Valid_Values_Description return String_Type;

   ---------------------------------------------------------------------------
   --  Type-Safe Rule Helpers
   ---------------------------------------------------------------------------

   --  Returns the enum value as a lowercase string suitable for relationship
   --  rules.
   function Value_String (Value : T) return String;

   ---------------------------------------------------------------------------
   --  NEW: Constraint Builder for Type-Safe Constraints
   ---------------------------------------------------------------------------

   --  Constraint builder for creating type-safe constraint conditions.
   --
   --  For enumerations, this provides Equals and Not_Equals operations.
   --
   --  **Usage Example:**
   --
   --     type Login_Method is (None, Basic, Bearer, OAuth);
   --     package Login_Options is new Enumerations (T => Login_Method);
   --
   --     Method_Option : Argument_Access := Login_Options.Create_Option(...);
   --
   --     --  Create typed constraint
   --     Constraint : Condition_Interface_Ref :=
   --       Login_Options.Constraints(Method_Option).Equals(Basic);
   --
   type Constraint_Builder is tagged private;

   --  Creates a constraint builder for the given option.
   --
   --  @param Option_Instance The option to create constraints for
   --  @return A constraint builder instance
   function Constraints (Option_Instance : Argument_Access) return Constraint_Builder;

   --  Creates an "equals" condition: option = value
   --
   --  @param Self The constraint builder
   --  @param Value The enum value to compare against
   --  @return A polymorphic condition for use in rules
   function Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   --  Creates a "not equals" condition: option /= value
   function Not_Equals
     (Self : Constraint_Builder; Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  NEW: Strongly-Typed Constraint Helpers
   ---------------------------------------------------------------------------

   --  Type aliases for better readability
   subtype Typed_Rule is Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
   subtype Argument_Access_Array is Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   --  When_Value_Requires: If option=value (typed), then targets must be present.
   --
   --  This is a strongly-typed version of the relationship API's When_Value_Requires.
   --  The enum value is type-checked at compile time.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Login_Method_Options.When_Value_Requires(
   --         Method_Option, Basic,
   --         [Username_Flag, Password_Flag]));
   --
   --  @param Option_Instance The enum option to check
   --  @param Value The enum value that triggers the requirement
   --  @param Required_Args Array of argument references that must be present
   --  @return A typed rule ready for Add_Constraint
   function When_Value_Requires
     (Option_Instance : Argument_Access; Value : T; Required_Args : Argument_Access_Array) return Typed_Rule;

   --  When_Value_Forbids: If option=value (typed), then targets must NOT be present.
   --
   --  This is a strongly-typed version of the relationship API's When_Value_Forbids.
   --  The enum value is type-checked at compile time.
   --
   --  **Example:**
   --     Root.Add_Constraint (App,
   --       Access_Mode_Options.When_Value_Forbids(
   --         Mode_Option, Restricted,
   --         [Admin_Flag]));
   --
   --  @param Option_Instance The enum option to check
   --  @param Value The enum value that triggers the restriction
   --  @param Forbidden_Args Array of argument references that must NOT be present
   --  @return A typed rule ready for Add_Constraint
   function When_Value_Forbids
     (Option_Instance : Argument_Access; Value : T; Forbidden_Args : Argument_Access_Array) return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Typed Accessors for Constraint System (Internal Use)
   ---------------------------------------------------------------------------

   --  Returns True if the argument has a typed value (for constraint evaluation).
   --  This is used internally by the constraint system.
   function Has_Typed_Value (Arg : Argument_Access) return Boolean;

   --  Gets the typed value for constraint evaluation.
   --  Raises Constraint_Error if the argument doesn't have a value.
   function Get_Typed_Value (Arg : Argument_Access) return T
   with Pre => Has_Typed_Value (Arg);

private

   --  Maximum number of instance validators
   Max_Validators : constant := 8;

   type Value_Representation_Array is array (T) of String_Type;

   package Validator_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Validator_Function);

   ---------------------------------------------------------------------------
   --  Constraint Builder Private Part
   ---------------------------------------------------------------------------

   --  Constraint builder holds a reference to the option instance
   type Constraint_Builder is tagged record
      Option_Ref : Argument_Access;
   end record;

   ---------------------------------------------------------------------------
   --  Enum_Argument Private Part
   ---------------------------------------------------------------------------

   type Enum_Argument is new Aclida.CLI.Arguments.Argument with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_Vectors.Vector := Validator_Vectors.Empty_Vector;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Enum_Argument) return Boolean;

   overriding
   procedure Add_Value_From_String (Arg : in out Enum_Argument; Value : String_Type);

   overriding
   procedure Reset (Arg : in out Enum_Argument);

   overriding
   procedure Validate (Arg : access Enum_Argument);

   overriding
   function Get_Allowed_Values_Description (Arg : Enum_Argument) return String_Type;

   overriding
   function Get_Default_Value_As_String (Arg : access Enum_Argument) return String_Type;

   ---------------------------------------------------------------------------
   --  Enum_Option Private Part
   ---------------------------------------------------------------------------

   type Enum_Option is new Aclida.CLI.Arguments.Option with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_Vectors.Vector := Validator_Vectors.Empty_Vector;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Enum_Option) return Boolean;

   overriding
   procedure Add_Value_From_String (Arg : in out Enum_Option; Value : String_Type);

   overriding
   procedure Reset (Arg : in out Enum_Option);

   overriding
   procedure Validate (Arg : access Enum_Option);

   overriding
   function Get_Allowed_Values_Description (Arg : Enum_Option) return String_Type;

   overriding
   function Get_Default_Value_As_String (Arg : access Enum_Option) return String_Type;

end Aclida.CLI.Types.Constrained.Enumerations;
