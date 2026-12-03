-------------------------------------------------------------------------------
--  Aclida.CLI.Types - Type System Architecture for CLI Arguments
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Root package for Aclida's CLI type system architecture.
--
--  @description
--  This package defines the foundational abstractions for type-safe CLI
--  argument handling. It provides a common framework for constrained types
--  (integers, floats, fixed-point, enumerations, modular) with:
--
--  - **Validation Interface**: Type-safe validation using Aclida.Results
--    for success/failure pattern without exceptions
--  - **Value Access Patterns**: Single and multiple value retrieval
--  - **Custom Validators**: User-defined validation functions
--  - **Extensibility**: Generic interfaces for future type categories
--
--  Architecture Overview:
--  ----------------------
--  Aclida.CLI.Types (this package)
--    |-- Aclida.CLI.Types.Constrained           (scalar type abstractions)
--    |     |-- Aclida.CLI.Types.Constrained.Integers  (range types)
--    |     |-- Aclida.CLI.Types.Constrained.Floats    (Phase 4)
--    |     |-- Aclida.CLI.Types.Constrained.Fixed     (Phase 4)
--    |     |-- Aclida.CLI.Types.Constrained.Modular   (Phase 4)
--    |-- Aclida.CLI.Types.Enumerations          (Phase 4)
--
--  Validation Flow:
--  ----------------
--  1. String value received from CLI parsing
--  2. Conversion to target type (using 'Value or Vaton in Phase 3)
--  3. Range validation (automatic for constrained types)
--  4. Custom validators applied in order of registration
--  5. Result returned: Success with value or Failure with error message
--
--  @see Aclida.Results for Result type documentation
--  @see Aclida.Errors for error types
--  @see Aclida.Containers for value storage

with Aclida.Errors;
with Aclida.Results;
with Aclida.UTF_8.Substitution;
with String_Types; use String_Types;

package Aclida.CLI.Types
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Common Types and Constants
   ---------------------------------------------------------------------------

   --  Maximum number of custom validators per argument
   Max_Validators : constant := 16;

   --  Default capacity for value storage vectors
   Default_Value_Capacity : constant := 100;

   ---------------------------------------------------------------------------
   --  Validation Result Type
   ---------------------------------------------------------------------------

   --  Standard validation result using String_Error for error messages.
   --  All type validators return this result type.
   package Validation_Results is new Aclida.Results (Success_Type => Boolean, Error_Type => Aclida.Errors.String_Error);

   subtype Validation_Result is Validation_Results.Result;

   --  Convenience functions for creating validation results
   function Validation_Success return Validation_Result;
   --  Returns a successful validation result

   function Validation_Failure (Message : String_Type) return Validation_Result
   with Pre => To_UTF_8 (Message)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;
   --  Returns a failed validation result with the given error message

   ---------------------------------------------------------------------------
   --  Parsing Result Types (Generic)
   ---------------------------------------------------------------------------

   --  Generic package for type-specific parsing results.
   --  Instantiate with the target value type to get a Result type
   --  that carries either the parsed value or an error message.
   generic
      type Value_Type is private;
   package Parse_Results is
      package Impl is new Aclida.Results (Success_Type => Value_Type, Error_Type => Aclida.Errors.String_Error);

      subtype Result is Impl.Result;

      function Success (Value : Value_Type) return Result renames Impl.Success;

      function Failure (Message : String_Type) return Result
      with Pre => To_UTF_8 (Message)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH;
      --  Creates a failure result with the given error message

      function Is_Success (R : Result) return Boolean renames Impl.Is_Success;

      function Is_Failure (R : Result) return Boolean renames Impl.Is_Failure;

      function Get_Value (R : Result) return Value_Type renames Impl.Get_Value;

      function Get_Error (R : Result) return Aclida.Errors.String_Error renames Impl.Get_Error;
   end Parse_Results;

end Aclida.CLI.Types;
