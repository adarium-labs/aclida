-------------------------------------------------------------------------------
--  Aclida.CLI.Validation - Comprehensive Validation Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Comprehensive validation framework for CLI arguments and options.
--
--  @description
--  This package provides the core validation infrastructure for Aclida CLI:
--
--  - **Validator Chains**: Multiple validators on a single argument
--  - **Aggregate Results**: Collect all validation errors, not just first
--  - **String Validators**: Pattern-based validation for strings
--  - **Error Composition**: Combine multiple error messages
--
--  The validation system integrates with:
--  - Type-based validation (via Constrained types in Aclida.CLI.Types)
--  - Custom user validators (added via Add_Validator)
--  - Relationship validation (via Aclida.CLI.Validation.Relationships)
--
--  Usage Example:
--  --------------
--     --  Create a validator chain
--     Chain : Validator_Chain := Create_Chain;
--     Add_String_Validator (Chain, Not_Empty'Access);
--     Add_String_Validator (Chain, Max_Length (255)'Access);
--
--     --  Validate a value
--     Result : Aggregate_Result := Validate_All (Chain, "user@example.com");
--     if Has_Errors (Result) then
--        Put_Line (Get_All_Errors (Result));
--     end if;
--
--  Requirements Coverage:
--    - FUNC-VAL-001: Type-based validation (via Constrained types) @relation(FUNC-VAL-001)
--    - FUNC-VAL-002: Custom validators (Add_Validator, Validator_Chain) @relation(FUNC-VAL-002)
--    - FUNC-VAL-006: Value validation (pattern, range, choice) @relation(FUNC-VAL-006)
--
--  @see Aclida.CLI.Types for type-based validation
--  @see Aclida.CLI.Validation.Relationships for inter-argument validation

with Aclida.Errors;
with Aclida.Results;
with String_Types; use String_Types;
with Aclida_Cli_Config;

package Aclida.CLI.Validation
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of validators in a chain
   Max_Chain_Validators : constant := Aclida_Cli_Config.Max_Chain_Validators;

   --  Maximum number of errors to collect
   Max_Collected_Errors : constant := Aclida_Cli_Config.Max_Collected_Errors;

   ---------------------------------------------------------------------------
   --  Basic Validation Result (re-exported from Types)
   ---------------------------------------------------------------------------

   --  Single validation result (success or single error)
   package Single_Results is new Aclida.Results (Success_Type => Boolean, Error_Type => Aclida.Errors.String_Error);

   subtype Validation_Result is Single_Results.Result;

   --  Convenience constructors
   function Validation_Success return Validation_Result;
   function Validation_Failure (Message : String_Type) return Validation_Result;

   ---------------------------------------------------------------------------
   --  Aggregate Validation Result
   ---------------------------------------------------------------------------

   --  Holds multiple validation errors for comprehensive error reporting
   type Error_Array is array (Positive range <>) of Aclida.Errors.String_Error;

   --  The capacity is tied to the fixed storage, so a capacity above
   --  Max_Collected_Errors is refused by the subtype instead of overflowing
   --  the array (llr_9_val.7).
   subtype Error_Capacity is Positive range 1 .. Max_Collected_Errors;

   type Aggregate_Result (Max_Errors : Error_Capacity) is private;

   --  Creates an empty aggregate result (no errors)
   function Create_Aggregate (Max_Errors : Error_Capacity := Max_Collected_Errors) return Aggregate_Result;

   --  Adds an error to the aggregate result
   procedure Add_Error (Result : in out Aggregate_Result; Error : Aclida.Errors.String_Error);

   --  Adds an error message to the aggregate result
   procedure Add_Error (Result : in out Aggregate_Result; Message : String_Type);

   --  Adds a single validation result to the aggregate
   procedure Add_Result (Aggregate : in out Aggregate_Result; Single : Validation_Result);

   --  Returns True if the aggregate has no errors
   function Is_Valid (Result : Aggregate_Result) return Boolean;

   --  Returns True if the aggregate has at least one error
   function Has_Errors (Result : Aggregate_Result) return Boolean;

   --  Returns the number of errors in the aggregate
   function Error_Count (Result : Aggregate_Result) return Natural;

   --  Returns a specific error by index (1-based)
   function Get_Error (Result : Aggregate_Result; Index : Positive) return Aclida.Errors.String_Error
   with Pre => Index <= Error_Count (Result);

   --  Returns all errors as a single combined message
   function Get_All_Errors (Result : Aggregate_Result) return String_Type;

   --  Converts aggregate to single result (first error if any)
   function To_Single_Result (Result : Aggregate_Result) return Validation_Result;

   --  True when an Add_Error call was refused because the aggregate was at
   --  capacity: the dropped error is observable to the caller
   --  (llr_9_val.7).
   function Is_Truncated (Result : Aggregate_Result) return Boolean;

   ---------------------------------------------------------------------------
   --  String Validator Type
   ---------------------------------------------------------------------------

   --  Function type for string validators
   --
   --  Contract (ADR-0041, llr_9_val.33): a validator reports a rejected value by
   --  returning a failure result, never by raising.  An exception that escapes a
   --  validator is a defect of the user program: it propagates (internal-error,
   --  exit 3) and is not turned into a validation failure.  @relation(llr_9_val.33)
   type String_Validator_Function is access function (Value : String_Type) return Validation_Result;

   --  A parameterized validator returned by a factory: it carries its own
   --  parameter, so any number of validators stay independent
   --  (llr_9_val.2).
   type Parameterized_Validator is private;

   ---------------------------------------------------------------------------
   --  Validator Chain
   ---------------------------------------------------------------------------

   --  A chain of validators to be applied in sequence.
   --
   --  Relation to Add_Validator: a chain is the explicit, reusable form of
   --  custom value validation.  Add_Validator (on an argument) attaches one
   --  validator to one argument; Validator_Chain bundles several string
   --  validators that can be run together with Validate_All (collect every
   --  error) or Validate_First_Failure, decoupled from any argument.  Use
   --  Add_Validator for a single per-argument rule; use a chain when the same
   --  set of value checks is applied in several places or unit-tested on its
   --  own.  A chain is not attached to an argument directly: the framework's
   --  arguments take validators through Add_Validator, so build the chain and
   --  either call Validate_All yourself or add its validators individually.
   type Validator_Chain is private;

   --  Creates an empty validator chain
   function Create_Chain return Validator_Chain;

   --  Adds a string validator to the chain
   --
   --  Contract (ADR-0041, llr_9_val.33): a validator reports a rejected value by
   --  returning a failure result, never by raising.  An exception that escapes a
   --  validator is a defect of the user program: it propagates (internal-error,
   --  exit 3) and is not turned into a validation failure.  @relation(llr_9_val.33)
   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : not null String_Validator_Function);

   --  Returns the number of validators in the chain
   function Validator_Count (Chain : Validator_Chain) return Natural;

   --  True when an Add_String_Validator call was refused because the chain
   --  was at capacity (llr_9_val.2).
   function Is_Truncated (Chain : Validator_Chain) return Boolean;

   --  Validates a string value against all validators in the chain
   --  Collects all errors (does not stop at first failure)
   --
   --  SPARK_Mode => Off (T3-11, B-VAL-2): the validators translate their
   --  messages through the seam, which may set the translator guard.
   function Validate_All (Chain : Validator_Chain; Value : String_Type) return Aggregate_Result
   with SPARK_Mode => Off;

   --  Validates a string value, stopping at first failure
   --  SPARK_Mode => Off (T3-11, B-VAL-2): see Validate_All.
   function Validate_First_Failure (Chain : Validator_Chain; Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   ---------------------------------------------------------------------------
   --  Built-in String Validators
   --
   --  Every built-in validator below is SPARK_Mode => Off (T3-11, B-VAL-2):
   --  it builds its message through the translation seam (Call_Sites), whose
   --  containment may set the translator guard.
   ---------------------------------------------------------------------------

   --  Validates that a string is not empty
   function Not_Empty (Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates that a string is not blank (not empty and not all whitespace)
   function Not_Blank (Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates maximum string length
   function Max_Length (Value : String_Type; Max : Positive) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates minimum string length
   function Min_Length (Value : String_Type; Min : Positive) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates that string contains only alphanumeric characters
   function Alphanumeric_Only (Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates that string contains only ASCII letters
   function Letters_Only (Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates that string contains only digits
   function Digits_Only (Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   --  Validates that string matches a simple pattern:
   --  - '*' matches any sequence of Unicode code points
   --  - '?' matches exactly one Unicode code point (not one storage unit):
   --    "é" and U+1F600 each match "?" on every string back end
   --  - Other characters match literally (case-insensitive)
   function Matches_Pattern (Value : String_Type; Pattern : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   ---------------------------------------------------------------------------
   --  Validator Factory Functions (for parameterized validators)
   ---------------------------------------------------------------------------

   --  A parameterized validator carries its own parameter, so any number of
   --  them stay independent: there is no shared slot to overwrite
   --  (llr_9_val.2).  Apply it directly, or hand it to a chain with
   --  Add_String_Validator.
   --
   --  @param Validator The validator built by a factory
   --  @param Value The value to validate
   --  @return The single validation result
   --  SPARK_Mode => Off (T3-11, B-VAL-2): the built-in messages are translated
   --  through the seam (see Matches_Pattern and the other built-in validators).
   function Apply (Validator : Parameterized_Validator; Value : String_Type) return Validation_Result
   with SPARK_Mode => Off;

   --  Adds a parameterized validator to the chain
   --
   --  Contract (ADR-0041, llr_9_val.33): a validator reports a rejected value by
   --  returning a failure result, never by raising.  An exception that escapes a
   --  validator is a defect of the user program: it propagates (internal-error,
   --  exit 3) and is not turned into a validation failure.  @relation(llr_9_val.33)
   procedure Add_String_Validator (Chain : in out Validator_Chain; Validator : Parameterized_Validator);

   --  Creates a Max_Length validator with specified maximum.
   --
   --  Migration (RRB-F1): these factories used to return a
   --  String_Validator_Function (``V := Make_Max_Length_Validator (10);
   --  V.all (S)``); they now return a self-contained
   --  Parameterized_Validator.  Apply it with ``Apply (V, S)`` or add it to a
   --  chain with ``Add_String_Validator (Chain, V)``.  This removes the
   --  shared-slot aliasing of the old form.
   function Make_Max_Length_Validator (Max : Positive) return Parameterized_Validator;

   --  Creates a Min_Length validator with specified minimum (same migration
   --  as Make_Max_Length_Validator: use Apply or Add_String_Validator).
   function Make_Min_Length_Validator (Min : Positive) return Parameterized_Validator;

   --  Creates a pattern validator with specified pattern (same migration as
   --  Make_Max_Length_Validator: use Apply or Add_String_Validator).
   function Make_Pattern_Validator (Pattern : String_Type) return Parameterized_Validator;

private

   --  What a chain entry holds: a plain access-to-function validator or one
   --  of the parameterized built-ins, whose parameter lives in the entry
   --  itself.
   type Validator_Kind is (Function_Kind, Max_Length_Kind, Min_Length_Kind, Pattern_Kind);

   type Parameterized_Validator is record
      Kind           : Validator_Kind := Function_Kind;
      Function_Value : String_Validator_Function := null;
      Max            : Positive := 1;
      Min            : Positive := 1;
      Pattern        : String_Type := Empty_String;
   end record;

   type Validator_Array is array (1 .. Max_Chain_Validators) of Parameterized_Validator;

   type Validator_Chain is record
      Validators : Validator_Array;
      Count      : Natural := 0;
      Truncated  : Boolean := False;
   end record;

   type Error_Storage is array (1 .. Max_Collected_Errors) of Aclida.Errors.String_Error;

   type Aggregate_Result (Max_Errors : Error_Capacity) is record
      Errors      : Error_Storage;
      Error_Count : Natural := 0;
      Truncated   : Boolean := False;
   end record;

end Aclida.CLI.Validation;
