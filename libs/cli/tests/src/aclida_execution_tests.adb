-------------------------------------------------------------------------------
--  Aclida_Execution_Tests - Unit Tests for Execution Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-008)
--    @relation(FUNC-VAL-009)
--    @relation(FUNC-ECN-001)
--    @relation(FUNC-ECN-002)
--    @relation(FUNC-ECN-003)
--    @relation(FUNC-ECN-004)
--    @relation(FUNC-ECN-005)
--    @relation(FUNC-ECN-006)
--    @relation(FUNC-ECN-008)
--    @relation(FUNC-ECN-010)
--    @relation(FUNC-ECN-011)

with Aclida_Execution_Mirror;
with Ada.Assertions;
with Ada.Characters.Handling;
with AUnit.Assertions;
with AUnit.Test_Caller;

with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Context;
with Aclida.UTF_8;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Execution;
with Aclida.CLI.Handler_Handle;
with Aclida.CLI.Handler_Handle.Callbacks;
with Aclida.CLI.Hooks;
with Aclida.CLI.Value_State;
with Aclida.Defaults;

package body Aclida_Execution_Tests is

   use AUnit.Assertions;

   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Handler_Handle renames Aclida.CLI.Handler_Handle;
   use type Handler_Handle.Handle;
   package Ctx renames Aclida.CLI.Context;
   package Exec renames Aclida.CLI.Execution;

   use type Ctx.Execution_Phase;
   use type Exec.Execution_Status;

   ---------------------------------------------------------------------------
   --  Test State Tracking
   ---------------------------------------------------------------------------

   --  Global state for tracking execution order in tests
   Execution_Log : String_Type := Empty_String;

   procedure Clear_Log is
   begin
      Execution_Log := Empty_String;
   end Clear_Log;

   procedure Append_Log (Msg : String) is
   begin
      if Length (Execution_Log) > 0 then
         Execution_Log := Execution_Log & Character_Type'(',');
      end if;
      Execution_Log := Execution_Log & Msg;
   end Append_Log;

   function Get_Log return String is
   begin
      return As_UTF_8 (Execution_Log);
   end Get_Log;

   ---------------------------------------------------------------------------
   --  Test Handlers
   ---------------------------------------------------------------------------

   procedure Simple_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler");
   end Simple_Handler;

   procedure Modify_Context_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Metadata (Context, "handler_ran", "true");
      Append_Log ("handler");
   end Modify_Context_Handler;

   procedure Error_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("Handler error"));
      Append_Log ("handler_error");
   end Error_Handler;

   ---------------------------------------------------------------------------
   --  Test Hooks
   ---------------------------------------------------------------------------

   procedure Pre_Hook_1 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre1");
   end Pre_Hook_1;

   procedure Pre_Hook_2 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre2");
   end Pre_Hook_2;

   procedure Pre_Hook_Global (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("pre_global");
   end Pre_Hook_Global;

   procedure Pre_Hook_Abort (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("Pre-hook abort"));
      Append_Log ("pre_abort");
   end Pre_Hook_Abort;

   --  What a post-handler hook observes of the run (layer 4, human decision
   --  2026-11-05): the error state, the exit code and the error message.
   Seen_Has_Error : Boolean := False;
   Seen_Exit_Code : Integer := 0;
   Seen_Message   : String_Type := Empty_String;

   procedure Observe_Post_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Seen_Has_Error := Ctx.Has_Error (Context);
      Seen_Exit_Code := Ctx.Get_Exit_Code (Context);
      Seen_Message := To_String_Type (Ctx.Get_Error_Message (Context));
   end Observe_Post_Hook;

   procedure Post_Hook_1 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post1");
   end Post_Hook_1;

   procedure Post_Hook_2 (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post2");
   end Post_Hook_2;

   procedure Post_Hook_Global (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post_global");
   end Post_Hook_Global;

   procedure Post_Hook_Error (Context : in out Ctx.Execution_Context) is
   begin
      Ctx.Set_Error (Context, To_String_Type ("Post-hook error"));
      Append_Log ("post_error");
   end Post_Hook_Error;

   ---------------------------------------------------------------------------
   --  Test Middleware
   ---------------------------------------------------------------------------

   procedure Middleware_Log (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Middleware_Log;

   procedure Middleware_A (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_a_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_a_after");
   end Middleware_A;

   procedure Middleware_B (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_b_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_b_after");
   end Middleware_B;

   procedure Middleware_Global (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_global_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_global_after");
   end Middleware_Global;

   procedure Middleware_Error (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Next);
   begin
      Ctx.Set_Error (Context, To_String_Type ("Middleware error"));
      Append_Log ("mw_error");
   end Middleware_Error;

   --  Re-entrancy fixtures (N5): a middleware that calls Next twice, and a
   --  middleware that runs a complete nested chain before continuing.
   Twice_Handler_Calls : Natural := 0;
   Outer_Nested_Calls  : Natural := 0;
   Inner_Nested_Calls  : Natural := 0;
   Nested_Mw_Engine    : Exec.Execution_Engine;
   Nested_Mw_Context   : Ctx.Execution_Context;

   procedure Count_Twice_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Twice_Handler_Calls := Twice_Handler_Calls + 1;
      Append_Log ("handler");
   end Count_Twice_Handler;

   procedure Middleware_Next_Twice (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_after");
   end Middleware_Next_Twice;

   procedure Nested_Inner_Middleware (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("inner_mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("inner_mw_after");
   end Nested_Inner_Middleware;

   procedure Outer_Runs_Nested_Chain (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      Result : Exec.Execution_Result;
   begin
      Append_Log ("outer_mw_before");
      Aclida_Execution_Mirror.Execute_Checked (Nested_Mw_Engine, Nested_Mw_Context, Result);
      Append_Log ("outer_mw_nested_done");
      Exec.Proceed (Next, Context);
      Append_Log ("outer_mw_after");
   end Outer_Runs_Nested_Chain;

   procedure Nested_Outer_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Outer_Nested_Calls := Outer_Nested_Calls + 1;
      Append_Log ("outer_handler");
   end Nested_Outer_Handler;

   procedure Nested_Inner_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Inner_Nested_Calls := Inner_Nested_Calls + 1;
      Append_Log ("inner_handler");
   end Nested_Inner_Handler;

   --  RRD3-F3 fixtures (A15): the downstream middleware short-circuits
   --  (never calls Next), so the handler must not run even though the outer
   --  middleware calls Next again after the short-circuit returns.
   Short_Circuit_Handler_Calls : Natural := 0;

   procedure Middleware_A_Next_Twice (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_a_before");
      Exec.Proceed (Next, Context);
      Exec.Proceed (Next, Context);
      Append_Log ("mw_a_after");
   end Middleware_A_Next_Twice;

   procedure Middleware_B_Short_Circuit (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_b_only");
   end Middleware_B_Short_Circuit;

   procedure Count_Short_Circuit_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Short_Circuit_Handler_Calls := Short_Circuit_Handler_Calls + 1;
      Append_Log ("handler");
   end Count_Short_Circuit_Handler;

   --  Raising-middleware fixtures (ADR-0042, layer 3).  A middleware raises
   --  before or after its Next; the handler variants set the outcome that the
   --  raise must keep (an error, or a non-zero exit code) or must not change.
   procedure Raise_Before_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Context, Next);
   begin
      Append_Log ("mw_raise_before");
      raise Program_Error with "middleware boom";
   end Raise_Before_Next;

   procedure Raise_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Append_Log ("mw_before");
      Exec.Proceed (Next, Context);
      Append_Log ("mw_raise_after");
      raise Program_Error with "middleware boom";
   end Raise_After_Next;

   --  Own effects before Next, then a raise: they must be discarded.
   procedure Own_Effects_Then_Raise_Before_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Next);
   begin
      Ctx.Set_Exit_Code (Context, 5);
      Ctx.Set_Error (Context, To_String_Type ("own error before next"));
      raise Program_Error with "middleware boom";
   end Own_Effects_Then_Raise_Before_Next;

   --  Own effects after Next, then a raise: the chain below keeps its outcome,
   --  and these effects are discarded.
   procedure Own_Effects_Then_Raise_After_Next (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
   begin
      Exec.Proceed (Next, Context);
      Ctx.Set_Error (Context, To_String_Type ("own error after next"));
      raise Program_Error with "middleware boom";
   end Own_Effects_Then_Raise_After_Next;

   procedure Report_Then_Raise (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
      pragma Unreferenced (Next);
   begin
      Ctx.Report (Context, Aclida.CLI.Diagnostics.Error ("mw-diag", To_String_Type ("middleware reported")));
      raise Program_Error with "middleware boom";
   end Report_Then_Raise;

   procedure Failing_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Error (Context, To_String_Type ("handler error"));
   end Failing_Handler;

   procedure Exit_Four_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler");
      Ctx.Set_Exit_Code (Context, 4);
   end Exit_Four_Handler;

   --  A named post hook that rejects (Hook_Error without a message): the
   --  Outcome_Error of the post-handler point.
   procedure Rejecting_Post_Hook
     (Context  : in out Ctx.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Append_Log ("post_reject");
      Result := Aclida.CLI.Hooks.Hook_Types.Hook_Error;
   end Rejecting_Post_Hook;

   procedure Raising_Post_Hook_Engine (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("post_raise");
      raise Program_Error with "post boom";
   end Raising_Post_Hook_Engine;

   procedure Raising_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Append_Log ("handler_raise");
      raise Program_Error with "handler boom";
   end Raising_Handler;

   --  Chooses exit code 4, then raises: the effect is discarded (layer 4).
   procedure Exit_Four_Then_Raise_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler_raise");
      Ctx.Set_Exit_Code (Context, 4);
      raise Program_Error with "handler boom";
   end Exit_Four_Then_Raise_Handler;

   --  Reports an error diagnostic, then raises: the report is discarded.
   procedure Report_Then_Raise_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Append_Log ("handler_raise");
      Ctx.Report (Context, Aclida.CLI.Diagnostics.Error ("test-report", To_String_Type ("reported")));
      raise Program_Error with "handler boom";
   end Report_Then_Raise_Handler;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Create context for command ID 1
   function Create_Test_Context return Ctx.Execution_Context is
      Path : Cmd.Command_Path (Cmd.Max_Path_Depth);
   begin
      Cmd.Path_Vectors.Append (Path, 1);
      return Ctx.Create_Context (1, Path);
   end Create_Test_Context;

   ---------------------------------------------------------------------------
   --  Test Cases - Context Creation
   ---------------------------------------------------------------------------

   procedure Test_Create_Empty_Context (T : in out Execution_Test) is
      --@covers none: Execution_Context construction and state have no test-verified requirement
      pragma Unreferenced (T);
      Context : constant Ctx.Execution_Context := Ctx.Create_Context;
   begin
      Assert (Ctx.Get_Command_Id (Context) = Cmd.No_Command, "Empty context should have no command");
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Not_Started, "Empty context should be in not started phase");
      Assert (not Ctx.Has_Command (Context), "Empty context should not have command");
      Assert (not Ctx.Should_Exit (Context), "Empty context should not request exit");
      Assert (Ctx.Get_Exit_Code (Context) = 0, "Empty context exit code should be 0");
   end Test_Create_Empty_Context;

   procedure Test_Create_Context_With_Command (T : in out Execution_Test) is
      --@covers none: Execution_Context construction and state have no test-verified requirement
      pragma Unreferenced (T);
      Context : constant Ctx.Execution_Context := Create_Test_Context;
   begin
      Assert (Ctx.Has_Command (Context), "Context should have command");
      Assert (Ctx.Get_Command_Id (Context) = Cmd.Command_Id_Extended (1), "Command ID should be 1");
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Not_Started, "Context should be in not started phase");
   end Test_Create_Context_With_Command;

   procedure Test_Context_State_Accessors (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      --  Test set/get phase
      Ctx.Set_Phase (Context, Ctx.Phase_Handler);
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Handler, "Phase should be Handler");

      --  Test error state
      Ctx.Set_Error (Context, To_String_Type ("Test error"));
      Assert (Ctx.Has_Error (Context), "Should have error");
      Assert
        (To_String_Type (Ctx.Get_Error_Message (Context)) = To_String_Type ("Test error"),
         "Error message should match");
      Assert (Ctx.Should_Exit (Context), "Should request exit on error");

      --  Test clear error
      Ctx.Clear_Error (Context);
      Assert (not Ctx.Has_Error (Context), "Error should be cleared");

      --  Test request exit
      Ctx.Request_Exit (Context, 42);
      Assert (Ctx.Should_Exit (Context), "Should request exit");
      Assert (Ctx.Get_Exit_Code (Context) = 42, "Exit code should be 42");
   end Test_Context_State_Accessors;

   --  Body-only: Test_Context_Command_Name and Test_Set_Exit_Code are preserved
   --  as internal body tests registered in Suite below.

   procedure Test_Context_Command_Name (T : in out Execution_Test) is
      --@covers none: context command-name state has no test-verified requirement
      pragma Unreferenced (T);
      Context        : Ctx.Execution_Context := Create_Test_Context;
      --  é (U+00E9) and 命 (U+547D): the UTF-8 octets of a non-ASCII command name
      NON_ASCII_NAME : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & "-"
        & Character'Val (16#E5#)
        & Character'Val (16#91#)
        & Character'Val (16#BD#);
   begin
      --  Initially empty
      Assert (Ctx.Get_Command_Name (Context) = "", "Initial command name should be empty");

      --  Test set/get command name
      Ctx.Set_Command_Name (Context, "test-command");
      Assert (Ctx.Get_Command_Name (Context) = "test-command", "Command name should be 'test-command'");

      --  Test update
      Ctx.Set_Command_Name (Context, "new-command");
      Assert (Ctx.Get_Command_Name (Context) = "new-command", "Command name should be updated to 'new-command'");

      --  Test non-ASCII name: the exact UTF-8 octets come back
      Ctx.Set_Command_Name (Context, NON_ASCII_NAME);
      Assert (Ctx.Get_Command_Name (Context) = NON_ASCII_NAME, "a non-ASCII command name is stored exactly");
   end Test_Context_Command_Name;

   procedure Test_Set_Exit_Code (T : in out Execution_Test) is
      --@covers none: context exit-code state has no test-verified requirement
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      --  Initially zero
      Assert (Ctx.Get_Exit_Code (Context) = 0, "Initial exit code should be 0");

      --  Test set exit code without requesting exit
      Ctx.Set_Exit_Code (Context, 5);
      Assert (Ctx.Get_Exit_Code (Context) = 5, "Exit code should be 5");
      Assert (not Ctx.Should_Exit (Context), "Set_Exit_Code should not set Should_Exit");

      --  Test negative exit code
      Ctx.Set_Exit_Code (Context, -1);
      Assert (Ctx.Get_Exit_Code (Context) = -1, "Exit code should allow negative values");
   end Test_Set_Exit_Code;

   ---------------------------------------------------------------------------
   --  Test Cases - Level-Aware Option Access (FUNC-PARSE-005, retained after ECN)
   --
   --  FUNC-ECN-004 deleted Get_Option(Ctx, Name) without a Strategy parameter.
   --  The level-aware overload Get_Option(Ctx, Name, Strategy) is retained.
   --  These tests verify the retained API still works and covers the same
   --  observable option-value semantics.
   ---------------------------------------------------------------------------

   --  Test helper: record an option as a given occurrence (a flag has no value;
   --  an option carries its first value, Add_Value precedes the call)
   procedure Record_Option (Context : in out Ctx.Execution_Context; Option : Opt.Extended_Option) is
      Added : Boolean;
   begin
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.Get_Short (Option),
         Long             => Opt.Get_Long (Option),
         Origin_Id        => Option.Origin_Command_Id,
         Is_Flag_Node     => Opt.Is_Flag (Option),
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => not Opt.Is_Flag (Option),
         Value            =>
           (if Opt.Is_Flag (Option)
            then ""
            else Opt.Option_Values.Text (Opt.Stored_Value_Vectors.Element (Option.Values, 1))),
         Raw              => (if Opt.Is_Flag (Option) then "" else Opt.Get_Raw_Value_At (Option, 1)),
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the recorded occurrence fits the context");
   end Record_Option;

   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Count_After_Add (T : in out Execution_Test) is
      --@covers none: Add_Option/Option_Count bookkeeping on a bare context; no migrated handler or example runs (not
      --  llr_6_execution_context_narrow.11)
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Test_Opt : Opt.Extended_Option;
   begin
      --  Arrange
      Assert (Ctx.Option_Count (Context) = 0, "Fresh context should have 0 options");

      --  Act
      Test_Opt := Opt.Make_Option ('o', "output", "Output file");
      Opt.Add_Value (Test_Opt, "result.txt");
      Record_Option (Context, Test_Opt);

      --  Assert
      Assert (Ctx.Option_Count (Context) = 1, "Option_Count should be 1 after Add_Option");
   end Test_Option_Count_After_Add;

   --  @relation(FUNC-ECN-004)
   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Access_With_Strategy (T : in out Execution_Test) is
      --@covers none: exercises the retained level-aware Get_Option overload; verifies neither the removal of Get_Option
      --  (Ctx, Name) nor handler behaviour equivalence
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange: populate context via Add_Option (retained mutator)
      Test_Opt := Opt.Make_Option ('o', "output", "Output file");
      Opt.Add_Value (Test_Opt, "result.txt");
      Record_Option (Context, Test_Opt);

      --  Act: look up using Get_Option with explicit Strategy (retained FUNC-PARSE-005 API)
      Result := Ctx.Get_Option (Context, "output", Opt.Local_Priority);

      --  Assert
      Assert (Ctx.On_Command_Line (Result), "Get_Option with Strategy should find 'output' option");
      Assert (Ctx.Get_Value (Result) = "result.txt", "Option value should be 'result.txt'");
   end Test_Option_Access_With_Strategy;

   --  @relation(FUNC-ECN-011)
   procedure Test_Get_Local_Option (T : in out Execution_Test) is
      --@covers none: Get_Local_Option lookup on a bare context has no test-verified requirement
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Test_Opt : Opt.Extended_Option;
      Result   : Ctx.Option_Result;
   begin
      --  Arrange
      Test_Opt := Opt.Make_Option ('c', "config", "Config file");
      Opt.Add_Value (Test_Opt, "app.conf");
      Record_Option (Context, Test_Opt);

      --  Act
      Result := Ctx.Get_Local_Option (Context, "config");

      --  Assert
      Assert (Ctx.On_Command_Line (Result), "Get_Local_Option should find 'config'");
      Assert (Ctx.Get_Value (Result) = "app.conf", "Local option value should be 'app.conf'");
   end Test_Get_Local_Option;

   --  @relation(FUNC-ECN-004)
   --  @relation(FUNC-ECN-011)
   procedure Test_Option_Not_Found_Via_Strategy (T : in out Execution_Test) is
      --@covers none: exercises the retained level-aware Get_Option overload; verifies neither the removal of Get_Option
      --  (Ctx, Name) nor handler behaviour equivalence
      pragma Unreferenced (T);
      Context : constant Ctx.Execution_Context := Create_Test_Context;
      Result  : Ctx.Option_Result;
   begin
      --  Act: look up an option that was never added
      Result := Ctx.Get_Option (Context, "nonexistent", Opt.Local_Priority);

      --  Assert: must return Not-Found — no exception, no crash
      Assert (not Ctx.On_Command_Line (Result), "Get_Option with Strategy should return Not-Found for absent option");
   end Test_Option_Not_Found_Via_Strategy;

   ---------------------------------------------------------------------------
   --  Test Cases - Metadata
   ---------------------------------------------------------------------------

   procedure Test_Metadata_Access (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Assert (Ctx.Metadata_Count (Context) = 0, "A fresh context should hold no metadata");
      Ctx.Set_Metadata (Context, "version", "1.0.0");
      Assert (Ctx.Metadata_Count (Context) = 1, "One new key should give a count of 1");
      Ctx.Set_Metadata (Context, "author", "Test");
      Assert (Ctx.Metadata_Count (Context) = 2, "A second new key should give a count of 2");

      Assert (Ctx.Has_Metadata (Context, "version"), "Should have 'version' metadata");
      Assert (Ctx.Get_Metadata (Context, "version") = "1.0.0", "Version should be '1.0.0'");
      Assert (Ctx.Get_Metadata (Context, "author") = "Test", "Author should be 'Test'");
      Assert (not Ctx.Has_Metadata (Context, "missing"), "Should not have 'missing' metadata");
   end Test_Metadata_Access;

   procedure Test_Metadata_Exact_Value_Non_ASCII (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      --  Key "Café" and value "Prét €": the UTF-8 octets of é (C3 A9) and of € (E2 82 AC)
      Key     : constant Aclida.UTF_8.UTF_8_String := "Caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Value   : constant Aclida.UTF_8.UTF_8_String :=
        "Pr"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & "t "
        & Character'Val (16#E2#)
        & Character'Val (16#82#)
        & Character'Val (16#AC#);
   begin
      Ctx.Set_Metadata (Context, Key, Value);

      Assert (Ctx.Has_Metadata (Context, Key), "The non-ASCII key should be found");
      Assert (Ctx.Get_Metadata (Context, Key) = Value, "The non-ASCII value should come back byte for byte");
      Assert (Ctx.Get_Metadata (Context, Key)'Length = 9, "The value should be 9 octets long");
      Assert (not Ctx.Has_Metadata (Context, "Cafe"), "The ASCII spelling should not match the non-ASCII key");
   end Test_Metadata_Exact_Value_Non_ASCII;

   procedure Test_Metadata_Key_Case_Insensitive (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Set_Metadata (Context, "Mode", "fast");

      Assert (Ctx.Has_Metadata (Context, "MODE"), "A key should match in another case");
      Assert (Ctx.Get_Metadata (Context, "mode") = "fast", "The value should be found through another case");

      --  The update keeps the stored key text and replaces the value of the same entry
      Ctx.Set_Metadata (Context, "MODE", "slow");
      Assert (Ctx.Metadata_Count (Context) = 1, "An update through another case should not add an entry");
      Assert (Ctx.Get_Metadata (Context, "Mode") = "slow", "The update through another case should replace the value");
      Assert (not Ctx.Has_Metadata (Context, "modes"), "A longer key should not match");
   end Test_Metadata_Key_Case_Insensitive;

   procedure Test_Metadata_Fold_Matches_Backend (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      --  Each ASCII octet, stored and probed with its upper and lower case: the key matches exactly when
      --  String_Types.Simple_To_Lower makes the two texts equal (the comparison this migration keeps).
      for Octet in 0 .. 127 loop
         declare
            Stored      : constant String := [1 => Character'Val (Octet)];
            Probe_Upper : constant String := [1 => Ada.Characters.Handling.To_Upper (Character'Val (Octet))];
            Probe_Lower : constant String := [1 => Ada.Characters.Handling.To_Lower (Character'Val (Octet))];
         begin
            Context := Create_Test_Context;
            Ctx.Set_Metadata (Context, Stored, "v");

            Assert
              (Ctx.Has_Metadata (Context, Probe_Upper)
               = (Simple_To_Lower (To_String_Type (Stored)) = Simple_To_Lower (To_String_Type (Probe_Upper))),
               "ASCII key fold must match Simple_To_Lower (upper probe), octet" & Natural'Image (Octet));
            Assert
              (Ctx.Has_Metadata (Context, Probe_Lower)
               = (Simple_To_Lower (To_String_Type (Stored)) = Simple_To_Lower (To_String_Type (Probe_Lower))),
               "ASCII key fold must match Simple_To_Lower (lower probe), octet" & Natural'Image (Octet));
         end;
      end loop;

      --  Two well-formed non-ASCII keys, E-acute capital (C3 89) and small (C3 A9): the expected result is the
      --  String_Types comparison of the same texts (simple Unicode lower case), as before the migration
      declare
         Capital : constant String := Character'Val (16#C3#) & Character'Val (16#89#);
         Small   : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      begin
         Context := Create_Test_Context;
         Ctx.Set_Metadata (Context, Capital, "upper");

         Assert (Ctx.Has_Metadata (Context, Capital), "The same non-ASCII key should match itself");
         Assert
           (Ctx.Has_Metadata (Context, Small)
            = (Simple_To_Lower (To_String_Type (Capital)) = Simple_To_Lower (To_String_Type (Small))),
            "The non-ASCII fold must match Simple_To_Lower on the same octets");
      end;
   end Test_Metadata_Fold_Matches_Backend;

   procedure Test_Metadata_Full_Store_Keeps_First_Entries (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context  : Ctx.Execution_Context := Create_Test_Context;
      Overflow : constant String := "k" & Character'Val (Character'Pos ('a') + Ctx.Max_Metadata);
   begin
      --  Keys "ka" .. one letter per entry: each new key is stored while the store has room
      for Index in 1 .. Ctx.Max_Metadata loop
         Assert
           (Ctx.Metadata_Count (Context) < Ctx.Max_Metadata,
            "The store should have room before entry" & Natural'Image (Index));
         Ctx.Set_Metadata (Context, "k" & Character'Val (Character'Pos ('a') + Index - 1), "v");
      end loop;
      Assert (Ctx.Metadata_Count (Context) = Ctx.Max_Metadata, "A full store should count Max_Metadata entries");

      --  At full capacity an existing key (another case) still takes its value; the count is unchanged
      Ctx.Set_Metadata (Context, "KA", "updated");
      Assert (Ctx.Metadata_Count (Context) = Ctx.Max_Metadata, "An update at full capacity keeps the count");
      Assert (Ctx.Get_Metadata (Context, "ka") = "updated", "An update at full capacity should take the value");

      --  A new key at full capacity violates the precondition of Set_Metadata: nothing is stored or dropped
      begin
         Ctx.Set_Metadata (Context, Overflow, "v");
         Assert (False, "A new key past Max_Metadata should violate the precondition of Set_Metadata");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;

      Assert (not Ctx.Has_Metadata (Context, Overflow), "The entry past the capacity should not be stored");
      Assert (Ctx.Metadata_Count (Context) = Ctx.Max_Metadata, "The count should stay at Max_Metadata");
      Assert (Ctx.Get_Metadata (Context, "ka") = "updated", "The first entries should stay intact");
      Assert
        (Ctx.Get_Metadata (Context, "k" & Character'Val (Character'Pos ('a') + Ctx.Max_Metadata - 1)) = "v",
         "The last stored entry should stay intact");
   end Test_Metadata_Full_Store_Keeps_First_Entries;

   procedure Test_Metadata_Full_Store_Slice_Key_Update (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      --  The key is a slice whose lower bound is 3, not 1
      Padded  : constant Aclida.UTF_8.UTF_8_String := "xxKA";
      Key     : constant Aclida.UTF_8.UTF_8_String := Padded (3 .. 4);
   begin
      for Index in 1 .. Ctx.Max_Metadata loop
         Ctx.Set_Metadata (Context, "k" & Character'Val (Character'Pos ('a') + Index - 1), "v");
      end loop;
      Assert (Ctx.Metadata_Count (Context) = Ctx.Max_Metadata, "A full store should count Max_Metadata entries");

      --  Re-set of an existing key at full capacity: the entry takes the value, the count is unchanged
      Ctx.Set_Metadata (Context, Key, "again");
      Assert
        (Ctx.Metadata_Count (Context) = Ctx.Max_Metadata, "A slice-key update at full capacity should keep the count");
      Assert (Ctx.Has_Metadata (Context, Key), "The slice key should be present after the update");
      Assert (Ctx.Get_Metadata (Context, Key) = "again", "The slice key should give the new value");
      Assert (Ctx.Get_Metadata (Context, "ka") = "again", "The matched entry should take the new value");
      Assert (Ctx.Get_Metadata (Context, "kb") = "v", "The other entries should keep their value");
   end Test_Metadata_Full_Store_Slice_Key_Update;

   procedure Test_Metadata_Key_Fold_Non_ASCII_Relation (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
      --  Stored key "Été" (E-acute capital C3 89, small C3 A9); "été" and "ÉTÉ" are the same key, while
      --  "Ete" and "Été2" are other keys. The expected matches are those of String_Types.Simple_To_Lower.
      Stored  : constant String :=
        Character'Val (16#C3#) & Character'Val (16#89#) & "t" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Lower   : constant String :=
        Character'Val (16#C3#) & Character'Val (16#A9#) & "t" & Character'Val (16#C3#) & Character'Val (16#A9#);
      Upper   : constant String :=
        Character'Val (16#C3#) & Character'Val (16#89#) & "T" & Character'Val (16#C3#) & Character'Val (16#89#);
      Plain   : constant String := "Ete";
      Other   : constant String := Stored & "2";
   begin
      Ctx.Set_Metadata (Context, Stored, "v");
      Assert (Ctx.Metadata_Count (Context) = 1, "The non-ASCII key should be stored once");

      Assert (Ctx.Has_Metadata (Context, Stored), "A non-ASCII key should match itself");
      Assert (Ctx.Has_Metadata (Context, Lower), "The lower-case spelling should match the capital one");
      Assert (Ctx.Has_Metadata (Context, Upper), "The upper-case spelling should match the capital one");
      Assert (not Ctx.Has_Metadata (Context, Plain), "The ASCII spelling should not match");
      Assert (not Ctx.Has_Metadata (Context, Other), "A longer non-ASCII key should not match");

      Assert
        (Ctx.Has_Metadata (Context, Lower)
         = (Simple_To_Lower (To_String_Type (Stored)) = Simple_To_Lower (To_String_Type (Lower))),
         "The non-ASCII fold must match Simple_To_Lower on the same octets");
      Assert (Ctx.Get_Metadata (Context, Upper) = "v", "The value should come back through the other case");
   end Test_Metadata_Key_Fold_Non_ASCII_Relation;

   procedure Test_Metadata_Update (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Context : Ctx.Execution_Context := Create_Test_Context;
   begin
      Ctx.Set_Metadata (Context, "key", "value1");
      Assert (Ctx.Get_Metadata (Context, "key") = "value1", "Initial value");

      Ctx.Set_Metadata (Context, "key", "value2");
      Assert (Ctx.Get_Metadata (Context, "key") = "value2", "Updated value");
   end Test_Metadata_Update;

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Registration
   ---------------------------------------------------------------------------

   procedure Test_Create_Engine (T : in out Execution_Test) is
      --@covers none: internal Execution_Engine construction has no test-verified requirement
      pragma Unreferenced (T);
      Engine : constant Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Assert (Exec.Handler_Count (Engine) = 0, "Should have 0 handlers");
      Assert (Exec.Pre_Hook_Count (Engine) = 0, "Should have 0 pre-hooks");
      Assert (Exec.Post_Hook_Count (Engine) = 0, "Should have 0 post-hooks");
      Assert (Exec.Middleware_Count (Engine) = 0, "Should have 0 middleware");
   end Test_Create_Engine;

   procedure Test_Attach_Handler (T : in out Execution_Test) is
      --@covers none: internal handler-registration API has no test-verified requirement
      pragma Unreferenced (T);
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);

      Assert (Exec.Handler_Count (Engine) = 1, "Should have 1 handler");
      Assert (Exec.Has_Handler (Engine, 1), "Should have handler for command 1");
      Assert
        (Exec.Get_Handler (Engine, 1) = Handler_Handle.Callbacks.To_Handle (Simple_Handler'Access),
         "Handler should match");
   end Test_Attach_Handler;

   procedure Test_Handler_Replacement (T : in out Execution_Test) is
      --@covers none: internal handler-registration API has no test-verified requirement
      pragma Unreferenced (T);
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Assert
        (Exec.Get_Handler (Engine, 1) = Handler_Handle.Callbacks.To_Handle (Simple_Handler'Access),
         "First handler should be Simple_Handler");

      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Assert
        (Exec.Get_Handler (Engine, 1) = Handler_Handle.Callbacks.To_Handle (Error_Handler'Access),
         "Handler should be replaced");
      Assert (Exec.Handler_Count (Engine) = 1, "Count should still be 1");
   end Test_Handler_Replacement;

   procedure Test_Has_Handler (T : in out Execution_Test) is
      --@covers none: internal handler-registration API has no test-verified requirement
      pragma Unreferenced (T);
      Engine : Exec.Execution_Engine := Exec.Create_Engine;
   begin
      Assert (not Exec.Has_Handler (Engine, 1), "Should not have handler initially");

      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Assert (Exec.Has_Handler (Engine, 1), "Should have handler after attach");
      Assert (not Exec.Has_Handler (Engine, 2), "Should not have handler for other cmd");
   end Test_Has_Handler;

   ---------------------------------------------------------------------------
   --  Test Cases - Handler Execution
   ---------------------------------------------------------------------------

   procedure Test_Handler_Execution (T : in out Execution_Test) is
      --@covers none: plain handler dispatch is review-verified llr_1_cmd.9; no migrated handler or example equivalence
      --  (not llr_6_execution_context_narrow.11)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler", "Handler should have run");
   end Test_Handler_Execution;

   procedure Test_Handler_Modifies_Context (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Modify_Context_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Ctx.Has_Metadata (Context, "handler_ran"), "Handler should have set metadata");
      Assert (Ctx.Get_Metadata (Context, "handler_ran") = "true", "Metadata value should be 'true'");
   end Test_Handler_Modifies_Context;

   procedure Test_Execution_No_Handler (T : in out Execution_Test) is
      --@covers none: asserts only the Exec_No_Handler status value, not the exit-code/message structure of llr_1_cmd.19
      pragma Unreferenced (T);
      Engine  : constant Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);
      Assert (Result.Status = Exec.Exec_No_Handler, "Should return no handler error");
   end Test_Execution_No_Handler;

   --  @relation(FUNC-ECN-011)
   procedure Test_Result_Accessors_Guard_By_Status (T : in out Execution_Test) is
      --@covers llr_1_cmd.19
      pragma Unreferenced (T);
      Engine  : constant Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;

      procedure Read_Exit_Code is
         Value : Integer;
      begin
         Value := Exec.Exit_Code_Of (Result);
         pragma Unreferenced (Value);
      end Read_Exit_Code;

      procedure Read_Error_Message is
         Value : String_Type;
      begin
         Value := Exec.Error_Message_Of (Result);
         pragma Unreferenced (Value);
      end Read_Error_Message;
   begin
      --  No handler: no exit code (Root_Command decides it), but a message.
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);
      Assert (Result.Status = Exec.Exec_No_Handler, "Should return no handler error");
      Assert (not Exec.Has_Exit_Code (Result), "A no-handler result carries no exit code");
      Assert (Length (Exec.Error_Message_Of (Result)) > 0, "A no-handler result carries its message");
      begin
         Read_Exit_Code;
         Assert (False, "Reading Exit_Code_Of on a no-handler result must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;

      --  Success: the handler's exit code, and no failure message.
      declare
         Engine_2  : Exec.Execution_Engine := Exec.Create_Engine;
         Context_2 : Ctx.Execution_Context := Create_Test_Context;
      begin
         Exec.Attach_Handler (Engine_2, 1, Simple_Handler'Access);
         Result := Aclida_Execution_Mirror.Execute_Checked (Engine_2, Context_2);
         Assert (Exec.Is_Success (Result), "Simple handler execution must succeed");
         Assert (Exec.Has_Exit_Code (Result), "A success result carries the handler's exit code");
         begin
            Read_Error_Message;
            Assert (False, "Reading Error_Message_Of on a success result must fail its precondition");
         exception
            when Ada.Assertions.Assertion_Error =>
               null;
         end;
      end;
   end Test_Result_Accessors_Guard_By_Status;

   procedure Test_Has_Exit_Code_Follows_Status (T : in out Execution_Test) is
      --@covers llr_1_cmd.19
      pragma Unreferenced (T);
      --  The exit code is a component of the variant part, so its presence is
      --  a function of Status alone.  It cannot be built any other way: a
      --  code-bearing status cannot be aggregated without Success_Exit_Code /
      --  Error_Exit_Code, and a non-code status cannot carry one (no aggregate
      --  below supplies a code to Exec_No_Handler or a Rejected status).
      Results : constant array (Exec.Execution_Status) of Exec.Execution_Result :=
        [Exec.Exec_Success            => (Status => Exec.Exec_Success, Success_Exit_Code => 0, others => <>),
         Exec.Exec_Prerequisite_Error =>
           (Status          => Exec.Exec_Prerequisite_Error,
            Error_Exit_Code => 1,
            Error_Msg       => To_String_Type ("prerequisite"),
            others          => <>),
         Exec.Exec_Callback_Error     =>
           (Status          => Exec.Exec_Callback_Error,
            Error_Exit_Code => 6,
            Error_Msg       => To_String_Type ("callback"),
            others          => <>),
         Exec.Exec_Pre_Hook_Error     =>
           (Status          => Exec.Exec_Pre_Hook_Error,
            Error_Exit_Code => 2,
            Error_Msg       => To_String_Type ("pre hook"),
            others          => <>),
         Exec.Exec_Pre_Hook_Rejected  =>
           (Status => Exec.Exec_Pre_Hook_Rejected, Error_Msg => To_String_Type ("pre rejected"), others => <>),
         Exec.Exec_Handler_Error      =>
           (Status          => Exec.Exec_Handler_Error,
            Error_Exit_Code => 3,
            Error_Msg       => To_String_Type ("handler"),
            others          => <>),
         Exec.Exec_Middleware_Error   =>
           (Status          => Exec.Exec_Middleware_Error,
            Error_Exit_Code => 4,
            Error_Msg       => To_String_Type ("middleware"),
            others          => <>),
         Exec.Exec_Post_Hook_Error    =>
           (Status          => Exec.Exec_Post_Hook_Error,
            Error_Exit_Code => 5,
            Error_Msg       => To_String_Type ("post hook"),
            others          => <>),
         Exec.Exec_No_Handler         =>
           (Status => Exec.Exec_No_Handler, Error_Msg => To_String_Type ("no handler"), others => <>),
         Exec.Exec_Post_Hook_Rejected =>
           (Status => Exec.Exec_Post_Hook_Rejected, Error_Msg => To_String_Type ("post rejected"), others => <>)];

      function Is_Code_Bearing (Status : Exec.Execution_Status) return Boolean
      is (Status = Exec.Exec_Success
          or else Status = Exec.Exec_Prerequisite_Error
          or else Status = Exec.Exec_Callback_Error
          or else Status = Exec.Exec_Pre_Hook_Error
          or else Status = Exec.Exec_Handler_Error
          or else Status = Exec.Exec_Middleware_Error
          or else Status = Exec.Exec_Post_Hook_Error);
   begin
      for Status in Exec.Execution_Status loop
         Assert
           (Exec.Has_Exit_Code (Results (Status)) = Is_Code_Bearing (Status),
            "Has_Exit_Code must follow Status alone for " & Exec.Execution_Status'Image (Status));
      end loop;
   end Test_Has_Exit_Code_Follows_Status;

   procedure Test_Handler_Error (T : in out Execution_Test) is
      --@covers llr_3_hooks.6
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error");
      Assert (Get_Log = "handler_error", "Error handler should have run");
   end Test_Handler_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Pre-Run Hooks
   ---------------------------------------------------------------------------

   procedure Test_Pre_Hook_Execution (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,handler", "Pre-hook should run before handler");
   end Test_Pre_Hook_Execution;

   procedure Test_Pre_Hook_Order (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Lower priority runs first
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_2'Access, Priority => 200);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access, Priority => 100);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,pre2,handler", "Hooks should run in priority order");
   end Test_Pre_Hook_Order;

   procedure Test_Global_Pre_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Pre_Hook (Engine, Pre_Hook_Global'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre_global,handler", "Global pre-hook should run");
   end Test_Global_Pre_Hook;

   procedure Test_Pre_Hook_Abort (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_Abort'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Pre_Hook_Error, "Should return pre-hook error");
      Assert (Get_Log = "pre_abort", "Only abort hook should run");
   end Test_Pre_Hook_Abort;

   ---------------------------------------------------------------------------
   --  Test Cases - Post-Run Hooks
   ---------------------------------------------------------------------------

   procedure Test_Post_Hook_Execution (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler,post1", "Post-hook should run after handler");
   end Test_Post_Hook_Execution;

   procedure Test_Post_Hook_Order (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_2'Access, Priority => 200);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 100);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler,post1,post2", "Post-hooks should run in priority order");
   end Test_Post_Hook_Order;

   procedure Test_Global_Post_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Post_Hook (Engine, Post_Hook_Global'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "handler,post_global", "Global post-hook should run");
   end Test_Global_Post_Hook;

   procedure Test_Post_Hook_After_Error (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  Post-hook should still run after handler error (for cleanup)
      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error");
      Assert (Get_Log = "handler_error,post1", "Post-hook should run even after error");
   end Test_Post_Hook_After_Error;

   ---------------------------------------------------------------------------
   --  Test Cases - Hook Execution Order
   ---------------------------------------------------------------------------

   procedure Test_Full_Hook_Order (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre1,handler,post1", "Order: pre -> handler -> post");
   end Test_Full_Hook_Order;

   procedure Test_Mixed_Hook_Order (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Global hooks
      Exec.Register_Global_Pre_Hook (Engine, Pre_Hook_Global'Access, Priority => 50);
      Exec.Register_Global_Post_Hook (Engine, Post_Hook_Global'Access, Priority => 50);
      --  Command-specific hooks
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access, Priority => 100);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 100);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "pre_global,pre1,handler,post_global,post1", "Mixed hooks should run in correct order");
   end Test_Mixed_Hook_Order;

   ---------------------------------------------------------------------------
   --  Test Cases - Middleware
   ---------------------------------------------------------------------------

   procedure Test_Single_Middleware (T : in out Execution_Test) is
      --@covers none: ordinary middleware wrapping is review-verified llr_1_cmd.5; no nested chain or second Next
      --  (llr_1_cmd.17, .20)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_before,handler,mw_after", "Middleware should wrap handler");
   end Test_Single_Middleware;

   procedure Test_Middleware_Chain (T : in out Execution_Test) is
      --@covers none: middleware nesting by priority is review-verified llr_1_cmd.5; no nested chain or second Next
      --  (llr_1_cmd.17, .20)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Priority 100 runs first (outermost)
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      --  Priority 200 runs second (inner)
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      --  A wraps B wraps handler
      Assert
        (Get_Log = "mw_a_before,mw_b_before,handler,mw_b_after,mw_a_after", "Middleware chain should nest correctly");
   end Test_Middleware_Chain;

   procedure Test_Middleware_Wrapping (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Log'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      --  Pre-hooks run before middleware chain
      Assert (Get_Log = "pre1,mw_before,handler,mw_after,post1", "Full execution order should be correct");
   end Test_Middleware_Wrapping;

   procedure Test_Global_Middleware (T : in out Execution_Test) is
      --@covers none: global middleware is review-verified llr_1_cmd.5; no nested chain or second Next
      --  (llr_1_cmd.17, .20)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Global_Middleware (Engine, Middleware_Global'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Get_Log = "mw_global_before,handler,mw_global_after", "Global middleware should wrap");
   end Test_Global_Middleware;

   procedure Test_Middleware_Error (T : in out Execution_Test) is
      --@covers none: middleware failure stopping the chain is review-verified llr_1_cmd.5; no nested chain or second
      --  Next (llr_1_cmd.17, .20)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "Should return middleware error");
      Assert (Get_Log = "mw_error", "Middleware error should stop chain");
   end Test_Middleware_Error;

   procedure Test_Middleware_Raise_Before_Next (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raising middleware should be a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Result.Callback_Raised, "The raise should be flagged for the root command");
      Assert (Get_Log = "mw_raise_before", "The handler must not run after a raise before Next");
   end Test_Middleware_Raise_Before_Next;

   procedure Test_Middleware_Raise_After_Next_Handler_Ok (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The handler succeeded with exit 0, so the raise turns the run into 3.
      Assert (Result.Status = Exec.Exec_Callback_Error, "An exit-0 run becomes a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Get_Log = "mw_before,handler,mw_raise_after", "The handler runs before the raise");
   end Test_Middleware_Raise_After_Next_Handler_Ok;

   procedure Test_Middleware_Raise_After_Next_Handler_Error (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Failing_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The handler's error is the first failure and is kept.
      Assert (Result.Status = Exec.Exec_Middleware_Error, "The handler error should keep its status");
      Assert (Exec.Error_Message_Of (Result) = To_String_Type ("handler error"), "The handler error should be kept");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after", "The handler runs before the raise");
   end Test_Middleware_Raise_After_Next_Handler_Error;

   procedure Test_Middleware_Raise_After_Next_Handler_Exit_Code (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  A non-zero exit code chosen by the handler is kept.
      Assert (Result.Status = Exec.Exec_Success, "A non-zero exit code is a success status with a raise");
      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler exit code should be kept");
      Assert (Result.Callback_Raised, "The raise should still be reported");
   end Test_Middleware_Raise_After_Next_Handler_Exit_Code;

   procedure Test_Middleware_Raise_Discards_Own_Effects_Before_Next (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Own_Effects_Then_Raise_Before_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The error and exit 5 set before the raise are discarded: the run is
      --  the callback error, not a middleware error.
      Assert (Result.Status = Exec.Exec_Callback_Error, "The own error must be discarded");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3, not 5");
      Assert (Get_Log = "", "The handler must not run");
   end Test_Middleware_Raise_Discards_Own_Effects_Before_Next;

   procedure Test_Middleware_Raise_Discards_Own_Effects_After_Next (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Own_Effects_Then_Raise_After_Next'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The handler ran cleanly, so its outcome (success) is kept, and the
      --  error set after Next is discarded: the raise makes the run exit 3.
      Assert (Result.Status = Exec.Exec_Callback_Error, "The own error after Next must be discarded");
      Assert (Get_Log = "handler", "The handler runs before the raise");
   end Test_Middleware_Raise_Discards_Own_Effects_After_Next;

   procedure Test_Middleware_Report_Then_Raise (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
      Before  : constant Natural := Aclida.CLI.Diagnostics.Length (Aclida.CLI.Diagnostics.Reported);
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Report_Then_Raise'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The diagnostic reported before the raise is discarded with the rest.
      Assert (Result.Status = Exec.Exec_Callback_Error, "Report then raise is a callback error");
      Assert
        (Aclida.CLI.Diagnostics.Length (Aclida.CLI.Diagnostics.Reported) = Before,
         "The reported diagnostic of the raising middleware must be discarded");
   end Test_Middleware_Report_Then_Raise;

   procedure Test_Middleware_Raise_Stops_Rest_Of_Chain (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The outer middleware still runs its code after Next returned; the
      --  handler does not run.
      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise in the inner middleware is a callback error");
      Assert
        (Get_Log = "mw_a_before,mw_raise_before,mw_a_after",
         "The outer middleware continues after the raise; the handler does not run");
   end Test_Middleware_Raise_Stops_Rest_Of_Chain;

   procedure Test_Middleware_Raise_Pre_Stage (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raise before the prerequisites is a callback error");
      Assert (Get_Log = "mw_raise_before", "Neither the predicates nor the handler run");
   end Test_Middleware_Raise_Pre_Stage;

   --  A raising middleware is a middleware error for the post-handler hooks
   --  (human decision 2026-11-05): they run once, then the run reports the
   --  callback error or keeps the failure of the handler.
   procedure Test_Middleware_Raise_Runs_Post_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise with an exit-0 run is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post1", "The post hook runs exactly once after the raise");
   end Test_Middleware_Raise_Runs_Post_Hook;

   procedure Test_Middleware_Raise_Before_Handler_Runs_Post_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  As for a middleware error before the handler: the handler does not
      --  run, and the post hook runs once.
      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise before Next is a callback error");
      Assert (Get_Log = "mw_raise_before,post1", "The post hook runs once; the handler does not");
   end Test_Middleware_Raise_Before_Handler_Runs_Post_Hook;

   procedure Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The non-zero exit code chosen by the handler is kept, and the post
      --  hook still runs once.
      Assert (Result.Status = Exec.Exec_Success, "A non-zero exit code is kept with a raise");
      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler exit code 4 should be kept");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post1", "The post hook runs exactly once after the raise");
   end Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook;

   --  A post hook that raises after the middleware did: the run keeps the
   --  middleware's status, runs the post hook once, and reports both.
   procedure Test_Middleware_Raise_Then_Post_Hook_Raises (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Raising_Post_Hook_Engine'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The middleware raise keeps its callback error status");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Result.Callback_Raised, "The raise should be reported");
      Assert
        (Get_Log = "mw_before,handler,mw_raise_after,post_raise",
         "The raising post hook runs once, after the middleware raise");
   end Test_Middleware_Raise_Then_Post_Hook_Raises;

   --  First failure wins, also against a rejecting post hook: the raise keeps
   --  its status (exit 3 on a clean run), and the rejection is still reported.
   procedure Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3 (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Hook (Engine, Aclida.CLI.Hooks.On_Post_Handler, Rejecting_Post_Hook'Access, 1);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise keeps its callback error status over the rejection");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post_reject", "The rejecting post hook runs once");
   end Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3;

   procedure Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Hook (Engine, Aclida.CLI.Hooks.On_Post_Handler, Rejecting_Post_Hook'Access, 1);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      --  The non-zero exit code the handler chose is the run's code.
      Assert (Result.Status = Exec.Exec_Success, "The handler's non-zero exit code keeps the success status");
      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler exit code 4 should be kept over the rejection");
      Assert (Result.Callback_Raised, "The raise should still be reported");
      Assert (Get_Log = "mw_before,handler,mw_raise_after,post_reject", "The rejecting post hook runs once");
   end Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code;

   --  Pre-prerequisite stage (execution.adb, Execute_Command, after
   --  Run_Middleware_Stage): a raise returns at once, as a middleware error
   --  there does.  Neither skips nor runs the post-handler hooks differently.
   procedure Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_Before_Next'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raise before the prerequisites is a callback error");
      Assert (Get_Log = "mw_raise_before", "No handler and no post hook after a pre-stage raise");
   end Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook;

   --  The same as the pre-stage raise, for a non-raising middleware error: the
   --  reference that the raise follows.
   procedure Test_Middleware_Pre_Stage_Error_Skips_Post_Hook (T : in out Execution_Test) is
      --@covers none: reference behaviour for the pre-stage raise (llr_1_cmd.22); no new requirement
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access, Stage => Exec.Stage_Pre_Prerequisites);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "A pre-stage middleware error is a middleware error");
      Assert (Get_Log = "mw_error", "No handler and no post hook after a pre-stage middleware error");
   end Test_Middleware_Pre_Stage_Error_Skips_Post_Hook;

   --  A raising handler under a middleware: the handler's failure is the
   --  inner outcome, Next returns normally, the middleware's code after Next
   --  runs, and the run reports the callback error (ADR-0042, layer 4).
   procedure Test_Middleware_Handler_Exception_Is_Callback_Error (T : in out Execution_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "A raising handler is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Result.Callback_Raised, "The handler exception should be reported");
      --  The middleware's own code after Next runs.
      Assert (Get_Log = "mw_a_before,handler_raise,mw_a_after", "The middleware continues after the handler failure");
   end Test_Middleware_Handler_Exception_Is_Callback_Error;

   --  A handler that set exit code 4 and then raised: its effect is discarded,
   --  so the run has no earlier failure and exits 3 (ADR-0042, § 3).
   procedure Test_Handler_Raise_After_Exit_Code_Is_3 (T : in out Execution_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Then_Raise_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3, not 4");
   end Test_Handler_Raise_After_Exit_Code_Is_3;

   --  Two middlewares around a raising handler: both continue after Next and
   --  the run exits 3.
   procedure Test_Handler_Raise_Under_Two_Middlewares (T : in out Execution_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error under two middlewares");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert
        (Get_Log = "mw_a_before,mw_b_before,handler_raise,mw_b_after,mw_a_after",
         "Both middlewares continue after Next, the handler ran once");
   end Test_Handler_Raise_Under_Two_Middlewares;

   --  The post-handler hook runs once after a raising handler.
   procedure Test_Handler_Raise_Runs_Post_Hook_Once (T : in out Execution_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Get_Log = "handler_raise,post1", "The post hook runs exactly once after the raising handler");
   end Test_Handler_Raise_Runs_Post_Hook_Once;

   --  A handler that reported an error and then raised: the report is
   --  discarded, so no reported diagnostic is left for the run.
   procedure Test_Handler_Raise_Discards_Report (T : in out Execution_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Report_Then_Raise_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Exec.Exit_Code_Of (Result) = Integer (Aclida.Defaults.Exit_Internal), "Exit code should be 3");
      Assert (Aclida.CLI.Diagnostics.Length (Aclida.CLI.Diagnostics.Reported) = 0, "The handler's report is discarded");
   end Test_Handler_Raise_Discards_Report;

   --  The post-handler hook observes the callback error of a raising handler:
   --  the error state, exit code 3 and the message (human decision 2026-11-05).
   procedure Test_Handler_Raise_Post_Hook_Observes_Error (T : in out Execution_Test) is
      --@covers llr_1_cmd.24
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Seen_Has_Error := False;
      Seen_Exit_Code := 0;
      Seen_Message := Empty_String;
      Exec.Attach_Handler (Engine, 1, Raising_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raise is a callback error");
      Assert (Seen_Has_Error, "The post hook observes the callback error in the run's state");
      Assert
        (Seen_Exit_Code = Integer (Aclida.Defaults.Exit_Internal),
         "The post hook observes exit code 3, got" & Seen_Exit_Code'Image);
      Assert (Seen_Message /= Empty_String, "The post hook observes the callback message");
   end Test_Handler_Raise_Post_Hook_Observes_Error;

   --  The same for a raising middleware: the post hook observes the error.
   procedure Test_Middleware_Raise_Post_Hook_Observes_Error (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Seen_Has_Error := False;
      Seen_Exit_Code := 0;
      Seen_Message := Empty_String;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The middleware raise is a callback error");
      Assert (Seen_Has_Error, "The post hook observes the middleware's callback error in the run's state");
      Assert
        (Seen_Exit_Code = Integer (Aclida.Defaults.Exit_Internal),
         "The post hook observes exit code 3, got" & Seen_Exit_Code'Image);
      Assert (Seen_Message /= Empty_String, "The post hook observes the callback message");
   end Test_Middleware_Raise_Post_Hook_Observes_Error;

   --  First failure wins: a handler that chose exit code 4 and a middleware
   --  that then raises after Next. The post hook observes 4, and no error.
   procedure Test_Exit_Four_Then_Middleware_Raise_Observes_4 (T : in out Execution_Test) is
      --@covers llr_1_cmd.22
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Seen_Has_Error := True;
      Seen_Exit_Code := 0;
      Exec.Attach_Handler (Engine, 1, Exit_Four_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Raise_After_Next'Access);
      Exec.Register_Post_Hook (Engine, 1, Observe_Post_Hook'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Exit_Code_Of (Result) = 4, "The handler's exit code 4 is the run's code");
      --  Changed by the review of d175042 (point 3): the exit code 4 is kept, but the raise stays observable.
      Assert (Seen_Has_Error, "The post hook observes that a callback raised, although the exit code is kept");
      Assert (Seen_Exit_Code = 4, "The post hook observes exit code 4, got" & Seen_Exit_Code'Image);
      Assert (Seen_Message /= Empty_String, "The post hook observes the raise message");
   end Test_Exit_Four_Then_Middleware_Raise_Observes_4;

   --  A raising post-handler hook ends its point: a later post hook of the
   --  same point does not run (the point returns at the raise, llr_3_hooks.18
   --  amended). The finalizers still run; they are covered at root level.
   procedure Test_Raising_Post_Hook_Ends_Its_Point (T : in out Execution_Test) is
      --@covers llr_3_hooks.18
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Raising_Post_Hook_Engine'Access, Priority => 100);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Callback_Error, "The raising post hook is a callback error");
      Assert
        (Get_Log = "handler,post_raise",
         "The later post hook of the same point does not run after a raise, got: " & Get_Log);
   end Test_Raising_Post_Hook_Ends_Its_Point;

   procedure Test_Middleware_Short_Circuit_No_Next (T : in out Execution_Test) is
      --@covers llr_1_cmd.23
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Count_Short_Circuit_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_B_Short_Circuit'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "A short-circuit without an error is a success");
      Assert (Get_Log = "mw_b_only", "A middleware that does not call Next stops the chain");
   end Test_Middleware_Short_Circuit_No_Next;

   procedure Test_Middleware_Chain_Is_Per_Run (T : in out Execution_Test) is
      --@covers llr_1_cmd.21
      pragma Unreferenced (T);
      Raising_Engine : Exec.Execution_Engine := Exec.Create_Engine;
      Clean_Engine   : Exec.Execution_Engine := Exec.Create_Engine;
      Context        : Ctx.Execution_Context := Create_Test_Context;
      Result         : Exec.Execution_Result;
   begin
      --  A raise in one run leaves no position or raised flag behind: the
      --  chain is a value of each run, not package state, so a following run
      --  on its own engine completes normally.
      Exec.Attach_Handler (Raising_Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Raising_Engine, 1, Raise_Before_Next'Access);
      Clear_Log;
      Result := Aclida_Execution_Mirror.Execute_Checked (Raising_Engine, Context);
      Assert (Result.Status = Exec.Exec_Callback_Error, "The first run raises");

      Exec.Attach_Handler (Clean_Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Clean_Engine, 1, Middleware_Log'Access);
      Context := Create_Test_Context;
      Clear_Log;
      Result := Aclida_Execution_Mirror.Execute_Checked (Clean_Engine, Context);
      Assert (Exec.Is_Success (Result), "The following run completes normally");
      Assert (Get_Log = "mw_before,handler,mw_after", "The following run runs its full chain");
   end Test_Middleware_Chain_Is_Per_Run;

   procedure Test_Middleware_Priority (T : in out Execution_Test) is
      --@covers none: middleware nesting by priority is review-verified llr_1_cmd.5; no nested chain or second Next
      --  (llr_1_cmd.17, .20)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Add in reverse priority order to verify sorting
      Exec.Register_Middleware (Engine, 1, Middleware_B'Access, Priority => 50);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 25);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      --  Lower priority = outermost (runs first/last)
      Assert (Get_Log = "mw_a_before,mw_b_before,handler,mw_b_after,mw_a_after", "Priority should determine order");
   end Test_Middleware_Priority;

   ---------------------------------------------------------------------------
   --  Test Cases - Error Propagation
   ---------------------------------------------------------------------------

   --  Calling Next twice from one middleware must not run the handler twice;
   --  the second call is a no-op (N5, llr_1_cmd.20).
   procedure Test_Middleware_Next_Called_Twice (T : in out Execution_Test) is
      --@covers llr_1_cmd.20
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Twice_Handler_Calls := 0;
      Exec.Attach_Handler (Engine, 1, Count_Twice_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Next_Twice'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert
        (Twice_Handler_Calls = 1,
         "a second Next must be a no-op, handler ran" & Natural'Image (Twice_Handler_Calls) & " times");
      Assert (Get_Log = "mw_before,handler,mw_after", "the second Next must not re-enter; log: " & Get_Log);
   end Test_Middleware_Next_Called_Twice;

   --  A nested chain run from inside a middleware must not corrupt the outer
   --  chain: each stage keeps its own state (N5, llr_1_cmd.17).
   procedure Test_Nested_Middleware_Chains_Independent (T : in out Execution_Test) is
      --@covers llr_1_cmd.17
      pragma Unreferenced (T);
      Engine        : Exec.Execution_Engine := Exec.Create_Engine;
      Outer_Context : Ctx.Execution_Context := Create_Test_Context;
      Inner_Path    : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Result        : Exec.Execution_Result;
   begin
      Clear_Log;
      Outer_Nested_Calls := 0;
      Inner_Nested_Calls := 0;
      Exec.Attach_Handler (Engine, 1, Nested_Outer_Handler'Access);
      Exec.Attach_Handler (Engine, 2, Nested_Inner_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Outer_Runs_Nested_Chain'Access);
      Exec.Register_Middleware (Engine, 2, Nested_Inner_Middleware'Access);
      Cmd.Path_Vectors.Append (Inner_Path, 2);
      Nested_Mw_Engine := Engine;
      Nested_Mw_Context := Ctx.Create_Context (2, Inner_Path);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Outer_Context);

      Assert (Exec.Is_Success (Result), "Outer execution should succeed");
      Assert (Outer_Nested_Calls = 1, "the outer handler runs once, got" & Natural'Image (Outer_Nested_Calls));
      Assert (Inner_Nested_Calls = 1, "the inner handler runs once, got" & Natural'Image (Inner_Nested_Calls));
      Assert
        (Get_Log
         = "outer_mw_before,inner_mw_before,inner_handler,inner_mw_after,"
           & "outer_mw_nested_done,outer_handler,outer_mw_after",
         "nested chains must be independent; log: " & Get_Log);
   end Test_Nested_Middleware_Chains_Independent;

   --  The continuation a middleware received is consumed by its first call:
   --  when a downstream middleware short-circuits, a second Next from the
   --  outer middleware must not run the handler (RRD3-F3, A15, llr_1_cmd.20).
   procedure Test_Second_Next_After_Short_Circuit_Is_No_Op (T : in out Execution_Test) is
      --@covers llr_1_cmd.20
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Short_Circuit_Handler_Calls := 0;
      Exec.Attach_Handler (Engine, 1, Count_Short_Circuit_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_A_Next_Twice'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_B_Short_Circuit'Access, Priority => 200);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert
        (Short_Circuit_Handler_Calls = 0,
         "the handler must not run after a short-circuiting inner middleware, ran"
         & Natural'Image (Short_Circuit_Handler_Calls)
         & " times");
      Assert
        (Get_Log = "mw_a_before,mw_b_only,mw_a_after",
         "the second Next must not re-dispatch past the short-circuit; log: " & Get_Log);
   end Test_Second_Next_After_Short_Circuit_Is_No_Op;

   procedure Test_Error_From_Handler (T : in out Execution_Test) is
      --@covers llr_1_cmd.19
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Error_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Handler_Error, "Should return handler error status");
      Assert (Exec.Exit_Code_Of (Result) /= 0, "Exit code should be non-zero");
   end Test_Error_From_Handler;

   procedure Test_Error_From_Middleware (T : in out Execution_Test) is
      --@covers none: asserts only the Exec_Middleware_Error status; middleware is review-verified llr_1_cmd.5 and no
      --  exit code is read (llr_1_cmd.19)
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Middleware (Engine, 1, Middleware_Error'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Middleware_Error, "Should return middleware error status");
   end Test_Error_From_Middleware;

   procedure Test_Error_From_Post_Hook (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_Error'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Result.Status = Exec.Exec_Post_Hook_Error, "Should return post-hook error status");
      Assert (Get_Log = "handler,post_error", "Handler should run before post-hook error");
   end Test_Error_From_Post_Hook;

   ---------------------------------------------------------------------------
   --  Test Cases - Integration
   ---------------------------------------------------------------------------

   procedure Test_Full_Execution_Flow (T : in out Execution_Test) is
      --@covers llr_1_cmd.4
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Clear_Log;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      --  Setup full execution chain
      Exec.Register_Global_Pre_Hook (Engine, Pre_Hook_Global'Access, Priority => 10);
      Exec.Register_Pre_Hook (Engine, 1, Pre_Hook_1'Access, Priority => 100);
      Exec.Register_Middleware (Engine, 1, Middleware_A'Access, Priority => 100);
      Exec.Register_Post_Hook (Engine, 1, Post_Hook_1'Access, Priority => 100);
      Exec.Register_Global_Post_Hook (Engine, Post_Hook_Global'Access, Priority => 10);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Full execution should succeed");
      Assert
        (Get_Log = "pre_global,pre1,mw_a_before,handler,mw_a_after,post_global,post1",
         "Full execution order should be correct");
   end Test_Full_Execution_Flow;

   --  The hook flag the context holds while a machine-driven hook point runs (llr_1_cmd.46): the pre and post hooks
   --  see the flag held, and the flag is released once the point is done.
   Pre_Hook_Saw_Flag  : Boolean := False;
   Post_Hook_Saw_Flag : Boolean := False;

   procedure Flag_Pre_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Pre_Hook_Saw_Flag := Context.State.In_Hook;
   end Flag_Pre_Hook;

   procedure Flag_Post_Hook (Context : in out Ctx.Execution_Context) is
   begin
      Post_Hook_Saw_Flag := Context.State.In_Hook;
   end Flag_Post_Hook;

   procedure Test_Machine_Hook_Points_Hold_The_Flag (T : in out Execution_Test) is
      --@covers llr_1_cmd.46
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Pre_Hook_Saw_Flag := False;
      Post_Hook_Saw_Flag := False;
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Exec.Register_Pre_Hook (Engine, 1, Flag_Pre_Hook'Access);
      Exec.Register_Post_Hook (Engine, 1, Flag_Post_Hook'Access);

      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "The run with flag-recording hooks should succeed");
      Assert (Pre_Hook_Saw_Flag, "The pre-handler hook should run with the hook flag held");
      Assert (Post_Hook_Saw_Flag, "The post-handler hook should run with the hook flag held");
      Assert (not Context.State.In_Hook, "The hook flag should be released after the run");
   end Test_Machine_Hook_Points_Hold_The_Flag;

   procedure Test_Execution_Phases (T : in out Execution_Test) is
      --@covers none: Execution_Context phase progression has no test-verified requirement
      pragma Unreferenced (T);
      Engine  : Exec.Execution_Engine := Exec.Create_Engine;
      Context : Ctx.Execution_Context := Create_Test_Context;
      Result  : Exec.Execution_Result;
   begin
      Exec.Attach_Handler (Engine, 1, Simple_Handler'Access);
      Result := Aclida_Execution_Mirror.Execute_Checked (Engine, Context);

      Assert (Exec.Is_Success (Result), "Execution should succeed");
      Assert (Ctx.Get_Phase (Context) = Ctx.Phase_Completed, "Final phase should be Completed");
   end Test_Execution_Phases;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Execution_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Context creation tests
      S.Add_Test (Caller.Create ("Test_Create_Empty_Context", Test_Create_Empty_Context'Access));
      S.Add_Test (Caller.Create ("Test_Create_Context_With_Command", Test_Create_Context_With_Command'Access));
      S.Add_Test (Caller.Create ("Test_Context_State_Accessors", Test_Context_State_Accessors'Access));
      S.Add_Test (Caller.Create ("Test_Context_Command_Name", Test_Context_Command_Name'Access));
      S.Add_Test (Caller.Create ("Test_Set_Exit_Code", Test_Set_Exit_Code'Access));

      --  Level-aware option access tests (FUNC-PARSE-005 retained; @relation(FUNC-ECN-004, FUNC-ECN-011))
      S.Add_Test (Caller.Create ("Test_Option_Count_After_Add", Test_Option_Count_After_Add'Access));
      S.Add_Test (Caller.Create ("Test_Option_Access_With_Strategy", Test_Option_Access_With_Strategy'Access));
      S.Add_Test (Caller.Create ("Test_Get_Local_Option", Test_Get_Local_Option'Access));
      S.Add_Test (Caller.Create ("Test_Option_Not_Found_Via_Strategy", Test_Option_Not_Found_Via_Strategy'Access));

      --  Metadata tests
      S.Add_Test (Caller.Create ("Test_Metadata_Access", Test_Metadata_Access'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Update", Test_Metadata_Update'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Exact_Value_Non_ASCII", Test_Metadata_Exact_Value_Non_ASCII'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Key_Case_Insensitive", Test_Metadata_Key_Case_Insensitive'Access));
      S.Add_Test (Caller.Create ("Test_Metadata_Fold_Matches_Backend", Test_Metadata_Fold_Matches_Backend'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Metadata_Full_Store_Keeps_First_Entries", Test_Metadata_Full_Store_Keeps_First_Entries'Access));
      S.Add_Test
        (Caller.Create ("Test_Metadata_Full_Store_Slice_Key_Update", Test_Metadata_Full_Store_Slice_Key_Update'Access));
      S.Add_Test
        (Caller.Create ("Test_Metadata_Key_Fold_Non_ASCII_Relation", Test_Metadata_Key_Fold_Non_ASCII_Relation'Access));

      --  Handler registration tests
      S.Add_Test (Caller.Create ("Test_Create_Engine", Test_Create_Engine'Access));
      S.Add_Test (Caller.Create ("Test_Attach_Handler", Test_Attach_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Replacement", Test_Handler_Replacement'Access));
      S.Add_Test (Caller.Create ("Test_Has_Handler", Test_Has_Handler'Access));

      --  Handler execution tests
      S.Add_Test (Caller.Create ("Test_Handler_Execution", Test_Handler_Execution'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Modifies_Context", Test_Handler_Modifies_Context'Access));
      S.Add_Test (Caller.Create ("Test_Execution_No_Handler", Test_Execution_No_Handler'Access));
      S.Add_Test
        (Caller.Create ("Test_Result_Accessors_Guard_By_Status", Test_Result_Accessors_Guard_By_Status'Access));
      S.Add_Test (Caller.Create ("Test_Has_Exit_Code_Follows_Status", Test_Has_Exit_Code_Follows_Status'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Error", Test_Handler_Error'Access));

      --  Pre-hook tests
      S.Add_Test (Caller.Create ("Test_Pre_Hook_Execution", Test_Pre_Hook_Execution'Access));
      S.Add_Test (Caller.Create ("Test_Pre_Hook_Order", Test_Pre_Hook_Order'Access));
      S.Add_Test (Caller.Create ("Test_Global_Pre_Hook", Test_Global_Pre_Hook'Access));
      S.Add_Test (Caller.Create ("Test_Pre_Hook_Abort", Test_Pre_Hook_Abort'Access));

      --  Post-hook tests
      S.Add_Test (Caller.Create ("Test_Post_Hook_Execution", Test_Post_Hook_Execution'Access));
      S.Add_Test (Caller.Create ("Test_Post_Hook_Order", Test_Post_Hook_Order'Access));
      S.Add_Test (Caller.Create ("Test_Global_Post_Hook", Test_Global_Post_Hook'Access));
      S.Add_Test (Caller.Create ("Test_Post_Hook_After_Error", Test_Post_Hook_After_Error'Access));

      --  Hook order tests
      S.Add_Test (Caller.Create ("Test_Full_Hook_Order", Test_Full_Hook_Order'Access));
      S.Add_Test (Caller.Create ("Test_Mixed_Hook_Order", Test_Mixed_Hook_Order'Access));

      --  Middleware tests
      S.Add_Test (Caller.Create ("Test_Single_Middleware", Test_Single_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Chain", Test_Middleware_Chain'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Wrapping", Test_Middleware_Wrapping'Access));
      S.Add_Test (Caller.Create ("Test_Global_Middleware", Test_Global_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Error", Test_Middleware_Error'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Raise_Before_Next", Test_Middleware_Raise_Before_Next'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_After_Next_Handler_Ok", Test_Middleware_Raise_After_Next_Handler_Ok'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_After_Next_Handler_Error", Test_Middleware_Raise_After_Next_Handler_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_After_Next_Handler_Exit_Code",
            Test_Middleware_Raise_After_Next_Handler_Exit_Code'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Discards_Own_Effects_Before_Next",
            Test_Middleware_Raise_Discards_Own_Effects_Before_Next'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Discards_Own_Effects_After_Next",
            Test_Middleware_Raise_Discards_Own_Effects_After_Next'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Report_Then_Raise", Test_Middleware_Report_Then_Raise'Access));
      S.Add_Test
        (Caller.Create ("Test_Middleware_Raise_Stops_Rest_Of_Chain", Test_Middleware_Raise_Stops_Rest_Of_Chain'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Raise_Pre_Stage", Test_Middleware_Raise_Pre_Stage'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Raise_Runs_Post_Hook", Test_Middleware_Raise_Runs_Post_Hook'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Before_Handler_Runs_Post_Hook",
            Test_Middleware_Raise_Before_Handler_Runs_Post_Hook'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook",
            Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Then_Post_Hook_Raises", Test_Middleware_Raise_Then_Post_Hook_Raises'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3",
            Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code",
            Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook", Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Pre_Stage_Error_Skips_Post_Hook", Test_Middleware_Pre_Stage_Error_Skips_Post_Hook'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Handler_Exception_Is_Callback_Error",
            Test_Middleware_Handler_Exception_Is_Callback_Error'Access));
      S.Add_Test
        (Caller.Create ("Test_Handler_Raise_After_Exit_Code_Is_3", Test_Handler_Raise_After_Exit_Code_Is_3'Access));
      S.Add_Test
        (Caller.Create ("Test_Handler_Raise_Under_Two_Middlewares", Test_Handler_Raise_Under_Two_Middlewares'Access));
      S.Add_Test
        (Caller.Create ("Test_Handler_Raise_Runs_Post_Hook_Once", Test_Handler_Raise_Runs_Post_Hook_Once'Access));
      S.Add_Test (Caller.Create ("Test_Handler_Raise_Discards_Report", Test_Handler_Raise_Discards_Report'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Handler_Raise_Post_Hook_Observes_Error", Test_Handler_Raise_Post_Hook_Observes_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Middleware_Raise_Post_Hook_Observes_Error", Test_Middleware_Raise_Post_Hook_Observes_Error'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Exit_Four_Then_Middleware_Raise_Observes_4", Test_Exit_Four_Then_Middleware_Raise_Observes_4'Access));
      S.Add_Test
        (Caller.Create ("Test_Raising_Post_Hook_Ends_Its_Point", Test_Raising_Post_Hook_Ends_Its_Point'Access));
      S.Add_Test
        (Caller.Create ("Test_Middleware_Short_Circuit_No_Next", Test_Middleware_Short_Circuit_No_Next'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Chain_Is_Per_Run", Test_Middleware_Chain_Is_Per_Run'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Priority", Test_Middleware_Priority'Access));
      S.Add_Test (Caller.Create ("Test_Middleware_Next_Called_Twice", Test_Middleware_Next_Called_Twice'Access));
      S.Add_Test
        (Caller.Create ("Test_Nested_Middleware_Chains_Independent", Test_Nested_Middleware_Chains_Independent'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Second_Next_After_Short_Circuit_Is_No_Op", Test_Second_Next_After_Short_Circuit_Is_No_Op'Access));

      --  Error propagation tests
      S.Add_Test (Caller.Create ("Test_Error_From_Handler", Test_Error_From_Handler'Access));
      S.Add_Test (Caller.Create ("Test_Error_From_Middleware", Test_Error_From_Middleware'Access));
      S.Add_Test (Caller.Create ("Test_Error_From_Post_Hook", Test_Error_From_Post_Hook'Access));

      --  Integration tests
      S.Add_Test (Caller.Create ("Test_Full_Execution_Flow", Test_Full_Execution_Flow'Access));
      S.Add_Test (Caller.Create ("Test_Execution_Phases", Test_Execution_Phases'Access));
      S.Add_Test
        (Caller.Create ("Test_Machine_Hook_Points_Hold_The_Flag", Test_Machine_Hook_Points_Hold_The_Flag'Access));

      return S;
   end Suite;

end Aclida_Execution_Tests;
