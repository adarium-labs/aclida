-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Enumerations_Tests - Tests for Enumeration Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Arguments;
with String_Types;     use String_Types;

package body Aclida_Types_Constrained_Enumerations_Tests is

   use Aclida.CLI.Types;

   ---------------------------------------------------------------------------
   --  Custom Enumeration Types for Testing
   ---------------------------------------------------------------------------

   --  Log level enumeration
   type Log_Level is (Debug, Info, Warning, Error, Critical);

   --  Output format enumeration
   type Output_Format is (JSON, XML, CSV, Plain_Text);

   --  Compression type enumeration
   type Compression is (None, Gzip, Bzip2, Lzma);

   --  Instantiate the generic for each test type
   package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);
   package Format_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);
   package Comp_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Compression);

   ---------------------------------------------------------------------------
   --  Test Case: Log Level Operations
   ---------------------------------------------------------------------------
   type Log_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Log_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Log_Test_Case);

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Valid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Parse_Invalid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Log_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Log Level Enumeration Type Tests");
   end Name;

   procedure Register_Tests (T : in out Log_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_No_Default'Access, AUnit.Format ("Create option without default")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Create_Option_With_Default'Access, AUnit.Format ("Create option with default value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Valid_Enum'Access, AUnit.Format ("Parse valid enumeration")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Parse_Case_Insensitive'Access, AUnit.Format ("Parse case-insensitive enumeration")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Parse_Invalid_Enum'Access, AUnit.Format ("Parse invalid enumeration")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multiple_Values'Access, AUnit.Format ("Store and retrieve multiple values")));
   end Register_Tests;

   procedure Test_Create_Option_No_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Argument_Access :=
        Log_Args.Create_Option
          (Long_Name   => To_String_Type ("log-level"),
           Short_Name  => 'l',
           Description => To_String_Type ("Logging verbosity"));
   begin
      Assert (not Log_Args.Has_Value (Log_Opt), "Option without default should have no value");
      Assert (Log_Args.Value_Count (Log_Opt) = 0, "Value count should be 0");
      Assert (Aclida.CLI.Arguments.Get_Name (Log_Opt) = To_String_Type ("log-level"), "Name should be 'log-level'");
      Assert (Aclida.CLI.Arguments.Get_Short_Name (Log_Opt) = 'l', "Short name should be 'l'");
   end Test_Create_Option_No_Default;

   procedure Test_Create_Option_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Argument_Access :=
        Log_Args.Create_Option
          (Long_Name   => To_String_Type ("log-level"),
           Short_Name  => 'l',
           Description => To_String_Type ("Logging verbosity"),
           Default     => Info);
   begin
      Assert (Log_Args.Has_Value (Log_Opt), "Option with default should have a value");
      Assert (Log_Args.Value_Count (Log_Opt) = 1, "Value count should be 1");
      Assert (Log_Args.Get_Value (Log_Opt) = Info, "Default value should be Info");
   end Test_Create_Option_With_Default;

   procedure Test_Parse_Valid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => To_String_Type ("log-level"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("Warning"));
      Assert (Log_Args.Has_Value (Log_Opt), "Should have a value after successful parse");
      Assert (Log_Args.Get_Value (Log_Opt) = Warning, "Parsed value should be Warning");
   end Test_Parse_Valid_Enum;

   procedure Test_Parse_Case_Insensitive (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => To_String_Type ("log-level"));
   begin
      --  Test lowercase
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("debug"));
      Assert (Log_Args.Get_Value (Log_Opt) = Debug, "Parsed value should be Debug");

      --  Test uppercase
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("ERROR"));
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Error, "Parsed value should be Error");

      --  Test mixed case
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("CrItIcAl"));
      Assert (Log_Args.Get_Value_At (Log_Opt, 3) = Critical, "Parsed value should be Critical");
   end Test_Parse_Case_Insensitive;

   procedure Test_Parse_Invalid_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt      : Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => To_String_Type ("log-level"));
      Parse_Failed : Boolean := False;
   begin
      begin
         Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("verbose"));
      exception
         when Constraint_Error =>
            Parse_Failed := True;
      end;
      Assert (Parse_Failed, "Parsing 'verbose' should fail (not a valid enum)");
   end Test_Parse_Invalid_Enum;

   procedure Test_Multiple_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => To_String_Type ("log-level"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("debug"));
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("info"));
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("error"));

      Assert (Log_Args.Value_Count (Log_Opt) = 3, "Should have 3 values");
      Assert (Log_Args.Get_Value_At (Log_Opt, 1) = Debug, "First value should be Debug");
      Assert (Log_Args.Get_Value_At (Log_Opt, 2) = Info, "Second value should be Info");
      Assert (Log_Args.Get_Value_At (Log_Opt, 3) = Error, "Third value should be Error");
   end Test_Multiple_Values;

   ---------------------------------------------------------------------------
   --  Test Case: Custom Validators
   ---------------------------------------------------------------------------
   type Validator_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Validator_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Validator_Test_Case);

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Validator_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Custom Enumeration Validator Tests");
   end Name;

   procedure Register_Tests (T : in out Validator_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Success'Access, AUnit.Format ("Custom validator passes valid value")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Custom_Validator_Failure'Access, AUnit.Format ("Custom validator rejects invalid value")));
   end Register_Tests;

   --  Custom validator: Only allow production-safe log levels (no Debug)
   function Validate_Production_Safe (Value : Log_Level) return Validation_Result is
   begin
      if Value = Debug then
         return Validation_Failure (To_String_Type ("Debug level not allowed in production"));
      end if;
      return Validation_Success;
   end Validate_Production_Safe;

   procedure Test_Custom_Validator_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt : Log_Args.Argument_Access := Log_Args.Create_Option (Long_Name => To_String_Type ("log-level"));
   begin
      Log_Args.Add_Validator (Log_Opt, Validate_Production_Safe'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("info"));
      Aclida.CLI.Arguments.Validate (Log_Opt);
      Assert (Log_Args.Get_Value (Log_Opt) = Info, "Value should be Info");
   end Test_Custom_Validator_Success;

   procedure Test_Custom_Validator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Log_Opt           : Log_Args.Argument_Access :=
        Log_Args.Create_Option (Long_Name => To_String_Type ("log-level"));
      Validation_Failed : Boolean := False;
   begin
      Log_Args.Add_Validator (Log_Opt, Validate_Production_Safe'Access);
      Aclida.CLI.Arguments.Add_Value_From_String (Log_Opt.all, To_String_Type ("debug"));
      begin
         Aclida.CLI.Arguments.Validate (Log_Opt);
      exception
         when Constraint_Error =>
            Validation_Failed := True;
      end;
      Assert (Validation_Failed, "Debug level should fail production-safe validation");
   end Test_Custom_Validator_Failure;

   ---------------------------------------------------------------------------
   --  Test Case: Output Format Type
   ---------------------------------------------------------------------------
   type Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case);

   procedure Test_Valid_Values_Description (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Underscore_Enum (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Prefix_And_Suffix_Are_Removed (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Separator_Is_Configurable (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Explicit_Value_Representation_Is_Used (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Output Format Enumeration Type Tests");
   end Name;

   procedure Register_Tests (T : in out Format_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
         (T, (Test_Valid_Values_Description'Access, AUnit.Format ("Valid values description")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Underscore_Enum'Access, AUnit.Format ("Parse enum with underscore")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Prefix_And_Suffix_Are_Removed'Access, AUnit.Format ("Trim prefix and suffix from enum values")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Separator_Is_Configurable'Access, AUnit.Format ("Configure enum separator")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Explicit_Value_Representation_Is_Used'Access, AUnit.Format ("Use explicit enum representations")));
   end Register_Tests;

   procedure Test_Valid_Values_Description (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Desc : constant String_Type := Format_Args.Valid_Values_Description;
   begin
      Assert (Length (Desc) > 0, "Valid values description should not be empty");
   end Test_Valid_Values_Description;

   procedure Test_Underscore_Enum (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Format_Opt : Format_Args.Argument_Access := Format_Args.Create_Option (Long_Name => To_String_Type ("format"));
   begin
      --  Test parsing enum with underscore
      Aclida.CLI.Arguments.Add_Value_From_String (Format_Opt.all, To_String_Type ("plain_text"));
      Assert (Format_Args.Get_Value (Format_Opt) = Plain_Text, "Parsed value should be Plain_Text");

      --  Test uppercase with underscore
      Aclida.CLI.Arguments.Add_Value_From_String (Format_Opt.all, To_String_Type ("PLAIN_TEXT"));
      Assert (Format_Args.Value_Count (Format_Opt) = 2, "Should have 2 values after second parse");
   end Test_Underscore_Enum;

   type Protocol_Type is (Proto_HTTP_Enum_T, Proto_GRPC_Enum_T, Proto_UDP_Enum_T);
   package Protocol_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Protocol_Type);

   procedure Test_Prefix_And_Suffix_Are_Removed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Protocol_Opt : Protocol_Args.Argument_Access := Protocol_Args.Create_Option (Long_Name => To_String_Type ("protocol"));
      Desc         : String_Type;
   begin
      Protocol_Args.Reset_Representation_Configuration;
      Protocol_Args.Configure_Representation
        (Prefix => To_String_Type ("proto_"), Suffix => To_String_Type ("_enum_t"));

      Aclida.CLI.Arguments.Add_Value_From_String (Protocol_Opt.all, To_String_Type ("grpc"));
      Assert (Protocol_Args.Get_Value (Protocol_Opt) = Proto_GRPC_Enum_T, "Should parse trimmed representation");

      Desc := Protocol_Args.Valid_Values_Description;
      Assert (Desc = To_String_Type ("http, grpc, udp"), "Description should use trimmed representations");

      Protocol_Args.Reset_Representation_Configuration;
   end Test_Prefix_And_Suffix_Are_Removed;

   procedure Test_Separator_Is_Configurable (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Format_Opt : Format_Args.Argument_Access := Format_Args.Create_Option (Long_Name => To_String_Type ("format"));
   begin
      Format_Args.Reset_Representation_Configuration;
      Format_Args.Configure_Representation (Separator => '_');

      Aclida.CLI.Arguments.Add_Value_From_String (Format_Opt.all, To_String_Type ("plain_text"));
      Assert (Format_Args.Get_Value (Format_Opt) = Plain_Text, "Underscore separator should be accepted when configured");
      Assert
        (Format_Args.Valid_Values_Description = To_String_Type ("json, xml, csv, plain_text"),
         "Description should preserve underscore separator when configured");

      Format_Args.Reset_Representation_Configuration;
   end Test_Separator_Is_Configurable;

   procedure Test_Explicit_Value_Representation_Is_Used (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Comp_Opt : Comp_Args.Argument_Access := Comp_Args.Create_Option (Long_Name => To_String_Type ("compression"), Default => Gzip);
   begin
      Comp_Args.Reset_Representation_Configuration;
      Comp_Args.Set_Value_Representation (None, To_String_Type ("off"));
      Comp_Args.Set_Value_Representation (Gzip, To_String_Type ("gz"));
      Comp_Args.Set_Value_Representation (Bzip2, To_String_Type ("bz2"));
      Comp_Args.Set_Value_Representation (Lzma, To_String_Type ("lzma2"));

      Aclida.CLI.Arguments.Add_Value_From_String (Comp_Opt.all, To_String_Type ("bz2"));
      Assert (Comp_Args.Get_Value_At (Comp_Opt, 1) = Bzip2, "Explicit representation should parse to enum value");
      Assert
        (Aclida.CLI.Arguments.Get_Default_Value_As_String (Comp_Opt) = To_String_Type ("gz"),
         "Default string should use explicit representation");
      Assert
        (Comp_Args.Valid_Values_Description = To_String_Type ("off, gz, bz2, lzma2"),
         "Allowed values should use explicit representations");

      Comp_Args.Reset_Representation_Configuration;
   end Test_Explicit_Value_Representation_Is_Used;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Log_Test_Case);
      Result.Add_Test (new Validator_Test_Case);
      Result.Add_Test (new Format_Test_Case);
      return Result;
   end Suite;

end Aclida_Types_Constrained_Enumerations_Tests;
