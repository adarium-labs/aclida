-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Command_Line;
with Ada.Strings.Fixed;
with Aclida.Defaults;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Completion;
with Aclida.CLI.Help;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;
with Termicap.Capabilities;
with Termicap.Dimensions;

package body Aclida_Unified_Defaults_Tests is

   use type Ada.Command_Line.Exit_Status;
   use type Aclida.Defaults.Terminal_Width_Config;
   use type Aclida.Defaults.Terminal_Width_Mode;

   package Arg renames Aclida.CLI.Arguments;
   package Comp renames Aclida.CLI.Completion;
   package Help renames Aclida.CLI.Help;
   package Integ renames Aclida_Integration_Support;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   package Caller is new AUnit.Test_Caller (Defaults_Test);

   --  Returns True when Sub appears in Text.
   --  Number of non-overlapping occurrences of Sub in Text.
   function Count_Occurrences (Text : String; Sub : String) return Natural is
      Count : Natural := 0;
      From  : Positive := Text'First;
      Pos   : Natural;
   begin
      if Sub'Length = 0 or else Text'Length = 0 then
         return 0;
      end if;
      loop
         Pos := Ada.Strings.Fixed.Index (Text (From .. Text'Last), Sub);
         exit when Pos = 0;
         Count := Count + 1;
         From := Pos + Sub'Length;
         exit when From > Text'Last;
      end loop;
      return Count;
   end Count_Occurrences;

   --  A dynamic completion provider that always returns 300 candidates.
   function Many_Candidates (Incomplete : Aclida.UTF_8.UTF_8_String) return Comp.Completion_Result is
      pragma Unreferenced (Incomplete);
      Result : Comp.Completion_Result := Comp.Empty_Result;
   begin
      for I in 1 .. 300 loop
         Comp.Append (Result, "item" & Natural'Image (I));
      end loop;
      return Result;
   end Many_Candidates;

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   procedure Test_Default_Help_Layout_Values (T : in out Defaults_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
   begin
      pragma Compile_Time_Error (not (Aclida.Defaults.Default_Indent = 2), "Default_Indent should be 2");
      pragma Compile_Time_Error (not (Aclida.Defaults.Default_Column_Gap = 2), "Default_Column_Gap should be 2");
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Default_Left_Column_Cap_Percent = 40), "Default_Left_Column_Cap_Percent should be 40");
      Assert
        (Help.Default_Help_Layout.Indent = 2
         and then Help.Default_Help_Layout.Column_Gap = 2
         and then Help.Default_Help_Layout.Left_Column_Cap_Percent = 40,
         "Default_Help_Layout should be (2, 2, 40)");
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Default_Terminal_Width.Mode = Aclida.Defaults.Auto),
           "Default_Terminal_Width should default to Auto mode");
      Assert
        (Aclida.Defaults.Default_Terminal_Width.Fallback = Termicap.Dimensions.DEFAULT_COLUMNS,
         "Default_Terminal_Width fallback should be Termicap.Dimensions.DEFAULT_COLUMNS");
   end Test_Default_Help_Layout_Values;

   procedure Test_Terminal_Width_Variable_Default (T : in out Defaults_Test) is
      --@covers llr_19_config.2
      pragma Unreferenced (T);
      Saved : constant Aclida.Defaults.Terminal_Width_Config := Aclida.Defaults.Terminal_Width;
   begin
      begin
         Assert
           (Aclida.Defaults.Terminal_Width = Aclida.Defaults.Default_Terminal_Width,
            "Terminal_Width must be initialised to Default_Terminal_Width");
      exception
         when others =>
            Aclida.Defaults.Terminal_Width := Saved;
            raise;
      end;
      Aclida.Defaults.Terminal_Width := Saved;
   end Test_Terminal_Width_Variable_Default;

   procedure Test_Resolved_Terminal_Width_Modes (T : in out Defaults_Test) is
      --@covers llr_19_config.4
      pragma Unreferenced (T);
      Saved : constant Aclida.Defaults.Terminal_Width_Config := Aclida.Defaults.Terminal_Width;
   begin
      begin
         Aclida.Defaults.Terminal_Width := (Mode => Aclida.Defaults.Forced, Value => 77);
         Assert (Aclida.Defaults.Resolved_Terminal_Width = 77, "Forced mode must return the configured value verbatim");

         Aclida.Defaults.Terminal_Width := (Mode => Aclida.Defaults.Auto, Fallback => 61);
         if not Termicap.Capabilities.Get.TTY_Stdout then
            Assert
              (Aclida.Defaults.Resolved_Terminal_Width = 61,
               "Auto mode without a TTY must return the configured fallback");
         else
            --  With a TTY, Resolved_Terminal_Width is a Positive by contract;
            --  the detected value has no portable pin beyond that subtype.
            null;
         end if;
      exception
         when others =>
            Aclida.Defaults.Terminal_Width := Saved;
            raise;
      end;
      Aclida.Defaults.Terminal_Width := Saved;
   end Test_Resolved_Terminal_Width_Modes;

   procedure Test_Terminal_Width_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.4
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Terminal width");
      Opt   : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => "verbose",
           Description =>
             ("A deliberately long option description that wraps at different column widths so the"
              & " rendered help text is not byte-identical between the narrow and the wide render"));
      Saved : constant Aclida.Defaults.Terminal_Width_Config := Aclida.Defaults.Terminal_Width;

      --  The help rendered while the forced width is 45, the configuration restored on every path.
      function Default_Help_At_Forced_45 return Aclida.UTF_8.UTF_8_String is
      begin
         Aclida.Defaults.Terminal_Width := (Mode => Aclida.Defaults.Forced, Value => 45);
         declare
            Help : constant Aclida.UTF_8.UTF_8_String := Root.Generate_Help (App);
         begin
            Aclida.Defaults.Terminal_Width := Saved;
            return Help;
         end;
      exception
         when others =>
            Aclida.Defaults.Terminal_Width := Saved;
            raise;
      end Default_Help_At_Forced_45;
   begin
      Root.Add_Option (App, Opt);
      declare
         Default_Help : constant Aclida.UTF_8.UTF_8_String := Default_Help_At_Forced_45;
         Explicit_45  : constant Aclida.UTF_8.UTF_8_String := Root.Generate_Help (App, Width => 45);
         Wide_Help    : constant Aclida.UTF_8.UTF_8_String := Root.Generate_Help (App, Width => 120);
      begin
         Assert (Default_Help = Explicit_45, "Generate_Help must derive its default width from Terminal_Width");
         Assert (Default_Help /= Wide_Help, "The Terminal_Width-driven render must be the 45-column render");
      end;
   end Test_Terminal_Width_Reaches_Help;

   procedure Test_Dynamic_Candidates_Not_Capped (T : in out Defaults_Test) is
      --@covers llr_19_config.9
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Completion");
      Opt  : constant Arg.Argument_Access := String_Args.Create_Option (Long_Name => "many", Description => "Many");
      Argv : Occ.Native.Vector := Occ.Argv ("__complete -- --many");
   begin
      Arg.Set_Completion_Provider (Opt.all, Many_Candidates'Access);
      Root.Add_Option (App, Opt);
      Occ.Native.Append (Argv, "");
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, Argv);
      begin
         Assert
           (Count_Occurrences (Run.Stdout, "item") = 300,
            "a dynamic provider's 300 candidates must all reach the completion result, got"
            & Natural'Image (Count_Occurrences (Run.Stdout, "item")));
      end;
   end Test_Dynamic_Candidates_Not_Capped;

   procedure Test_Exit_Codes (T : in out Defaults_Test) is
      --@covers llr_19_config.12
      pragma Unreferenced (T);
   begin
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Exit_Success < Aclida.Defaults.Exit_Failure),
           "Exit_Success should be less than Exit_Failure");
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Exit_Failure < Aclida.Defaults.Exit_Usage_Error),
           "Exit_Failure should be less than Exit_Usage_Error");
      pragma
        Compile_Time_Error
          (not (Aclida.Defaults.Exit_Usage_Error < Aclida.Defaults.Exit_Internal),
           "Exit_Usage_Error should be less than Exit_Internal");
   end Test_Exit_Codes;

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_Default_Help_Layout_Values", Test_Default_Help_Layout_Values'Access));
      S.Add_Test (Caller.Create ("Test_Terminal_Width_Variable_Default", Test_Terminal_Width_Variable_Default'Access));
      S.Add_Test (Caller.Create ("Test_Resolved_Terminal_Width_Modes", Test_Resolved_Terminal_Width_Modes'Access));
      S.Add_Test (Caller.Create ("Test_Terminal_Width_Reaches_Help", Test_Terminal_Width_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Dynamic_Candidates_Not_Capped", Test_Dynamic_Candidates_Not_Capped'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Codes", Test_Exit_Codes'Access));
      return S;
   end Suite;

end Aclida_Unified_Defaults_Tests;
