-------------------------------------------------------------------------------
--  Aclida_Root_Callbacks_Tests - Callbacks on legacy and new roots (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Unchecked_Deallocation;

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with Aclida.CLI.Native_Vectors;
with Aclida_Test_Terminal;

package body Aclida_Root_Callbacks_Tests is

   package RC renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package Hks renames Aclida.CLI.Hooks;
   package Term renames Aclida_Test_Terminal;

   use type RC.Exit_Code;

   --  The events a run produces, in the order they happen.
   type Event_Kind is (Pre_Handler, Main_Handler, Sub_Handler, Post_Handler, Finalize);

   type Event_Sequence is array (Positive range <>) of Event_Kind;

   Max_Events : constant := 16;

   --  The log of the events of the current run, and the number of them.
   Log        : Event_Sequence (1 .. Max_Events) := [others => Pre_Handler];
   Log_Length : Natural := 0;

   --  The exit code the finalizer observed at its last call.
   Observed_Exit : Integer := 0;

   --  The root of the new-root tests: library level and aliased (ADR-0044 § 1.5), so that the
   --  Root_Command_Access API applies to it through 'Access. Every test leaves it reclaimed.
   Callback_Root : aliased RC.Root_Command;

   --  The flag of the legacy-root test, and what its handler read from it.
   Verbose_Flag       : Args.Flag_Access := null;
   Verbose_Seen       : Boolean := False;
   Flag_Handler_Calls : Natural := 0;

   procedure Free is new Ada.Unchecked_Deallocation (RC.Root_Command'Class, RC.Root_Command_Access);
   procedure Free_Flag is new Ada.Unchecked_Deallocation (Args.Flag, Args.Flag_Access);

   --  Empties the log before a run.
   procedure Reset_Log is
   begin
      Log_Length := 0;
      Observed_Exit := 0;
   end Reset_Log;

   --  Appends one event to the log.
   procedure Log_Event (Kind : Event_Kind) is
   begin
      Log_Length := Log_Length + 1;
      Log (Log_Length) := Kind;
   end Log_Event;

   --  The pre-handler hook: records the event and lets the run continue.
   procedure Pre_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Log_Event (Pre_Handler);
      Result := Hks.Hook_Types.Hook_Continue;
   end Pre_Hook;

   --  The post-handler hook: records the event and lets the run continue.
   procedure Post_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context, Hook_Ctx);
   begin
      Log_Event (Post_Handler);
      Result := Hks.Hook_Types.Hook_Continue;
   end Post_Hook;

   --  The finalizer hook: records the event and the exit code it observes.
   procedure Finalize_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Log_Event (Finalize);
      Observed_Exit := Ctx.Get_Exit_Code (Context);
      Result := Hks.Hook_Types.Hook_Continue;
   end Finalize_Hook;

   --  The handler of the main command: records the event; it keeps exit code 0.
   procedure Main_Command_Action (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Log_Event (Main_Handler);
   end Main_Command_Action;

   --  The handler of the sub-command "serve": records the event and chooses exit code 3.
   procedure Sub_Command_Action (Context : in out Ctx.Execution_Context) is
   begin
      Log_Event (Sub_Handler);
      Ctx.Set_Exit_Code (Context, 3);
   end Sub_Command_Action;

   --  The handler of the legacy-root flag test: counts its calls and reads the captured flag.
   procedure Flag_Handler (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Flag_Handler_Calls := Flag_Handler_Calls + 1;
      Verbose_Seen := Args.Get_Flag (Verbose_Flag);
   end Flag_Handler;

   --  Registers the three hooks and the two handlers on Root. Sub_Id is the sub-command "serve" of Root.
   procedure Register_Callbacks (Root : RC.Root_Command_Access; Sub_Id : Cmd.Command_Id) is
   begin
      RC.Register_Global_Hook (Root, Hks.On_Pre_Handler, Pre_Hook'Access);
      RC.Register_Global_Hook (Root, Hks.On_Post_Handler, Post_Hook'Access);
      RC.Register_Global_Hook (Root, Hks.On_Finalize, Finalize_Hook'Access);
      RC.Set_Handler (Root, Main_Command_Action'Access);
      RC.Set_Handler (Root, Sub_Id, Sub_Command_Action'Access);
   end Register_Callbacks;

   --  Runs Root on Argv with captured output, and returns the exit code of the run.
   function Run_With (Root : RC.Root_Command_Access; Argv : Aclida.CLI.Native_Vectors.Vector) return RC.Exit_Code is
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
   begin
      return RC.Run (Root, Argv, Out_Sink, Err_Sink);
   end Run_With;

   --  True when the log holds exactly the events of Expected, in that order.
   function Log_Is (Expected : Event_Sequence) return Boolean
   is (Log_Length = Expected'Length and then Log (1 .. Log_Length) = Expected);

   --  The scenario of one root, run identically on a legacy root and on a new root: the hook counts, the order of
   --  the events and the exit codes of the main command and of the sub-command "serve" are exact.
   procedure Exercise_Root (Root : RC.Root_Command_Access) is
      Sub    : Cmd.Command := Cmd.Make_Command ("serve", "Start the server");
      Sub_Id : Cmd.Command_Id;
      Empty  : Aclida.CLI.Native_Vectors.Vector;
      Serve  : Aclida.CLI.Native_Vectors.Vector;
      Code   : RC.Exit_Code;

      Main_Sequence : constant Event_Sequence := [Pre_Handler, Main_Handler, Post_Handler, Finalize];
      Sub_Sequence  : constant Event_Sequence := [Pre_Handler, Sub_Handler, Post_Handler, Finalize];
   begin
      Aclida.CLI.Native_Vectors.Append (Serve, "serve");
      RC.Add_Subcommand (Root, Sub, Sub_Id);
      Register_Callbacks (Root, Sub_Id);

      Assert (RC.Get_Hook_Count (Root, Hks.On_Pre_Handler) = 1, "one pre-handler hook is registered");
      Assert (RC.Get_Hook_Count (Root, Hks.On_Post_Handler) = 1, "one post-handler hook is registered");
      Assert (RC.Get_Hook_Count (Root, Hks.On_Finalize) = 1, "one finalizer hook is registered");

      Reset_Log;
      Code := Run_With (Root, Empty);
      Assert (Code = RC.Exit_Success, "the main command exits with 0, got" & Code'Image);
      Assert (Log_Is (Main_Sequence), "the main command run calls each hook once, in order, and the handler once");
      Assert (Observed_Exit = 0, "the finalizer observes exit code 0 for the main command");

      Reset_Log;
      Code := Run_With (Root, Serve);
      Assert (Integer (Code) = 3, "the sub-command exits with the code its handler chose, 3, got" & Code'Image);
      Assert (Log_Is (Sub_Sequence), "the sub-command run calls each hook once, in order, and its handler once");
      Assert (Observed_Exit = 3, "the finalizer observes exit code 3 for the sub-command");
   end Exercise_Root;

   --  Legacy root: the scenario of Exercise_Root, then Destroy and a new Free.
   procedure Test_Legacy_Root_Callbacks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: hooks and handlers of a root; the umbrella hlr_1_cli_commands.10 is not cited by a test, and Destroy is
      --  llr_1_cmd_backlog.3
      --@covers none: no promoted statement states the callbacks; Destroy is llr_1_cmd_backlog.3 (K5)
      pragma Unreferenced (T);
      Legacy : RC.Root_Command_Access := RC.New_Root_Command (Name => "legacy-callbacks", Description => "Legacy");
   begin
      Exercise_Root (Legacy);
      RC.Destroy (Legacy.all);
      Free (Legacy);
   end Test_Legacy_Root_Callbacks;

   --  Ends the life of the new root if a previous test left it live, so that Initialize applies.
   procedure Ensure_Reclaimed is
   begin
      if RC.Is_Live (Callback_Root) then
         RC.Destroy (Callback_Root);
      end if;
   end Ensure_Reclaimed;

   --  New root: the scenario of Exercise_Root, after Initialize, and Destroy at the end.
   procedure Test_New_Root_Callbacks (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: hooks and handlers of a root; the umbrella hlr_1_cli_commands.10 is not cited by a test, and Destroy is
      --  llr_1_cmd_backlog.3
      --@covers none: no promoted statement states the callbacks; Destroy is llr_1_cmd_backlog.3 (K5)
      pragma Unreferenced (T);
      Main : RC.Command_Handle;
   begin
      Ensure_Reclaimed;
      RC.Initialize (Callback_Root, "callbacks", Main, "A root for the callback tests");
      Exercise_Root (Callback_Root'Access);
      RC.Destroy (Callback_Root);
      Assert (RC.Is_Reclaimed (Callback_Root), "the new root is reclaimed after Destroy");
   end Test_New_Root_Callbacks;

   --  New root: after Destroy and Initialize, the hooks of the previous life are gone and are not called; the
   --  same scenario, with the hooks registered again, runs exactly as in the first life.
   procedure Test_New_Root_Reinitialize_Replays_Nothing (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: hooks and handlers of a root; the umbrella hlr_1_cli_commands.10 is not cited by a test, and Destroy is
      --  llr_1_cmd_backlog.3
      --@covers none: no promoted statement states the callbacks; Destroy is llr_1_cmd_backlog.3 (K5)
      pragma Unreferenced (T);
      Main          : RC.Command_Handle;
      Length_Before : Natural;
      Empty         : Aclida.CLI.Native_Vectors.Vector;
      Serve         : Aclida.CLI.Native_Vectors.Vector;
      Code          : RC.Exit_Code;
   begin
      Aclida.CLI.Native_Vectors.Append (Serve, "serve");
      Ensure_Reclaimed;
      RC.Initialize (Callback_Root, "life-one", Main);
      Exercise_Root (Callback_Root'Access);
      Length_Before := Log_Length;
      Assert
        (Length_Before = 4,
         "the last run of the first life produced four events (the sub-command run), got" & Length_Before'Image);

      RC.Destroy (Callback_Root);
      Assert (RC.Total_Hook_Count (Callback_Root'Access) = 0, "Destroy leaves no hook on the root");
      Assert (Log_Length = Length_Before, "Destroy calls no hook of the previous life");

      RC.Initialize (Callback_Root, "life-two", Main);
      Assert (RC.Total_Hook_Count (Callback_Root'Access) = 0, "the new life starts with no hook");
      Assert (Log_Length = Length_Before, "Initialize calls no hook of the previous life");

      --  Before any registration, the reinitialized root runs the main command, then tries to run the sub-command
      --  "serve" of the first life: that sub-command no longer exists, so the run ends with the usage error. No
      --  hook and no handler of the previous life is called, so the log stays empty.
      Reset_Log;
      Code := Run_With (Callback_Root'Access, Empty);
      Assert (Log_Length = 0, "a run of the new life before registration calls no hook and no handler");
      Assert (Observed_Exit = 0, "no finalizer of the previous life observes the main command run");
      Assert
        (Code = RC.Exit_Success, "the new life, with no handler, exits with 0 on the main command, got" & Code'Image);

      Reset_Log;
      Code := Run_With (Callback_Root'Access, Serve);
      Assert (Log_Length = 0, "a sub-command run of the new life before registration calls no hook and no handler");
      Assert (Observed_Exit = 0, "no finalizer of the previous life observes the sub-command run");
      Assert
        (Code = RC.Exit_Usage_Error,
         "the new life, with no sub-command named serve, exits with the usage error code 2, got" & Code'Image);

      Exercise_Root (Callback_Root'Access);
      RC.Destroy (Callback_Root);
      Assert (RC.Is_Reclaimed (Callback_Root), "the second life is reclaimed after Destroy");
   end Test_New_Root_Reinitialize_Replays_Nothing;

   --  Legacy root: a handler reads the flag captured from argv, and the handler runs once per run.
   procedure Test_Legacy_Handler_Reads_Captured_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --  K3: hooks and handlers of a root; the umbrella hlr_1_cli_commands.10 is not cited by a test, and Destroy is
      --  llr_1_cmd_backlog.3
      --@covers none: no promoted statement states the callbacks; Destroy is llr_1_cmd_backlog.3 (K5)
      pragma Unreferenced (T);
      Legacy    : RC.Root_Command_Access := RC.New_Root_Command (Name => "legacy-flag", Description => "Legacy");
      Argv_Flag : Aclida.CLI.Native_Vectors.Vector;
      Argv_None : Aclida.CLI.Native_Vectors.Vector;
      Code      : RC.Exit_Code;
   begin
      Verbose_Flag := Args.New_Flag (Long_Name => "verbose", Description => "Verbose output");
      RC.Add_Flag (Legacy, Verbose_Flag);
      RC.Set_Handler (Legacy, Flag_Handler'Access);
      Flag_Handler_Calls := 0;
      Aclida.CLI.Native_Vectors.Append (Argv_Flag, "--verbose");

      Code := Run_With (Legacy, Argv_Flag);
      Assert (Code = RC.Exit_Success, "the run with the flag exits with 0, got" & Code'Image);
      Assert (Flag_Handler_Calls = 1, "the handler runs once for the run with the flag");
      Assert (Verbose_Seen, "the handler reads the flag captured from argv as set");

      Code := Run_With (Legacy, Argv_None);
      Assert (Code = RC.Exit_Success, "the run without the flag exits with 0, got" & Code'Image);
      Assert (Flag_Handler_Calls = 2, "the handler runs once for the run without the flag");
      Assert (not Verbose_Seen, "the handler reads the flag as not set");

      RC.Destroy (Legacy.all);
      Free_Flag (Verbose_Flag);
      Free (Legacy);
   end Test_Legacy_Handler_Reads_Captured_Flag;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   type Root_Callbacks_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Root_Callbacks_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Root_Callbacks_Test);

   overriding
   function Name (T : Root_Callbacks_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Callbacks on legacy and new roots (KI-051 K3)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Root_Callbacks_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Legacy_Root_Callbacks'Access, "legacy root: hooks, handlers and exit codes");
      Register_Routine (T, Test_New_Root_Callbacks'Access, "new root: hooks, handlers and exit codes");
      Register_Routine
        (T,
         Test_New_Root_Reinitialize_Replays_Nothing'Access,
         "new root: after Destroy and Initialize, no replay, and the same scenario again");
      Register_Routine
        (T,
         Test_Legacy_Handler_Reads_Captured_Flag'Access,
         "legacy root: the handler reads the flag captured from argv");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Root_Callbacks_Test));
      return Result;
   end Suite;

end Aclida_Root_Callbacks_Tests;
