-------------------------------------------------------------------------------
--  S1 scenario driver - the middleware scenarios of aclida_execution_tests,
--  ported to the proved core through the Off driver (ADR-0042 S1, acceptance).
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with S1_Driver;
with S1_Machine;
with S1_Starter;

procedure S1_Middleware_Next is

   package D renames S1_Driver;
   package M renames S1_Machine;
   use type M.Outcome;
   use Ada.Strings.Unbounded;

   Plain : constant D.Behaviour := (others => <>);
   Plain_Script : constant D.Behaviour_Array := [others => Plain];
   No_Handler_Effect : constant D.Handler_Behaviour := (Effect => D.No_Effect, Raises => False);
   Handler_Raises : constant D.Handler_Behaviour := (Effect => D.No_Effect, Raises => True);
   Handler_Nonzero : constant D.Handler_Behaviour := (Effect => D.Set_Nonzero, Raises => False);
   Handler_Error : constant D.Handler_Behaviour := (Effect => D.Set_Error, Raises => False);

   --  Shapes of one middleware: each is a Behaviour of the scripted kind.
   Raise_Before : constant D.Behaviour := (Next_Calls => 0, Raise_At => D.Raise_Before_Next, others => <>);
   Raise_After : constant D.Behaviour := (Raise_At => D.Raise_After_Next, others => <>);
   Two_Next : constant D.Behaviour := (Next_Calls => 2, others => <>);
   No_Next : constant D.Behaviour := (Next_Calls => 0, others => <>);
   Error_Only : constant D.Behaviour := (Effect_Before => D.Set_Error, Next_Calls => 0, others => <>);
   Error_Then_Next : constant D.Behaviour := (Effect_Before => D.Set_Error, others => <>);
   Both_Then_Raise_Before : constant D.Behaviour :=
     (Effect_Before => D.Set_Both, Next_Calls => 0, Raise_At => D.Raise_Before_Next, others => <>);
   Error_After_Raise_After : constant D.Behaviour :=
     (Effect_After => D.Set_Error, Raise_At => D.Raise_After_Next, others => <>);
   Report_Raise_Before : constant D.Behaviour :=
     (Effect_Before => D.Set_Error, Next_Calls => 0, Raise_At => D.Raise_Before_Next, others => <>);
   Error_Then_Raise_After : constant D.Behaviour :=
     (Effect_Before => D.Set_Error, Raise_At => D.Raise_After_Next, others => <>);

   type Case_Row is record
      Name        : Unbounded_String;
      Count       : Natural;
      Script      : D.Behaviour_Array;
      Handler     : D.Handler_Behaviour;
      Has_Handler : Boolean;
      Hook        : M.Hook_Result;
      Pre_Stage   : Boolean;
      Save_Token  : Boolean;
      Escape      : Boolean;
      Nested      : Boolean;
      Twice       : Boolean;
      Expect      : M.Outcome;
      Trace       : Unbounded_String;
      Hook_Runs   : Natural;
      Stale       : Natural;
   end record;

   function Row
     (Name       : String;
      Count      : Natural;
      Expect     : M.Outcome;
      Trace      : String;
      Script     : D.Behaviour_Array := Plain_Script;
      Handler    : D.Handler_Behaviour := No_Handler_Effect;
      Hook       : M.Hook_Result := M.Hook_Ok;
      Hook_Runs  : Natural := 1;
      Pre_Stage  : Boolean := False;
      Save_Token : Boolean := False;
      Escape     : Boolean := False;
      Nested     : Boolean := False;
      Twice      : Boolean := False;
      Stale      : Natural := 0)
      return Case_Row
   is (Name        => To_Unbounded_String (Name),
       Count       => Count,
       Script      => Script,
       Handler     => Handler,
       Has_Handler => True,
       Hook        => Hook,
       Pre_Stage   => Pre_Stage,
       Save_Token  => Save_Token,
       Escape      => Escape,
       Nested      => Nested,
       Twice       => Twice,
       Expect      => Expect,
       Trace       => To_Unbounded_String (Trace),
       Hook_Runs   => Hook_Runs,
       Stale       => Stale);

   Cases : constant array (Positive range <>) of Case_Row :=
     [--  Test_Single_Middleware
      Row ("Test_Single_Middleware", 1, M.Clean, "E1 H HR R1 P"),
      --  Test_Middleware_Chain
      Row ("Test_Middleware_Chain", 2, M.Clean, "E1 E2 H HR R2 R1 P"),
      --  Test_Middleware_Wrapping (post hook present, does not read status)
      Row ("Test_Middleware_Wrapping", 1, M.Clean, "E1 H HR R1 P"),
      --  Test_Global_Middleware (the registry is not modelled: one middleware)
      Row ("Test_Global_Middleware", 1, M.Clean, "E1 H HR R1 P"),
      --  Test_Middleware_Error: error set, no Next, handler attached but not run
      Row ("Test_Middleware_Error", 1, M.Error, "E1 R1 P",
           Script => [1 => Error_Only, others => Plain]),
      --  Test_Middleware_Raise_Before_Next
      Row ("Test_Middleware_Raise_Before_Next", 1, M.Callback_Error, "E1 X1 P",
           Script => [1 => Raise_Before, others => Plain]),
      --  Test_Middleware_Raise_After_Next_Handler_Ok
      Row ("Test_Middleware_Raise_After_Next_Handler_Ok", 1, M.Callback_Error, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain]),
      --  Test_Middleware_Raise_After_Next_Handler_Error: handler error kept (message text not modelled)
      Row ("Test_Middleware_Raise_After_Next_Handler_Error", 1, M.Error, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Handler => Handler_Error),
      --  Test_Middleware_Raise_After_Next_Handler_Exit_Code: handler exit 4 kept
      Row ("Test_Middleware_Raise_After_Next_Handler_Exit_Code", 1, M.Nonzero_Exit, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Handler => Handler_Nonzero),
      --  Test_Middleware_Raise_Discards_Own_Effects_Before_Next
      Row ("Test_Middleware_Raise_Discards_Own_Effects_Before_Next", 1, M.Callback_Error, "E1 X1 P",
           Script => [1 => Both_Then_Raise_Before, others => Plain]),
      --  Test_Middleware_Raise_Discards_Own_Effects_After_Next
      Row ("Test_Middleware_Raise_Discards_Own_Effects_After_Next", 1, M.Callback_Error, "E1 H HR X1 P",
           Script => [1 => Error_After_Raise_After, others => Plain]),
      --  Test_Middleware_Report_Then_Raise (diagnostic count not modelled: an error effect)
      Row ("Test_Middleware_Report_Then_Raise", 1, M.Callback_Error, "E1 X1 P",
           Script => [1 => Report_Raise_Before, others => Plain]),
      --  Test_Middleware_Raise_Stops_Rest_Of_Chain: mw2 raises, mw3 never entered
      Row ("Test_Middleware_Raise_Stops_Rest_Of_Chain", 2, M.Callback_Error, "E1 E2 X2 R1 P",
           Script => [1 => Plain, 2 => Raise_Before, others => Plain]),
      --  Test_Middleware_Raise_Pre_Stage: pre-prerequisite stage, hook skipped
      Row ("Test_Middleware_Raise_Pre_Stage", 1, M.Callback_Error, "E1 X1",
           Script => [1 => Raise_Before, others => Plain], Pre_Stage => True, Hook_Runs => 0),
      --  Test_Middleware_Raise_Runs_Post_Hook
      Row ("Test_Middleware_Raise_Runs_Post_Hook", 1, M.Callback_Error, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain]),
      --  Test_Middleware_Raise_Before_Handler_Runs_Post_Hook
      Row ("Test_Middleware_Raise_Before_Handler_Runs_Post_Hook", 1, M.Callback_Error, "E1 X1 P",
           Script => [1 => Raise_Before, others => Plain]),
      --  Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook
      Row ("Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook", 1, M.Nonzero_Exit, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Handler => Handler_Nonzero),
      --  Test_Middleware_Raise_Then_Post_Hook_Raises: the status is kept
      Row ("Test_Middleware_Raise_Then_Post_Hook_Raises", 1, M.Callback_Error, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Hook => M.Hook_Raised),
      --  Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3 (hook registry not modelled)
      Row ("Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3", 1, M.Callback_Error, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Hook => M.Hook_Rejected),
      --  Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code
      Row ("Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code", 1, M.Nonzero_Exit, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Handler => Handler_Nonzero, Hook => M.Hook_Rejected),
      --  Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook
      Row ("Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook", 1, M.Callback_Error, "E1 X1",
           Script => [1 => Raise_Before, others => Plain], Pre_Stage => True, Hook_Runs => 0),
      --  Test_Middleware_Pre_Stage_Error_Skips_Post_Hook
      Row ("Test_Middleware_Pre_Stage_Error_Skips_Post_Hook", 1, M.Error, "E1 R1",
           Script => [1 => Error_Only, others => Plain], Pre_Stage => True, Hook_Runs => 0),
      --  Test_Middleware_Handler_Exception_Is_Callback_Error
      Row ("Test_Middleware_Handler_Exception_Is_Callback_Error", 1, M.Callback_Error, "E1 H HX R1 P",
           Handler => Handler_Raises),
      --  Test_Handler_Raise_Under_Two_Middlewares
      Row ("Test_Handler_Raise_Under_Two_Middlewares", 2, M.Callback_Error, "E1 E2 H HX R2 R1 P",
           Handler => Handler_Raises),
      --  Test_Middleware_Short_Circuit_No_Next: handler never runs
      Row ("Test_Middleware_Short_Circuit_No_Next", 2, M.Clean, "E1 E2 R2 R1 P",
           Script => [2 => No_Next, others => Plain]),
      --  Test_Middleware_Chain_Is_Per_Run: run 1 raises, run 2 is not affected
      Row ("Test_Middleware_Chain_Is_Per_Run (run 1)", 1, M.Callback_Error, "E1 X1 P",
           Script => [1 => Raise_Before, others => Plain]),
      Row ("Test_Middleware_Chain_Is_Per_Run (run 2)", 1, M.Clean, "E1 H HR R1 P"),
      --  Test_Middleware_Priority (dispatch order = registration order; the
      --  priority sort is the registry's job, not modelled)
      Row ("Test_Middleware_Priority", 2, M.Clean, "E1 E2 H HR R2 R1 P"),
      --  Test_Middleware_Next_Called_Twice: the second Next is a no-op
      Row ("Test_Middleware_Next_Called_Twice", 1, M.Clean, "E1 H HR R1 P",
           Script => [1 => Two_Next, others => Plain]),
      --  Test_Nested_Middleware_Chains_Independent: middleware 1 runs a whole
      --  inner stage (its own Run_Record) before its Next
      Row ("Test_Nested_Middleware_Chains_Independent", 2, M.Clean, "E1 E2 H HR R2 R1 P", Nested => True),
      --  Test_Second_Next_After_Short_Circuit_Is_No_Op
      Row ("Test_Second_Next_After_Short_Circuit_Is_No_Op", 2, M.Clean, "E1 E2 R2 R1 P",
           Script => [1 => Two_Next, 2 => No_Next, others => Plain]),
      --  Test_Error_From_Middleware: the error set, the handler still runs
      Row ("Test_Error_From_Middleware", 1, M.Error, "E1 H HR R1 P",
           Script => [1 => Error_Then_Next, others => Plain]),
      --  Test_Exit_Four_Then_Middleware_Raise_Observes_4
      Row ("Test_Exit_Four_Then_Middleware_Raise_Observes_4", 1, M.Nonzero_Exit, "E1 H HR X1 P",
           Script => [1 => Raise_After, others => Plain], Handler => Handler_Nonzero),
      --  Test_Middleware_Raise_Post_Hook_Observes_Error (message text not modelled)
      Row ("Test_Middleware_Raise_Post_Hook_Observes_Error", 1, M.Error, "E1 H HR X1 P",
           Script => [1 => Error_Then_Raise_After, others => Plain]),
      --  New: an escaped continuation (saved by middleware 1, used after its
      --  frame returned) is rejected; the trace and the status do not move
      Row ("NEW Escaped_Continuation_Is_Rejected", 1, M.Clean, "E1 H HR R1 P",
           Save_Token => True, Escape => True, Stale => 1)];

   Failures : Natural := 0;

   function Trimmed (Text : Unbounded_String) return String
   is (Ada.Strings.Fixed.Trim (To_String (Text), Ada.Strings.Left));

   procedure Check (Item : Case_Row) is
      Input  : D.Stage_Input :=
        (Count       => Item.Count,
         Has_Handler => Item.Has_Handler,
         Mws         => [others => D.Scripted'Access],
         Script      => Item.Script,
         Handler     => Item.Handler,
         Hook        => Item.Hook,
         Pre_Stage   => Item.Pre_Stage,
         Save_Token  => Item.Save_Token,
         Escape      => Item.Escape);
      Result : D.Stage_Result;
      Runs   : constant Natural := (if Item.Twice then 2 else 1);
      Ok     : Boolean := True;
      Detail : Unbounded_String;

      procedure Note (Text : String) is
      begin
         Append (Detail, " " & Text);
         Ok := False;
      end Note;
   begin
      if Item.Nested then
         Input.Mws (1) := S1_Starter.Starter'Access;
      end if;

      for Run in 1 .. Runs loop
         D.Execute_Stage (Input, Result);

         if Result.Status /= Item.Expect then
            Note ("status=" & M.Outcome'Image (Result.Status) & " expected " & M.Outcome'Image (Item.Expect));
         end if;
         if Trimmed (Result.Trace) /= To_String (Item.Trace) then
            Note ("trace=[" & Trimmed (Result.Trace) & "] expected [" & To_String (Item.Trace) & "]");
         end if;
         if Result.Hook_Runs /= Item.Hook_Runs then
            Note ("hook_runs=" & Natural'Image (Result.Hook_Runs) & " expected" & Natural'Image (Item.Hook_Runs));
         end if;
         if Result.Stale /= Item.Stale then
            Note ("stale=" & Natural'Image (Result.Stale) & " expected" & Natural'Image (Item.Stale));
         end if;
         if Result.Hook_Saw /= Result.Status then
            Note ("hook saw " & M.Outcome'Image (Result.Hook_Saw) & ", final " & M.Outcome'Image (Result.Status));
         end if;
      end loop;

      if Item.Nested and then Trimmed (S1_Starter.Inner_Result.Trace) /= S1_Starter.Inner_Trace_Expected then
         Note ("inner trace=[" & Trimmed (S1_Starter.Inner_Result.Trace) & "]");
      end if;

      if Ok then
         Ada.Text_IO.Put_Line
           ("PASS  " & To_String (Item.Name) & "  status=" & M.Outcome'Image (Result.Status)
            & "  trace=[" & Trimmed (Result.Trace) & "]");
      else
         Failures := Failures + 1;
         Ada.Text_IO.Put_Line ("FAIL  " & To_String (Item.Name) & ":" & To_String (Detail));
      end if;
   end Check;

begin
   Ada.Text_IO.Put_Line ("S1 scenario driver: ported middleware scenarios on the proved core");
   for Item of Cases loop
      Check (Item);
   end loop;

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line
     ("Scenarios:" & Natural'Image (Cases'Length) & ", failed:" & Natural'Image (Failures));
   Ada.Text_IO.Put_Line ("Partly modelled (see the study, section 'Scenario results'):");
   Ada.Text_IO.Put_Line
     ("  message text (2 tests), diagnostics count (1), hook registry (2),"
      & " engine registry and priority sort (2), nested Execute_Command (1),"
      & " pre-stage hook skip (3, in the driver not the core)");

   if Failures /= 0 then
      Ada.Command_Line.Set_Exit_Status (1);
   end if;
end S1_Middleware_Next;
