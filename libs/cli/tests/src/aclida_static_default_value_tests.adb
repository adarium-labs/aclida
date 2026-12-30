-------------------------------------------------------------------------------
--  Aclida_Static_Default_Value_Tests - Declared default application (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-007)

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Ada.Containers.Indefinite_Holders;
with Aclida.UTF_8;

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Value_Source;

with Aclida_Integration_Support;

package body Aclida_Static_Default_Value_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Ar renames Aclida.CLI.Arity;
   package Ctx renames Aclida.CLI.Context;
   package Integ renames Aclida_Integration_Support;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package VS renames Aclida.CLI.Value_Source;

   package String_Args is new Aclida.CLI.Types.Constrained.Strings;
   package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   type Port_Number is range 0 .. 65_535;
   package Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   use type Args.Nullable_Argument_Access;
   use type Root.Exit_Code;
   use type VS.Value_Source;

   ---------------------------------------------------------------------------
   --  Captured handles and what the handler observed through them
   ---------------------------------------------------------------------------

   --  The handles registered by the test running right now.  They are read
   --  in the handler through the captured handle only (ADR-0015): no
   --  name/index lookup on the execution context.
   Option_Handle     : Args.Nullable_Argument_Access := null;
   Positional_Handle : Args.Nullable_Argument_Access := null;
   Int_Option_Handle : Args.Nullable_Argument_Access := null;

   Handler_Runs     : Natural := 0;
   Option_Set       : Boolean := False;
   Option_Value     : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Option_Source    : VS.Value_Source := VS.Unset;
   Positional_Set   : Boolean := False;
   Positional_Value : Text_Holders.Holder := Text_Holders.To_Holder ("");
   Int_Option_Set   : Boolean := False;
   Int_Option_Value : Port_Number := 0;

   procedure Reset_Handler_State is
   begin
      Option_Handle := null;
      Positional_Handle := null;
      Int_Option_Handle := null;
      Handler_Runs := 0;
      Option_Set := False;
      Option_Value.Replace_Element ("");
      Option_Source := VS.Unset;
      Positional_Set := False;
      Positional_Value.Replace_Element ("");
      Int_Option_Set := False;
      Int_Option_Value := 0;
   end Reset_Handler_State;

   --  Read every handle the current test registered.  A handle left null by
   --  a test is simply not read.
   procedure Read_Defaults_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Runs := Handler_Runs + 1;

      if Option_Handle /= null then
         Option_Set := Option_Handle.Is_Set;
         if Option_Set then
            Option_Value.Replace_Element (String_Args.Get_Value (Option_Handle));
            Option_Source := Args.Get_Value_Source (Option_Handle);
         end if;
      end if;

      if Positional_Handle /= null then
         Positional_Set := Positional_Handle.Is_Set;
         if Positional_Set then
            Positional_Value.Replace_Element (String_Args.Get_Value (Positional_Handle));
         end if;
      end if;

      if Int_Option_Handle /= null then
         Int_Option_Set := Int_Option_Handle.Is_Set;
         if Int_Option_Set then
            Int_Option_Value := Int_Args.Get_Value (Int_Option_Handle);
         end if;
      end if;
   end Read_Defaults_Handler;

   function New_App return Root.Root_Command_Access
   is (Root.New_Root_Command
         (Name => "app", Description => "Static default fixture", Handler => Read_Defaults_Handler'Access));

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Static_Default_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Static_Default_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Static_Default_Test);
   overriding
   procedure Set_Up (T : in out Static_Default_Test);

   overriding
   function Name (T : Static_Default_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Static default values applied by Run (FUNC-VAL-007)");
   end Name;

   overriding
   procedure Set_Up (T : in out Static_Default_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Handler_State;
   end Set_Up;

   ---------------------------------------------------------------------------
   --  A string option: the declared default is applied when the option is
   --  absent, and the handler reads it through the captured handle.
   --  Mutation: remove the default-application branch -> the handler reads
   --  nothing and Option_Set stays False.
   --  @relation(FUNC-VAL-007)
   procedure Test_Option_Default_Applied (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output", Description => "Output", Default => "dflt");
   begin
      Option_Handle := Opt;
      Root.Add_Option (App, Opt);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "an option with a default must run; stderr: " & Run.Stderr);
      end;

      Assert (Handler_Runs = 1, "the handler must run once");
      Assert (Option_Set, "the handler must read the option as set from its declared default");
      Assert
        (Option_Value.Element = "dflt",
         "the handler must read the declared default 'dflt', got '" & Option_Value.Element & "'");
      Assert (Option_Source = VS.Default, "the value source must be Default, got " & Option_Source'Image);
   end Test_Option_Default_Applied;

   ---------------------------------------------------------------------------
   --  The same option given explicitly: the explicit value wins, not the
   --  default.
   --  Mutation: make the default override the bound value -> the handler
   --  reads "dflt" instead of "explicit".
   --  @relation(FUNC-VAL-007)
   procedure Test_Option_Explicit_Beats_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access :=
        String_Args.Create_Option (Long_Name => "output", Description => "Output", Default => "dflt");
   begin
      Option_Handle := Opt;
      Root.Add_Option (App, Opt);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--output explicit");
      begin
         Assert (Run.Code = Root.Exit_Success, "--output explicit must run; stderr: " & Run.Stderr);
      end;

      Assert (Handler_Runs = 1, "the handler must run once");
      Assert (Option_Set, "the handler must read the explicit value");
      Assert (Option_Value.Element = "explicit", "the explicit value must win, got '" & Option_Value.Element & "'");
      Assert (Option_Source = VS.CLI, "the value source must be CLI, got " & Option_Source'Image);
   end Test_Option_Explicit_Beats_Default;

   ---------------------------------------------------------------------------
   --  A positional argument with a declared default, not given: the default
   --  is applied.
   --  @relation(FUNC-VAL-007)
   procedure Test_Positional_Default_Applied (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Pos : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "input", Description => "Input", Arity_In => Ar.Optional, Default => "stdin");
   begin
      Root.Set_Direct_Mode (App);
      Positional_Handle := Pos;
      Root.Add_Argument (App, Pos);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "a positional with a default must run; stderr: " & Run.Stderr);
      end;

      Assert (Handler_Runs = 1, "the handler must run once");
      Assert (Positional_Set, "the handler must read the positional as set from its declared default");
      Assert
        (Positional_Value.Element = "stdin",
         "the handler must read the declared default 'stdin', got '" & Positional_Value.Element & "'");
   end Test_Positional_Default_Applied;

   ---------------------------------------------------------------------------
   --  The same positional given explicitly: the explicit value wins.
   --  @relation(FUNC-VAL-007)
   procedure Test_Positional_Explicit_Beats_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Pos : constant Args.Argument_Access :=
        String_Args.Create_Argument
          (Name => "input", Description => "Input", Arity_In => Ar.Optional, Default => "stdin");
   begin
      Root.Set_Direct_Mode (App);
      Positional_Handle := Pos;
      Root.Add_Argument (App, Pos);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "file.txt");
      begin
         Assert (Run.Code = Root.Exit_Success, "an explicit positional must run; stderr: " & Run.Stderr);
      end;

      Assert (Handler_Runs = 1, "the handler must run once");
      Assert (Positional_Set, "the handler must read the explicit positional");
      Assert
        (Positional_Value.Element = "file.txt",
         "the explicit positional must win, got '" & Positional_Value.Element & "'");
   end Test_Positional_Explicit_Beats_Default;

   ---------------------------------------------------------------------------
   --  A typed (Integer) option with a declared default: the default is
   --  converted and applied, and the handler reads the typed value.
   --  @relation(FUNC-VAL-007)
   procedure Test_Integer_Option_Default_Applied (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "Port", Default => 8080);
   begin
      Int_Option_Handle := Opt;
      Root.Add_Option (App, Opt);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "a typed option with a default must run; stderr: " & Run.Stderr);
      end;

      Assert (Handler_Runs = 1, "the handler must run once");
      Assert (Int_Option_Set, "the handler must read the typed option as set from its declared default");
      Assert (Int_Option_Value = 8080, "the handler must read the declared default 8080, got" & Int_Option_Value'Image);
   end Test_Integer_Option_Default_Applied;

   ---------------------------------------------------------------------------
   --  The same typed option given explicitly: the explicit value wins.
   --  @relation(FUNC-VAL-007)
   procedure Test_Integer_Option_Explicit_Beats_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => "port", Description => "Port", Default => 8080);
   begin
      Int_Option_Handle := Opt;
      Root.Add_Option (App, Opt);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--port 9090");
      begin
         Assert (Run.Code = Root.Exit_Success, "--port 9090 must run; stderr: " & Run.Stderr);
      end;

      Assert (Handler_Runs = 1, "the handler must run once");
      Assert (Int_Option_Set, "the handler must read the explicit typed value");
      Assert (Int_Option_Value = 9090, "the explicit value must win, got" & Int_Option_Value'Image);
   end Test_Integer_Option_Explicit_Beats_Default;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Static_Default_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine (T, (Test_Option_Default_Applied'Access, AUnit.Format ("Option default applied when absent")));
      Add_Routine
        (T, (Test_Option_Explicit_Beats_Default'Access, AUnit.Format ("Option explicit value beats the default")));
      Add_Routine
        (T, (Test_Positional_Default_Applied'Access, AUnit.Format ("Positional default applied when absent")));
      Add_Routine
        (T,
         (Test_Positional_Explicit_Beats_Default'Access, AUnit.Format ("Positional explicit value beats the default")));
      Add_Routine
        (T, (Test_Integer_Option_Default_Applied'Access, AUnit.Format ("Integer option default applied when absent")));
      Add_Routine
        (T,
         (Test_Integer_Option_Explicit_Beats_Default'Access,
          AUnit.Format ("Integer option explicit value beats the default")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Static_Default_Test));
      return Result;
   end Suite;

end Aclida_Static_Default_Value_Tests;
