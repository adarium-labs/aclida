with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
-------------------------------------------------------------------------------
--  Aclida.CLI.Arguments Test Suite - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-PARSE-010) @relation(FUNC-PARSE-016) @relation(FUNC-VAL-007)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arguments.Handle;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Value_State;
with Aclida.CLI.Arity;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Strings;

with Aclida_Value_Support;

package body Aclida_Arguments_Tests is

   package Args renames Aclida.CLI.Arguments;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Args.Argument_Access;
   use type Aclida.CLI.Value_Source.Value_Source;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Argument_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Argument_Test_Access is access all Argument_Test;

   overriding
   function Name (T : Argument_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Argument_Test);

   ---------------------------------------------------------------------------
   --  Test Procedures
   ---------------------------------------------------------------------------

   procedure Test_Group_Support (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Values_Non_ASCII_Repeats (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Flag_Count (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Get_Default_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Set_Flag_Value (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Is_Set (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Value_As_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Flag_Occurrence_Counting (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Polymorphic_Argument_Storage (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Kind_Identification (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Uniform_Handling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Handle_Is_Null_Only_For_No_Handle (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Received_Raw (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Unset_Without_Default_Raw (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Environment_Default_Raw (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Raw_Value_Absent_Rule (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Argument_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Arguments Module Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Argument_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_Group_Support'Access, AUnit.Format ("Test Group Support")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Get_Values'Access, AUnit.Format ("Test Get_Values")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Get_Values_Non_ASCII_Repeats'Access,
          AUnit.Format ("Get_Values keeps repeated non-ASCII values in order")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Handle_Is_Null_Only_For_No_Handle'Access, AUnit.Format ("Test Handle Is_Null")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Get_Flag_Count'Access, AUnit.Format ("Test Get_Flag_Count")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Get_Default_Value'Access, AUnit.Format ("Test Get_Default_Value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Set_Flag_Value'Access, AUnit.Format ("Test Set_Flag_Value")));
      AUnit.Test_Cases.Add_Routine (T, (Test_Is_Set'Access, AUnit.Format ("Test Is_Set")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Value_As_String'Access,
          AUnit.Format ("Test Default_Value_As_String"))); --  @relation(FUNC-VAL-007)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Flag_Occurrence_Counting'Access,
          AUnit.Format ("Test Flag Occurrence Counting"))); --  @relation(FUNC-PARSE-010)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Polymorphic_Argument_Storage'Access,
          AUnit.Format ("Test Polymorphic Argument Storage"))); --  @relation(FUNC-PARSE-016)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Kind_Identification'Access,
          AUnit.Format ("Test Argument Kind Identification"))); --  @relation(FUNC-PARSE-016)
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Uniform_Handling'Access, AUnit.Format ("Test Uniform Handling"))); --  @relation(FUNC-PARSE-016)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Environment_Received_Raw'Access,
          AUnit.Format ("Raw value of an environment variable is its received octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Environment_Unset_Without_Default_Raw'Access,
          AUnit.Format ("An unset environment variable without default has no raw value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Environment_Default_Raw'Access,
          AUnit.Format ("An unset environment variable with default has the rendered default as raw value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Raw_Value_Absent_Rule'Access,
          AUnit.Format ("An absent argument gives its default as raw value only when it has one")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   procedure Test_Group_Support (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Set_Group_ID/Get_Group_ID have no test-verified requirement (FUNC-ENV-012 Group_ID part dropped,
      --  ADR-0033)
      pragma Unreferenced (T);
      Arg : constant Args.Argument_Access := String_Args.Create_Argument (Name => "test", Group_ID => "mygroup");
   begin
      Assert (Args.Get_Group_ID (Arg) = "mygroup", "Group ID should be 'mygroup'");

      Args.Set_Group_ID (Arg.all, "newgroup");
      Assert (Args.Get_Group_ID (Arg) = "newgroup", "Group ID should be updated to 'newgroup'");
   end Test_Group_Support;

   --  The handle of a registered argument is captured and not null; the handle of a record that
   --  carries no argument is No_Handle, the only null handle.
   procedure Test_Handle_Is_Null_Only_For_No_Handle (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_4_handler_captured_arg_access.1
      pragma Unreferenced (T);
      package Hdl renames Aclida.CLI.Arguments.Handle;
      Arg : constant Args.Argument_Access := String_Args.Create_Argument (Name => "test");
   begin
      Assert (Hdl.Is_Null (Hdl.No_Handle), "No_Handle shall be null");
      Assert (not Hdl.Is_Null (Hdl.To_Handle (Arg)), "the handle of a registered argument shall not be null");
   end Test_Handle_Is_Null_Only_For_No_Handle;

   procedure Test_Get_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the positional value-vector accessor is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Arg : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "test", Arity_In => Aclida.CLI.Arity.One_Plus);
   begin
      --  Add multiple values
      Aclida_Value_Support.Add_Accepted (Arg.all, "value1");
      Aclida_Value_Support.Add_Accepted (Arg.all, "value2");
      Aclida_Value_Support.Add_Accepted (Arg.all, "value3");

      declare
         Values : constant Aclida.Containers.String_Vectors.Vector := Args.Get_Values (Arg);
      begin
         Assert (Natural (Aclida.Containers.String_Vectors.Length (Values)) = 3, "Should have 3 values");
         Assert (Aclida.Containers.String_Vectors.Element (Values, 1) = "value1", "First value should be 'value1'");
         Assert (Aclida.Containers.String_Vectors.Element (Values, 2) = "value2", "Second value should be 'value2'");
         Assert (Aclida.Containers.String_Vectors.Element (Values, 3) = "value3", "Third value should be 'value3'");
      end;
   end Test_Get_Values;

   procedure Test_Get_Values_Non_ASCII_Repeats (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: exact UTF-8 text of repeated non-ASCII values; the multi-value LLR is covered by Test_Get_Values
      pragma Unreferenced (T);
      Acute      : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arrow_Grin : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#E2#)
        & Character'Val (16#86#)
        & Character'Val (16#92#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Arg        : constant Args.Argument_Access := String_Args.Create_Argument (Name => "test");
   begin
      Aclida_Value_Support.Add_Accepted (Arg.all, Acute);
      Aclida_Value_Support.Add_Accepted (Arg.all, "");
      Aclida_Value_Support.Add_Accepted (Arg.all, Acute);
      Aclida_Value_Support.Add_Accepted (Arg.all, Arrow_Grin);
      declare
         Values : constant Aclida.Containers.String_Vectors.Vector := Args.Get_Values (Arg);
      begin
         Assert
           (Natural (Aclida.Containers.String_Vectors.Length (Values)) = 4,
            "four values, the repeat and the empty one included, must be kept");
         Assert
           (Aclida.Containers.String_Vectors.Element (Values, 1) = Acute, "the first value must be e-acute exactly");
         Assert
           (Aclida.Containers.String_Vectors.Element (Values, 2) = "",
            "the empty value must be kept in second position");
         Assert
           (Aclida.Containers.String_Vectors.Element (Values, 3) = Acute,
            "the repeated e-acute must be kept in third position");
         Assert
           (Aclida.Containers.String_Vectors.Element (Values, 4) = Arrow_Grin,
            "the last value must be arrow then grinning face exactly");
      end;
   end Test_Get_Values_Non_ASCII_Repeats;

   procedure Test_Get_Flag_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: unit counter without a policy; llr_8_parse.12/.35 count Repeatable occurrences via parsing
      pragma Unreferenced (T);
      Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose");
   begin
      Assert (Args.Get_Flag_Count (Flag) = 0, "Initial flag count should be 0");

      --  Simulate flag being set multiple times
      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Get_Flag_Count (Flag) = 1, "Flag count should be 1 after first set");

      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Get_Flag_Count (Flag) = 2, "Flag count should be 2 after second set");

      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Get_Flag_Count (Flag) = 3, "Flag count should be 3 after third set");
   end Test_Get_Flag_Count;

   --  @relation(FUNC-VAL-007)
   procedure Test_Get_Default_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: reads the stored default; llr_9_val.8 (applied when the value is absent) is not run
      pragma Unreferenced (T);
      Flag_False : constant Args.Flag_Access := Args.New_Flag (Long_Name => "flag1", Default_Value => False);
      Flag_True  : constant Args.Flag_Access := Args.New_Flag (Long_Name => "flag2", Default_Value => True);
   begin
      Assert (not Args.Get_Default_Value (Flag_False), "Flag with default false should return false");
      Assert (Args.Get_Default_Value (Flag_True), "Flag with default true should return true");
   end Test_Get_Default_Value;

   procedure Test_Set_Flag_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Set_Flag_Value state accessor is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => "test", Default_Value => False);
   begin
      Assert (not Args.Get_Flag (Flag), "Flag should initially be false (default)");

      Args.Set_Flag_Value (Flag.all, True);
      Assert (Args.Get_Flag (Flag), "Flag should be true after Set_Flag_Value(True)");
      Assert (Args.Get_Flag_Count (Flag) = 1, "Flag count should be 1 after setting to true");

      --  Setting to false should still mark it as set
      Args.Set_Flag_Value (Flag.all, False);
      Assert (Args.Is_Set (Flag), "Flag should be marked as set even when value is false");
      Assert (Args.Get_Flag_Count (Flag) = 1, "Flag count should remain 1 when setting to false");
   end Test_Set_Flag_Value;

   procedure Test_Is_Set (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Is_Set state accessor is not cited by a test-verified LLR
      pragma Unreferenced (T);
      Arg  : constant Args.Argument_Access := String_Args.Create_Argument (Name => "test");
      Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose");
   begin
      Assert (not Args.Is_Set (Arg), "Argument should not be set initially");
      Assert (not Args.Is_Set (Flag), "Flag should not be set initially");

      Aclida_Value_Support.Add_Accepted (Arg.all, "value");
      Assert (Args.Is_Set (Arg), "Argument should be set after adding value");

      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Is_Set (Flag), "Flag should be set after adding value");
   end Test_Is_Set;

   --  @relation(FUNC-VAL-007)
   procedure Test_Default_Value_As_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the default's string image; llr_9_val.9's help output is not rendered
      pragma Unreferenced (T);
      --  Flag with default False
      Flag_False : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose", Default_Value => False);
      --  Flag with default True
      Flag_True  : constant Args.Flag_Access := Args.New_Flag (Long_Name => "color", Default_Value => True);
      --  Argument (positional) has no default value by default
      Positional : constant Args.Argument_Access := String_Args.Create_Argument (Name => "input");
   begin
      --  Flags should return their default value as a string
      Assert
        (Args.Get_Default_Value_As_String (Flag_False) /= "",
         "Flag with default False should have non-empty default value string");
      Assert
        (Args.Get_Default_Value_As_String (Flag_True) /= "",
         "Flag with default True should have non-empty default value string");

      --  Positional argument should return empty default value string
      Assert
        (Args.Get_Default_Value_As_String (Positional) = "",
         "Positional argument should have empty default value string");

      --  Verify the actual default value strings match expected values
      Assert (Args.Get_Default_Value_As_String (Flag_False) = "false", "Flag with default False should return 'false'");
      Assert (Args.Get_Default_Value_As_String (Flag_True) = "true", "Flag with default True should return 'true'");
   end Test_Default_Value_As_String;

   --  @relation(FUNC-PARSE-010)
   procedure Test_Flag_Occurrence_Counting (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: unit counter without a policy; llr_8_parse.12/.35 count Repeatable occurrences via parsing
      pragma Unreferenced (T);
      Flag : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose", Short_Name => 'v');
   begin
      --  Initial count should be 0
      Assert (Args.Get_Flag_Count (Flag) = 0, "Initial flag count should be 0");
      Assert (not Args.Is_Set (Flag), "Flag should not be set initially");

      --  Simulate -v (first occurrence)
      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Get_Flag_Count (Flag) = 1, "Count should be 1 after -v");
      Assert (Args.Is_Set (Flag), "Flag should be set after first occurrence");

      --  Simulate -vv (second occurrence)
      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Get_Flag_Count (Flag) = 2, "Count should be 2 after -vv");

      --  Simulate -vvv (third occurrence)
      Aclida_Value_Support.Add_Accepted (Flag.all, "");
      Assert (Args.Get_Flag_Count (Flag) = 3, "Count should be 3 after -vvv");

      --  Reset should clear the count
      Args.Reset (Flag.all);
      Assert (Args.Get_Flag_Count (Flag) = 0, "Count should be 0 after reset");
      Assert (not Args.Is_Set (Flag), "Flag should not be set after reset");
   end Test_Flag_Occurrence_Counting;

   ---------------------------------------------------------------------------
   --  Test Cases - Polymorphic Argument Type Hierarchy (FUNC-PARSE-016)
   ---------------------------------------------------------------------------
   --  @relation(FUNC-PARSE-016)

   procedure Test_Polymorphic_Argument_Storage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.19
      pragma Unreferenced (T);

      --  Create different argument types.
      --  Use constrained string positional arguments plus boolean flags to
      --  verify polymorphic storage across the main hierarchy branches.
      Positional : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "input", Description => "Input file");
      Flag_1     : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Verbose mode");
      Flag_2     : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "debug", Short_Name => 'd', Description => "Debug mode");

      --  Store all in a uniform array of Argument_Access
      type Arg_Array is array (1 .. 3) of Args.Argument_Access;
      Storage : constant Arg_Array := [Positional, Args.To_Argument_Access (Flag_1), Args.To_Argument_Access (Flag_2)];
   begin
      --  All three should be stored successfully via Argument_Access
      for I in Storage'Range loop
         Assert (Storage (I) /= null, String'("Stored argument at index") & I'Image & String'(" should not be null"));
      end loop;

      --  Verify they retain their type-specific properties after polymorphic storage
      Assert (Args.Is_Argument (Storage (1)), "First element should be a positional argument");
      Assert (Args.Is_Flag (Storage (2)), "Second element should be a flag");
      Assert (Args.Is_Flag (Storage (3)), "Third element should be a flag");

      --  Verify names are preserved through polymorphic storage
      Assert (Args.Get_Name (Storage (1)) = "input", "Positional name preserved");
      Assert (Args.Get_Long_Name (Storage (2)) = "verbose", "Flag 1 long name preserved");
      Assert (Args.Get_Long_Name (Storage (3)) = "debug", "Flag 2 long name preserved");

      --  Verify descriptions are preserved through polymorphic storage
      Assert (Args.Get_Description (Storage (1)) = "Input file", "Positional desc preserved");
      Assert (Args.Get_Description (Storage (2)) = "Verbose mode", "Flag 1 desc preserved");
      Assert (Args.Get_Description (Storage (3)) = "Debug mode", "Flag 2 desc preserved");
   end Test_Polymorphic_Argument_Storage;

   procedure Test_Argument_Kind_Identification (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.19
      pragma Unreferenced (T);

      Positional  : constant Args.Argument_Access := String_Args.Create_Argument (Name => "file");
      Flag        : constant Args.Flag_Access := Args.New_Flag (Long_Name => "debug", Short_Name => 'd');
      Flag_As_Arg : constant Args.Argument_Access := Args.To_Argument_Access (Flag);

      type Arg_Array is array (1 .. 2) of Args.Argument_Access;
      Mixed : constant Arg_Array := [Positional, Flag_As_Arg];
   begin
      --  Positional: Is_Argument = True, Is_Flag = False
      Assert (Args.Is_Argument (Positional), "Positional should be identified as argument");
      Assert (not Args.Is_Flag (Positional), "Positional should not be identified as flag");

      --  Flag via Argument_Access: Is_Flag = True, Is_Argument = False
      Assert (Args.Is_Flag (Flag_As_Arg), "Flag should be identified as flag");
      Assert (not Args.Is_Argument (Flag_As_Arg), "Flag should not be identified as argument");

      --  Flag_Access overload always returns True
      Assert (Args.Is_Flag (Flag), "Flag_Access Is_Flag should always return True");

      --  Verify different argument kinds are distinguished when stored together
      Assert (Args.Is_Argument (Mixed (1)) and then not Args.Is_Flag (Mixed (1)), "First is argument, not flag");
      Assert (Args.Is_Flag (Mixed (2)) and then not Args.Is_Argument (Mixed (2)), "Second is flag, not argument");
   end Test_Argument_Kind_Identification;

   procedure Test_Uniform_Handling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.19
      pragma Unreferenced (T);

      --  Test uniform handling with constrained string positional arguments
      --  and boolean flags, which cover the main hierarchy branches.
      Positional : constant Args.Argument_Access :=
        String_Args.Create_Argument (Name => "source", Description => "Source file path");
      Flag_1     : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "force", Short_Name => 'f', Description => "Force overwrite");
      Flag_2     : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "recursive", Short_Name => 'r', Description => "Recursive mode");

      --  Store uniformly via Argument_Access
      type Arg_Array is array (1 .. 3) of Args.Argument_Access;
      All_Args : constant Arg_Array := [Positional, Args.To_Argument_Access (Flag_1), Args.To_Argument_Access (Flag_2)];
   begin
      --  Get_Name works on positional; Get_Long_Name works on flags
      Assert (Args.Get_Name (All_Args (1)) = "source", "Get_Name on positional");
      Assert (Args.Get_Long_Name (All_Args (2)) = "force", "Get_Long_Name on flag 1");
      Assert (Args.Get_Long_Name (All_Args (3)) = "recursive", "Get_Long_Name on flag 2");

      --  Get_Description works uniformly on all argument types
      Assert (Args.Get_Description (All_Args (1)) = "Source file path", "Get_Description on positional");
      Assert (Args.Get_Description (All_Args (2)) = "Force overwrite", "Get_Description on flag 1");
      Assert (Args.Get_Description (All_Args (3)) = "Recursive mode", "Get_Description on flag 2");

      --  Is_Required works uniformly (positional with default arity is required,
      --  flags are never required)
      Assert (Args.Is_Required (All_Args (1)), "Positional with default arity should be required");
      Assert (not Args.Is_Required (All_Args (2)), "Flag should not be required");
      Assert (not Args.Is_Required (All_Args (3)), "Flag should not be required");

      --  Is_Set works uniformly (all should initially be not set)
      for I in All_Args'Range loop
         Assert
           (not Args.Is_Set (All_Args (I)),
            String'("Argument at index") & I'Image & String'(" should not be set initially"));
      end loop;
   end Test_Uniform_Handling;

   --  The received octets of an environment variable are its raw value (llr_17_env.35).
   procedure Test_Environment_Received_Raw (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.35
      pragma Unreferenced (T);
      Env     : constant Args.Argument_Access := String_Args.Create_Environment_Variable (Name => "MODE");
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      --  Text (U+FFFD, EF BF BD) and received octets (FF) differ: the raw value must be the octets.
      Args.Add_Value_From_Ingress
        (Env.all,
         Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#),
         [1 => Character'Val (16#FF#)],
         Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "The environment value must be accepted");
      Assert
        (Args.Get_Raw_Value (Env) = [1 => Character'Val (16#FF#)],
         "The raw value must be the received octets, not the decoded text");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Args.Get_Raw_Values (Env))) = 1,
         "The environment must hold one raw value");
   end Test_Environment_Received_Raw;

   --  An unset environment variable without declared default is absent (llr_17_env.4: Is_Set False,
   --  Value_Source Unset), hence an empty raw value and no raw values.
   procedure Test_Environment_Unset_Without_Default_Raw (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.4
      pragma Unreferenced (T);
      Env : constant Args.Argument_Access := String_Args.Create_Environment_Variable (Name => "MODE");
   begin
      Assert (not Args.Is_Set (Env), "An unset environment without default is not set");
      Assert
        (Args.Get_Value_Source (Env) = Aclida.CLI.Value_Source.Unset,
         "An unset environment without default has the Unset source");
      Assert (Args.Get_Raw_Value (Env) = "", "An unset environment without default has an empty raw value");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Args.Get_Raw_Values (Env))) = 0,
         "An unset environment without default has no raw value");
   end Test_Environment_Unset_Without_Default_Raw;

   --  An unset environment variable with a declared default has the rendered default as raw value
   --  (llr_8_parse.60).
   procedure Test_Environment_Default_Raw (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Env : constant Args.Argument_Access :=
        String_Args.Create_Environment_Variable (Name => "MODE", Default => "fallback");
   begin
      Assert (Args.Get_Raw_Value (Env) = "fallback", "The raw value of a default must be its rendered text");
      Assert
        (Natural (Aclida.CLI.Native_Vectors.Length (Args.Get_Raw_Values (Env))) = 1,
         "A declared default must give one raw value");
   end Test_Environment_Default_Raw;

   --  The raw value of an argument without occurrence: its rendered default when it has one, else empty; an argument
   --  with an occurrence but no stored value has no default raw value (llr_8_parse.60).
   procedure Test_Raw_Value_Absent_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      With_Default : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "mode", Default => "fallback");
      Without      : constant Args.Argument_Access := String_Args.Create_Option (Long_Name => "name");
      Bare         : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "tag", Default => "fallback");
   begin
      Assert (Args.Get_Raw_Value (With_Default) = "fallback", "absent with a default: the rendered default");
      Assert (Args.Get_Raw_Value (Without) = "", "absent without a default: the empty raw value");
      Args.Set_Value_State (Bare.all, Aclida.CLI.Value_State.Bare);
      Assert (Args.Get_Raw_Value (Bare) = "", "an occurrence without a stored value: the empty raw value");
   end Test_Raw_Value_Absent_Rule;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Argument_Test_Access := new Argument_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Arguments_Tests;
