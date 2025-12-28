-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Command execution engine with handlers, lifecycle hooks, and middleware.
--
--  @description
--  This package provides the execution infrastructure for CLI commands:
--
--  **Command Handlers**:
--    - Handler_Procedure access type for command implementation
--    - Attach_Handler to associate handler with command
--    - Execute_Command to run handler with fully populated context
--
--  **Lifecycle Hooks** (FUNC-CMD-004):
--    - Pre_Run_Hook: validation, logging, setup before handler
--    - Post_Run_Hook: cleanup, telemetry, finalization after handler
--    - Hook chaining: multiple hooks per command execute in order
--    - Execution order: pre-hooks -> handler -> post-hooks
--
--  **Middleware** (FUNC-CMD-005):
--    - Middleware_Procedure type for execution interception
--    - Global middleware (all commands) or per-command middleware
--    - Next callback pattern for middleware chaining
--    - Use cases: authentication, logging, error wrapping
--
--  Requirements Coverage:
--    - FUNC-CMD-004: Pre/post-run hooks
--    - FUNC-CMD-005: Middleware support
--    - FUNC-CMD-009: Command callbacks

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.Standard_String_Operations;

package Aclida.CLI.Execution with SPARK_Mode is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Command.Command_Id_Extended;
   use type Aclida.CLI.Context.Execution_Phase;

   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Ops renames Aclida.Standard_String_Operations;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of hooks per type
   Max_Hooks : constant := 16;

   --  Maximum number of middleware in chain
   Max_Middleware : constant := 16;

   --  Maximum number of handler registrations
   Max_Handlers : constant := 256;

   ---------------------------------------------------------------------------
   --  Handler Type
   ---------------------------------------------------------------------------

   --  Command handler procedure type.
   --  Handlers receive the execution context and may modify it to set
   --  error state, request exit, or update metadata.
   --
   --  Signature: access procedure (Context : in out Execution_Context)
   --
   --  Example usage:
   --    procedure My_Handler (Context : in out Ctx.Execution_Context) is
   --    begin
   --       --  Access parsed arguments
   --       if Ctx.Get_Flag (Context, "verbose") then
   --          Put_Line ("Verbose mode enabled");
   --       end if;
   --    end My_Handler;
   --
   --    Set_Handler (Root, My_Handler'Access);
   type Handler_Procedure is access procedure (Context : in out Ctx.Execution_Context);

   --  Command_Handler is the preferred public name for handler procedures.
   --  Use this type when registering handlers with Set_Handler.
   subtype Command_Handler is Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Types
   ---------------------------------------------------------------------------

   --  Pre-run hook: executed before the command handler.
   --  Use for: validation, logging, authentication, setup.
   --  Can set error state in context to abort execution.
   type Pre_Run_Hook is access procedure (Context : in out Ctx.Execution_Context);

   --  Post-run hook: executed after the command handler.
   --  Use for: cleanup, telemetry, logging, finalization.
   --  Executes even if handler set error (unless pre-hook aborted).
   type Post_Run_Hook is access procedure (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Middleware Types
   ---------------------------------------------------------------------------

   --  Next procedure in middleware chain.
   --  Middleware must call Next to continue execution chain.
   type Next_Procedure is access procedure (Context : in out Ctx.Execution_Context);

   --  Middleware procedure type.
   --  Receives context and Next callback. Must call Next to continue chain.
   --  Can modify context before/after calling Next.
   type Middleware_Procedure is access procedure
     (Context : in out Ctx.Execution_Context;
      Next    : Next_Procedure);

   ---------------------------------------------------------------------------
   --  Hook Entry Types
   ---------------------------------------------------------------------------

   --  Pre-run hook entry
   type Pre_Hook_Entry is record
      Hook       : Pre_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;  --  No_Command = global
      Priority   : Natural;                   --  Lower = runs first
   end record;

   function Pre_Hooks_Equal (Left, Right : Pre_Hook_Entry) return Boolean
   is (Left.Priority = Right.Priority and then
       Left.Command_Id = Right.Command_Id);

   package Pre_Hook_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Pre_Hook_Entry,
      "="          => Pre_Hooks_Equal);

   subtype Pre_Hook_Vector is Pre_Hook_Vectors.Vector;

   --  Post-run hook entry
   type Post_Hook_Entry is record
      Hook       : Post_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;  --  No_Command = global
      Priority   : Natural;                   --  Lower = runs first
   end record;

   function Post_Hooks_Equal (Left, Right : Post_Hook_Entry) return Boolean
   is (Left.Priority = Right.Priority and then
       Left.Command_Id = Right.Command_Id);

   package Post_Hook_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Post_Hook_Entry,
      "="          => Post_Hooks_Equal);

   subtype Post_Hook_Vector is Post_Hook_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Middleware Entry Type
   ---------------------------------------------------------------------------

   type Middleware_Entry is record
      Middleware : Middleware_Procedure;
      Command_Id : Cmd.Command_Id_Extended;  --  No_Command = global
      Priority   : Natural;                   --  Lower = runs first
   end record;

   function Middleware_Equal (Left, Right : Middleware_Entry) return Boolean
   is (Left.Priority = Right.Priority and then
       Left.Command_Id = Right.Command_Id);

   package Middleware_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Middleware_Entry,
      "="          => Middleware_Equal);

   subtype Middleware_Vector is Middleware_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Handler Registration Entry
   ---------------------------------------------------------------------------

   type Handler_Entry is record
      Handler    : Handler_Procedure;
      Command_Id : Cmd.Command_Id;
   end record;

   function Handlers_Equal (Left, Right : Handler_Entry) return Boolean
   is (Left.Command_Id = Right.Command_Id);

   package Handler_Vectors is new SPARK.Containers.Formal.Vectors
     (Index_Type   => Positive,
      Element_Type => Handler_Entry,
      "="          => Handlers_Equal);

   subtype Handler_Vector is Handler_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Execution Engine
   ---------------------------------------------------------------------------

   --  Central execution engine managing handlers, hooks, and middleware.
   type Execution_Engine is record
      Handlers   : Handler_Vector (Max_Handlers);
      Pre_Hooks  : Pre_Hook_Vector (Max_Hooks);
      Post_Hooks : Post_Hook_Vector (Max_Hooks);
      Middleware : Middleware_Vector (Max_Middleware);
   end record;

   --  Create an empty execution engine
   function Create_Engine return Execution_Engine
   with
     Post => Handler_Count (Create_Engine'Result) = 0;

   --  Get number of registered handlers
   function Handler_Count (Engine : Execution_Engine) return Natural
   is (Natural (Handler_Vectors.Length (Engine.Handlers)));

   --  Get number of pre-hooks
   function Pre_Hook_Count (Engine : Execution_Engine) return Natural
   is (Natural (Pre_Hook_Vectors.Length (Engine.Pre_Hooks)));

   --  Get number of post-hooks
   function Post_Hook_Count (Engine : Execution_Engine) return Natural
   is (Natural (Post_Hook_Vectors.Length (Engine.Post_Hooks)));

   --  Get number of middleware
   function Middleware_Count (Engine : Execution_Engine) return Natural
   is (Natural (Middleware_Vectors.Length (Engine.Middleware)));

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   --  Attach a handler to a command.
   --  The handler will be invoked when the command is executed.
   procedure Attach_Handler
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Handler    : Handler_Procedure)
   with
     Pre  => Handler /= null
             and then Handler_Count (Engine) < Max_Handlers,
     Post => Handler_Count (Engine) >= Handler_Count (Engine)'Old;

   --  Check if a command has a handler attached
   function Has_Handler
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id) return Boolean;

   --  Get handler for a command (null if none)
   function Get_Handler
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id) return Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Registration
   ---------------------------------------------------------------------------

   --  Register a pre-run hook for a specific command.
   --  Priority determines execution order (lower = first).
   procedure Register_Pre_Hook
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Hook       : Pre_Run_Hook;
      Priority   : Natural := 100)
   with
     Pre  => Hook /= null
             and then Pre_Hook_Count (Engine) < Max_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   --  Register a global pre-run hook (runs for all commands).
   procedure Register_Global_Pre_Hook
     (Engine   : in out Execution_Engine;
      Hook     : Pre_Run_Hook;
      Priority : Natural := 100)
   with
     Pre  => Hook /= null
             and then Pre_Hook_Count (Engine) < Max_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   --  Register a post-run hook for a specific command.
   procedure Register_Post_Hook
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Hook       : Post_Run_Hook;
      Priority   : Natural := 100)
   with
     Pre  => Hook /= null
             and then Post_Hook_Count (Engine) < Max_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   --  Register a global post-run hook (runs for all commands).
   procedure Register_Global_Post_Hook
     (Engine   : in out Execution_Engine;
      Hook     : Post_Run_Hook;
      Priority : Natural := 100)
   with
     Pre  => Hook /= null
             and then Post_Hook_Count (Engine) < Max_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   ---------------------------------------------------------------------------
   --  Middleware Registration
   ---------------------------------------------------------------------------

   --  Register middleware for a specific command.
   --  Priority determines execution order (lower = outermost wrapper).
   procedure Register_Middleware
     (Engine     : in out Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Mw         : Middleware_Procedure;
      Priority   : Natural := 100)
   with
     Pre  => Mw /= null
             and then Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   --  Register global middleware (wraps all commands).
   procedure Register_Global_Middleware
     (Engine   : in out Execution_Engine;
      Mw       : Middleware_Procedure;
      Priority : Natural := 100)
   with
     Pre  => Mw /= null
             and then Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   ---------------------------------------------------------------------------
   --  Command Execution
   ---------------------------------------------------------------------------

   --  Execution result status
   type Execution_Status is
     (Exec_Success,           --  Execution completed successfully
      Exec_No_Handler,        --  No handler registered for command
      Exec_Pre_Hook_Error,    --  Pre-hook set error state
      Exec_Handler_Error,     --  Handler set error state
      Exec_Middleware_Error,  --  Middleware set error state
      Exec_Post_Hook_Error);  --  Post-hook set error state

   --  Execution result
   type Execution_Result is record
      Status    : Execution_Status;
      Exit_Code : Integer;
      Error_Msg : Ops.Unbounded_String;
   end record;

   --  Check if execution was successful
   function Is_Success (Result : Execution_Result) return Boolean
   is (Result.Status = Exec_Success);

   --  Execute a command with full hook and middleware chain.
   --
   --  Execution order:
   --  1. Global pre-hooks (by priority)
   --  2. Command-specific pre-hooks (by priority)
   --  3. Global middleware chain (wrapping)
   --  4. Command-specific middleware chain (wrapping)
   --  5. Command handler
   --  6. Command-specific post-hooks (by priority)
   --  7. Global post-hooks (by priority)
   --
   --  If any pre-hook sets error state, execution stops before handler.
   --  Post-hooks run even if handler/middleware set error.
   procedure Execute_Command
     (Engine  : Execution_Engine;
      Context : in out Ctx.Execution_Context;
      Result  : out Execution_Result)
   with
     Pre => Ctx.Has_Command (Context);

   --  Simple execute without returning result (modifies context directly)
   procedure Execute
     (Engine  : Execution_Engine;
      Context : in out Ctx.Execution_Context)
   with
     Pre => Ctx.Has_Command (Context);

   --  Execute and return result (convenience function, SPARK_Mode off)
   function Execute_Command
     (Engine  : Execution_Engine;
      Context : in out Ctx.Execution_Context) return Execution_Result
   with
     SPARK_Mode => Off,
     Pre => Ctx.Has_Command (Context);

private

   --  Execute all pre-hooks for command
   procedure Run_Pre_Hooks
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context);

   --  Execute all post-hooks for command
   procedure Run_Post_Hooks
     (Engine     : Execution_Engine;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context);

end Aclida.CLI.Execution;
