-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-004)
--    @relation(FUNC-CMD-005)
--    @relation(FUNC-CMD-009)

package body Aclida.CLI.Execution
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Engine Creation
   ---------------------------------------------------------------------------

   function Create_Engine return Execution_Engine is
   begin
      return
        (Handlers   => Handler_Vectors.Empty_Vector (Max_Handlers),
         Pre_Hooks  => Pre_Hook_Vectors.Empty_Vector (Max_Hooks),
         Post_Hooks => Post_Hook_Vectors.Empty_Vector (Max_Hooks),
         Middleware => Middleware_Vectors.Empty_Vector (Max_Middleware),
         Hooks      => Hks.Hook_Vectors.Empty_Vector (Hks.Max_Total_Hooks));
   end Create_Engine;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   procedure Attach_Handler (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Handler : Handler_Procedure)
   is
      Entry_Val : constant Handler_Entry := (Handler => Handler, Command_Id => Command_Id);
   begin
      --  Check if handler already exists for command, replace if so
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

      --  Add new handler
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

   ---------------------------------------------------------------------------
   --  Hook Registration
   ---------------------------------------------------------------------------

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
      Entry_Val : constant Pre_Hook_Entry :=
        (Hook       => Hook,
         Command_Id => Cmd.No_Command,
         --  Global hook
         Priority   => Priority);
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
      Entry_Val : constant Post_Hook_Entry :=
        (Hook       => Hook,
         Command_Id => Cmd.No_Command,
         --  Global hook
         Priority   => Priority);
   begin
      Post_Hook_Vectors.Append (Engine.Post_Hooks, Entry_Val);
   end Register_Global_Post_Hook;

   ---------------------------------------------------------------------------
   --  Named Hook Point Registration (FUNC-HOOK-003 through FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Register a hook at a named point for a specific command.
   --  Delegates to Aclida.CLI.Hooks.Register_Hook_In_Vector on Engine.Hooks.
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Hook_In_Vector (Engine.Hooks, Hook_Point, Hook, Command_Id, Priority);
   end Register_Hook;

   --  Register a global hook at a named point (applies to all commands).
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Register_Global_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100) is
   begin
      Hks.Register_Global_Hook_In_Vector (Engine.Hooks, Hook_Point, Hook, Priority);
   end Register_Global_Hook;

   ---------------------------------------------------------------------------
   --  Named Hook Point Execution (FUNC-HOOK-001 through FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Execute hooks at a named point. Delegates to Aclida.CLI.Hooks.
   --  @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-002) @relation(FUNC-HOOK-007)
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

   ---------------------------------------------------------------------------
   --  Middleware Registration
   ---------------------------------------------------------------------------

   procedure Register_Middleware
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Mw         : Middleware_Procedure;
      Priority   : Natural := 100)
   is
      Entry_Val : constant Middleware_Entry :=
        (Middleware => Mw, Command_Id => Cmd.Command_Id_Extended (Command_Id), Priority => Priority);
   begin
      Middleware_Vectors.Append (Engine.Middleware, Entry_Val);
   end Register_Middleware;

   procedure Register_Global_Middleware
     (Engine : in out Execution_Engine; Mw : Middleware_Procedure; Priority : Natural := 100)
   is
      Entry_Val : constant Middleware_Entry :=
        (Middleware => Mw,
         Command_Id => Cmd.No_Command,
         --  Global middleware
         Priority   => Priority);
   begin
      Middleware_Vectors.Append (Engine.Middleware, Entry_Val);
   end Register_Global_Middleware;

   ---------------------------------------------------------------------------
   --  Hook Execution
   ---------------------------------------------------------------------------

   procedure Run_Pre_Hooks
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Context : in out Ctx.Execution_Context)
   is
      --  Collect applicable hooks and sort by priority
      --  For simplicity, we iterate twice: first by priority levels
      Current_Priority : Natural := 0;
      Max_Priority     : Natural := 0;
   begin
      Ctx.Set_Phase (Context, Ctx.Phase_Pre_Hooks);

      --  Find max priority first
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

      --  Execute hooks in priority order
      while Current_Priority <= Max_Priority loop
         for I in 1 .. Natural (Pre_Hook_Vectors.Length (Engine.Pre_Hooks)) loop
            --  Check for early exit
            if Ctx.Should_Exit (Context) or else Ctx.Has_Error (Context) then
               return;
            end if;

            declare
               Entry_Val : constant Pre_Hook_Entry := Pre_Hook_Vectors.Element (Engine.Pre_Hooks, I);
            begin
               --  Check if hook applies (global or matching command)
               if Entry_Val.Priority = Current_Priority
                 and then (Entry_Val.Command_Id = Cmd.No_Command
                           or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
               then
                  --  Execute hook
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

      --  Find max priority first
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

      --  Execute hooks in priority order
      --  Post-hooks run even if there was an error (for cleanup)
      while Current_Priority <= Max_Priority loop
         for I in 1 .. Natural (Post_Hook_Vectors.Length (Engine.Post_Hooks)) loop
            declare
               Entry_Val : constant Post_Hook_Entry := Post_Hook_Vectors.Element (Engine.Post_Hooks, I);
            begin
               --  Check if hook applies (global or matching command)
               if Entry_Val.Priority = Current_Priority
                 and then (Entry_Val.Command_Id = Cmd.No_Command
                           or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id))
               then
                  --  Execute hook
                  Entry_Val.Hook (Context);
               end if;
            end;
         end loop;

         Current_Priority := Current_Priority + 1;
      end loop;
   end Run_Post_Hooks;

   ---------------------------------------------------------------------------
   --  Middleware Chain Execution
   ---------------------------------------------------------------------------

   --  Middleware chain state for recursive execution
   type Middleware_Chain_State is record
      Engine      : Execution_Engine;
      Command_Id  : Cmd.Command_Id;
      Handler     : Handler_Procedure;
      Chain_Index : Natural;  --  Current position in middleware chain
      Chain_Count : Natural;  --  Total middleware count
   end record;

   --  Global state for middleware chain (needed for access type callbacks)
   --  This is a limitation for SPARK mode - we use a simple approach
   Chain_State : Middleware_Chain_State;

   --  Forward declaration
   procedure Execute_Next_In_Chain (Context : in out Ctx.Execution_Context);

   --  Get applicable middleware sorted by priority
   function Get_Applicable_Middleware_Count (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Natural is
      Count : Natural := 0;
   begin
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Command_Id = Cmd.No_Command or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id)
            then
               Count := Count + 1;
            end if;
         end;
      end loop;
      return Count;
   end Get_Applicable_Middleware_Count;

   --  Get middleware at chain position (by priority order)
   function Get_Middleware_At_Position
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Position : Positive) return Middleware_Procedure
   is
      Current_Priority : Natural := 0;
      Max_Priority     : Natural := 0;
      Current_Position : Natural := 0;
   begin
      --  Find max priority
      for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
         declare
            Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
         begin
            if Entry_Val.Command_Id = Cmd.No_Command or else Entry_Val.Command_Id = Cmd.Command_Id_Extended (Command_Id)
            then
               if Entry_Val.Priority > Max_Priority then
                  Max_Priority := Entry_Val.Priority;
               end if;
            end if;
         end;
      end loop;

      --  Iterate in priority order
      while Current_Priority <= Max_Priority loop
         for I in 1 .. Natural (Middleware_Vectors.Length (Engine.Middleware)) loop
            declare
               Entry_Val : constant Middleware_Entry := Middleware_Vectors.Element (Engine.Middleware, I);
            begin
               if Entry_Val.Priority = Current_Priority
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
      Chain_State.Chain_Index := Chain_State.Chain_Index + 1;

      if Chain_State.Chain_Index > Chain_State.Chain_Count then
         --  End of middleware chain, execute handler
         Ctx.Set_Phase (Context, Ctx.Phase_Handler);
         if Chain_State.Handler /= null then
            Chain_State.Handler (Context);
         end if;
      else
         --  Execute next middleware
         Ctx.Set_Phase (Context, Ctx.Phase_Middleware);
         declare
            Mw : constant Middleware_Procedure :=
              Get_Middleware_At_Position (Chain_State.Engine, Chain_State.Command_Id, Chain_State.Chain_Index);
         begin
            if Mw /= null then
               Mw (Context, Execute_Next_In_Chain'Access);
            else
               --  Skip if null and continue
               Execute_Next_In_Chain (Context);
            end if;
         end;
      end if;
   end Execute_Next_In_Chain;

   ---------------------------------------------------------------------------
   --  Command Execution
   ---------------------------------------------------------------------------

   procedure Execute_Command
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   is
      Command_Id : constant Cmd.Command_Id := Cmd.Command_Id (Ctx.Get_Command_Id (Context));
      Handler    : constant Handler_Procedure := Get_Handler (Engine, Command_Id);
      Mw_Count   : constant Natural := Get_Applicable_Middleware_Count (Engine, Command_Id);
   begin
      --  Check for handler
      if Handler = null then
         Result :=
           (Status    => Exec_No_Handler,
            Exit_Code => 1,
            Error_Msg => To_String_Type ("No handler registered for command"));
         return;
      end if;

      --  Run On_Pre_Handler hooks (new named point, FUNC-HOOK-003)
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
            --  Hook_Error: abort execution
            Result := (Status => Exec_Pre_Hook_Error, Exit_Code => 1, Error_Msg => Error_Msg);
            return;
         end if;

         --  Run legacy pre-hooks only if not short-circuited (backward compat)
         if not Short_Circuit then
            Run_Pre_Hooks (Engine, Command_Id, Context);
         end if;
      end;

      --  Check if pre-hook aborted (legacy error check)
      if Ctx.Has_Error (Context) then
         Result :=
           (Status    => Exec_Pre_Hook_Error,
            Exit_Code => Ctx.Get_Exit_Code (Context),
            Error_Msg => To_String_Type (Ctx.Get_Error_Message (Context)));
         return;
      end if;

      if Ctx.Should_Exit (Context) then
         Ctx.Set_Phase (Context, Ctx.Phase_Completed);
         Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), Error_Msg => Empty_String);
         return;
      end if;

      --  Execute middleware chain and handler
      if Mw_Count > 0 then
         --  Setup chain state
         Chain_State :=
           (Engine => Engine, Command_Id => Command_Id, Handler => Handler, Chain_Index => 0, Chain_Count => Mw_Count);

         --  Start middleware chain
         Execute_Next_In_Chain (Context);
      else
         --  No middleware, execute handler directly
         Ctx.Set_Phase (Context, Ctx.Phase_Handler);
         Handler (Context);
      end if;

      --  Check handler/middleware error before post-hooks
      declare
         Had_Error : constant Boolean := Ctx.Has_Error (Context);
      begin
         --  Run On_Post_Handler hooks (new named point, FUNC-HOOK-003)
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
               --  Hook_Error: abort execution
               Result := (Status => Exec_Post_Hook_Error, Exit_Code => 1, Error_Msg => Error_Msg);
               return;
            end if;

            --  Run legacy post-hooks only if not short-circuited (backward compat)
            if not Short_Circuit then
               Run_Post_Hooks (Engine, Command_Id, Context);
            end if;
         end;

         --  Check for post-hook errors
         if Ctx.Has_Error (Context) and then not Had_Error then
            Result :=
              (Status    => Exec_Post_Hook_Error,
               Exit_Code => Ctx.Get_Exit_Code (Context),
               Error_Msg => To_String_Type (Ctx.Get_Error_Message (Context)));
            return;
         end if;

         --  Return handler/middleware error if any
         if Had_Error then
            if Ctx.Get_Phase (Context) = Ctx.Phase_Middleware
              or else (Ctx.Get_Phase (Context) = Ctx.Phase_Post_Hooks and then Mw_Count > 0)
            then
               Result :=
                 (Status    => Exec_Middleware_Error,
                  Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg => To_String_Type (Ctx.Get_Error_Message (Context)));
               return;
            else
               Result :=
                 (Status    => Exec_Handler_Error,
                  Exit_Code => Ctx.Get_Exit_Code (Context),
                  Error_Msg => To_String_Type (Ctx.Get_Error_Message (Context)));
               return;
            end if;
         end if;
      end;

      --  Success
      Ctx.Set_Phase (Context, Ctx.Phase_Completed);
      Result := (Status => Exec_Success, Exit_Code => Ctx.Get_Exit_Code (Context), Error_Msg => Empty_String);
   end Execute_Command;

   --  Convenience function version (SPARK_Mode => Off)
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
   --  Context already modified by Execute_Command
   end Execute;

end Aclida.CLI.Execution;
