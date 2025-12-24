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
--  defined integer subtype (e.g., `type Port is range 0 .. 65535`), this
--  package:
--
--  - Validates parsed values against the type's range constraints
--  - Supports optional type-level and instance-level custom validators
--  - Stores multiple values using SPARK-compatible bounded vectors
--  - Returns results using the Aclida.Results pattern (no exceptions)
--
--  Usage Example:
--  --------------
--     type Port_Number is range 0 .. 65535;
--
--     package Port_Args is new Aclida.CLI.Types.Constrained.Integers
--       (T => Port_Number);
--
--     Port_Option : Port_Args.Integer_Holder := Port_Args.Create_Option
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
--  Validation Flow:
--  ----------------
--  1. Parse string to integer (Phase 3: Vaton; currently: 'Value)
--  2. Check against T'Range constraints
--  3. Apply Type_Validator if provided in generic instantiation
--  4. Apply instance validators in registration order
--  5. Return Success with value or Failure with error message
--
--  @see Aclida.CLI.Types for architecture overview
--  @see Aclida.Results for Result type pattern

with SPARK.Containers.Formal.Vectors;

generic
   --  The bounded integer type provided by the user.
   --  Range constraints are automatically used for validation.
   type T is range <>;
package Aclida.CLI.Types.Constrained.Integers with SPARK_Mode is

   ---------------------------------------------------------------------------
   --  Type-Level Validator
   ---------------------------------------------------------------------------

   --  Optional type-level validator applied to all values of this type.
   --  Set to null if no package-wide validation is needed.
   --  This validator runs after range validation but before instance validators.
   type Type_Validator_Access is access function (Value : T) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Value Vector Type
   ---------------------------------------------------------------------------

   --  Internal vector package for storing multiple values
   package Value_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => T);

   subtype Value_Vector is Value_Vectors.Vector;
   subtype Capacity_Range is Value_Vectors.Capacity_Range;

   ---------------------------------------------------------------------------
   --  Parse Result Type
   ---------------------------------------------------------------------------

   --  Parsing result type for this specific integer type
   package Integer_Parse_Results is new Parse_Results (Value_Type => T);
   subtype Parse_Result is Integer_Parse_Results.Result;

   ---------------------------------------------------------------------------
   --  Validator Types
   ---------------------------------------------------------------------------

   --  Custom validator function type for instance-level validation.
   --  Validators receive the value and can perform arbitrary checks.
   type Validator_Function is access function (Value : T) return Validation_Result;

   --  Internal array type for validator storage
   type Validator_Array is array (Positive range <>) of Validator_Function;

   ---------------------------------------------------------------------------
   --  Integer Holder Type
   ---------------------------------------------------------------------------

   --  Holds integer argument state including values and validators.
   --  This is the main type users interact with after creating arguments/options.
   type Integer_Holder (Value_Capacity : Capacity_Range) is private;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation
   ---------------------------------------------------------------------------

   --  Creates an integer argument (positional) with no default value.
   function Create_Argument
     (Name        : String;
      Description : String := "";
      Required    : Boolean := True) return Integer_Holder
   with Post => not Has_Value (Create_Argument'Result);

   --  Creates an integer argument with a single default value.
   function Create_Argument
     (Name        : String;
      Description : String := "";
      Required    : Boolean := True;
      Default     : T) return Integer_Holder
   with Post => Has_Value (Create_Argument'Result);

   --  Creates an integer option (named) with no default value.
   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False) return Integer_Holder
   with Post => not Has_Value (Create_Option'Result);

   --  Creates an integer option with a single default value.
   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False;
      Default     : T) return Integer_Holder
   with Post => Has_Value (Create_Option'Result);

   ---------------------------------------------------------------------------
   --  Value Access
   ---------------------------------------------------------------------------

   --  Returns True if the holder has at least one value.
   function Has_Value (Holder : Integer_Holder) return Boolean;

   --  Returns the number of values stored.
   function Value_Count (Holder : Integer_Holder) return Natural;

   --  Gets the first (or only) value.
   --  Precondition: Has_Value(Holder) must be True.
   function Get_Value (Holder : Integer_Holder) return T
   with Pre => Has_Value (Holder);

   --  Gets all values as a vector.
   function Get_Values (Holder : Integer_Holder) return Value_Vector;

   --  Gets a specific value by index (1-based).
   --  Precondition: Index must be in range 1 .. Value_Count(Holder).
   function Get_Value_At (Holder : Integer_Holder; Index : Positive) return T
   with Pre => Index <= Value_Count (Holder);

   ---------------------------------------------------------------------------
   --  Validation and Parsing
   ---------------------------------------------------------------------------

   --  Parses a string and validates it, returning a result.
   --  This applies range validation, Type_Validator, and all instance validators.
   function Parse (Holder : Integer_Holder; Input : String) return Parse_Result;

   --  Validates an already-parsed value.
   --  Applies Type_Validator and all instance validators (not range check).
   function Validate (Holder : Integer_Holder; Value : T) return Validation_Result;

   --  Validates a value against range constraints only.
   --  Used internally but exposed for flexibility.
   function In_Range (Value : T) return Boolean is (Value in T'First .. T'Last)
   with Inline;

   ---------------------------------------------------------------------------
   --  Value Manipulation
   ---------------------------------------------------------------------------

   --  Parses, validates, and adds a value from string input.
   --  Returns the result of parsing/validation.
   procedure Add_Value
     (Holder : in out Integer_Holder;
      Input  : String;
      Result : out Parse_Result);

   --  Adds a pre-validated value directly.
   --  Applies instance validators but skips parsing.
   procedure Add_Value
     (Holder : in out Integer_Holder;
      Value  : T;
      Result : out Validation_Result);

   --  Clears all stored values.
   procedure Clear_Values (Holder : in out Integer_Holder);

   ---------------------------------------------------------------------------
   --  Custom Validator Registration
   ---------------------------------------------------------------------------

   --  Adds a custom validator to this holder.
   --  Validators are applied in registration order during Parse/Validate.
   --  Maximum of Max_Validators can be registered.
   procedure Add_Validator
     (Holder    : in out Integer_Holder;
      Validator : not null Validator_Function);

   --  Sets the type-level validator for this holder.
   --  The type validator runs before instance validators.
   --  Setting to null disables type-level validation.
   procedure Set_Type_Validator
     (Holder    : in out Integer_Holder;
      Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   --  Returns the argument/option name.
   function Get_Name (Holder : Integer_Holder) return String;

   --  Returns the description.
   function Get_Description (Holder : Integer_Holder) return String;

   --  Returns True if this is a required argument/option.
   function Is_Required (Holder : Integer_Holder) return Boolean;

   --  Returns the short name for options (NUL if none or if argument).
   function Get_Short_Name (Holder : Integer_Holder) return Character;

   --  Returns True if this is an option (has long name with -- prefix).
   function Is_Option (Holder : Integer_Holder) return Boolean;

   ---------------------------------------------------------------------------
   --  Range Information
   ---------------------------------------------------------------------------

   --  Returns the minimum valid value for this type.
   function Min_Value return T is (T'First)
   with Inline;

   --  Returns the maximum valid value for this type.
   function Max_Value return T is (T'Last)
   with Inline;

   --  Returns a human-readable range description (e.g., "0..65535").
   function Range_Description return String;

private

   --  Maximum length for names and descriptions
   Max_Name_Length : constant := 64;
   Max_Description_Length : constant := 256;

   subtype Name_String is String (1 .. Max_Name_Length);
   subtype Description_String is String (1 .. Max_Description_Length);

   type Validator_Array_Type is array (1 .. Max_Validators) of Validator_Function;

   type Integer_Holder (Value_Capacity : Capacity_Range) is record
      --  Metadata
      Name             : Name_String := (others => ' ');
      Name_Length      : Natural := 0;
      Description      : Description_String := (others => ' ');
      Description_Len  : Natural := 0;
      Short_Name       : Character := Character'Val (0);
      Is_Opt           : Boolean := False;
      Required         : Boolean := True;

      --  Values storage
      Values           : Value_Vector (Capacity => Value_Capacity);

      --  Type-level validator (set during package elaboration or creation)
      Type_Validator   : Type_Validator_Access := null;

      --  Instance validators
      Validators       : Validator_Array_Type := (others => null);
      Validator_Count  : Natural := 0;
   end record;

end Aclida.CLI.Types.Constrained.Integers;
