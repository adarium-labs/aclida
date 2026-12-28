-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Integers_Tests - Tests for Integer Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida_UTF8_Test_Text; use Aclida_UTF8_Test_Text;
with AUnit.Test_Cases;
with AUnit.Assertions;      use AUnit.Assertions;
with Aclida.CLI.Completion; use Aclida.CLI.Completion;
with Aclida.CLI.Types;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Arguments;
with Aclida.CLI.Callback_Outcome;
with Aclida.Errors;

with Aclida_Value_Support;

package body Aclida_Types_Constrained_Integers_Tests is

   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Range Types for Testing
   ---------------------------------------------------------------------------

   --  Port number: 0 to 65_535
   type Port_Number is range 0 .. 65_535;

   --  Percentage: 0 to 100
   type Percentage is range 0 .. 100;

   --  Signed range for testing negative values
   type Temperature is range -40 .. 85;

   --  Instantiate the generic for each test type
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Percent_Args is new Aclida.CLI.Types.Constrained.Integers (T => Percentage);
   package Temp_Args is new Aclida.CLI.Types.Constrained.Integers (T => Temperature);

   use type Aclida.CLI.Arguments.Category_Access;

   --  Test category constants (Category_Access points at long-lived
   --  Category_Description record; tests use 'Access to reference them).
   Network_Options_Cat : aliased constant Aclida.CLI.Arguments.Category_Description :=
     Aclida.CLI.Arguments.Make_Category (Name => "Network Options", Description => "");

   function Static_Completion_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result;

   function Static_Completion_Provider (Incomplete : Aclida.UTF_8.UTF_8_String) return Completion_Result is
      pragma Unreferenced (Incomplete);
   begin
      return Single_Result (To_String_Type ("8080"), To_String_Type ("Development port"));
   end Static_Completion_Provider;

   function Make_Port_Vector (A, B : Port_Number) return Port_Args.Value_Vector is
      Result : Port_Args.Value_Vector;
   begin
      Port_Args.Value_Vectors.Append (Result, A);
      Port_Args.Value_Vectors.Append (Result, B);
      return Result;
   end Make_Port_Vector;

   ---------------------------------------------------------------------------
   --  Test Case: Port Number Operations
   ---------------------------------------------------------------------------
   type Port_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Port_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Port_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Default_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Raw_Value_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Port (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Port_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Port_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reset_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Long_Multibyte_Description_Intact (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Failure_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Port_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Port Number Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Port_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Failure_Keeps_Octets'Access, AUnit.Format ("Parse_Results.Failure keeps non-ASCII octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create option without default")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Default'Access, AUnit.Format ("Create option with default value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Raw_Value_Keeps_Spelling'Access, AUnit.Format ("Integer raw value keeps the ingress spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Raw_Value_At_Index'Access, AUnit.Format ("Integer raw values by index keep their spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Raw_Value_Default_Is_Text'Access, AUnit.Format ("Integer default raw value is the text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Env_Raw_Value_Keeps_Spelling'Access, AUnit.Format ("Environment integer raw value keeps spelling")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Valid_Port'Access, AUnit.Format ("Parse valid port number")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Port_Out_Of_Range'Access, AUnit.Format ("Parse out of range port number")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Invalid_Port_Not_Number'Access, AUnit.Format ("Parse non-numeric port value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Values'Access, AUnit.Format ("Store and retrieve multiple values")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Reset_Values'Access, AUnit.Format ("Reset stored values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Metadata_Parity'Access, AUnit.Format ("Create option with full metadata parity")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Argument_Default_Collection'Access, AUnit.Format ("Create argument with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_Default_Collection'Access, AUnit.Format ("Create option with default collection")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Long_Multibyte_Description_Intact'Access, AUnit.Format ("Long multibyte description comes out intact")));
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option-factory/accessor surface (name, short name, default-less state) is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Short_Name => 'p', Description => "Server port number");
   begin
      Assert (not Port_Args.Has_Value (Port_Opt), "Option without default should have no value");
      Assert (Port_Args.Value_Count (Port_Opt) = 0, "Value count should be 0");
      Assert (Aclida.CLI.Arguments.Get_Name (Port_Opt) = "port", "Name should be 'port'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Port_Opt) = 'p', "Short name should be 'p'");
   end Test_Create_Option_No_Default;

   --  The raw value of an integer keeps the spelling the ingress received (ADR-0045 section 4); the value is 80.
   procedure Test_Raw_Value_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Port_Args.Create_Argument (Name => To_String_Type ("port"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "00080", "00080", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "00080 must be accepted");
      Assert (Port_Args.Get_Value (Arg) = 80, "00080 must bind 80");
      Assert (Port_Args.Get_Raw_Value (Arg) = "00080", "Get_Raw_Value must keep the spelling 00080");
      Assert (Port_Args.Get_Raw_Value (Arg)'First = 1, "Get_Raw_Value must have lower bound 1");
   end Test_Raw_Value_Keeps_Spelling;

   --  Get_Raw_Value_At returns the spelling of each value of a multi-value integer argument.
   procedure Test_Raw_Value_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Port_Args.Create_Argument (Name => To_String_Type ("ports"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "00080", "00080", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "8080", "8080", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "00443", "00443", Outcome);
      Assert (Port_Args.Get_Raw_Value_At (Arg, 1) = "00080", "index 1 must keep 00080");
      Assert (Port_Args.Get_Raw_Value_At (Arg, 2) = "8080", "index 2 must keep 8080");
      Assert (Port_Args.Get_Raw_Value_At (Arg, 3) = "00443", "index 3 must keep 00443");
   end Test_Raw_Value_At_Index;

   --  A value not received from the ingress (a default) has the text Get_Value returns as its raw value.
   procedure Test_Raw_Value_Default_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Opt : constant Aclida.CLI.Arguments.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Default => 8080);
   begin
      Assert (Port_Args.Get_Value (Opt) = 8080, "the default must bind 8080");
      Assert (Port_Args.Get_Raw_Value (Opt) = "8080", "a default's raw value is the text of Get_Value");
   end Test_Raw_Value_Default_Is_Text;

   --  An environment variable keeps the spelling of its value (ADR-0045 section 4).
   procedure Test_Env_Raw_Value_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.35
      pragma Unreferenced (T);
      Env     : constant Aclida.CLI.Arguments.Argument_Access :=
        Port_Args.Create_Environment_Variable (Name => To_String_Type ("PORT"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Env.all, "00080", "00080", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "00080 must be accepted from the environment");
      Assert (Port_Args.Get_Raw_Value (Env) = "00080", "the environment raw value must keep the spelling 00080");
   end Test_Env_Raw_Value_Keeps_Spelling;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option
          (Long_Name => "port", Short_Name => 'p', Description => "Server port number", Default => 8080);
   begin
      Assert (Port_Args.Has_Value (Port_Opt), "Option with default should have a value");
      Assert (Port_Args.Value_Count (Port_Opt) = 1, "Value count should be 1");
      Assert (Port_Args.Get_Value (Port_Opt) = 8080, "Default value should be 8080");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Port (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: conversion of a valid literal through the constrained signed-integer package is not governed by a
      --  test-verified LLR
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
   begin
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "443");
      Assert (Port_Args.Has_Value (Port_Opt), "Should have a value after successful parse");
      Assert (Port_Args.Get_Value (Port_Opt) = 443, "Parsed value should be 443");
   end Test_Parse_Valid_Port;

   procedure Test_Parse_Invalid_Port_Out_Of_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Port_Opt.all'Access, "70000")
         = "value '70000' is not an integer in the range 0 .. 65535",
         "Parsing '70000' should fail (out of range)");
      --  ADR-0041 (llr_9_val.32): a rejected value leaves the argument unchanged
      Assert (not Aclida.CLI.Arguments.Is_Set (Port_Opt), "a rejected value must not be stored");
   end Test_Parse_Invalid_Port_Out_Of_Range;

   procedure Test_Parse_Invalid_Port_Not_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: rejection of a non-numeric literal is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
   begin
      Assert
        (Aclida_Value_Support.Rejection_Message (Port_Opt.all'Access, "abc")
         = "value 'abc' is not an integer in the range 0 .. 65535",
         "Parsing 'abc' should fail (not a number)");
   end Test_Parse_Invalid_Port_Not_Number;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: multi-value storage on the constrained signed-integer package is not governed by a test-verified
      --  LLR
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
   begin
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "80");
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "443");
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "8080");

      Assert (Port_Args.Value_Count (Port_Opt) = 3, "Should have 3 values");
      Assert (Port_Args.Get_Value_At (Port_Opt, 1) = 80, "First value should be 80");
      Assert (Port_Args.Get_Value_At (Port_Opt, 2) = 443, "Second value should be 443");
      Assert (Port_Args.Get_Value_At (Port_Opt, 3) = 8080, "Third value should be 8080");
   end Test_Multiple_Values;

   procedure Test_Reset_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: value-reset semantics are not governed by a test-verified LLR
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port", Default => 8080);
   begin
      Assert (Port_Args.Has_Value (Port_Opt), "Should have default value");
      Aclida.CLI.Arguments.Reset (Port_Opt.all);
      --  After reset, typed values are cleared but defaults remain accessible
      Assert (Port_Args.Has_Value (Port_Opt), "Should still have default value after reset");
   end Test_Reset_Values;

   procedure Test_Create_Option_With_Metadata_Parity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the option metadata-parity surface is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option
          (Long_Name           => "port",
           Short_Name          => 'p',
           Description         => "Server port number",
           Is_Deprecated       => True,
           Deprecation_Message => "Use --listen-port instead",
           Group_ID            => "network",
           Category            => Network_Options_Cat'Access,
           Hidden              => True,
           Inheritable         => False,
           Value_Hint          => File_Path,
           Completion_Provider => Static_Completion_Provider'Access,
           Env_Name            => "APP_PORT",
           Env_Is_Explicit     => True,
           Sensitive           => True,
           Allow_Empty_Env     => True,
           Default             => 8080);
   begin
      Assert (Aclida.CLI.Arguments.Get_Description (Port_Opt) = "Server port number", "Description should match");
      Assert (Aclida.CLI.Arguments.Is_Deprecated (Port_Opt), "Option should be deprecated");
      Assert
        (Aclida.CLI.Arguments.Get_Deprecation_Message (Port_Opt) = "Use --listen-port instead",
         "Deprecation message should match");
      Assert (Aclida.CLI.Arguments.Get_Group_ID (Port_Opt) = "network", "Group ID should match");
      Assert (Aclida.CLI.Arguments.Get_Category (Port_Opt) = Network_Options_Cat'Access, "Category should match");
      Assert (Aclida.CLI.Arguments.Is_Hidden (Port_Opt), "Option should be hidden");
      Assert (Aclida.CLI.Arguments.Is_Inheritable (Port_Opt) = False, "Option should not be inheritable");
      Assert (Aclida.CLI.Arguments.Get_Value_Hint (Port_Opt) = File_Path, "Value hint should match");
      Assert
        (Aclida.CLI.Arguments.Get_Completion_Provider (Port_Opt) = Static_Completion_Provider'Access,
         "Completion provider should match");
      Assert (Aclida.CLI.Arguments.Get_Env_Name (Port_Opt) = "APP_PORT", "Env name should match");
      Assert (Aclida.CLI.Arguments.Is_Env_Explicit (Port_Opt), "Env should be explicit");
      Assert (Aclida.CLI.Arguments.Is_Sensitive (Port_Opt), "Sensitive flag should match");
      Assert (Aclida.CLI.Arguments.Has_Allow_Empty_Env (Port_Opt), "Allow_Empty_Env should match");
   end Test_Create_Option_With_Metadata_Parity;

   --  Parse_Results.Failure takes UTF-8 text and keeps its octets (ADR-0045).
   procedure Test_Parse_Failure_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: llr_9_val.28 and llr_9_val.31 state when Aclida.Conversion returns a Failure and what it says;
      --  no clause states that the Failure constructor of the result package keeps the octets of its message
      pragma Unreferenced (T);
      CAFE_CHECK : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & ' '
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Failed     : constant Port_Args.Parse_Result := Port_Args.Integer_Parse_Results.Failure (CAFE_CHECK);
   begin
      Assert (Port_Args.Integer_Parse_Results.Impl.Is_Failure (Failed), "the result is a failure");
      Assert
        (Aclida.Errors.Message (Port_Args.Integer_Parse_Results.Impl.Get_Error (Failed)) = CAFE_CHECK,
         "the message keeps the octets");
   end Test_Parse_Failure_Keeps_Octets;

   procedure Test_Long_Multibyte_Description_Intact (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the text of a user-supplied description is not governed by a test-verified LLR
      pragma Unreferenced (T);
      --  One unit: U+00E9 (C3 A9), U+20AC (E2 82 AC), U+1F600 (F0 9F 98 80): 9 octets, 3 code points.
      Unit : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Desc : String (1 .. 9 * 20_000);
   begin
      for I in 0 .. 19_999 loop
         Desc (9 * I + 1 .. 9 * I + 9) := Unit;
      end loop;
      declare
         Opt : constant Port_Args.Argument_Access :=
           Port_Args.Create_Option (Long_Name => "port", Description => Desc, Default => 8080);
      begin
         Assert
           (Desc'Length = 180_000 and then Aclida.CLI.Arguments.Get_Description (Opt) = Desc,
            "Description should come out byte for byte, above any conversion bound");
      end;
   end Test_Long_Multibyte_Description_Intact;

   procedure Test_Create_Argument_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Port_Args.Value_Vector := Make_Port_Vector (8080, 8443);
      Port_Arg : constant Port_Args.Argument_Access :=
        Port_Args.Create_Argument (Name => To_String_Type ("ports"), Defaults => Defaults);
   begin
      Assert (Port_Args.Has_Value (Port_Arg), "Argument with defaults should have value");
      Assert (Port_Args.Value_Count (Port_Arg) = 2, "Argument should expose both default values");
      Assert (Port_Args.Get_Value_At (Port_Arg, 1) = 8080, "First default should match");
      Assert (Port_Args.Get_Value_At (Port_Arg, 2) = 8443, "Second default should match");
   end Test_Create_Argument_Default_Collection;

   procedure Test_Create_Option_Default_Collection (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: constructor state only; applying the default when no explicit value is supplied (llr_9_val.8) is
      --  not exercised
      pragma Unreferenced (T);
      Defaults : constant Port_Args.Value_Vector := Make_Port_Vector (8080, 8443);
      Port_Opt : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "ports", Defaults => Defaults);
   begin
      Assert (Port_Args.Has_Value (Port_Opt), "Option with defaults should have value");
      Assert (Port_Args.Value_Count (Port_Opt) = 2, "Option should expose both default values");
      Assert (Port_Args.Get_Value_At (Port_Opt, 1) = 8080, "First default should match");
      Assert (Port_Args.Get_Value_At (Port_Opt, 2) = 8443, "Second default should match");
   end Test_Create_Option_Default_Collection;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Validators
   ---------------------------------------------------------------------------
   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Validator_Exception_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Rejected_Value_Leaves_Argument_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Validators (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Type_Validator (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Validator Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Success'Access, AUnit.Format ("Custom validator passes valid value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Rejected_Value_Leaves_Argument_Unchanged'Access,
          AUnit.Format ("llr_9_val.32: a rejected value leaves the argument unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Validator_Exception_Is_Callback_Error'Access,
          AUnit.Format ("llr_9_val.33: an exception escaping a validator propagates")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Failure'Access, AUnit.Format ("Custom validator rejects invalid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Validators'Access, AUnit.Format ("Multiple validators applied in order")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Type_Validator'Access, AUnit.Format ("Type-level validator")));
   end Register_Tests;

   --  Custom validator: Port must be >= 1024 (non-privileged)
   function Validate_Non_Privileged (Value : Port_Number) return Validation_Result is
   begin
      if Value < 1024 then
         return Validation_Failure ("Port must be >= 1024 (non-privileged)");
      end if;
      return Validation_Success;
   end Validate_Non_Privileged;

   --  Custom validator: Port must not be 8080 (reserved for dev)
   function Validate_Not_Dev_Port (Value : Port_Number) return Validation_Result is
   begin
      if Value = 8080 then
         return Validation_Failure ("Port 8080 is reserved for development");
      end if;
      return Validation_Success;
   end Validate_Not_Dev_Port;

   procedure Test_Rejected_Value_Leaves_Argument_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Outcome  : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Port_Opt.all, "8080", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "8080 is accepted");
      Aclida.CLI.Arguments.Add_Value_From_String (Port_Opt.all, "70000", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome), "70000 is rejected by the outcome, not raised");
      Assert
        ((Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome)))
         = "value '70000' is not an integer in the range 0 .. 65535",
         "the failure carries the translated diagnostic");
      Assert (Port_Args.Get_Value (Port_Opt) = 8080, "a rejected value must not replace the stored value");
      Assert (Port_Args.Value_Count (Port_Opt) = 1, "a rejected value must not be appended");
   end Test_Rejected_Value_Leaves_Argument_Unchanged;

   function Validate_Defect (Value : Port_Number) return Validation_Result is
   begin
      if Value > 0 then
         raise Program_Error with "validator defect";
      end if;
      return Validation_Success;
   end Validate_Defect;

   procedure Test_Validator_Exception_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Result   : Validation_Result;
   begin
      Port_Args.Add_Validator (Port_Opt, Validate_Defect'Access);
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "8443");
      --  The raise is caught at the dispatch boundary: no exception leaves Validate.
      Result := Aclida.CLI.Arguments.Validate (Port_Opt);
      Assert (Validation_Results.Is_Failure (Result), "a raising validator fails closed: no value is read as valid");
      declare
         Outcome : constant Aclida.CLI.Callback_Outcome.Outcome :=
           Aclida.CLI.Arguments.Last_Validator_Outcome (Port_Opt);
      begin
         Assert
           (not Aclida.CLI.Callback_Outcome.Is_Ok (Outcome),
            "the raise is recorded on the argument, so the run reports callback-error");
         Assert
           (Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome) = "PROGRAM_ERROR",
            "the callback-error names the exception, got " & Aclida.CLI.Callback_Outcome.Exception_Name_Of (Outcome));
         Assert
           (Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome) = "validator defect",
            "the callback-error carries the exception message, got "
            & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Outcome));
      end;
      Assert
        (Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Port_Opt)),
         "a second Validate that raises again still fails closed");
      Assert
        (not Aclida.CLI.Callback_Outcome.Is_Ok (Aclida.CLI.Arguments.Last_Validator_Outcome (Port_Opt)),
         "a second Validate that raises again still records the raise");
   end Test_Validator_Exception_Is_Callback_Error;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
   begin
      Port_Args.Add_Validator (Port_Opt, Validate_Non_Privileged'Access);
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "8443");
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Port_Opt)),
         "Eligible port should pass non-privileged validation");
      Assert (Port_Args.Get_Value (Port_Opt) = 8443, "Value should be 8443");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Result   : Validation_Result;
   begin
      Port_Args.Add_Validator (Port_Opt, Validate_Non_Privileged'Access);
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "80");
      Result := Aclida.CLI.Arguments.Validate (Port_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Port 80 should fail non-privileged validation");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Port must be >= 1024 (non-privileged)",
         "the validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");
   end Test_Custom_Validator_Failure;

   procedure Test_Multiple_Validators (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Result   : Validation_Result;
   begin
      --  Add both validators
      Port_Args.Add_Validator (Port_Opt, Validate_Non_Privileged'Access);
      Port_Args.Add_Validator (Port_Opt, Validate_Not_Dev_Port'Access);

      --  Test port 80 - should fail first validator
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "80");
      Result := Aclida.CLI.Arguments.Validate (Port_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Port 80 should fail first validator");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Port must be >= 1024 (non-privileged)",
         "the first validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");

      --  Reset and test port 8080 - should pass first, fail second
      Aclida.CLI.Arguments.Reset (Port_Opt.all);
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "8080");
      Result := Aclida.CLI.Arguments.Validate (Port_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Port 8080 should fail second validator");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Port 8080 is reserved for development",
         "the later validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");

      --  Reset and test port 9000 - should pass both
      Aclida.CLI.Arguments.Reset (Port_Opt.all);
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "9000");
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Port_Opt)),
         "Port 9000 should pass both validators");
   end Test_Multiple_Validators;

   procedure Test_Type_Validator (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Port_Opt : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Result   : Validation_Result;
   begin
      --  Set type-level validator
      Port_Args.Set_Type_Validator (Port_Opt, Validate_Non_Privileged'Access);

      --  Test port 80 - should fail type validator
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "80");
      Result := Aclida.CLI.Arguments.Validate (Port_Opt);
      Assert (Validation_Results.Is_Failure (Result), "Port 80 should fail type-level validator");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)) = "Port must be >= 1024 (non-privileged)",
         "the type-level validator message must be preserved, got '"
         & (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result)))
         & "'");

      --  Reset and test port 3000 - should pass type validator
      Aclida.CLI.Arguments.Reset (Port_Opt.all);
      Aclida_Value_Support.Add_Accepted (Port_Opt.all, "3000");
      Assert
        (not Validation_Results.Is_Failure (Aclida.CLI.Arguments.Validate (Port_Opt)),
         "Port 3000 should pass type-level validator");
   end Test_Type_Validator;

   ---------------------------------------------------------------------------
   --  Test Case: Signed Integer Types
   ---------------------------------------------------------------------------
   type Signed_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Signed_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Signed_Test_Case);

   procedure Test_Negative_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Signed_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Signed Integer Type Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Signed_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Negative_Values'Access, AUnit.Format ("Parse and store negative values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Range_Description'Access, AUnit.Format ("Range description for signed type")));
   end Register_Tests;

   procedure Test_Negative_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.7
      pragma Unreferenced (T);
      Temp_Opt : Temp_Args.Argument_Access :=
        Temp_Args.Create_Option
          (Long_Name => "temperature", Short_Name => 't', Description => "Temperature in Celsius");
   begin
      --  Parse negative value
      Aclida_Value_Support.Add_Accepted (Temp_Opt.all, "-20");
      Assert (Temp_Args.Get_Value (Temp_Opt) = -20, "Value should be -20");

      --  Parse at lower bound
      Aclida_Value_Support.Add_Accepted (Temp_Opt.all, "-40");
      Assert (Temp_Args.Get_Value_At (Temp_Opt, 2) = -40, "Second value should be -40");

      --  Parse below lower bound should fail
      Assert
        (Aclida_Value_Support.Rejection_Message (Temp_Opt.all'Access, "-50")
         = "value '-50' is not an integer in the range -40 .. 85",
         "Parsing '-50' should fail (out of range)");
   end Test_Negative_Values;

   procedure Test_Range_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Range_Description string only; no help output (llr_12_help.5, llr_9_val.21) is rendered
      pragma Unreferenced (T);
      Desc     : constant Aclida.UTF_8.UTF_8_String := Temp_Args.Range_Description;
      Desc_Str : constant String := Desc;
   begin
      --  Should contain both bounds
      Assert (Desc_Str'Length > 0, "Range description should not be empty");
      --  The exact format is "-40 .. 85"
      Assert
        (Desc_Str = "-40 .. 85", String'("Temperature range should be '-40 .. 85', got '") & Desc_Str & String'("'"));
   end Test_Range_Description;

   ---------------------------------------------------------------------------
   --  Test Case: Arguments (Positional)
   ---------------------------------------------------------------------------
   type Argument_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Argument_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Test_Case);

   procedure Test_Create_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Argument_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Positional Argument Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Create_Argument'Access, AUnit.Format ("Create positional argument")));
   end Register_Tests;

   procedure Test_Create_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the positional-argument factory surface is not governed by a test-verified LLR
      pragma Unreferenced (T);
      Pct_Arg : constant Percent_Args.Argument_Access :=
        Percent_Args.Create_Argument (Name => "quality", Description => "Quality percentage (0-100)");
   begin
      Assert (Aclida.CLI.Arguments.Get_Name (Pct_Arg) = "quality", "Name should be 'quality'");
   end Test_Create_Argument;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   ---------------------------------------------------------------------------
   --  Test Case: Raw Values of Environment Variables, Other Kinds and Defaults
   ---------------------------------------------------------------------------
   type Raw_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case);

   procedure Test_Raw_Value_Of_Environment_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Of_Default_Is_Rendered_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Values_Of_Each_Kind (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Raw_Value_At_Received (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Raw_Value_At_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Raw_Value_At_Without_Default_Count (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integer Raw Values of Environment, Other Kinds and Defaults");
   end Name;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Value_Of_Environment_Keeps_Octets'Access,
          AUnit.Format ("Raw value of an environment variable is its received octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Value_Of_Default_Is_Rendered_Text'Access,
          AUnit.Format ("Raw value of a default is its rendered text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Raw_Is_Not_Absence'Access,
          AUnit.Format ("An empty received raw value is kept, not replaced by the default text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Values_Of_Each_Kind'Access,
          AUnit.Format ("Raw values of an argument, an option and an environment variable keep their octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Values_Of_Foreign_Handle_Is_Empty'Access,
          AUnit.Format ("Raw values of a handle of another kind are empty")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Raw_Value_At_Received'Access, AUnit.Format ("Get_Raw_Value_At gives the received octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Get_Raw_Value_At_Default'Access, AUnit.Format ("Get_Raw_Value_At gives the rendered default")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Get_Raw_Value_At_Without_Default_Count'Access,
          AUnit.Format ("Get_Raw_Value_At without a default count gives the empty raw value")));
   end Register_Tests;

   --  The received octets of an environment variable are its raw value (llr_17_env.35).
   procedure Test_Raw_Value_Of_Environment_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.35
      pragma Unreferenced (T);
      Environment_Arg : constant Port_Args.Argument_Access :=
        Port_Args.Create_Environment_Variable (Name => To_String_Type ("PORT"));
      Outcome         : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Environment_Arg.all, "8080", "08080", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert (Port_Args.Get_Value (Environment_Arg) = Port_Number'(8080), "The environment must store 8080");
      Assert
        (Port_Args.Get_Raw_Value (Environment_Arg) = "08080", "The environment raw value must keep the received text");
   end Test_Raw_Value_Of_Environment_Keeps_Octets;

   --  A default has no received octets: its raw value is the text its default renders (llr_8_parse.60).
   procedure Test_Raw_Value_Of_Default_Is_Rendered_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Default_Option : constant Port_Args.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Default => 8080);
   begin
      Assert
        (Port_Args.Get_Raw_Value (Default_Option) = "8080", "The raw value of a default must be its rendered text");
   end Test_Raw_Value_Of_Default_Is_Rendered_Text;

   --  A stored raw value that is empty is a received value: the default does not replace it (llr_8_parse.58).
   procedure Test_Empty_Raw_Is_Not_Absence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Option_Arg : constant Aclida.CLI.Arguments.Argument_Access :=
        Port_Args.Create_Option (Long_Name => "port", Default => 8080);
      Outcome    : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Option_Arg.all, "9000", "", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Port_Args.Get_Value (Option_Arg) = 9000, "the option must store 9000");
      Assert
        (Port_Args.Get_Raw_Value (Option_Arg) = "", "An empty received raw value must not become the default text");
      declare
         Raw_Values : constant Aclida.CLI.Native_Vectors.Vector := Port_Args.Get_Raw_Values (Option_Arg);
      begin
         Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raw_Values)) = 1, "Get_Raw_Values must hold one raw value");
         Assert (Aclida.CLI.Native_Vectors.Element (Raw_Values, 1) = "", "Get_Raw_Values must hold an empty raw value");
      end;
   end Test_Empty_Raw_Is_Not_Absence;

   --  The three kinds of this type each keep the octets they received (llr_8_parse.58).
   procedure Test_Raw_Values_Of_Each_Kind (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg        : constant Port_Args.Argument_Access := Port_Args.Create_Argument (Name => To_String_Type ("port"));
      Option_Arg : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Env_Var    : constant Port_Args.Argument_Access :=
        Port_Args.Create_Environment_Variable (Name => To_String_Type ("PORT"));
      Outcome    : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "8080", "08080", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Port_Args.Get_Raw_Value (Arg) = "08080", "The argument raw value must keep the received text");
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Option_Arg.all, "9000", "09000", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The option value must be accepted");
      Assert (Port_Args.Get_Raw_Value (Option_Arg) = "09000", "The option raw value must keep the received text");
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Env_Var.all, "7000", "07000", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert (Port_Args.Get_Raw_Value (Env_Var) = "07000", "The environment raw value must keep the received text");
   end Test_Raw_Values_Of_Each_Kind;

   --  A handle of another kind has no raw values of this type: Get_Raw_Values is empty (llr_8_parse.60).
   procedure Test_Raw_Values_Of_Foreign_Handle_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: a flag is not a value-bearing handle; no LLR states this boundary, it is not a clause
      pragma Unreferenced (T);
      Flag : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Arguments.To_Argument_Access (Aclida.CLI.Arguments.New_Flag (Long_Name => "verbose"));
      Raws : constant Aclida.CLI.Native_Vectors.Vector := Port_Args.Get_Raw_Values (Flag);
   begin
      Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 0, "A handle of another kind has no raw values");
   end Test_Raw_Values_Of_Foreign_Handle_Is_Empty;

   --  The received octets of an integer argument are its raw value at index 1 (llr_8_parse.58).
   procedure Test_Get_Raw_Value_At_Received (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Port_Args.Argument_Access := Port_Args.Create_Argument (Name => To_String_Type ("port"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, "8080", "08080", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The argument value must be accepted");
      Assert (Port_Args.Get_Raw_Value_At (Arg, 1) = "08080", "The raw value at 1 must keep the received octets");
   end Test_Get_Raw_Value_At_Received;

   --  An option without received value renders its default as raw value at index 1 (llr_8_parse.60).
   procedure Test_Get_Raw_Value_At_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Option_Arg : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port", Default => 8080);
   begin
      Assert
        (Port_Args.Get_Raw_Value_At (Option_Arg, 1) = "8080",
         "The raw value at 1 of a default must be its rendered text");
   end Test_Get_Raw_Value_At_Default;

   --  A test-only derivation whose Default_Count is 0 while its declared default still counts as a value: the
   --  last return of Get_Raw_Value_At (no received octets, no default rendering) is the empty raw value.
   type Zero_Default_Count_Option is new Port_Args.Integer_Option with null record;

   overriding
   function Default_Count (Arg : access Zero_Default_Count_Option) return Natural
   is (0);

   --  llr_8_parse.60: a value with no received octets and no rendered default has the empty raw value.
   procedure Test_Get_Raw_Value_At_Without_Default_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Base : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port", Default => 8080);
      Zero : constant Port_Args.Argument_Access :=
        new Zero_Default_Count_Option'(Port_Args.Integer_Option (Base.all) with null record);
   begin
      Assert (Port_Args.Value_Count (Zero) = 1, "the declared default still counts as the one value");
      Assert (Port_Args.Get_Raw_Value_At (Zero, 1) = "", "without default count the raw value is empty");
   end Test_Get_Raw_Value_At_Without_Default_Count;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Port_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Validator_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Signed_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Argument_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Integers_Tests;
