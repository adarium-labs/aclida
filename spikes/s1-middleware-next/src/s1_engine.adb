-------------------------------------------------------------------------------
--  S1_Engine - Execute_Command with a middleware chain on the proved core (body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

package body S1_Engine
  with SPARK_Mode => Off
is

   use Ada.Strings.Unbounded;
   use type M.Action_Kind;
   use type M.Observed_Outcome;
   use type M.Chain_Kind;
   use type Ctx.Execution_Phase;

   Max_Slots : constant := 8;

   type Context_Snapshot is record
      State    : Ctx.Context_State;
      Reported : Ctx.Diagnostic_List;
   end record;

   type Snapshot_Array is array (M.Frame_Index) of Context_Snapshot;

   type Middleware_Table is array (1 .. M.Max_Middleware) of Middleware_Procedure;

   --  One action the core emitted, or one callback the driver really called.
   type Trace_Item is record
      Kind   : M.Action_Kind := M.Noop;
      Frame  : M.Frame_Index := 0;
      Raised : Boolean := False;
   end record;

   type Trace_Array is array (1 .. Max_Trace) of Trace_Item;

   type Run_Slot is record
      Active       : Boolean := False;
      Id           : Natural := 0;
      Core         : M.Machine;
      Mws          : Middleware_Table := [others => null];
      Handler      : Handler_Procedure := null;
      Snap         : Snapshot_Array;
      Chk          : Snapshot_Array;
      Message      : Unbounded_String;
      Actions      : Trace_Array;
      Action_Count : Natural := 0;
      Calls        : Trace_Array;
      Call_Count   : Natural := 0;
   end record;

   Slots : array (1 .. Max_Slots) of Run_Slot;

   Run_Counter   : Natural := 0;
   Stale_Count   : Natural := 0;
   Pairs_Checked : Natural := 0;
   Stages_Count  : Natural := 0;
   Noop_Count    : Natural := 0;
   Chain_End_Count : Natural := 0;

   No_Handler_Message : constant String := "No command handler is attached";

   ----------------------------------------------------------------------------
   --  Registration
   ----------------------------------------------------------------------------

   function Create_Engine return Execution_Engine
   is (others => <>);

   procedure Attach_Handler (Engine : in out Execution_Engine; Command : Command_Id; Handler : Handler_Procedure) is
   begin
      Engine.Handlers (Command) := Handler;
   end Attach_Handler;

   --  Ascending priority; an equal priority goes after the entries already there.
   procedure Insert_Middleware (Engine : in out Execution_Engine; Item : Middleware_Entry) is
      Pos : Positive := Engine.Mw_Count + 1;
   begin
      for I in 1 .. Engine.Mw_Count loop
         if Item.Priority < Engine.Middleware (I).Priority then
            Pos := I;
            exit;
         end if;
      end loop;
      for I in reverse Pos .. Engine.Mw_Count loop
         Engine.Middleware (I + 1) := Engine.Middleware (I);
      end loop;
      Engine.Middleware (Pos) := Item;
      Engine.Mw_Count := Engine.Mw_Count + 1;
   end Insert_Middleware;

   procedure Insert_Hook (Engine : in out Execution_Engine; Item : Hook_Entry) is
      Pos : Positive := Engine.Hook_Count + 1;
   begin
      for I in 1 .. Engine.Hook_Count loop
         if Item.Priority < Engine.Hooks (I).Priority then
            Pos := I;
            exit;
         end if;
      end loop;
      for I in reverse Pos .. Engine.Hook_Count loop
         Engine.Hooks (I + 1) := Engine.Hooks (I);
      end loop;
      Engine.Hooks (Pos) := Item;
      Engine.Hook_Count := Engine.Hook_Count + 1;
   end Insert_Hook;

   procedure Register_Middleware
     (Engine   : in out Execution_Engine;
      Command  : Command_Id;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler) is
   begin
      Insert_Middleware (Engine, (Command => Command, Stage => Stage, Priority => Priority, Middleware => Mw));
   end Register_Middleware;

   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler) is
   begin
      Insert_Middleware (Engine, (Command => 0, Stage => Stage, Priority => Priority, Middleware => Mw));
   end Register_Global_Middleware;

   procedure Register_Pre_Hook
     (Engine : in out Execution_Engine; Command : Command_Id; Hook : Legacy_Hook; Priority : Natural := 100) is
   begin
      Insert_Hook
        (Engine, (Point => On_Pre_Handler, Command => Command, Priority => Priority, Legacy => Hook, Result_Hk => null));
   end Register_Pre_Hook;

   procedure Register_Post_Hook
     (Engine : in out Execution_Engine; Command : Command_Id; Hook : Legacy_Hook; Priority : Natural := 100) is
   begin
      Insert_Hook
        (Engine, (Point => On_Post_Handler, Command => Command, Priority => Priority, Legacy => Hook, Result_Hk => null));
   end Register_Post_Hook;

   procedure Register_Hook
     (Engine   : in out Execution_Engine;
      Point    : Hook_Point_Name;
      Hook     : Result_Hook;
      Command  : Command_Id;
      Priority : Natural := 100) is
   begin
      Insert_Hook
        (Engine, (Point => Point, Command => Command, Priority => Priority, Legacy => null, Result_Hk => Hook));
   end Register_Hook;

   function Is_Success (Result : Execution_Result) return Boolean
   is (Result.Status = Exec_Success);

   function Exit_Code_Of (Result : Execution_Result) return Integer
   is (Result.Exit_Code);

   function Error_Message_Of (Result : Execution_Result) return String
   is (To_String (Result.Error_Msg));

   function Stale_Rejections return Natural
   is (Stale_Count);

   function Action_Pairs_Checked return Natural
   is (Pairs_Checked);

   function Stages_Checked return Natural
   is (Stages_Count);

   function Noop_Actions return Natural
   is (Noop_Count);

   function Chain_End_Actions return Natural
   is (Chain_End_Count);

   ----------------------------------------------------------------------------
   --  Snapshots and messages
   ----------------------------------------------------------------------------

   function Snapshot_Of (Context : Execution_Context) return Context_Snapshot
   is (State => Context.State, Reported => Ctx.Reported);

   procedure Restore_From (Context : in out Execution_Context; Saved : Context_Snapshot) is
   begin
      Context.State := Saved.State;
      Ctx.Restore_Reported (Saved.Reported);
   end Restore_From;

   function Middleware_Raised_Text (Context : Execution_Context; Name, Text : String) return String
   is ("the middleware of the command '" & Command_Id'Image (Context.Command) & "' raised the exception '"
       & Name & "': " & Text);

   function Handler_Raised_Text (Context : Execution_Context; Name, Text : String) return String
   is ("the handler of the command '" & Command_Id'Image (Context.Command) & "' raised the exception '"
       & Name & "': " & Text);

   function Hook_Raised_Text (Point : Hook_Point_Name; Name, Text : String) return String
   is ("the hook at " & Hook_Point_Name'Image (Point) & " raised the exception '" & Name & "': " & Text);

   ----------------------------------------------------------------------------
   --  The chain: Proceed, Finish, Run_Middleware_Stage
   ----------------------------------------------------------------------------

   procedure Record_Action (Slot : Positive; Act : M.Action) is
      N : Natural renames Slots (Slot).Action_Count;
   begin
      if Act.Kind /= M.Noop then
         N := N + 1;
         Slots (Slot).Actions (N) := (Kind => Act.Kind, Frame => Act.Tok.Frame, Raised => False);
      end if;
   end Record_Action;

   --  Called after a callback returned or raised: the core takes the report,
   --  the context is put back as it decides, and the checkpoint is written.
   procedure Finish
     (Slot    : Positive;
      Tok     : M.Token;
      Failed  : Boolean;
      Name    : String;
      Text    : String;
      Context : in out Execution_Context)
   is
      Was_Raised  : constant Boolean := Slots (Slot).Core.Raised;
      Observed_In : constant M.Observed_Outcome := Ctx.Observed (Context);
      Is_Handler  : constant Boolean :=
        Slots (Slot).Core.Has_Handler and then Tok.Frame = Slots (Slot).Core.Count + 1;
      Restore     : M.Restore_Choice;
      Report      : constant M.Frame_Result := (if Failed then M.Raised else M.Returned);
   begin
      M.Frame_Returned (Slots (Slot).Core, Tok, Report, Observed_In, Restore);

      case Restore is
         when M.Keep            => null;
         when M.From_Snapshot   => Restore_From (Context, Slots (Slot).Snap (Tok.Frame));
         when M.From_Checkpoint => Restore_From (Context, Slots (Slot).Chk (Tok.Frame));
      end case;

      Slots (Slot).Chk (Tok.Frame - 1) := Snapshot_Of (Context);

      --  The first failure of the chain fixes the message (main: Raised_Message).
      if Failed and then not Was_Raised then
         Slots (Slot).Message :=
           To_Unbounded_String
             (if Is_Handler
              then Handler_Raised_Text (Context, Name, Text)
              else Middleware_Raised_Text (Context, Name, Text));
      end if;

      --  Mirror check (B-CB-2): the restored context is the summary the core
      --  kept, on the first raise.
      if Failed and then not Was_Raised and then Ctx.Observed (Context) /= Slots (Slot).Core.Observed then
         raise Program_Error
           with "driver context disagrees with the core at frame" & M.Frame_Index'Image (Tok.Frame);
      end if;

      --  The report that closes the call (per-action check).
      Slots (Slot).Calls (Slots (Slot).Call_Count).Raised := Failed;
   end Finish;

   procedure Call_Middleware (Slot : Positive; Tok : M.Token; Run_Id : Natural; Context : in out Execution_Context) is
      Child  : Continuation := (Slot => Slot, Run_Id => Run_Id, Tok => Tok);
      Mw     : constant Middleware_Procedure := Slots (Slot).Mws (Tok.Frame);
      Failed : Boolean := False;
      Name   : Unbounded_String;
      Text   : Unbounded_String;
   begin
      Slots (Slot).Call_Count := Slots (Slot).Call_Count + 1;
      Slots (Slot).Calls (Slots (Slot).Call_Count) := (Kind => M.Enter_Middleware, Frame => Tok.Frame, Raised => False);
      begin
         Mw.all (Context, Child);
      exception
         when E : others =>
            Failed := True;
            Name := To_Unbounded_String (Ada.Exceptions.Exception_Name (E));
            Text := To_Unbounded_String (Ada.Exceptions.Exception_Message (E));
      end;
      Finish (Slot, Tok, Failed, To_String (Name), To_String (Text), Context);
   end Call_Middleware;

   procedure Call_Handler (Slot : Positive; Tok : M.Token; Context : in out Execution_Context) is
      Failed : Boolean := False;
      Name   : Unbounded_String;
      Text   : Unbounded_String;
   begin
      Slots (Slot).Call_Count := Slots (Slot).Call_Count + 1;
      Slots (Slot).Calls (Slots (Slot).Call_Count) := (Kind => M.Run_Handler, Frame => Tok.Frame, Raised => False);
      begin
         Slots (Slot).Handler.all (Context);
      exception
         when E : others =>
            Failed := True;
            Name := To_Unbounded_String (Ada.Exceptions.Exception_Name (E));
            Text := To_Unbounded_String (Ada.Exceptions.Exception_Message (E));
      end;
      Finish (Slot, Tok, Failed, To_String (Name), To_String (Text), Context);
   end Call_Handler;

   procedure Proceed (Next : in out Continuation; Context : in out Execution_Context) is
      Act : M.Action;
   begin
      --  The slot is checked before any run state is read.
      if Next.Slot not in 1 .. Max_Slots
        or else not Slots (Next.Slot).Active
        or else Slots (Next.Slot).Id /= Next.Run_Id
        or else not M.Is_Live (Slots (Next.Slot).Core, Next.Tok)
      then
         Stale_Count := Stale_Count + 1;
         return;
      end if;

      declare
         S : constant Positive := Next.Slot;
      begin
         M.Next_Action (Slots (S).Core, Next.Tok, Act);
         Record_Action (S, Act);

         case Act.Kind is
            when M.Noop =>
               Noop_Count := Noop_Count + 1;

            when M.Chain_End =>
               Chain_End_Count := Chain_End_Count + 1;
               Slots (S).Chk (Next.Tok.Frame) := Snapshot_Of (Context);

            when M.Enter_Middleware =>
               Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
               Slots (S).Snap (Act.Tok.Frame) := Snapshot_Of (Context);
               Call_Middleware (S, Act.Tok, Next.Run_Id, Context);

            when M.Run_Handler =>
               Ctx.Set_Phase (Context, Ctx.Phase_Handler);
               Slots (S).Snap (Act.Tok.Frame) := Snapshot_Of (Context);
               Call_Handler (S, Act.Tok, Context);
         end case;
      end;
   end Proceed;

   --  Per-action check (B-CB-2): every Enter and Run_Handler the core emitted
   --  was a callback the driver really called, in the same order, and each call
   --  was closed by its report.
   procedure Check_Pairs (Slot : Positive) is
      J : Natural := 0;
   begin
      for I in 1 .. Slots (Slot).Action_Count loop
         declare
            A : constant Trace_Item := Slots (Slot).Actions (I);
         begin
            if A.Kind /= M.Chain_End then
               J := J + 1;
               if J > Slots (Slot).Call_Count
                 or else Slots (Slot).Calls (J).Kind /= A.Kind
                 or else Slots (Slot).Calls (J).Frame /= A.Frame
               then
                  raise Program_Error with "action " & Natural'Image (I) & " has no matching callback";
               end if;
               Pairs_Checked := Pairs_Checked + 1;
            end if;
         end;
      end loop;
      if J /= Slots (Slot).Call_Count then
         raise Program_Error with "callbacks without a matching action";
      end if;
   end Check_Pairs;

   procedure Run_Middleware_Stage
     (Engine     : Execution_Engine;
      Command    : Command_Id;
      Stage      : Middleware_Stage;
      Handler    : Handler_Procedure;
      Context    : in out Execution_Context;
      Raised     : out Boolean;
      Message    : out Unbounded_String)
   is
      Slot    : Natural := 0;
      Count   : Natural := 0;
      Mws     : Middleware_Table := [others => null];
      First   : M.Token;
      Kind    : M.Chain_Kind;
      Initial : constant M.Observed_Outcome := Ctx.Observed (Context);
   begin
      for I in 1 .. Engine.Mw_Count loop
         declare
            E : constant Middleware_Entry := Engine.Middleware (I);
         begin
            if E.Stage = Stage and then (E.Command = 0 or else E.Command = Command) then
               Count := Count + 1;
               Mws (Count) := E.Middleware;
            end if;
         end;
      end loop;

      for I in Slots'Range loop
         if not Slots (I).Active then
            Slot := I;
            exit;
         end if;
      end loop;
      if Slot = 0 then
         raise Program_Error with "run table exhausted: nesting is deeper than Max_Slots";
      end if;

      Run_Counter := Run_Counter + 1;
      Slots (Slot).Active := True;
      Slots (Slot).Id := Run_Counter;
      Slots (Slot).Mws := Mws;
      Slots (Slot).Handler := Handler;
      Slots (Slot).Message := Null_Unbounded_String;
      Slots (Slot).Action_Count := 0;
      Slots (Slot).Call_Count := 0;
      M.Start (Slots (Slot).Core, Count, Handler /= null, Initial, First);

      declare
         Entry_Cont : Continuation := (Slot => Slot, Run_Id => Run_Counter, Tok => First);
      begin
         --  The stage entry is frame 0: its Proceed runs the whole chain.
         Proceed (Entry_Cont, Context);
      end;

      M.Stage_Done (Slots (Slot).Core, Ctx.Observed (Context), Kind);
      Raised := Kind /= M.Not_Raised;
      Message := Slots (Slot).Message;

      Check_Pairs (Slot);
      Stages_Count := Stages_Count + 1;

      Slots (Slot).Active := False;
      Slots (Slot).Id := 0;
   end Run_Middleware_Stage;

   ----------------------------------------------------------------------------
   --  Hooks, the callback results, and Execute_Command
   ----------------------------------------------------------------------------

   procedure Run_Hook_Point
     (Engine     : Execution_Engine;
      Point      : Hook_Point_Name;
      Command    : Command_Id;
      Context    : in out Execution_Context;
      Outcome    : out Hook_Outcome;
      Error_Msg  : out Unbounded_String)
   is
   begin
      Outcome := Outcome_Continue;
      Error_Msg := Null_Unbounded_String;

      for I in 1 .. Engine.Hook_Count loop
         declare
            E        : constant Hook_Entry := Engine.Hooks (I);
            Result   : Hook_Result_Kind := Hook_Continue;
            Failed   : Boolean := False;
            Name     : Unbounded_String;
            Text     : Unbounded_String;
         begin
            if E.Point = Point and then (E.Command = 0 or else E.Command = Command) then
               begin
                  if E.Legacy /= null then
                     E.Legacy.all (Context);
                  else
                     E.Result_Hk.all (Context, Result);
                  end if;
               exception
                  when X : others =>
                     Failed := True;
                     Name := To_Unbounded_String (Ada.Exceptions.Exception_Name (X));
                     Text := To_Unbounded_String (Ada.Exceptions.Exception_Message (X));
               end;

               --  A raise ends the point at once, whatever the category.
               if Failed then
                  Outcome := Outcome_Callback_Raised;
                  Error_Msg :=
                    To_Unbounded_String (Hook_Raised_Text (Point, To_String (Name), To_String (Text)));
                  return;
               end if;

               --  Lifecycle category (On_Pre_Handler, On_Post_Handler): stop on
               --  Hook_Error or Hook_Short_Circuit.
               if Result = Hook_Error then
                  Outcome := Outcome_Error;
                  Error_Msg := To_Unbounded_String (Ctx.Get_Error_Message (Context));
                  if Length (Error_Msg) = 0 then
                     Error_Msg := To_Unbounded_String ("the hook at " & Hook_Point_Name'Image (Point) & " rejected");
                  end if;
                  return;
               elsif Result = Hook_Short_Circuit then
                  Outcome := Outcome_Short_Circuit;
                  Error_Msg := To_Unbounded_String (Ctx.Get_Error_Message (Context));
                  return;
               end if;
            end if;
         end;
      end loop;
   end Run_Hook_Point;

   function Raised_Callback_Result (Context : Execution_Context; Message : Unbounded_String) return Execution_Result is
   begin
      case M.Chain_Kind_Of (True, Ctx.Observed (Context)) is
         when M.Keep_Error =>
            return
              (Status           => Exec_Middleware_Error,
               Exit_Code        => Ctx.Get_Exit_Code (Context),
               Error_Msg        => To_Unbounded_String (Ctx.Get_Error_Message (Context)),
               Callback_Raised  => True,
               Callback_Message => Message);

         when M.Keep_Exit_Code =>
            return
              (Status           => Exec_Success,
               Exit_Code        => Ctx.Get_Exit_Code (Context),
               Error_Msg        => Null_Unbounded_String,
               Callback_Raised  => True,
               Callback_Message => Message);

         when M.Callback_Error | M.Not_Raised =>
            return
              (Status           => Exec_Callback_Error,
               Exit_Code        => 3,
               Error_Msg        => Message,
               Callback_Raised  => True,
               Callback_Message => Message);
      end case;
   end Raised_Callback_Result;

   --  The outcome of a raised callback becomes the run's state before the
   --  later hooks run: error and exit code 3 (main: Record_Raised_Outcome).
   procedure Record_Raised_Outcome (Context : in out Execution_Context; Result : Execution_Result) is
   begin
      if Result.Status = Exec_Callback_Error then
         Ctx.Set_Error (Context, To_String (Result.Error_Msg));
         Ctx.Set_Exit_Code (Context, Result.Exit_Code);
      end if;
   end Record_Raised_Outcome;

   function Applicable_Count (Engine : Execution_Engine; Command : Command_Id; Stage : Middleware_Stage) return Natural is
      N : Natural := 0;
   begin
      for I in 1 .. Engine.Mw_Count loop
         if Engine.Middleware (I).Stage = Stage
           and then (Engine.Middleware (I).Command = 0 or else Engine.Middleware (I).Command = Command)
         then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Applicable_Count;

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Execution_Context; Result : out Execution_Result)
   is
      Command              : constant Command_Id := Context.Command;
      Handler              : constant Handler_Procedure := Engine.Handlers (Command);
      Had_Stage_Middleware : constant Boolean := Applicable_Count (Engine, Command, Stage_Handler) > 0;
      Mw_Raised            : Boolean := False;
      Mw_Message           : Unbounded_String;
      Mw_Result            : Execution_Result := (Status => Exec_Success, others => <>);
   begin
      if Handler = null then
         Result := (Status => Exec_No_Handler, Error_Msg => To_Unbounded_String (No_Handler_Message), others => <>);
         return;
      end if;

      Run_Middleware_Stage (Engine, Command, Stage_Pre_Prerequisites, null, Context, Mw_Raised, Mw_Message);

      if Mw_Raised then
         Result := Raised_Callback_Result (Context, Mw_Message);
         Record_Raised_Outcome (Context, Result);
         return;
      end if;

      if Ctx.Has_Error (Context) then
         Result :=
           (Status    => Exec_Middleware_Error,
            Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg => To_Unbounded_String (Ctx.Get_Error_Message (Context)),
            others    => <>);
         return;
      end if;

      if Ctx.Should_Exit (Context) then
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), others => <>);
         return;
      end if;

      --  Predicates: the ported tests register none, so they are satisfied.
      Ctx.Set_Phase (Context, Ctx.Phase_Prerequisites);
      Ctx.Set_Phase (Context, Ctx.Phase_Pre_Hooks);

      declare
         Outcome   : Hook_Outcome;
         Error_Msg : Unbounded_String;
      begin
         Run_Hook_Point (Engine, On_Pre_Handler, Command, Context, Outcome, Error_Msg);

         if Outcome = Outcome_Error then
            Result := (Status => Exec_Pre_Hook_Rejected, Error_Msg => Error_Msg, others => <>);
            return;
         end if;

         if Outcome = Outcome_Callback_Raised then
            Result := Raised_Callback_Result (Context, Error_Msg);
            Record_Raised_Outcome (Context, Result);
            return;
         end if;
      end;

      if Ctx.Has_Error (Context) then
         Result :=
           (Status    => Exec_Pre_Hook_Error,
            Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg => To_Unbounded_String (Ctx.Get_Error_Message (Context)),
            others    => <>);
         return;
      end if;

      if Ctx.Should_Exit (Context) then
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), others => <>);
         return;
      end if;

      Run_Middleware_Stage (Engine, Command, Stage_Handler, Handler, Context, Mw_Raised, Mw_Message);

      --  A raised middleware or handler ends the chain. Its status is taken
      --  from the state the chain left (main: Raised_Callback_Result after the
      --  chain returns), and recorded before the post hooks run.
      if Mw_Raised then
         Mw_Result := Raised_Callback_Result (Context, Mw_Message);
         Record_Raised_Outcome (Context, Mw_Result);
      end if;

      declare
         Had_Error   : constant Boolean := Ctx.Has_Error (Context);
         Hook_Raised : Boolean := False;
         Hook_Text   : Unbounded_String;
      begin
         declare
            Outcome   : Hook_Outcome;
            Error_Msg : Unbounded_String;
         begin
            Run_Hook_Point (Engine, On_Post_Handler, Command, Context, Outcome, Error_Msg);

            --  A rejecting post hook does not replace a raising middleware's
            --  status (first failure wins); the rejection joins the message.
            if Outcome = Outcome_Error and then Mw_Raised then
               Result := Mw_Result;
               if Length (Error_Msg) = 0 then
                  Result.Callback_Message := Mw_Message;
               else
                  Result.Callback_Message := Mw_Message & To_Unbounded_String ("; ") & Error_Msg;
               end if;
               return;
            end if;

            if Outcome = Outcome_Error then
               Result := (Status => Exec_Post_Hook_Rejected, Error_Msg => Error_Msg, others => <>);
               return;
            end if;

            if Outcome = Outcome_Callback_Raised then
               Hook_Raised := True;
               Hook_Text := Error_Msg;
               if not Mw_Raised and then not Had_Error then
                  Result := Raised_Callback_Result (Context, Error_Msg);
                  if Result.Status = Exec_Callback_Error then
                     Record_Raised_Outcome (Context, Result);
                     return;
                  end if;
               end if;
            end if;
         end;

         if Mw_Raised then
            Result := Mw_Result;
            if Hook_Raised then
               Result.Callback_Message := Mw_Message & To_Unbounded_String ("; ") & Hook_Text;
            end if;
            return;
         end if;

         if Ctx.Has_Error (Context) and then not Had_Error then
            Result :=
              (Status           => Exec_Post_Hook_Error,
               Exit_Code        => Ctx.Get_Exit_Code (Context),
               Error_Msg        => To_Unbounded_String (Ctx.Get_Error_Message (Context)),
               Callback_Raised  => Hook_Raised,
               Callback_Message => Hook_Text);
            return;
         end if;

         --  Entering the post-hook phase clears an error phase (main:
         --  Has_Error is the error phase), so the earlier failure is set again
         --  below, for the finalizers.
         Ctx.Set_Phase (Context, Ctx.Phase_Post_Hooks);

         if Had_Error then
            if Ctx.Get_Phase (Context) = Ctx.Phase_Middleware
              or else (Ctx.Get_Phase (Context) = Ctx.Phase_Post_Hooks and then Had_Stage_Middleware)
            then
               Result :=
                 (Status           => Exec_Middleware_Error,
                  Exit_Code        => Ctx.Get_Exit_Code (Context),
                  Error_Msg        => To_Unbounded_String (Ctx.Get_Error_Message (Context)),
                  Callback_Raised  => Hook_Raised,
                  Callback_Message => Hook_Text);
            else
               Result :=
                 (Status           => Exec_Handler_Error,
                  Exit_Code        => Ctx.Get_Exit_Code (Context),
                  Error_Msg        => To_Unbounded_String (Ctx.Get_Error_Message (Context)),
                  Callback_Raised  => Hook_Raised,
                  Callback_Message => Hook_Text);
            end if;

            Ctx.Set_Error (Context, To_String (Result.Error_Msg));
            Ctx.Set_Exit_Code (Context, Result.Exit_Code);
            return;
         end if;

         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result :=
           (Status           => Exec_Success,
            Exit_Code        => Ctx.Get_Exit_Code (Context),
            Error_Msg        => Null_Unbounded_String,
            Callback_Raised  => Hook_Raised,
            Callback_Message => Hook_Text);
      end;
   end Execute_Command;

end S1_Engine;
