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
with Aclida.CLI.Types.Constrained.Booleans;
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
   procedure Test_Argument_Level_Raw_Matches_Instance (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Provider_Raw_Is_Get_Value_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Provider_Text_Is_The_Received_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Env_Alias_Keeps_Received_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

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
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Level_Raw_Matches_Instance'Access,
          AUnit.Format ("Argument-level Get_Raw_Value equals the typed handle's Get_Raw_Value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Provider_Raw_Is_Get_Value_Text'Access,
          AUnit.Format ("Provider raw is the Get_Value text, first value selected")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Provider_Text_Is_The_Received_String'Access,
          AUnit.Format ("Provider text and raw are the received string; --flag=yes keeps yes")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Env_Alias_Keeps_Received_Octets'Access,
          AUnit.Format ("Environment alias X=1: raw octets 1, typed value True")));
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

   --  Aclida.CLI.Arguments.Get_Raw_Value on any handle is the raw value of its typed instance: a value received from
   --  the ingress (007 keeps its spelling; an enumeration keeps its spelling), a value not from the ingress (a provider
   --  value: its text as Get_Value renders it; a default: the default text).
   procedure Test_Argument_Level_Raw_Matches_Instance (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (argument-level raw equals the instance raw, ADR-0045 section 4)
      pragma Unreferenced (T);
      Byte_Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("byte"));
      Shade_Arg    : constant Aclida.CLI.Arguments.Argument_Access :=
        Shades.Create_Argument (Name => To_String_Type ("shade"));
      Byte_Prov    : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("provided"));
      Byte_Default : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Option (Long_Name => To_String_Type ("level"), Default => 9);
      Outcome      : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Byte_Arg.all, To_String_Type ("007"), "007", Outcome);
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Byte_Arg) = "007", "argument-level raw of 007 must be 007");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Byte_Arg) = Bytes.Get_Raw_Value (Byte_Arg),
         "argument-level raw must equal the modular instance raw");

      Aclida.CLI.Arguments.Add_Value_From_Ingress (Shade_Arg.all, To_String_Type ("Dark"), "Dark", Outcome);
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Shade_Arg) = "Dark", "argument-level raw of Dark must be Dark");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Shade_Arg) = Shades.Get_Raw_Value (Shade_Arg),
         "argument-level raw must equal the enumeration instance raw");

      Aclida.CLI.Arguments.Add_Value_From_String (Byte_Prov.all, To_String_Type ("007"), Outcome);
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Byte_Prov) = Bytes.Get_Raw_Value (Byte_Prov),
         "a provider value: argument-level raw must equal the instance raw");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Byte_Prov) = "007",
         "a provider string's raw value is the string received (007)");

      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Byte_Default) = Bytes.Get_Raw_Value (Byte_Default),
         "a default: argument-level raw must equal the instance raw");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Byte_Default) = "9", "a default's raw is the text of its default value");
   end Test_Argument_Level_Raw_Matches_Instance;

   --  A value that is not from the ingress has, as raw value, the UTF-8 of the text Get_Value renders: the same text
   --  as the same value declared as a default. The first stored value is selected, as Get_Value selects it.
   procedure Test_Provider_Raw_Is_Get_Value_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (provider raw is the text Get_Value renders, ADR-0045 section 4)
      pragma Unreferenced (T);
      Outcome : Aclida.CLI.Types.Validation_Result;
      Byte_P  : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("provided"));
      Byte_D  : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Option (Long_Name => To_String_Type ("level"), Default => 7);
      Shade_P : constant Aclida.CLI.Arguments.Argument_Access :=
        Shades.Create_Argument (Name => To_String_Type ("shade"));
      Multi   : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("bytes"));
   begin
      --  A canonical provider string has the same raw value as the default of the same value.
      Aclida.CLI.Arguments.Add_Value_From_String (Byte_P.all, To_String_Type ("7"), Outcome);
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Byte_P) = Aclida.CLI.Arguments.Get_Raw_Value (Byte_D),
         "a modular provider value must have the raw value of the same default");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Byte_P) = "7", "the modular provider raw is the string 7");

      Aclida.CLI.Arguments.Add_Value_From_String (Shade_P.all, To_String_Type ("Dark"), Outcome);
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Shade_P) = "Dark",
         "an enumeration provider string's raw value is the string received (Dark)");

      --  Selection: the first stored value, as Get_Value selects it.
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Multi.all, To_String_Type ("007"), "007", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Multi.all, To_String_Type ("008"), "008", Outcome);
      Assert (Bytes.Get_Value (Multi) = 7, "Get_Value selects the first value (7)");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Multi) = "007",
         "the argument-level raw selects the first value, as Get_Value does (007)");
   end Test_Provider_Raw_Is_Get_Value_Text;

   --  A provider string is the stored text as well as the raw value: the base text is the string received (as main
   --  stored it), and the instance Get_Value is the typed value.
   procedure Test_Provider_Text_Is_The_Received_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (provider text unchanged; raw is the string received)
      pragma Unreferenced (T);
      Outcome : Aclida.CLI.Types.Validation_Result;
      Byte    : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("byte"));
      Ratio   : constant Aclida.CLI.Arguments.Argument_Access :=
        Ratios.Create_Argument (Name => To_String_Type ("ratio"));
      Step    : constant Aclida.CLI.Arguments.Argument_Access :=
        Steps.Create_Argument (Name => To_String_Type ("step"));
      Shade   : constant Aclida.CLI.Arguments.Argument_Access :=
        Shades.Create_Argument (Name => To_String_Type ("shade"));
      Flag    : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Types.Constrained.Booleans.Create_Argument (Name => To_String_Type ("flag"));
   begin
      Aclida.CLI.Arguments.Add_Value_From_String (Byte.all, To_String_Type ("007"), Outcome);
      Assert (Aclida.CLI.Arguments.Get_Value (Byte) = "007", "the base text is 007, as stored on main");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Byte) = "007", "the argument-level raw is 007");
      Assert (Bytes.Get_Raw_Value (Byte) = "007", "the instance raw is 007");
      Assert (Bytes.Get_Value (Byte) = 7, "the instance value is 7");

      Aclida.CLI.Arguments.Add_Value_From_String (Ratio.all, To_String_Type ("1.50"), Outcome);
      Assert (Aclida.CLI.Arguments.Get_Value (Ratio) = "1.50", "the base text is 1.50");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Ratio) = "1.50", "the argument-level raw is 1.50");
      Assert (Ratios.Get_Raw_Value (Ratio) = "1.50", "the instance raw is 1.50");

      Aclida.CLI.Arguments.Add_Value_From_String (Step.all, To_String_Type ("2.50"), Outcome);
      Assert (Aclida.CLI.Arguments.Get_Value (Step) = "2.50", "the base text is 2.50");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Step) = "2.50", "the argument-level raw is 2.50");
      Assert (Steps.Get_Raw_Value (Step) = "2.50", "the instance raw is 2.50");

      Aclida.CLI.Arguments.Add_Value_From_String (Shade.all, To_String_Type ("Dark"), Outcome);
      Assert (Aclida.CLI.Arguments.Get_Value (Shade) = "Dark", "the base text is Dark");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Shade) = "Dark", "the argument-level raw is Dark");
      Assert (Shades.Get_Raw_Value (Shade) = "Dark", "the instance raw is Dark");

      --  --flag=yes from the command line: the raw value is yes, the base text is yes.
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Flag.all, To_String_Type ("yes"), "yes", Outcome);
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Flag) = "yes", "--flag=yes keeps the raw value yes");
      Assert (Aclida.CLI.Arguments.Get_Value (Flag) = "yes", "--flag=yes keeps the base text yes");
   end Test_Provider_Text_Is_The_Received_String;

   --  An environment alias is translated to its canonical text by the enumeration's ingress, which keeps the
   --  received octets as raw value (ADR-0045 section 4, decision A5): X=1 has the raw value 1 and the typed value True.
   procedure Test_Env_Alias_Keeps_Received_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_17_env_backlog.1 (environment alias raw octets, decision A5)
      pragma Unreferenced (T);
      Env     : constant Aclida.CLI.Arguments.Argument_Access :=
        Aclida.CLI.Types.Constrained.Booleans.Create_Environment_Variable (Name => To_String_Type ("X"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Env.all, To_String_Type ("1"), "1", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "X=1 must be accepted");
      Assert (Aclida.CLI.Types.Constrained.Booleans.Bool_Enums.Get_Value (Env), "X=1 binds the typed value True");
      Assert
        (Aclida.CLI.Arguments.Get_Raw_Value (Env) = "1",
         "the argument-level raw value of X=1 is the octets received, 1");
      Assert
        (Aclida.CLI.Types.Constrained.Booleans.Bool_Enums.Get_Raw_Value (Env) = "1",
         "the instance raw value of X=1 is the octets received, 1");
   end Test_Env_Alias_Keeps_Received_Octets;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Constrained_Raw_Tests;
