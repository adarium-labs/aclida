-------------------------------------------------------------------------------
--  Aclida_Captured_Run_Tests - In-process runs with captured output (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-CMD-022) @relation(FUNC-PARSE-026) @relation(FUNC-PARSE-027)
--    @relation(FUNC-SHELL-016)

with Aclida_Parse_Support;
with Aclida.UTF_8;
with Aclida.CLI.Native_Vectors;
with Aclida_Execution_Mirror;
with Ada.Calendar;
with Ada.Characters.Handling;
with Ada.Characters.Latin_1;
with Ada.Environment_Variables;
with Ada.Exceptions;
with Ada.Directories;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Execution;
with Aclida.CLI.Help;
with Aclida.CLI.Hooks;
with Aclida.CLI.Hook_Types;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Value_State;
use type Aclida.CLI.Value_State.Value_State;
with Aclida.CLI.I18n;
with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.I18n.Failure_Test_Seam;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Shortcuts;
with Aclida.Errors;
with Aclida.Terminal.Platform.Test_Seam;
with Aclida.CLI.Parsing.AST;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Parsing.Tokens;

with Aclida_Integration_Support; use Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;

with Aclida_Test_Terminal;

package body Aclida_Captured_Run_Tests is

   package Args renames Aclida.CLI.Arguments;
   package AST renames Aclida.CLI.Parsing.AST;
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Diag renames Aclida.CLI.Diagnostics;
   package Exec renames Aclida.CLI.Execution;
   package Help renames Aclida.CLI.Help;
   package Hks renames Aclida.CLI.Hooks;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Par renames Aclida.CLI.Parsing.Parser;
   package SC renames Aclida.CLI.Shortcuts;
   package Term renames Aclida_Test_Terminal;
   package Tok renames Aclida.CLI.Parsing.Tokens;

   use type Args.Nullable_Argument_Access;

   --  Section renderers that raise on the --help path (study § B.5, P7e-15b):
   --  the exception leaves Generate_Help, then Run_Core, then Run_With_Argv
   --  (llr_12_help.26). One renderer per message shape of the text helpers
   --  Message_Of / Exception_Identity_Text: empty, valid UTF-8, invalid UTF-8.
   --  Library level: access-to-subprogram values.
   Section_Shape_Error : exception;

   function Raise_Plain_Section
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      raise Section_Shape_Error with "boom";
      return Term.Empty_Buffer;  --  unreachable: silences the missing-return check
   end Raise_Plain_Section;

   function Raise_Empty_Section
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      raise Section_Shape_Error with "";
      return Term.Empty_Buffer;  --  unreachable: silences the missing-return check
   end Raise_Empty_Section;

   function Raise_Utf8_Section
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      --  "café" as UTF-8 bytes.
      raise Section_Shape_Error with "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      return Term.Empty_Buffer;  --  unreachable: silences the missing-return check
   end Raise_Utf8_Section;

   function Raise_Invalid_Utf8_Section
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return Term.Terminal_Buffer
   is
      pragma Unreferenced (Document, Section);
   begin
      --  "bad", a lone 0xFF byte, "ok", a lone 0xFE byte: not valid UTF-8.
      raise Section_Shape_Error with "bad" & Character'Val (16#FF#) & "ok" & Character'Val (16#FE#);
      return Term.Empty_Buffer;  --  unreachable: silences the missing-return check
   end Raise_Invalid_Utf8_Section;

   --  Handlers and a hook used by the Run_Core exception-path tests
   --  (llr_7_exit_codes.17). Library level: access-to-subprogram values.

   --  Raises the expected X3 value-conversion exception channel.
   procedure Raising_Constraint_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      raise Constraint_Error with "boom from handler";
   end Raising_Constraint_Handler;

   --  Raises a defect that must fail loudly.
   procedure Raising_Program_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      raise Program_Error with "loud failure";
   end Raising_Program_Handler;

   Finalize_Calls : Natural := 0;

   --  What an On_Finalize hook observes of the run (human decision 2026-11-05).
   Observed_Has_Error : Boolean := False;
   Observed_Exit      : Integer := 0;
   Observed_Message   : String_Type := To_String_Type ("");

   procedure Observe_Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Observed_Has_Error := Ctx.Has_Error (Context);
      Observed_Exit := Ctx.Get_Exit_Code (Context);
      Observed_Message := To_String_Type (Ctx.Get_Error_Message (Context));
      Result := Hks.Hook_Types.Hook_Continue;
   end Observe_Finalize_Hook;

   --  A named On_Finalize hook that reports an error on the context, then continues.
   procedure Reporting_Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Report (Context, Diag.Error ("finalizer-error", "finalizer check"));
      Result := Hks.Hook_Types.Hook_Continue;
   end Reporting_Finalize_Hook;

   procedure Count_Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Finalize_Calls := Finalize_Calls + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Finalize_Hook;

   --  A named On_Pre_Handler / On_Post_Handler hook that raises.
   procedure Raising_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Program_Error with "hook boom";
   end Raising_Named_Hook;

   --  A named hook that rejects the run with a message.
   procedure Rejecting_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Error (Context, "hook rejection check");
      Result := Hks.Hook_Types.Hook_Error;
   end Rejecting_Named_Hook;

   --  The code of the error that Reporting_Named_Hook reports: not one of the
   --  framework's own, so that no exit code is mistaken for another.
   Reported_Error_Code : constant := 42;

   --  A named hook that reports an error with its own exit code and continues.
   procedure Reporting_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      D : Diag.Diagnostic := Diag.Error ("hook-diag", "hook report check");
   begin
      Diag.Set_Exit_Code (D, Reported_Error_Code);
      Ctx.Report (Context, D);
      Result := Hks.Hook_Types.Hook_Continue;
   end Reporting_Named_Hook;

   --  A named hook that clears the reported diagnostics, then reports another error
   --  with its own exit code.
   procedure Clearing_Reporting_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      D : Diag.Diagnostic := Diag.Error ("hook-diag", "fresh hook report");
   begin
      Diag.Clear_Reported;
      Diag.Set_Exit_Code (D, Reported_Error_Code + 1);
      Ctx.Report (Context, D);
      Result := Hks.Hook_Types.Hook_Continue;
   end Clearing_Reporting_Named_Hook;

   --  The diagnostic that Saving_Reporting_Named_Hook reported, kept for later.
   Saved_Report : Diag.Diagnostic;

   --  The recording number that the last report of Reporting_Numbering_Named_Hook got.
   Observed_Report_Number : Diag.Sequence_Number := 0;

   --  A named hook that reports an error with its own exit code, keeps a copy of
   --  what it reported (with its recording number), then clears the reported list.
   procedure Saving_Reporting_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      D : Diag.Diagnostic := Diag.Error ("hook-diag", "saved hook report");
   begin
      Diag.Set_Exit_Code (D, Reported_Error_Code);
      Ctx.Report (Context, D);
      Saved_Report := Diag.Element (Diag.Reported, Diag.Length (Diag.Reported));
      Diag.Clear_Reported;
      Result := Hks.Hook_Types.Hook_Continue;
   end Saving_Reporting_Named_Hook;

   --  A named hook that reports again the copy that Saving_Reporting_Named_Hook kept.
   procedure Rereporting_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Report (Context, Saved_Report);
      Result := Hks.Hook_Types.Hook_Continue;
   end Rereporting_Named_Hook;

   --  The numbers that Replaying_Named_Hook saw: the saved copy's, and the one its
   --  report was recorded with.
   Saved_Number    : Diag.Sequence_Number := 0;
   Replayed_Number : Diag.Sequence_Number := 0;

   --  A named hook that tries to replay the copy that Saving_Reporting_Named_Hook
   --  kept, through the public list operations: it puts the copy in a list of its
   --  own (Append, Replace_Element), then reports what the list holds.
   procedure Replaying_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      Own : Diag.Diagnostic_List := Diag.Empty_List;
   begin
      Diag.Append (Own, Saved_Report);
      Diag.Replace_Element (Own, 1, Saved_Report);
      Saved_Number := Diag.Sequence (Saved_Report);
      Ctx.Report (Context, Diag.Element (Own, 1));
      Replayed_Number := Diag.Sequence (Diag.Element (Diag.Reported, Diag.Length (Diag.Reported)));
      Result := Hks.Hook_Types.Hook_Continue;
   end Replaying_Named_Hook;

   --  A named hook that reports an error and notes the number it was recorded with.
   procedure Reporting_Numbering_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Report (Context, Diag.Error ("hook-diag", "numbered hook report"));
      Observed_Report_Number := Diag.Sequence (Diag.Element (Diag.Reported, Diag.Length (Diag.Reported)));
      Result := Hks.Hook_Types.Hook_Continue;
   end Reporting_Numbering_Named_Hook;

   --  A named hook that reports an error with its own exit code (as above), then
   --  rejects the run with a message.
   procedure Reporting_Then_Rejecting_Named_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      D : Diag.Diagnostic := Diag.Error ("hook-diag", "hook report check");
   begin
      Diag.Set_Exit_Code (D, Reported_Error_Code);
      Ctx.Report (Context, D);
      Rejecting_Named_Hook (Context, Hook_Ctx, Result);
   end Reporting_Then_Rejecting_Named_Hook;

   --  A handler that chooses exit code 4 and returns normally.
   procedure Exit_Four_Program_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Exit_Code (Context, 4);
   end Exit_Four_Program_Handler;

   procedure Quiet_Program_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      null;
   end Quiet_Program_Handler;

   --  A handler that reports a failure with exit code 4, then returns normally.
   procedure Exit_Four_Error_Program_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Exit_Code (Context, 4);
      Ctx.Set_Error (Context, "handler failed");
   end Exit_Four_Error_Program_Handler;

   --  An On_Finalize hook that records its invocation and then raises
   --  (RRD-F1): proves the original exception survives a failing finalizer
   --  and the finalizer is never run twice.
   procedure Raising_Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      Finalize_Calls := Finalize_Calls + 1;
      raise Constraint_Error with "finalizer boom";
   end Raising_Finalize_Hook;

   Handler_Calls : Natural := 0;

   --  The handler of the raising-hook tests: it counts its calls.
   procedure Counting_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Handler_Calls := Handler_Calls + 1;
   end Counting_Handler;

   --  A handler that fails with its own error and exit code 4 (an earlier
   --  failure of the run).
   procedure Failing_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, "handler failed");
      Ctx.Set_Exit_Code (Context, 4);
   end Failing_Handler;

   --  A handler that reports an error diagnostic (the diagnostic-driven
   --  early-return path of Run_Core).
   procedure Reporting_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Report (Context, Diag.Error ("handler-diag", "reported failure"));
   end Reporting_Handler;

   --  A handler that succeeds but sets the former hook-exception metadata key
   --  in a different case (it must carry no meaning).
   procedure Spoofing_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Metadata (Context, "Raised-Hook-Message", "spoofed boom");
   end Spoofing_Handler;

   --  A handler that picks a non-zero exit code without setting an error.
   procedure Exit_Code_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Exit_Code (Context, 4);
   end Exit_Code_Handler;

   --  The same two spoofs on a handler that fails (Set_Error / Report).
   procedure Spoofing_Failing_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Metadata (Context, "RAISED-hook-message", "spoofed boom");
      Ctx.Set_Error (Context, "handler failed");
      Ctx.Set_Exit_Code (Context, 4);
   end Spoofing_Failing_Handler;

   procedure Spoofing_Reporting_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Metadata (Context, "raised-hook-message", "spoofed boom");
      Ctx.Report (Context, Diag.Error ("handler-diag", "reported failure"));
   end Spoofing_Reporting_Handler;

   --  Hooks that raise at the pre and post handler points (ADR-0042, § 3).
   procedure Raising_Pre_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Constraint_Error with "pre boom";
   end Raising_Pre_Hook;

   procedure Raising_Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Constraint_Error with "post boom";
   end Raising_Post_Hook;

   --  Post hooks that change the exit code and then raise: the raise discards
   --  their effect on the outcome (llr_3_hooks.18).
   procedure Zeroing_Raising_Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx, Result);
   begin
      Ctx.Set_Exit_Code (Context, 0);
      raise Constraint_Error with "post boom";
   end Zeroing_Raising_Post_Hook;

   --  A post hook that reports an error diagnostic and then raises: the
   --  report is discarded with the rest of its effects (llr_3_hooks.18).
   procedure Reporting_Raising_Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx, Result);
   begin
      Ctx.Report (Context, Diag.Error ("hook-diag", "hook reported"));
      raise Constraint_Error with "post boom";
   end Reporting_Raising_Post_Hook;

   --  A post hook that clears the reported list and then raises.
   procedure Clearing_Raising_Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      Diag.Clear_Reported;
      raise Constraint_Error with "post boom";
   end Clearing_Raising_Post_Hook;

   procedure Five_Raising_Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx, Result);
   begin
      Ctx.Set_Exit_Code (Context, 5);
      raise Constraint_Error with "post boom";
   end Five_Raising_Post_Hook;

   ---------------------------------------------------------------------------
   --  Nested-run rejection fixtures (A15): a handler, a hook and a middleware
   --  each call Run while the outer Run is in progress.  The outer parsed
   --  values are read before and after the nested call.
   ---------------------------------------------------------------------------

   --  The root the nested calls run against; set by each test before Run.
   Nested_App : Root.Root_Command_Access;

   Outer_Finalize_Calls     : Natural := 0;
   Inner_Finalize_Calls     : Natural := 0;
   Outer_Finalize_Had_Error : Boolean := False;
   Outer_Finalize_Error     : String_Type := To_String_Type ("");

   --  The nested Run's exit code and the outer option value around it.
   Nested_Inner_Code  : Root.Exit_Code := Root.Exit_Success;
   Outer_Value_Handle : Args.Nullable_Argument_Access := null;
   Outer_Read_Before  : String_Type := To_String_Type ("");
   Outer_Read_After   : String_Type := To_String_Type ("");

   --  A middleware invoked through a nested Execute_Command from the outer
   --  handler, while the outer Run is in progress.
   Mw_Engine    : Exec.Execution_Engine;
   Mw_Context   : Ctx.Execution_Context;
   Mw_Sink_Runs : Natural := 0;

   procedure Count_Outer_Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Outer_Finalize_Calls := Outer_Finalize_Calls + 1;
      Outer_Finalize_Had_Error := Ctx.Has_Error (Context);
      if Ctx.Has_Error (Context) then
         Outer_Finalize_Error := To_String_Type (Ctx.Get_Error_Message (Context));
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Outer_Finalize_Hook;

   procedure Count_Inner_Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Inner_Finalize_Calls := Inner_Finalize_Calls + 1;
      Result := Hks.Hook_Types.Hook_Continue;
   end Count_Inner_Finalize_Hook;

   procedure Capture_Outer_Before is
   begin
      if Outer_Value_Handle /= null then
         Outer_Read_Before := To_String_Type (Occ.Values_Image (Outer_Value_Handle));
      end if;
   end Capture_Outer_Before;

   procedure Capture_Outer_After is
   begin
      if Outer_Value_Handle /= null then
         Outer_Read_After := To_String_Type (Occ.Values_Image (Outer_Value_Handle));
      end if;
   end Capture_Outer_After;

   --  The nested Run every fixture triggers; it must be rejected loudly and
   --  leave the outer parsed value untouched (A15).
   procedure Call_Nested_Run is
   begin
      Capture_Outer_Before;
      Nested_Inner_Code := Root.Run (Nested_App, Occ.Argv ("inner"));
      Capture_Outer_After;
   end Call_Nested_Run;

   --  A handler that runs the nested Run, then leaks a Program_Error.
   procedure Handler_Calls_Run (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Call_Nested_Run;
      raise Program_Error with "outer boom";
   end Handler_Calls_Run;

   --  A handler that runs the nested Run, then leaks a Constraint_Error.
   procedure Handler_Calls_Run_Then_Constraint (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Call_Nested_Run;
      raise Constraint_Error with "outer constraint boom";
   end Handler_Calls_Run_Then_Constraint;

   --  An On_Pre_Handler hook that runs the nested Run.
   procedure Hook_Calls_Run
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      Call_Nested_Run;
      Result := Hks.Hook_Types.Hook_Continue;
   end Hook_Calls_Run;

   procedure Mw_Sink_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Mw_Sink_Runs := Mw_Sink_Runs + 1;
   end Mw_Sink_Handler;

   --  A middleware that runs the nested Run, then continues the chain.
   procedure Middleware_Calls_Run (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Call_Nested_Run;
      Exec.Proceed (Next, Context);
   end Middleware_Calls_Run;

   --  The outer handler runs the middleware engine (and thus
   --  Middleware_Calls_Run) while the outer Run is in progress.
   procedure Handler_Runs_Middleware (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Result : Exec.Execution_Result;
   begin
      Aclida_Execution_Mirror.Execute_Checked (Mw_Engine, Mw_Context, Result);
   end Handler_Runs_Middleware;

   --  The inner sinks of the injected-sink nested Run (A17 / RRD4-F1): a
   --  rejected nested call must write nothing there.  Aliased so they can be
   --  passed to the aliased in out sink parameters.
   Inner_Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
   Inner_Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);

   --  A handler that runs a nested Run on OTHER sinks (A17): the rejection
   --  must land on the outer run's already-active stderr, leave the inner
   --  sinks untouched, and the outer sinks must still be active afterwards.
   --  The post-nested-call warning probe makes that observable on stderr:
   --  with a wrong sink it would land in Inner_Err_Sink.
   procedure Handler_Calls_Nested_Injected_Run (Context : in out Ctx.Execution_Context) is
   begin
      Capture_Outer_Before;
      Nested_Inner_Code := Root.Run (Nested_App, Occ.Argv ("inner"), Inner_Out_Sink, Inner_Err_Sink);
      Capture_Outer_After;
      Ctx.Report (Context, Diag.Warning ("nested-sink-probe", "outer stderr still active"));
   end Handler_Calls_Nested_Injected_Run;

   --  A handler that runs a nested Run while the active translation callback
   --  raises (A17 / RRD4-F2): the fixed rejection must not consult the seam,
   --  so no exception may escape the nested call.
   procedure Handler_Calls_Nested_Run_Under_Raising_Translation (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Capture_Outer_Before;
      Nested_Inner_Code := Root.Run (Nested_App, Occ.Argv ("inner"));
      Capture_Outer_After;
   end Handler_Calls_Nested_Run_Under_Raising_Translation;

   --  A translation callback that raises on the Nth consultation (RRD2-F2):
   --  used to make the failing-finalizer report itself fail.
   Raising_Translation_At : Natural := 0;
   Translation_Calls      : Natural := 0;

   function Raising_Translation (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      Translation_Calls := Translation_Calls + 1;
      if Raising_Translation_At > 0 and then Translation_Calls >= Raising_Translation_At then
         raise Constraint_Error with "translation boom";
      end if;
      return Aclida.CLI.I18n.Msgid (Request);
   end Raising_Translation;

   use type Root.Exit_Code;

   function "+" (S : String) return String_Type renames To_String_Type;

   function Starts_With (S : String; Prefix : String) return Boolean
   is (S'Length >= Prefix'Length and then S (S'First .. S'First + Prefix'Length - 1) = Prefix);

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  Byte-exact comparison with both texts in the failure message.
   procedure Assert_Text (Actual : String; Expected : String; Label : String) is
   begin
      Assert
        (Actual = Expected, Label & ": expected" & LF & "[" & Expected & "]" & LF & "got" & LF & "[" & Actual & "]");
   end Assert_Text;

   --  The occurrence fixture root ("app", Root_Handler) without the
   --  translation spy: the spy returns msgids unsubstituted, and these tests
   --  check the text a user sees.
   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Occ.New_App;
   begin
      Root.Clear_Translation_Function (App);
      return App;
   end New_App;

   --  --output / -o, Required, arity exactly 1. With_Long => False declares
   --  -o only. The factory rejects Required with a default (FUNC-PARSE-026
   --  AC12), so the default-carrying variant is made required afterwards.
   function New_Output (With_Long : Boolean := True; With_Default : Boolean := True) return Args.Argument_Access is
      Opt : constant Args.Argument_Access :=
        (if With_Long and With_Default
         then
           Occ.String_Args.Create_Option
             (Long_Name => "output", Short_Name => 'o', Description => "Output", Default => "dflt")
         elsif With_Long
         then Occ.String_Args.Create_Option (Long_Name => "output", Short_Name => 'o', Description => "Output")
         else Occ.String_Args.Create_Option (Short_Name => 'o', Description => "Output"));
   begin
      Args.Set_Required (Args.Option'Class (Opt.all), True);
      return Opt;
   end New_Output;

   --  Run_Captured with caller-owned sinks (A17): the tests below need to
   --  inspect both the outer sinks and the inner sinks a rejected nested Run
   --  must leave untouched.
   function Run_Captured
     (App      : Root.Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Out_Sink : aliased in out Term.Terminal;
      Err_Sink : aliased in out Term.Terminal) return Captured_Run
   is
      Code     : constant Root.Exit_Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
      Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
   begin
      return
        (Out_Length => Out_Text'Length,
         Err_Length => Err_Text'Length,
         Code       => Code,
         Stdout     => Out_Text,
         Stderr     => Err_Text);
   end Run_Captured;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Integration_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Integration_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Integration_Test);
   overriding
   procedure Set_Up (T : in out Integration_Test);
   overriding
   procedure Tear_Down (T : in out Integration_Test);

   overriding
   function Name (T : Integration_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Integration: Run with captured sinks (FUNC-CMD-022)");
   end Name;

   overriding
   procedure Set_Up (T : in out Integration_Test) is
      pragma Unreferenced (T);
   begin
      Occ.Reset_Spies;
      Use_No_Color;
      Clear_Env ("APP_OUTPUT");
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Integration_Test) is
      pragma Unreferenced (T);
   begin
      Restore_Env;
      --  The runs of these tests install their translator for the process: no test
      --  of another suite may inherit it.
      Aclida.CLI.I18n.Deactivate;
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Required options: exact text (FUNC-CMD-022 AC1, FUNC-PARSE-026 AC4-6, 11)
   ---------------------------------------------------------------------------

   --  The diagnostic of "app --bogus" (FUNC-DIAG-002)
   BOGUS_BLOCK : constant String :=
     "error: unknown option '--bogus'" & LF & "  |" & LF & "  | app --bogus" & LF & "  |     ^^^^^^^" & LF;

   REQUIRED_OUTPUT : constant String :=
     "error: the option '--output' is required"
     & LF
     & "  |"
     & LF
     & "  | app"
     & LF
     & "  |    ^ add '--output' here"
     & LF;

   --  The same after the command word of "app sub"
   REQUIRED_OUTPUT_SUB : constant String :=
     "error: the option '--output' is required"
     & LF
     & "  |"
     & LF
     & "  | app sub"
     & LF
     & "  |        ^ add '--output' here"
     & LF;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-026)
   procedure Test_Required_Missing_Exact_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_8_parse.37 llr_8_parse.38
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Output);
      declare
         R : constant Captured_Run := Run_Captured (App, "");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "exit code must be Exit_Usage_Error");
         Assert_Text (R.Stderr, REQUIRED_OUTPUT, "stderr (declared default does not satisfy it)");
         Assert_Text (R.Stdout, "", "stdout");
         Assert (Occ.No_Handler_Ran, "no handler may run");
      end;
   end Test_Required_Missing_Exact_Text;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-026)
   procedure Test_Required_Missing_Without_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_8_parse.37 llr_8_parse.38
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Output (With_Default => False));
      declare
         R : constant Captured_Run := Run_Captured (App, "");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "exit code must be Exit_Usage_Error");
         Assert_Text (R.Stderr, REQUIRED_OUTPUT, "stderr");
      end;
   end Test_Required_Missing_Without_Default;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-026)
   procedure Test_Required_Missing_Short_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_8_parse.37 llr_8_parse.38
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Output (With_Long => False, With_Default => False));
      declare
         R : constant Captured_Run := Run_Captured (App, "");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "exit code must be Exit_Usage_Error");
         Assert_Text
           (R.Stderr,
            "error: the option '-o' is required" & LF & "  |" & LF & "  | app" & LF & "  |    ^ add '-o' here" & LF,
            "stderr");
      end;
   end Test_Required_Missing_Short_Only;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-026)
   procedure Test_Required_On_Parent_Of_Sub (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_8_parse.37 llr_8_parse.38
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Option (App, New_Output);
      declare
         R : constant Captured_Run := Run_Captured (App, "sub");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "exit code must be Exit_Usage_Error");
         Assert_Text (R.Stderr, REQUIRED_OUTPUT_SUB, "stderr");
         Assert (Occ.No_Handler_Ran, "neither handler may run");
      end;
      declare
         R : constant Captured_Run := Run_Captured (App, "sub --output x");
      begin
         Assert (R.Code = Root.Exit_Success, "app sub --output x must succeed; stderr: " & R.Stderr);
         Assert_Text (R.Stderr, "", "stderr of app sub --output x");
         Assert (Occ.Sub_Ran, "the sub handler must run");
      end;
   end Test_Required_On_Parent_Of_Sub;

   ---------------------------------------------------------------------------
   --  Channels (FUNC-CMD-022 AC2, AC3)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CMD-022)
   procedure Test_Help_Goes_To_Stdout (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      R   : constant Captured_Run := Run_Captured (App, "--help");
   begin
      Assert (R.Code = Root.Exit_Success, "exit code must be Exit_Success");
      Assert_Text (R.Stdout, Root.Generate_Help (App), "stdout is the root help");
      Assert_Text (R.Stderr, "", "stderr");
   end Test_Help_Goes_To_Stdout;

   --  --help wins over the required-option and the repeated-occurrence
   --  checks: each line fails without --help, and prints the root help with
   --  it, nothing on stderr and no handler (FG-5).
   procedure Test_Help_Wins_Over_Required_And_Repeat (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.52
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;

      procedure Check (Line : String; Label : String) is
         Plain  : constant Captured_Run := Run_Captured (App, Line);
         Helped : constant Captured_Run := Run_Captured (App, Line & " --help");
      begin
         Assert (Plain.Code = Root.Exit_Usage_Error, Label & ": fails without --help");
         Assert (Helped.Code = Root.Exit_Success, Label & ": --help must succeed; stderr: " & Helped.Stderr);
         Assert_Text (Helped.Stdout, Root.Generate_Help (App), Label & ": stdout is the root help");
         Assert_Text (Helped.Stderr, "", Label & ": no required / repeat diagnostic");
         Assert (Occ.No_Handler_Ran, Label & ": no handler may run");
      end Check;
   begin
      Root.Add_Option (App, New_Output (With_Default => False));
      Check ("", "required --output missing");
      Check ("--output a --output b", "Single --output repeated");
   end Test_Help_Wins_Over_Required_And_Repeat;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-027)
   procedure Test_Unknown_Option_Goes_To_Stderr (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_8_parse.40
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      R   : constant Captured_Run := Run_Captured (App, "--bogus");
   begin
      Assert (R.Code = Root.Exit_Usage_Error, "exit code must be Exit_Usage_Error");
      Assert_Text (R.Stderr, BOGUS_BLOCK, "stderr");
      Assert_Text (R.Stdout, "", "stdout");
      Assert (Occ.No_Handler_Ran, "no handler may run");
   end Test_Unknown_Option_Goes_To_Stderr;

   ---------------------------------------------------------------------------
   --  Scope of the injection (FUNC-CMD-022 AC4)
   ---------------------------------------------------------------------------

   --  After the injected run, the Argv overload writes to the process
   --  streams again: the previous capture sinks stay unchanged. The second
   --  run prints one line on the test's stderr:
   --  "error: unknown option '--sink-scope-probe'" and its command line.
   --  @relation(FUNC-CMD-022)
   procedure Test_Injection_Scoped_To_One_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Code := Root.Run (App, Occ.Argv ("--bogus"), Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Usage_Error, "injected run: Exit_Usage_Error");
      declare
         Err_Before : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert_Text (Err_Before, BOGUS_BLOCK, "injected stderr");
         Code := Root.Run (App, Occ.Argv ("--sink-scope-probe"));
         Assert (Code = Root.Exit_Usage_Error, "plain run: Exit_Usage_Error");
         Assert_Text (To_UTF_8 (Term.Captured (Err_Sink)), Err_Before, "capture sink after the plain run");
         Assert_Text (To_UTF_8 (Term.Captured (Out_Sink)), "", "capture stdout after the plain run");
      end;
   end Test_Injection_Scoped_To_One_Run;

   ---------------------------------------------------------------------------
   --  completion --install into a scratch HOME (FUNC-CMD-022 AC5,
   --  FUNC-PARSE-027 AC14, FUNC-SHELL-016)
   ---------------------------------------------------------------------------

   --  Install for Shell with HOME (and optionally XDG_CONFIG_HOME) inside a
   --  scratch directory; check the file, its content (the script that
   --  `completion <shell>` prints) and the report on stdout.
   procedure Check_Install (Shell : String; Relative_Path : String; Use_XDG_Config : Boolean := False) is
      Dir  : constant String := Make_Scratch_Dir;
      App  : constant Root.Root_Command_Access := New_App;
      Path : constant String := Dir & "/" & Relative_Path;
   begin
      Use_Scratch_Home (Dir);
      if Use_XDG_Config then
         Set_Env ("XDG_CONFIG_HOME", Dir & "/cfg");
      end if;
      declare
         Script  : constant Captured_Run := Run_Captured (App, "completion " & Shell);
         Install : constant Captured_Run := Run_Captured (App, "completion --install " & Shell);
      begin
         Assert (Script.Code = Root.Exit_Success, Shell & ": completion <shell> must succeed");
         Assert (Script.Stdout'Length > 0, Shell & ": completion <shell> prints a script");
         Assert (Install.Code = Root.Exit_Success, Shell & ": --install must succeed; stderr: " & Install.Stderr);
         Assert_Text (Install.Stderr, "", Shell & ": --install stderr");
         Assert (Ada.Directories.Exists (Path), Shell & ": script must be written to " & Path);
         Assert_Text (Read_File (Path), Script.Stdout, Shell & ": installed script (byte for byte)");
         Assert
           (Starts_With (Install.Stdout, "Installed app completions for " & Shell & ": " & Path & LF),
            Shell & ": report line; stdout was:" & LF & Install.Stdout);
      end;
      Remove_Scratch_Dir (Dir);
   exception
      when others =>
         Remove_Scratch_Dir (Dir);
         raise;
   end Check_Install;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-027) @relation(FUNC-SHELL-016)
   procedure Test_Install_Bash_Into_Scratch_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_20_shell.34
      pragma Unreferenced (T);
   begin
      Check_Install ("bash", ".local/share/bash-completion/completions/app");
   end Test_Install_Bash_Into_Scratch_Home;

   --  @relation(FUNC-CMD-022) @relation(FUNC-SHELL-016)
   procedure Test_Install_Zsh_Into_Scratch_Home (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_20_shell.34
      pragma Unreferenced (T);
   begin
      Check_Install ("zsh", ".zfunc/_app");
   end Test_Install_Zsh_Into_Scratch_Home;

   --  @relation(FUNC-CMD-022) @relation(FUNC-SHELL-016)
   procedure Test_Install_Fish_Into_Scratch_XDG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_20_shell.34
      pragma Unreferenced (T);
   begin
      Check_Install ("fish", "cfg/fish/completions/app.fish", Use_XDG_Config => True);
   end Test_Install_Fish_Into_Scratch_XDG;

   --  `completion --install` without a shell: --install is in scope at the
   --  completion level (not an unknown option); FUNC-SHELL-016 asks for the
   --  shell. Nothing is written below the scratch HOME.
   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-027) @relation(FUNC-SHELL-016)
   procedure Test_Install_Without_Shell (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16 llr_20_shell.34
      pragma Unreferenced (T);
      Dir : constant String := Make_Scratch_Dir;
      App : constant Root.Root_Command_Access := New_App;
   begin
      Use_Scratch_Home (Dir);
      declare
         R : constant Captured_Run := Run_Captured (App, "completion --install");
      begin
         Assert (R.Code = Root.Exit_Failure, "exit code must be Exit_Failure (not a usage error)");
         Assert_Text
           (R.Stderr,
            "error: the option '--install' requires a shell"
            & LF
            & "  = help: write the name of the shell: 'app completion --install bash'"
            & LF,
            "stderr");
         Assert (not Has (R.Stderr, "unknown option"), "--install is not an unknown option");
         Assert_Text (R.Stdout, "", "stdout");
         Assert
           (not Ada.Directories.Exists (Dir & "/.local") and then not Ada.Directories.Exists (Dir & "/.zfunc"),
            "nothing may be written below HOME");
      end;
      Remove_Scratch_Dir (Dir);
   exception
      when others =>
         Remove_Scratch_Dir (Dir);
         raise;
   end Test_Install_Without_Shell;

   --  @relation(FUNC-CMD-022) @relation(FUNC-PARSE-001)
   procedure Test_Too_Many_Arguments_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      N    : constant Natural := Tok.Max_Tokens + 1;
      Args : Aclida.CLI.Native_Vectors.Vector;
   begin
      for I in 1 .. N loop
         Aclida.CLI.Native_Vectors.Append (Args, "a");
      end loop;
      declare
         R : constant Captured_Run := Run_Captured (App, Args);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "past Max_Tokens must be a usage error");
         Assert (Has (R.Stderr, "too many command-line arguments"), "stderr names the failure; got: " & R.Stderr);
         Assert (Has (R.Stderr, "limit 1000"), "stderr names the limit; got: " & R.Stderr);
      end;
   end Test_Too_Many_Arguments_Is_Usage_Error;

   --  65 surplus positional operands after "--" exceed the collector
   --  capacity: the run ends with the usage-error status and the
   --  limit-naming diagnostic, without collecting any of them and without
   --  running a handler (llr_8_parse.50; RRA-F1).
   --  @relation(FUNC-PARSE-023)
   procedure Test_Collector_Surplus_Overflow_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Count : constant Natural := AST.MAX_UNKNOWN_PARAMETERS + 1;
      Args  : Aclida.CLI.Native_Vectors.Vector;
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      Aclida.CLI.Native_Vectors.Append (Args, "--");
      for I in 1 .. Count loop
         Aclida.CLI.Native_Vectors.Append (Args, "a");
      end loop;
      declare
         R : constant Captured_Run := Run_Captured (App, Args);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "a surplus load past the collector capacity is a usage error");
         Assert (Has (R.Stderr, "too many unknown parameters"), "stderr names the failure; got: " & R.Stderr);
         Assert (Has (R.Stderr, "limit 64"), "stderr names the limit; got: " & R.Stderr);
         Assert (not Occ.Root_Ran, "no handler may run on a collector overflow");
      end;
   end Test_Collector_Surplus_Overflow_Is_Usage_Error;

   --  65 out-of-scope occurrences exceed the collector capacity: same checked
   --  usage failure (llr_8_parse.50; RRA-F1).
   --  @relation(FUNC-PARSE-027)
   procedure Test_Collector_Out_Of_Scope_Overflow_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := New_App;
      Sub_Id : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Subopt : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "subopt", Description => "sub-only option");
      Count  : constant Natural := AST.MAX_UNKNOWN_PARAMETERS + 1;
      Args   : Aclida.CLI.Native_Vectors.Vector;
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      Root.Add_Option (App, Sub_Id, Subopt);
      for I in 1 .. Count loop
         Aclida.CLI.Native_Vectors.Append (Args, "--subopt");
         Aclida.CLI.Native_Vectors.Append (Args, "v");
      end loop;
      Aclida.CLI.Native_Vectors.Append (Args, "sub");
      declare
         R : constant Captured_Run := Run_Captured (App, Args);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "an out-of-scope load past the collector capacity is a usage error");
         Assert (Has (R.Stderr, "too many unknown parameters"), "stderr names the failure; got: " & R.Stderr);
         Assert (Has (R.Stderr, "limit 64"), "stderr names the limit; got: " & R.Stderr);
         Assert (not Occ.Sub_Ran, "no handler may run on a collector overflow");
      end;
   end Test_Collector_Out_Of_Scope_Overflow_Is_Usage_Error;

   --  Run a root command with a repeatable --tag option given Count times.
   --  Every occurrence is mirrored into the execution context, whose capacity
   --  is Aclida.CLI.Context.Max_Options (llr_8_parse.53).
   function Run_Tag_Occurrences (Count : Natural) return Captured_Run is
      App  : constant Root.Root_Command_Access := New_App;
      Args : Aclida.CLI.Native_Vectors.Vector;
   begin
      Root.Add_Option
        (App,
         Occ.String_Args.Create_Option
           (Long_Name => "tag", Description => "A tag", Occurrences => Aclida.CLI.Arguments.Repeatable));
      for I in 1 .. Count loop
         Aclida.CLI.Native_Vectors.Append (Args, "--tag");
         Aclida.CLI.Native_Vectors.Append (Args, "v");
      end loop;
      return Run_Captured (App, Args);
   end Run_Tag_Occurrences;

   --  One occurrence below the context capacity is accepted.
   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Capacity_Minus_One_Succeeds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Tag_Occurrences (Aclida.CLI.Context.Max_Options - 1);
   begin
      Assert (R.Code = Root.Exit_Success, "capacity - 1 is valid; stderr: " & R.Stderr);
      Assert (Occ.Root_Ran, "the root handler must run below the capacity");
   end Test_Context_Capacity_Minus_One_Succeeds;

   --  Exactly the context capacity is accepted.
   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Capacity_Succeeds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Tag_Occurrences (Aclida.CLI.Context.Max_Options);
   begin
      Assert (R.Code = Root.Exit_Success, "exactly the capacity is valid; stderr: " & R.Stderr);
      Assert (Occ.Root_Ran, "the root handler must run at the capacity");
   end Test_Context_Capacity_Succeeds;

   --  One occurrence past the context capacity is a usage error naming the
   --  occurrence and the limit, and no handler runs (llr_8_parse.53).
   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Capacity_Plus_One_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      Limit : constant String := Natural'Image (Aclida.CLI.Context.Max_Options);
      R     : constant Captured_Run := Run_Tag_Occurrences (Aclida.CLI.Context.Max_Options + 1);
   begin
      Assert (R.Code = Root.Exit_Usage_Error, "past the capacity is a usage error; stderr: " & R.Stderr);
      Assert (Has (R.Stderr, "too many options and values at"), "stderr names the failure; got: " & R.Stderr);
      Assert (Has (R.Stderr, "--tag"), "stderr names the occurrence; got: " & R.Stderr);
      Assert (Has (R.Stderr, "(limit" & Limit & ")"), "stderr names the limit; got: " & R.Stderr);
      Assert (not Occ.Root_Ran, "no handler may run on a context overflow");
   end Test_Context_Capacity_Plus_One_Is_Usage_Error;

   --  Every field of a delimited value is one occurrence: a variadic option
   --  with more fields than the capacity fails the same way.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Context_Capacity_Delimited_Fields (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Count   : constant Natural := Aclida.CLI.Context.Max_Options + 1;
      Argv    : Aclida.CLI.Native_Vectors.Vector;
      List    : constant String := "a" & Ada.Strings.Fixed."*" (Count - 1, ",a");
      Include : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name   => "include",
           Description => "Patterns",
           Arity_In    => Args.One_Plus,
           Delimiters  => ",",
           Occurrences => Args.Repeatable);
   begin
      Root.Add_Option (App, Include);
      Aclida.CLI.Native_Vectors.Append (Argv, "--include=" & List);
      declare
         R : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "too many fields is a usage error; stderr: " & R.Stderr);
         Assert (Has (R.Stderr, "too many options and values at"), "stderr names the failure; got: " & R.Stderr);
         Assert (not Occ.Root_Ran, "no handler may run on a context overflow");
      end;
   end Test_Context_Capacity_Delimited_Fields;

   --  A node after the one that overflows is not bound: the run still ends in
   --  the usage error (llr_8_parse.53).
   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Capacity_Plus_Two_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      R : constant Captured_Run := Run_Tag_Occurrences (Aclida.CLI.Context.Max_Options + 2);
   begin
      Assert (R.Code = Root.Exit_Usage_Error, "past the capacity is a usage error; stderr: " & R.Stderr);
      Assert (Has (R.Stderr, "too many options and values at"), "stderr names the failure; got: " & R.Stderr);
      Assert (not Occ.Root_Ran, "no handler may run on a context overflow");
   end Test_Context_Capacity_Plus_Two_Is_Usage_Error;

   --  The implicit values of a bare optional-value option are mirrored one by
   --  one: the third overflows the context and the fourth is not bound.
   --  @relation(FUNC-PARSE-029)
   procedure Test_Context_Capacity_Implicit_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Count    : constant Natural := Aclida.CLI.Context.Max_Options - 2;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Implicit : Occ.String_Args.Value_Vector := Occ.String_Args.Value_Vectors.Empty_Vector;
   begin
      for Value in Character range 'a' .. 'd' loop
         Occ.String_Args.Value_Vectors.Append (Implicit, String'(1 => Value));
      end loop;
      Root.Add_Option
        (App,
         Occ.String_Args.Create_Option
           (Long_Name => "tag", Description => "A tag", Occurrences => Aclida.CLI.Arguments.Repeatable));
      Root.Add_Option
        (App,
         Occ.String_Args.Create_Optional_Value_Option
           (Long_Name       => "opt",
            Description     => "An optional-value option",
            Arity_In        => Args.One_Plus,
            Delimiters      => ",",
            Implicit_Values => Implicit));
      for I in 1 .. Count loop
         Aclida.CLI.Native_Vectors.Append (Argv, "--tag");
         Aclida.CLI.Native_Vectors.Append (Argv, "v");
      end loop;
      Aclida.CLI.Native_Vectors.Append (Argv, "--opt");
      declare
         R : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "implicit values past the capacity are a usage error; " & R.Stderr);
         Assert (Has (R.Stderr, "too many options and values at"), "stderr names the failure; got: " & R.Stderr);
         Assert (not Occ.Root_Ran, "no handler may run on a context overflow");
      end;
   end Test_Context_Capacity_Implicit_Values;

   --  True on the standard backend (Latin-1 characters), whose indexing is
   --  O(1).  A function, not a static test, so the other backends do not see
   --  unreachable code.
   function Has_Constant_Time_Indexing return Boolean
   is (Character_Type'Pos (Character_Type'Last) = 255);

   --  A huge delimited value is refused after the first fields past the
   --  capacity, not after extracting every field (each extraction is O(N)):
   --  20,000 fields end in well under 5 s (the former loop needed 74 s).  Only
   --  the standard backend, whose indexing is O(1), is timed: an indexed
   --  backend such as uxstring pays O(N) per character elsewhere in the
   --  pipeline, so its absolute time says nothing about this loop.  The
   --  overflow itself is checked on every backend by the tests above.
   --  llr_8_parse.53.
   --  @relation(FUNC-PARSE-015)
   procedure Test_Context_Capacity_Huge_Value_Is_Fast (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Argv    : Aclida.CLI.Native_Vectors.Vector;
      List    : constant String := "a" & Ada.Strings.Fixed."*" (19_999, ",a");
      Include : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name   => "include",
           Description => "Patterns",
           Arity_In    => Args.One_Plus,
           Delimiters  => ",",
           Occurrences => Args.Repeatable);
      Start   : constant Ada.Calendar.Time := Ada.Calendar.Clock;
   begin
      if not Has_Constant_Time_Indexing then
         return;
      end if;
      Root.Add_Option (App, Include);
      Aclida.CLI.Native_Vectors.Append (Argv, "--include=" & List);
      declare
         R : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "too many fields is a usage error; stderr: " & R.Stderr);
         Assert (Ada.Calendar."-" (Ada.Calendar.Clock, Start) < 5.0, "the refusal must not extract every field");
      end;
   end Test_Context_Capacity_Huge_Value_Is_Fast;

   --  The help of a sub-command wins over the context overflow report, as
   --  over the other usage checks (llr_8_parse.52, llr_8_parse.53).
   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Capacity_Help_Wins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.53
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Sub   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Count : constant Natural := Aclida.CLI.Context.Max_Options + 1;
      Argv  : Aclida.CLI.Native_Vectors.Vector;
      pragma Unreferenced (Sub);
   begin
      Root.Add_Option
        (App,
         Occ.String_Args.Create_Option
           (Long_Name => "tag", Description => "A tag", Occurrences => Aclida.CLI.Arguments.Repeatable));
      for I in 1 .. Count loop
         Aclida.CLI.Native_Vectors.Append (Argv, "--tag");
         Aclida.CLI.Native_Vectors.Append (Argv, "v");
      end loop;
      Aclida.CLI.Native_Vectors.Append (Argv, "sub");
      Aclida.CLI.Native_Vectors.Append (Argv, "-h");
      declare
         R : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert (R.Code = Root.Exit_Success, "help wins; stderr: " & R.Stderr);
         Assert (not Has (R.Stderr, "too many options and values"), "no overflow report; got: " & R.Stderr);
         Assert (not Occ.Sub_Ran, "no handler may run");
      end;
   end Test_Context_Capacity_Help_Wins;

   --  Exactly the collector capacity of surplus operands is still accepted and
   --  fully collected (llr_8_parse.50).
   --  @relation(FUNC-PARSE-023)
   procedure Test_Collector_Surplus_At_Capacity_Succeeds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.50
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Count : constant Natural := AST.MAX_UNKNOWN_PARAMETERS;
      Args  : Aclida.CLI.Native_Vectors.Vector;
   begin
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Collector);
      Aclida.CLI.Native_Vectors.Append (Args, "--");
      for I in 1 .. Count loop
         Aclida.CLI.Native_Vectors.Append (Args, "a");
      end loop;
      declare
         R : constant Captured_Run := Run_Captured (App, Args);
      begin
         Assert (R.Code = Root.Exit_Success, "exactly the collector capacity is valid; stderr: " & R.Stderr);
         Assert (Occ.Root_Ran, "the root handler must run at the boundary");
         Assert
           (Occ.Handler_Unknown_Count = Count,
            "all 64 surplus operands are collected, got" & Natural'Image (Occ.Handler_Unknown_Count));
      end;
   end Test_Collector_Surplus_At_Capacity_Succeeds;

   --  A handler exception is caught at the dispatch boundary: it names the
   --  exception on stderr, exits 3, runs On_Finalize exactly once, restores
   --  the injected sinks, and does not propagate out of Run (ADR-0042, § 3;
   --  llr_1_cmd.24, llr_7_exit_codes.17).
   procedure Test_Handler_Exception_Is_Exit_3_After_Finalize (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.24 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Register_Global_Hook (App, Hks.On_Finalize, Count_Finalize_Hook'Access);
      Root.Set_Handler (App, Raising_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising handler exits with 3, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "PROGRAM_ERROR"),
         "stderr names the exception; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "loud failure"),
         "stderr carries the exception message; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Finalize_Calls = 1, "On_Finalize runs once after a raising handler, got" & Natural'Image (Finalize_Calls));
      --  The injected sinks are restored: the plain Argv overload writes to
      --  the process streams again and leaves the capture sinks unchanged.
      Root.Set_Handler (App, Occ.Root_Handler'Access);
      declare
         Err_Before : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Code := Root.Run (App, Occ.Argv ("--sink-scope-probe"));
         Assert (Code = Root.Exit_Usage_Error, "plain probe run: Exit_Usage_Error");
         Assert_Text (To_UTF_8 (Term.Captured (Err_Sink)), Err_Before, "capture sink after the handler failure");
         Assert_Text (To_UTF_8 (Term.Captured (Out_Sink)), "", "capture stdout after the handler failure");
      end;
   end Test_Handler_Exception_Is_Exit_3_After_Finalize;

   --  The On_Finalize hook observes the callback error of a raising handler:
   --  the error state, exit code 3, and the exception name and message
   --  (human decision 2026-11-05, llr_3_hooks.8, llr_1_cmd.24).
   procedure Test_Handler_Finalizer_Observes_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_1_cmd.24
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Observed_Has_Error := False;
      Observed_Exit := 0;
      Observed_Message := +"";
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Finalize_Hook'Access);
      Root.Set_Handler (App, Raising_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising handler exits with 3, got" & Code'Image);
      Assert (Observed_Has_Error, "the finalizer observes the callback error in the run's state");
      Assert
        (Observed_Exit = Integer (Root.Exit_Internal), "the finalizer observes exit code 3, got" & Observed_Exit'Image);
      Assert
        (Has (As_UTF_8 (Observed_Message), "loud failure"),
         "the finalizer observes the exception message; got: " & As_UTF_8 (Observed_Message));
   end Test_Handler_Finalizer_Observes_Callback_Error;

   --  A raising On_Pre_Handler hook: the On_Finalize hook observes the
   --  callback error (error state, exit code 3, exception name and message),
   --  and the handler does not run (human decision 2026-11-06).
   procedure Test_Pre_Hook_Raise_Finalizer_Observes_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Observed_Has_Error := False;
      Observed_Exit := 0;
      Observed_Message := +"";
      Root.Register_Global_Hook (App, Hks.On_Pre_Handler, Raising_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Finalize_Hook'Access);
      Root.Set_Handler (App, Quiet_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising pre hook exits with 3, got" & Code'Image);
      Assert (Observed_Has_Error, "the finalizer observes the callback error in the run's state");
      Assert
        (Observed_Exit = Integer (Root.Exit_Internal), "the finalizer observes exit code 3, got" & Observed_Exit'Image);
      Assert
        (Has (As_UTF_8 (Observed_Message), "PROGRAM_ERROR") and then Has (As_UTF_8 (Observed_Message), "hook boom"),
         "the finalizer observes the exception name and message; got: " & As_UTF_8 (Observed_Message));
   end Test_Pre_Hook_Raise_Finalizer_Observes_Callback_Error;

   --  A raising On_Post_Handler hook after a successful handler: the
   --  On_Finalize hook observes the callback error (human decision 2026-11-06).
   procedure Test_Post_Hook_Raise_Finalizer_Observes_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_3_hooks.18 llr_1_cmd.22
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Observed_Has_Error := False;
      Observed_Exit := 0;
      Observed_Message := +"";
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Finalize_Hook'Access);
      Root.Set_Handler (App, Quiet_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising post hook exits with 3, got" & Code'Image);
      Assert (Observed_Has_Error, "the finalizer observes the post hook's callback error in the run's state");
      Assert
        (Observed_Exit = Integer (Root.Exit_Internal), "the finalizer observes exit code 3, got" & Observed_Exit'Image);
      Assert
        (Has (As_UTF_8 (Observed_Message), "hook boom"),
         "the finalizer observes the exception message; got: " & As_UTF_8 (Observed_Message));
   end Test_Post_Hook_Raise_Finalizer_Observes_Callback_Error;

   --  A handler that chose exit code 4, then a raising post hook: the
   --  finalizer observes exit code 4 and no error (first failure wins).
   procedure Test_Exit_Four_Then_Post_Hook_Raise_Finalizer_Observes_4 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_3_hooks.18
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Observed_Has_Error := True;
      Observed_Exit := 0;
      Observed_Message := +"";
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Finalize_Hook'Access);
      Root.Set_Handler (App, Exit_Four_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      Assert (Integer (Code) = 4, "the handler's exit code 4 is the run's code, got" & Code'Image);
      Assert (not Observed_Has_Error, "first failure wins: no callback error is recorded over exit code 4");
      Assert (Observed_Exit = 4, "the finalizer observes exit code 4, got" & Observed_Exit'Image);
   end Test_Exit_Four_Then_Post_Hook_Raise_Finalizer_Observes_4;

   --  A handler that chose exit code 4, then an On_Finalize hook that reports an
   --  error: the error is numbered after the handler's failure, so it does not
   --  change the code. The run keeps 4 and the error is on stderr (llr_7_exit_codes.20).
   procedure Test_Finalizer_Error_After_Handler_Exit_Keeps_Code_4 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Register_Global_Hook (App, Hks.On_Finalize, Reporting_Finalize_Hook'Access);
      Root.Set_Handler (App, Exit_Four_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Integer (Code) = 4, "the handler's exit code 4 keeps the run's code, got" & Code'Image);
         Assert (Has (Err_Text, "finalizer check"), "the finalizer's error is on stderr; got: " & Err_Text);
      end;
   end Test_Finalizer_Error_After_Handler_Exit_Keeps_Code_4;

   type Slot_Number is range 1 .. 16;
   package Slot_Args is new Aclida.CLI.Types.Constrained.Integers (T => Slot_Number);

   --  A value that is not an integer is recorded (no explicit code), then an On_Post_Parse
   --  hook raises: the recorded text is written first, joined with the raise on one
   --  diagnostic, and the recorded failure's usage code decides (D-b, llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_After_Recorded_Binding_Error_Writes_Recorded
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the recorded failure's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF,
            "stderr is the recorded text, then the raise, on one diagnostic; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_After_Recorded_Binding_Error_Writes_Recorded;

   --  The same binding error, then an On_Post_Parse hook that rejects: the rejection is
   --  written after the recorded text, on one diagnostic, and the usage code decides
   --  (D-b, llr_3_hooks.14).
   procedure Test_Post_Parse_Rejection_Joins_Recorded_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the recorded failure's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; hook rejection check"
              & Ada.Characters.Latin_1.LF,
            "stderr is the recorded text, then the rejection, on one diagnostic; got: " & Err_Text);
      end;
   end Test_Post_Parse_Rejection_Joins_Recorded_Text;

   --  A handler failure (exit code 4, error state) followed by a raising
   --  post-handler hook: the post hook's phase must not hide the handler's
   --  failure from the finalizer (first failure wins, llr_3_hooks.8).
   procedure Test_Handler_Error_Then_Post_Hook_Raise_Finalizer_Observes_Error
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_3_hooks.8 llr_1_cmd.22
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Observed_Has_Error := False;
      Observed_Exit := 0;
      Observed_Message := +"";
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Finalize_Hook'Access);
      Root.Set_Handler (App, Exit_Four_Error_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      Assert (Integer (Code) = 4, "the handler's exit code 4 is the run's code, got" & Code'Image);
      Assert (Observed_Has_Error, "the finalizer observes the handler's error after a raising post hook");
      Assert (Observed_Exit = 4, "the finalizer observes exit code 4, got" & Observed_Exit'Image);
      Assert
        (Has (As_UTF_8 (Observed_Message), "handler failed"),
         "the finalizer observes the handler's message; got: " & As_UTF_8 (Observed_Message));
   end Test_Handler_Error_Then_Post_Hook_Raise_Finalizer_Observes_Error;

   --  A handler failure with no raise: the On_Finalize hook observes the
   --  error state and exit code 4 (the post-hook phase keeps the failure).
   procedure Test_Handler_Error_Finalizer_Observes_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Observed_Has_Error := False;
      Observed_Exit := 0;
      Observed_Message := +"";
      Root.Register_Global_Hook (App, Hks.On_Finalize, Observe_Finalize_Hook'Access);
      Root.Set_Handler (App, Exit_Four_Error_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      Assert (Integer (Code) = 4, "the handler's failure exits with 4, got" & Code'Image);
      Assert (Observed_Has_Error, "the finalizer observes the handler's error with no raise");
      Assert (Observed_Exit = 4, "the finalizer observes exit code 4, got" & Observed_Exit'Image);
   end Test_Handler_Error_Finalizer_Observes_Error;

   --  A failing On_Finalize hook after a raising handler: the handler's
   --  callback error keeps exit 3, the finalizer failure is printed too, no
   --  exception leaves Run, and the hook ran exactly once (RRD-F1,
   --  llr_3_hooks.8, llr_1_cmd.24).
   procedure Test_Failing_Finalizer_After_Raising_Handler (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_1_cmd.24
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Register_Global_Hook (App, Hks.On_Finalize, Raising_Finalize_Hook'Access);
      Root.Set_Handler (App, Raising_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "the callback error keeps exit 3, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "loud failure"),
         "stderr names the handler failure; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Finalize_Calls = 1, "On_Finalize runs exactly once with a failing hook, got" & Natural'Image (Finalize_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "finalizer boom"),
         "stderr names the finalizer failure; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Failing_Finalizer_After_Raising_Handler;

   --  A raising On_Finalize hook on the normal (handler success) path is
   --  caught at the dispatch boundary: the run exits with the callback-error
   --  internal error (exit code 3), the finalizer runs exactly once, and
   --  nothing propagates out of Run (ADR-0042, § 3, human decision 2026-11-05).
   procedure Test_Failing_Finalizer_Normal_Path (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Register_Global_Hook (App, Hks.On_Finalize, Raising_Finalize_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising finalizer exits with 3, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "On_Finalize"),
         "stderr names the hook point; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Finalize_Calls = 1, "On_Finalize runs exactly once on the normal path, got" & Natural'Image (Finalize_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "finalizer boom"),
         "stderr carries the finalizer failure; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Failing_Finalizer_Normal_Path;

   --  A raising pre-handler hook ends the run with exit code 3 before the
   --  handler runs; the message names the exception (ADR-0042, § 3).
   procedure Test_Raising_Pre_Hook_Stops_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Handler_Calls := 0;
      Root.Register_Global_Hook (App, Hks.On_Pre_Handler, Raising_Pre_Hook'Access);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising pre hook exits with 3, got" & Code'Image);
      Assert
        (Handler_Calls = 0, "the handler does not run after a raising pre hook, got" & Natural'Image (Handler_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "pre boom"),
         "stderr carries the pre hook exception message; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Pre_Hook_Stops_Run;

   --  A user validator that raises on a parsed option: the run reports the
   --  callback-error naming the exception, exits 3 and never runs the handler
   --  (ADR-0042 § 3, layer 8, llr_9_val.33).
   function Raising_Output_Validator (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value = "boom" then
         raise Program_Error with "output check";
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Raising_Output_Validator;

   procedure Test_Raising_Option_Validator_Is_Callback_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Opt      : constant Args.Argument_Access := New_Output;
      Code     : Root.Exit_Code;
   begin
      Handler_Calls := 0;
      Occ.String_Args.Add_Validator (Opt, Raising_Output_Validator'Access);
      Root.Add_Option (App, Opt);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv ("--output boom"), Out_Sink, Err_Sink);
      Assert
        (Integer (Code) = Integer (Root.Exit_Internal),
         "a raising validator exits with 3, got" & Code'Image & " err: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Handler_Calls = 0, "the handler does not run after a raising validator, got" & Natural'Image (Handler_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "output check"),
         "stderr carries the validator exception message; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Option_Validator_Is_Callback_Error;

   --  An On_Post_Parse hook that raises with no failure recorded before it: the raise is the
   --  run's failure and exits 3 (llr_3_hooks.18).
   procedure Test_Post_Parse_Raise_Without_Recorded_Error_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "a raise with no earlier error exits 3, got" & Code'Image);
         Assert
           (Err_Text
            = "error: the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF,
            "stderr is the raise alone; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Without_Recorded_Error_Exits_3;

   --  An On_Post_Parse hook that rejects with no failure recorded before it: the rejection's
   --  own code is the run's (llr_3_hooks.14).
   procedure Test_Post_Parse_Rejection_Without_Recorded_Error_Exits_Hook_Rejected
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_3_hooks.14
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Hook_Rejected, "a rejection with no earlier error keeps its code, got" & Code'Image);
         Assert
           (Err_Text = "error: hook rejection check" & Ada.Characters.Latin_1.LF,
            "stderr is the rejection alone; got: " & Err_Text);
      end;
   end Test_Post_Parse_Rejection_Without_Recorded_Error_Exits_Hook_Rejected;

   --  A validator that raises on a sensitive environment variable, with the value
   --  in its message: the value is in no output (llr_17_env.23, llr_9_val.33).
   function Echo_Secret_Validator (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value = "s3cr3t-value" then
         raise Program_Error with "rejected " & Value;
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Echo_Secret_Validator;

   procedure Test_Sensitive_Env_Validator_Raise_Leaks_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_SECRET", Sensitive => True);
      Code     : Root.Exit_Code;
   begin
      Handler_Calls := 0;
      Ada.Environment_Variables.Set ("CAPTURED_SECRET", "s3cr3t-value");
      Occ.String_Args.Add_Validator (Env, Echo_Secret_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_SECRET");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Integer (Root.Exit_Internal), "a raising sensitive validator exits 3, got" & Code'Image);
         Assert (Handler_Calls = 0, "the handler does not run after a raising validator");
         Assert
           (not Has (Out_Text, "s3cr3t") and then not Has (Err_Text, "s3cr3t"),
            "the sensitive value appears in no output; stdout: " & Out_Text & " stderr: " & Err_Text);
         Assert (Has (Err_Text, "<redacted>"), "the redaction marker is printed; got: " & Err_Text);
         Assert (Has (Err_Text, "PROGRAM_ERROR"), "the exception name is printed; got: " & Err_Text);
      end;
   end Test_Sensitive_Env_Validator_Raise_Leaks_Nothing;

   --  An exception with an empty message still names the exception (ADR-0042 § 3).
   function Empty_Message_Validator (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value = "empty" then
         raise Program_Error;
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Empty_Message_Validator;

   procedure Test_Raise_With_Empty_Message_Names_The_Exception (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Opt      : constant Args.Argument_Access := New_Output;
      Code     : Root.Exit_Code;
   begin
      Handler_Calls := 0;
      Occ.String_Args.Add_Validator (Opt, Empty_Message_Validator'Access);
      Root.Add_Option (App, Opt);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv ("--output empty"), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "an empty-message raise exits 3, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "the validator raised the exception 'PROGRAM_ERROR'"),
         "the diagnostic names the exception without a message; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raise_With_Empty_Message_Names_The_Exception;

   --  A validator that raises with a message that holds non-ASCII text and an ill-formed byte: the
   --  diagnostic carries the text with U+FFFD for the byte (ADR-0045, A-U5e-15), and the sensitive
   --  variant carries the marker alone, whatever the bytes of the message (llr_9_val.33, E5a).
   Malformed_Message : constant String :=
     "caf"
     & Character'Val (16#C3#)
     & Character'Val (16#A9#)
     & " "
     & Character'Val (16#E2#)
     & Character'Val (16#9C#)
     & Character'Val (16#93#)
     & " "
     & Character'Val (16#FF#)
     & "end";

   function Malformed_Message_Validator (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value = "malformed" or else Value = "s3cr3t-value" then
         raise Program_Error with Malformed_Message & Value;
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Malformed_Message_Validator;

   procedure Test_Raise_With_Malformed_Message_Is_Repaired (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Opt      : constant Args.Argument_Access := New_Output;
      Code     : Root.Exit_Code;
      Expected : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & " "
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#)
        & " "
        & Character'Val (16#EF#)
        & Character'Val (16#BF#)
        & Character'Val (16#BD#)
        & "endmalformed";
   begin
      Handler_Calls := 0;
      Occ.String_Args.Add_Validator (Opt, Malformed_Message_Validator'Access);
      Root.Add_Option (App, Opt);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv ("--output malformed"), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raise exits 3, got" & Code'Image);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Has (Err_Text, Expected), "the message is repaired octet for octet; got: " & Err_Text);
         Assert (not Has (Err_Text, "" & Character'Val (16#FF#)), "the ill-formed byte is gone; got: " & Err_Text);
      end;
   end Test_Raise_With_Malformed_Message_Is_Repaired;

   procedure Test_Sensitive_Malformed_Raise_Shows_The_Marker_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.23 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_SECRET", Sensitive => True);
      Code     : Root.Exit_Code;
   begin
      Handler_Calls := 0;
      Ada.Environment_Variables.Set ("CAPTURED_SECRET", "s3cr3t-value");
      Occ.String_Args.Add_Validator (Env, Malformed_Message_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_SECRET");
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raise exits 3, got" & Code'Image);
         Assert
           (not Has (Err_Text, "s3cr3t") and then not Has (Err_Text, "caf"),
            "neither the value nor the message is shown; got: " & Err_Text);
         Assert (Has (Err_Text, "<redacted>"), "the marker is shown; got: " & Err_Text);
      end;
   end Test_Sensitive_Malformed_Raise_Shows_The_Marker_Only;

   --  First failure wins (exit code). A required option that is missing, declared
   --  before a raising option: the usage code. The reverse order: exit 3.
   procedure Test_Missing_Required_Then_Raise_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.18 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Missing  : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "must", Description => "Required option");
      Opt      : constant Args.Argument_Access := New_Output;
      Code     : Root.Exit_Code;
   begin
      Args.Set_Required (Args.Option'Class (Missing.all), True);
      Occ.String_Args.Add_Validator (Opt, Raising_Output_Validator'Access);
      Root.Add_Option (App, Missing);
      Root.Add_Option (App, Opt);
      Code := Root.Run (App, Occ.Argv ("--output boom"), Out_Sink, Err_Sink);
      Assert
        (Code = Root.Exit_Usage_Error,
         "the first error is the missing required option: usage code, got"
         & Code'Image
         & " stderr: "
         & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Missing_Required_Then_Raise_Keeps_Usage_Code;

   procedure Test_Raise_Then_Missing_Required_Keeps_Exit_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.18 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Missing  : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "must", Description => "Required option");
      Opt      : constant Args.Argument_Access := New_Output;
      Code     : Root.Exit_Code;
   begin
      Args.Set_Required (Args.Option'Class (Missing.all), True);
      Occ.String_Args.Add_Validator (Opt, Raising_Output_Validator'Access);
      Root.Add_Option (App, Opt);
      Root.Add_Option (App, Missing);
      Code := Root.Run (App, Occ.Argv ("--output boom"), Out_Sink, Err_Sink);
      Assert
        (Integer (Code) = Integer (Root.Exit_Internal),
         "the first error is the raising validator: exit 3, got"
         & Code'Image
         & " stderr: "
         & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raise_Then_Missing_Required_Keeps_Exit_3;

   --  A provider that raises after a validator's callback-error: exit 3, and the
   --  validator's diagnostic comes first.
   type Raising_Provider is new Aclida.CLI.Value_Providers.Value_Provider with null record;

   overriding
   function Name (Self : Raising_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : Aclida.CLI.Value_Providers.Command_Path)
      return Aclida.CLI.Value_Providers.Lookup_Result;

   overriding
   function Name (Self : Raising_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "raising-provider";
   end Name;

   overriding
   function Lookup
     (Self : Raising_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : Aclida.CLI.Value_Providers.Command_Path)
      return Aclida.CLI.Value_Providers.Lookup_Result
   is
      pragma Unreferenced (Self, Path);
   begin
      if Long_Name = "other" then
         raise Program_Error with "provider check";
      end if;
      return Aclida.CLI.Value_Providers.Make_Skipped;
   end Lookup;

   procedure Test_Env_Validator_Then_Raising_Provider_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.18 llr_20_shell.54 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_ENV_RAISE");
      Other    : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "other", Description => "Provider-filled option");
      P        : aliased Raising_Provider;
      Code     : Root.Exit_Code;
   begin
      Ada.Environment_Variables.Set ("CAPTURED_ENV_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Root.Add_Option (App, Other);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_ENV_RAISE");
      Assert
        (Integer (Code) = Integer (Root.Exit_Internal),
         "a raising env validator then a raising provider exits 3, got"
         & Code'Image
         & " stderr: "
         & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "the validator raised the exception 'PROGRAM_ERROR': output check"),
         "the validator's diagnostic is printed; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Env_Validator_Then_Raising_Provider_Exits_3;

   --  Human decision 2026-11-13 ("help + code 3"): a callback error recorded before
   --  a help or version request is reported with the request's output, on
   --  stderr after stdout is written, and the run exits 3 (llr_7_exit_codes.19).
   procedure Test_Env_Validator_Then_Sub_Help_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_HELP_RAISE");
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Ada.Environment_Variables.Set ("CAPTURED_HELP_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Code := Root.Run (App, Occ.Argv ("sub --help"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_HELP_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Integer (Root.Exit_Internal),
            "a validator error before the help request exits 3, got" & Code'Image);
         Assert (Has (Out_Text, "Display this help message"), "the help text is on stdout; got: " & Out_Text);
         Assert
           (Has (Err_Text, "the validator raised the exception 'PROGRAM_ERROR': output check"),
            "the callback error is on stderr; got: " & Err_Text);
         Assert (not Has (Err_Text, "Display this help"), "the help text is not on stderr");
      end;
   end Test_Env_Validator_Then_Sub_Help_Exits_3;

   --  The post-parse hook of the grouped -qV test records the state of "V" and of "version".
   Grouped_V_State : Aclida.CLI.Value_State.Value_State := Aclida.CLI.Value_State.Absent;
   Grouped_Version : Boolean := True;

   procedure Record_Grouped_Short_State
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hook_Types.Hook_Context;
      Result   : out Aclida.CLI.Hook_Types.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
      V_Opt       : constant Aclida.CLI.Context.Option_Result :=
        Aclida.CLI.Context.Get_Option (Context, "V", Aclida.CLI.Command.Options.Local_Priority);
      Version_Opt : constant Aclida.CLI.Context.Option_Result :=
        Aclida.CLI.Context.Get_Option (Context, "version", Aclida.CLI.Command.Options.Local_Priority);
   begin
      Grouped_V_State := Aclida.CLI.Context.State (V_Opt);
      Grouped_Version := Aclida.CLI.Context.State (Version_Opt) = Aclida.CLI.Value_State.Given;
      Result := Aclida.CLI.Hook_Types.Hook_Continue;
   end Record_Grouped_Short_State;

   --  A grouped -qV: -q is declared, V is not; V is recorded Given and no version is requested.
   procedure Test_Grouped_Short_Flag_Records_V_Given (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: grouped short-flag expansion is not cited by a test-verified LLR
      pragma Unreferenced (T);
      App        : constant Root.Root_Command_Access := New_App;
      Quiet      : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "quiet", Short_Name => 'q', Description => "Quiet output");
      Out_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Run_Status : Root.Exit_Code;
      pragma Unreferenced (Run_Status);
   begin
      Root.Add_Flag (App, Quiet);
      Root.Register_Global_Hook (App, Aclida.CLI.Hooks.On_Post_Parse, Record_Grouped_Short_State'Access);
      Run_Status := Root.Run (App, Occ.Argv ("-qV"), Out_Sink, Err_Sink);

      Assert
        (Grouped_V_State = Aclida.CLI.Value_State.Given,
         "V is recorded with the Given state, got: " & Aclida.CLI.Value_State.Value_State'Image (Grouped_V_State));
      Assert (not Grouped_Version, "version is absent after -qV");
   end Test_Grouped_Short_Flag_Records_V_Given;

   procedure Test_Env_Validator_Then_Bundled_Version_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      All_Flag : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "all", Short_Name => 'a', Description => "All entries");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_VERSION_RAISE");
      Code     : Root.Exit_Code;
   begin
      Ada.Environment_Variables.Set ("CAPTURED_VERSION_RAISE", "boom");
      Root.Add_Flag (App, All_Flag);
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      --  A bundled -aV is not on the fast path: it is handled after the binding.
      Code := Root.Run (App, Occ.Argv ("-aV"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_VERSION_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Integer (Root.Exit_Internal),
            "a validator error before the version request exits 3, got" & Code'Image);
         Assert (Has (Out_Text, "app (no version set)"), "the version is on stdout; got: " & Out_Text);
         Assert
           (Has (Err_Text, "the validator raised the exception 'PROGRAM_ERROR': output check"),
            "the callback error is on stderr; got: " & Err_Text);
      end;
   end Test_Env_Validator_Then_Bundled_Version_Exits_3;

   procedure Test_Provider_Raise_Then_Sub_Help_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_20_shell.54
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Other    : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "other", Description => "Provider-filled option");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      P        : aliased Raising_Provider;
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Sub_Id, Other);
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Code := Root.Run (App, Occ.Argv ("sub --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Integer (Root.Exit_Internal),
            "a provider error before the help request exits 3, got" & Code'Image);
         Assert (Has (Out_Text, "Display this help message"), "the help text is on stdout; got: " & Out_Text);
         Assert
           (Has (Err_Text, "the value provider raised the exception 'PROGRAM_ERROR': provider check"),
            "the provider error is on stderr; got: " & Err_Text);
      end;
   end Test_Provider_Raise_Then_Sub_Help_Exits_3;

   --  Pins: a root --help or --version is answered on the fast path before any
   --  binding, so no validator runs and nothing is recorded: exit 0, as before.
   procedure Test_Env_Validator_Root_Help_Fast_Path_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_FAST_RAISE");
      Code     : Root.Exit_Code;
   begin
      Ada.Environment_Variables.Set ("CAPTURED_FAST_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_FAST_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Success, "a root --help exits 0 as before, got" & Code'Image);
         Assert (Has (Out_Text, "Display this help message"), "the help text is on stdout; got: " & Out_Text);
         Assert (Err_Text'Length = 0, "no diagnostic is printed for the fast path; got: " & Err_Text);
      end;
   end Test_Env_Validator_Root_Help_Fast_Path_Unchanged;

   --  Runs --help with the renderer on the Section_Usage section, through Run
   --  with two Capture terminals. The renderer's exception must leave Run
   --  unchanged, with nothing on stdout and the internal-error diagnostic on
   --  stderr (exact text). A later run is then not rejected as nested
   --  (Run_In_Progress is reset on the exception path).
   procedure Assert_Help_Section_Raise (Renderer : Aclida.CLI.Help.Renderer_Func; Expected_Err : String; Label : String)
   is
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Raised   : Boolean := False;
   begin
      Root.Set_Section_Renderer (App, Help.Section_Usage, Renderer);
      begin
         declare
            Code : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
            pragma Unreferenced (Code);
         begin
            null;
         end;
      exception
         when Section_Shape_Error =>
            Raised := True;
      end;
      Assert (Raised, Label & ": the section renderer's exception must leave Run unchanged");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Out_Text'Length = 0, Label & ": nothing on stdout; got: " & Out_Text);
         Assert_Text (Err_Text, Expected_Err, Label & ": stderr");
      end;
      Root.Clear_Section_Renderer (App, Help.Section_Usage);
      declare
         Out_Next  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Err_Next  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Code_Next : constant Root.Exit_Code := Root.Run (App, Occ.Argv ("--help"), Out_Next, Err_Next);
      begin
         Assert
           (Code_Next = Root.Exit_Success,
            Label
            & ": a later run is not rejected as nested, got"
            & Code_Next'Image
            & " stderr: "
            & To_UTF_8 (Term.Captured (Err_Next)));
      end;
   end Assert_Help_Section_Raise;

   --  llr_7_exit_codes.17, llr_12_help.26: the internal-error diagnostic and the
   --  propagation of a section renderer's exception through --help.
   procedure Test_Help_Section_Raise_Propagates_Through_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17 llr_12_help.26
      pragma Unreferenced (T);
      Name : constant String := Ada.Exceptions.Exception_Name (Section_Shape_Error'Identity);
   begin
      Assert_Help_Section_Raise
        (Raise_Plain_Section'Access, "error: " & Name & ": boom" & Ada.Characters.Latin_1.LF, "plain message");
   end Test_Help_Section_Raise_Propagates_Through_Run;

   --  Message_Of / Exception_Identity_Text, empty message: the identity alone.
   procedure Test_Help_Section_Raise_Empty_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17 llr_12_help.26
      pragma Unreferenced (T);
      Name : constant String := Ada.Exceptions.Exception_Name (Section_Shape_Error'Identity);
   begin
      Assert_Help_Section_Raise
        (Raise_Empty_Section'Access, "error: " & Name & Ada.Characters.Latin_1.LF, "empty message");
   end Test_Help_Section_Raise_Empty_Message;

   --  Message_Of, valid UTF-8 message: decoded, then written as text.
   procedure Test_Help_Section_Raise_Utf8_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17 llr_12_help.26
      pragma Unreferenced (T);
      Name : constant String := Ada.Exceptions.Exception_Name (Section_Shape_Error'Identity);
   begin
      Assert_Help_Section_Raise
        (Raise_Utf8_Section'Access,
         "error: " & Name & ": caf" & Character'Val (16#C3#) & Character'Val (16#A9#) & Ada.Characters.Latin_1.LF,
         "valid UTF-8 message");
   end Test_Help_Section_Raise_Utf8_Message;

   --  Message_Of, invalid UTF-8 message: each ill-formed sequence becomes one
   --  U+FFFD, written as the bytes EF BF BD. Neither the raw byte nor its
   --  double-encoded form (C3 AF C2 BF C2 BD) may appear.
   procedure Test_Help_Section_Raise_Invalid_Utf8_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.17 llr_12_help.26
      pragma Unreferenced (T);
      Name        : constant String := Ada.Exceptions.Exception_Name (Section_Shape_Error'Identity);
      Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);
   begin
      Assert_Help_Section_Raise
        (Raise_Invalid_Utf8_Section'Access,
         "error: " & Name & ": bad" & Replacement & "ok" & Replacement & Ada.Characters.Latin_1.LF,
         "invalid UTF-8 message");
   end Test_Help_Section_Raise_Invalid_Utf8_Message;

   --  Built-in help subcommand (help SUB, help TOPIC) with a callback error recorded
   --  before it: the same output as without the error, the diagnostic after it, and
   --  exit 3 (first failure wins, human decision 2026-11-13; llr_7_exit_codes.19).
   --  The stdout of "help sub" without any callback error: the expected output.
   function Clean_Help_Sub_Output return String is
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Occ.Argv ("help sub"), Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, "the clean help run succeeds, got" & Code'Image);
      return To_UTF_8 (Term.Captured (Out_Sink));
   end Clean_Help_Sub_Output;

   procedure Test_Env_Validator_Then_Help_Subcommand_Keeps_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_9_val.33
      pragma Unreferenced (T);
      Expected : constant String := Clean_Help_Sub_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_HELP_SUB_RAISE");
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Ada.Environment_Variables.Set ("CAPTURED_HELP_SUB_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Code := Root.Run (App, Occ.Argv ("help sub"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_HELP_SUB_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Code = Root.Exit_Internal, "the first failure is the callback error: exit 3, got" & Code'Image);
         Assert
           (Has (Err_Text, "the validator raised the exception 'PROGRAM_ERROR': output check"),
            "the callback error is on stderr; got: " & Err_Text);
      end;
   end Test_Env_Validator_Then_Help_Subcommand_Keeps_Output;

   procedure Test_Env_Validator_Then_Help_Topic_Keeps_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_9_val.33
      pragma Unreferenced (T);
      Topic    : Cmd.Command :=
        Cmd.Make_Topic
          (Name             => "tutorial",
           Description      => "Guided first steps walkthrough",
           Long_Description => "TOPIC-PAYLOAD tutorial long description.");
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_HELP_TOPIC_RAISE");
      Code     : Root.Exit_Code;
   begin
      Root.Add_Subcommand (App, Topic);
      Ada.Environment_Variables.Set ("CAPTURED_HELP_TOPIC_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Code := Root.Run (App, Occ.Argv ("help tutorial"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_HELP_TOPIC_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "a topic request after a callback error exits 3, got" & Code'Image);
         Assert (Has (Out_Text, "TOPIC-PAYLOAD"), "the topic description is on stdout; got: " & Out_Text);
         Assert
           (Has (Err_Text, "the validator raised the exception 'PROGRAM_ERROR': output check"),
            "the callback error is on stderr; got: " & Err_Text);
      end;
   end Test_Env_Validator_Then_Help_Topic_Keeps_Output;

   --  A provider that raises for every name: bare "help" consults it for the
   --  command path that is still unset.
   type Raising_All_Provider is new Aclida.CLI.Value_Providers.Value_Provider with null record;

   overriding
   function Name (Self : Raising_All_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self      : Raising_All_Provider;
      Long_Name : Aclida.UTF_8.UTF_8_String;
      Path      : Aclida.CLI.Value_Providers.Command_Path) return Aclida.CLI.Value_Providers.Lookup_Result;

   overriding
   function Name (Self : Raising_All_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "raising-all-provider";
   end Name;

   overriding
   function Lookup
     (Self      : Raising_All_Provider;
      Long_Name : Aclida.UTF_8.UTF_8_String;
      Path      : Aclida.CLI.Value_Providers.Command_Path) return Aclida.CLI.Value_Providers.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      raise Program_Error with "provider check";
      return Aclida.CLI.Value_Providers.Make_Skipped;
   end Lookup;

   --  Bare "help" (the built-in help command with no target), with and without a
   --  raising provider, on an application with a subcommand.
   procedure Test_Provider_Raise_Then_Bare_Help_Keeps_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_20_shell.54
      pragma Unreferenced (T);
      Clean_Out  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Clean_Err  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Clean_App  : constant Root.Root_Command_Access := New_App;
      Clean_Sub  : constant Cmd.Command_Id := Occ.Add_Sub (Clean_App, "sub", Occ.Sub_Handler'Access);
      Clean_Code : Root.Exit_Code;
      App        : constant Root.Root_Command_Access := New_App;
      Sub_Id     : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      P          : aliased Raising_All_Provider;
      Code       : Root.Exit_Code;
      pragma Unreferenced (Sub_Id, Clean_Sub);
   begin
      Clean_Code := Root.Run (Clean_App, Occ.Argv ("help"), Clean_Out, Clean_Err);
      Assert (Clean_Code = Root.Exit_Success, "bare help succeeds without a provider error");
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Code := Root.Run (App, Occ.Argv ("help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "a provider error before bare help exits 3, got" & Code'Image);
         Assert
           (Out_Text = To_UTF_8 (Term.Captured (Clean_Out)),
            "the root help is written unchanged; got: " & Out_Text & " stderr: " & Err_Text);
         Assert
           (Has (Err_Text, "the value provider raised the exception 'PROGRAM_ERROR': provider check"),
            "the provider error is on stderr; got: " & Err_Text);
      end;
   end Test_Provider_Raise_Then_Bare_Help_Keeps_Output;

   procedure Test_Provider_Raise_Then_Help_Keeps_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_20_shell.54
      pragma Unreferenced (T);
      Expected : constant String := Clean_Help_Sub_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      P        : aliased Raising_All_Provider;
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Code := Root.Run (App, Occ.Argv ("help sub"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "a provider error before help sub exits 3, got" & Code'Image);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert
           (Has (Err_Text, "the value provider raised the exception 'PROGRAM_ERROR': provider check"),
            "the provider error is on stderr; got: " & Err_Text);
      end;
   end Test_Provider_Raise_Then_Help_Keeps_Output;

   --  The stdout of "--help" for the application with the --slot option.
   function Clean_Mixed_Help_Output return String is
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, "the clean help run succeeds, got" & Code'Image);
      return To_UTF_8 (Term.Captured (Out_Sink));
   end Clean_Mixed_Help_Output;

   --  First failure wins, mixed case: an ordinary binding error (a value out of
   --  range) is recorded before a callback error; the help request then exits with
   --  the usage code (the first error), and prints the help and both diagnostics.
   procedure Test_Ordinary_Error_Then_Callback_Then_Help_Exits_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18 llr_9_val.33
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_MIXED_RAISE");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Ada.Environment_Variables.Set ("CAPTURED_MIXED_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_MIXED_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the first error is the out-of-range value: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "not an integer"), "the value error is on stderr; got: " & Err_Text);
         Assert
           (Has (Err_Text, "the validator raised the exception 'PROGRAM_ERROR': output check"),
            "the callback error is on stderr too; got: " & Err_Text);
         Assert
           (Ada.Strings.Fixed.Index (Err_Text, "not an integer")
            < Ada.Strings.Fixed.Index (Err_Text, "the validator raised"),
            "the first error is printed first; got: " & Err_Text);
      end;
   end Test_Ordinary_Error_Then_Callback_Then_Help_Exits_Usage;

   --  Pin (unchanged): an unknown option is an ordinary parse error that is reported
   --  before the help request is handled: usage exit 2 and no help on stdout, as on
   --  main. A callback error is not involved, so the decision of 2026-11-13 does not
   --  apply.
   procedure Test_Unknown_Option_Before_Sub_Help_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Occ.Argv ("sub --bogus --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "an unknown option before --help is a usage error, got" & Code'Image & " stderr: " & Err_Text);
         Assert (not Has (Out_Text, "Display this help message"), "no help on stdout; got: " & Out_Text);
         Assert
           (Has (Err_Text, "unknown option '--bogus'"), "the unknown option is reported on stderr; got: " & Err_Text);
      end;
   end Test_Unknown_Option_Before_Sub_Help_Unchanged;

   --  The stdout of "sub --help" on a clean run: the expected output.
   function Clean_Sub_Flag_Help_Output return String is
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Code := Root.Run (App, Occ.Argv ("sub --help"), Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, "the clean help run succeeds, got" & Code'Image);
      return To_UTF_8 (Term.Captured (Out_Sink));
   end Clean_Sub_Flag_Help_Output;

   --  Ordinary binding error alone, then --help (P3): the help, the diagnostic
   --  after it, and the usage code. On main this printed the help and exited 0.
   procedure Test_Ordinary_Error_Then_Help_Exits_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "an ordinary error before --help exits with the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "not an integer"), "the value error is on stderr; got: " & Err_Text);
      end;
   end Test_Ordinary_Error_Then_Help_Exits_Usage;

   --  A post-parse hook that rejects, then sub --help: the help is printed, the
   --  hook's diagnostic follows on stderr, and the exit code is the hook rejection's
   --  own (it is the first failure). Human decision 2026-11-13 (b).
   procedure Test_Rejecting_Post_Parse_Hook_Then_Help_Keeps_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_3_hooks.14
      pragma Unreferenced (T);
      Expected : constant String := Clean_Sub_Flag_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("sub --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Hook_Rejected,
            "the hook rejection is the first failure: its code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "hook rejection check"), "the hook diagnostic is on stderr; got: " & Err_Text);
      end;
   end Test_Rejecting_Post_Parse_Hook_Then_Help_Keeps_Output;

   --  A post-parse hook that raises, then sub --help: the help, the callback
   --  error after it, exit 3.
   procedure Test_Raising_Post_Parse_Hook_Then_Help_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Sub_Flag_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("sub --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "a raising hook before --help exits 3, got" & Code'Image);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "hook boom"), "the callback error is on stderr; got: " & Err_Text);
      end;
   end Test_Raising_Post_Parse_Hook_Then_Help_Exits_3;

   --  A post-parse hook that rejects, then the built-in help command: the same.
   procedure Test_Rejecting_Post_Parse_Hook_Then_Help_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_3_hooks.14
      pragma Unreferenced (T);
      Expected : constant String := Clean_Help_Sub_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("help sub"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Hook_Rejected,
            "the hook rejection is the first failure: its code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "hook rejection check"), "the hook diagnostic is on stderr; got: " & Err_Text);
      end;
   end Test_Rejecting_Post_Parse_Hook_Then_Help_Subcommand;

   --  An ordinary error, then a rejecting post-parse hook, then --help: the help,
   --  both diagnostics in recording order, and the ordinary error's usage code.
   procedure Test_Ordinary_Error_Then_Hook_Rejection_Then_Help_Exits_Usage (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the first failure is the ordinary error: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "not an integer"), "the value error is on stderr; got: " & Err_Text);
         Assert (Has (Err_Text, "hook rejection check"), "the hook diagnostic follows it; got: " & Err_Text);
         Assert
           (Ada.Strings.Fixed.Index (Err_Text, "not an integer")
            < Ada.Strings.Fixed.Index (Err_Text, "hook rejection check"),
            "the first error is printed first; got: " & Err_Text);
      end;
   end Test_Ordinary_Error_Then_Hook_Rejection_Then_Help_Exits_Usage;

   --  "help nonexistent" after a callback error: the unknown-target diagnostic is
   --  reported after the callback error, and the first failure (exit 3) decides.
   procedure Test_Callback_Error_Then_Help_Unknown_Target_Reports_Both (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Env      : constant Args.Argument_Access :=
        Occ.String_Args.Create_Environment_Variable (Name => "CAPTURED_HELP_UNKNOWN_RAISE");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Ada.Environment_Variables.Set ("CAPTURED_HELP_UNKNOWN_RAISE", "boom");
      Occ.String_Args.Add_Validator (Env, Raising_Output_Validator'Access);
      Root.Add_Environment_Variable (App, Env);
      Code := Root.Run (App, Occ.Argv ("help nonexistent"), Out_Sink, Err_Sink);
      Ada.Environment_Variables.Clear ("CAPTURED_HELP_UNKNOWN_RAISE");
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "the first failure is the callback error: exit 3, got" & Code'Image);
         Assert (Out_Text'Length = 0, "no help for an unknown target; got: " & Out_Text);
         Assert
           (Has (Err_Text, "the validator raised the exception 'PROGRAM_ERROR': output check"),
            "the callback error is on stderr; got: " & Err_Text);
         Assert
           (Has (Err_Text, "unknown command 'nonexistent'"),
            "the unknown-target diagnostic is reported too; got: " & Err_Text);
         Assert
           (Ada.Strings.Fixed.Index (Err_Text, "the validator raised")
            < Ada.Strings.Fixed.Index (Err_Text, "unknown command"),
            "the first error is printed first; got: " & Err_Text);
      end;
   end Test_Callback_Error_Then_Help_Unknown_Target_Reports_Both;

   --  "help nonexistent" after an ordinary binding error: both diagnostics, the
   --  first error's code (usage).
   procedure Test_Ordinary_Error_Then_Help_Unknown_Target_Reports_Both (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Add_Option (App, Slot);
      Code := Root.Run (App, Occ.Argv ("--slot 17 help nonexistent"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the first failure is the ordinary error: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text'Length = 0, "no help for an unknown target; got: " & Out_Text);
         Assert (Has (Err_Text, "not an integer"), "the value error is on stderr; got: " & Err_Text);
         Assert
           (Has (Err_Text, "unknown command 'nonexistent'"),
            "the unknown-target diagnostic is reported too; got: " & Err_Text);
         Assert
           (Ada.Strings.Fixed.Index (Err_Text, "not an integer")
            < Ada.Strings.Fixed.Index (Err_Text, "unknown command"),
            "the first error is printed first; got: " & Err_Text);
      end;
   end Test_Ordinary_Error_Then_Help_Unknown_Target_Reports_Both;

   --  The position of Needle in Text, 0 when absent.
   function Position (Text : String; Needle : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Needle));

   --  A post-parse hook reports an error with its own code (42), then rejects (code 4):
   --  the report is recorded first, so it is printed first and decides the exit code.
   procedure Test_Hook_Report_Then_Rejection_Then_Help_Exits_Report_Code (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18 llr_3_hooks.14
      pragma Unreferenced (T);
      Expected : constant String := Clean_Sub_Flag_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Then_Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("sub --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the report is the first failure: its code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "hook report check"), "the hook's report is on stderr; got: " & Err_Text);
         Assert (Has (Err_Text, "hook rejection check"), "the hook's rejection is on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "hook report check") < Position (Err_Text, "hook rejection check"),
            "the report is printed before the rejection; got: " & Err_Text);
      end;
   end Test_Hook_Report_Then_Rejection_Then_Help_Exits_Report_Code;

   --  An ordinary binding error, then a hook that reports (42) and rejects: the
   --  binding error is the first failure (usage code); the three are in order.
   procedure Test_Ordinary_Error_Then_Hook_Report_And_Rejection_Exits_Usage
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Then_Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the first failure is the binding error: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert
           (Has (Err_Text, "not an integer")
            and then Has (Err_Text, "hook report check")
            and then Has (Err_Text, "hook rejection check"),
            "the three diagnostics are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "not an integer") < Position (Err_Text, "hook report check")
            and then Position (Err_Text, "hook report check") < Position (Err_Text, "hook rejection check"),
            "binding error, hook report, hook rejection in that order; got: " & Err_Text);
      end;
   end Test_Ordinary_Error_Then_Hook_Report_And_Rejection_Exits_Usage;

   --  A lifecycle hook that ran before the binding reported an error (42): it is
   --  recorded before the binding error, so it is printed first and decides the code.
   procedure Test_Init_Hook_Report_Then_Binding_Error_Then_Help_Exits_Report_Code
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Initialize, Reporting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the hook's report is the first failure: its code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert
           (Has (Err_Text, "hook report check") and then Has (Err_Text, "not an integer"),
            "both diagnostics are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "hook report check") < Position (Err_Text, "not an integer"),
            "the hook's report is printed before the binding error; got: " & Err_Text);
      end;
   end Test_Init_Hook_Report_Then_Binding_Error_Then_Help_Exits_Report_Code;

   --  A hook scoped to the resolved command runs after the root's lifecycle hooks:
   --  its report (42) is recorded before the binding error of the same run, so it
   --  is printed first and decides the exit code.
   procedure Test_Scoped_Init_Hook_Report_Then_Binding_Error_Then_Help_Exits_Report_Code
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Sub_Id, Slot);
      Root.Register_Hook (App, Hks.On_Initialize, Reporting_Named_Hook'Access, Sub_Id);
      Code := Root.Run (App, Occ.Argv ("sub --slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the hook's report is the first failure: its code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Has (Out_Text, "--slot"), "the help of sub is on stdout; got: " & Out_Text);
         Assert
           (Has (Err_Text, "hook report check") and then Has (Err_Text, "not an integer"),
            "both diagnostics are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "hook report check") < Position (Err_Text, "not an integer"),
            "the hook's report is printed before the binding error; got: " & Err_Text);
      end;
   end Test_Scoped_Init_Hook_Report_Then_Binding_Error_Then_Help_Exits_Report_Code;

   --  A report that a later hook cleared is gone: the binding error recorded after
   --  it is the first failure left (usage code), and the cleared report is not
   --  printed. The report that replaces it follows the binding error.
   procedure Test_Cleared_Report_Is_Gone_And_Order_Holds (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Initialize, Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Clearing_Reporting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error is the first failure left: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (not Has (Err_Text, "hook report check"), "the cleared report is gone; got: " & Err_Text);
         Assert
           (Has (Err_Text, "not an integer") and then Has (Err_Text, "fresh hook report"),
            "the binding error and the new report are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "not an integer") < Position (Err_Text, "fresh hook report"),
            "the binding error is printed before the new report; got: " & Err_Text);
      end;
   end Test_Cleared_Report_Is_Gone_And_Order_Holds;

   --  A report that a hook saved, cleared, and reports again after the binding error
   --  is a NEW failure: it takes a fresh number, so it comes after the binding error
   --  and does not decide the exit code with the number it had before.
   procedure Test_Rereported_Copy_Takes_A_Fresh_Number (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Initialize, Saving_Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rereporting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error was recorded first: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert
           (Has (Err_Text, "not an integer") and then Has (Err_Text, "saved hook report"),
            "both diagnostics are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "not an integer") < Position (Err_Text, "saved hook report"),
            "the binding error is printed before the report made again; got: " & Err_Text);
      end;
   end Test_Rereported_Copy_Takes_A_Fresh_Number;

   --  A hook cannot make a copy jump ahead through the public list operations: the
   --  copy it saved (number 1) is put in a list of its own and reported again after
   --  a binding error; Ctx.Report records it as a new failure, so the binding error
   --  stays the first failure (usage code) and the copy gets a later number.
   procedure Test_Replayed_List_Entry_Cannot_Jump_Ahead (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      use type Diag.Sequence_Number;
      Expected : constant String := Clean_Mixed_Help_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Initialize, Saving_Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Replaying_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot 17 --help"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error stays the first failure: the usage code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert
           (Replayed_Number > Saved_Number and then Saved_Number > 0,
            "the replayed copy took a new number:" & Saved_Number'Image & " ->" & Replayed_Number'Image);
         Assert
           (Position (Err_Text, "not an integer") < Position (Err_Text, "saved hook report"),
            "the binding error is printed before the replayed copy; got: " & Err_Text);
      end;
   end Test_Replayed_List_Entry_Cannot_Jump_Ahead;

   --  The recording numbers belong to the run: a second Run on the same root starts
   --  again at 1, and the counter saturates instead of overflowing.
   procedure Test_Recording_Numbers_Restart_Each_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      First    : Diag.Sequence_Number;
      pragma Unreferenced (Sub_Id);
      use type Diag.Sequence_Number;
   begin
      Root.Register_Global_Hook (App, Hks.On_Initialize, Reporting_Numbering_Named_Hook'Access);
      Observed_Report_Number := 0;
      Code := Root.Run (App, Occ.Argv ("sub"), Out_Sink, Err_Sink);
      Assert (Code'Valid, "the first run returns a code");
      First := Observed_Report_Number;
      Assert (First = 1, "the first failure of a run is number 1, got" & First'Image);
      Observed_Report_Number := 0;
      Code := Root.Run (App, Occ.Argv ("sub"), Out_Sink, Err_Sink);
      Assert
        (Observed_Report_Number = First,
         "a second Run on the same root restarts the numbers, got" & Observed_Report_Number'Image);
      Assert
        (Diag.Successor (Diag.Sequence_Number'Last) = Diag.Sequence_Number'Last and then Diag.Successor (5) = 6,
         "the numbers saturate at the largest one");
      Assert (Code'Valid, "the second run returns a code");
   end Test_Recording_Numbers_Restart_Each_Run;

   --  A post-parse hook reports an error (42) and continues; "help nonexistent" then
   --  reports its own: both are on stderr in recording order, the first decides.
   procedure Test_Hook_Report_Then_Help_Unknown_Target_Keeps_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("help nonexistent"), Out_Sink, Err_Sink);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the hook's report is the first failure: its code, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Has (Err_Text, "hook report check") and then Has (Err_Text, "unknown command 'nonexistent'"),
            "both diagnostics are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "hook report check") < Position (Err_Text, "unknown command"),
            "the hook's report is printed first; got: " & Err_Text);
      end;
   end Test_Hook_Report_Then_Help_Unknown_Target_Keeps_Order;

   --  A post-parse hook reports an error (42) and continues; "help sub" still prints
   --  the help, the report follows it, and the exit code is the report's.
   procedure Test_Hook_Report_Then_Help_Subcommand_Keeps_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18
      pragma Unreferenced (T);
      Expected : constant String := Clean_Help_Sub_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("help sub"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the hook's report decides the code, got" & Code'Image & " stderr: " & Err_Text);
         Assert (Out_Text = Expected, "the help output is written unchanged; got: " & Out_Text);
         Assert (Has (Err_Text, "hook report check"), "the hook's report is on stderr; got: " & Err_Text);
      end;
   end Test_Hook_Report_Then_Help_Subcommand_Keeps_Output;

   --  A provider that raised, then "help nonexistent": the callback error first, then
   --  the unknown target; exit 3.
   procedure Test_Provider_Raise_Then_Help_Unknown_Target_Keeps_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_7_exit_codes.18 llr_20_shell.54
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      P        : aliased Raising_All_Provider;
      Code     : Root.Exit_Code;
      pragma Unreferenced (Sub_Id);
   begin
      Root.Register_Value_Provider (App, P'Unchecked_Access);
      Code := Root.Run (App, Occ.Argv ("help nonexistent"), Out_Sink, Err_Sink);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Internal, "the provider's callback error is first: exit 3, got" & Code'Image);
         Assert
           (Has (Err_Text, "the value provider raised the exception 'PROGRAM_ERROR': provider check")
            and then Has (Err_Text, "unknown command 'nonexistent'"),
            "both diagnostics are on stderr; got: " & Err_Text);
         Assert
           (Position (Err_Text, "the value provider raised") < Position (Err_Text, "unknown command"),
            "the callback error is printed first; got: " & Err_Text);
      end;
   end Test_Provider_Raise_Then_Help_Unknown_Target_Keeps_Order;

   --  KI-023 pin: a surplus positional and an invalid typed value in one argv
   --  print only the unexpected argument, exit 2 (the binding error stays silent).

   procedure Test_Surplus_Argument_Hides_Invalid_Typed_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.55 llr_9_val.33
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Name     : constant Args.Argument_Access := Occ.String_Args.Create_Argument (Name => "name");
      Code     : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Name);
      Root.Add_Option (App, Slot);
      Code := Root.Run (App, Occ.Argv ("a --slot 17 extra"), Out_Sink, Err_Sink);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Usage_Error, "a surplus argument exits with the usage code, got" & Code'Image);
         Assert (Has (Err_Text, "unexpected argument 'extra'"), "the surplus argument is named; got: " & Err_Text);
         Assert (not Has (Err_Text, "not an integer"), "no value error is printed; got: " & Err_Text);
      end;
   end Test_Surplus_Argument_Hides_Invalid_Typed_Value;

   --  The unexpected-argument diagnostic names a surplus token that holds non-ASCII text, octet for octet
   --  (ADR-0045, U5e R4).
   procedure Test_Surplus_Argument_Non_ASCII_Is_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.55
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Name     : constant Args.Argument_Access := Occ.String_Args.Create_Argument (Name => "name");
      Surplus  : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Name);
      Code := Root.Run (App, Occ.Argv ("a " & Surplus), Out_Sink, Err_Sink);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Usage_Error, "a surplus argument exits with the usage code, got" & Code'Image);
         Assert
           (Has (Err_Text, "unexpected argument '" & Surplus & "'"),
            "the surplus argument is named octet for octet; got: " & Err_Text);
      end;
   end Test_Surplus_Argument_Non_ASCII_Is_Named;

   --  A non-sensitive environment value that is not an integer and holds an ill-formed byte: the diagnostic
   --  carries U+FFFD for the byte, never the byte; a sensitive one shows neither the text nor the byte.
   procedure Test_Env_Conversion_Failure_Malformed_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the repair of an echoed environment value is not stated by a requirement
      pragma Unreferenced (T);
      Bad : constant String := "caf" & Character'Val (16#FF#) & "x";
   begin
      for Sensitive in Boolean loop
         declare
            App      : constant Root.Root_Command_Access := New_App;
            Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
            Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
            Env      : constant Args.Argument_Access :=
              Slot_Args.Create_Environment_Variable (Name => "CAPTURED_SLOT_R4", Sensitive => Sensitive);
            Code     : Root.Exit_Code;
         begin
            Ada.Environment_Variables.Set ("CAPTURED_SLOT_R4", Bad);
            Root.Add_Environment_Variable (App, Env);
            Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
            Ada.Environment_Variables.Clear ("CAPTURED_SLOT_R4");
            declare
               Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
            begin
               Assert (Code = Root.Exit_Usage_Error, "a bad environment value exits 2, got" & Code'Image);
               Assert
                 (not Has (Err_Text, "" & Character'Val (16#FF#)), "the ill-formed byte is gone; got: " & Err_Text);
               Assert (Has (Err_Text, "CAPTURED_SLOT_R4"), "the variable is named; got: " & Err_Text);
               if Sensitive then
                  Assert (not Has (Err_Text, "caf"), "a sensitive value is not shown; got: " & Err_Text);
               end if;
            end;
         end;
      end loop;
   end Test_Env_Conversion_Failure_Malformed_Value;

   --  An unknown option that holds non-ASCII text is named octet for octet; an ill-formed byte of the token
   --  is shown as U+FFFD, never as the byte (ADR-0045, U5e R6).
   procedure Test_Unknown_Option_Non_ASCII_And_Malformed_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.40
      pragma Unreferenced (T);
      Accent    : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Malformed : constant String := "a" & Character'Val (16#FF#) & "b";
      Repaired  : constant String :=
        "a" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "b";
   begin
      for Case_Index in 1 .. 2 loop
         declare
            App      : constant Root.Root_Command_Access := New_App;
            Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
            Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
            Token    : constant String := (if Case_Index = 1 then Accent else Malformed);
            Code     : Root.Exit_Code;
         begin
            Code := Root.Run (App, Occ.Argv ("--" & Token), Out_Sink, Err_Sink);
            declare
               Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
               Shown    : constant String := (if Case_Index = 1 then Accent else Repaired);
            begin
               Assert (Code = Root.Exit_Usage_Error, "an unknown option exits 2, got" & Code'Image);
               Assert
                 (Has (Err_Text, "unknown option '--" & Shown & "'"),
                  "the unknown option is named, repaired when ill formed; got: " & Err_Text);
               Assert
                 (not Has (Err_Text, "" & Character'Val (16#FF#)), "the ill-formed byte is gone; got: " & Err_Text);
            end;
         end;
      end loop;
   end Test_Unknown_Option_Non_ASCII_And_Malformed_Named;

   --  The did-you-mean line of an unknown command names a non-ASCII command octet for octet.
   procedure Test_Suggestion_Non_ASCII_Command_Named (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the spelling of a suggested non-ASCII name is not stated by a requirement
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Accent   : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, Accent, Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      pragma Unreferenced (Sub_Id);
      Code := Root.Run (App, Occ.Argv ("cafe"), Out_Sink, Err_Sink);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Usage_Error, "an unknown command exits 2, got" & Code'Image);
         Assert
           (Has (Err_Text, "a similar command exists: '" & Accent & "'"),
            "the suggestion names the command octet for octet; got: " & Err_Text);
      end;
   end Test_Suggestion_Non_ASCII_Command_Named;

   --  --version answers before parsing, with a non-ASCII version, octet for octet.
   procedure Test_Early_Exit_Version_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the early answer of a non-ASCII version is not stated by a requirement
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Version  : constant String := "1." & Character'Val (16#E2#) & Character'Val (16#9C#) & Character'Val (16#93#);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Set_Version (App, Version);
      Code := Root.Run (App, Occ.Argv ("--version"), Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
      begin
         Assert (Code = Root.Exit_Success, "--version exits 0, got" & Code'Image);
         Assert (Has (Out_Text, " " & Version), "the version is printed octet for octet; got: " & Out_Text);
      end;
   end Test_Early_Exit_Version_Non_ASCII;

   --  The hidden __complete lists a non-ASCII command octet for octet.
   procedure Test_Complete_Lists_Non_ASCII_Command (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the candidates of a non-ASCII command are not stated by a requirement
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Accent   : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Sub_Id   : constant Cmd.Command_Id := Occ.Add_Sub (App, Accent, Occ.Sub_Handler'Access);
      Argv     : Occ.Native.Vector := Occ.Argv ("__complete --");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      pragma Unreferenced (Sub_Id);
      Occ.Native.Append (Argv, "caf");
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      declare
         Out_Text : constant String := To_UTF_8 (Term.Captured (Out_Sink));
      begin
         Assert (Code = Root.Exit_Success, "__complete exits 0, got" & Code'Image);
         Assert (Has (Out_Text, Accent), "the candidate is listed octet for octet; got: " & Out_Text);
      end;
   end Test_Complete_Lists_Non_ASCII_Command;

   --  A raising post-handler hook runs after the handler; the run exits with
   --  exit code 3 and the handler ran exactly once.
   procedure Test_Raising_Post_Hook_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Handler_Calls := 0;
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Post_Hook'Access);
      Root.Set_Handler (App, Counting_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a raising post hook exits with 3, got" & Code'Image);
      Assert (Handler_Calls = 1, "the handler ran before the post hook, got" & Natural'Image (Handler_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
         "stderr carries the post hook exception message; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Post_Hook_Exits_3;

   --  Ordering rule (first failure wins): a finalizer that raises after the
   --  handler already failed with exit code 4 keeps exit code 4, still
   --  reports its exception on stderr, and runs once.
   procedure Test_Raising_Finalizer_After_Earlier_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Set_Handler (App, Failing_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Raising_Finalize_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = 4, "the earlier handler failure keeps its exit code 4, got" & Code'Image);
      Assert (Finalize_Calls = 1, "On_Finalize runs once after an earlier error, got" & Natural'Image (Finalize_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "finalizer boom"),
         "stderr still reports the finalizer exception; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Finalizer_After_Earlier_Error;

   --  P1: a raising On_Finalize hook on an early-success path (--help) still
   --  turns the run into exit 3: the flag is read after finalization.
   procedure Test_Raising_Finalizer_On_Help_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Register_Global_Hook (App, Hks.On_Finalize, Raising_Finalize_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--help"), Out_Sink, Err_Sink);
      Assert
        (Integer (Code) = Integer (Root.Exit_Internal), "a raising finalizer on --help exits with 3, got" & Code'Image);
      Assert (Finalize_Calls = 1, "On_Finalize runs once on --help, got" & Natural'Image (Finalize_Calls));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "finalizer boom"),
         "stderr carries the finalizer exception on --help; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Finalizer_On_Help_Exits_3;

   --  P1: a failed handler (exit 4) with a raising post-handler hook keeps the
   --  handler's exit code; the hook exception is still printed on stderr.
   procedure Test_Raising_Post_Hook_After_Failed_Handler_Keeps_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Set_Handler (App, Failing_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Post_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = 4, "a failed handler keeps its exit code 4 over a raising post hook, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
         "stderr still reports the post hook exception; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Post_Hook_After_Failed_Handler_Keeps_Code;

   --  A handler that reported an error diagnostic and a raising post hook:
   --  the diagnostic path still reports the hook exception and keeps the
   --  handler's code (not 3).
   procedure Test_Raising_Post_Hook_After_Reported_Diagnostic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Set_Handler (App, Reporting_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Post_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) /= Integer (Root.Exit_Internal), "the reported failure keeps its code, got" & Code'Image);
      Assert (Integer (Code) /= 0, "the run still fails, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "reported failure"),
         "stderr carries the handler diagnostic; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
         "stderr also carries the post hook exception; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Post_Hook_After_Reported_Diagnostic;

   --  A handler that only chose exit code 4 (no error) and a raising post
   --  hook: the code is kept (the run was not successful), the exception is
   --  still reported.
   procedure Test_Raising_Post_Hook_After_Nonzero_Exit_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Set_Handler (App, Exit_Code_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Raising_Post_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = 4, "the handler's exit code 4 is kept over a raising post hook, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
         "stderr still reports the post hook exception; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Post_Hook_After_Nonzero_Exit_Code;

   --  A raising hook's effects on the exit code and error state are discarded
   --  (llr_3_hooks.18): the decision uses the state before the hook ran.
   procedure Test_Raising_Post_Hook_Effects_Discarded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);

      procedure Check (Handler : Exec.Handler_Procedure; Hook : Hks.Hook_Procedure; Expected : Natural; Label : String)
      is
         App      : constant Root.Root_Command_Access := New_App;
         Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Code     : Root.Exit_Code;
      begin
         Root.Set_Handler (App, Handler);
         Root.Register_Global_Hook (App, Hks.On_Post_Handler, Hook);
         Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
         Assert (Integer (Code) = Expected, Label & ": expected" & Expected'Image & ", got" & Code'Image);
         Assert
           (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
            Label & ": the exception is reported; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      end Check;
   begin
      Check (Exit_Code_Handler'Access, Zeroing_Raising_Post_Hook'Access, 4, "(a) code 4, hook sets 0");
      Check (Exit_Code_Handler'Access, Five_Raising_Post_Hook'Access, 4, "(b) code 4, hook sets 5");
      Check
        (Counting_Handler'Access,
         Five_Raising_Post_Hook'Access,
         Integer (Root.Exit_Internal),
         "(c) success, hook sets 5");
      Check (Failing_Handler'Access, Zeroing_Raising_Post_Hook'Access, 4, "(d) Set_Error, hook sets 0");
   end Test_Raising_Post_Hook_Effects_Discarded;

   --  (e)/(f) A raising hook that reported an error diagnostic first: the
   --  report is not emitted and does not replace the outcome (llr_3_hooks.18).
   procedure Test_Raising_Post_Hook_Reports_Discarded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);

      procedure Check (Handler : Exec.Handler_Procedure; Expected : Natural; Label : String) is
         App      : constant Root.Root_Command_Access := New_App;
         Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Code     : Root.Exit_Code;
      begin
         Root.Set_Handler (App, Handler);
         Root.Register_Global_Hook (App, Hks.On_Post_Handler, Reporting_Raising_Post_Hook'Access);
         Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
         Assert (Integer (Code) = Expected, Label & ": expected" & Expected'Image & ", got" & Code'Image);
         Assert
           (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
            Label & ": the exception is reported; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
         Assert
           (not Has (To_UTF_8 (Term.Captured (Err_Sink)), "hook reported"),
            Label & ": the hook's report is not emitted; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      end Check;
   begin
      Check (Exit_Code_Handler'Access, 4, "(e) code 4");
      Check (Counting_Handler'Access, Integer (Root.Exit_Internal), "(f) success");
   end Test_Raising_Post_Hook_Reports_Discarded;

   --  (g) A raising hook that cleared the reported list: the handler's
   --  diagnostic is still emitted, its code kept, and nothing escapes Run.
   procedure Test_Raising_Post_Hook_Clearing_Reports (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Set_Handler (App, Reporting_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Handler, Clearing_Raising_Post_Hook'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Usage_Error), "(g) the handler's code is kept, got" & Code'Image);
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "reported failure"),
         "(g) the handler's diagnostic is still emitted; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Has (To_UTF_8 (Term.Captured (Err_Sink)), "post boom"),
         "(g) the exception is reported; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Raising_Post_Hook_Clearing_Reports;

   --  Metadata under the former hook-exception key, in any case, is plain
   --  user metadata: no callback-error, exit 0.
   procedure Test_Metadata_Key_Does_Not_Spoof_Hook_Exception (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Set_Handler (App, Spoofing_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Integer (Code) = 0, "spoofed metadata does not fail the run, got" & Code'Image);
      Assert
        (not Has (To_UTF_8 (Term.Captured (Err_Sink)), "spoofed boom"),
         "stderr must not echo the spoofed value; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
   end Test_Metadata_Key_Does_Not_Spoof_Hook_Exception;

   --  A failing handler that sets the former key keeps its own code, with no
   --  callback-error and no echo of the spoofed value.
   procedure Test_Metadata_Key_Does_Not_Spoof_On_Failed_Handler (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);

      procedure Check (Handler : Exec.Handler_Procedure; Expected : Natural; Label : String) is
         App      : constant Root.Root_Command_Access := New_App;
         Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
         Code     : Root.Exit_Code;
      begin
         Root.Set_Handler (App, Handler);
         Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
         Assert (Integer (Code) /= Integer (Root.Exit_Internal), Label & ": no exit 3, got" & Code'Image);
         Assert (Integer (Code) = Expected, Label & ": own code" & Expected'Image & ", got" & Code'Image);
         Assert
           (not Has (To_UTF_8 (Term.Captured (Err_Sink)), "spoofed boom"),
            Label & ": no echo; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
         Assert
           (not Has (To_UTF_8 (Term.Captured (Err_Sink)), "callback-error"),
            Label & ": no callback-error; got: " & To_UTF_8 (Term.Captured (Err_Sink)));
      end Check;
   begin
      Check (Spoofing_Failing_Handler'Access, 4, "Set_Error");
      Check (Spoofing_Reporting_Handler'Access, Integer (Root.Exit_Usage_Error), "Report");
   end Test_Metadata_Key_Does_Not_Spoof_On_Failed_Handler;

   --  A raising finalizer on --version exits 3 (finalizers run on that path).
   procedure Test_Raising_Finalizer_On_Version_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18 llr_7_exit_codes.17
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Register_Global_Hook (App, Hks.On_Finalize, Raising_Finalize_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--version"), Out_Sink, Err_Sink);
      Assert
        (Integer (Code) = Integer (Root.Exit_Internal),
         "a raising finalizer on --version exits with 3, got" & Code'Image);
   end Test_Raising_Finalizer_On_Version_Exits_3;

   --  A subcommand-scoped On_Finalize hook runs exactly once on the success
   --  path (RRD-F2 / T4, llr_3_hooks.8).
   procedure Test_Subcommand_Finalize_Success (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
   begin
      Finalize_Calls := 0;
      Root.Register_Hook (App, Hks.On_Finalize, Count_Finalize_Hook'Access, Sub);
      declare
         R : constant Captured_Run := Run_Captured (App, "sub");
      begin
         Assert (R.Code = Root.Exit_Success, "sub must succeed; stderr: " & R.Stderr);
         Assert (Finalize_Calls = 1, "sub-scoped On_Finalize on success, got" & Natural'Image (Finalize_Calls));
      end;
   end Test_Subcommand_Finalize_Success;

   --  A subcommand-scoped On_Finalize hook runs exactly once on a validation
   --  error of that subcommand (RRD-F2 / T4, llr_3_hooks.8).
   procedure Test_Subcommand_Finalize_Validation_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
   begin
      Finalize_Calls := 0;
      Root.Add_Option (App, Sub, New_Output (With_Default => False));
      Root.Register_Hook (App, Hks.On_Finalize, Count_Finalize_Hook'Access, Sub);
      declare
         R : constant Captured_Run := Run_Captured (App, "sub");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "missing sub option is a usage error; stderr: " & R.Stderr);
         Assert
           (Finalize_Calls = 1, "sub-scoped On_Finalize on a validation error, got" & Natural'Image (Finalize_Calls));
      end;
   end Test_Subcommand_Finalize_Validation_Error;

   --  A subcommand-scoped On_Finalize hook runs exactly once on a handler
   --  Constraint_Error, which is caught at the dispatch boundary: exit 3, no
   --  propagation (RRD-F2 / T4, llr_3_hooks.8, llr_1_cmd.24).
   procedure Test_Subcommand_Finalize_Constraint_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_1_cmd.24
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub      : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Raising_Constraint_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Register_Hook (App, Hks.On_Finalize, Count_Finalize_Hook'Access, Sub);
      Code := Root.Run (App, Occ.Argv ("sub"), Out_Sink, Err_Sink);
      Assert
        (Integer (Code) = Integer (Root.Exit_Internal), "a handler Constraint_Error exits with 3, got" & Code'Image);
      Assert
        (Finalize_Calls = 1,
         "sub-scoped On_Finalize runs on the handler failure path, got" & Natural'Image (Finalize_Calls));
   end Test_Subcommand_Finalize_Constraint_Error;

   --  A subcommand-scoped On_Finalize hook runs exactly once on the handler
   --  Program_Error loud re-raise path (RRD-F2 / T4, llr_3_hooks.8).
   procedure Test_Subcommand_Finalize_Program_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Sub      : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Raising_Program_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Finalize_Calls := 0;
      Root.Register_Hook (App, Hks.On_Finalize, Count_Finalize_Hook'Access, Sub);
      Code := Root.Run (App, Occ.Argv ("sub"), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "a handler Program_Error exits with 3, got" & Code'Image);
      Assert
        (Finalize_Calls = 1,
         "sub-scoped On_Finalize runs once after a raising handler, got" & Natural'Image (Finalize_Calls));
   end Test_Subcommand_Finalize_Program_Error;

   --  A nested Run from a handler is detected and rejected loudly (A15,
   --  llr_1_cmd.18): the original Program_Error still propagates, the outer
   --  parsed value is untouched, the outer finalizer runs once and the rejected
   --  inner Run never fires its own finalizer.
   procedure Test_Nested_Run_From_Handler_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Outer    : constant Cmd.Command_Id := Occ.Add_Sub (App, "outer", Handler_Calls_Run'Access);
      Inner    : constant Cmd.Command_Id := Occ.Add_Sub (App, "inner", Occ.Sub_Handler'Access);
      Opt      : constant Args.Argument_Access := New_Output;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Outer_Value_Handle := Opt;
      Root.Add_Option (App, Outer, Opt);
      Nested_App := App;
      Outer_Finalize_Calls := 0;
      Inner_Finalize_Calls := 0;
      Nested_Inner_Code := Root.Exit_Success;
      Outer_Read_Before := +"";
      Outer_Read_After := +"";
      Root.Register_Hook (App, Hks.On_Finalize, Count_Outer_Finalize_Hook'Access, Outer);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Inner_Finalize_Hook'Access, Inner);
      Code := Root.Run (App, Occ.Argv ("outer --output outer-value"), Out_Sink, Err_Sink);
      Assert (Integer (Code) = Integer (Root.Exit_Internal), "the outer Program_Error exits with 3, got" & Code'Image);
      Assert (Nested_Inner_Code = Root.Exit_Internal, "the nested Run must be rejected with Exit_Internal");
      Assert
        (Has (As_UTF_8 (Term.Captured (Err_Sink)), "nested Run is not supported"),
         "the nested Run must fail loudly; stderr: " & As_UTF_8 (Term.Captured (Err_Sink)));
      Assert (Outer_Read_Before = To_String_Type ("outer-value"), "the option is read before the nested call");
      Assert
        (Outer_Read_After = To_String_Type ("outer-value"),
         "the outer parsed value must survive the nested Run; got: " & As_UTF_8 (Outer_Read_After));
      Assert
        (Inner_Finalize_Calls = 0,
         "the rejected nested Run must not fire its finalizer, got" & Natural'Image (Inner_Finalize_Calls));
      Assert (Outer_Finalize_Calls = 1, "the outer finalizer runs once, got" & Natural'Image (Outer_Finalize_Calls));
   end Test_Nested_Run_From_Handler_Rejected;

   --  A nested Run from an On_Pre_Handler hook is rejected loudly, the outer
   --  run still succeeds and the outer parsed value survives (A15,
   --  llr_1_cmd.18 / llr_3_hooks.8).
   procedure Test_Nested_Run_From_Hook_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Sub   : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Inner : constant Cmd.Command_Id := Occ.Add_Sub (App, "inner", Occ.Sub_Handler'Access);
      Opt   : constant Args.Argument_Access := New_Output;
   begin
      Outer_Value_Handle := Opt;
      Root.Add_Option (App, Sub, Opt);
      Nested_App := App;
      Outer_Finalize_Calls := 0;
      Inner_Finalize_Calls := 0;
      Nested_Inner_Code := Root.Exit_Success;
      Outer_Read_Before := +"";
      Outer_Read_After := +"";
      Root.Register_Hook (App, Hks.On_Pre_Handler, Hook_Calls_Run'Access, Sub);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Outer_Finalize_Hook'Access, Sub);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Inner_Finalize_Hook'Access, Inner);
      declare
         R : constant Captured_Run := Run_Captured (App, "sub --output outer-value");
      begin
         Assert (R.Code = Root.Exit_Success, "the outer run still succeeds, got" & R.Code'Image);
         Assert (Nested_Inner_Code = Root.Exit_Internal, "the nested Run must be rejected with Exit_Internal");
         Assert (Has (R.Stderr, "nested Run is not supported"), "the nested Run must fail loudly; stderr: " & R.Stderr);
         Assert (Outer_Read_Before = To_String_Type ("outer-value"), "the option is read before the nested call");
         Assert
           (Outer_Read_After = To_String_Type ("outer-value"),
            "the outer parsed value must survive the nested Run; got: " & As_UTF_8 (Outer_Read_After));
         Assert
           (Inner_Finalize_Calls = 0,
            "the rejected nested Run must not fire its finalizer, got" & Natural'Image (Inner_Finalize_Calls));
         Assert (Outer_Finalize_Calls = 1, "the outer finalizer runs once, got" & Natural'Image (Outer_Finalize_Calls));
      end;
   end Test_Nested_Run_From_Hook_Rejected;

   --  A nested Run from a middleware (invoked through a nested Execute_Command
   --  while the outer Run is in progress) is rejected loudly, the outer run
   --  succeeds and the outer parsed value survives (A15, llr_1_cmd.18 /
   --  llr_3_hooks.8).
   procedure Test_Nested_Run_From_Middleware_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Outer   : constant Cmd.Command_Id := Occ.Add_Sub (App, "outer", Handler_Runs_Middleware'Access);
      Inner   : constant Cmd.Command_Id := Occ.Add_Sub (App, "inner", Occ.Sub_Handler'Access);
      Opt     : constant Args.Argument_Access := New_Output;
      Mw_Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Outer_Value_Handle := Opt;
      Root.Add_Option (App, Outer, Opt);
      Nested_App := App;
      Outer_Finalize_Calls := 0;
      Inner_Finalize_Calls := 0;
      Nested_Inner_Code := Root.Exit_Success;
      Outer_Read_Before := +"";
      Outer_Read_After := +"";
      Mw_Sink_Runs := 0;
      Mw_Engine := Exec.Create_Engine;
      Exec.Attach_Handler (Mw_Engine, 7, Mw_Sink_Handler'Access);
      Exec.Register_Middleware (Mw_Engine, 7, Middleware_Calls_Run'Access);
      Cmd.Path_Vectors.Append (Mw_Path, 7);
      Mw_Context := Ctx.Create_Context (7, Mw_Path);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Outer_Finalize_Hook'Access, Outer);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Inner_Finalize_Hook'Access, Inner);
      declare
         R : constant Captured_Run := Run_Captured (App, "outer --output outer-value");
      begin
         Assert (R.Code = Root.Exit_Success, "the outer run still succeeds, got" & R.Code'Image);
         Assert (Nested_Inner_Code = Root.Exit_Internal, "the nested Run must be rejected with Exit_Internal");
         Assert (Has (R.Stderr, "nested Run is not supported"), "the nested Run must fail loudly; stderr: " & R.Stderr);
         Assert (Mw_Sink_Runs = 1, "the middleware chain completes, got" & Natural'Image (Mw_Sink_Runs));
         Assert (Outer_Read_Before = To_String_Type ("outer-value"), "the option is read before the nested call");
         Assert
           (Outer_Read_After = To_String_Type ("outer-value"),
            "the outer parsed value must survive the nested Run; got: " & As_UTF_8 (Outer_Read_After));
         Assert
           (Inner_Finalize_Calls = 0,
            "the rejected nested Run must not fire its finalizer, got" & Natural'Image (Inner_Finalize_Calls));
         Assert (Outer_Finalize_Calls = 1, "the outer finalizer runs once, got" & Natural'Image (Outer_Finalize_Calls));
      end;
   end Test_Nested_Run_From_Middleware_Rejected;

   --  A nested Run from a handler followed by an outer Constraint_Error keeps
   --  the outer scope and the outer last error in the fallback finalizer; the
   --  rejected nested Run is loud and never fires its own finalizer (A15,
   --  llr_1_cmd.18 / llr_3_hooks.8).
   procedure Test_Nested_Run_Outer_Constraint_Keeps_Outer_Scope (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Outer : constant Cmd.Command_Id := Occ.Add_Sub (App, "outer", Handler_Calls_Run_Then_Constraint'Access);
      Inner : constant Cmd.Command_Id := Occ.Add_Sub (App, "inner", Occ.Sub_Handler'Access);
      Opt   : constant Args.Argument_Access := New_Output;
   begin
      Outer_Value_Handle := Opt;
      Root.Add_Option (App, Outer, Opt);
      Nested_App := App;
      Outer_Finalize_Calls := 0;
      Inner_Finalize_Calls := 0;
      Nested_Inner_Code := Root.Exit_Success;
      Outer_Read_Before := +"";
      Outer_Read_After := +"";
      Outer_Finalize_Had_Error := False;
      Outer_Finalize_Error := +"";
      Root.Register_Hook (App, Hks.On_Finalize, Count_Outer_Finalize_Hook'Access, Outer);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Inner_Finalize_Hook'Access, Inner);
      begin
         declare
            R : constant Captured_Run := Run_Captured (App, "outer --output outer-value");
         begin
            Assert (R.Code = Root.Exit_Internal, "the outer Constraint_Error exits with 3, got" & R.Code'Image);
            Assert
              (Has (R.Stderr, "outer constraint boom"),
               "the outer callback error is reported on stderr; got: " & R.Stderr);
         end;
         Assert (Nested_Inner_Code = Root.Exit_Internal, "the nested Run must be rejected with Exit_Internal");
         Assert
           (Inner_Finalize_Calls = 0,
            "the rejected nested Run must not fire its finalizer, got" & Natural'Image (Inner_Finalize_Calls));
         Assert
           (Outer_Finalize_Calls = 1,
            "the outer fallback finalizer runs once, got" & Natural'Image (Outer_Finalize_Calls));
         --  The raised handler is recorded in the run's context before the finalizers
         --  run (human decision 2026-11-05, ADR-0042, layer 4): the finalizer observes it, and the
         --  error state and its message are what it reads.
         Assert (Outer_Finalize_Had_Error, "the outer finalizer observes the recorded callback error");
         Assert
           (Has (As_UTF_8 (Outer_Finalize_Error), "outer constraint boom"),
            "the outer finalizer observes the outer callback message; got: " & As_UTF_8 (Outer_Finalize_Error));
         Assert
           (Outer_Read_After = To_String_Type ("outer-value"),
            "the outer parsed value must survive the nested Run; got: " & As_UTF_8 (Outer_Read_After));
      end;
   end Test_Nested_Run_Outer_Constraint_Keeps_Outer_Scope;

   --  A nested Run through the injected-sink overload with OTHER sinks is
   --  rejected before it can swap the active sinks (A17 / RRD4-F1): the
   --  inner sinks stay empty, the rejection lands on the outer stderr, the
   --  outer sinks are still active after the call, and the outer run
   --  completes normally.
   procedure Test_Nested_Run_Injected_Sinks_Untouched (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Outer    : constant Cmd.Command_Id := Occ.Add_Sub (App, "outer", Handler_Calls_Nested_Injected_Run'Access);
      Inner    : constant Cmd.Command_Id := Occ.Add_Sub (App, "inner", Occ.Sub_Handler'Access);
      Opt      : constant Args.Argument_Access := New_Output;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
   begin
      Outer_Value_Handle := Opt;
      Root.Add_Option (App, Outer, Opt);
      Nested_App := App;
      Outer_Finalize_Calls := 0;
      Inner_Finalize_Calls := 0;
      Nested_Inner_Code := Root.Exit_Success;
      Outer_Read_Before := +"";
      Outer_Read_After := +"";
      Root.Register_Hook (App, Hks.On_Finalize, Count_Outer_Finalize_Hook'Access, Outer);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Inner_Finalize_Hook'Access, Inner);
      declare
         R : constant Captured_Run := Run_Captured (App, Occ.Argv ("outer --output outer-value"), Out_Sink, Err_Sink);
      begin
         Assert (R.Code = Root.Exit_Success, "the outer run still succeeds, got" & R.Code'Image);
         Assert (Nested_Inner_Code = Root.Exit_Internal, "the nested Run must be rejected with Exit_Internal");
         Assert
           (Has (As_UTF_8 (Term.Captured (Err_Sink)), "nested Run is not supported"),
            "the rejection must land on the outer stderr; stderr: " & As_UTF_8 (Term.Captured (Err_Sink)));
         Assert_Text (As_UTF_8 (Term.Captured (Inner_Out_Sink)), "", "inner stdout sink");
         Assert_Text (As_UTF_8 (Term.Captured (Inner_Err_Sink)), "", "inner stderr sink");
         Assert_Text (R.Stdout, "", "outer stdout sink");
         Assert
           (Has (R.Stderr, "outer stderr still active"), "the outer stderr sink is still active; stderr: " & R.Stderr);
         Assert
           (Outer_Read_After = To_String_Type ("outer-value"),
            "the outer parsed value must survive the nested Run; got: " & As_UTF_8 (Outer_Read_After));
         Assert
           (Inner_Finalize_Calls = 0,
            "the rejected nested Run must not fire its finalizer, got" & Natural'Image (Inner_Finalize_Calls));
         Assert (Outer_Finalize_Calls = 1, "the outer finalizer runs once, got" & Natural'Image (Outer_Finalize_Calls));
      end;
   end Test_Nested_Run_Injected_Sinks_Untouched;

   --  A nested Run while the active translation callback raises is still
   --  rejected cleanly (A17 / RRD4-F2): the fixed untranslated line never
   --  consults the seam, so the nested call returns Exit_Internal, no
   --  exception escapes, and the outer run's finalization / last error are
   --  intact.
   procedure Test_Nested_Run_Raising_Translation_Still_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.18 llr_3_hooks.8
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Outer    : constant Cmd.Command_Id :=
        Occ.Add_Sub (App, "outer", Handler_Calls_Nested_Run_Under_Raising_Translation'Access);
      Inner    : constant Cmd.Command_Id := Occ.Add_Sub (App, "inner", Occ.Sub_Handler'Access);
      Opt      : constant Args.Argument_Access := New_Output;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Escaped  : Boolean := False;
      Code     : Root.Exit_Code := Root.Exit_Internal;
   begin
      Outer_Value_Handle := Opt;
      Root.Add_Option (App, Outer, Opt);
      Nested_App := App;
      Outer_Finalize_Calls := 0;
      Inner_Finalize_Calls := 0;
      Outer_Finalize_Had_Error := False;
      Outer_Finalize_Error := +"";
      Nested_Inner_Code := Root.Exit_Success;
      Outer_Read_Before := +"";
      Outer_Read_After := +"";
      Translation_Calls := 0;
      Raising_Translation_At := 1;
      Root.Set_Translation_Function (App, Raising_Translation'Access);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Outer_Finalize_Hook'Access, Outer);
      Root.Register_Hook (App, Hks.On_Finalize, Count_Inner_Finalize_Hook'Access, Inner);
      begin
         Code := Root.Run (App, Occ.Argv ("outer --output outer-value"), Out_Sink, Err_Sink);
      exception
         when others =>
            Escaped := True;
      end;
      Raising_Translation_At := 0;
      Aclida.CLI.I18n.Deactivate;
      Root.Clear_Translation_Function (App);
      Assert (not Escaped, "the raising translation callback must not escape the nested Run");
      Assert (Code = Root.Exit_Success, "the outer run completes normally, got" & Code'Image);
      Assert (Nested_Inner_Code = Root.Exit_Internal, "the nested Run must be rejected with Exit_Internal");
      Assert
        (Has (As_UTF_8 (Term.Captured (Err_Sink)), "nested Run is not supported"),
         "the rejection line must be present; stderr: " & As_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Translation_Calls = 0,
         "the fixed rejection must not consult the translation seam, calls:" & Natural'Image (Translation_Calls));
      Assert
        (Inner_Finalize_Calls = 0,
         "the rejected nested Run must not fire its finalizer, got" & Natural'Image (Inner_Finalize_Calls));
      Assert (Outer_Finalize_Calls = 1, "the outer finalizer runs once, got" & Natural'Image (Outer_Finalize_Calls));
      Assert (not Outer_Finalize_Had_Error, "the rejection must not set the outer last error");
      Assert
        (Outer_Read_After = To_String_Type ("outer-value"),
         "the outer parsed value must survive the nested Run; got: " & As_UTF_8 (Outer_Read_After));
   end Test_Nested_Run_Raising_Translation_Still_Rejected;

   --  A translation callback that raises while the run reports a handler failure
   --  is contained (ADR-0042, record-and-contain; T3-11 lot 4): nothing propagates,
   --  the run ends with the callback-error exit code 3, and the translator failure
   --  is written at the final reporting point.  The callback is not called again.
   procedure Test_Failure_Report_Raise_Keeps_Original (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.8 llr_7_exit_codes.17 llr_16_i18n.8 llr_16_i18n.9 llr_16_i18n.10
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code := Root.Exit_Success;
   begin
      Finalize_Calls := 0;
      Translation_Calls := 0;
      Raising_Translation_At := 2;
      Root.Set_Translation_Function (App, Raising_Translation'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Raising_Finalize_Hook'Access);
      Root.Set_Handler (App, Raising_Program_Handler'Access);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Raising_Translation_At := 0;
      Aclida.CLI.I18n.Deactivate;
      Root.Clear_Translation_Function (App);
      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Internal, "a contained translator failure ends the run with exit 3, got" & Code'Image);
         Assert
           (Has (Err_Text, "CONSTRAINT_ERROR: translation boom"),
            "the translator failure must be written at the final reporting point: " & Err_Text);
      end;
      Assert
        (Translation_Calls = 2,
         "the translator must not be called again after its failure, calls:" & Natural'Image (Translation_Calls));
   end Test_Failure_Report_Raise_Keeps_Original;

   --  A flag declared without a value given an attached value from the same
   --  argv element ends the run with the usage-error status and a diagnostic
   --  naming the flag (W1-RB B8, llr_8_parse.51).
   --  @relation(FUNC-PARSE-001)
   procedure Test_Flag_Attached_Value_Is_Usage_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.51
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag (Long_Name => "verbose", Short_Name => 'v', Description => "Verbose output");
   begin
      Root.Add_Flag (App, Verbose);
      declare
         Long_Run : constant Captured_Run := Run_Captured (App, "--verbose=x");
      begin
         Assert (Long_Run.Code = Root.Exit_Usage_Error, "--verbose=x must be a usage error");
         Assert
           (Has (Long_Run.Stderr, "option '--verbose' does not take a value"),
            "stderr names the flag; got: " & Long_Run.Stderr);
         Assert (not Occ.Root_Ran, "no handler may run on an unexpected value");
      end;
      declare
         Short_Run : constant Captured_Run := Run_Captured (App, "-v=x");
      begin
         Assert (Short_Run.Code = Root.Exit_Usage_Error, "-v=x must be a usage error");
         Assert
           (Has (Short_Run.Stderr, "option '-v' does not take a value"),
            "stderr names the short flag; got: " & Short_Run.Stderr);
      end;
   end Test_Flag_Attached_Value_Is_Usage_Error;

   ---------------------------------------------------------------------------
   --  Translator failures in a run (T3-11 lot 6, ADR-0042 section 3.7)
   ---------------------------------------------------------------------------

   --  The translator of these tests counts its calls and the parameters it
   --  is given, and raises on the call numbered Spy_Fail_At, from the call
   --  Spy_Fail_From on, or for the msgid Spy_Fail_Msgid (0 and empty: never).
   --  Otherwise it answers the msgid itself.
   Spy_Calls      : Natural := 0;
   Spy_Fail_At    : Natural := 0;
   Spy_Fail_From  : Natural := 0;
   Spy_Fail_Msgid : String_Type := +"";
   Spy_Seen       : String_Type := +"";
   --  The msgids it was asked for, in order, each followed by '|'.
   Spy_Msgids     : String_Type := +"";
   --  When set, a failing call raises without a message (an empty Message).
   Spy_Bare_Raise : Boolean := False;

   function Spy_Translation (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
      Fails : Boolean;
   begin
      Spy_Calls := Spy_Calls + 1;
      Spy_Msgids := Spy_Msgids & Aclida.CLI.I18n.Msgid (Request) & To_String_Type ("|");
      for I in 1 .. Aclida.CLI.I18n.Param_Count (Request) loop
         Spy_Seen := Spy_Seen & Aclida.CLI.I18n.Param (Request, I) & To_String_Type ("|");
      end loop;
      Fails :=
        (Spy_Fail_At > 0 and then Spy_Calls = Spy_Fail_At)
        or else (Spy_Fail_From > 0 and then Spy_Calls >= Spy_Fail_From)
        or else (Length (Spy_Fail_Msgid) > 0
                 and then To_String_Type (Aclida.CLI.I18n.Msgid (Request)) = Spy_Fail_Msgid);
      if Fails then
         if Spy_Bare_Raise then
            --  An empty message: GNAT would otherwise add the raise location to it.
            raise Constraint_Error with "";
         end if;
         raise Constraint_Error with "translation boom";
      end if;
      return Aclida.CLI.I18n.Msgid (Request);
   end Spy_Translation;

   procedure Spy_Reset (Fail_At : Natural := 0; Fail_From : Natural := 0; Fail_Msgid : String_Type := +"") is
   begin
      Spy_Calls := 0;
      Spy_Fail_At := Fail_At;
      Spy_Fail_From := Fail_From;
      Spy_Fail_Msgid := Fail_Msgid;
      Spy_Seen := +"";
      Spy_Msgids := +"";
      Spy_Bare_Raise := False;
   end Spy_Reset;

   --  The msgid of the probe hooks below: a translator call of their own, so a
   --  test can make exactly that call fail (Spy_Fail_Msgid => "probe").
   Probe_Msgid : constant String := "probe";

   --  A global hook that consults the translator, then continues.
   procedure Probe_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
      Ignored : constant String_Type := To_String_Type (Aclida.CLI.I18n.Call_Sites.Tr (Probe_Msgid, "error"));
      pragma Unreferenced (Ignored);
   begin
      Result := Hks.Hook_Types.Hook_Continue;
   end Probe_Hook;

   --  A global hook that consults the translator, then raises: the framework
   --  rolls the hook back (translator guard and reported list) before it
   --  builds the callback-error text.
   procedure Probe_Then_Raise_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
      Ignored : constant String_Type := To_String_Type (Aclida.CLI.I18n.Call_Sites.Tr (Probe_Msgid, "error"));
      pragma Unreferenced (Ignored);
   begin
      raise Constraint_Error with "hook boom";
   end Probe_Then_Raise_Hook;

   --  A fixture whose translator is the spy.
   function Spy_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Occ.New_App;
   begin
      Root.Set_Translation_Function (App, Spy_Translation'Access);
      return App;
   end Spy_App;

   --  Run ARGV on App with captured sinks; returns the exit code.
   function Run_Spy
     (App : Root.Root_Command_Access; Argv : String; Out_Text : out String_Type; Err_Text : out String_Type)
      return Root.Exit_Code
   is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : constant Root.Exit_Code := Root.Run (App, Occ.Argv (Argv), Out_Sink, Err_Sink);
   begin
      Out_Text := Term.Captured (Out_Sink);
      Err_Text := Term.Captured (Err_Sink);
      return Code;
   end Run_Spy;

   --  Index of Pattern in Text, 0 when absent.
   function Pos (Text : String; Pattern : String) return Natural
   is (Ada.Strings.Fixed.Index (Text, Pattern));

   --  Row 2 of the study table: a translator failure recorded before a parse
   --  error decides the exit code by number (3); the parse error is written first
   --  and the callback-error record at the final reporting point.
   procedure Test_Run_Translator_First_Decides_Over_Parse_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_16_i18n.8 llr_16_i18n.9 llr_16_i18n.10
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Hook'Access);
      Code := Run_Spy (App, "--nope", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Internal, "a translator failure first decides the run: exit 3, got" & Code'Image);
         Assert (Has (Err, "unknown option"), "the parse error is written: " & Err);
         Assert (Has (Err, "translation boom"), "the translator record is written: " & Err);
         Assert
           (Pos (Err, "unknown option") < Pos (Err, "translation boom"), "the record follows the parse error: " & Err);
         Assert_Text (To_UTF_8 (Out_Text), "", "row 2: stdout is empty");
         Assert_Text
           (Err,
            "error: unknown option '--nope'"
            & LF
            & "  |"
            & LF
            & "  | app --nope"
            & LF
            & "  |     ^^^^^^"
            & LF
            & "error: CONSTRAINT_ERROR: translation boom"
            & LF,
            "row 2: exact stderr");
      end;
   end Test_Run_Translator_First_Decides_Over_Parse_Error;

   --  Row 3: a parse error taken first (its number reserved before its text) keeps
   --  the usage code when the translator fails while building that text.
   procedure Test_Run_Parse_Error_First_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_16_i18n.8 llr_16_i18n.10
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type ("unknown option '{0}'"));
      Code := Run_Spy (App, "--nope", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "a parse error taken first keeps the usage code, got" & Code'Image);
         Assert (Has (Err, "unknown option"), "the parse error uses its default text: " & Err);
         Assert (Pos (Err, "unknown option") < Pos (Err, "translation boom"), "the parse error comes first: " & Err);
         Assert_Text (To_UTF_8 (Out_Text), "", "row 3: stdout is empty");
         Assert_Text
           (Err,
            "error: unknown option '--nope'"
            & LF
            & "  |"
            & LF
            & "  | app --nope"
            & LF
            & "  |     ^^^^^^"
            & LF
            & "error: CONSTRAINT_ERROR: translation boom"
            & LF,
            "row 3: exact stderr");
         Assert (Has (Err, "translation boom"), "the translator record is written: " & Err);
      end;
   end Test_Run_Parse_Error_First_Keeps_Usage_Code;

   --  A translator failure whose exception has no message: the record is the
   --  exception name alone (Record_Translator_Failure, empty Message).
   procedure Test_Run_Translator_Failure_Without_Message (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_16_i18n.8
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Spy_Bare_Raise := True;
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      Spy_Bare_Raise := False;
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Internal, "a failing translator ends the run with exit 3, got" & Code'Image);
         Assert_Text (To_UTF_8 (Out_Text), "", "stdout is empty");
         Assert_Text (Err, "error: CONSTRAINT_ERROR" & LF, "exact stderr: the exception name alone is the record");
      end;
   end Test_Run_Translator_Failure_Without_Message;

   --  Row 4: a user hook raises while the translator fails building the hook's own
   --  callback-error text: both are written, the hook's first; the code is 3.
   procedure Test_Run_Hook_Raise_With_Translator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_3_hooks.8 llr_16_i18n.8
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type ("the hook at {0} raised the exception '{1}': {2}"));
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Then_Raise_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Internal, "the raised hook ends the run with exit 3, got" & Code'Image);
         Assert (Has (Err, "hook boom"), "the hook's exception is reported: " & Err);
         Assert (Has (Err, "translation boom"), "the translator failure is reported too: " & Err);
         Assert (Pos (Err, "hook boom") < Pos (Err, "translation boom"), "the hook's report comes first: " & Err);
         Assert_Text (To_UTF_8 (Out_Text), "", "row 4: stdout is empty");
         Assert_Text
           (Err,
            "error: the hook at On_Pre_Parse raised the exception 'CONSTRAINT_ERROR': hook boom"
            & LF
            & "error: CONSTRAINT_ERROR: translation boom"
            & LF,
            "row 4: exact stderr");
      end;
   end Test_Run_Hook_Raise_With_Translator_Failure;

   --  Row 5 (hook part): the translator fails inside a hook that then raises: the
   --  hook's record is rolled back with the guard, so the hook's own text is built
   --  with the translator enabled (a second call) and no record survives.
   procedure Test_Run_Rolled_Back_Hook_Restores_Guard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.9 llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Then_Raise_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Internal, "the raised hook ends the run with exit 3, got" & Code'Image);
         --  The second consultation is answered by the spy with the msgid itself:
         --  the report is written with the translator enabled again.
         Assert (Has (Err, "the hook at"), "the hook's report is written: " & Err);
         Assert (not Has (Err, "translation boom"), "the rolled-back record must not be written: " & Err);
         Assert
           (Pos (To_UTF_8 (Spy_Msgids), Probe_Msgid & "|the hook at {0} raised") > 0,
            "the guard is restored: the hook's own text consults the translator right after the probe: "
            & To_UTF_8 (Spy_Msgids));
      end;
   end Test_Run_Rolled_Back_Hook_Restores_Guard;

   --  Rows 7 and 8: a translator failure in On_Finalize. With a successful body the
   --  code is 3 and the record is written at the final point; with a usage error
   --  body the usage code stands (the parse error decided first).
   procedure Test_Run_Finalize_Translator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_3_hooks.12 llr_16_i18n.10
      pragma Unreferenced (T);
      App_Ok             : constant Root.Root_Command_Access := Spy_App;
      App_Bad            : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App_Ok, Hks.On_Finalize, Probe_Hook'Access);
      Code := Run_Spy (App_Ok, "", Out_Text, Err_Text);
      Assert
        (Code = Root.Exit_Internal,
         "a translator failure in On_Finalize decides a successful run: exit 3, got" & Code'Image);
      Assert_Text (To_UTF_8 (Err_Text), "error: CONSTRAINT_ERROR: translation boom" & LF, "row 7: exact stderr");
      Assert_Text (To_UTF_8 (Out_Text), "", "row 7: stdout is empty");
      Assert (Has (To_UTF_8 (Err_Text), "translation boom"), "the record is written: " & To_UTF_8 (Err_Text));

      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App_Bad, Hks.On_Finalize, Probe_Hook'Access);
      --  The spy answers the parse error's msgid verbatim (the template, unsubstituted), and the
      --  framework renders what the translator returns verbatim (FUNC-I18N-004).
      Code := Run_Spy (App_Bad, "--nope", Out_Text, Err_Text);
      Assert_Text (To_UTF_8 (Out_Text), "", "row 8: stdout is empty");
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "a usage error decided first keeps its code, got" & Code'Image);
         Assert
           (Pos (Err, "unknown option") > 0 and then Pos (Err, "unknown option") < Pos (Err, "translation boom"),
            "the parse error is written, then the record: " & Err);
         Assert_Text
           (Err,
            "error: unknown option '{0}'"
            & LF
            & "  |"
            & LF
            & "  | app --nope"
            & LF
            & "  |     ^^^^^^"
            & LF
            & "error: CONSTRAINT_ERROR: translation boom"
            & LF,
            "row 8: exact stderr");
      end;
   end Test_Run_Finalize_Translator_Failure;

   --  Row 13: an in-run --help with a translator failure: the help is written in
   --  default texts and the record follows on stderr; the code is 3.
   procedure Test_Run_Help_With_Translator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_16_i18n.8 llr_16_i18n.10
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_At => 1);
      Code := Run_Spy (App, "--help", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Internal, "a help request with a translator failure exits 3, got" & Code'Image);
      --  The first lookup failed, so the translator is off for the rest of the run:
      --  the whole help text is the default text, as it is written without a translator.
      Assert
        (To_UTF_8 (Out_Text) = Run_Captured (New_App, "--help").Stdout,
         "the help text is the complete default text: " & To_UTF_8 (Out_Text));
      Assert (Has (To_UTF_8 (Err_Text), "translation boom"), "the record is written on stderr: " & To_UTF_8 (Err_Text));
      Assert_Text (To_UTF_8 (Err_Text), "error: CONSTRAINT_ERROR: translation boom" & LF, "row 13: exact stderr");
   end Test_Run_Help_With_Translator_Failure;

   --  Row 14: a help request after an earlier failure of the run: the record is
   --  written once, by the help drain, and the code is the earlier failure's 3.
   procedure Test_Run_Help_After_Earlier_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_16_i18n.9
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Hook'Access);
      Code := Run_Spy (App, "--help", Out_Text, Err_Text);
      declare
         Err   : constant String := To_UTF_8 (Err_Text);
         First : constant Natural := Pos (Err, "translation boom");
      begin
         Assert (Code = Root.Exit_Internal, "the earlier failure decides the help run: 3, got" & Code'Image);
         Assert (First > 0, "the record is written: " & Err);
         Assert_Text
           (To_UTF_8 (Out_Text), Run_Captured (New_App, "--help").Stdout, "row 14: the help text is the default text");
         Assert_Text (Err, "error: CONSTRAINT_ERROR: translation boom" & LF, "row 14: exact stderr");
         Assert (Pos (Err (First + 1 .. Err'Last), "translation boom") = 0, "the record is written once: " & Err);
      end;
   end Test_Run_Help_After_Earlier_Failure;

   --  Q4 and the guard lifecycle: a standalone Generate_Help propagates a raising
   --  translator, and a standalone help after a run that recorded a failure
   --  consults the translator again (the run cleared the guard on exit).
   procedure Test_Standalone_Help_Propagates_And_Guard_Is_Run_Scoped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.8 llr_16_i18n.9
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Propagated         : Boolean := False;
      Out_Text, Err_Text : String_Type;
      Code               : Root.Exit_Code;
      Calls_Before       : Natural;
   begin
      Spy_Reset (Fail_At => 1);
      begin
         declare
            Ignored : constant Aclida.UTF_8.UTF_8_String := Root.Generate_Help (App);
            pragma Unreferenced (Ignored);
         begin
            null;
         end;
      exception
         when Constraint_Error =>
            Propagated := True;
      end;
      Assert (Propagated, "a standalone Generate_Help propagates the translator's exception (Q4)");

      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Internal, "the probe run records a failure, got" & Code'Image);

      Spy_Reset;
      Calls_Before := Spy_Calls;
      declare
         Text : constant Aclida.UTF_8.UTF_8_String := Root.Generate_Help (App);
         pragma Unreferenced (Text);
      begin
         null;
      end;
      Assert (Spy_Calls > Calls_Before, "after the run the guard is cleared: the help consults again");
   end Test_Standalone_Help_Propagates_And_Guard_Is_Run_Scoped;

   --  The severity word of a diagnostic is a translator call too: a failure on
   --  "error" is contained like any other, the parse error keeps its order.
   procedure Test_Run_Severity_Lookup_Failure_Is_Contained (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.8 llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type ("error"));
      Code := Run_Spy (App, "--nope", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "the parse error keeps its usage code, got" & Code'Image);
         Assert (Has (Err, "unknown option"), "the parse error is written in default texts: " & Err);
         Assert (Has (Err, "translation boom"), "the severity failure is recorded: " & Err);
      end;
   end Test_Run_Severity_Lookup_Failure_Is_Contained;

   --  llr_16_i18n.11: a redacted sensitive value reaches the translator as the
   --  marker, and the callback-error report masks the exception message.
   Observed_Redacted_Message : String_Type := +"";
   Observed_Redacted_Calls   : Natural := 0;

   procedure Capture_Redacted (Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) is
      pragma Unreferenced (Name);
   begin
      Observed_Redacted_Calls := Observed_Redacted_Calls + 1;
      Observed_Redacted_Message := To_String_Type (Message);
   end Capture_Redacted;

   procedure Test_Redacted_Consultation_Masks_Failure_Report (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11 llr_16_i18n.10
      pragma Unreferenced (T);
      Default : constant String_Type := To_String_Type ("default");
      Shown   : String_Type;
   begin
      Aclida.CLI.I18n.Activate (Spy_Translation'Access, "fr");
      Aclida.CLI.I18n.Failure_Test_Seam.Clear_Translator_Disabled;
      Aclida.CLI.I18n.Failure_Test_Seam.Set_Policy (Aclida.CLI.I18n.Fallback);
      Aclida.CLI.I18n.Failure_Test_Seam.Set_Observer (Capture_Redacted'Access);
      Observed_Redacted_Calls := 0;
      Spy_Reset (Fail_At => 1);
      begin
         Shown :=
           String_Types.To_String_Type
             (Aclida.CLI.I18n.Call_Sites.Tr_Template
                (Msgid   => "value {0}",
                 Ctxt    => "error",
                 Params  => [1 => Aclida.CLI.I18n.Call_Sites.To_Param ("<redacted>")],
                 Default => Aclida_Parse_Support.To_UTF (Default)));
         Assert (Shown = Default, "the default stands for the failing call");
         Assert (Observed_Redacted_Calls = 1, "the failure is observed once, calls:" & Observed_Redacted_Calls'Image);
         Assert
           (Observed_Redacted_Message = To_String_Type ("<redacted>"),
            "a redacted consultation masks the report: " & To_UTF_8 (Observed_Redacted_Message));
         Assert
           (Spy_Seen = To_String_Type ("<redacted>|"), "the translator sees the marker only: " & To_UTF_8 (Spy_Seen));
      exception
         when others =>
            --  Restore the process-wide state whatever failed, so no later test inherits it.
            Aclida.CLI.I18n.Failure_Test_Seam.Set_Observer (null);
            Aclida.CLI.I18n.Failure_Test_Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
            Aclida.CLI.I18n.Failure_Test_Seam.Clear_Translator_Disabled;
            Aclida.CLI.I18n.Deactivate;
            raise;
      end;
      Aclida.CLI.I18n.Failure_Test_Seam.Set_Observer (null);
      Aclida.CLI.I18n.Failure_Test_Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
      Aclida.CLI.I18n.Failure_Test_Seam.Clear_Translator_Disabled;
      Aclida.CLI.I18n.Deactivate;
   end Test_Redacted_Consultation_Masks_Failure_Report;

   --  Row 12 of study section 3.7 (a translator failure while the final report is
   --  written) has no test: the final reporting point cannot call the translator,
   --  because every record it prints implies Translator_Disabled (study section 3.3,
   --  step 6). What is observable is "no second call" and an unchanged code, asserted
   --  below.
   --  Row 11, flush half: the flush of the application streams that precedes the
   --  write of the final report is forced to fail: the code stays 3 and the
   --  translator is not called again.  The failure of the raw write itself (EBADF,
   --  EPIPE) is exercised on the real descriptors by
   --  Aclida_Lost_Reader_Tests.Test_Final_Report_On_A_Failing_Stderr_Keeps_Code.
   procedure Test_Run_Final_Report_Write_Failure_Keeps_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_39_nfr.11 llr_7_exit_codes.20
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Spy_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Stderr, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Register_Global_Hook (App, Hks.On_Finalize, Probe_Hook'Access);
      Aclida.Terminal.Platform.Test_Seam.Force_Flush_Failure (2);
      Code := Root.Run (App, Occ.Argv (""), Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Internal, "the failed final report keeps the code 3, got" & Code'Image);
      Assert (Spy_Calls = 1, "the report writes no second translator call, calls:" & Spy_Calls'Image);
   end Test_Run_Final_Report_Write_Failure_Keeps_Code;

   ---------------------------------------------------------------------------
   --  T3-11 lot 6, second pass: binding failures numbered before their text,
   --  the handler's failure kept over a later translator failure, the seam armed
   --  at the run's start, the rollback of a middleware frame, the defect exit
   --  and the redaction of sensitive values at every call site.
   ---------------------------------------------------------------------------

   --  The msgid of the integer conversion message (the typed layer, a binding
   --  failure built inside Add_Value_From_String).
   Integer_Msgid : constant String := "value '{0}' is not an integer in the range {1}";

   --  The Spy_App with the --slot integer option (1 .. 16).
   function Slot_Spy_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Spy_App;
   begin
      Root.Add_Option (App, Slot_Args.Create_Option (Long_Name => "slot"));
      return App;
   end Slot_Spy_App;

   --  Row 1: the translator fails in a run that otherwise succeeds: the handler
   --  ran, the run's own output is unchanged, the record follows and the code is 3.
   procedure Test_Run_Translator_Failure_In_Successful_Run (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_16_i18n.8 llr_16_i18n.10
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Handler_Calls := 0;
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Set_Handler (App, Counting_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Probe_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      declare
         Err   : constant String := To_UTF_8 (Err_Text);
         First : constant Natural := Pos (Err, "translation boom");
      begin
         Assert (Handler_Calls = 1, "the handler runs: a translator failure ends no stage");
         Assert (Code = Root.Exit_Internal, "the failure decides a successful run: exit 3, got" & Code'Image);
         Assert (First > 0, "the callback-error is written: " & Err);
         Assert
           (Pos (Err (First + 1 .. Err'Last), "translation boom") = 0, "the callback-error is written once: " & Err);
         Assert (Has (Err, "CONSTRAINT_ERROR: translation boom"), "the record names the exception: " & Err);
         Assert_Text (To_UTF_8 (Out_Text), "", "row 1: the run's own stdout is unchanged");
         Assert_Text (Err, "error: CONSTRAINT_ERROR: translation boom" & LF, "row 1: exact stderr");
      end;
   end Test_Run_Translator_Failure_In_Successful_Run;

   --  H.Q3 on a binding failure (built in Sync_AST_To_Handles): the number of the
   --  conversion failure is taken before the typed layer builds its text, so the
   --  translator failure raised in that text is numbered after it and the usage
   --  code stands.
   procedure Test_Run_Binding_Error_First_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_7_exit_codes.19
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Slot_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Integer_Msgid));
      Code := Run_Spy (App, "--slot 99", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "the conversion error was first: usage code, got" & Code'Image);
         Assert (Has (Err, "not an integer"), "the conversion error is written in its default text: " & Err);
         Assert (Has (Err, "translation boom"), "the translator record is written: " & Err);
      end;
   end Test_Run_Binding_Error_First_Keeps_Usage_Code;

   --  The same failure on a help request: the help drain orders the failures by
   --  their numbers, so the reserved number of the binding error must be the
   --  diagnostic's own (Recording.Set_Sequence): the usage code stands, and the
   --  binding error is written before the record.
   procedure Test_Run_Binding_Error_First_With_Help_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_7_exit_codes.19
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Slot_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Integer_Msgid));
      Code := Run_Spy (App, "--slot 99 --help", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "the conversion error was first: usage code, got" & Code'Image);
         Assert (Length (Out_Text) > 0, "the help text is written");
         Assert (Has (Err, "not an integer"), "the conversion error is written: " & Err);
         Assert (Has (Err, "translation boom"), "the translator record is written: " & Err);
         Assert
           (Pos (Err, "not an integer") < Pos (Err, "translation boom"),
            "the binding error is written before the record, in number order: " & Err);
      end;
   end Test_Run_Binding_Error_First_With_Help_Keeps_Usage_Code;

   --  A required option that is missing (a failure of Run_Core's validation step):
   --  the translator fails while its text is built; the usage code stands.
   procedure Test_Run_Required_Option_Error_First_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Root.Add_Option (App, New_Output (With_Default => False));
      Spy_Reset (Fail_Msgid => To_String_Type ("the option '{0}' is required"));
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "the missing option was first: usage code, got" & Code'Image);
         Assert (Has (Err, "is required"), "the error is written in its default text: " & Err);
         Assert (Has (Err, "translation boom"), "the translator record is written: " & Err);
      end;
   end Test_Run_Required_Option_Error_First_Keeps_Usage_Code;

   --  A handler that fails (Set_Error, exit code 4) is the first failure of the
   --  run: an On_Finalize hook whose translator call then fails does not turn the
   --  code into 3, and the handler's own line is still written (F3).
   procedure Test_Run_Handler_Error_First_Keeps_Handler_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20 llr_3_hooks.8
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Set_Handler (App, Failing_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Probe_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Integer (Code) = 4, "the handler's failure was first: its code 4 stands, got" & Code'Image);
         Assert (Has (Err, "handler failed"), "the handler's error line is written: " & Err);
         Assert (Has (Err, "translation boom"), "the translator record is written too: " & Err);
      end;
   end Test_Run_Handler_Error_First_Keeps_Handler_Code;

   --  A handler that consults the translator (which fails) and then fails itself:
   --  the translator failure is the first one, so the code is 3 (first failure wins).
   procedure Probe_Then_Fail_Handler (Context : in out Ctx.Execution_Context) is
      Ignored : constant String_Type := To_String_Type (Aclida.CLI.I18n.Call_Sites.Tr (Probe_Msgid, "error"));
      pragma Unreferenced (Ignored);
   begin
      Ctx.Set_Error (Context, "handler failed");
      Ctx.Set_Exit_Code (Context, 4);
   end Probe_Then_Fail_Handler;

   procedure Test_Run_Translator_First_Then_Handler_Error_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Set_Handler (App, Probe_Then_Fail_Handler'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Internal, "the translator failed first: exit 3, got" & Code'Image);
      Assert (Has (To_UTF_8 (Err_Text), "translation boom"), "the record is written: " & To_UTF_8 (Err_Text));
   end Test_Run_Translator_First_Then_Handler_Error_Exits_3;

   --  F4: a shortcut provider runs while the argv is expanded, before the run's
   --  numbers restart.  A translator failure raised there (the provider consults
   --  the seam, as a call to Generate_Help or to the shortcut administration does)
   --  reaches the provider's own boundary as an exception: it leaves neither a
   --  guard that silences the translator for the rest of the run nor a record that
   --  the restart of the numbers would leave stale.
   type Probing_Shortcut_Provider is new SC.Shortcut_Provider with null record;

   overriding
   function Name (Self : Probing_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Lookup (Self : Probing_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;
   overriding
   function List (Self : Probing_Shortcut_Provider) return SC.Entries;
   overriding
   procedure Add
     (Self      : in out Probing_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);
   overriding
   procedure Remove
     (Self : in out Probing_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Probing_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "probing";
   end Name;

   overriding
   function Lookup (Self : Probing_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Self, Token);
      Ignored : constant String_Type := To_String_Type (Aclida.CLI.I18n.Call_Sites.Tr (Probe_Msgid, "error"));
      pragma Unreferenced (Ignored);
   begin
      return SC.Make_Absent;
   end Lookup;

   overriding
   function List (Self : Probing_Shortcut_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Probing_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result := SC.Make_Failure (Aclida.Errors.Make_Error ("not supported"));
   end Add;

   overriding
   procedure Remove
     (Self : in out Probing_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Aclida.Errors.Make_Error ("not supported"));
   end Remove;

   Probing_Provider : aliased Probing_Shortcut_Provider;

   procedure Test_Run_Shortcut_Provider_Failure_Leaves_No_Guard (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.9 llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Result             : SC.Result_Type := SC.Make_Success;
      Outcome            : Aclida.CLI.Callback_Outcome.Outcome;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Root.Enable_Shortcuts (App);
      Root.Register_Shortcut_Provider (App, Probing_Provider'Access, Result, Outcome);
      Assert (Aclida.CLI.Callback_Outcome.Is_Ok (Outcome), "the provider registers");

      --  A first run installs the translator, as any earlier run of the process does.
      Spy_Reset;
      Code := Run_Spy (App, "x", Out_Text, Err_Text);
      Assert (Spy_Calls > 0, "the first run installed the translator, exit" & Code'Image);

      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Code := Run_Spy (App, "x", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code /= Root.Exit_Success, "the run does not succeed, got" & Code'Image);
         Assert
           (Has (Err, "the shortcut provider raised"),
            "the provider's failure is reported as a provider failure: " & Err);
         Assert
           (Pos (To_UTF_8 (Spy_Msgids), Probe_Msgid) > 0
            and then Pos (To_UTF_8 (Spy_Msgids), Probe_Msgid) < Length (Spy_Msgids),
            "the translator is consulted again after the provider's failure: " & To_UTF_8 (Spy_Msgids));
      end;
   end Test_Run_Shortcut_Provider_Failure_Leaves_No_Guard;

   ---------------------------------------------------------------------------
   --  KI-048 P7d-2j: branches of the run's hook, shortcut and unknown-option
   --  paths (Run_Core, Builtin_Request_Exit).
   ---------------------------------------------------------------------------

   type Scripted_Mode is (Lookup_Fails, Lookup_Raises);

   --  A shortcut provider whose Lookup answers every token with Failed, or
   --  raises, as Mode says.
   type Scripted_Shortcut_Provider is new SC.Shortcut_Provider with record
      Mode : Scripted_Mode := Lookup_Fails;
   end record;

   overriding
   function Name (Self : Scripted_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Lookup (Self : Scripted_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result;
   overriding
   function List (Self : Scripted_Shortcut_Provider) return SC.Entries;
   overriding
   procedure Add
     (Self      : in out Scripted_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type);
   overriding
   procedure Remove
     (Self : in out Scripted_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type);

   overriding
   function Name (Self : Scripted_Shortcut_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "scripted";
   end Name;

   overriding
   function Lookup (Self : Scripted_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String) return SC.Lookup_Result is
      pragma Unreferenced (Token);
   begin
      case Self.Mode is
         when Lookup_Fails  =>
            return SC.Make_Failed (Aclida.Errors.Make_Error ("scripted failure"));

         when Lookup_Raises =>
            raise Program_Error with "shortcut boom";
      end case;
   end Lookup;

   overriding
   function List (Self : Scripted_Shortcut_Provider) return SC.Entries is
      pragma Unreferenced (Self);
   begin
      return SC.Empty_Entries;
   end List;

   overriding
   procedure Add
     (Self      : in out Scripted_Shortcut_Provider;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : SC.Token_Vector;
      Result    : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token, Expansion);
   begin
      Result := SC.Make_Failure (Aclida.Errors.Make_Error ("not supported"));
   end Add;

   overriding
   procedure Remove
     (Self : in out Scripted_Shortcut_Provider; Token : Aclida.UTF_8.UTF_8_String; Result : out SC.Result_Type)
   is
      pragma Unreferenced (Self, Token);
   begin
      Result := SC.Make_Failure (Aclida.Errors.Make_Error ("not supported"));
   end Remove;

   --  Library-level providers: the registry keeps a non-owning reference, so a
   --  local object would not outlive its test (accessibility rule).
   Shortcut_Failing : aliased Scripted_Shortcut_Provider;
   Shortcut_Raising : aliased Scripted_Shortcut_Provider;
   Shortcut_Static  : aliased SC.Static_Shortcut_Provider := SC.Make ("app.static");

   --  The expansion token "t" lives in Shortcut_Static only for one test: it is
   --  forgotten before the test adds it and after the test, on every path.
   procedure Forget_Expansion_Token is
      Ignored : SC.Result_Type;
   begin
      SC.Remove (Shortcut_Static, "t", Ignored);
   end Forget_Expansion_Token;

   --  Translates the two messages of the expansion path into French (the
   --  llr_20_shell.23 note and the unknown-option diagnostic); every other msgid
   --  is answered unchanged.
   function Translating_Expansion (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.CLI.I18n.Msgid (Request) = "the command line comes from the shortcut '{0}' provided by {1}" then
         return
           "la ligne de commande vient du raccourci '"
           & Aclida.CLI.I18n.Param (Request, 1)
           & "' fourni par "
           & Aclida.CLI.I18n.Param (Request, 2);
      elsif Aclida.CLI.I18n.Msgid (Request) = "unknown option '{0}'" then
         return "option inconnue '" & Aclida.CLI.I18n.Param (Request, 1) & "'";
      end if;
      return Aclida.CLI.I18n.Msgid (Request);
   end Translating_Expansion;

   --  A global On_Pre_Parse hook that reports a warning on the context.
   procedure Warning_Probe_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Report (Context, Diag.Warning ("probe-warning", "careful probe"));
      Result := Hks.Hook_Types.Hook_Continue;
   end Warning_Probe_Hook;

   --  A Failed lookup, then a raising lookup for the same token: the run keeps
   --  the usage code of the earlier failure and reports the raise (llr_20_shell.56).
   --  The raise alone (exit 3) is llr_20_shell.55, tested in value_providers.
   procedure Test_Shortcut_Failed_Then_Raise_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.56
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Result  : SC.Result_Type := SC.Make_Success;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Shortcut_Raising.Mode := Lookup_Raises;
      begin
         Root.Enable_Shortcuts (App);
         Root.Register_Shortcut_Provider (App, Shortcut_Failing'Access, Result, Outcome);
         Root.Register_Shortcut_Provider (App, Shortcut_Raising'Access, Result, Outcome);
         declare
            R : constant Captured_Run := Run_Captured (App, "x");
         begin
            Assert (R.Code = Root.Exit_Usage_Error, "the earlier failure keeps the usage code, got" & R.Code'Image);
            Assert (Has (R.Stderr, "failed at provider"), "stderr keeps the aggregated failure; got: " & R.Stderr);
            Assert
              (Has (R.Stderr, "the shortcut provider raised the exception '"),
               "stderr reports the raise as a shortcut-provider exception; got: " & R.Stderr);
            Assert (Has (R.Stderr, "shortcut boom"), "stderr reports the raised exception; got: " & R.Stderr);
            Assert (Occ.No_Handler_Ran, "no handler may run");
         end;
      exception
         when others =>
            Shortcut_Raising.Mode := Lookup_Fails;
            raise;
      end;
      Shortcut_Raising.Mode := Lookup_Fails;
   end Test_Shortcut_Failed_Then_Raise_Keeps_Usage_Code;

   --  The expansion of a shortcut that reaches an unknown option carries the
   --  translatable note that names the token and the provider (llr_20_shell.23,
   --  Diagnostic traceability; the wording is aligned to the note by a human decision).
   procedure Test_Shortcut_Expansion_Named_On_Parse_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Exp     : SC.Token_Vector := SC.Empty_Tokens;
      Add_R   : SC.Result_Type := SC.Make_Success;
      Result  : SC.Result_Type := SC.Make_Success;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Forget_Expansion_Token;
      SC.Append (Exp, "--bogus");
      SC.Add (Shortcut_Static, "t", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "the static token is added");
      begin
         Root.Enable_Shortcuts (App);
         Root.Register_Shortcut_Provider (App, Shortcut_Static'Access, Result, Outcome);
         declare
            R : constant Captured_Run := Run_Captured (App, "t");
         begin
            Assert (R.Code = Root.Exit_Usage_Error, "the expanded unknown option is a usage error, got" & R.Code'Image);
            Assert (Has (R.Stderr, "unknown option '--bogus'"), "stderr keeps the parse diagnostic; got: " & R.Stderr);
            Assert
              (Has (R.Stderr, "the command line comes from the shortcut 't' provided by app.static"),
               "stderr carries the expansion note; got: " & R.Stderr);
         end;
      exception
         when others =>
            Forget_Expansion_Token;
            raise;
      end;
      Forget_Expansion_Token;
   end Test_Shortcut_Expansion_Named_On_Parse_Error;

   --  The same expansion with a translation callback installed: the note and the
   --  unknown-option diagnostic come out translated, with the token and the
   --  provider still named (llr_20_shell.23, through the translation seam).
   procedure Test_Shortcut_Expansion_Note_Is_Translated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_20_shell.23
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := New_App;
      Exp     : SC.Token_Vector := SC.Empty_Tokens;
      Add_R   : SC.Result_Type := SC.Make_Success;
      Result  : SC.Result_Type := SC.Make_Success;
      Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Forget_Expansion_Token;
      SC.Append (Exp, "--bogus");
      SC.Add (Shortcut_Static, "t", Exp, Add_R);
      Assert (SC.Is_Success (Add_R), "the static token is added");
      begin
         Root.Set_Translation_Function (App, Translating_Expansion'Access);
         Root.Enable_Shortcuts (App);
         Root.Register_Shortcut_Provider (App, Shortcut_Static'Access, Result, Outcome);
         declare
            R : constant Captured_Run := Run_Captured (App, "t");
         begin
            Assert (R.Code = Root.Exit_Usage_Error, "the translated expansion is a usage error, got" & R.Code'Image);
            Assert
              (Has (R.Stderr, "option inconnue '--bogus'"),
               "stderr carries the translated diagnostic; got: " & R.Stderr);
            Assert
              (Has (R.Stderr, "la ligne de commande vient du raccourci 't' fourni par app.static"),
               "stderr carries the translated note with token and provider; got: " & R.Stderr);
            Assert
              (not Has (R.Stderr, "the command line comes from the shortcut"),
               "the English note is replaced by the translation; got: " & R.Stderr);
         end;
      exception
         when others =>
            Root.Clear_Translation_Function (App);
            Forget_Expansion_Token;
            raise;
      end;
      Root.Clear_Translation_Function (App);
      Forget_Expansion_Token;
   end Test_Shortcut_Expansion_Note_Is_Translated;

   --  The ADR-0030 diagnostic of "--bogus" with its command-line excerpt, byte
   --  for byte (llr_1_cmd.16, criterion 3).
   UNKNOWN_BOGUS_OUTPUT : constant String :=
     "error: unknown option '--bogus'" & LF & "  |" & LF & "  | app --bogus" & LF & "  |     ^^^^^^^" & LF;

   UNKNOWN_SHORT_X_OUTPUT  : constant String :=
     "error: unknown option '-x'" & LF & "  |" & LF & "  | app -x" & LF & "  |     ^^" & LF;
   UNKNOWN_SHORT_XY_OUTPUT : constant String :=
     "error: unknown option '-x'" & LF & "  |" & LF & "  | app -xy" & LF & "  |      ^" & LF;

   --  An unknown long option, with a registered option of another name
   --  (llr_1_cmd.16, criterion 3).
   procedure Test_Unknown_Long_Option_Beside_Registered_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_1_cmd.16
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Output);
      declare
         R : constant Captured_Run := Run_Captured (App, "--bogus");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "an unknown long option exits 2, got" & R.Code'Image);
         Assert_Text (R.Stdout, "", "stdout");
         Assert_Text (R.Stderr, UNKNOWN_BOGUS_OUTPUT, "stderr");
         Assert (Occ.No_Handler_Ran, "no handler may run");
      end;
   end Test_Unknown_Long_Option_Beside_Registered_Option;

   --  An unknown short option, with a registered short option of another
   --  spelling (llr_8_parse.40: no visible declaration is an unknown option).
   procedure Test_Unknown_Short_Option_Beside_Registered_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.40
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Output);
      declare
         R : constant Captured_Run := Run_Captured (App, "-x");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "an unknown short option exits 2, got" & R.Code'Image);
         Assert_Text (R.Stdout, "", "stdout");
         Assert_Text (R.Stderr, UNKNOWN_SHORT_X_OUTPUT, "stderr");
         Assert (Occ.No_Handler_Ran, "no handler may run");
      end;
   end Test_Unknown_Short_Option_Beside_Registered_Option;

   --  A short flag of a subcommand given before that subcommand is out of
   --  scope at the root: it is reported as an unknown option, with the
   --  subcommand that declares it (llr_8_parse.41).
   procedure Test_Out_Of_Scope_Short_Flag_Is_Unknown_Option (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.41
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
   begin
      Root.Add_Flag
        (App,
         Sub,
         Args.New_Flag
           (Long_Name          => "quiet",
            Short_Name         => Wide_Wide_Character'Val (Character'Pos ('q')),
            Description        => "Quiet",
            No_Negation        => True,
            Hide_Default_Value => True));
      declare
         R : constant Captured_Run := Run_Captured (App, "-q sub");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "an out-of-scope flag is a usage error, got" & R.Code'Image);
         Assert (Has (R.Stderr, "unknown option '-q'"), "stderr names the flag; got: " & R.Stderr);
         Assert (Has (R.Stderr, "after the command 'sub'"), "stderr says where the flag belongs; got: " & R.Stderr);
         Assert (not Occ.Sub_Ran, "the subcommand handler must not run");
      end;
   end Test_Out_Of_Scope_Short_Flag_Is_Unknown_Option;

   --  An On_Initialize hook on the root that raises: exit 3, the handler does
   --  not run, the exception reaches stderr (llr_3_hooks.18).
   procedure Test_On_Initialize_Raise_Exits_Internal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Register_Global_Hook (App, Hks.On_Initialize, Raising_Named_Hook'Access);
      declare
         R : constant Captured_Run := Run_Captured (App, "");
      begin
         Assert (R.Code = Root.Exit_Internal, "a raising On_Initialize hook exits 3, got" & R.Code'Image);
         Assert (Has (R.Stderr, "hook boom"), "stderr reports the raised exception; got: " & R.Stderr);
         Assert (Occ.No_Handler_Ran, "no handler may run");
      end;
      declare
         Bad : constant Captured_Run := Run_Captured (App, "--bogus");
      begin
         Assert
           (Bad.Code = Root.Exit_Internal, "the root hook runs before an invalid command line, got" & Bad.Code'Image);
         Assert (Has (Bad.Stderr, "hook boom"), "stderr reports the raise for the invalid line; got: " & Bad.Stderr);
      end;
   end Test_On_Initialize_Raise_Exits_Internal;

   --  A subcommand-scoped On_Initialize hook that raises, when the subcommand
   --  is resolved (llr_3_hooks.9, llr_3_hooks.18).
   procedure Test_Subcommand_On_Initialize_Raise_Exits_Internal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.9 llr_3_hooks.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
   begin
      Root.Register_Hook (App, Hks.On_Initialize, Raising_Named_Hook'Access, Sub);
      declare
         R : constant Captured_Run := Run_Captured (App, "sub");
      begin
         Assert (R.Code = Root.Exit_Internal, "a raising subcommand On_Initialize hook exits 3, got" & R.Code'Image);
         Assert (Has (R.Stderr, "hook boom"), "stderr reports the raised exception; got: " & R.Stderr);
         Assert (not Occ.Sub_Ran, "the subcommand handler must not run");
      end;
      declare
         Other : constant Captured_Run := Run_Captured (App, "");
      begin
         Assert
           (not Has (Other.Stderr, "hook boom"),
            "the subcommand hook does not run without the subcommand; got: " & Other.Stderr);
      end;
   end Test_Subcommand_On_Initialize_Raise_Exits_Internal;

   --  A subcommand-scoped On_Initialize hook that rejects: exit 4, the
   --  subcommand handler does not run (llr_3_hooks.14, llr_3_hooks.9).
   procedure Test_Subcommand_On_Initialize_Error_Exits_Hook_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.14 llr_3_hooks.9
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
   begin
      Root.Register_Hook (App, Hks.On_Initialize, Rejecting_Named_Hook'Access, Sub);
      declare
         R : constant Captured_Run := Run_Captured (App, "sub");
      begin
         Assert (R.Code = Root.Exit_Hook_Rejected, "a subcommand On_Initialize rejection exits 4, got" & R.Code'Image);
         Assert (Has (R.Stderr, "hook rejection check"), "stderr carries the rejection; got: " & R.Stderr);
         Assert (not Occ.Sub_Ran, "the subcommand handler must not run");
      end;
      declare
         Other : constant Captured_Run := Run_Captured (App, "");
      begin
         Assert
           (not Has (Other.Stderr, "hook rejection check"),
            "the subcommand hook does not run without the subcommand; got: " & Other.Stderr);
      end;
   end Test_Subcommand_On_Initialize_Error_Exits_Hook_Rejected;

   --  An On_Parse_Error hook that raises while an unknown option is reported:
   --  the parse error is recorded first, so the run keeps the usage code; the
   --  raise is still reported on stderr and does not propagate out of Run
   --  (llr_3_hooks.18).
   procedure Test_On_Parse_Error_Raise_Is_Reported (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Register_Global_Hook (App, Hks.On_Parse_Error, Raising_Named_Hook'Access);
      declare
         R : constant Captured_Run := Run_Captured (App, "--bogus");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "the first failure keeps the usage code, got" & R.Code'Image);
         Assert (Has (R.Stderr, "unknown option '--bogus'"), "stderr keeps the parse diagnostic; got: " & R.Stderr);
         Assert
           (Has (R.Stderr, "raised the exception 'PROGRAM_ERROR': hook boom"),
            "stderr reports the raised hook as callback-error; got: " & R.Stderr);
      end;
   end Test_On_Parse_Error_Raise_Is_Reported;

   --  A warning recorded by a hook, then "help nonexistent": both are printed on
   --  stderr, the warning first (recording order), and the first error (the unknown
   --  target, recorded after the warning) decides the exit code (llr_7_exit_codes.19).
   procedure Test_Help_Unknown_Target_After_Hook_Warning_Keeps_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      pragma Unreferenced (Sub);
   begin
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Warning_Probe_Hook'Access);
      declare
         R : constant Captured_Run := Run_Captured (App, "help nonexistent");
      begin
         Assert
           (R.Code = Root.Exit_Usage_Error, "the unknown help target is the first error: exit 2, got" & R.Code'Image);
         Assert (Has (R.Stderr, "careful probe"), "stderr carries the hook's warning; got: " & R.Stderr);
         Assert
           (Has (R.Stderr, "unknown command 'nonexistent'"), "stderr carries the unknown target; got: " & R.Stderr);
         Assert
           (Pos (R.Stderr, "careful probe") > 0
            and then Pos (R.Stderr, "careful probe") < Pos (R.Stderr, "unknown command 'nonexistent'"),
            "the hook warning is written before the unknown target; got: " & R.Stderr);
      end;
   end Test_Help_Unknown_Target_After_Hook_Warning_Keeps_Order;

   --  An empty first word after a command with sub-commands is an unknown
   --  command: the usage error, and no handler runs (llr_8_parse.56, KI-048 D-k).
   procedure Test_Empty_First_Word_After_Sub_Commands_Is_Unknown_Command (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_8_parse.56
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access := New_App;
      Sub  : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Argv : Aclida.CLI.Native_Vectors.Vector;
      pragma Unreferenced (Sub);
   begin
      Occ.Reset_Spies;
      Aclida.CLI.Native_Vectors.Append (Argv, "");
      declare
         R : constant Captured_Run := Run_Captured (App, Argv);
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "the empty word is a usage error; stderr: " & R.Stderr);
         Assert_Text
           (R.Stderr,
            "error: unknown command ''"
            & LF
            & "  |"
            & LF
            & "  | app ''"
            & LF
            & "  |     ^^"
            & LF
            & "  = help: to list the commands, run 'app --help'"
            & LF,
            "stderr");
         Assert (not Occ.Root_Ran and then not Occ.Sub_Ran, "no handler may run on an unknown command");
      end;
   end Test_Empty_First_Word_After_Sub_Commands_Is_Unknown_Command;

   --  A dash-leading first word after sub-commands that is not an option (a
   --  negative number, an argument token of the lexer) is not an unknown command:
   --  the Permissive mode ignores the surplus word and the root runs (llr_8_parse.56,
   --  KI-048 D-k: the dash branch of the same decision).
   procedure Test_Dash_First_Word_After_Sub_Commands_Is_Not_Unknown_Command
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_8_parse.56
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Sub : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      pragma Unreferenced (Sub);
   begin
      Occ.Reset_Spies;
      Root.Set_Unknown_Parameter_Mode (App, Par.Mode_Permissive);
      declare
         R : constant Captured_Run := Run_Captured (App, "-1.5");
      begin
         Assert
           (R.Code = Root.Exit_Success, "a negative number is not an unknown command: exit 0; stderr: " & R.Stderr);
         Assert (not Has (R.Stderr, "unknown command"), "no unknown command for '-1.5'; got: " & R.Stderr);
         Assert (Occ.Root_Ran, "the root handler runs for a dash-leading word");
      end;
   end Test_Dash_First_Word_After_Sub_Commands_Is_Not_Unknown_Command;

   --  An error reported with its own exit code (42) by On_Pre_Parse, then a value that is not
   --  an integer, then an On_Post_Parse hook that raises: the reported error is the first
   --  failure, so it is written first, then the joined line, and its code decides
   --  (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_Reported_Error_Before_Binding_Decides_Code
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the reported error's code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: hook report check"
              & Ada.Characters.Latin_1.LF
              & "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF,
            "stderr is the reported error, then the joined line; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Reported_Error_Before_Binding_Decides_Code;

   --  The same reported error, then the binding error joined with an On_Post_Parse rejection:
   --  the reported error comes first and decides the code (llr_7_exit_codes.19, llr_3_hooks.14).
   procedure Test_Post_Parse_Rejection_Reported_Error_Before_Binding_Decides_Code
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19 llr_3_hooks.14
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the reported error's code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: hook report check"
              & Ada.Characters.Latin_1.LF
              & "error: value 'abc' is not an integer in the range 1 .. 16; hook rejection check"
              & Ada.Characters.Latin_1.LF,
            "stderr is the reported error, then the joined line; got: " & Err_Text);
      end;
   end Test_Post_Parse_Rejection_Reported_Error_Before_Binding_Decides_Code;

   --  A binding error joined with an On_Post_Parse rejection, then an error reported by that
   --  hook (42): the joined line comes first and the usage code decides, the later report
   --  does not change the code (llr_7_exit_codes.19, llr_3_hooks.14).
   procedure Test_Post_Parse_Rejection_Later_Report_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_3_hooks.14
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Then_Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; hook rejection check"
              & Ada.Characters.Latin_1.LF
              & "error: hook report check"
              & Ada.Characters.Latin_1.LF,
            "stderr is the joined line, then the later report; got: " & Err_Text);
      end;
   end Test_Post_Parse_Rejection_Later_Report_Keeps_Usage_Code;

   --  A binding error, then an On_Post_Parse hook that reports an error (42) and a second one
   --  that raises: the report of the first is kept and written after the joined line, and the
   --  usage code decides (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_Later_Report_Keeps_Usage_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF
              & "error: hook report check"
              & Ada.Characters.Latin_1.LF,
            "stderr is the joined line, then the later report; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Later_Report_Keeps_Usage_Code;

   --  A warning recorded by On_Pre_Parse, then a value that is not an integer (a binding
   --  error), then an On_Post_Parse hook that raises: the warning is written first, then the
   --  binding error joined with the raise on one diagnostic; the usage code decides
   --  (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_Writes_Earlier_Warning_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Warning_Probe_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "warning: careful probe"
              & Ada.Characters.Latin_1.LF
              & "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF,
            "stderr is the warning, then the binding error joined with the raise; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Writes_Earlier_Warning_First;

   --  The same warning and binding error, then an On_Post_Parse hook that rejects: the
   --  warning, then the binding error joined with the rejection (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Rejection_Writes_Earlier_Warning_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Warning_Probe_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "warning: careful probe"
              & Ada.Characters.Latin_1.LF
              & "error: value 'abc' is not an integer in the range 1 .. 16; hook rejection check"
              & Ada.Characters.Latin_1.LF,
            "stderr is the warning, then the binding error joined with the rejection; got: " & Err_Text);
      end;
   end Test_Post_Parse_Rejection_Writes_Earlier_Warning_First;

   --  A binding error, then an On_Post_Parse hook that reports a warning, then a second one that
   --  raises: the joined line comes first, then the warning recorded after the binding error
   --  (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_Writes_Later_Warning_After_Joined_Line (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Warning_Probe_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Code = Root.Exit_Usage_Error,
            "the binding error's usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF
              & "warning: careful probe"
              & Ada.Characters.Latin_1.LF,
            "stderr is the joined line, then the later warning; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Writes_Later_Warning_After_Joined_Line;

   --  Two values that are not integers and no hook: both binding errors are written, in
   --  argument order, the usage code decides. The order every post-parse failure below keeps
   --  for the errors that follow the joined one (llr_7_exit_codes.19).
   procedure Test_Two_Binding_Errors_Without_Hook_Are_Written_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Second   : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "second");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Add_Option (App, Second);
      Code := Root.Run (App, Occ.Argv ("--slot abc --second xyz"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Usage_Error, "the usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16"
              & Ada.Characters.Latin_1.LF
              & "  |"
              & Ada.Characters.Latin_1.LF
              & "  | app --slot abc --second xyz"
              & Ada.Characters.Latin_1.LF
              & "  |     ------ ^^^"
              & Ada.Characters.Latin_1.LF
              & Ada.Characters.Latin_1.LF
              & "error: value 'xyz' is not an integer in the range 1 .. 16"
              & Ada.Characters.Latin_1.LF
              & "  |"
              & Ada.Characters.Latin_1.LF
              & "  | app --slot abc --second xyz"
              & Ada.Characters.Latin_1.LF
              & "  |                -------- ^^^"
              & Ada.Characters.Latin_1.LF,
            "stderr is both binding errors in argument order; got: " & Err_Text);
      end;
   end Test_Two_Binding_Errors_Without_Hook_Are_Written_In_Order;

   --  Two values that are not integers, then an On_Post_Parse hook that raises: the first
   --  binding error is joined with the raise, the second follows unchanged; the usage code
   --  decides (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_Keeps_Every_Binding_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Second   : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "second");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Add_Option (App, Second);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc --second xyz"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Usage_Error, "the usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF
              & "error: value 'xyz' is not an integer in the range 1 .. 16"
              & Ada.Characters.Latin_1.LF
              & "  |"
              & Ada.Characters.Latin_1.LF
              & "  | app --slot abc --second xyz"
              & Ada.Characters.Latin_1.LF
              & "  |                -------- ^^^"
              & Ada.Characters.Latin_1.LF,
            "stderr is the joined line, then the second binding error; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Keeps_Every_Binding_Error;

   --  The same two values, then an On_Post_Parse hook that rejects: the first binding error is
   --  joined with the rejection, the second follows unchanged (llr_7_exit_codes.19,
   --  llr_3_hooks.14).
   procedure Test_Post_Parse_Rejection_Keeps_Every_Binding_Error (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19 llr_3_hooks.14
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Second   : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "second");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Add_Option (App, Second);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Rejecting_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc --second xyz"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert (Code = Root.Exit_Usage_Error, "the usage code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: value 'abc' is not an integer in the range 1 .. 16; hook rejection check"
              & Ada.Characters.Latin_1.LF
              & "error: value 'xyz' is not an integer in the range 1 .. 16"
              & Ada.Characters.Latin_1.LF
              & "  |"
              & Ada.Characters.Latin_1.LF
              & "  | app --slot abc --second xyz"
              & Ada.Characters.Latin_1.LF
              & "  |                -------- ^^^"
              & Ada.Characters.Latin_1.LF,
            "stderr is the joined line, then the second binding error; got: " & Err_Text);
      end;
   end Test_Post_Parse_Rejection_Keeps_Every_Binding_Error;

   --  An error reported by On_Pre_Parse (before), two values that are not integers, then a
   --  warning reported by On_Post_Parse (after) and a second On_Post_Parse hook that raises:
   --  the earlier report, the joined line, the second binding error, the later warning. The
   --  earlier report's code decides (llr_7_exit_codes.19).
   procedure Test_Post_Parse_Raise_Orders_Reports_Around_Every_Binding_Error
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := New_App;
      Slot     : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "slot");
      Second   : constant Args.Argument_Access := Slot_Args.Create_Option (Long_Name => "second");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Slot);
      Root.Add_Option (App, Second);
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Reporting_Named_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Warning_Probe_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Raising_Named_Hook'Access);
      Code := Root.Run (App, Occ.Argv ("--slot abc --second xyz"), Out_Sink, Err_Sink);

      declare
         Err_Text : constant String := To_UTF_8 (Term.Captured (Err_Sink));
      begin
         Assert
           (Integer (Code) = Reported_Error_Code,
            "the earlier report's code decides, got" & Code'Image & " stderr: " & Err_Text);
         Assert
           (Err_Text
            = "error: hook report check"
              & Ada.Characters.Latin_1.LF
              & "error: value 'abc' is not an integer in the range 1 .. 16; "
              & "the hook at On_Post_Parse raised the exception 'PROGRAM_ERROR': hook boom"
              & Ada.Characters.Latin_1.LF
              & "error: value 'xyz' is not an integer in the range 1 .. 16"
              & Ada.Characters.Latin_1.LF
              & "  |"
              & Ada.Characters.Latin_1.LF
              & "  | app --slot abc --second xyz"
              & Ada.Characters.Latin_1.LF
              & "  |                -------- ^^^"
              & Ada.Characters.Latin_1.LF
              & "warning: careful probe"
              & Ada.Characters.Latin_1.LF,
            "stderr is the report, the joined line, the second error, the warning; got: " & Err_Text);
      end;
   end Test_Post_Parse_Raise_Orders_Reports_Around_Every_Binding_Error;

   --  A hook warning and a hook error reported before "help sub": the help
   --  output is written unchanged, both diagnostics are on stderr, and the
   --  hook's error decides the exit code (llr_7_exit_codes.19).
   procedure Test_Hook_Warning_And_Error_Before_Help_Subcommand (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.19
      pragma Unreferenced (T);
      Expected : constant String := Clean_Help_Sub_Output;
      App      : constant Root.Root_Command_Access := New_App;
      Sub      : constant Cmd.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      pragma Unreferenced (Sub);
   begin
      Root.Register_Global_Hook (App, Hks.On_Pre_Parse, Warning_Probe_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Reporting_Named_Hook'Access);
      declare
         R : constant Captured_Run := Run_Captured (App, "help sub");
      begin
         Assert
           (Integer (R.Code) = Reported_Error_Code,
            "the hook's error decides the code, got" & R.Code'Image & " stderr: " & R.Stderr);
         Assert (R.Stdout = Expected, "the help output is written unchanged; got: " & R.Stdout);
         Assert (Has (R.Stderr, "careful probe"), "stderr carries the hook's warning; got: " & R.Stderr);
         Assert (Has (R.Stderr, "hook report check"), "stderr carries the hook's error; got: " & R.Stderr);
         Assert
           (Pos (R.Stderr, "careful probe") > 0
            and then Pos (R.Stderr, "careful probe") < Pos (R.Stderr, "hook report check"),
            "the hook warning is written before the hook error; got: " & R.Stderr);
      end;
   end Test_Hook_Warning_And_Error_Before_Help_Subcommand;

   --  A bundled short spelling with no visible declaration is an unknown
   --  option in Strict mode, with the usage-error code (llr_8_parse.40).
   procedure Test_Unknown_Bundled_Short_Option_Exits_Usage (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.40
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
   begin
      Root.Add_Option (App, New_Output);
      declare
         R : constant Captured_Run := Run_Captured (App, "-xy");
      begin
         Assert (R.Code = Root.Exit_Usage_Error, "an unknown bundled short option exits 2, got" & R.Code'Image);
         Assert_Text (R.Stdout, "", "stdout");
         Assert_Text (R.Stderr, UNKNOWN_SHORT_XY_OUTPUT, "stderr");
         Assert (Occ.No_Handler_Ran, "no handler may run");
      end;
   end Test_Unknown_Bundled_Short_Option_Exits_Usage;

   --  A command that only groups subcommands (no handler) shows its help and
   --  succeeds (REQ-TOPIC-009): it is not a failure of the handler, so a translator
   --  failure of its finalization still decides the code: 3.
   procedure Test_Run_Bare_Group_With_Translator_Failure_Exits_3 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Test application");
      Remote             : Cmd.Command := Cmd.Make_Command ("remote", "Remote repositories");
      Remote_Id          : Cmd.Command_Id;
      List               : Cmd.Command := Cmd.Make_Command ("list", "List remotes");
      List_Id            : Cmd.Command_Id;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Root.Add_Subcommand (App, Remote, Remote_Id, null);
      Root.Add_Subcommand (App, Remote_Id, List, List_Id, null);
      Root.Set_Translation_Function (App, Spy_Translation'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Probe_Hook'Access);
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Code := Run_Spy (App, "remote", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Internal, "the translator failure decides a bare group run: 3, got" & Code'Image);
      Assert (Has (To_UTF_8 (Err_Text), "translation boom"), "the record is written: " & To_UTF_8 (Err_Text));
   end Test_Run_Bare_Group_With_Translator_Failure_Exits_3;

   --  Rows 5 and 6 on the middleware chain.  The translator seam is armed as a run
   --  arms it, with an observer that records the failure in the reported list.
   procedure Record_To_Reported (Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String) is
      D : Diag.Diagnostic := Diag.Error ("callback-error", Name & ": " & Message);
   begin
      Diag.Set_Exit_Code (D, Integer (Root.Exit_Internal));
      Diag.Record_Reported (D);
   end Record_To_Reported;

   procedure Probe_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      Ignored : constant String_Type := To_String_Type (Aclida.CLI.I18n.Call_Sites.Tr (Probe_Msgid, "error"));
      pragma Unreferenced (Ignored);
   begin
      Exec.Proceed (Next, Context);
   end Probe_Middleware;

   procedure Probe_Then_Raise_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Context, Next);
      Ignored : constant String_Type := To_String_Type (Aclida.CLI.I18n.Call_Sites.Tr (Probe_Msgid, "error"));
      pragma Unreferenced (Ignored);
   begin
      raise Constraint_Error with "middleware boom";
   end Probe_Then_Raise_Middleware;

   --  Execute a one-command engine whose only middleware is Mw, with the seam
   --  armed; returns the reported texts and the guard before the seam is disarmed.
   procedure Execute_With_Armed_Seam
     (Mw : Exec.Middleware_Procedure; Reported : out String_Type; Guard : out Boolean; Calls : out Natural)
   is
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
      Path   : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Result : Exec.Execution_Result;
   begin
      Cmd.Path_Vectors.Append (Path, 7);
      Exec.Attach_Handler (Engine, 7, Mw_Sink_Handler'Access);
      Exec.Register_Middleware (Engine, 7, Mw);
      declare
         Context : Ctx.Execution_Context := Ctx.Create_Context (7, Path);
      begin
         Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
         Aclida.CLI.I18n.Activate (Spy_Translation'Access, "fr");
         Aclida.CLI.I18n.Failure_Test_Seam.Clear_Translator_Disabled;
         Aclida.CLI.I18n.Failure_Test_Seam.Set_Policy (Aclida.CLI.I18n.Fallback);
         Aclida.CLI.I18n.Failure_Test_Seam.Set_Observer (Record_To_Reported'Access);
         Diag.Clear_Reported;
         Aclida_Execution_Mirror.Execute_Checked (Engine, Context, Result);
         Reported := +"";
         for K in 1 .. Diag.Length (Diag.Reported) loop
            Reported :=
              Reported
              & To_String_Type (Aclida.CLI.I18n.Text (Diag.Message (Diag.Element (Diag.Reported, K))))
              & To_String_Type ("|");
         end loop;
         Guard := Aclida.CLI.I18n.Failure_Test_Seam.Translator_Disabled;
         Calls := Spy_Calls;
      end;
      Aclida.CLI.I18n.Failure_Test_Seam.Set_Observer (null);
      Aclida.CLI.I18n.Failure_Test_Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
      Aclida.CLI.I18n.Failure_Test_Seam.Clear_Translator_Disabled;
      Aclida.CLI.I18n.Deactivate;
      Diag.Clear_Reported;
   exception
      when others =>
         Aclida.CLI.I18n.Failure_Test_Seam.Set_Observer (null);
         Aclida.CLI.I18n.Failure_Test_Seam.Set_Policy (Aclida.CLI.I18n.Propagate);
         Aclida.CLI.I18n.Failure_Test_Seam.Clear_Translator_Disabled;
         Aclida.CLI.I18n.Deactivate;
         Diag.Clear_Reported;
         raise;
   end Execute_With_Armed_Seam;

   --  Row 5: the translator fails inside a middleware frame that then raises.  The
   --  frame is rolled back: its translator record is gone, the guard is restored,
   --  and the frame's own callback-error text is built with the translator enabled.
   --  Full-run variants of rows 5 and 6 are not written: a Run never reaches a
   --  middleware frame, because the root command exposes no middleware registration
   --  and no engine is reachable from the root. The frames are driven on an engine
   --  of their own below (study section 3.7, rows 5 and 6).
   procedure Test_Middleware_Rollback_Restores_Guard_And_Record (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.9 llr_7_exit_codes.20 llr_1_cmd.22
      pragma Unreferenced (T);
      Reported : String_Type;
      Guard    : Boolean;
      Calls    : Natural;
   begin
      Execute_With_Armed_Seam (Probe_Then_Raise_Middleware'Access, Reported, Guard, Calls);
      declare
         Text : constant String := To_UTF_8 (Reported);
      begin
         Assert (not Has (Text, "translation boom"), "the rolled-back translator record is gone: " & Text);
         Assert (not Guard, "the guard is restored with the list");
         Assert
           (Pos (To_UTF_8 (Spy_Msgids), Probe_Msgid) > 0
            and then Pos (To_UTF_8 (Spy_Msgids), Probe_Msgid) < Length (Spy_Msgids),
            "the frame's own text consulted the translator again: " & To_UTF_8 (Spy_Msgids));
         Assert (Calls >= 2, "the translator was consulted after the roll-back, calls:" & Calls'Image);
      end;
   end Test_Middleware_Rollback_Restores_Guard_And_Record;

   --  Row 6: the translator fails inside a middleware frame that does not raise: the
   --  frame is not rolled back, so the record stays and the translator stays off.
   procedure Test_Middleware_Without_Rollback_Keeps_Record (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.9 llr_7_exit_codes.20
      pragma Unreferenced (T);
      Reported : String_Type;
      Guard    : Boolean;
      Calls    : Natural;
   begin
      Execute_With_Armed_Seam (Probe_Middleware'Access, Reported, Guard, Calls);
      declare
         Text  : constant String := To_UTF_8 (Reported);
         First : constant Natural := Pos (Text, "translation boom");
      begin
         Assert (First > 0, "the translator record stays: " & Text);
         Assert (Pos (Text (First + 1 .. Text'Last), "translation boom") = 0, "it stays once: " & Text);
         Assert (Guard, "the translator stays disabled for the rest of the run");
         Assert (Calls = 1, "no later consultation reaches the translator, calls:" & Calls'Image);
      end;
   end Test_Middleware_Without_Rollback_Keeps_Record;

   --  llr_16_i18n.11 at the call sites of a run: a sensitive option's value never
   --  reaches the translator, whichever message carries it.
   function Secret_Spy_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access := Spy_App;
   begin
      Root.Add_Option (App, Slot_Args.Create_Option (Long_Name => "pin", Sensitive => True));
      Root.Add_Option
        (App, Occ.String_Args.Create_Option (Long_Name => "token", Description => "Token", Sensitive => True));
      return App;
   end Secret_Spy_App;

   Secret : constant String := "s3cr3tvalue";

   --  The typed conversion message carries the value as a parameter.
   procedure Test_Run_Sensitive_Conversion_Value_Is_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Secret_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset;
      Code := Run_Spy (App, "--pin 99999999", Out_Text, Err_Text);
      declare
         Seen : constant String := To_UTF_8 (Spy_Seen);
         Err  : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "the conversion fails: usage code, got" & Code'Image);
         Assert (not Has (Seen, "99999999"), "the translator never sees the value: " & Seen);
         Assert (Has (Seen, "<redacted>"), "it sees the marker instead: " & Seen);
         Assert (not Has (Err, "99999999"), "the value is in no output: " & Err);
      end;
   end Test_Run_Sensitive_Conversion_Value_Is_Redacted;

   --  The failure report of such a consultation masks the exception message.
   procedure Test_Run_Sensitive_Conversion_Failure_Report_Is_Masked (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11 llr_17_env.23
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Secret_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Integer_Msgid));
      Code := Run_Spy (App, "--pin 99999999", Out_Text, Err_Text);
      declare
         Err : constant String := To_UTF_8 (Err_Text);
      begin
         Assert (Code = Root.Exit_Usage_Error, "the conversion error was first: usage code, got" & Code'Image);
         Assert (Has (Err, "CONSTRAINT_ERROR"), "the failure is reported: " & Err);
         Assert (not Has (Err, "translation boom"), "the exception message is masked: " & Err);
         Assert (Has (Err, "<redacted>"), "the marker is shown in its place: " & Err);
         Assert (not Has (To_UTF_8 (Spy_Seen), "99999999"), "the translator never saw the value");
      end;
   end Test_Run_Sensitive_Conversion_Failure_Report_Is_Masked;

   --  An exception message that holds the value (a hook that echoes its input) is
   --  a parameter of the hook's callback-error text: it is redacted too.
   procedure Echo_Secret_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Constraint_Error with "rejected token " & Secret;
   end Echo_Secret_Hook;

   procedure Test_Run_Sensitive_Value_In_Hook_Message_Is_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Secret_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset;
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Echo_Secret_Hook'Access);
      Code := Run_Spy (App, "--token " & Secret, Out_Text, Err_Text);
      declare
         Seen : constant String := To_UTF_8 (Spy_Seen);
      begin
         Assert (Code = Root.Exit_Internal, "the raised hook ends the run with 3, got" & Code'Image);
         Assert (Has (Seen, "<redacted>"), "the translator is told of the hook's text with the marker: " & Seen);
         Assert (not Has (Seen, Secret), "the translator never sees the value: " & Seen);
      end;
   end Test_Run_Sensitive_Value_In_Hook_Message_Is_Redacted;

   --  An environment value of a sensitive option (read after the command line).
   procedure Test_Run_Sensitive_Env_Value_Is_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Pin                : constant Args.Argument_Access :=
        Slot_Args.Create_Option
          (Long_Name => "pin", Sensitive => True, Env_Name => "CAPTURED_PIN_SECRET", Env_Is_Explicit => True);
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Root.Add_Option (App, Pin);
      Ada.Environment_Variables.Set ("CAPTURED_PIN_SECRET", "88888888");
      Spy_Reset;
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      Ada.Environment_Variables.Clear ("CAPTURED_PIN_SECRET");
      Assert (Code = Root.Exit_Usage_Error, "the environment value is out of range: usage code, got" & Code'Image);
      Assert (not Has (To_UTF_8 (Spy_Seen), "88888888"), "the translator never sees the value: " & To_UTF_8 (Spy_Seen));
      Assert (Has (To_UTF_8 (Spy_Seen), "<redacted>"), "it sees the marker: " & To_UTF_8 (Spy_Seen));
      Assert (not Has (To_UTF_8 (Err_Text), "88888888"), "the value is in no output");
   end Test_Run_Sensitive_Env_Value_Is_Redacted;

   --  Q-X1 (human decision 2026-11-20): a code chosen by a handler that ends normally
   --  (a non-success exit code, no error) is kept over a later translator failure; the
   --  callback-error is still written.
   procedure Test_Run_Handler_Exit_Code_Kept_Over_Translator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Set_Handler (App, Exit_Code_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Probe_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      Assert (Integer (Code) = 4, "the handler's exit code 4 is kept, got" & Code'Image);
      Assert_Text (To_UTF_8 (Out_Text), "", "row 15: stdout is empty");
      Assert_Text (To_UTF_8 (Err_Text), "error: CONSTRAINT_ERROR: translation boom" & LF, "row 15: exact stderr");
      Assert (Has (To_UTF_8 (Err_Text), "translation boom"), "the record is still written: " & To_UTF_8 (Err_Text));
   end Test_Run_Handler_Exit_Code_Kept_Over_Translator_Failure;

   --  A code set by a hook before a normal handler is the run's code like one the handler
   --  chose: a later translator failure keeps it.
   procedure Setting_Five_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Ctx.Set_Exit_Code (Context, 5);
      Result := Hks.Hook_Types.Hook_Continue;
   end Setting_Five_Hook;

   procedure Test_Run_Hook_Set_Exit_Code_Kept_Over_Translator_Failure (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_7_exit_codes.20
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset (Fail_Msgid => To_String_Type (Probe_Msgid));
      Root.Set_Handler (App, Quiet_Program_Handler'Access);
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Setting_Five_Hook'Access);
      Root.Register_Global_Hook (App, Hks.On_Finalize, Probe_Hook'Access);
      Code := Run_Spy (App, "", Out_Text, Err_Text);
      Assert (Integer (Code) = 5, "the code set by the hook is kept, got" & Code'Image);
      Assert (Has (To_UTF_8 (Err_Text), "translation boom"), "the record is still written: " & To_UTF_8 (Err_Text));
   end Test_Run_Hook_Set_Exit_Code_Kept_Over_Translator_Failure;

   --  A short secret is masked where it is the value and nowhere else.
   procedure Test_Run_Short_Secret_Masks_Only_The_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      --  The value "b" of the sensitive --token is registered; an unrelated parameter that
      --  holds the letter inside a word is passed as it is.
      Spy_Reset;
      Code := Run_Spy (Secret_Spy_App, "--token b --bogus", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Usage_Error, "the unknown option is a usage error, got" & Code'Image);
      Assert (Has (To_UTF_8 (Spy_Seen), "--bogus|"), "an unrelated parameter is untouched: " & To_UTF_8 (Spy_Seen));
      Assert (not Has (To_UTF_8 (Spy_Seen), "<redacted>"), "nothing is masked: " & To_UTF_8 (Spy_Seen));

      --  Where it is the value of a conversion failure, it is masked.
      Spy_Reset;
      Code := Run_Spy (Secret_Spy_App, "--pin b", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Usage_Error, "the conversion fails, got" & Code'Image);
      Assert (Has (To_UTF_8 (Spy_Seen), "<redacted>|"), "the value is masked: " & To_UTF_8 (Spy_Seen));
   end Test_Run_Short_Secret_Masks_Only_The_Value;

   --  An opaque text that echoes the value in another case, inside a word, is masked.
   procedure Echo_Folded_Secret_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx, Result);
   begin
      raise Constraint_Error with "id" & Ada.Characters.Handling.To_Upper (Secret) & "x";
   end Echo_Folded_Secret_Hook;

   procedure Test_Run_Folded_Echo_In_Hook_Message_Is_Redacted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.11
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Secret_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset;
      Root.Register_Global_Hook (App, Hks.On_Post_Parse, Echo_Folded_Secret_Hook'Access);
      Code := Run_Spy (App, "--token " & Secret, Out_Text, Err_Text);
      Assert (Code = Root.Exit_Internal, "the raised hook ends the run with 3, got" & Code'Image);
      Assert
        (not Has (Ada.Characters.Handling.To_Lower (To_UTF_8 (Spy_Seen)), Secret),
         "the translator never sees the value, whatever its case: " & To_UTF_8 (Spy_Seen));
      Assert (Has (To_UTF_8 (Spy_Seen), "<redacted>"), "the marker stands in its place: " & To_UTF_8 (Spy_Seen));
   end Test_Run_Folded_Echo_In_Hook_Message_Is_Redacted;

   --  A run without a sensitive value passes its parameters as they are.
   procedure Test_Run_Without_Sensitive_Value_Passes_Parameters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_16_i18n.4 llr_16_i18n.11
      pragma Unreferenced (T);
      App                : constant Root.Root_Command_Access := Slot_Spy_App;
      Code               : Root.Exit_Code;
      Out_Text, Err_Text : String_Type;
   begin
      Spy_Reset;
      Code := Run_Spy (App, "--slot 99", Out_Text, Err_Text);
      Assert (Code = Root.Exit_Usage_Error, "the conversion fails: usage code, got" & Code'Image);
      Assert (Has (To_UTF_8 (Spy_Seen), "99|"), "a plain value reaches the translator: " & To_UTF_8 (Spy_Seen));
      Assert (not Has (To_UTF_8 (Spy_Seen), "<redacted>"), "nothing is redacted: " & To_UTF_8 (Spy_Seen));
   end Test_Run_Without_Sensitive_Value_Passes_Parameters;

   overriding
   procedure Register_Tests (T : in out Integration_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T,
         (Test_Required_Missing_Exact_Text'Access,
          AUnit.Format ("AC1: required --output missing, exact stderr, empty stdout")));
      Add_Routine
        (T,
         (Test_Required_Missing_Without_Default'Access,
          AUnit.Format ("Required --output without default: same exact stderr")));
      Add_Routine
        (T, (Test_Required_Missing_Short_Only'Access, AUnit.Format ("Required -o only: '-o: required option...'")));
      Add_Routine
        (T,
         (Test_Required_On_Parent_Of_Sub'Access,
          AUnit.Format ("Required on app, app sub: exact stderr; app sub --output x runs")));
      Add_Routine (T, (Test_Help_Goes_To_Stdout'Access, AUnit.Format ("AC2: --help on stdout sink only")));
      Add_Routine
        (T,
         (Test_Help_Wins_Over_Required_And_Repeat'Access,
          AUnit.Format ("FG-5: --help wins over the required and repeated-occurrence checks")));
      Add_Routine
        (T, (Test_Unknown_Option_Goes_To_Stderr'Access, AUnit.Format ("AC3: --bogus on stderr sink, exact text")));
      Add_Routine
        (T,
         (Test_Unknown_Option_Non_ASCII_And_Malformed_Named'Access,
          AUnit.Format ("An unknown non-ASCII or ill-formed option is named octet for octet or repaired")));
      Add_Routine
        (T,
         (Test_Suggestion_Non_ASCII_Command_Named'Access,
          AUnit.Format ("The suggestion of a non-ASCII command is named octet for octet")));
      Add_Routine
        (T,
         (Test_Early_Exit_Version_Non_ASCII'Access,
          AUnit.Format ("--version prints a non-ASCII version octet for octet")));
      Add_Routine
        (T,
         (Test_Complete_Lists_Non_ASCII_Command'Access,
          AUnit.Format ("__complete lists a non-ASCII command octet for octet")));
      Add_Routine
        (T,
         (Test_Injection_Scoped_To_One_Run'Access,
          AUnit.Format ("AC4: injection lasts one run (prints one probe line on stderr)")));
      Add_Routine
        (T,
         (Test_Install_Bash_Into_Scratch_Home'Access, AUnit.Format ("AC5: completion --install bash, scratch HOME")));
      Add_Routine
        (T, (Test_Install_Zsh_Into_Scratch_Home'Access, AUnit.Format ("AC5: completion --install zsh, scratch HOME")));
      Add_Routine
        (T,
         (Test_Install_Fish_Into_Scratch_XDG'Access,
          AUnit.Format ("AC5: completion --install fish, scratch XDG_CONFIG_HOME")));
      Add_Routine
        (T,
         (Test_Install_Without_Shell'Access,
          AUnit.Format ("AC5 / FUNC-PARSE-027 AC14: completion --install without shell")));
      Add_Routine
        (T,
         (Test_Too_Many_Arguments_Is_Usage_Error'Access,
          AUnit.Format ("050: > Max_Tokens is a checked usage error naming the limit")));
      Add_Routine
        (T,
         (Test_Collector_Surplus_Overflow_Is_Usage_Error'Access,
          AUnit.Format ("050: 65 surplus operands overflow the collector (usage error)")));
      Add_Routine
        (T,
         (Test_Collector_Out_Of_Scope_Overflow_Is_Usage_Error'Access,
          AUnit.Format ("050: 65 out-of-scope occurrences overflow the collector (usage error)")));
      Add_Routine
        (T,
         (Test_Collector_Surplus_At_Capacity_Succeeds'Access,
          AUnit.Format ("050: 64 surplus operands fill the collector exactly")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Minus_One_Succeeds'Access,
          AUnit.Format ("053: one occurrence below the context capacity is accepted")));
      Add_Routine
        (T, (Test_Context_Capacity_Succeeds'Access, AUnit.Format ("053: exactly the context capacity is accepted")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Plus_One_Is_Usage_Error'Access,
          AUnit.Format ("053: one occurrence past the context capacity is a usage error")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Plus_Two_Is_Usage_Error'Access,
          AUnit.Format ("053: a node after the overflowing one is not bound")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Implicit_Values'Access,
          AUnit.Format ("053: implicit values past the context capacity are a usage error")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Huge_Value_Is_Fast'Access,
          AUnit.Format ("053: a huge delimited value is refused without extracting every field")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Help_Wins'Access,
          AUnit.Format ("053: sub-command help wins over the context overflow")));
      Add_Routine
        (T,
         (Test_Context_Capacity_Delimited_Fields'Access,
          AUnit.Format ("053: delimited fields past the context capacity are a usage error")));
      Add_Routine
        (T,
         (Test_Flag_Attached_Value_Is_Usage_Error'Access,
          AUnit.Format ("051: a flag given an attached value is a usage error naming the flag")));
      Add_Routine
        (T,
         (Test_Handler_Exception_Is_Exit_3_After_Finalize'Access,
          AUnit.Format ("1.24: a raising handler names itself, exits 3, finalizes once, does not propagate")));
      Add_Routine
        (T,
         (Test_Handler_Finalizer_Observes_Callback_Error'Access,
          AUnit.Format ("1.24: the finalizer observes the callback error, exit 3 and the message")));
      Add_Routine
        (T,
         (Test_Pre_Hook_Raise_Finalizer_Observes_Callback_Error'Access,
          AUnit.Format
            ("1.24: a raising pre hook: the finalizer observes the callback error, exit 3 and the message")));
      Add_Routine
        (T,
         (Test_Post_Hook_Raise_Finalizer_Observes_Callback_Error'Access,
          AUnit.Format
            ("1.24: a raising post hook: the finalizer observes the callback error, exit 3 and the message")));
      Add_Routine
        (T,
         (Test_Exit_Four_Then_Post_Hook_Raise_Finalizer_Observes_4'Access,
          AUnit.Format ("1.24: exit 4 then a raising post hook: the finalizer observes exit 4 and no error")));
      Add_Routine
        (T,
         (Test_Finalizer_Error_After_Handler_Exit_Keeps_Code_4'Access,
          AUnit.Format ("KI-048 D-a: exit 4 then a finalizer error: the run keeps exit 4")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_After_Recorded_Binding_Error_Writes_Recorded'Access,
          AUnit.Format ("KI-048 D-b: raise after a recorded binding error (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Rejection_Joins_Recorded_Text'Access,
          AUnit.Format ("KI-048 D-b: rejection after a recorded binding error (llr_3_hooks.14)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Without_Recorded_Error_Exits_3'Access,
          AUnit.Format ("KI-048 D-b: a post-parse raise with no earlier error exits 3 (llr_3_hooks.18)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Rejection_Without_Recorded_Error_Exits_Hook_Rejected'Access,
          AUnit.Format ("KI-048 D-b: post-parse rejection with no earlier error (llr_3_hooks.14)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Writes_Earlier_Warning_First'Access,
          AUnit.Format ("KI-048 D-b: earlier warning, joined raise (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Rejection_Writes_Earlier_Warning_First'Access,
          AUnit.Format ("KI-048 D-b: earlier warning, joined rejection (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Writes_Later_Warning_After_Joined_Line'Access,
          AUnit.Format ("KI-048 D-b: a later warning follows the joined line (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Two_Binding_Errors_Without_Hook_Are_Written_In_Order'Access,
          AUnit.Format ("KI-048 D-b: two binding errors without hook, in order (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Keeps_Every_Binding_Error'Access,
          AUnit.Format ("KI-048 D-b: raise keeps every binding error (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Rejection_Keeps_Every_Binding_Error'Access,
          AUnit.Format ("KI-048 D-b: rejection keeps every binding error (llr_3_hooks.14)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Orders_Reports_Around_Every_Binding_Error'Access,
          AUnit.Format ("KI-048 D-b: reports around every binding error (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Reported_Error_Before_Binding_Decides_Code'Access,
          AUnit.Format ("KI-048 D-b: reported error before binding decides, raise (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Rejection_Reported_Error_Before_Binding_Decides_Code'Access,
          AUnit.Format ("KI-048 D-b: reported error before binding decides, rejection (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Rejection_Later_Report_Keeps_Usage_Code'Access,
          AUnit.Format ("KI-048 D-b: later report after rejection keeps usage (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Post_Parse_Raise_Later_Report_Keeps_Usage_Code'Access,
          AUnit.Format ("KI-048 D-b: later report after raise keeps usage (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Handler_Error_Finalizer_Observes_Error'Access,
          AUnit.Format ("1.24: a handler error with no raise: the finalizer observes the error and exit 4")));
      Add_Routine
        (T,
         (Test_Handler_Error_Then_Post_Hook_Raise_Finalizer_Observes_Error'Access,
          AUnit.Format
            ("1.24: a handler error then a raising post hook: the finalizer observes the error and exit 4")));
      Add_Routine
        (T,
         (Test_Failing_Finalizer_After_Raising_Handler'Access,
          AUnit.Format ("1.24: a failing finalizer after a raising handler keeps exit 3 and is printed")));
      Add_Routine
        (T,
         (Test_Failing_Finalizer_Normal_Path'Access,
          AUnit.Format ("008: a raising finalizer on the normal path exits 3 and runs once")));
      Add_Routine
        (T,
         (Test_Raising_Pre_Hook_Stops_Run'Access, AUnit.Format ("018: a raising pre hook exits 3 before the handler")));
      Add_Routine
        (T,
         (Test_Raising_Option_Validator_Is_Callback_Error'Access,
          AUnit.Format ("llr_9_val.33: a raising option validator exits 3 as callback-error")));
      Add_Routine
        (T,
         (Test_Sensitive_Env_Validator_Raise_Leaks_Nothing'Access,
          AUnit.Format ("llr_17_env.23: a raising validator on a sensitive env value leaks nothing")));
      Add_Routine
        (T,
         (Test_Raise_With_Empty_Message_Names_The_Exception'Access,
          AUnit.Format ("llr_9_val.33: a raise with an empty message still names the exception")));
      Add_Routine
        (T,
         (Test_Raise_With_Malformed_Message_Is_Repaired'Access,
          AUnit.Format ("llr_9_val.33: a raise with a malformed message is reported repaired, octet for octet")));
      Add_Routine
        (T,
         (Test_Sensitive_Malformed_Raise_Shows_The_Marker_Only'Access,
          AUnit.Format ("llr_17_env.23: a sensitive malformed raise shows the marker only")));
      Add_Routine
        (T,
         (Test_Missing_Required_Then_Raise_Keeps_Usage_Code'Access,
          AUnit.Format ("llr_7_exit_codes.17: missing required first, then a raise: usage code")));
      Add_Routine
        (T,
         (Test_Raise_Then_Missing_Required_Keeps_Exit_3'Access,
          AUnit.Format ("llr_7_exit_codes.17: a raise first, then missing required: exit 3")));
      Add_Routine
        (T,
         (Test_Env_Validator_Then_Raising_Provider_Exits_3'Access,
          AUnit.Format ("llr_20_shell.54: raising env validator, then raising provider: exit 3")));
      Add_Routine
        (T,
         (Test_Surplus_Argument_Hides_Invalid_Typed_Value'Access,
          AUnit.Format ("KI-023: a surplus argument hides an invalid typed value (usage only)")));
      Add_Routine
        (T,
         (Test_Surplus_Argument_Non_ASCII_Is_Named'Access,
          AUnit.Format ("llr_8_parse.55: a non-ASCII surplus argument is named octet for octet")));
      Add_Routine
        (T,
         (Test_Env_Conversion_Failure_Malformed_Value'Access,
          AUnit.Format ("a malformed environment value is repaired in the diagnostic, masked if sensitive")));
      Add_Routine
        (T,
         (Test_Env_Validator_Then_Sub_Help_Exits_3'Access,
          AUnit.Format ("llr_7_exit_codes.19: a validator error before sub --help: help, diagnostic, exit 3")));
      Add_Routine
        (T,
         (Test_Env_Validator_Then_Bundled_Version_Exits_3'Access,
          AUnit.Format ("llr_7_exit_codes.19: a validator error before -aV: version, diagnostic, exit 3")));
      Add_Routine
        (T,
         (Test_Grouped_Short_Flag_Records_V_Given'Access,
          AUnit.Format ("grouped -qV: V recorded Given, version absent")));
      Add_Routine
        (T,
         (Test_Provider_Raise_Then_Sub_Help_Exits_3'Access,
          AUnit.Format ("llr_7_exit_codes.19: a provider error before sub --help: help, diagnostic, exit 3")));
      Add_Routine
        (T,
         (Test_Env_Validator_Root_Help_Fast_Path_Unchanged'Access,
          AUnit.Format ("llr_7_exit_codes.19: root --help is answered before binding, exit 0 as before")));
      Add_Routine
        (T,
         (Test_Help_Section_Raise_Propagates_Through_Run'Access,
          AUnit.Format ("llr_12_help.26: a raising section renderer on --help leaves Run unchanged")));
      Add_Routine
        (T,
         (Test_Help_Section_Raise_Empty_Message'Access,
          AUnit.Format ("llr_7_exit_codes.17: internal-error text of an empty exception message is the identity")));
      Add_Routine
        (T,
         (Test_Help_Section_Raise_Utf8_Message'Access,
          AUnit.Format ("llr_7_exit_codes.17: internal-error text of a valid UTF-8 message is decoded")));
      Add_Routine
        (T,
         (Test_Help_Section_Raise_Invalid_Utf8_Message'Access,
          AUnit.Format ("llr_7_exit_codes.17: internal-error renders an invalid UTF-8 message exactly")));
      Add_Routine
        (T,
         (Test_Env_Validator_Then_Help_Subcommand_Keeps_Output'Access,
          AUnit.Format ("llr_7_exit_codes.19: a validator error before help sub: same output, exit 3")));
      Add_Routine
        (T,
         (Test_Env_Validator_Then_Help_Topic_Keeps_Output'Access,
          AUnit.Format ("llr_7_exit_codes.19: a validator error before help TOPIC: same output, exit 3")));
      Add_Routine
        (T,
         (Test_Provider_Raise_Then_Help_Keeps_Output'Access,
          AUnit.Format ("llr_7_exit_codes.19: a provider error before help sub: same output, exit 3")));
      Add_Routine
        (T,
         (Test_Provider_Raise_Then_Bare_Help_Keeps_Output'Access,
          AUnit.Format ("llr_7_exit_codes.19: a provider error before bare help: same output, exit 3")));
      Add_Routine
        (T,
         (Test_Ordinary_Error_Then_Callback_Then_Help_Exits_Usage'Access,
          AUnit.Format ("llr_7_exit_codes.19: ordinary error, then callback, then help: usage code, help printed")));
      Add_Routine
        (T,
         (Test_Unknown_Option_Before_Sub_Help_Unchanged'Access,
          AUnit.Format ("llr_7_exit_codes.19: an unknown option before sub --help: help, exit 0 as before")));
      Add_Routine
        (T,
         (Test_Ordinary_Error_Then_Help_Exits_Usage'Access,
          AUnit.Format ("llr_7_exit_codes.19: an ordinary error then --help: help, diagnostic, usage code")));
      Add_Routine
        (T,
         (Test_Rejecting_Post_Parse_Hook_Then_Help_Keeps_Output'Access,
          AUnit.Format
            ("llr_7_exit_codes.19: a rejecting post-parse hook then sub --help: help, diagnostic, hook code")));
      Add_Routine
        (T,
         (Test_Raising_Post_Parse_Hook_Then_Help_Exits_3'Access,
          AUnit.Format ("llr_7_exit_codes.19: a raising post-parse hook then sub --help: help, diagnostic, exit 3")));
      Add_Routine
        (T,
         (Test_Rejecting_Post_Parse_Hook_Then_Help_Subcommand'Access,
          AUnit.Format
            ("llr_7_exit_codes.19: a rejecting post-parse hook then help sub: help, diagnostic, hook code")));
      Add_Routine
        (T,
         (Test_Ordinary_Error_Then_Hook_Rejection_Then_Help_Exits_Usage'Access,
          AUnit.Format ("llr_7_exit_codes.19: ordinary error, hook rejection, --help: usage code, both diagnostics")));
      Add_Routine
        (T,
         (Test_Callback_Error_Then_Help_Unknown_Target_Reports_Both'Access,
          AUnit.Format ("llr_7_exit_codes.19: callback error then help nonexistent: both diagnostics, exit 3")));
      Add_Routine
        (T,
         (Test_Ordinary_Error_Then_Help_Unknown_Target_Reports_Both'Access,
          AUnit.Format ("llr_7_exit_codes.19: ordinary error then help nonexistent: both diagnostics, usage code")));
      Add_Routine
        (T,
         (Test_Hook_Report_Then_Rejection_Then_Help_Exits_Report_Code'Access,
          AUnit.Format ("llr_7_exit_codes.19: a hook reports then rejects, --help: report first, its code")));
      Add_Routine
        (T,
         (Test_Ordinary_Error_Then_Hook_Report_And_Rejection_Exits_Usage'Access,
          AUnit.Format
            ("llr_7_exit_codes.19: ordinary error, hook report and rejection, --help: usage code, in order")));
      Add_Routine
        (T,
         (Test_Init_Hook_Report_Then_Binding_Error_Then_Help_Exits_Report_Code'Access,
          AUnit.Format ("llr_7_exit_codes.19: an init hook's report before a binding error, --help: report first")));
      Add_Routine
        (T,
         (Test_Scoped_Init_Hook_Report_Then_Binding_Error_Then_Help_Exits_Report_Code'Access,
          AUnit.Format
            ("llr_7_exit_codes.19: a command-scoped init hook's report before a binding error: report first")));
      Add_Routine
        (T,
         (Test_Cleared_Report_Is_Gone_And_Order_Holds'Access,
          AUnit.Format ("llr_7_exit_codes.19: a cleared report is gone, the binding error is first, usage code")));
      Add_Routine
        (T,
         (Test_Rereported_Copy_Takes_A_Fresh_Number'Access,
          AUnit.Format ("llr_7_exit_codes.19: a saved report made again is a new failure: binding error first")));
      Add_Routine
        (T,
         (Test_Replayed_List_Entry_Cannot_Jump_Ahead'Access,
          AUnit.Format ("llr_7_exit_codes.19: a copy replayed through the public list API cannot jump ahead")));
      Add_Routine
        (T,
         (Test_Recording_Numbers_Restart_Each_Run'Access,
          AUnit.Format ("llr_7_exit_codes.19: the recording numbers restart at each Run and saturate")));
      Add_Routine
        (T,
         (Test_Hook_Report_Then_Help_Unknown_Target_Keeps_Order'Access,
          AUnit.Format ("llr_7_exit_codes.19: a hook's report then help nonexistent: in order, first code")));
      Add_Routine
        (T,
         (Test_Hook_Report_Then_Help_Subcommand_Keeps_Output'Access,
          AUnit.Format ("llr_7_exit_codes.19: a hook's report then help sub: help, report, the report's code")));
      Add_Routine
        (T,
         (Test_Provider_Raise_Then_Help_Unknown_Target_Keeps_Order'Access,
          AUnit.Format ("llr_7_exit_codes.19: a provider error then help nonexistent: in order, exit 3")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_Exits_3'Access, AUnit.Format ("018: a raising post hook exits 3 after the handler")));
      Add_Routine
        (T,
         (Test_Raising_Finalizer_After_Earlier_Error'Access,
          AUnit.Format ("018: a raising finalizer after an earlier error keeps its code")));
      Add_Routine
        (T,
         (Test_Raising_Finalizer_On_Help_Exits_3'Access, AUnit.Format ("018: a raising finalizer on --help exits 3")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_After_Failed_Handler_Keeps_Code'Access,
          AUnit.Format ("018: a raising post hook after a failed handler keeps its code")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_After_Reported_Diagnostic'Access,
          AUnit.Format ("018: a raising post hook is reported after a reported diagnostic")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_After_Nonzero_Exit_Code'Access,
          AUnit.Format ("018: a raising post hook keeps a non-zero exit code chosen without an error")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_Effects_Discarded'Access,
          AUnit.Format ("018: a raising hook's effects on the exit code are discarded")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_Reports_Discarded'Access,
          AUnit.Format ("018: a raising hook's reported diagnostics are discarded")));
      Add_Routine
        (T,
         (Test_Raising_Post_Hook_Clearing_Reports'Access,
          AUnit.Format ("018: a raising hook that cleared the reports keeps the handler's diagnostic")));
      Add_Routine
        (T,
         (Test_Metadata_Key_Does_Not_Spoof_Hook_Exception'Access,
          AUnit.Format ("018: the former hook-exception metadata key carries no meaning")));
      Add_Routine
        (T,
         (Test_Metadata_Key_Does_Not_Spoof_On_Failed_Handler'Access,
          AUnit.Format ("018: the former metadata key does not spoof a failed handler")));
      Add_Routine
        (T,
         (Test_Raising_Finalizer_On_Version_Exits_3'Access,
          AUnit.Format ("018: a raising finalizer on --version exits 3")));
      Add_Routine
        (T,
         (Test_Subcommand_Finalize_Success'Access,
          AUnit.Format ("008: a subcommand-scoped finalizer runs on success")));
      Add_Routine
        (T,
         (Test_Subcommand_Finalize_Validation_Error'Access,
          AUnit.Format ("008: a subcommand-scoped finalizer runs on a validation error")));
      Add_Routine
        (T,
         (Test_Subcommand_Finalize_Constraint_Error'Access,
          AUnit.Format ("008: a subcommand-scoped finalizer runs on a handler defect")));
      Add_Routine
        (T,
         (Test_Subcommand_Finalize_Program_Error'Access,
          AUnit.Format ("008: a subcommand-scoped finalizer runs on the re-raise path")));
      Add_Routine
        (T,
         (Test_Nested_Run_From_Handler_Rejected'Access,
          AUnit.Format ("018: a nested run from a handler is rejected loudly")));
      Add_Routine
        (T,
         (Test_Nested_Run_From_Hook_Rejected'Access,
          AUnit.Format ("018: a nested run from a hook is rejected loudly")));
      Add_Routine
        (T,
         (Test_Nested_Run_From_Middleware_Rejected'Access,
          AUnit.Format ("018: a nested run from a middleware is rejected loudly")));
      Add_Routine
        (T,
         (Test_Nested_Run_Outer_Constraint_Keeps_Outer_Scope'Access,
          AUnit.Format ("018: a nested run keeps the outer scope and last error")));
      Add_Routine
        (T,
         (Test_Nested_Run_Injected_Sinks_Untouched'Access,
          AUnit.Format ("018: a nested injected-sink run leaves the inner and outer sinks intact")));
      Add_Routine
        (T,
         (Test_Nested_Run_Raising_Translation_Still_Rejected'Access,
          AUnit.Format ("018: a nested run is rejected even under a raising translation callback")));
      Add_Routine
        (T,
         (Test_Failure_Report_Raise_Keeps_Original'Access,
          AUnit.Format ("017: a failing failure report never replaces the original exception")));
      Add_Routine
        (T,
         (Test_Run_Translator_First_Decides_Over_Parse_Error'Access,
          AUnit.Format ("T3-11 row 2: a translator failure first decides the run over a later parse error")));
      Add_Routine
        (T,
         (Test_Run_Parse_Error_First_Keeps_Usage_Code'Access,
          AUnit.Format ("T3-11 row 3: a parse error numbered first keeps the usage code")));
      Add_Routine
        (T,
         (Test_Run_Hook_Raise_With_Translator_Failure'Access,
          AUnit.Format ("T3-11 row 4: a raised hook with a failing translator on its own text")));
      Add_Routine
        (T,
         (Test_Run_Translator_Failure_Without_Message'Access,
          AUnit.Format ("T3-11: a failing translator whose exception has no message")));
      Add_Routine
        (T,
         (Test_Run_Rolled_Back_Hook_Restores_Guard'Access,
          AUnit.Format ("T3-11 row 5: a rolled-back hook restores the translator guard")));
      Add_Routine
        (T,
         (Test_Run_Finalize_Translator_Failure'Access,
          AUnit.Format ("T3-11 rows 7-8: a translator failure in On_Finalize")));
      Add_Routine
        (T,
         (Test_Run_Help_With_Translator_Failure'Access,
          AUnit.Format ("T3-11 row 13: in-run help with a translator failure")));
      Add_Routine
        (T,
         (Test_Run_Help_After_Earlier_Failure'Access,
          AUnit.Format ("T3-11 row 14: in-run help after an earlier translator failure")));
      Add_Routine
        (T,
         (Test_Standalone_Help_Propagates_And_Guard_Is_Run_Scoped'Access,
          AUnit.Format ("T3-11 Q4: standalone help propagates; the guard is run-scoped")));
      Add_Routine
        (T,
         (Test_Run_Severity_Lookup_Failure_Is_Contained'Access,
          AUnit.Format ("T3-11 path S: a failing severity lookup is contained")));
      Add_Routine
        (T,
         (Test_Redacted_Consultation_Masks_Failure_Report'Access,
          AUnit.Format ("T3-11 H.Q5: a redacted consultation masks the failure report")));
      Add_Routine
        (T,
         (Test_Run_Final_Report_Write_Failure_Keeps_Code'Access,
          AUnit.Format ("T3-11 row 11: a failing final report keeps the code and writes no second diagnostic")));
      Add_Routine
        (T,
         (Test_Run_Translator_Failure_In_Successful_Run'Access,
          AUnit.Format ("T3-11 row 1: a translator failure in a successful run exits 3")));
      Add_Routine
        (T,
         (Test_Run_Binding_Error_First_Keeps_Usage_Code'Access,
          AUnit.Format ("T3-11 H.Q3: a binding error is numbered before its text (usage code)")));
      Add_Routine
        (T,
         (Test_Run_Binding_Error_First_With_Help_Keeps_Usage_Code'Access,
          AUnit.Format ("T3-11 H.Q3: a binding error is numbered before its text (help drain)")));
      Add_Routine
        (T,
         (Test_Run_Required_Option_Error_First_Keeps_Usage_Code'Access,
          AUnit.Format ("T3-11 H.Q3: a missing required option is numbered before its text")));
      Add_Routine
        (T,
         (Test_Run_Handler_Error_First_Keeps_Handler_Code'Access,
          AUnit.Format ("T3-11 F3: the handler's failure keeps its code over a later translator failure")));
      Add_Routine
        (T,
         (Test_Run_Translator_First_Then_Handler_Error_Exits_3'Access,
          AUnit.Format ("T3-11 F3: a translator failure before the handler's failure decides the code")));
      Add_Routine
        (T,
         (Test_Run_Shortcut_Provider_Failure_Leaves_No_Guard'Access,
          AUnit.Format ("T3-11 F4: a failure in a shortcut provider leaves no guard for the run")));
      Add_Routine
        (T,
         (Test_Shortcut_Failed_Then_Raise_Keeps_Usage_Code'Access,
          AUnit.Format ("KI-048 P7d-2j: a raise after a Failed lookup keeps the usage code (llr_20_shell.56)")));
      Add_Routine
        (T,
         (Test_Shortcut_Expansion_Named_On_Parse_Error'Access,
          AUnit.Format ("KI-048 P7d-2j: an expanded shortcut names its token and provider (llr_20_shell.23)")));
      Add_Routine
        (T,
         (Test_Shortcut_Expansion_Note_Is_Translated'Access,
          AUnit.Format ("KI-048 P7d-2j: translated note keeps token and provider (llr_20_shell.23)")));
      Add_Routine
        (T,
         (Test_Unknown_Long_Option_Beside_Registered_Option'Access,
          AUnit.Format ("KI-048 P7d-2j: an unknown long option beside a registered option (llr_1_cmd.16)")));
      Add_Routine
        (T,
         (Test_Unknown_Short_Option_Beside_Registered_Option'Access,
          AUnit.Format ("KI-048 P7d-2j: an unknown short option beside a registered option (llr_8_parse.40)")));
      Add_Routine
        (T,
         (Test_Out_Of_Scope_Short_Flag_Is_Unknown_Option'Access,
          AUnit.Format ("KI-048 P7d-2j: a subcommand's short flag before it is an unknown option (llr_8_parse.41)")));
      Add_Routine
        (T,
         (Test_On_Initialize_Raise_Exits_Internal'Access,
          AUnit.Format ("KI-048 P7d-2j: a raising root On_Initialize hook exits 3 (llr_3_hooks.18)")));
      Add_Routine
        (T,
         (Test_Subcommand_On_Initialize_Raise_Exits_Internal'Access,
          AUnit.Format ("KI-048 P7d-2j: a raising subcommand On_Initialize hook exits 3 (llr_3_hooks.9, .18)")));
      Add_Routine
        (T,
         (Test_Subcommand_On_Initialize_Error_Exits_Hook_Rejected'Access,
          AUnit.Format ("KI-048 P7d-2j: a subcommand On_Initialize rejection exits 4 (llr_3_hooks.14, .9)")));
      Add_Routine
        (T,
         (Test_On_Parse_Error_Raise_Is_Reported'Access,
          AUnit.Format ("KI-048 P7d-2j: a raising On_Parse_Error hook is reported (llr_3_hooks.18)")));
      Add_Routine
        (T,
         (Test_Help_Unknown_Target_After_Hook_Warning_Keeps_Order'Access,
          AUnit.Format ("KI-048 P7d-2j: a hook warning precedes the unknown help target (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Empty_First_Word_After_Sub_Commands_Is_Unknown_Command'Access,
          AUnit.Format ("KI-048 D-k: an empty first word after sub-commands is an unknown command (llr_8_parse.56)")));
      Add_Routine
        (T,
         (Test_Dash_First_Word_After_Sub_Commands_Is_Not_Unknown_Command'Access,
          AUnit.Format
            ("KI-048 D-k: a dash-leading non-option word after sub-commands is not unknown (llr_8_parse.56)")));
      Add_Routine
        (T,
         (Test_Hook_Warning_And_Error_Before_Help_Subcommand'Access,
          AUnit.Format ("KI-048 P7d-2j: a hook warning and error before help sub (llr_7_exit_codes.19)")));
      Add_Routine
        (T,
         (Test_Unknown_Bundled_Short_Option_Exits_Usage'Access,
          AUnit.Format ("KI-048 P7d-2j: an unknown bundled short option exits 2 (llr_8_parse.40)")));
      Add_Routine
        (T,
         (Test_Run_Bare_Group_With_Translator_Failure_Exits_3'Access,
          AUnit.Format ("T3-11 F3: a translator failure in a bare group run still decides exit 3")));
      Add_Routine
        (T,
         (Test_Middleware_Rollback_Restores_Guard_And_Record'Access,
          AUnit.Format ("T3-11 row 5: a rolled-back middleware frame restores the guard and drops the record")));
      Add_Routine
        (T,
         (Test_Middleware_Without_Rollback_Keeps_Record'Access,
          AUnit.Format ("T3-11 row 6: a middleware frame that is not rolled back keeps the record")));
      Add_Routine
        (T,
         (Test_Run_Sensitive_Conversion_Value_Is_Redacted'Access,
          AUnit.Format ("T3-11 H.Q5: a sensitive conversion value reaches the translator redacted")));
      Add_Routine
        (T,
         (Test_Run_Sensitive_Conversion_Failure_Report_Is_Masked'Access,
          AUnit.Format ("T3-11 H.Q5: the failure report of a sensitive consultation is masked")));
      Add_Routine
        (T,
         (Test_Run_Sensitive_Value_In_Hook_Message_Is_Redacted'Access,
          AUnit.Format ("T3-11 H.Q5: a sensitive value in a hook's exception message is redacted")));
      Add_Routine
        (T,
         (Test_Run_Sensitive_Env_Value_Is_Redacted'Access,
          AUnit.Format ("T3-11 H.Q5: a sensitive environment value reaches the translator redacted")));
      Add_Routine
        (T,
         (Test_Run_Handler_Exit_Code_Kept_Over_Translator_Failure'Access,
          AUnit.Format ("T3-11 Q-X1: a handler's exit code is kept over a translator failure")));
      Add_Routine
        (T,
         (Test_Run_Hook_Set_Exit_Code_Kept_Over_Translator_Failure'Access,
          AUnit.Format ("T3-11 Q-X1: a code set by a hook is kept over a translator failure")));
      Add_Routine
        (T,
         (Test_Run_Short_Secret_Masks_Only_The_Value'Access,
          AUnit.Format ("T3-11 H.Q5: a short secret is masked where it is the value only")));
      Add_Routine
        (T,
         (Test_Run_Folded_Echo_In_Hook_Message_Is_Redacted'Access,
          AUnit.Format ("T3-11 H.Q5: a folded echo of a value in a hook message is redacted")));
      Add_Routine
        (T,
         (Test_Run_Without_Sensitive_Value_Passes_Parameters'Access,
          AUnit.Format ("T3-11 H.Q5: a plain value is passed to the translator as it is")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Integration_Test));
      return Result;
   end Suite;

end Aclida_Captured_Run_Tests;
