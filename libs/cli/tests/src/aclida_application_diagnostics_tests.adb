-------------------------------------------------------------------------------
--  Aclida_Application_Diagnostics_Tests - Handler diagnostics, hooks (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-DIAG-009) @relation(FUNC-DIAG-012) @relation(FUNC-HOOK-006)

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Application_Diagnostics_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Hks renames Aclida.CLI.Hooks;
   package Integ renames Aclida_Integration_Support;

   use type Root.Exit_Code;

   LF : constant String := Integ.LF;

   ---------------------------------------------------------------------------
   --  Library-level handlers and hooks
   ---------------------------------------------------------------------------

   Port : Args.Nullable_Argument_Access := null;

   procedure Report_Port_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      Aclida.CLI.Context.Report_Error (Context, Args.Argument_Access (Port), "port 80 is reserved");
   end Report_Port_Handler;

   --  "café ✓", as UTF-8 octets
   NON_ASCII_MESSAGE : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#);

   procedure Report_Non_ASCII_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      Aclida.CLI.Context.Report_Error (Context, Args.Argument_Access (Port), NON_ASCII_MESSAGE);
   end Report_Non_ASCII_Handler;

   procedure Set_Error_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      Aclida.CLI.Context.Set_Error (Context, "the service did not start");
   end Set_Error_Handler;

   Pre_Parse_Count, Post_Parse_Count, Parse_Error_Count, Finalize_Count : Natural := 0;

   procedure Count_Pre_Parse
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Pre_Parse_Count := Pre_Parse_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Pre_Parse;

   procedure Count_Post_Parse
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Post_Parse_Count := Post_Parse_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Post_Parse;

   procedure Count_Parse_Error
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Parse_Error_Count := Parse_Error_Count + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Parse_Error;

   --  The outcome On_Finalize sees (FUNC-HOOK-006): exit code and error.
   Finalize_Exit_Code : Integer := -1;
   Finalize_Has_Error : Boolean := False;

   procedure Count_Finalize
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Finalize_Count := Finalize_Count + 1;
      Finalize_Exit_Code := Aclida.CLI.Context.Get_Exit_Code (Context);
      Finalize_Has_Error := Aclida.CLI.Context.Has_Error (Context);
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Finalize;

   function New_Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_Plain_App;

   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert
        (Actual = Expected, Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Actual & "]");
   end Assert_Text;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Application_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Application_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Application_Test);
   overriding
   procedure Set_Up (T : in out Application_Test);
   overriding
   procedure Tear_Down (T : in out Application_Test);

   overriding
   function Name (T : Application_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Diagnostics: handlers, deprecation, hooks (FUNC-DIAG-009/012)");
   end Name;

   overriding
   procedure Set_Up (T : in out Application_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Integ.Use_No_Color;
      Pre_Parse_Count := 0;
      Post_Parse_Count := 0;
      Parse_Error_Count := 0;
      Finalize_Count := 0;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Application_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   --  FUNC-DIAG-009 AC1: Report_Error on a captured handle
   procedure Test_Report_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Port := Args.Nullable_Argument_Access (String_Args.Create_Option (Long_Name => "port", Description => "port"));
      Root.Add_Option (App, Args.Argument_Access (Port));
      Root.Set_Handler (App, Report_Port_Handler'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--port 80");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "an application error exits 2, got" & Run.Code'Image);
         Assert_Text
           (Run.Stderr,
            "error: port 80 is reserved" & LF & "  |" & LF & "  | app --port 80" & LF & "  |     ------ ^^" & LF,
            "Report_Error");
      end;
   end Test_Report_Error;

   --  FUNC-DIAG-009 AC1: a non-ASCII message is reported with its exact octets
   procedure Test_Report_Error_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Port := Args.Nullable_Argument_Access (String_Args.Create_Option (Long_Name => "port", Description => "port"));
      Root.Add_Option (App, Args.Argument_Access (Port));
      Root.Set_Handler (App, Report_Non_ASCII_Handler'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--port 80");
      begin
         Assert (Run.Code = Root.Exit_Usage_Error, "an application error exits 2, got" & Run.Code'Image);
         Assert_Text
           (Run.Stderr,
            "error: " & NON_ASCII_MESSAGE & LF & "  |" & LF & "  | app --port 80" & LF & "  |     ------ ^^" & LF,
            "Report_Error, non-ASCII message");
      end;
   end Test_Report_Error_Non_ASCII;

   --  A Set_Error message is a diagnostic without span, its exit code kept
   procedure Test_Set_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Set_Handler (App, Set_Error_Handler'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Failure, "Set_Error exits 1, got" & Run.Code'Image);
         Assert_Text (Run.Stderr, "error: the service did not start" & LF, "Set_Error");
      end;
   end Test_Set_Error;

   --  FUNC-DIAG-012: a deprecated option warns, the command runs
   procedure Test_Deprecated_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
      Old : constant Args.Flag_Access := Args.New_Flag (Long_Name => "old", Description => "old flag");
   begin
      Args.Set_Deprecated (Old.all, True);
      Args.Set_Deprecation_Message (Old.all, "use --new");
      Root.Add_Flag (App, Old);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--old");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "a deprecated option still runs");
         Assert_Text
           (Run.Stderr,
            "warning: option '--old' is deprecated"
            & LF
            & "  |"
            & LF
            & "  | app --old"
            & LF
            & "  |     -----"
            & LF
            & "  = note: use --new"
            & LF,
            "deprecation warning");
      end;
   end Test_Deprecated_Option;

   --  FUNC-HOOK-006 AC1 (KI-025): parse error, then finalize; a valid run
   --  goes through On_Post_Parse and finalizes once
   procedure Test_Hooks_Dispatched (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_3_hooks.10
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_Plain_App;
   begin
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Count_Pre_Parse'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Count_Post_Parse'Access);
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Count_Parse_Error'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Count_Finalize'Access);

      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
         pragma Unreferenced (Run);
      begin
         Assert (Pre_Parse_Count = 1, "On_Pre_Parse runs once, got" & Pre_Parse_Count'Image);
         Assert (Parse_Error_Count = 1, "On_Parse_Error runs once, got" & Parse_Error_Count'Image);
         Assert (Post_Parse_Count = 0, "no On_Post_Parse after a parse error");
         Assert (Finalize_Count = 1, "On_Finalize runs after a parse error, got" & Finalize_Count'Image);
         Assert
           (Finalize_Exit_Code = 2 and then Finalize_Has_Error,
            "On_Finalize sees the usage error, got exit" & Finalize_Exit_Code'Image);
      end;

      Pre_Parse_Count := 0;
      Finalize_Count := 0;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success and then Root_Ran, "the valid run succeeds");
         Assert (Post_Parse_Count = 1, "On_Post_Parse runs once, got" & Post_Parse_Count'Image);
         Assert (Finalize_Count = 1, "On_Finalize runs once, got" & Finalize_Count'Image);
         Assert
           (Finalize_Exit_Code = 0 and then not Finalize_Has_Error,
            "On_Finalize sees a success, got exit" & Finalize_Exit_Code'Image);
      end;

      Finalize_Count := 0;
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--help");
         pragma Unreferenced (Run);
      begin
         Assert (Finalize_Count = 1, "On_Finalize runs after --help, got" & Finalize_Count'Image);
      end;
   end Test_Hooks_Dispatched;

   overriding
   procedure Register_Tests (T : in out Application_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Report_Error'Access, "Report_Error on a captured handle (DIAG-009 AC1)");
      Register_Routine (T, Test_Report_Error_Non_ASCII'Access, "Report_Error with a non-ASCII message (DIAG-009 AC1)");
      Register_Routine (T, Test_Set_Error'Access, "Set_Error message as a diagnostic");
      Register_Routine (T, Test_Deprecated_Option'Access, "Deprecated option warning (DIAG-012)");
      Register_Routine (T, Test_Hooks_Dispatched'Access, "Hook points dispatched, finalize on all paths (HOOK-006)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Application_Test));
      return Result;
   end Suite;

end Aclida_Application_Diagnostics_Tests;
