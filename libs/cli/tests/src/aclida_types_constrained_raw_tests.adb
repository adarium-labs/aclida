-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Raw_Tests - Raw spelling of the typed values
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Enumerations;
with String_Types;     use String_Types;

package body Aclida_Types_Constrained_Raw_Tests is

   type Byte_Value is mod 256;
   type Ratio_Value is digits 9 range 0.0 .. 100.0;
   type Step_Value is delta 0.25 range 0.0 .. 100.0;
   type Shade is (Light, Dark);

   package Bytes is new Aclida.CLI.Types.Constrained.Modular (T => Byte_Value);
   package Ratios is new Aclida.CLI.Types.Constrained.Floats (T => Ratio_Value);
   package Steps is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Step_Value);
   package Shades is new Aclida.CLI.Types.Constrained.Enumerations (T => Shade);

   type Raw_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case);

   overriding
   function Name (T : Raw_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Typed values keep their raw spelling (ADR-0045 section 4)");
   end Name;

   procedure Test_Modular_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Raw_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Default_Raw_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Enum_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Enum_Env_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   procedure Register_Tests (T : in out Raw_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Modular_Raw_Keeps_Spelling'Access, AUnit.Format ("Modular raw value keeps the spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Modular_Raw_At_Index'Access, AUnit.Format ("Modular raw values by index keep their spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Modular_Default_Raw_Is_Text'Access, AUnit.Format ("Modular default raw value is the text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Float_Raw_Keeps_Spelling'Access, AUnit.Format ("Float raw value keeps the spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Fixed_Raw_Keeps_Spelling'Access, AUnit.Format ("Fixed-point raw value keeps the spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Enum_Raw_Keeps_Spelling'Access, AUnit.Format ("Enumeration raw value keeps the spelling")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Enum_Env_Raw_Keeps_Spelling'Access,
          AUnit.Format ("Environment enumeration raw value keeps the spelling")));
   end Register_Tests;

   --  The raw value of a modular keeps the spelling the ingress received: 007 binds 7.
   procedure Test_Modular_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (modular raw value keeps the spelling)
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("byte"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("007"), "007", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "007 must be accepted");
      Assert (Bytes.Get_Value (Arg) = 7, "007 must bind 7");
      Assert (Bytes.Get_Raw_Value (Arg) = "007", "Get_Raw_Value must keep the spelling 007");
      Assert (Bytes.Get_Raw_Value (Arg)'First = 1, "Get_Raw_Value must have lower bound 1");
   end Test_Modular_Raw_Keeps_Spelling;

   --  Get_Raw_Value_At returns the spelling of each value of a multi-value modular argument.
   procedure Test_Modular_Raw_At_Index (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (modular raw values by index)
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("bytes"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("007"), "007", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("008"), "008", Outcome);
      Assert (Bytes.Get_Raw_Value_At (Arg, 1) = "007", "index 1 must keep 007");
      Assert (Bytes.Get_Raw_Value_At (Arg, 2) = "008", "index 2 must keep 008");
   end Test_Modular_Raw_At_Index;

   --  A default (not from the ingress) has the text Get_Value returns as its raw value.
   procedure Test_Modular_Default_Raw_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (default modular value: raw is the text of Get_Value)
      pragma Unreferenced (T);
      Opt : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Option (Long_Name => To_String_Type ("level"), Default => 9);
   begin
      Assert (Bytes.Get_Value (Opt) = 9, "the default must bind 9");
      Assert (Bytes.Get_Raw_Value (Opt) = "9", "a default's raw value is the text of Get_Value");
   end Test_Modular_Default_Raw_Is_Text;

   procedure Test_Float_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (float raw value keeps the spelling)
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Ratios.Create_Argument (Name => To_String_Type ("ratio"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("1.50"), "1.50", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "1.50 must be accepted");
      Assert (Ratios.Get_Raw_Value (Arg) = "1.50", "the float raw value must keep the spelling 1.50");
   end Test_Float_Raw_Keeps_Spelling;

   procedure Test_Fixed_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (fixed-point raw value keeps the spelling)
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Steps.Create_Argument (Name => To_String_Type ("step"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("2.50"), "2.50", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "2.50 must be accepted");
      Assert (Steps.Get_Raw_Value (Arg) = "2.50", "the fixed-point raw value must keep the spelling 2.50");
   end Test_Fixed_Raw_Keeps_Spelling;

   procedure Test_Enum_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (enumeration raw value keeps the spelling)
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Shades.Create_Argument (Name => To_String_Type ("shade"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("Dark"), "Dark", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "Dark must be accepted");
      Assert (Shades.Get_Value (Arg) = Dark, "Dark must bind Dark");
      Assert (Shades.Get_Raw_Value (Arg) = "Dark", "the enumeration raw value must keep the spelling Dark");
   end Test_Enum_Raw_Keeps_Spelling;

   procedure Test_Enum_Env_Raw_Keeps_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (environment enumeration raw value keeps the spelling)
      pragma Unreferenced (T);
      Env     : constant Aclida.CLI.Arguments.Argument_Access :=
        Shades.Create_Environment_Variable (Name => To_String_Type ("SHADE"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Env.all, To_String_Type ("Dark"), "Dark", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "Dark must be accepted from the environment");
      Assert (Shades.Get_Raw_Value (Env) = "Dark", "the environment raw value must keep the spelling Dark");
   end Test_Enum_Env_Raw_Keeps_Spelling;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Raw_Tests;
