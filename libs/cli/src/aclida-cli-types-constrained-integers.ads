-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Integers - Integer Type Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Generic package for creating type-safe integer CLI arguments with
--  automatic range validation.
--
--  @description
--  This package provides a boilerplate-free API for creating integer
--  arguments/options with automatic constraint validation. Given a user-
--  defined integer subtype (e.g., `type Port is range 0 .. 65_535`), this
--  package:
--
--  - Validates parsed values against the type's range constraints
--  - Supports optional type-level and instance-level custom validators
--  - Stores multiple values using SPARK-compatible unbounded vectors
--  - Returns Argument_Access for polymorphic command registration
--
--  Usage Example:
--  --------------
--     type Port_Number is range 0 .. 65_535;
--
--     package Port_Args is new Aclida.CLI.Types.Constrained.Integers
--       (T => Port_Number);
--
--     Port_Option : Argument_Access := Port_Args.Create_Option
--       (Long_Name   => "port",
--        Short_Name  => 'p',
--        Description => "Server port number",
--        Default     => 8080);
--
--     --  After parsing:
--     if Port_Args.Has_Value (Port_Option) then
--        Put_Line ("Port: " & Port_Args.Get_Value (Port_Option)'Image);
--     end if;
--
--  @see Aclida.CLI.Types for architecture overview
--  @see Aclida.CLI.Arguments for polymorphic argument types

with SPARK.Containers.Formal.Unbounded_Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.String_Types; use Aclida.String_Types;

generic
   --  The bounded integer type provided by the user.
   --  Range constraints are automatically used for validation.
   type T is range <>;
package Aclida.CLI.Types.Constrained.Integers is

   ---------------------------------------------------------------------------
   --  Re-exports for convenience
   ---------------------------------------------------------------------------

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Value Vector Type
   ---------------------------------------------------------------------------

   package Value_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors
     (Index_Type   => Positive,
      Element_Type => T);

   subtype Value_Vector is Value_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Parse Result Type
   ---------------------------------------------------------------------------

   package Integer_Parse_Results is new Parse_Results (Value_Type => T);
   subtype Parse_Result is Integer_Parse_Results.Result;

   ---------------------------------------------------------------------------
   --  Validator Types
   ---------------------------------------------------------------------------

   --  Type-level validator applied to all values of this type.
   type Type_Validator_Access is access function (Value : T) return Validation_Result;

   --  Instance-level validator function type.
   type Validator_Function is access function (Value : T) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Integer Argument Type (extends Argument)
   ---------------------------------------------------------------------------

   type Integer_Argument is new Aclida.CLI.Arguments.Argument with private;
   type Integer_Argument_Access is access all Integer_Argument'Class;

   ---------------------------------------------------------------------------
   --  Integer Option Type (extends Option)
   ---------------------------------------------------------------------------

   type Integer_Option is new Aclida.CLI.Arguments.Option with private;
   type Integer_Option_Access is access all Integer_Option'Class;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation (returning polymorphic Argument_Access)
   ---------------------------------------------------------------------------

   --  Creates an integer argument (positional) with no default value.
   function Create_Argument
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Required_Single_Arity) return Argument_Access;

   --  Creates an integer argument with a single default value.
   function Create_Argument
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Required_Single_Arity;
      Default     : T) return Argument_Access;

   --  Creates an integer option (named) with no default value.
   function Create_Option
     (Long_Name   : String_Type;
      Short_Name  : Character := Character'Val (0);
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Optional_Single_Arity) return Argument_Access;

   --  Creates an integer option with a single default value.
   function Create_Option
     (Long_Name   : String_Type;
      Short_Name  : Character := Character'Val (0);
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Optional_Single_Arity;
      Default     : T) return Argument_Access;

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
   procedure Add_Validator
     (Arg       : Argument_Access;
      Validator : not null Validator_Function);

   --  Sets the type-level validator.
   procedure Set_Type_Validator
     (Arg       : Argument_Access;
      Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Range Information
   ---------------------------------------------------------------------------

   --  Returns the minimum valid value for this type.
   function Min_Value return T is (T'First) with Inline;

   --  Returns the maximum valid value for this type.
   function Max_Value return T is (T'Last) with Inline;

   --  Returns a human-readable range description (e.g., "0 .. 65_535").
   function Range_Description return String_Type;

private

   --  Maximum number of instance validators
   Max_Validators : constant := 8;
   type Validator_Array is array (1 .. Max_Validators) of Validator_Function;

   package Validator_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors
     (Index_Type   => Positive,
      Element_Type => Validator_Function);

   ---------------------------------------------------------------------------
   --  Integer_Argument Private Part
   ---------------------------------------------------------------------------

   type Integer_Argument is new Aclida.CLI.Arguments.Argument with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_Vectors.Vector := Validator_Vectors.Empty_Vector;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Integer_Argument) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg   : in out Integer_Argument;
      Value : String_Type);

   overriding
   procedure Reset (Arg : in out Integer_Argument);

   overriding
   procedure Validate (Arg : access Integer_Argument);

   overriding
   function Get_Allowed_Values_Description
     (Arg : Integer_Argument) return String_Type;

   overriding
   function Get_Default_Value_As_String
     (Arg : access Integer_Argument) return String_Type;

   ---------------------------------------------------------------------------
   --  Integer_Option Private Part
   ---------------------------------------------------------------------------

   type Integer_Option is new Aclida.CLI.Arguments.Option with record
      Typed_Values   : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Default_Values : Value_Vectors.Vector := Value_Vectors.Empty_Vector;
      Validators     : Validator_Vectors.Vector := Validator_Vectors.Empty_Vector;
      Type_Validator : Type_Validator_Access := null;
   end record;

   overriding
   function Is_Set (Arg : access Integer_Option) return Boolean;

   overriding
   procedure Add_Value_From_String
     (Arg   : in out Integer_Option;
      Value : String_Type);

   overriding
   procedure Reset (Arg : in out Integer_Option);

   overriding
   procedure Validate (Arg : access Integer_Option);

   overriding
   function Get_Allowed_Values_Description
     (Arg : Integer_Option) return String_Type;

   overriding
   function Get_Default_Value_As_String
     (Arg : access Integer_Option) return String_Type;

end Aclida.CLI.Types.Constrained.Integers;
