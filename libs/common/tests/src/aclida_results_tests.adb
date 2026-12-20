-------------------------------------------------------------------------------
--  Aclida_Results_Tests - Unit Tests for Aclida.Results
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.Results;
with Aclida.Errors;

package body Aclida_Results_Tests is

   use AUnit.Test_Cases.Registration;

   --  Instantiate Results for testing: Integer success, String_Error failure
   package Integer_Results is new Aclida.Results (Success_Type => Integer, Error_Type => Aclida.Errors.String_Error);

   use Integer_Results;

   ---------------------------------------------------------------------------
   --  Test Case: Constructor Operations
   ---------------------------------------------------------------------------
   type Constructor_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Constructor_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Constructor_Test_Case);

   procedure Test_Success_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Failure_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ok_Err_Aliases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Make_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Constructor_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constructor Operations");
   end Name;

   procedure Register_Tests (T : in out Constructor_Test_Case) is
   begin
      Register_Routine (T, Test_Success_Constructor'Access, "Test Success Constructor");
      Register_Routine (T, Test_Failure_Constructor'Access, "Test Failure Constructor");
      Register_Routine (T, Test_Ok_Err_Aliases'Access, "Test Ok/Err Aliases");
      Register_Routine (T, Test_Make_Error_Message'Access, "Test Make_Error Message");
   end Register_Tests;

   --  A-U5b-50: Message (Make_Error (Text)) is Text, octet for octet.
   procedure Test_Make_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the Post of Make_Error (A-U5b-50); no LLR states the error constructor
      pragma Unreferenced (T);
      Text : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
   begin
      Assert (Aclida.Errors.Message (Aclida.Errors.Make_Error (Text)) = Text, "Message returns the text of Make_Error");
      Assert (Aclida.Errors.Message (Aclida.Errors.Make_Error ("")) = "", "an empty text is kept");
   end Test_Make_Error_Message;

   procedure Test_Success_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Success builds a success result with its value; no LLR states the constructors
      pragma Unreferenced (T);
      R : constant Result := Success (42);
   begin
      Assert (Is_Success (R), "Success should create a successful result");
      Assert (not Is_Failure (R), "Success result should not be a failure");
      Assert (Get_Value (R) = 42, "Get_Value should return the success value");
   end Test_Success_Constructor;

   procedure Test_Failure_Constructor (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Failure builds a failure result with its error; no LLR states the constructors
      pragma Unreferenced (T);
      Err : constant Aclida.Errors.String_Error := Aclida.Errors.Make_Error (("Something went wrong"));
      R   : constant Result := Failure (Err);
   begin
      Assert (Is_Failure (R), "Failure should create a failed result");
      Assert (not Is_Success (R), "Failure result should not be a success");
      Assert
        (Aclida.Errors.Get_Message (Get_Error (R)) = ("Something went wrong"),
         "Get_Error should return the error with correct message");
   end Test_Failure_Constructor;

   procedure Test_Ok_Err_Aliases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the Ok and Err aliases match Success and Failure; no LLR states the aliases
      pragma Unreferenced (T);
      R_Ok  : constant Result := Integer_Results.Ok (100);
      R_Err : constant Result := Err (Aclida.Errors.Make_Error (("error")));
   begin
      Assert (Is_Ok (R_Ok), "Ok should create a successful result");
      Assert (Is_Err (R_Err), "Err should create a failed result");
      Assert (Unwrap (R_Ok) = 100, "Unwrap should return the value");
      Assert (Aclida.Errors.Get_Message (Unwrap_Err (R_Err)) = ("error"), "Unwrap_Err should return the error");
   end Test_Ok_Err_Aliases;

   ---------------------------------------------------------------------------
   --  Test Case: Predicate Operations
   ---------------------------------------------------------------------------
   type Predicate_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Predicate_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Predicate_Test_Case);

   procedure Test_Is_Success_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Ok_Err (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Predicate_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Predicate Operations");
   end Name;

   procedure Register_Tests (T : in out Predicate_Test_Case) is
   begin
      Register_Routine (T, Test_Is_Success_Failure'Access, "Test Is_Success/Is_Failure");
      Register_Routine (T, Test_Is_Ok_Err'Access, "Test Is_Ok/Is_Err");
   end Register_Tests;

   procedure Test_Is_Success_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the Is_Success and Is_Failure predicates on both results; no LLR states these predicates
      pragma Unreferenced (T);
      Ok_Result  : constant Result := Success (1);
      Err_Result : constant Result := Failure (Aclida.Errors.Make_Error (("fail")));
   begin
      Assert
        (Is_Success (Ok_Result) and not Is_Failure (Ok_Result), "Success result: Is_Success=True, Is_Failure=False");
      Assert
        (not Is_Success (Err_Result) and Is_Failure (Err_Result), "Failure result: Is_Success=False, Is_Failure=True");
   end Test_Is_Success_Failure;

   procedure Test_Is_Ok_Err (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the Is_Ok and Is_Err predicates on both results; no LLR states these predicates
      pragma Unreferenced (T);
      Ok_Result  : constant Result := Integer_Results.Ok (1);
      Err_Result : constant Result := Err (Aclida.Errors.Make_Error (("fail")));
   begin
      Assert (Is_Ok (Ok_Result) and not Is_Err (Ok_Result), "Ok result: Is_Ok=True, Is_Err=False");
      Assert (not Is_Ok (Err_Result) and Is_Err (Err_Result), "Err result: Is_Ok=False, Is_Err=True");
   end Test_Is_Ok_Err;

   ---------------------------------------------------------------------------
   --  Test Case: Error Message Handling
   ---------------------------------------------------------------------------
   type Error_Message_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Error_Message_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Error_Message_Test_Case);

   procedure Test_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Error_With_Context (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Error_Message_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Error Message Handling");
   end Name;

   procedure Register_Tests (T : in out Error_Message_Test_Case) is
   begin
      Register_Routine (T, Test_Error_Message'Access, "Test Error Message");
      Register_Routine (T, Test_Error_With_Context'Access, "Test Error With Context");
   end Register_Tests;

   procedure Test_Error_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Error_Message returns the failure text; no LLR states the Aclida.Results accessor
      pragma Unreferenced (T);
      Err : constant Aclida.Errors.String_Error := Aclida.Errors.Make_Error (("Invalid input value"));
      R   : constant Result := Failure (Err);
   begin
      Assert (Aclida.Errors.Get_Message (Get_Error (R)) = ("Invalid input value"), "Error message should be preserved");
   end Test_Error_Message;

   procedure Test_Error_With_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Aclida.Errors.With_Context prepends the context; no promoted LLR states it
      pragma Unreferenced (T);
      Original_Err   : constant Aclida.Errors.String_Error := Aclida.Errors.Make_Error (("value out of range"));
      Contextual_Err : constant Aclida.Errors.String_Error :=
        Aclida.Errors.With_Context (Original_Err, ("Parsing port"));
   begin
      Assert
        (Aclida.Errors.Get_Message (Contextual_Err) = ("Parsing port: value out of range"),
         "With_Context should prepend context to message");
   end Test_Error_With_Context;

   ---------------------------------------------------------------------------
   --  Test Case: Default Value Operations
   ---------------------------------------------------------------------------
   type Default_Value_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Default_Value_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Default_Value_Test_Case);

   procedure Test_Unwrap_Or (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Default_Value_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Default Value Operations");
   end Name;

   procedure Register_Tests (T : in out Default_Value_Test_Case) is
   begin
      Register_Routine (T, Test_Unwrap_Or'Access, "Test Unwrap_Or");
      Register_Routine (T, Test_Fallback'Access, "Test Fallback");
   end Register_Tests;

   procedure Test_Unwrap_Or (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Unwrap_Or and the or operator on success and failure; no LLR states Results unwrapping
      pragma Unreferenced (T);
      Ok_Result  : constant Result := Success (42);
      Err_Result : constant Result := Failure (Aclida.Errors.Make_Error (("error")));
   begin
      Assert (Unwrap_Or (Ok_Result, 0) = 42, "Unwrap_Or on Success should return the value");
      Assert (Unwrap_Or (Err_Result, 0) = 0, "Unwrap_Or on Failure should return the default");
      --  Test operator alias
      Assert ((Ok_Result or 0) = 42, "'or' operator on Success");
      Assert ((Err_Result or 0) = 0, "'or' operator on Failure");
   end Test_Unwrap_Or;

   procedure Test_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Fallback picks the backup on failure and the primary on success; no LLR states Fallback
      pragma Unreferenced (T);
      Primary  : constant Result := Failure (Aclida.Errors.Make_Error (("fail")));
      Backup   : constant Result := Success (99);
      Combined : constant Result := Fallback (Primary, Backup);
   begin
      Assert (Is_Success (Combined), "Fallback should use backup on failure");
      Assert (Get_Value (Combined) = 99, "Fallback should return backup value");
      --  Test with primary success
      declare
         Ok_Primary : constant Result := Success (1);
         Combined2  : constant Result := Fallback (Ok_Primary, Backup);
      begin
         Assert (Get_Value (Combined2) = 1, "Fallback should use primary when successful");
      end;
   end Test_Fallback;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Constructor_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Predicate_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Error_Message_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Default_Value_Test_Case));
      return Result;
   end Suite;

end Aclida_Results_Tests;
