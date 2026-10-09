-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Prerequisites;

package body Aclida.CLI.Execution
  with SPARK_Mode
is

   package Pre renames Aclida.CLI.Prerequisites;

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   --  I18N-LOCALIZATION (§4.6.N): the no-handler diagnostic routes through
   --  the translation seam (ADR-0027).  SPARK_Mode Off island per
   --  ADR-0003.  NOTE (single-layer consultation): Root_Command's Run path
   --  handles the Exec_No_Handler status with its own whole-line routed
   --  template and never renders this Error_Msg, so translating at the
   --  construction site cannot double-translate; standalone engine users
   --  get the seam here (identity when no callback is active).
   function No_Handler_Message return String_Type with SPARK_Mode => Off is
   begin
      return I18n_Calls.Tr (To_String_Type ("no handler is registered for the command"), "error");
   end No_Handler_Message;

   function Create_Engine return Execution_Engine is
   begin
      return
        (Handlers   => Handler_Vectors.Empty_Vector (Max_Handlers),
         Pre_Hooks  => Pre_Hook_Vectors.Empty_Vector (Max_Hooks),
         Post_Hooks => Post_Hook_Vectors.Empty_Vector (Max_Hooks),
         Middleware => Middleware_Vectors.Empty_Vector (Max_Middleware),
         Hooks      => Hks.Hook_Vectors.Empty_Vector (Hks.Max_Total_Hooks));
   end Create_Engine;

   procedure Attach_Handler (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Handler : Handler_Procedure)
   is
      Entry_Val : constant Handler_Entry := (Handler => Handler, Command_Id => Command_Id);
   begin
      for I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) loop
         declare
            Existing : constant Handler_Entry := Handler_Vectors.Element (Engine.Handlers, I);
         begin
            if Existing.Command_Id = Command_Id then
               Handler_Vectors.Replace_Element (Engine.Handlers, I, Entry_Val);
               return;
            end if;
         end;
      end loop;

      Handler_Vectors.Append (Engine.Handlers, Entry_Val);
   end Attach_Handler;

   function Has_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Boolean is
   begin
      for I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) loop
         declare
            Entry_Val : constant Handler_Entry := Handler_Vectors.Element (Engine.Handlers, I);
         begin
            if Entry_Val.Command_Id = Command_Id then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Has_Handler;

   function Get_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Handler_Procedure is
   begin
      for I in 1 .. Natural (Handler_Vectors.Length (Engine.Handlers)) loop
         declare
            Entry_Val : constant Handler_Entry := Handler_Vectors.Element (Engine.Handlers, I);
         begin
            if Entry_Val.Command_Id = Command_Id then
               return Entry_Val.Handler;
            end if;
         end;
      end loop;

      return null;
   end Get_Handler;

   procedure Register_Pre_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Pre_Run_Hook; Priority : Natural := 100)
   is
      Entry_Val : constant Pre_Hook_Entry :=
        (Hook => Hook, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority);
   begin
      Pre_Hook_Vectors.Append (Engine.Pre_Hooks, Entry_Val);
   end Register_Pre_Hook;

   procedure Register_Global_Pre_Hook (Engine : in out Execution_Engine; Hook : Pre_Run_Hook; Priority : Natural := 100)
   is
      Entry_Val : constant Pre_Hook_Entry := (Hook => Hook, Command_Id => Cmd.No_Command, Priority => Priority);
   begin
      Pre_Hook_Vectors.Append (Engine.Pre_Hooks, Entry_Val);
   end Register_Global_Pre_Hook;

   procedure Register_Post_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Post_Run_Hook; Priority : Natural := 100)
   is
      Entry_Val : constant Post_Hook_Entry :=
        (Hook => Hook, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority);
   begin
      Post_Hook_Vectors.Append (Engine.Post_Hooks, Entry_Val);
   end Register_Post_Hook;

   procedure Register_Global_Post_Hook
     (Engine : in out Execution_Engine; Hook : Post_Run_Hook; Priority : Natural := 100)
   is
      Entry_Val : constant Post_Hook_Entry := (Hook => Hook, Command_Id => Cmd.No_Command, Priority => Priority);
   begin
      Post_Hook_Vectors.Append (Engine.Post_Hooks, Entry_Val);
   end Register_Global_Post_Hook;

   procedure Register_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Hook_In_Vector (Engine.Hooks, Hook_Point, Hook, Command_Id, Priority);
   end Register_Hook;

   procedure Register_Global_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Global_Hook_In_Vector (Engine.Hooks, Hook_Point, Hook, Priority);
   end Register_Global_Hook;

   procedure Execute_Hooks_At_Point
     (Engine     : Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Aborted    : out Boolean;
      Error_Msg  : out String_Type) is
   begin
      Hks.Execute_Hooks_At_Point (Engine.Hooks, Hook_Point, Command_Id, Context, Aborted, Error_Msg);
   end Execute_Hooks_At_Point;

   procedure Register_Middleware
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Mw         : Middleware_Procedure;
      Priority   : Natural := 100;
      Stage      : Middleware_Stage := Stage_Handler)
   is
      Entry_Val : constant Middleware_Entry :=
        (Middleware => Mw, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority, Stage => Stage);
   begin
      Middleware_Vectors.Append (Engine.Middleware, Entry_Val);
   end Register_Middleware;

   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100;
      Stage    : Middleware_Stage := Stage_Handler)
   is
      Entry_Val : constant Middleware_Entry :=
        (Middleware => Mw, Command_Id => Cmd.No_Command, Priority => Priority, Stage => Stage);
   begin
      Middleware_Vectors.Append (Engine.Middleware, Entry_Val);
   end Register_Global_Middleware;

   procedure Run_Pre_Hooks
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Context : in out Ctx.Execution_Context)
   is
      Current_Priority : Natural := 0;
      Max_Priority     : Natural := 0;
   begin
      Ctx.Set_Phase (Context, Ctx.Phase_Pre_Hooks);

      for I in 1 .. Natural (Pre_Hook_Vectors.Length (Engine.Pre_Hooks)) loop
         declare
            Entry_Val : constant Pre_Hook_Entry := Pre_Hook_Vectors.Element (Engine.Pre_Hooks, I);
         begin
            if Entry_Val.Command_Id = Cmd.No_Command or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id)
            then
               if Entry_Val.Priority > Max_Priority then
                  Max_Priority := Entry_Val.Priority;
               end if;
            end if;
         end;
      end loop;

      while Current_Priority <= Max_Priority loop
         for I in 1 .. Natural (Pre_Hook_Vectors.Length (Engine.Pre_Hooks)) loop
            if Ctx.Should_Exit (Context) or else Ctx.Has_Error (Context) then
               return;
            end if;

            declare
               Entry_Val : constant Pre_Hook_Entry := Pre_Hook_Vectors.Element (Engine.Pre_Hooks, I);
            begin
               if Entry_Val.Priority = Current_Priority
                 and then (Entry_Val.Command_Id = Cmd.No_Command
                           or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
               then
                  Entry_Val.Hook (Context);
               end if;
            end;
         end loop;

         Current_Priority := Current_Priority + 1;
      end loop;
   end Run_Pre_Hooks;

   procedure Run_Post_Hooks
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Context : in out Ctx.Execution_Context)
   is
      Current_Priority : Natural := 0;
      Max_Priority     : Natural := 0;
   begin
      Ctx.Set_Phase (Context, Ctx.Phase_Post_Hooks);

      for I in 1 .. Natural (Post_Hook_Vectors.Length (Engine.Post_Hooks)) loop
         declare
            Entry_Val : constant Post_Hook_Entry := Post_Hook_Vectors.Element (Engine.Post_Hooks, I);
         begin
            if Entry_Val.Command_Id = Cmd.No_Command or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id)
            then
               if Entry_Val.Priority > Max_Priority then
                  Max_Priority := Entry_Val.Priority;
               end if;
            end if;
         end;
      end loop;

      while Current_Priority <= Max_Priority loop
         for I in 1 .. Natural (Post_Hook_Vectors.Length (Engine.Post_Hooks)) loop
            declare
               Entry_Val : constant Post_Hook_Entry := Post_Hook_Vectors.Element (Engine.Post_Hooks, I);
            begin
               if Entry_Val.Priority = Current_Priority
                 and then (Entry_Val.Command_Id = Cmd.No_Command
                           or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
               then
                  Entry_Val.Hook (Context);
               end if;
            end;
         end loop;

         Current_Priority := Current_Priority + 1;
      end loop;
   end Run_Post_Hooks;

   --  One continuation flag per active middleware invocation (index 0 is the
   --  stage entry point): the continuation a middleware received is consumed
   --  by its first Next call, so a second call from the same invocation is a
   --  no-op even when a downstream middleware short-circuits and the handler
   --  is never reached (RRD3-F3, A15).
   type Continuation_Flags is array (Natural range 0 .. Max_Middleware) of Boolean;

   type Middleware_Chain_State is record
      Engine      : Execution_Engine;
      Command_Id  : Cmd.Command_Id;
      Stage       : Middleware_Stage;
      Handler     : Handler_Procedure;
      Chain_Index : Natural;
      Chain_Count : Natural;
      Finished    : Boolean := False;
      Consumed    : Continuation_Flags := [others => False];
      Activation  : Natural := 0;
   end record;

   --  A15: the storage of the innermost active middleware chain.  It is NOT a
   --  shared chain: Run_Middleware_Stage snapshots it on entry and restores it
   --  on every exit (normal and exceptional), so a chain nested in a
   --  middleware or handler is independent of its caller.  `Finished` makes a
   --  second Next a no-op once the handler was reached; `Consumed` makes it a
   --  no-op per middleware invocation, including when a downstream middleware
   --  short-circuits before the handler.  (Ada has no closures and the public
   --  Middleware/Next profiles are frozen, so the state has to live here; the
   --  save/restore makes it behave per invocation.)
   Chain_State : Middleware_Chain_State :=
     (Engine      => Create_Engine,
      Command_Id  => Cmd.Command_Id'First,
      Stage       => Stage_Handler,
      Handler     => null,
      Chain_Index => 0,
      Chain_Count => 0,
      Finished    => False,
      Consumed    => [others => False],
      Activation  => 0);

   procedure Execute_Next_In_Chain (Context : in out Ctx.Execution_Context);

   function Get_Applicable_Middleware_Count
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Stage : Middleware_Stage) return Natural
   is
      Count : Natural := 0;
   begin
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Stage = Stage
              and then (Entry_Val.Command_Id = Cmd.No_Command
                        or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
            then
               Count := Count + 1;
            end if;
         end;
      end loop;
      return Count;
   end Get_Applicable_Middleware_Count;

   function Get_Middleware_At_Position
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Stage : Middleware_Stage; Position : Positive)
      return Middleware_Procedure
   is
      Current_Priority : Natural := 0;
      Max_Priority     : Natural := 0;
      Current_Position : Natural := 0;
   begin
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Stage = Stage
              and then (Entry_Val.Command_Id = Cmd.No_Command
                        or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
            then
               if Entry_Val.Priority > Max_Priority then
                  Max_Priority := Entry_Val.Priority;
               end if;
            end if;
         end;
      end loop;

      while Current_Priority <= Max_Priority loop
         for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
            declare
               Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
            begin
               if Entry_Val.Stage = Stage
                 and then Entry_Val.Priority = Current_Priority
                 and then (Entry_Val.Command_Id = Cmd.No_Command
                           or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
               then
                  Current_Position := Current_Position + 1;
                  if Current_Position = Position then
                     return Entry_Val.Middleware;
                  end if;
               end if;
            end;
         end loop;
         Current_Priority := Current_Priority + 1;
      end loop;

      return null;
   end Get_Middleware_At_Position;

   procedure Execute_Next_In_Chain (Context : in out Ctx.Execution_Context) is
   begin
      --  A second Next call from the same middleware invocation is a no-op
      --  (RRD3-F3, A15): the continuation is consumed by its first call,
      --  whether or not the downstream chain reached the handler.
      if Chain_State.Finished then
         return;
      end if;
      if Chain_State.Consumed (Chain_State.Activation) then
         return;
      end if;
      Chain_State.Consumed (Chain_State.Activation) := True;

      Chain_State.Chain_Index := Chain_State.Chain_Index + 1;

      if Chain_State.Chain_Index > Chain_State.Chain_Count then
         Chain_State.Finished := True;
         if Chain_State.Handler /= null then
            Ctx.Set_Phase (Context, Ctx.Phase_Handler);
            Chain_State.Handler (Context);
         end if;
      else
         Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
         declare
            Mw : constant Middleware_Procedure :=
              Get_Middleware_At_Position
                (Chain_State.Engine, Chain_State.Command_Id, Chain_State.Stage, Chain_State.Chain_Index);
         begin
            if Mw /= null then
               Chain_State.Activation := Chain_State.Activation + 1;
               Mw (Context, Execute_Next_In_Chain'Access);
               Chain_State.Activation := Chain_State.Activation - 1;
            else
               Execute_Next_In_Chain (Context);
            end if;
         end;
      end if;
   end Execute_Next_In_Chain;

   procedure Run_Middleware_Stage
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Stage      : Middleware_Stage;
      Handler    : Handler_Procedure;
      Context    : in out Ctx.Execution_Context)
   is
      Mw_Count : constant Natural := Get_Applicable_Middleware_Count (Engine, Command_Id, Stage);
   begin
      if Mw_Count > 0 then
         --  Save the caller's chain state and restore it on every exit (N5):
         --  a chain run from inside a middleware (a nested Run) must not
         --  disturb the outer chain's cursor, handler or engine.
         declare
            Saved : constant Middleware_Chain_State := Chain_State;
         begin
            Chain_State :=
              (Engine      => Engine,
               Command_Id  => Command_Id,
               Stage       => Stage,
               Handler     => Handler,
               Chain_Index => 0,
               Chain_Count => Mw_Count,
               Finished    => False,
               Consumed    => [others => False],
               Activation  => 0);
            begin
               Execute_Next_In_Chain (Context);
            exception
               when others =>
                  Chain_State := Saved;
                  raise;
            end;
            Chain_State := Saved;
         end;
      elsif Handler /= null then
         Ctx.Set_Phase (Context, Ctx.Phase_Handler);
         Handler (Context);
      end if;
   end Run_Middleware_Stage;

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   is
      Command_Id           : constant Cmd.Command_Id := Cmd.Command_Id (Ctx.Get_Command_Id (Context));
      Handler              : constant Handler_Procedure := Get_Handler (Engine, Command_Id);
      Had_Stage_Middleware : constant Boolean :=
        Get_Applicable_Middleware_Count (Engine, Command_Id, Stage_Handler) > 0;
      Evaluation           : Pre.Evaluation_Result;
   begin
      if Handler = null then
         Result := (Status => Exec_No_Handler, Exit_Code => 1, Error_Msg => No_Handler_Message);
         return;
      end if;

      Run_Middleware_Stage (Engine, Command_Id, Stage_Pre_Prerequisites, null, Context);

      if Ctx.Has_Error (Context) then
         Result :=
           (Status    => Exec_Middleware_Error,
            Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg => Ctx.Get_Error_Message (Context));
         return;
      end if;

      if Ctx.Should_Exit (Context) then
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), Error_Msg => Empty_String);
         return;
      end if;

      Ctx.Set_Phase (Context, Ctx.Phase_Prerequisites);
      Evaluation := Pre.Evaluate_All (Context.Command_Definition, Context);
      Context.Prerequisites.Last_Index := Evaluation.Failed_Index;
      Context.Prerequisites.Failed := not Evaluation.Satisfied;
      Context.Prerequisites.Failure_Message := Evaluation.Error_Message;

      if not Evaluation.Satisfied then
         Ctx.Set_Error (Context, Evaluation.Error_Message);
         Result :=
           (Status    => Exec_Prerequisite_Error,
            Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg => Evaluation.Error_Message);
         return;
      end if;

      declare
         Aborted       : Boolean;
         Error_Msg     : String_Type;
         Short_Circuit : Boolean;
      begin
         Hks.Execute_Hooks_At_Point
           (Hooks      => Engine.Hooks,
            Hook_Point => Hks.On_Pre_Handler,
            Command_Id => Command_Id,
            Context    => Context,
            Aborted    => Aborted,
            Error_Msg  => Error_Msg);

         Short_Circuit := Aborted and then Error_Msg = Empty_String;

         if Aborted and then not Short_Circuit then
            Result := (Status => Exec_Pre_Hook_Rejected, Exit_Code => 1, Error_Msg => Error_Msg);
            return;
         end if;

         if not Short_Circuit then
            Run_Pre_Hooks (Engine, Command_Id, Context);
         end if;
      end;

      if Ctx.Has_Error (Context) then
         Result :=
           (Status    => Exec_Pre_Hook_Error,
            Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg => Ctx.Get_Error_Message (Context));
         return;
      end if;

      if Ctx.Should_Exit (Context) then
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), Error_Msg => Empty_String);
         return;
      end if;

      Run_Middleware_Stage (Engine, Command_Id, Stage_Handler, Handler, Context);

      declare
         Had_Error : constant Boolean := Ctx.Has_Error (Context);
      begin
         declare
            Aborted       : Boolean;
            Error_Msg     : String_Type;
            Short_Circuit : Boolean;
         begin
            Hks.Execute_Hooks_At_Point
              (Hooks      => Engine.Hooks,
               Hook_Point => Hks.On_Post_Handler,
               Command_Id => Command_Id,
               Context    => Context,
               Aborted    => Aborted,
               Error_Msg  => Error_Msg);

            Short_Circuit := Aborted and then Error_Msg = Empty_String;

            if Aborted and then not Short_Circuit then
               Result := (Status => Exec_Post_Hook_Rejected, Exit_Code => 1, Error_Msg => Error_Msg);
               return;
            end if;

            if not Short_Circuit then
               Run_Post_Hooks (Engine, Command_Id, Context);
            end if;
         end;

         if Ctx.Has_Error (Context) and then not Had_Error then
            Result :=
              (Status    => Exec_Post_Hook_Error,
               Exit_Code => Ctx.Get_Exit_Code (Context),
               Error_Msg => Ctx.Get_Error_Message (Context));
            return;
         end if;

         if Had_Error then
            if Ctx.Get_Phase (Context) = Ctx.Phase_Middleware
              or else (Ctx.Get_Phase (Context) = Ctx.Phase_Post_Hooks and then Had_Stage_Middleware)
            then
               Result :=
                 (Status    => Exec_Middleware_Error,
                  Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg => Ctx.Get_Error_Message (Context));
               return;
            else
               Result :=
                 (Status    => Exec_Handler_Error,
                  Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg => Ctx.Get_Error_Message (Context));
               return;
            end if;
         end if;
      end;

      Ctx.Set_Phase (Context, Ctx.Phase_Completed);
      Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), Error_Msg => Empty_String);
   end Execute_Command;

   function Execute_Command (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) return Execution_Result
   with SPARK_Mode => Off
   is
      Result : Execution_Result;
   begin
      Execute_Command (Engine, Context, Result);
      return Result;
   end Execute_Command;

   procedure Execute (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) is
      Result : Execution_Result;
   begin
      Execute_Command (Engine, Context, Result);
   end Execute;

end Aclida.CLI.Execution;
