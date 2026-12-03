-------------------------------------------------------------------------------
--  Aclida.Results - Type-Safe Error Handling for Aclida
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Generic Result type for explicit error handling in Aclida.
--
--  @description
--  This package wraps the Functional library's Result type, providing
--  Aclida-specific naming conventions.  Error payloads are usually
--  Aclida.Errors values, whose messages are UTF-8 text (ADR-0045).
--  Result types represent either a success value or an error, enabling
--  railway-oriented programming without exceptions.
--
--  Key operations:
--    Constructors: Success, Failure (aliases: Ok, Err)
--    Predicates:   Is_Success, Is_Failure (aliases: Is_Ok, Is_Err)
--    Extractors:   Get_Value, Get_Error (aliases: Unwrap, Unwrap_Err)
--
--  This follows ADR-0010 (Functional Result Types) for AoRTE-compliant
--  error handling that maintains SPARK Gold compatibility.

with Functional.Result;

generic
   --  The success value type
   type Success_Type is private;

   --  The error value type (typically an error message or record)
   type Error_Type is private;
package Aclida.Results with SPARK_Mode is

   ---------------------------------------------------------------------------
   --  Internal instantiation of Functional.Result
   ---------------------------------------------------------------------------
   package Impl is new Functional.Result (T => Success_Type, E => Error_Type);

   ---------------------------------------------------------------------------
   --  Result Type (re-exported from Functional.Result)
   ---------------------------------------------------------------------------

   --  Result represents either a successful value or an error.
   --  The discriminant Is_Success determines which variant is active.
   subtype Result is Impl.Result;

   ---------------------------------------------------------------------------
   --  Constructors
   ---------------------------------------------------------------------------

   --  The constructors and predicates below are expression functions over the
   --  discriminant of Impl.Result.  Functional.Result states its
   --  preconditions on that discriminant (R.Is_Ok) but its Is_Ok function is
   --  opaque to the provers, so a renaming of it would leave every Get_Value
   --  and Unwrap with an unprovable precondition.

   --  Creates a successful result containing the given value
   function Success (Value : Success_Type) return Result
   is (Is_Ok => True, Ok_Value => Value);

   --  Creates a failure result containing the given error
   function Failure (Error : Error_Type) return Result
   is (Is_Ok => False, Error_Value => Error);

   --  Alternative names following Rust/Haskell conventions
   function Ok (Value : Success_Type) return Result
   is (Is_Ok => True, Ok_Value => Value);

   function Err (Error : Error_Type) return Result
   is (Is_Ok => False, Error_Value => Error);

   ---------------------------------------------------------------------------
   --  Predicates
   ---------------------------------------------------------------------------

   --  Returns True if the result is a success
   function Is_Success (R : Result) return Boolean
   is (R.Is_Ok);

   --  Returns True if the result is a failure
   function Is_Failure (R : Result) return Boolean
   is (not R.Is_Ok);

   --  Alternative names following Rust/Haskell conventions
   function Is_Ok (R : Result) return Boolean
   is (R.Is_Ok);

   function Is_Err (R : Result) return Boolean
   is (not R.Is_Ok);

   ---------------------------------------------------------------------------
   --  Extractors
   ---------------------------------------------------------------------------

   --  Extracts the success value. Requires Is_Success(R) = True.
   function Get_Value (R : Result) return Success_Type
   with Pre => Is_Success (R);

   --  Extracts the error value. Requires Is_Failure(R) = True.
   function Get_Error (R : Result) return Error_Type
   with Pre => Is_Failure (R);

   --  Alternative names following Rust/Haskell conventions
   function Unwrap (R : Result) return Success_Type renames Impl.Value;

   function Unwrap_Err (R : Result) return Error_Type renames Impl.Error;

   ---------------------------------------------------------------------------
   --  Default Value Extraction
   ---------------------------------------------------------------------------

   --  Returns the success value, or the default if result is a failure
   function Unwrap_Or (R : Result; Default : Success_Type) return Success_Type renames Impl.Unwrap_Or;

   --  Operator alias for Unwrap_Or: Result or Default -> Success_Type
   function "or" (R : Result; Default : Success_Type) return Success_Type renames Impl.Unwrap_Or;

   ---------------------------------------------------------------------------
   --  Fallback Operations
   ---------------------------------------------------------------------------

   --  Returns R if it's a success, otherwise returns Alternative
   function Fallback (R : Result; Alternative : Result) return Result renames Impl.Fallback;

   --  Operator alias for Fallback: Result or Result -> Result
   function "or" (Left, Right : Result) return Result renames Impl.Fallback;

   ---------------------------------------------------------------------------
   --  Transformation Operations (Generic)
   ---------------------------------------------------------------------------

   --  Map: transform success value (same type)
   generic
      with function Transform (Value : Success_Type) return Success_Type;
   function Map (R : Result) return Result;

   --  Map_Error: transform error value
   generic
      with function Transform (Error : Error_Type) return Error_Type;
   function Map_Error (R : Result) return Result;

   --  And_Then: chain fallible operations (monadic bind)
   generic
      with function Transform (Value : Success_Type) return Result;
   function And_Then (R : Result) return Result;

   --  Recover: convert error to success value
   generic
      with function Handle (Error : Error_Type) return Success_Type;
   function Recover (R : Result) return Success_Type;

end Aclida.Results;
