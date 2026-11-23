-------------------------------------------------------------------------------
--  Aclida_Run_Core_Tests - Run_Core second-half behaviours (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Hooks;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Types.Constrained.Integers;

with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

package body Aclida_Run_Core_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Diag renames Aclida.CLI.Diagnostics;
   package Hks renames Aclida.CLI.Hooks;
   package Integ renames Aclida_Integration_Support;
   package Par renames Aclida.CLI.Parsing.Parser;

   use type Root.Exit_Code;

   LF : constant String := Integ.LF;

   function "+" (S : String) return String_Type renames To_String_Type;

   --  Counters and hooks, library level (access-to-subprogram values).

   Root_Calls : Natural := 0;
   Sub_Calls  : Natural := 0;

   --  What Record_Unknown observes of the collected unknown parameters.
   Seen_Unknown : Natural := 0;
   Seen_Name    : String_Type := Empty_String;
   Seen_Long    : Boolean := False;

   type Count_Number is range 1 .. 16;
   package Count_Args is new Aclida.CLI.Types.Constrained.Integers (T => Count_Number);

   procedure Count_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Root_Calls := Root_Calls + 1;
   end Count_Root;

   procedure Count_Sub (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Sub_Calls := Sub_Calls + 1;
   end Count_Sub;

   procedure Raise_On_Validation_Failure
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Program_Error with "validation boom";
   end Raise_On_Validation_Failure;

   procedure Raise_On_Validation_Success
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Program_Error with "success boom";
   end Raise_On_Validation_Success;

   procedure Raise_On_Post_Parse
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Program_Error with "post parse boom";
   end Raise_On_Post_Parse;

   procedure Reject_On_Post_Parse
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, +"post parse rejection");
      Result := Hks.Hook_Types.Hook_Error;
   end Reject_On_Post_Parse;

   function Contains (Text : String; Pattern : String) return Boolean is
     (Ada.Strings.Fixed.Index (Text, Pattern) /= 0);

   --  An application named "app" with no translation function, so that the
   --  texts asserted below are the framework's own English.
   function Plain_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end Plain_App;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------
   type Run_Core_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Run_Core_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Run_Core_Test);
   overriding
   procedure Set_Up (T : in out Run_Core_Test);
   overriding
   procedure Tear_Down (T : in out Run_Core_Test);

   overriding
   function Name (T : Run_Core_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Run_Core: deprecation, hook raise/reject, version -V (llr_15_diagnostics.12)");
   end Name;

   overriding
   procedure Set_Up (T : in out Run_Core_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Integ.Use_No_Color;
      Root_Calls := 0;
      Sub_Calls := 0;
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Run_Core_Test) is
      pragma Unreferenced (T);
   begin
      Integ.Restore_Env;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  llr_15_diagnostics.12: deprecated command on the resolved path
   ---------------------------------------------------------------------------

   --  The warning names the command as typed, a secondary span on the token,
   --  and the deprecation message as the note line.
   procedure Test_Deprecated_Command_Warns (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
      Old : Cmd.Command := Cmd.Make_Command (+"old", +"Old command");
   begin
      Cmd.Set_Deprecated (Old, +"use new");
      Root.Add_Subcommand (App, Old, Count_Sub'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "old");
      begin
         Assert (Run.Code = Root.Exit_Success, "a deprecated command still runs, got" & Run.Code'Image);
         Assert (Sub_Calls = 1, "the handler of the deprecated command runs once, got" & Sub_Calls'Image);
         Assert
           (Run.Stderr
            = "warning: command 'old' is deprecated"
              & LF
              & "  |"
              & LF
              & "  | app old"
              & LF
              & "  |     ---"
              & LF
              & "  = note: use new"
              & LF,
            "deprecated command warning, got: [" & Run.Stderr & "]");
      end;
   end Test_Deprecated_Command_Warns;

   --  No deprecation message: the warning has no note line.
   procedure Test_Deprecated_Command_Without_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
      Old : Cmd.Command := Cmd.Make_Command (+"old", +"Old command");
   begin
      Cmd.Set_Deprecated (Old);
      Root.Add_Subcommand (App, Old, Count_Sub'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "old");
      begin
         Assert (Run.Code = Root.Exit_Success, "a deprecated command still runs, got" & Run.Code'Image);
         Assert (Sub_Calls = 1, "the handler of the deprecated command runs once, got" & Sub_Calls'Image);
         Assert
           (Run.Stderr
            = "warning: command 'old' is deprecated" & LF & "  |" & LF & "  | app old" & LF & "  |     ---" & LF,
            "deprecated command warning without a note, got: [" & Run.Stderr & "]");
      end;
   end Test_Deprecated_Command_Without_Message;

   --  llr_15_diagnostics.12: "when the command line uses ... a deprecated
   --  option occurrence". A deprecated option that is not on the command line
   --  gives no warning.
   procedure Test_Deprecated_Option_Not_Given_Is_Silent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
      Old : constant Args.Flag_Access := Args.New_Flag (Long_Name => +"old", Description => +"old flag");
   begin
      Args.Set_Deprecated (Old.all, True);
      Args.Set_Deprecation_Message (Old.all, +"use --new");
      Root.Add_Flag (App, Old);
      Root.Set_Handler (App, Count_Root'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = Root.Exit_Success, "the run without the deprecated flag succeeds, got" & Run.Code'Image);
         Assert (Root_Calls = 1, "the handler runs once, got" & Root_Calls'Image);
         Assert (Run.Stderr = "", "no deprecation warning without the flag, got: [" & Run.Stderr & "]");
      end;
   end Test_Deprecated_Option_Not_Given_Is_Silent;

   --  A deprecated option without a deprecation message: the warning has no
   --  note line (the note is added only when the message is set).
   procedure Test_Deprecated_Option_Without_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_15_diagnostics.12
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
      Old : constant Args.Flag_Access := Args.New_Flag (Long_Name => +"old", Description => +"old flag");
   begin
      Args.Set_Deprecated (Old.all, True);
      Root.Add_Flag (App, Old);
      Root.Set_Handler (App, Count_Root'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--old");
      begin
         Assert (Run.Code = Root.Exit_Success, "a deprecated option still runs, got" & Run.Code'Image);
         Assert (Root_Calls = 1, "the handler runs once, got" & Root_Calls'Image);
         Assert
           (Run.Stderr
            = "warning: option '--old' is deprecated" & LF & "  |" & LF & "  | app --old" & LF & "  |     -----" & LF,
            "deprecated option warning without a note, got: [" & Run.Stderr & "]");
      end;
   end Test_Deprecated_Option_Without_Message;

   ---------------------------------------------------------------------------
   --  llr_3_hooks.2 / .18 / .14: hooks around validation and post-parse
   ---------------------------------------------------------------------------

   --  A required argument is missing (validation error); the On_Validation_Failure
   --  hook raises. The first failure keeps its usage code; the raise is reported.
   procedure Test_Validation_Failure_Hook_Raise_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      App        : constant Root.Root_Command_Access := Plain_App;
      Positional : constant Args.Argument_Access := New_Pos ("name");
   begin
      Root.Add_Argument (App, Positional);
      Root.Set_Handler (App, Count_Root'Access);
      Root.Register_Global_Hook (App, Hks.On_Validation_Failure, Raise_On_Validation_Failure'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "the validation failure keeps the usage code 2 over the raise, got" & Run.Code'Image);
         Assert
           (Contains
              (Run.Stderr,
               "error: the hook at On_Validation_Failure raised the exception 'PROGRAM_ERROR': validation boom" & LF),
            "the raised hook exception is reported: [" & Run.Stderr & "]");
      end;
   end Test_Validation_Failure_Hook_Raise_Keeps_Usage_Code;

   --  No failure recorded: a raising On_Validation_Success hook exits 3 and is
   --  reported on standard error (llr_3_hooks.2: the hooks run after validation
   --  succeeds; llr_3_hooks.18: exit 3 when the run has not already failed).
   procedure Test_Validation_Success_Hook_Raise_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.2 llr_3_hooks.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
   begin
      Root.Set_Handler (App, Count_Root'Access);
      Root.Register_Global_Hook (App, Hks.On_Validation_Success, Raise_On_Validation_Success'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = Root.Exit_Internal,
            "a raising On_Validation_Success hook exits with 3 when nothing failed, got" & Run.Code'Image);
         Assert
           (Run.Stderr
            = "error: the hook at On_Validation_Success raised the exception 'PROGRAM_ERROR': success boom" & LF,
            "the raised hook exception is reported: [" & Run.Stderr & "]");
      end;
   end Test_Validation_Success_Hook_Raise_Exits_3;

   --  A conversion error is recorded before On_Post_Parse runs; the post-parse
   --  hook raises. The recorded failure keeps its usage code (llr_3_hooks.18).
   procedure Test_Post_Parse_Raise_After_Binding_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Plain_App;
      Count : constant Args.Argument_Access := Count_Args.Create_Option (Long_Name => +"count");
   begin
      Root.Add_Option (App, Count);
      Root.Set_Handler (App, Count_Root'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raise_On_Post_Parse'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--count abc");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "the recorded conversion error keeps its usage code over the raise, got" & Run.Code'Image);
         Assert
           (Contains
              (Run.Stderr,
               "error: the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': post parse boom" & LF),
            "the raised hook exception is reported as its canonical line: [" & Run.Stderr & "]");
      end;
   end Test_Post_Parse_Raise_After_Binding_Error;

   --  A conversion error is recorded before On_Post_Parse runs; the post-parse
   --  hook rejects. The rejection does not replace the recorded usage code
   --  (llr_3_hooks.14: a rejection after a recorded failure keeps its status).
   procedure Test_Post_Parse_Reject_After_Binding_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Plain_App;
      Count : constant Args.Argument_Access := Count_Args.Create_Option (Long_Name => +"count");
   begin
      Root.Add_Option (App, Count);
      Root.Set_Handler (App, Count_Root'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reject_On_Post_Parse'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--count abc");
      begin
         Assert
           (Run.Code = Root.Exit_Usage_Error,
            "the recorded error keeps the usage code 2, not the hook rejection code, got" & Run.Code'Image);
      end;
   end Test_Post_Parse_Reject_After_Binding_Error;

   ---------------------------------------------------------------------------
   --  llr_1_cmd.15: a user-defined -V leaves the built-in version long-form only
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  llr_8_parse.40: an occurrence with no visible declaration is an unknown
   --  parameter; in Collector mode it is collected, with exit code 0.
   ---------------------------------------------------------------------------

   procedure Record_Unknown (Context : in out Ctx.Execution_Context) is
   begin
      Root_Calls := Root_Calls + 1;
      Seen_Unknown := Ctx.Unknown_Parameter_Count (Context);
      if Seen_Unknown >= 1 then
         Seen_Name := Ctx.Get_Unknown_Parameter (Context, 1).Name;
         Seen_Long := Ctx.Get_Unknown_Parameter (Context, 1).Is_Long;
      end if;
   end Record_Unknown;

   procedure Test_Collector_Collects_Undeclared_Long_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.40
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      Root.Set_Handler (App, Record_Unknown'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--bogus");
      begin
         Assert (Run.Code = Root.Exit_Success, "a collected unknown option exits 0, got" & Run.Code'Image);
         Assert (Root_Calls = 1, "the handler runs once, got" & Root_Calls'Image);
         Assert (Seen_Unknown = 1, "one unknown parameter is collected, got" & Seen_Unknown'Image);
         Assert (Seen_Name = +"bogus", "the collected name is 'bogus'");
         Assert (Seen_Long, "the collected option is a long form");
      end;
   end Test_Collector_Collects_Undeclared_Long_Option;

   --  A flag declared only on a sub-command, used at the root: out of scope,
   --  hence an unknown parameter that Collector mode collects.
   procedure Test_Collector_Collects_Out_Of_Scope_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.40
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Plain_App;
      Sub    : Cmd.Command := Cmd.Make_Command (+"sub", +"Sub command");
      Sub_Id : Cmd.Command_Id;
      Flag   : constant Args.Flag_Access := Args.New_Flag (Long_Name => +"verbose", Description => +"verbose output");
   begin
      Root.Add_Subcommand (App, Sub, Sub_Id, null);
      Root.Add_Flag (App, Sub_Id, Flag);
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      Root.Set_Handler (App, Record_Unknown'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "--verbose");
      begin
         Assert (Run.Code = Root.Exit_Success, "a collected out-of-scope flag exits 0, got" & Run.Code'Image);
         Assert (Root_Calls = 1, "the root handler runs once, got" & Root_Calls'Image);
         Assert (Seen_Unknown = 1, "one unknown parameter is collected, got" & Seen_Unknown'Image);
         Assert (Seen_Name = +"verbose", "the collected name is 'verbose'");
         Assert (Seen_Long, "the collected flag is a long form");
      end;
   end Test_Collector_Collects_Out_Of_Scope_Flag;

   ---------------------------------------------------------------------------
   --  llr_7_exit_codes.20: a translator failure that comes after the handler
   --  keeps the non-success exit code the handler chose itself.
   ---------------------------------------------------------------------------

   Probe_Msgid : constant String := "probe.fail";

   procedure Choose_Exit_Four (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Exit_Code (Context, 4);
   end Choose_Exit_Four;

   function Failing_Translate (Request : Aclida.CLI.I18n.Translation_Request) return String_Type is
   begin
      if Request.Msgid = To_String_Type (Probe_Msgid) then
         raise Program_Error with "translation boom";
      end if;
      return Request.Msgid;
   end Failing_Translate;

   procedure Translate_Probe_On_Finalize
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
      Ignored : constant String_Type := Aclida.CLI.I18n.Call_Sites.Tr (To_String_Type (Probe_Msgid), "error");
      pragma Unreferenced (Ignored);
   begin
      Result := Hks.Hook_Types.Hook_Continue;
   end Translate_Probe_On_Finalize;

   procedure Test_Translator_Failure_After_Handler_Keeps_Chosen_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
   begin
      Root.Set_Handler (App, Choose_Exit_Four'Access);
      Root.Set_Translation_Function (App, Failing_Translate'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Translate_Probe_On_Finalize'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert
           (Run.Code = 4,
            "the handler's own exit code 4 is kept over a later translator failure, got" & Run.Code'Image);
         Assert
           (Run.Stderr = "error: PROGRAM_ERROR: translation boom" & LF,
            "the translator failure is reported on stderr: [" & Run.Stderr & "]");
      end;
   end Test_Translator_Failure_After_Handler_Keeps_Chosen_Code;

   --  The finalizer reports an error whose exit code is also 4: the run exits 4
   --  and the report is written. This reaches the FALSE side of
   --  Translator_Records.Contains (the reported number is not a translator
   --  record) but does not discriminate the lowest-number rule: see the inventory.
   procedure Report_Error_On_Finalize
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      D : Diag.Diagnostic := Diag.Error ("finalizer-error", +"finalizer reported an error");
   begin
      Diag.Set_Exit_Code (D, 4);
      Ctx.Report (Context, D);
      Result := Hks.Hook_Types.Hook_Continue;
   end Report_Error_On_Finalize;

   procedure Test_Reported_Error_After_Chosen_Exit_Same_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Plain_App;
   begin
      Root.Set_Handler (App, Choose_Exit_Four'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Report_Error_On_Finalize'Access);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "");
      begin
         Assert (Run.Code = 4, "the chosen exit 4 is the run's code, got" & Run.Code'Image);
      end;
   end Test_Reported_Error_After_Chosen_Exit_Same_Code;

   ---------------------------------------------------------------------------
   --  llr_13_help_topics.9: a topic with no handler is not an error and never
   --  triggers the forgotten-handler diagnostic.
   ---------------------------------------------------------------------------

   procedure Test_Topic_Without_Handler_Is_Not_An_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_13_help_topics.9
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := Plain_App;
      Topic : Cmd.Command :=
        Cmd.Make_Topic
          (Name             => +"tutorial",
           Description      => +"Guided first steps walkthrough",
           Long_Description => +"Walkthrough text line.");
   begin
      Root.Add_Subcommand (App, Topic);
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "tutorial");
      begin
         Assert (Run.Code = Root.Exit_Success, "a topic run exits 0, got" & Run.Code'Image);
         Assert
           (Run.Stderr = "",
            "a topic is not an error (no forgotten-handler diagnostic), got: [" & Run.Stderr & "]");
      end;
   end Test_Topic_Without_Handler_Is_Not_An_Error;

   procedure Test_User_Dash_V_Takes_Precedence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.15
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := Plain_App;
      Verb : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => +"verbose", Short_Name => 'V', Description => +"verbose output");
   begin
      Root.Add_Flag (App, Verb);
      Root.Set_Handler (App, Count_Root'Access);
      --  The user-defined -V is a flag of the command line: the handler runs and
      --  the built-in version is not printed (llr_1_cmd.15: user-defined flags
      --  take precedence over built-in short forms).
      declare
         Run : constant Integ.Captured_Run := Integ.Run_Captured (App, "-V");
      begin
         Assert (Run.Code = Root.Exit_Success, "the user -V flag runs the command, got" & Run.Code'Image);
         Assert (Root_Calls = 1, "the handler runs for the user -V flag, got" & Root_Calls'Image);
         Assert (Run.Stdout = "", "the user -V flag prints no version, got: [" & Run.Stdout & "]");
      end;
   end Test_User_Dash_V_Takes_Precedence;

   overriding
   procedure Register_Tests (T : in out Run_Core_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Deprecated_Command_Warns'Access, "Deprecated command warning (DIAG-012)");
      Register_Routine
        (T, Test_Deprecated_Command_Without_Message'Access, "Deprecated command warning without a note (DIAG-012)");
      Register_Routine
        (T, Test_Deprecated_Option_Not_Given_Is_Silent'Access, "Deprecated option not given is silent (DIAG-012)");
      Register_Routine
        (T, Test_Deprecated_Option_Without_Message'Access, "Deprecated option warning without a note (DIAG-012)");
      Register_Routine
        (T,
         Test_Validation_Failure_Hook_Raise_Keeps_Usage_Code'Access,
         "Validation failure hook raise keeps usage code (HOOK-018)");
      Register_Routine
        (T, Test_Validation_Success_Hook_Raise_Exits_3'Access, "Validation success hook raise exits 3 (HOOK-018)");
      Register_Routine
        (T, Test_Post_Parse_Raise_After_Binding_Error'Access, "Post-parse raise after a recorded error (HOOK-018)");
      Register_Routine
        (T, Test_Post_Parse_Reject_After_Binding_Error'Access, "Post-parse reject after a recorded error (HOOK-014)");
      Register_Routine (T, Test_User_Dash_V_Takes_Precedence'Access, "User -V takes precedence (CMD-015)");
      Register_Routine
        (T, Test_Topic_Without_Handler_Is_Not_An_Error'Access, "Topic with no handler is not an error (HELP-TOPICS.9)");
      Register_Routine
        (T,
         Test_Reported_Error_After_Chosen_Exit_Same_Code'Access,
         "Reported error after the chosen exit, same code (EXIT-020)");
      Register_Routine
        (T,
         Test_Translator_Failure_After_Handler_Keeps_Chosen_Code'Access,
         "Translator failure after the handler keeps its code (EXIT-020)");
      Register_Routine
        (T,
         Test_Collector_Collects_Undeclared_Long_Option'Access,
         "Collector collects an undeclared option (PARSE-007)");
      Register_Routine
        (T, Test_Collector_Collects_Out_Of_Scope_Flag'Access, "Collector collects an out-of-scope flag (PARSE-027)");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Run_Core_Test));
      return Result;
   end Suite;

end Aclida_Run_Core_Tests;
