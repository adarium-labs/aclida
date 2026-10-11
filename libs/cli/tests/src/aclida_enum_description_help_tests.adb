-------------------------------------------------------------------------------
--  Aclida_Enum_Description_Help_Tests - Pipeline Regression Tests (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CE-002)

with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Enumerations;

package body Aclida_Enum_Description_Help_Tests is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  "Described" enum: descriptions registered for a subset of the values;
   --  Info deliberately has NO description so the mixed case is exercised.
   type Described_Level is (Debug, Info, Warn, Error);
   package Described_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Described_Level);

   --  "Plain" enum: never receives value descriptions, so the pipeline must
   --  keep emitting the single-line "Allowed:" fallback for it.
   type Plain_Choice is (Alpha, Beta, Gamma);
   package Plain_Enums is new Aclida.CLI.Types.Constrained.Enumerations (T => Plain_Choice);

   --  Description strings, referenced by both setup and assertions.
   Debug_Desc : constant String := "Verbose diagnostic tracing";
   Warn_Desc  : constant String := "Recoverable problems only";
   Error_Desc : constant String := "Fatal, unrecoverable failures";

   function Contains (Source : String; Pattern : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Source, Pattern) > 0;
   end Contains;

   --  Build a root command carrying an enum option whose values have
   --  registered descriptions (with one value left un-described).
   function Make_Described_Root return Root.Root_Command_Access is
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"desctool", Description => +"Enum description pipeline fixture");
   begin
      Described_Enums.Set_Value_Representation (Warn, +"warning");
      Described_Enums.Set_Value_Description (Debug, +Debug_Desc);
      Described_Enums.Set_Value_Description (Warn, +Warn_Desc);
      Described_Enums.Set_Value_Description (Error, +Error_Desc);
      --  Info intentionally left without a description.

      declare
         Level_Option : constant Args.Argument_Access :=
           Described_Enums.Create_Option (Long_Name => +"level", Description => +"Log level");
      begin
         Root.Add_Option (R, Level_Option);
      end;
      return R;
   end Make_Described_Root;

   --  Build a root command carrying an enum option WITHOUT any descriptions.
   function Make_Plain_Root return Root.Root_Command_Access is
      R : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => +"plaintool", Description => +"Plain enum pipeline fixture");
   begin
      declare
         Mode_Option : constant Args.Argument_Access :=
           Plain_Enums.Create_Option (Long_Name => +"mode", Description => +"Operating mode");
      begin
         Root.Add_Option (R, Mode_Option);
      end;
      return R;
   end Make_Plain_Root;

   procedure Test_Descriptions_Appear_In_Pipeline_Help (T : in out Enum_Desc_Help_Test) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Described_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
   begin
      Assert (Contains (Output, Debug_Desc), "Pipeline --help must contain the 'debug' value description");
      Assert (Contains (Output, Warn_Desc), "Pipeline --help must contain the 'warning' value description");
      Assert (Contains (Output, Error_Desc), "Pipeline --help must contain the 'error' value description");
      --  The detailed block emits a bare 'Allowed:' header (no trailing
      --  comma list), not the single-line 'Allowed: a, b' fallback.
      Assert
        (Contains (Output, "Allowed:"), "Pipeline --help must render the 'Allowed:' header for the detailed block");
   end Test_Descriptions_Appear_In_Pipeline_Help;

   procedure Test_All_Labels_Appear_In_Pipeline_Help (T : in out Enum_Desc_Help_Test) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Described_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
   begin
      Assert (Contains (Output, "debug"), "Detailed block must list the 'debug' label");
      Assert (Contains (Output, "info"), "Detailed block must list the 'info' label (no description)");
      Assert (Contains (Output, "warning"), "Detailed block must list the 'warning' label");
      Assert (Contains (Output, "error"), "Detailed block must list the 'error' label");
   end Test_All_Labels_Appear_In_Pipeline_Help;

   procedure Test_No_Descriptions_Single_Line_Fallback (T : in out Enum_Desc_Help_Test) is
      --@covers llr_11_constrained_enumerations.5 llr_11_constrained_enumerations.6 llr_11_constrained_enumerations.7 llr_11_constrained_enumerations.8
      --  (covers inherited from the suite banner above; review)
      pragma Unreferenced (T);
      R      : constant Root.Root_Command_Access := Make_Plain_Root;
      Output : constant String := To_Latin_1 (Root.Generate_Help (R, Width => 80));
   begin
      --  Without descriptions the pipeline keeps the single-line form, i.e.
      --  the values appear on the same line after "Allowed: ".
      Assert
        (Contains (Output, "Allowed: alpha"),
         "Enum option without descriptions must render the single-line 'Allowed: a, b, c' form");
      Assert (Contains (Output, "beta"), "Single-line fallback must include the 'beta' value");
      Assert (Contains (Output, "gamma"), "Single-line fallback must include the 'gamma' value");
   end Test_No_Descriptions_Single_Line_Fallback;

   package Caller is new AUnit.Test_Caller (Enum_Desc_Help_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test
        (Caller.Create ("Test_Descriptions_Appear_In_Pipeline_Help", Test_Descriptions_Appear_In_Pipeline_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_All_Labels_Appear_In_Pipeline_Help", Test_All_Labels_Appear_In_Pipeline_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_No_Descriptions_Single_Line_Fallback", Test_No_Descriptions_Single_Line_Fallback'Access));
      return S;
   end Suite;

end Aclida_Enum_Description_Help_Tests;
