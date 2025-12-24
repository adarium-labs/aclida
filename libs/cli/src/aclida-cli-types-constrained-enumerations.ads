-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations - Enumeration Type Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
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
--  - Stores multiple values using SPARK-compatible bounded vectors
--  - Returns results using the Aclida.Results pattern (no exceptions)
--
--  Usage Example:
--  --------------
--     type Log_Level is (Debug, Info, Warning, Error);
--
--     package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations
--       (T => Log_Level);
--
--     Level_Option : Log_Args.Enum_Holder := Log_Args.Create_Option
--       (Long_Name   => "log-level",
--        Short_Name  => 'l',
--        Description => "Logging verbosity level",
--        Default     => Info);
--
--  Conversion:
--  -----------
--  String input is matched against enumeration literals using case-insensitive
--  comparison. Valid inputs for Log_Level: "debug", "DEBUG", "Debug", etc.
--
--  Validation Flow:
--  ----------------
--  1. Parse string to enumeration using T'Value with error handling
--  2. Apply Type_Validator if provided in generic instantiation
--  3. Apply instance validators in registration order
--  4. Return Success with value or Failure with error message
--
--  @see Aclida.CLI.Types for architecture overview
--  @see Aclida.Results for Result type pattern

with SPARK.Containers.Formal.Vectors;

generic
   --  The enumeration type provided by the user.
   type T is (<>);
package Aclida.CLI.Types.Constrained.Enumerations with SPARK_Mode is

   ---------------------------------------------------------------------------
   --  Type-Level Validator
   ---------------------------------------------------------------------------

   --  Optional type-level validator applied to all values of this type.
   --  Set to null if no package-wide validation is needed.
   --  This validator runs after string-to-enum conversion but before
   --  instance validators.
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

   --  Parsing result type for this specific enumeration type
   package Enum_Parse_Results is new Parse_Results (Value_Type => T);
   subtype Parse_Result is Enum_Parse_Results.Result;

   ---------------------------------------------------------------------------
   --  Validator Types
   ---------------------------------------------------------------------------

   --  Custom validator function type for instance-level validation.
   --  Validators receive the value and can perform arbitrary checks.
   type Validator_Function is access function (Value : T) return Validation_Result;

   --  Internal array type for validator storage
   type Validator_Array is array (Positive range <>) of Validator_Function;

   ---------------------------------------------------------------------------
   --  Enum Holder Type
   ---------------------------------------------------------------------------

   --  Holds enumeration argument state including values and validators.
   --  This is the main type users interact with after creating arguments/options.
   type Enum_Holder (Value_Capacity : Capacity_Range) is private;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation
   ---------------------------------------------------------------------------

   --  Creates an enumeration argument (positional) with no default value.
   function Create_Argument
     (Name        : String;
      Description : String := "";
      Required    : Boolean := True) return Enum_Holder
   with Post => not Has_Value (Create_Argument'Result);

   --  Creates an enumeration argument with a single default value.
   function Create_Argument
     (Name        : String;
      Description : String := "";
      Required    : Boolean := True;
      Default     : T) return Enum_Holder
   with Post => Has_Value (Create_Argument'Result);

   --  Creates an enumeration option (named) with no default value.
   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False) return Enum_Holder
   with Post => not Has_Value (Create_Option'Result);

   --  Creates an enumeration option with a single default value.
   function Create_Option
     (Long_Name   : String;
      Short_Name  : Character := Character'Val (0);
      Description : String := "";
      Required    : Boolean := False;
      Default     : T) return Enum_Holder
   with Post => Has_Value (Create_Option'Result);

   ---------------------------------------------------------------------------
   --  Value Access
   ---------------------------------------------------------------------------

   --  Returns True if the holder has at least one value.
   function Has_Value (Holder : Enum_Holder) return Boolean;

   --  Returns the number of values stored.
   function Value_Count (Holder : Enum_Holder) return Natural;

   --  Gets the first (or only) value.
   --  Precondition: Has_Value(Holder) must be True.
   function Get_Value (Holder : Enum_Holder) return T
   with Pre => Has_Value (Holder);

   --  Gets all values as a vector.
   function Get_Values (Holder : Enum_Holder) return Value_Vector;

   --  Gets a specific value by index (1-based).
   --  Precondition: Index must be in range 1 .. Value_Count(Holder).
   function Get_Value_At (Holder : Enum_Holder; Index : Positive) return T
   with Pre => Index <= Value_Count (Holder);

   ---------------------------------------------------------------------------
   --  Validation and Parsing
   ---------------------------------------------------------------------------

   --  Parses a string and validates it, returning a result.
   --  String matching is case-insensitive.
   --  This applies Type_Validator and all instance validators.
   function Parse (Holder : Enum_Holder; Input : String) return Parse_Result;

   --  Validates an already-parsed value.
   --  Applies Type_Validator and all instance validators.
   function Validate (Holder : Enum_Holder; Value : T) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Value Manipulation
   ---------------------------------------------------------------------------

   --  Parses, validates, and adds a value from string input.
   --  Returns the result of parsing/validation.
   procedure Add_Value
     (Holder : in out Enum_Holder;
      Input  : String;
      Result : out Parse_Result);

   --  Adds a pre-validated value directly.
   --  Applies instance validators but skips parsing.
   procedure Add_Value
     (Holder : in out Enum_Holder;
      Value  : T;
      Result : out Validation_Result);

   --  Clears all stored values.
   procedure Clear_Values (Holder : in out Enum_Holder);

   ---------------------------------------------------------------------------
   --  Custom Validator Registration
   ---------------------------------------------------------------------------

   --  Adds a custom validator to this holder.
   --  Validators are applied in registration order during Parse/Validate.
   --  Maximum of Max_Validators can be registered.
   procedure Add_Validator
     (Holder    : in out Enum_Holder;
      Validator : not null Validator_Function);

   --  Sets the type-level validator for this holder.
   --  The type validator runs before instance validators.
   --  Setting to null disables type-level validation.
   procedure Set_Type_Validator
     (Holder    : in out Enum_Holder;
      Validator : Type_Validator_Access);

   ---------------------------------------------------------------------------
   --  Metadata Access
   ---------------------------------------------------------------------------

   --  Returns the argument/option name.
   function Get_Name (Holder : Enum_Holder) return String;

   --  Returns the description.
   function Get_Description (Holder : Enum_Holder) return String;

   --  Returns True if this is a required argument/option.
   function Is_Required (Holder : Enum_Holder) return Boolean;

   --  Returns the short name for options (NUL if none or if argument).
   function Get_Short_Name (Holder : Enum_Holder) return Character;

   --  Returns True if this is an option (has long name with -- prefix).
   function Is_Option (Holder : Enum_Holder) return Boolean;

   ---------------------------------------------------------------------------
   --  Enumeration Information
   ---------------------------------------------------------------------------

   --  Returns the first enumeration literal.
   function First_Value return T is (T'First)
   with Inline;

   --  Returns the last enumeration literal.
   function Last_Value return T is (T'Last)
   with Inline;

   --  Returns a comma-separated list of valid enumeration values.
   --  Example: "debug, info, warning, error"
   function Valid_Values_Description return String;

private

   --  Maximum length for names and descriptions
   Max_Name_Length : constant := 64;
   Max_Description_Length : constant := 256;

   subtype Name_String is String (1 .. Max_Name_Length);
   subtype Description_String is String (1 .. Max_Description_Length);

   type Validator_Array_Type is array (1 .. Max_Validators) of Validator_Function;

   type Enum_Holder (Value_Capacity : Capacity_Range) is record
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

end Aclida.CLI.Types.Constrained.Enumerations;
