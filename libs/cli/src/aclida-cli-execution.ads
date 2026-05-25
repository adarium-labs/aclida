-------------------------------------------------------------------------------
--  Aclida.CLI.Execution - Command Execution Engine
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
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
--  **Lifecycle Hooks Points** (FUNC-HOOK-001 through FUNC-HOOK-007):
--    - Expanded hook points: On_Initialize, On_Pre_Parse, On_Post_Parse,
--      On_Validation_Success, On_Validation_Failure, On_Command_Not_Found,
--      On_Parse_Error, On_Pre_Handler, On_Post_Handler, On_Finalize
--    - Structured Hook_Result for inter-hook control flow
--    - Backward compatibility: Pre_Run_Hook and Post_Run_Hook preserved
--      as subtypes mapping to On_Pre_Handler and On_Post_Handler
--
--  **Legacy Hooks** (FUNC-CMD-004): @relation(FUNC-CMD-004)
--    - Pre_Run_Hook: validation, logging, setup before handler
--    - Post_Run_Hook: cleanup, telemetry, finalization after handler
--    - Hook chaining: multiple hooks per command execute in order
--    - Execution order: pre-hooks -> handler -> post-hooks
--
--  **Middleware** (FUNC-CMD-005): @relation(FUNC-CMD-005)
--    - Middleware_Procedure type for execution interception
--    - Global middleware (all commands) or per-command middleware
--    - Next callback pattern for middleware chaining
--    - Use cases: authentication, logging, error wrapping
--
--  Requirements Coverage:
--    - FUNC-CMD-004: Pre/post-run hooks @relation(FUNC-CMD-004)
--    - FUNC-CMD-005: Middleware support @relation(FUNC-CMD-005)
--    - FUNC-CMD-009: Command callbacks @relation(FUNC-CMD-009)
--    - FUNC-HOOK-001: Parse-time hooks @relation(FUNC-HOOK-001)
--    - FUNC-HOOK-002: Validation-time hooks @relation(FUNC-HOOK-002)
--    - FUNC-HOOK-003: Named hook points @relation(FUNC-HOOK-003)
--    - FUNC-HOOK-004: Hook result propagation @relation(FUNC-HOOK-004)
--    - FUNC-HOOK-005: SPARK-compatible hook state @relation(FUNC-HOOK-005)
--    - FUNC-HOOK-006: Global lifecycle hooks @relation(FUNC-HOOK-006)
--    - FUNC-HOOK-007: Hook composition and ordering @relation(FUNC-HOOK-007)

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with String_Types; use String_Types;
with Aclida.CLI.Context;
with Aclida.CLI.Command;
with Aclida.CLI.Hooks;

package Aclida.CLI.Execution
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
   use type Aclida.CLI.Command.Command_Id_Extended;
   use type Aclida.CLI.Context.Execution_Phase;
   use type Aclida.CLI.Hooks.Hook_Procedure;

   package Ctx renames Aclida.CLI.Context;
   package Cmd renames Aclida.CLI.Command;
   package Hks renames Aclida.CLI.Hooks;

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
   --    Verbose : constant Aclida.CLI.Arguments.Flag_Access :=
   --      Aclida.CLI.Arguments.New_Flag (Long_Name => To_String_Type ("verbose"));
   --
   --    procedure My_Handler (Context : in out Ctx.Execution_Context) is
   --       pragma Unreferenced (Context);
   --    begin
   --       --  Access parsed arguments through captured handles.
   --       if Aclida.CLI.Arguments.Is_Set (Verbose) then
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
   --  @relation(FUNC-CMD-004)
   type Pre_Run_Hook is access procedure (Context : in out Ctx.Execution_Context);

   --  Post-run hook: executed after the command handler.
   --  Use for: cleanup, telemetry, logging, finalization.
   --  Executes even if handler set error (unless pre-hook aborted).
   --  @relation(FUNC-CMD-004)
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
   type Middleware_Procedure is access procedure (Context : in out Ctx.Execution_Context; Next : Next_Procedure);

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
   is (Left.Priority = Right.Priority and then Left.Command_Id = Right.Command_Id);

   package Pre_Hook_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Pre_Hook_Entry, "=" => Pre_Hooks_Equal);

   subtype Pre_Hook_Vector is Pre_Hook_Vectors.Vector;

   --  Post-run hook entry
   type Post_Hook_Entry is record
      Hook       : Post_Run_Hook;
      Command_Id : Cmd.Command_Id_Extended;  --  No_Command = global
      Priority   : Natural;                   --  Lower = runs first
   end record;

   function Post_Hooks_Equal (Left, Right : Post_Hook_Entry) return Boolean
   is (Left.Priority = Right.Priority and then Left.Command_Id = Right.Command_Id);

   package Post_Hook_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Post_Hook_Entry, "=" => Post_Hooks_Equal);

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
   is (Left.Priority = Right.Priority and then Left.Command_Id = Right.Command_Id);

   package Middleware_Vectors is new
     SPARK.Containers.Formal.Vectors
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

   package Handler_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Handler_Entry, "=" => Handlers_Equal);

   subtype Handler_Vector is Handler_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Execution Engine
   ---------------------------------------------------------------------------

   --  Central execution engine managing handlers, hooks, and middleware.
   --  The Hooks field holds the unified named-point hook registrations
   --  (FUNC-HOOK-003 through FUNC-HOOK-007). The legacy Pre_Hooks and
   --  Post_Hooks fields are retained for backward compatibility with
   --  existing code that uses the older registration API.
   type Execution_Engine is record
      Handlers   : Handler_Vector (Max_Handlers);
      Pre_Hooks  : Pre_Hook_Vector (Max_Hooks);
      Post_Hooks : Post_Hook_Vector (Max_Hooks);
      Middleware : Middleware_Vector (Max_Middleware);
      Hooks      : Hks.Hook_Vector (Hks.Max_Total_Hooks);  --  Unified hook point registrations (FUNC-HOOK-003)
   end record;

   --  Create an empty execution engine
   function Create_Engine return Execution_Engine
   with Post => Handler_Count (Create_Engine'Result) = 0;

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
   procedure Attach_Handler (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Handler : Handler_Procedure)
   with
     Pre  => Handler /= null and then Handler_Count (Engine) < Max_Handlers,
     Post => Handler_Count (Engine) >= Handler_Count (Engine)'Old;

   --  Check if a command has a handler attached
   function Has_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Boolean;

   --  Get handler for a command (null if none)
   function Get_Handler (Engine : Execution_Engine; Command_Id : Cmd.Command_Id) return Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Hook Registration
   ---------------------------------------------------------------------------

   --  Register a pre-run hook for a specific command.
   --  Priority determines execution order (lower = first).
   procedure Register_Pre_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Pre_Run_Hook; Priority : Natural := 100)
   with
     Pre  => Hook /= null and then Pre_Hook_Count (Engine) < Max_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   --  Register a global pre-run hook (runs for all commands).
   procedure Register_Global_Pre_Hook (Engine : in out Execution_Engine; Hook : Pre_Run_Hook; Priority : Natural := 100)
   with
     Pre  => Hook /= null and then Pre_Hook_Count (Engine) < Max_Hooks,
     Post => Pre_Hook_Count (Engine) = Pre_Hook_Count (Engine)'Old + 1;

   --  Register a post-run hook for a specific command.
   procedure Register_Post_Hook
     (Engine : in out Execution_Engine; Command_Id : Cmd.Command_Id; Hook : Post_Run_Hook; Priority : Natural := 100)
   with
     Pre  => Hook /= null and then Post_Hook_Count (Engine) < Max_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   --  Register a global post-run hook (runs for all commands).
   procedure Register_Global_Post_Hook
     (Engine : in out Execution_Engine; Hook : Post_Run_Hook; Priority : Natural := 100)
   with
     Pre  => Hook /= null and then Post_Hook_Count (Engine) < Max_Hooks,
     Post => Post_Hook_Count (Engine) = Post_Hook_Count (Engine)'Old + 1;

   ---------------------------------------------------------------------------
   --  Named Hook Point Registration (FUNC-HOOK-003 through FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Register a hook at a named point for a specific command.
   --  Delegates to Aclida.CLI.Hooks.Register_Hook_In_Vector on Engine.Hooks.
   --  Priority determines execution order (lower = first). Hooks with equal
   --  priority execute in registration order. Global hooks at the same
   --  priority execute before per-command hooks.
   --
   --  @param Engine     The execution engine to register with
   --  @param Hook_Point The named lifecycle point for hook registration
   --  @param Hook       The hook procedure to register
   --  @param Command_Id The target command (No_Command for global)
   --  @param Priority   Execution priority (lower = first, default 100)
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Command_Id : Cmd.Command_Id_Extended;
      Priority   : Natural := 100)
   with Pre => Hook /= null and then Hook_Count_For_Point (Engine, Hook_Point) < Hks.Max_Hooks_Per_Point;

   --  Register a global hook at a named point (applies to all commands).
   --  Delegates to Aclida.CLI.Hooks.Register_Global_Hook_In_Vector on Engine.Hooks.
   --  Equivalent to Register_Hook with Command_Id = No_Command.
   --
   --  @param Engine     The execution engine to register with
   --  @param Hook_Point The named lifecycle point for hook registration
   --  @param Hook       The hook procedure to register
   --  @param Priority   Execution priority (lower = first, default 100)
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Register_Global_Hook
     (Engine     : in out Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Hook       : Hks.Hook_Procedure;
      Priority   : Natural := 100)
   with Pre => Hook /= null and then Hook_Count_For_Point (Engine, Hook_Point) < Hks.Max_Hooks_Per_Point;

   ---------------------------------------------------------------------------
   --  Named Hook Point Execution (FUNC-HOOK-001 through FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Execute all hooks registered at the given named point for the specified
   --  command. Delegates to Aclida.CLI.Hooks.Execute_Hooks_At_Point on
   --  Engine.Hooks. Applies category-specific short-circuit logic.
   --
   --  @param Engine     The execution engine containing registered hooks
   --  @param Hook_Point The named point to execute hooks for
   --  @param Command_Id The resolved command (for per-command filtering)
   --  @param Context    The execution context (modified by hooks)
   --  @param Aborted    True if execution should be aborted
   --  @param Error_Msg  Error message from hook that returned Hook_Error
   --  @relation(FUNC-HOOK-001) @relation(FUNC-HOOK-002) @relation(FUNC-HOOK-004)
   --  @relation(FUNC-HOOK-007)
   procedure Execute_Hooks_At_Point
     (Engine     : Execution_Engine;
      Hook_Point : Hks.Hook_Point_Name;
      Command_Id : Cmd.Command_Id;
      Context    : in out Ctx.Execution_Context;
      Aborted    : out Boolean;
      Error_Msg  : out String_Type)
   with Pre => Ctx.Has_Command (Context);

   ---------------------------------------------------------------------------
   --  Named Hook Point Introspection (FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Return the number of hooks registered at the given named point
   --  in the engine's unified hook vector.
   --
   --  @param Engine     The execution engine to query
   --  @param Hook_Point The named point to count hooks for
   --  @return Number of hooks registered at this point (global + per-command)
   --  @relation(FUNC-HOOK-007)
   function Hook_Count_For_Point (Engine : Execution_Engine; Hook_Point : Hks.Hook_Point_Name) return Natural
   is (Hks.Hook_Count_In_Vector (Engine.Hooks, Hook_Point));

   --  Return the total number of named-hook-point registrations across all
   --  hook points in the engine's unified hook vector.
   --
   --  @param Engine The execution engine to query
   --  @return Total number of registered hooks
   --  @relation(FUNC-HOOK-007)
   function Total_Hook_Count (Engine : Execution_Engine) return Natural
   is (Natural (Hks.Hook_Vectors.Length (Engine.Hooks)));

   --  Check whether a specific hook procedure is registered as a global hook
   --  at the given named point in the engine's unified hook vector.
   --
   --  @param Engine     The execution engine to query
   --  @param Hook_Point The named point to check
   --  @param Hook       The hook procedure to look for
   --  @return True if the hook is registered globally at this point
   --  @relation(FUNC-HOOK-007)
   function Is_Global_Hook_Registered
     (Engine : Execution_Engine; Hook_Point : Hks.Hook_Point_Name; Hook : Hks.Hook_Procedure) return Boolean
   is (Hks.Is_Global_Hook_Registered_In_Vector (Engine.Hooks, Hook_Point, Hook));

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
     Pre  => Mw /= null and then Middleware_Count (Engine) < Max_Middleware,
     Post => Middleware_Count (Engine) = Middleware_Count (Engine)'Old + 1;

   --  Register global middleware (wraps all commands).
   procedure Register_Global_Middleware
     (Engine : in out Execution_Engine; Mw : Middleware_Procedure; Priority : Natural := 100)
   with
     Pre  => Mw /= null and then Middleware_Count (Engine) < Max_Middleware,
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
      Error_Msg : String_Type;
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
     (Engine : Execution_Engine; Context : in out Ctx.Execution_Context; Result : out Execution_Result)
   with Pre => Ctx.Has_Command (Context);

   --  Simple execute without returning result (modifies context directly)
   procedure Execute (Engine : Execution_Engine; Context : in out Ctx.Execution_Context)
   with Pre => Ctx.Has_Command (Context);

   --  Execute and return result (convenience function, SPARK_Mode off)
   function Execute_Command (Engine : Execution_Engine; Context : in out Ctx.Execution_Context) return Execution_Result
   with SPARK_Mode => Off, Pre => Ctx.Has_Command (Context);

private

   --  Execute all pre-hooks for command
   procedure Run_Pre_Hooks
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Context : in out Ctx.Execution_Context);

   --  Execute all post-hooks for command
   procedure Run_Post_Hooks
     (Engine : Execution_Engine; Command_Id : Cmd.Command_Id; Context : in out Ctx.Execution_Context);

end Aclida.CLI.Execution;
